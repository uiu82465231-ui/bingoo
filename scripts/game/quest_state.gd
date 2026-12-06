class_name QuestState
extends RefCounted
## Phase 4O Quest Manager (no nodes). SaveV3 optional block "quests_4o" (strict).
## Lifecycle: AVAILABLE -> ACCEPTED -> IN_PROGRESS -> COMPLETED -> CLAIMED, or FAILED
## (abandoned / a defend objective lost; a failed quest can be accepted again).
## A quest with no record is AVAILABLE when its prerequisites are CLAIMED and the
## faction tier is met, else LOCKED (not a saved state).
## Objective types (12): talk, deliver, collect, defeat, scan, explore, craft, build,
## capture, dungeon, defend, boss.
##   Event-driven (counted while the quest is active): talk, defeat, craft, capture, defend.
##   Predicate-driven (read from the world every poll, so old saves get credit):
##     collect / deliver (items in the bag; deliver consumes them on claim), scan,
##     explore, build, dungeon, boss, capture "any" (roster not empty), talk "lumen".
## Main-story and exploration quests are accepted automatically once unlocked; main
## quests without a delivery are claimed automatically when complete.

const AVAILABLE := "AVAILABLE"
const ACCEPTED := "ACCEPTED"
const IN_PROGRESS := "IN_PROGRESS"
const COMPLETED := "COMPLETED"
const CLAIMED := "CLAIMED"
const FAILED := "FAILED"
const LOCKED := "LOCKED"
const STORED := [ACCEPTED, IN_PROGRESS, COMPLETED, CLAIMED, FAILED]
const SAVE_KEYS := ["version", "records", "tracked"]
const REC_KEYS := ["status", "progress", "done", "cooldown_ms"]

var cdb: CivDB
## Owning GameState1B (wired by the host); predicates read it. Held weakly: state.quests -> this
## and this -> state would otherwise form a RefCounted cycle, so every replaced state (each load)
## stayed in memory with its whole world (see Phase2AState.host).
var gs:
	get:
		return _gs_ref.get_ref() if _gs_ref != null else null
	set(v):
		_gs_ref = weakref(v) if v != null else null
var _gs_ref: WeakRef
var records: Dictionary = {}  # qid -> {status, progress: Array[int], done: int, cooldown_ms: int}
var tracked := ""             # quest pinned on the HUD
var _events: Array = []       # runtime log for the scene: [{kind, qid}]


func _init(p_cdb: CivDB = null) -> void:
	cdb = p_cdb if p_cdb != null else CivDB.load_default()


func reset() -> void:
	records.clear()
	tracked = ""
	_events.clear()


func pop_events() -> Array:
	var e := _events
	_events = []
	return e


func def(qid: String) -> Dictionary:
	return cdb.quest(qid)


func status(qid: String) -> String:
	if records.has(qid):
		return String(records[qid].status)
	return AVAILABLE if is_unlocked(qid) else LOCKED


func is_claimed(qid: String) -> bool:
	return records.has(qid) and (String(records[qid].status) == CLAIMED or int(records[qid].done) > 0)


func is_active(qid: String) -> bool:
	return [ACCEPTED, IN_PROGRESS, COMPLETED].has(status(qid))


func is_unlocked(qid: String) -> bool:
	var q := def(qid)
	if q.is_empty():
		return false
	for r in q.get("requires", []):
		if not is_claimed(String(r)):
			return false
	var fac = q.get("faction")
	if fac != null and gs != null and gs.get("civ") != null:
		if not gs.civ.tier_at_least(String(fac), q.get("min_tier")):
			return false
	if q.get("category") == "repeatable" and records.has(qid) and int(records[qid].cooldown_ms) > 0:
		return false
	return true


func ids_in(category: String) -> Array:
	var out: Array = []
	for qid in cdb.quests():
		if category == "" or String(def(qid).get("category")) == category:
			out.append(qid)
	return out


func progress(qid: String) -> Array:
	if records.has(qid):
		return (records[qid].progress as Array).duplicate()
	var out: Array = []
	for _o in def(qid).get("objectives", []):
		out.append(0)
	return out


## Accept a quest (from an NPC or the journal). Returns {ok, reason?}.
func accept(qid: String) -> Dictionary:
	var q := def(qid)
	if q.is_empty():
		return {"ok": false, "reason": "Unknown quest"}
	var st := status(qid)
	if st == LOCKED:
		return {"ok": false, "reason": "Not available yet"}
	if st != AVAILABLE and st != FAILED:
		return {"ok": false, "reason": "Already %s" % st.to_lower().replace("_", " ")}
	var prog: Array = []
	for _o in q.get("objectives", []):
		prog.append(0)
	var done := int(records[qid].done) if records.has(qid) else 0
	records[qid] = {"status": ACCEPTED, "progress": prog, "done": done, "cooldown_ms": 0}
	if tracked == "" or not is_active(tracked):
		tracked = qid
	_events.append({"kind": "accepted", "qid": qid})
	poll()
	return {"ok": true}


## Abandon an active quest: it becomes FAILED and can be accepted again.
func fail(qid: String, reason := "abandoned") -> bool:
	if not [ACCEPTED, IN_PROGRESS, COMPLETED].has(status(qid)):
		return false
	records[qid].status = FAILED
	for i in (records[qid].progress as Array).size():
		records[qid].progress[i] = 0
	_events.append({"kind": "failed", "qid": qid, "reason": reason})
	return true


## A world event: (type, target, n). Advances event-driven objectives of active quests.
func event(kind: String, target: String, n := 1) -> void:
	for qid in records:
		var st := String(records[qid].status)
		if st != ACCEPTED and st != IN_PROGRESS:
			continue
		var objs: Array = def(qid).get("objectives", [])
		for i in objs.size():
			var o: Dictionary = objs[i]
			if String(o.type) != kind:
				continue
			if String(o.target) != target and String(o.target) != "any":
				continue
			records[qid].progress[i] = mini(int(o.count), int(records[qid].progress[i]) + n)
	poll()


## Defend objectives fail when a raid is lost.
func defend_lost() -> void:
	for qid in records.keys():
		for o in def(qid).get("objectives", []):
			if String(o.type) == "defend" and [ACCEPTED, IN_PROGRESS].has(status(qid)):
				fail(qid, "raid lost")
				break


func _predicate(o: Dictionary) -> int:
	if gs == null:
		return -1
	var t := String(o.target)
	var c := int(o.count)
	match String(o.type):
		"collect", "deliver":
			return mini(c, gs.bag.count(t))
		"talk":
			return c if t == "lumen" else -1
		"scan":
			if gs.comp != null:
				var dsc: String = String(gs.comp.discovery.get(t, "unknown")) if gs.comp.get("discovery") != null else "unknown"
				return c if ["scanned", "captured", "bonded", "evolved"].has(dsc) else -1
			return -1
		"explore":
			if gs.civ != null and gs.civ.is_discovered(t):
				return c
			if gs.get("dungeons") != null and gs.dungeons.is_discovered(t):
				return c
			return -1
		"build":
			if gs.get("defense") != null and gs.defense.count_built(t) > 0:
				return mini(c, gs.defense.count_built(t))
			if gs.outpost != null and gs.outpost.has_method("count_kind") and gs.outpost.count_kind(t) > 0:
				return mini(c, gs.outpost.count_kind(t))
			return -1
		"dungeon":
			return c if gs.get("dungeons") != null and gs.dungeons.is_cleared(t) else 0
		"boss":
			if t == "aethron":
				return c if gs.ug != null and gs.ug.aethron_defeated else 0
			if t == "nav_core":
				return c if gs.guardians != null and gs.guardians.nav_core_activated else 0
			return c if gs.guardians != null and gs.guardians.is_defeated(t) else 0
		"capture":
			if t == "any" and gs.comp != null and gs.comp.roster.size() > 0:
				return c
			return -1
	return -1


## Re-evaluate every quest: auto-accept, predicate progress, completion, auto-claim.
func poll() -> void:
	for qid in cdb.quests():
		var q := def(qid)
		var cat := String(q.get("category"))
		if not records.has(qid) and (cat == "main" or cat == "exploration") and is_unlocked(qid):
			var prog: Array = []
			for _o in q.get("objectives", []):
				prog.append(0)
			records[qid] = {"status": ACCEPTED, "progress": prog, "done": 0, "cooldown_ms": 0}
			_events.append({"kind": "accepted", "qid": qid})
			# The story leads: a new main step takes the tracker from side quests.
			if tracked == "" or not is_active(tracked) or (cat == "main" and String(def(tracked).get("category")) != "main"):
				tracked = qid
		if not records.has(qid):
			continue
		var st := String(records[qid].status)
		if st != ACCEPTED and st != IN_PROGRESS and st != COMPLETED:
			continue
		var objs: Array = q.get("objectives", [])
		var all_done := true
		var any := false
		for i in objs.size():
			var v := _predicate(objs[i])
			if v >= 0:
				records[qid].progress[i] = v if ["collect", "deliver", "dungeon", "boss"].has(String(objs[i].type)) \
					else maxi(int(records[qid].progress[i]), v)
			if int(records[qid].progress[i]) > 0:
				any = true
			if int(records[qid].progress[i]) < int(objs[i].count):
				all_done = false
		var ns := COMPLETED if all_done else (IN_PROGRESS if any else ACCEPTED)
		if ns != st:
			records[qid].status = ns
			if ns == COMPLETED:
				_events.append({"kind": "completed", "qid": qid})
		if ns == COMPLETED and cat == "main" and _auto_claimable(q):
			claim(qid)


func _auto_claimable(q: Dictionary) -> bool:
	for o in q.get("objectives", []):
		if String(o.type) == "deliver":
			return false
	return true


## Claim a completed quest: deliveries leave the bag, rewards arrive. Atomic.
func claim(qid: String) -> Dictionary:
	if status(qid) != COMPLETED or gs == null:
		return {"ok": false, "reason": "Not complete"}
	var q := def(qid)
	var need := {}
	for o in q.get("objectives", []):
		if String(o.type) == "deliver":
			need[String(o.target)] = int(need.get(String(o.target), 0)) + int(o.count)
	for iid in need:
		if gs.bag.count(iid) < int(need[iid]):
			return {"ok": false, "reason": "Bring %d %s" % [int(need[iid]), String(gs.db.item(iid).get("name", iid))]}
	var rw: Dictionary = q.get("reward", {})
	# Reward items must fit after the deliveries leave: test on a copy of the bag.
	var test_bag: Inventory = Inventory.new(gs.db, gs.bag.slots)
	test_bag.load_array(gs.bag.to_array())
	if not need.is_empty():
		test_bag.remove(need)
	for it in rw.get("items", []):
		if test_bag.add(String(it.item_id), int(it.count)) != 0:
			return {"ok": false, "reason": "Bag full: make room for the reward"}
	if not need.is_empty() and not gs.bag.remove(need):
		return {"ok": false, "reason": "Items missing"}
	for it in rw.get("items", []):
		gs.bag.add(String(it.item_id), int(it.count))
	var cr := int(rw.get("credits", 0))
	if gs.get("market") != null:
		gs.market.add_credits(cr)
	var reps: Dictionary = rw.get("rep", {})
	if gs.get("civ") != null:
		for fid in reps:
			gs.civ.add_rep(String(fid), int(reps[fid]))
	records[qid].status = CLAIMED
	records[qid].done = int(records[qid].done) + 1
	if String(q.get("category")) == "repeatable":
		records[qid].cooldown_ms = int(q.get("repeat_ms", 240000))
	if tracked == qid:
		tracked = _next_tracked()
	_events.append({"kind": "claimed", "qid": qid, "credits": cr})
	poll()
	return {"ok": true, "credits": cr, "items": rw.get("items", []), "rep": reps}


func _next_tracked() -> String:
	var best := ""
	var best_step := 999
	for qid in records:
		if not is_active(qid):
			continue
		var s := int(def(qid).get("step", 0))
		var key := s if s > 0 else 100
		if key < best_step:
			best_step = key
			best = qid
	return best


## Repeatable cooldowns run on game time; at 0 the quest is AVAILABLE again.
func tick_ms(dt_ms: int) -> void:
	for qid in records.keys():
		var r: Dictionary = records[qid]
		if int(r.cooldown_ms) > 0:
			r.cooldown_ms = maxi(0, int(r.cooldown_ms) - dt_ms)
			if int(r.cooldown_ms) == 0 and String(r.status) == CLAIMED:
				# Available again (can_repeat); the completion count stays.
				_events.append({"kind": "repeat_ready", "qid": qid})


## Repeatables: CLAIMED with no cooldown means "done before, available again".
func can_repeat(qid: String) -> bool:
	return String(def(qid).get("category")) == "repeatable" and records.has(qid) \
		and String(records[qid].status) == CLAIMED and int(records[qid].cooldown_ms) == 0 and is_unlocked(qid)


func accept_any(qid: String) -> Dictionary:
	if can_repeat(qid):
		var done := int(records[qid].done)
		records.erase(qid)
		var r := accept(qid)
		if records.has(qid):
			records[qid].done = done
		return r
	return accept(qid)


## Main-story stage 1..12 (number of claimed main quests + 1, capped) and progression stage 1..5.
func main_step() -> int:
	var n := 0
	for qid in ids_in("main"):
		if is_claimed(qid):
			n += 1
	return mini(12, n + 1)


func progression_stage() -> Dictionary:
	var stages: Array = cdb.data.get("progression", [])
	for s in stages:
		if not is_claimed(String(s.until_quest)):
			return s
	return stages.back() if not stages.is_empty() else {}


func counts() -> Dictionary:
	var out := {}
	for qid in cdb.quests():
		var s := status(qid)
		out[s] = int(out.get(s, 0)) + 1
	return out


# --- Save ----------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var rec := {}
	var keys := records.keys()
	keys.sort()
	for qid in keys:
		var r: Dictionary = records[qid]
		rec[qid] = {"status": String(r.status), "progress": (r.progress as Array).duplicate(), "done": int(r.done), "cooldown_ms": int(r.cooldown_ms)}
	return {"version": 1, "records": rec, "tracked": tracked}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for key in d:
		if not SAVE_KEYS.has(key):
			return false
	for key in SAVE_KEYS:
		if not d.has(key):
			return false
	if not _whole(d.version) or int(d.version) != 1 or not d.records is Dictionary or not d.tracked is String:
		return false
	var rec := {}
	for qid in d.records:
		var q := def(String(qid))
		if q.is_empty():
			return false
		var r = d.records[qid]
		if not r is Dictionary or (r as Dictionary).size() != REC_KEYS.size():
			return false
		for k in REC_KEYS:
			if not (r as Dictionary).has(k):
				return false
		if not r.status is String or not STORED.has(r.status):
			return false
		var objs: Array = q.get("objectives", [])
		if not r.progress is Array or (r.progress as Array).size() != objs.size():
			return false
		var prog: Array = []
		for i in objs.size():
			var v = r.progress[i]
			if not _whole(v) or int(v) < 0 or int(v) > int(objs[i].count):
				return false
			prog.append(int(v))
		if not _whole(r.done) or int(r.done) < 0 or int(r.done) > 100000:
			return false
		if not _whole(r.cooldown_ms) or int(r.cooldown_ms) < 0 or int(r.cooldown_ms) > int(q.get("repeat_ms", 0)):
			return false
		if String(r.status) == CLAIMED and int(r.done) < 1:
			return false
		if String(q.get("category")) != "repeatable" and int(r.done) > 1:
			return false
		rec[String(qid)] = {"status": String(r.status), "progress": prog, "done": int(r.done), "cooldown_ms": int(r.cooldown_ms)}
	# A quest beyond its prerequisites cannot be in the save (no skipped story steps).
	for qid in rec:
		for req in def(qid).get("requires", []):
			if not rec.has(String(req)) or int(rec[String(req)].done) < 1:
				return false
	if d.tracked != "" and not rec.has(d.tracked):
		return false
	records = rec
	tracked = String(d.tracked)
	_events.clear()
	return true
