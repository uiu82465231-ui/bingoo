class_name CompanionAdvanced
extends RefCounted
## Phase 4L-II rules (no nodes): creature habitats, base labor (9 jobs), the
## feeding station's food stock, saddles/mount checks and research. Works on
## top of CompanionState (`comp`, the roster) and OutpostState (`outpost`,
## the built modules). SaveV3 block `companions_4l2` (optional: a 4L save
## without it loads with empty habitats and no jobs).
##
## Time is whole milliseconds. A job keeps logical state only (no scene
## nodes), so it runs while its chunk is unloaded, like Outpost machines.
## Everything a job moves is taken from one inventory and put into another in
## the same step: nothing is created twice or lost when storage is full.

const HABITAT_MODULES := ["feeding_station", "companion_rest_pad", "creature_habitat", "breeding_habitat",
	"advanced_incubator", "creature_medical_station"]
## What a job shows (Work UI / HUD / labels above the worker).
const JOB_STATES := ["Working", "Transporting", "Resting", "Hungry", "Waiting for Materials", "Storage Full",
	"No Accessible Target", "Power Offline", "No Habitat", "Guarding", "Researching"]
const UNIVERSAL_FOOD := ["creature_feed_pellet", "fruit_forest", "lumina_sap"]

var comp: CompanionState
var outpost: OutpostState
var reg: CreatureRegistry
var db: ContentDB
var habitats: Dictionary = {}     # structure id -> {"food": Inventory (feeding station), "assigned": [uid]}
var jobs: Dictionary = {}         # uid -> {job, site, state, progress_ms, carry_item, carry_count, yield_idx}
var research_points := 0
var _min_acc_ms := 0              # runtime: per-minute habitat effects


func _init(p_comp: CompanionState, p_outpost: OutpostState, p_db: ContentDB = null) -> void:
	comp = p_comp
	outpost = p_outpost
	reg = comp.reg
	db = p_db


func reset() -> void:
	habitats = {}
	jobs = {}
	research_points = 0
	_min_acc_ms = 0


func tune(key: String, fallback: Variant) -> Variant:
	return reg.tune(key, fallback)


func job_def(job: String) -> Dictionary:
	return (reg.data.get("base_jobs", {}) as Dictionary).get(job, {})


func habitat_def(mid: String) -> Dictionary:
	return (reg.data.get("habitat_modules", {}) as Dictionary).get(mid, {})


# --- Structures -------------------------------------------------------------------------

func structures_of(mid: String, layer := "") -> Array:
	var out: Array = []
	var ids := outpost.structures.keys()
	ids.sort()
	for sid in ids:
		var s: Dictionary = outpost.structures[sid]
		if String(s.module_id) == mid and (layer == "" or String(s.get("layer_id", "surface")) == layer):
			out.append(s)
	return out


func has_module(mid: String) -> bool:
	return not structures_of(mid).is_empty()


func built_modules() -> Array:
	var out: Array = []
	for sid in outpost.structures:
		var mid := String(outpost.structures[sid].module_id)
		if not out.has(mid):
			out.append(mid)
	return out


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _near(anchor: Dictionary, mids: Array, radius: float) -> Array:
	var out: Array = []
	var lid := String(anchor.get("layer_id", "surface"))
	var ids := outpost.structures.keys()
	ids.sort()
	for sid in ids:
		var s: Dictionary = outpost.structures[sid]
		if mids.has(String(s.module_id)) and String(s.get("layer_id", "surface")) == lid \
				and _flat(s.position, anchor.position) <= radius + 0.01:
			out.append(s)
	return out


## Habitat environment: by layer, aquatic on the surface when a Water
## Condenser stands within its radius.
func habitat_kind(sid: String) -> String:
	if not outpost.structures.has(sid):
		return ""
	var s: Dictionary = outpost.structures[sid]
	var lid := String(s.get("layer_id", "surface"))
	var kind := String({"surface": "forest", "underground_l1": "cavern", "underground_l2": "cavern", "underground_l3": "aquatic",
		"underground_l4": "thermal", "underground_l5": "cavern"}.get(lid, "forest"))
	if kind == "forest" and not _near(s, ["water_condenser"], float(habitat_def("creature_habitat").get("radius_m", 9.0))).is_empty():
		return "forest+aquatic"
	return kind


func _rec(sid: String) -> Dictionary:
	if not habitats.has(sid):
		var cap := int(habitat_def("feeding_station").get("food_slots", 4))
		habitats[sid] = {"food": Inventory.new(db, cap), "assigned": []}
	return habitats[sid]


## Drop records of dismantled structures; their creatures go back to the ship.
func sync_structures() -> void:
	for sid in habitats.keys():
		if not outpost.structures.has(sid):
			for uid in habitats[sid].assigned:
				var c := comp.find(String(uid))
				if not c.is_empty():
					c.assigned_habitat = "ship"
			habitats.erase(sid)
	for c in comp.roster:
		var home := String(c.get("assigned_habitat", "ship"))
		if home != "ship" and (bool(c.permanent_death_status) or not outpost.structures.has(home)):
			unassign_habitat(String(c.unique_creature_id))
	for uid in jobs.keys():
		var j: Dictionary = jobs[uid]
		var c := comp.find(String(uid))
		if c.is_empty() or bool(c.permanent_death_status) or String(c.active_status) not in [CompanionState.STATUS_WORKER, CompanionState.STATUS_DOWNED]:
			# Recalled, stored, set active or dead: the job ends (carried goods go to storage first).
			if int(j.carry_count) > 0 and not c.is_empty():
				_drop_carry(String(uid), j)
			jobs.erase(uid)
			if not c.is_empty():
				c.job = ""
		elif String(j.site) != "" and not outpost.structures.has(String(j.site)):
			j.site = ""
			j.state = "No Accessible Target"


# --- Habitat assignment -----------------------------------------------------------------

func capacity_of(sid: String) -> int:
	return int(habitat_def("creature_habitat").get("capacity", 4))


func assign_habitat(uid: String, sid: String) -> String:
	var c := comp.find(uid)
	if c.is_empty() or bool(c.permanent_death_status):
		return "No such creature"
	if not outpost.structures.has(sid) or String(outpost.structures[sid].module_id) != "creature_habitat":
		return "Choose a built Creature Habitat"
	var rec := _rec(sid)
	if (rec.assigned as Array).has(uid):
		return ""
	if (rec.assigned as Array).size() >= capacity_of(sid):
		return "Habitat full (%d/%d)" % [(rec.assigned as Array).size(), capacity_of(sid)]
	unassign_habitat(uid)
	(rec.assigned as Array).append(uid)
	c.assigned_habitat = sid
	comp.note_history(c, "Moved to habitat %s" % sid)
	return ""


func unassign_habitat(uid: String) -> void:
	for sid in habitats:
		(habitats[sid].assigned as Array).erase(uid)
	var c := comp.find(uid)
	if not c.is_empty():
		c.assigned_habitat = "ship"


func home_of(uid: String) -> Dictionary:
	var c := comp.find(uid)
	var sid := String(c.get("assigned_habitat", "ship"))
	return outpost.structures.get(sid, {}) if sid != "ship" else {}


## Does this creature's home suit its species (forest / cavern / aquatic / thermal)?
func comfortable(uid: String) -> bool:
	var c := comp.find(uid)
	var home := home_of(uid)
	if c.is_empty() or home.is_empty():
		return false
	var need := String(reg.species(String(c.species_id)).get("habitat_kind", "forest"))
	var have := habitat_kind(String(home.id))
	return have.split("+").has(need)


# --- Feeding station --------------------------------------------------------------------

func is_food(item_id: String) -> bool:
	if UNIVERSAL_FOOD.has(item_id):
		return true
	for sid in reg.species_ids():
		if String(reg.species(sid).get("preferred_food", "")) == item_id:
			return true
	return false


## E at a Feeding Station: every food stack in the bag goes in (as room allows).
func stock_food(sid: String, bag: Inventory) -> Dictionary:
	if not outpost.structures.has(sid) or String(outpost.structures[sid].module_id) != "feeding_station":
		return {"ok": false, "moved": 0, "reason": "Not a Feeding Station"}
	var food: Inventory = _rec(sid).food
	var moved := 0
	for st in bag.stacks.duplicate(true):
		var iid := String(st.item_id)
		if not is_food(iid):
			continue
		var put := mini(int(st.count), food.space_for(iid))
		if put > 0:
			bag.remove({iid: put})
			food.add(iid, put)
			moved += put
	if moved == 0:
		return {"ok": false, "moved": 0, "reason": "No creature food in the bag (preferred foods, fruit, sap or feed pellets)" if food.total() < food.slots * 99 else "Feeding Station full"}
	return {"ok": true, "moved": moved, "reason": ""}


## The creature eats from a feeding station within reach of its home (its
## preferred food first). Returns true when it ate.
func _eat(c: Dictionary) -> bool:
	var home := home_of(String(c.unique_creature_id))
	var anchor: Dictionary = home if not home.is_empty() else {}
	var stations: Array = []
	if anchor.is_empty():
		return false
	stations = _near(anchor, ["feeding_station"], float(habitat_def("feeding_station").get("radius_m", 9.0)))
	var pref := String(reg.species(String(c.species_id)).get("preferred_food", ""))
	for st in stations:
		var food: Inventory = _rec(String(st.id)).food
		var pick := ""
		if pref != "" and food.count(pref) > 0:
			pick = pref
		else:
			for it in food.stacks:
				pick = String(it.item_id)
				break
		if pick != "":
			food.remove({pick: 1})
			var refill := int(tune("feed_station_hunger_refill", 40)) * (1 if pick == pref or pick == "creature_feed_pellet" else 1)
			c.hunger = clampi(int(c.hunger) + refill, 0, 100)
			if pick == pref:
				comp.add_bond(String(c.unique_creature_id), 1)
			return true
	return false


# --- Jobs (Creature Labor) --------------------------------------------------------------

func can_do(uid: String, job: String) -> bool:
	var c := comp.find(uid)
	return not c.is_empty() and comp.jobs_of(c).has(job)


## Assign a base job. The creature must live in a Creature Habitat (its work
## area) and be free: not following, breeding, downed or dead.
func assign_job(uid: String, job: String) -> String:
	var c := comp.find(uid)
	if c.is_empty():
		return "No such creature"
	if not CompanionState.BASE_JOBS.has(job):
		return "Unknown job"
	if bool(c.permanent_death_status):
		return "This creature has died"
	var st := String(c.active_status)
	if st == CompanionState.STATUS_DOWNED:
		return "It is downed: revive it first"
	if st == CompanionState.STATUS_BREEDING:
		return "It is in the Breeding Habitat"
	if st == CompanionState.STATUS_ACTIVE:
		return "Recall it first: an active companion cannot work"
	if String(c.get("job", "")) != "" and not jobs.has(uid):
		return "It works in the factory (Industrial > Workers): recall it first"
	if not can_do(uid, job):
		return "%s cannot work as %s" % [comp.form_name(c), String(job_def(job).get("label", job))]
	if home_of(uid).is_empty():
		return "Assign it to a Creature Habitat first (its work area)"
	c.active_status = CompanionState.STATUS_WORKER
	c.assigned_role = ""
	c.job = job
	jobs[uid] = {"job": job, "site": "", "state": "Working", "progress_ms": 0, "carry_item": "", "carry_count": 0, "yield_idx": 0}
	comp.note_history(c, "Job: %s" % String(job_def(job).get("label", job)))
	_pick_site(uid)
	return ""


func cancel_job(uid: String) -> String:
	if not jobs.has(uid):
		return "No job to cancel"
	var j: Dictionary = jobs[uid]
	var c := comp.find(uid)
	# Whatever it carries goes back to a storage, else stays carried (never lost).
	if int(j.carry_count) > 0:
		_drop_carry(uid, j)
	jobs.erase(uid)
	if not c.is_empty():
		c.job = ""
		if String(c.active_status) == CompanionState.STATUS_WORKER:
			c.active_status = CompanionState.STATUS_RESTING
	return ""


func job_state(uid: String) -> String:
	return String(jobs.get(uid, {}).get("state", ""))


func _work_radius() -> float:
	return float(tune("work_radius_m", 14.0))


## Work site (the structure the creature walks to). Same layer as its home,
## within the work radius.
func _pick_site(uid: String) -> void:
	var j: Dictionary = jobs[uid]
	var home := home_of(uid)
	if home.is_empty():
		j.site = ""
		j.state = "No Habitat"
		return
	var target := String(job_def(String(j.job)).get("target", "field_storage"))
	var mids: Array = OutpostState.PROCESSOR_MODULES if target == "processor" else [target]
	var near := _near(home, mids, _work_radius())
	j.site = String(near[0].id) if not near.is_empty() else ""
	if j.site == "":
		j.state = "No Accessible Target"


func _storages(home: Dictionary) -> Array:
	return _near(home, ["field_storage", "underground_shelter", "emergency_supply_locker"], _work_radius())


func _store(home: Dictionary, item: String, count: int) -> int:
	var left := count
	for st in _storages(home):
		var box: Inventory = st.storage
		var put := mini(left, box.space_for(item))
		if put > 0:
			box.add(item, put)
			left -= put
		if left <= 0:
			break
	return count - left


func _drop_carry(uid: String, j: Dictionary) -> void:
	var home := home_of(uid)
	if home.is_empty():
		return
	var put := _store(home, String(j.carry_item), int(j.carry_count))
	j.carry_count = int(j.carry_count) - put
	if int(j.carry_count) <= 0:
		j.carry_item = ""
		j.carry_count = 0


func _carry_cap(c: Dictionary) -> int:
	return int(tune("carry_per_trip_plus", 4)) if comp.perks_of(c).has("carry_plus") else int(tune("carry_per_trip", 2))


func _stamina_cost(c: Dictionary, job: String) -> int:
	return maxi(1, int(round(float(job_def(job).get("stamina", 8)) * (1.0 + comp._trait_sum(c, "work_stamina")))))


## Advance every job by dt_ms. Returns events: [{uid, job, kind, item_id, count}].
func tick_ms(dt_ms: int) -> Array:
	var ev: Array = []
	if dt_ms <= 0:
		return ev
	sync_structures()
	_habitat_minutes(dt_ms)
	var uids := jobs.keys()
	uids.sort()
	for uid in uids:
		var j: Dictionary = jobs[uid]
		var c := comp.find(String(uid))
		if c.is_empty() or String(c.active_status) != CompanionState.STATUS_WORKER:
			continue
		var home := home_of(String(uid))
		if home.is_empty():
			j.state = "No Habitat"
			continue
		# Hungry: eat from a feeding station, else stop.
		if int(c.hunger) <= 15 and not _eat(c) and int(c.hunger) == 0:
			j.state = "Hungry"
			continue
		var job := String(j.job)
		var cost := _stamina_cost(c, job)
		if String(j.state) == "Resting":
			if int(c.stamina) < int(comp.stamina_max(c) * 0.6):
				continue
			j.state = "Working"
		if String(j.site) == "" or not outpost.structures.has(String(j.site)):
			_pick_site(String(uid))
			if String(j.site) == "":
				continue
		match job:
			"guard":
				j.state = "Guarding"
				continue
			"processor_assistant":
				_assist(j, c, dt_ms, cost)
				continue
		var cycle := int(job_def(job).get("cycle_s", 30)) * 1000
		if cycle <= 0:
			continue
		# Carried goods first (a full storage keeps them carried, never lost).
		if int(j.carry_count) > 0 and job != "transporter":
			_drop_carry(String(uid), j)
			if int(j.carry_count) > 0:
				j.state = "Storage Full"
				continue
		j.progress_ms = int(j.progress_ms) + comp.work_units("job:" + String(uid), dt_ms, comp.work_efficiency(c))
		while int(j.progress_ms) >= cycle:
			if int(c.stamina) < cost:
				j.state = "Resting"
				j.progress_ms = mini(int(j.progress_ms), cycle)
				break
			var r := _cycle(String(uid), j, c, home)
			if not bool(r.done):
				j.progress_ms = mini(int(j.progress_ms), cycle)
				break
			j.progress_ms = int(j.progress_ms) - cycle
			c.stamina = int(c.stamina) - cost
			comp.add_xp(String(uid), int((tune("xp", {}) as Dictionary).get("work_cycle", 20)), "")
			ev.append({"uid": String(uid), "job": job, "kind": String(r.kind), "item_id": String(r.get("item_id", "")), "count": int(r.get("count", 0))})
	return ev


## One finished cycle of `job`. Returns {done, kind, item_id, count}; done
## false leaves the work pending (and the state says why).
func _cycle(uid: String, j: Dictionary, c: Dictionary, home: Dictionary) -> Dictionary:
	var job := String(j.job)
	var site: Dictionary = outpost.structures[String(j.site)]
	match job:
		"miner", "harvester", "lumber_worker":
			var yields: Array = job_def(job).get("yields", [])
			if yields.is_empty():
				return {"done": false}
			var item := String(yields[int(j.yield_idx) % yields.size()])
			var amount := 2 if comp.perks_of(c).has("rich_vein") or comp.perks_of(c).has("bumper_crop") else 1
			var put := _store(home, item, amount)
			if put < amount:
				j.carry_item = item
				j.carry_count = amount - put
			if put == 0:
				j.state = "Storage Full"
				return {"done": false}
			j.yield_idx = int(j.yield_idx) + 1
			j.state = "Working"
			return {"done": true, "kind": "produced", "item_id": item, "count": put}
		"water_carrier":
			if int(site.get("water_units", 0)) <= 0:
				j.state = "Waiting for Materials"
				return {"done": false}
			if _store(home, "water_clean", 1) == 0:
				j.state = "Storage Full"
				return {"done": false}
			site.water_units = int(site.water_units) - 1
			j.state = "Transporting"
			return {"done": true, "kind": "carried", "item_id": "water_clean", "count": 1}
		"farmer":
			for bed in _near(home, ["grow_bed"], _work_radius()):
				if int(bed.grow_stage) == 4 and int(bed.produce_pending) > 0:
					var prod := String(outpost.module_def("grow_bed").get("produce_item", "fruit_forest"))
					var put := _store(home, prod, int(bed.produce_pending))
					if put == 0:
						j.state = "Storage Full"
						return {"done": false}
					bed.produce_pending = int(bed.produce_pending) - put
					if int(bed.produce_pending) == 0:
						bed.grow_stage = 0
						bed.watered = false
						bed.grow_ms = 0
					j.state = "Working"
					return {"done": true, "kind": "harvested", "item_id": prod, "count": put}
				if int(bed.grow_stage) >= 1 and int(bed.grow_stage) < 4 and bed.watered != true:
					var w := outpost.water_grow_bed(String(bed.id), null)
					if bool(w.ok):
						j.state = "Working"
						return {"done": true, "kind": "watered", "item_id": "", "count": 0}
			j.state = "Waiting for Materials"
			return {"done": false}
		"transporter":
			return _transport(j, c, home)
		"research_assistant":
			research_points += 1
			j.state = "Researching"
			var promoted := ""
			if research_points % 3 == 0:
				var ids := reg.species_ids()
				ids.sort()
				for sid in ids:
					if comp.discovery_of(sid) == "observed":
						comp.discover(sid, "scanned")
						promoted = sid
						break
			return {"done": true, "kind": "research", "item_id": promoted, "count": 1}
	return {"done": false}


## Transporter: machine output -> storage first, else one recipe batch from
## the storages into a machine that has room (the machine's own recipe only).
func _transport(j: Dictionary, c: Dictionary, home: Dictionary) -> Dictionary:
	var machines := _near(home, OutpostState.PROCESSOR_MODULES, _work_radius())
	if machines.is_empty():
		j.state = "No Accessible Target"
		return {"done": false}
	var cap := _carry_cap(c)
	for m in machines:
		if int(m.output_units) > 0:
			var out_id := String(m.output_item)
			var take := mini(int(m.output_units), cap)
			var put := _store(home, out_id, take)
			if put > 0:
				m.output_units = int(m.output_units) - put
				j.state = "Transporting"
				return {"done": true, "kind": "collected", "item_id": out_id, "count": put}
	var storages := _storages(home)
	for m in machines:
		if int(m.input_batches) >= 4:
			continue
		var rec := outpost.machine_recipe(m)
		var need := {}
		for k in rec.get("inputs", {}):
			need[String(k)] = int(rec.inputs[k])
		if need.is_empty():
			continue
		var have := {}
		for iid: String in need:
			for st in storages:
				have[iid] = int(have.get(iid, 0)) + (st.storage as Inventory).count(iid)
		var ok := true
		for iid: String in need:
			ok = ok and int(have.get(iid, 0)) >= int(need[iid])
		if not ok:
			continue
		for iid: String in need:
			var left := int(need[iid])
			for st in storages:
				var take := mini(left, (st.storage as Inventory).count(iid))
				if take > 0:
					(st.storage as Inventory).remove({iid: take})
					left -= take
		m.input_batches = int(m.input_batches) + 1
		m.output_item = String(rec.get("output", m.output_item))
		j.state = "Transporting"
		return {"done": true, "kind": "fed", "item_id": String(rec.get("output", "")), "count": 1}
	var any_full := true
	for st in storages:
		any_full = any_full and (st.storage as Inventory).stacks.size() >= (st.storage as Inventory).slots
	j.state = "Storage Full" if storages.size() > 0 and any_full and _has_output(machines) else "Waiting for Materials"
	return {"done": false}


func _has_output(machines: Array) -> bool:
	for m in machines:
		if int(m.output_units) > 0:
			return true
	return false


## Processor Assistant: speeds its machine while the machine runs on power.
func _assist(j: Dictionary, c: Dictionary, dt_ms: int, cost: int) -> void:
	var m: Dictionary = outpost.structures[String(j.site)]
	if int(m.get("input_batches", 0)) <= 0:
		j.state = "Waiting for Materials"
		return
	var req_pwr := bool(outpost.module_def(String(m.module_id)).get("requires_power", true))
	if req_pwr and m.get("powered", false) != true:
		j.state = "Power Offline"
		return
	if int(c.stamina) < cost:
		j.state = "Resting"
		return
	var speed := float(job_def("processor_assistant").get("speedup", 0.35)) * comp.work_efficiency(c)
	m.progress_ms = int(m.progress_ms) + comp.work_units("assist:" + String(c.unique_creature_id), dt_ms, speed)
	j.progress_ms = int(j.progress_ms) + dt_ms
	if int(j.progress_ms) >= 30000:
		j.progress_ms = int(j.progress_ms) - 30000
		c.stamina = int(c.stamina) - cost
	j.state = "Working"


# --- Habitat effects per minute -----------------------------------------------------------

func _habitat_minutes(dt_ms: int) -> void:
	_min_acc_ms += dt_ms
	var rest_mult := float(habitat_def("companion_rest_pad").get("stamina_regen_mult", 2.0))
	while _min_acc_ms >= 60000:
		_min_acc_ms -= 60000
		for c in comp.roster:
			if bool(c.permanent_death_status):
				continue
			var uid := String(c.unique_creature_id)
			var home := home_of(uid)
			if home.is_empty():
				continue
			var st := String(c.active_status)
			if st == CompanionState.STATUS_RESTING or st == CompanionState.STATUS_WORKER:
				if int(c.hunger) <= 40:
					_eat(c)
				if comfortable(uid):
					comp.add_bond(uid, int(tune("habitat_bond_per_min", 1)))
					if comp.fed_for_care(c):
						c.morale = mini(100, int(c.morale) + 1)
				else:
					c.morale = maxi(0, int(c.morale) - 1)
				if st == CompanionState.STATUS_RESTING and not _near(home, ["companion_rest_pad"], float(habitat_def("companion_rest_pad").get("radius_m", 6.0))).is_empty():
					c.stamina = mini(comp.stamina_max(c), int(c.stamina) + int(60.0 * float(tune("stamina_regen_per_s", 4.0)) * (rest_mult - 1.0)))
				if not _near(home, ["creature_medical_station"], float(habitat_def("creature_medical_station").get("radius_m", 8.0))).is_empty():
					c.health = mini(comp.max_health(c), int(c.health) + maxi(1, comp.max_health(c) / 5))


## Runtime effects of built habitat modules (no save data): breeding, the
## advanced incubator's two extra slots and its aquatic/thermal modules.
func apply_module_effects() -> void:
	comp.outpost_modules = built_modules()
	var want := int(tune("incubator_base_slots", 2)) + (int(habitat_def("advanced_incubator").get("extra_slots", 2)) if comp.outpost_modules.has("advanced_incubator") else 0)
	var slots: Array = comp.incubator.slots
	while slots.size() < want:
		slots.append(null)
	# Shrink only through empty slots: an egg is never thrown away.
	while slots.size() > want and slots[slots.size() - 1] == null:
		slots.pop_back()


# --- Medical station -------------------------------------------------------------------

## E at the Medical Station: revives every DOWNED creature (not the dead) and
## heals the roster, for 1 Lumina sap (bag). Returns {ok, healed, revived, reason}.
func treat_all(bag: Inventory) -> Dictionary:
	var revived := 0
	var healed := 0
	for c in comp.roster:
		if bool(c.permanent_death_status):
			continue
		if String(c.active_status) == CompanionState.STATUS_DOWNED or int(c.health) < comp.max_health(c):
			healed += 1
	if healed == 0:
		return {"ok": false, "healed": 0, "revived": 0, "reason": "Every creature is healthy"}
	if bag.count("lumina_sap") < 1:
		return {"ok": false, "healed": 0, "revived": 0, "reason": "Need 1 Lumina sap for the treatment"}
	bag.remove({"lumina_sap": 1})
	for c in comp.roster:
		if bool(c.permanent_death_status):
			continue
		if String(c.active_status) == CompanionState.STATUS_DOWNED:
			comp.revive(String(c.unique_creature_id))
			revived += 1
		c.health = comp.max_health(c)
	return {"ok": true, "healed": healed, "revived": revived, "reason": ""}


## A Creature Medkit revives a DOWNED creature in the field to 75 % HP.
func use_medkit(uid: String, bag: Inventory) -> String:
	var c := comp.find(uid)
	if c.is_empty() or String(c.active_status) != CompanionState.STATUS_DOWNED:
		return "Only a downed creature needs a medkit"
	if bag.count("creature_medkit") < 1:
		return "No Creature Medkit in the bag"
	bag.remove({"creature_medkit": 1})
	var r := comp.revive(uid)
	if r != "":
		bag.add("creature_medkit", 1)
		return r
	c.health = maxi(1, int(round(float(comp.max_health(c)) * float(tune("medkit_revive_hp_fraction", 0.75)))))
	return ""


# --- Saddles and mounts -------------------------------------------------------------------

func saddle_types(saddle: String) -> Array:
	return ((reg.data.get("mount_gear", {}) as Dictionary).get(saddle, {}) as Dictionary).get("types", [])


func equip_saddle(uid: String, saddle: String, bag: Inventory) -> String:
	var c := comp.find(uid)
	if c.is_empty():
		return "No such creature"
	var m := comp.mount_of(c)
	if m.is_empty():
		return "%s cannot be ridden (evolve a mount branch)" % comp.form_name(c)
	if not saddle_types(saddle).has(String(m.type)):
		return "A %s mount needs the %s" % [String(m.type), "Aquatic Saddle" if String(m.type) == "aquatic" else "Riding Saddle"]
	if bag.count(saddle) < 1:
		return "No %s in the bag" % String(db.item(saddle).get("name", saddle)) if db else "No saddle"
	if String(c.saddle) != "":
		if bag.space_for(String(c.saddle)) < 1:
			return "Make room in the bag for the old saddle"
		bag.add(String(c.saddle), 1)
	bag.remove({saddle: 1})
	c.saddle = saddle
	return ""


func unequip_saddle(uid: String, bag: Inventory) -> String:
	var c := comp.find(uid)
	if c.is_empty() or String(c.saddle) == "":
		return "No saddle fitted"
	if bag.space_for(String(c.saddle)) < 1:
		return "Bag full"
	bag.add(String(c.saddle), 1)
	c.saddle = ""
	return ""


## Can the explorer ride this creature now? ctx: {region, underwater}
func mount_check(uid: String, ctx: Dictionary = {}) -> Dictionary:
	var c := comp.find(uid)
	if c.is_empty():
		return {"ok": false, "reason": "No such creature"}
	if bool(c.permanent_death_status) or String(c.active_status) == CompanionState.STATUS_DOWNED:
		return {"ok": false, "reason": "It cannot carry you now"}
	var m := comp.mount_of(c)
	if m.is_empty():
		return {"ok": false, "reason": "%s cannot be ridden" % comp.form_name(c)}
	if String(c.saddle) == "" or not saddle_types(String(c.saddle)).has(String(m.type)):
		return {"ok": false, "reason": "Fit a %s first" % ("Aquatic Saddle" if String(m.type) == "aquatic" else "Riding Saddle")}
	if int(c.stamina) < int(tune("mount_min_stamina", 10)):
		return {"ok": false, "reason": "Too tired to carry you"}
	var region := String(ctx.get("region", "surface"))
	if String(m.type) == "cave" and not region.begins_with("underground") and region != "surface":
		return {"ok": false, "reason": "A cave mount stays on solid ground"}
	if bool(ctx.get("underwater", false)) and not bool(m.get("dive", false)):
		return {"ok": false, "reason": "Surface first: this mount cannot dive"}
	var env := comp.env_check(uid, region)
	if not bool(env.get("ok", true)):
		return {"ok": false, "reason": "It needs gear here: %s" % ", ".join(env.get("missing_names", []))}
	return {"ok": true, "reason": "", "type": String(m.type), "speed": float(m.speed), "stamina_per_s": float(m.get("stamina_per_s", 2.0)),
		"aquatic": bool(m.get("aquatic", false)), "dive": bool(m.get("dive", false))}


# --- SaveV3 "companions_4l2" ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var hab := {}
	var ids := habitats.keys()
	ids.sort()
	for sid in ids:
		hab[sid] = {"food": (habitats[sid].food as Inventory).to_array(), "assigned": (habitats[sid].assigned as Array).duplicate()}
	var jb := {}
	for uid in jobs:
		jb[uid] = (jobs[uid] as Dictionary).duplicate()
	return {"version": 1, "habitats": hab, "jobs": jb, "research_points": research_points}


## Strict: true and applied, or false and nothing changed. Call after the
## outpost and the roster were restored.
func restore(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for k in d:
		if not k in ["version", "habitats", "jobs", "research_points"]:
			return false
	if not (d.get("habitats") is Dictionary and d.get("jobs") is Dictionary and CompanionState._is_int(d.get("research_points", null))):
		return false
	var new_hab := {}
	var seen := {}
	for sid in d.habitats:
		var h = d.habitats[sid]
		if not (h is Dictionary and h.get("food") is Array and h.get("assigned") is Array):
			return false
		if not outpost.structures.has(String(sid)) or not HABITAT_MODULES.has(String(outpost.structures[String(sid)].module_id)):
			return false
		var inv := Inventory.new(db, int(habitat_def("feeding_station").get("food_slots", 4)))
		if not inv.load_array(h.food).is_empty():
			return false
		for uid in h.assigned:
			if comp.find(String(uid)).is_empty() or seen.has(String(uid)):
				return false
			seen[String(uid)] = true
		if (h.assigned as Array).size() > capacity_of(String(sid)):
			return false
		new_hab[String(sid)] = {"food": inv, "assigned": (h.assigned as Array).duplicate()}
	var new_jobs := {}
	for uid in d.jobs:
		var j = d.jobs[uid]
		var c := comp.find(String(uid))
		if c.is_empty() or not j is Dictionary or bool(c.permanent_death_status):
			return false
		for k in ["job", "site", "state", "progress_ms", "carry_item", "carry_count", "yield_idx"]:
			if not j.has(k):
				return false
		if not CompanionState.BASE_JOBS.has(String(j.job)) or String(c.get("job", "")) != String(j.job):
			return false
		if not JOB_STATES.has(String(j.state)):
			return false
		for k in ["progress_ms", "carry_count", "yield_idx"]:
			if not CompanionState._is_int(j[k]) or int(j[k]) < 0:
				return false
		if int(j.carry_count) > 0 and (db == null or not db.has_item(String(j.carry_item))):
			return false
		new_jobs[String(uid)] = {"job": String(j.job), "site": String(j.site), "state": String(j.state), "progress_ms": int(j.progress_ms),
			"carry_item": String(j.carry_item), "carry_count": int(j.carry_count), "yield_idx": int(j.yield_idx)}
	habitats = new_hab
	jobs = new_jobs
	research_points = int(d.research_points)
	return true
