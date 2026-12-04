class_name IndustryLabor
extends RefCounted
## Phase 4M creature industrial labor (rules only; part of IndustryState).
##
## A creature housed in a Creature Habitat can take one factory role within
## the work radius of its habitat (same layer):
##   hauler    (needs the Transporter job)          moves machine output to storage and storage to machine inputs
##   operator  (needs the Processor Assistant job)  works one machine: +speed, and hand-cranks it at reduced speed without power
##   supplier  (needs the Miner job)                mines ore into one industrial storage
##   researcher(needs the Research Assistant job)   speeds the active research while a station is powered
## Haulers take tasks from a job queue built each step. A task reserves its
## items at the source (IndustryState.peek_take honours reservations), so two
## haulers or an inserter never take the same last item. Downed creatures
## drop their task (reservation released, carried items kept), tired ones rest,
## hungry ones eat at a Feeding Station or stop. Recall returns what it carries.

const ROLES := {"hauler": "transporter", "operator": "processor_assistant", "supplier": "miner", "researcher": "research_assistant"}
const STATES := ["Working", "Transporting", "Resting", "Hungry", "Waiting for Materials", "Storage Full",
	"No Accessible Target", "Downed", "Power Offline", "Researching"]

## Weak link back to the owner (no reference cycle, so a discarded game state is freed).
var _ind_ref: WeakRef
var ind: IndustryState:
	get:
		return _ind_ref.get_ref() as IndustryState
var comp: CompanionState = null
var compx: CompanionAdvanced = null
var workers: Dictionary = {}      # uid -> worker Dictionary
var reserved: Dictionary = {}     # "sid|item" -> count (runtime; rebuilt from tasks on load)


func _init(p_ind: IndustryState) -> void:
	_ind_ref = weakref(p_ind)


func reset() -> void:
	workers = {}
	reserved = {}


func radius() -> float:
	return float(ind.tune("labor_radius_m", 24.0))


func reserved_at(sid: String, item: String) -> int:
	return int(reserved.get(sid + "|" + item, 0))


func _reserve(sid: String, item: String, n: int) -> void:
	var k := sid + "|" + item
	var v := int(reserved.get(k, 0)) + n
	if v <= 0:
		reserved.erase(k)
	else:
		reserved[k] = v


func _ids() -> Array:
	var ids := workers.keys()
	ids.sort()
	return ids


func role_of(uid: String) -> String:
	return String(workers.get(uid, {}).get("role", ""))


func busy(uid: String) -> bool:
	return workers.has(uid)


## Why this creature cannot take `role` at `site` ("" = it can).
func assign_block(uid: String, role: String, site: String) -> String:
	if comp == null or compx == null:
		return "Companions are not set up"
	var c := comp.find(uid)
	if c.is_empty():
		return "No such creature"
	if not ROLES.has(role):
		return "Unknown factory role"
	if bool(c.permanent_death_status):
		return "This creature has died"
	var st := String(c.active_status)
	if st == CompanionState.STATUS_DOWNED:
		return "It is downed: revive it first"
	if st == CompanionState.STATUS_BREEDING:
		return "It is in the Breeding Habitat"
	if st == CompanionState.STATUS_ACTIVE:
		return "Recall it first: an active companion cannot work"
	if compx.jobs.has(uid):
		return "It already has a habitat job (cancel it in the Work tab)"
	if workers.has(uid):
		return "It already works in the factory"
	var job := String(ROLES[role])
	if not comp.jobs_of(c).has(job):
		return "%s cannot work as a %s (needs the %s job)" % [comp.form_name(c), role, job.replace("_", " ")]
	var home := compx.home_of(uid)
	if home.is_empty():
		return "Assign it to a Creature Habitat first (its work area)"
	if site != "":
		if not ind.outpost.structures.has(site):
			return "That building is gone"
		var s: Dictionary = ind.outpost.structures[site]
		if String(s.get("layer_id", "surface")) != String(home.get("layer_id", "surface")):
			return "Too far: on another layer from its habitat"
		if CompanionAdvanced._flat(s.position, home.position) > radius() + 0.01:
			return "Too far from its habitat (%.0f m, work radius %d m)" % [CompanionAdvanced._flat(s.position, home.position), int(radius())]
		match role:
			"operator":
				if ind.kind_of(site) != "machine":
					return "Operators work a production machine"
				for o in workers:
					if String(workers[o].role) == "operator" and String(workers[o].site) == site:
						return "This machine already has an operator"
			"supplier":
				if ind.kind_of(site) != "storage":
					return "Suppliers fill an industrial storage"
			"researcher":
				if ind.kind_of(site) != "research":
					return "Researchers work at a Research Station"
	elif role != "hauler":
		return "Pick the building it works at"
	return ""


func assign(uid: String, role: String, site: String = "") -> String:
	var why := assign_block(uid, role, site)
	if why != "":
		return why
	var c := comp.find(uid)
	c.active_status = CompanionState.STATUS_WORKER
	c.assigned_role = ""
	c.job = String(ROLES[role])
	workers[uid] = {"role": role, "site": site, "state": "Working", "progress_ms": 0, "carry_item": "", "carry_n": 0,
		"task": {}, "cycles": 0, "boost_pm": 0}
	comp.note_history(c, "Factory: %s" % role.capitalize())
	return ""


## Recall: the worker stops; what it carries goes to a storage nearby, or is returned (-> ship locker).
func recall(uid: String) -> Dictionary:
	if not workers.has(uid):
		return {}
	var w: Dictionary = workers[uid]
	_drop_task(w)
	var left := {}
	if int(w.carry_n) > 0:
		var n := _store_near(uid, String(w.carry_item), int(w.carry_n))
		if n < int(w.carry_n):
			left[String(w.carry_item)] = int(w.carry_n) - n
	workers.erase(uid)
	var c := comp.find(uid)
	if not c.is_empty():
		c.job = ""
		if String(c.active_status) == CompanionState.STATUS_WORKER:
			c.active_status = CompanionState.STATUS_RESTING
	return left


func _drop_task(w: Dictionary) -> void:
	var t: Dictionary = w.task
	if not t.is_empty() and String(t.phase) == "fetch":
		_reserve(String(t.src), String(t.item), -int(t.n))
	w.task = {}


func release_site(sid: String) -> void:
	for uid in _ids():
		var w: Dictionary = workers[uid]
		var t: Dictionary = w.task
		if not t.is_empty() and (String(t.src) == sid or String(t.dst) == sid):
			_drop_task(w)
		if String(w.site) == sid:
			w.site = ""
			w.state = "No Accessible Target"


func operator_boost_pm(sid: String) -> int:
	for uid in _ids():
		var w: Dictionary = workers[uid]
		if String(w.role) == "operator" and String(w.site) == sid:
			return int(w.boost_pm)
	return 0


func research_boost_ms(dt: int) -> int:
	var b := 0
	for uid in _ids():
		var w: Dictionary = workers[uid]
		if String(w.role) == "researcher" and String(w.state) == "Researching":
			b += dt * int(w.boost_pm) / 1000
	return b


func carried() -> Dictionary:
	var out := {}
	for uid in _ids():
		var w: Dictionary = workers[uid]
		if int(w.carry_n) > 0:
			IndustryState._dict_add(out, String(w.carry_item), int(w.carry_n))
	return out


func _home(uid: String) -> Dictionary:
	return compx.home_of(uid) if compx != null else {}


## Storages a worker may use: industrial storage and field storage within its radius.
func _storages(uid: String) -> Array:
	var out: Array = []
	var home := _home(uid)
	if home.is_empty():
		return out
	for sid in ind._sorted_sids():
		var k := ind.kind_of(sid)
		if (k == "storage" or k == "legacy_storage") and _in_reach(home, sid):
			out.append(sid)
	# Higher storage priority first (industrial storages carry a 0..9 priority).
	out.sort_custom(func(a, b): return _prio(String(a)) > _prio(String(b)) or (_prio(String(a)) == _prio(String(b)) and IndustryState._sid_num(String(a)) < IndustryState._sid_num(String(b))))
	return out


func _prio(sid: String) -> int:
	return int(ind.ent.get(sid, {}).get("priority", 5))


func _in_reach(home: Dictionary, sid: String) -> bool:
	var s: Dictionary = ind.outpost.structures[sid]
	return String(s.get("layer_id", "surface")) == String(home.get("layer_id", "surface")) \
		and CompanionAdvanced._flat(s.position, home.position) <= radius() + 0.01


func _store_near(uid: String, item: String, n: int) -> int:
	var put := 0
	for sid in _storages(uid):
		while put < n and ind.accept(String(sid), item):
			put += 1
		if put >= n:
			break
	return put


func _walk_ms(a: String, b: String) -> int:
	return 1500 + int(ind._pos2(a).distance_to(ind._pos2(b)) * 500.0)


## Next hauling task for this worker: machine output -> storage first, then storage -> machine input.
func _find_task(uid: String) -> Dictionary:
	var home := _home(uid)
	var w: Dictionary = workers[uid]
	var cap := compx._carry_cap(comp.find(uid))
	var stores := _storages(uid)
	var machines: Array = []
	for sid in ind._sorted_sids():
		if ind.kind_of(sid) == "machine" and _in_reach(home, sid):
			if String(w.site) == "" or String(w.site) == sid:
				machines.append(sid)
	for m in machines:
		var ob: Dictionary = ind.ent[m].outb
		var keys := ob.keys()
		keys.sort()
		for k in keys:
			var avail := int(ob[k]) - reserved_at(String(m), String(k))
			if avail <= 0:
				continue
			for st in stores:
				if ind.can_accept(String(st), String(k)):
					return {"phase": "fetch", "src": String(m), "dst": String(st), "item": String(k), "n": mini(avail, cap), "t_ms": 0,
						"need_ms": _walk_ms(String(st), String(m))}
	for m in machines:
		var e: Dictionary = ind.ent[m]
		var r := ind.recipe(String(e.recipe))
		if r.is_empty():
			continue
		var ins: Dictionary = r.inputs
		var keys2 := ins.keys()
		keys2.sort()
		for k in keys2:
			if not ind.can_accept(String(m), String(k)):
				continue
			var want := int(ins[k]) * 2 - int((e.inb as Dictionary).get(k, 0))
			if want <= 0:
				continue
			for st in stores:
				var have := _count_in(String(st), String(k)) - reserved_at(String(st), String(k))
				if ind.kind_of(String(st)) == "storage":
					have -= int((ind.ent[st].reserve as Dictionary).get(k, 0))
				if have > 0:
					return {"phase": "fetch", "src": String(st), "dst": String(m), "item": String(k), "n": mini(mini(have, want), cap), "t_ms": 0,
						"need_ms": _walk_ms(String(st), String(m))}
	return {}


func _count_in(sid: String, item: String) -> int:
	match ind.kind_of(sid):
		"storage":
			return (ind.ent[sid].inv as Inventory).count(item)
		"legacy_storage":
			return (ind.outpost.structures[sid].storage as Inventory).count(item)
		"machine":
			return int((ind.ent[sid].outb as Dictionary).get(item, 0))
	return 0


func step(dt: int) -> void:
	if comp == null or compx == null:
		return
	for uid in _ids():
		_worker_step(String(uid), dt)


func _worker_step(uid: String, dt: int) -> void:
	var w: Dictionary = workers[uid]
	var c := comp.find(uid)
	w.boost_pm = 0
	if c.is_empty() or bool(c.permanent_death_status):
		_drop_task(w)
		w.state = "No Accessible Target"
		return
	if String(c.active_status) == CompanionState.STATUS_DOWNED:
		_drop_task(w)
		w.state = "Downed"
		return
	if String(c.active_status) != CompanionState.STATUS_WORKER:
		# Taken out of work elsewhere (e.g. set active): pause, keep the carry.
		_drop_task(w)
		w.state = "Resting"
		return
	var home := _home(uid)
	if home.is_empty():
		_drop_task(w)
		w.state = "No Accessible Target"
		return
	if int(c.hunger) <= 15 and not compx._eat(c) and int(c.hunger) == 0:
		w.state = "Hungry"
		return
	var job := String(ROLES[String(w.role)])
	var cost := compx._stamina_cost(c, job)
	if String(w.state) == "Resting":
		if int(c.stamina) < int(comp.stamina_max(c) * 0.6):
			return
		w.state = "Working"
	if int(c.stamina) < cost:
		w.state = "Resting"
		return
	var eff := comp.work_efficiency(c)
	match String(w.role):
		"operator":
			var m := String(w.site)
			if m == "" or ind.kind_of(m) != "machine":
				w.state = "No Accessible Target"
				return
			var ms := ind.machine_status(m)
			if ms in ["Waiting for Input", "No Recipe", "Output Full", "Disabled", "Research Locked", "Idle"]:
				w.state = "Waiting for Materials" if ms == "Waiting for Input" else ("Storage Full" if ms == "Output Full" else "Waiting for Materials")
				# Still standing by the machine: boost applies as soon as it can run.
				w.boost_pm = _operator_pm(m, eff)
				return
			w.boost_pm = _operator_pm(m, eff)
			w.state = "Working"
			_spend(uid, w, c, dt, cost, 30000)
		"researcher":
			if ind.research_active == "" or String(w.site) == "" or ind.satisfaction(String(w.site)) <= 0:
				w.state = "Power Offline" if ind.research_active != "" else "Waiting for Materials"
				return
			w.boost_pm = int(300.0 * eff)
			w.state = "Researching"
			_spend(uid, w, c, dt, cost, 30000)
		"supplier":
			var st := String(w.site)
			if st == "" or ind.kind_of(st) != "storage":
				w.state = "No Accessible Target"
				return
			if int(w.carry_n) > 0:
				while int(w.carry_n) > 0 and ind.accept(st, String(w.carry_item)):
					w.carry_n = int(w.carry_n) - 1
				if int(w.carry_n) > 0:
					w.state = "Storage Full"
					return
				w.carry_item = ""
			var cycle := int(compx.job_def("miner").get("cycle_s", 40)) * 1000
			w.progress_ms = int(w.progress_ms) + int(float(dt) * eff)
			w.state = "Working"
			if int(w.progress_ms) >= cycle:
				w.progress_ms = int(w.progress_ms) - cycle
				var ys: Array = compx.job_def("miner").get("yields", ["ore_cyan"])
				var it := String(ys[int(w.cycles) % maxi(1, ys.size())])
				w.carry_item = it
				w.carry_n = 2 if comp.perks_of(c).has("rich_vein") else 1
				while int(w.carry_n) > 0 and ind.accept(st, it):
					w.carry_n = int(w.carry_n) - 1
				if int(w.carry_n) == 0:
					w.carry_item = ""
				w.cycles = int(w.cycles) + 1
				c.stamina = int(c.stamina) - cost
				comp.add_xp(uid, int((compx.tune("xp", {}) as Dictionary).get("work_cycle", 20)), "")
		"hauler":
			_haul(uid, w, c, dt, cost, eff)


func _operator_pm(m: String, eff: float) -> int:
	# Powered: +35% x efficiency. Unpowered: a hand-cranked 40% x efficiency.
	if ind.satisfaction(m) > 0:
		return int(350.0 * eff)
	return int(400.0 * eff)


func _spend(uid: String, w: Dictionary, c: Dictionary, dt: int, cost: int, per_ms: int) -> void:
	w.progress_ms = int(w.progress_ms) + dt
	if int(w.progress_ms) >= per_ms:
		w.progress_ms = int(w.progress_ms) - per_ms
		c.stamina = maxi(0, int(c.stamina) - cost)
		w.cycles = int(w.cycles) + 1
		comp.add_xp(uid, int((compx.tune("xp", {}) as Dictionary).get("work_cycle", 20)), "")


func _haul(uid: String, w: Dictionary, c: Dictionary, dt: int, cost: int, eff: float) -> void:
	# Leftover carry first (a full target keeps it carried, never lost).
	if int(w.carry_n) > 0 and (w.task as Dictionary).is_empty():
		var put := _store_near(uid, String(w.carry_item), int(w.carry_n))
		w.carry_n = int(w.carry_n) - put
		if int(w.carry_n) > 0:
			w.state = "Storage Full"
			return
		w.carry_item = ""
	var t: Dictionary = w.task
	if t.is_empty():
		t = _find_task(uid)
		if t.is_empty():
			w.state = "Waiting for Materials"
			return
		_reserve(String(t.src), String(t.item), int(t.n))
		w.task = t
	t.t_ms = int(t.t_ms) + int(float(dt) * eff)
	w.state = "Transporting"
	if int(t.t_ms) < int(t.need_ms):
		return
	if String(t.phase) == "fetch":
		_reserve(String(t.src), String(t.item), -int(t.n))
		var got := 0
		while got < int(t.n) and ind.outpost.structures.has(String(t.src)) and _take_one(String(t.src), String(t.item)):
			got += 1
		if got == 0:
			w.task = {}
			w.state = "Waiting for Materials"
			return
		w.carry_item = String(t.item)
		w.carry_n = got
		t.phase = "deliver"
		t.t_ms = 0
		t.need_ms = _walk_ms(String(t.src), String(t.dst)) if ind.outpost.structures.has(String(t.dst)) else 1500
		return
	# Deliver.
	var dst := String(t.dst)
	while int(w.carry_n) > 0 and ind.outpost.structures.has(dst) and ind.accept(dst, String(w.carry_item)):
		w.carry_n = int(w.carry_n) - 1
	if int(w.carry_n) == 0:
		w.carry_item = ""
	w.task = {}
	c.stamina = maxi(0, int(c.stamina) - cost)
	w.cycles = int(w.cycles) + 1
	comp.add_xp(uid, int((compx.tune("xp", {}) as Dictionary).get("work_cycle", 20)), "")


## Take one item for a hauler (its reservation is already released for this pick).
func _take_one(sid: String, item: String) -> bool:
	if ind.kind_of(sid) == "storage":
		var inv: Inventory = ind.ent[sid].inv
		if inv.count(item) - reserved_at(sid, item) <= 0:
			return false
		inv.remove({item: 1})
		return true
	return ind.take(sid, item)


# --- Save ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out := {}
	for uid in _ids():
		out[uid] = (workers[uid] as Dictionary).duplicate(true)
	return out


func load_dict(d: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	if not d is Dictionary:
		errs.append("industry_4m.labor: bad block")
		return errs
	var rebuilt := {}
	var res := {}
	for uid in d:
		var v: Variant = d[uid]
		var c: Dictionary = comp.find(String(uid)) if comp != null else {}
		if not v is Dictionary or c.is_empty():
			errs.append("industry_4m.labor.%s: unknown creature" % String(uid))
			continue
		var w: Dictionary = v
		for k in ["role", "site", "state", "progress_ms", "carry_item", "carry_n", "task", "cycles", "boost_pm"]:
			if not w.has(k):
				errs.append("industry_4m.labor.%s: missing %s" % [String(uid), k])
		if not errs.is_empty():
			continue
		if not ROLES.has(String(w.role)) or not STATES.has(String(w.state)) or String(c.get("job", "")) != String(ROLES[String(w.role)]):
			errs.append("industry_4m.labor.%s: bad role/state" % String(uid))
			continue
		if compx != null and compx.jobs.has(String(uid)):
			errs.append("industry_4m.labor.%s: also has a habitat job" % String(uid))
			continue
		for k in ["progress_ms", "carry_n", "cycles", "boost_pm"]:
			if not IndustryState._is_int(w[k]) or int(w[k]) < 0:
				errs.append("industry_4m.labor.%s: %s must be a whole number" % [String(uid), k])
		if int(w.carry_n) > 0 and ind.db != null and not ind.db.has_item(String(w.carry_item)):
			errs.append("industry_4m.labor.%s: unknown carried item" % String(uid))
		if String(w.site) != "" and not ind.outpost.structures.has(String(w.site)):
			errs.append("industry_4m.labor.%s: site missing" % String(uid))
		var t: Variant = w.task
		if not t is Dictionary:
			errs.append("industry_4m.labor.%s: bad task" % String(uid))
			continue
		var nw := w.duplicate(true)
		if not (t as Dictionary).is_empty():
			for k in ["phase", "src", "dst", "item", "n", "t_ms", "need_ms"]:
				if not (t as Dictionary).has(k):
					errs.append("industry_4m.labor.%s: task missing %s" % [String(uid), k])
			if errs.is_empty():
				if not String(t.phase) in ["fetch", "deliver"] or not ind.outpost.structures.has(String(t.src)) or not ind.outpost.structures.has(String(t.dst)):
					errs.append("industry_4m.labor.%s: bad task target" % String(uid))
				for k in ["n", "t_ms", "need_ms"]:
					if not IndustryState._is_int(t[k]) or int(t[k]) < 0:
						errs.append("industry_4m.labor.%s: task %s must be whole" % [String(uid), k])
				if errs.is_empty():
					var nt: Dictionary = (t as Dictionary).duplicate()
					for k in ["n", "t_ms", "need_ms"]:
						nt[k] = int(t[k])
					nw["task"] = nt
					if String(t.phase) == "fetch":
						var rk := String(t.src) + "|" + String(t.item)
						res[rk] = int(res.get(rk, 0)) + int(t.n)
		for k in ["progress_ms", "carry_n", "cycles", "boost_pm"]:
			nw[k] = int(w[k])
		rebuilt[String(uid)] = nw
	if errs.is_empty():
		workers = rebuilt
		reserved = res
	return errs
