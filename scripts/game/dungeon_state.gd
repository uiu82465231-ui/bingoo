class_name DungeonState
extends RefCounted
## Phase 4O dungeons (no nodes): discovery, entry rules, room progress, the five puzzle types,
## fight-room kills, the one-time reward and the explorer's "inside" zone.
## SaveV3 optional block "dungeons_4o" (strict: all or nothing).
##
## A dungeon is a row of rooms. Room i's exit door opens once room i is solved:
##   entry  — always solved;      reward — solved once the reward is claimed;
##   fight  — every listed enemy defeated (bit flags, so a reload never respawns a kill);
##   puzzle — the puzzle below is solved. Solved rooms stay solved (no reset on death).
## Puzzle state `p` (ints) and its rules:
##   light    — N mirrors, rotation 0..3 each; solved when every mirror shows its target
##              rotation (targets fixed per dungeon/room). The beam reaches up to the first
##              mis-turned mirror.
##   crystal  — N crystals 0..3; turning crystal i also turns crystal i+1; solved at all 0.
##   power    — N relays on/off; switching relay i flips i-1, i, i+1; solved when all are on.
##   pressure — N plates must be stepped in the glyph order; a wrong plate resets; p = [steps].
##   repair   — N spare parts lie in the room; p = [picked bits, installed count]; a Repair Kit
##              from the bag may replace a missing part.
## Start states come from a hash of the dungeon/room ids, are never already solved, and are
## always solvable (they are built by applying moves to the solved state).

const SAVE_KEYS := ["version", "discovered", "cleared", "rooms", "inside", "rng"]
const ROOM_KEYS := ["solved", "p", "k"]
const PUZZLES := ["light", "crystal", "power", "pressure", "repair"]

var cdb: CivDB
var discovered: Dictionary = {}   # did -> true
var cleared: Dictionary = {}      # did -> true (reward claimed)
var rooms: Dictionary = {}        # did -> {rid -> {solved: bool, p: Array[int], k: int}}
var inside := ""                  # dungeon the explorer stands in ("" = the world)
var rng := 911                    # loot RNG (EnemyRules.next_rng)
var _events: Array = []


func _init(p_cdb: CivDB = null) -> void:
	cdb = p_cdb if p_cdb != null else CivDB.load_default()
	reset()


func reset() -> void:
	discovered.clear()
	cleared.clear()
	rooms.clear()
	inside = ""
	rng = 911
	_events.clear()


func ids() -> Array:
	var out: Array = cdb.dungeons().keys()
	out.sort()
	return out


func def(did: String) -> Dictionary:
	return cdb.dungeon(did)


func room_defs(did: String) -> Array:
	return def(did).get("rooms", [])


func room_def(did: String, rid: String) -> Dictionary:
	for r in room_defs(did):
		if String(r.id) == rid:
			return r
	return {}


func room_index(did: String, rid: String) -> int:
	var rs := room_defs(did)
	for i in rs.size():
		if String(rs[i].id) == rid:
			return i
	return -1


func is_discovered(did: String) -> bool:
	return discovered.has(did)


func is_cleared(did: String) -> bool:
	return cleared.has(did)


func take_events() -> Array:
	var out := _events.duplicate()
	_events.clear()
	return out


# --- Deterministic start states ----------------------------------------------------

static func _h(text: String) -> int:
	var h := 2166136261
	for i in text.length():
		h = ((h ^ text.unicode_at(i)) * 16777619) & 0x7fffffff
	return h


func light_target(did: String, rid: String, i: int) -> int:
	return _h("%s/%s/target/%d" % [did, rid, i]) % 4


func pressure_order(did: String, rid: String) -> Array:
	var n := _puzzle_n(room_def(did, rid))
	var order: Array = []
	for i in n:
		order.append(i)
	# Fisher–Yates on the id hash; never the plain 0..n-1 order.
	var s := _h("%s/%s/order" % [did, rid])
	for i in range(n - 1, 0, -1):
		s = EnemyRules.next_rng(s)
		var j := s % (i + 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	var plain := true
	for i in n:
		if int(order[i]) != i:
			plain = false
	if plain and n > 1:
		var t0: int = order[0]
		order[0] = order[1]
		order[1] = t0
	return order


static func _puzzle_n(rdef: Dictionary) -> int:
	var pz: Variant = rdef.get("puzzle")
	if not pz is Dictionary:
		return 0
	var pd: Dictionary = pz
	for key in ["mirrors", "crystals", "nodes", "plates", "parts"]:
		if pd.has(key):
			return int(pd[key])
	return 0


static func puzzle_type(rdef: Dictionary) -> String:
	var pz: Variant = rdef.get("puzzle")
	return String((pz as Dictionary).get("type", "")) if pz is Dictionary else ""


func _initial(did: String, rdef: Dictionary) -> Dictionary:
	var rid := String(rdef.id)
	var kind := String(rdef.kind)
	var rec := {"solved": kind == "entry", "p": [], "k": 0}
	if kind == "fight":
		rec.p = [0]   # defeated bit flags
		return rec
	if kind != "puzzle":
		return rec
	var n := _puzzle_n(rdef)
	var s := _h("%s/%s/start" % [did, rid])
	var p: Array = []
	match puzzle_type(rdef):
		"light":
			for i in n:
				s = EnemyRules.next_rng(s)
				p.append((light_target(did, rid, i) + 1 + s % 3) % 4)   # never on target
		"crystal":
			for i in n:
				p.append(0)
			for i in n:
				s = EnemyRules.next_rng(s)
				var presses := 1 + s % 3
				for _k in presses:
					_crystal_turn(p, i, -1)
		"power":
			for i in n:
				p.append(1)
			for i in n:
				s = EnemyRules.next_rng(s)
				if s % 2 == 0 or i == n - 1:
					_power_flip(p, i)
			if _all_eq(p, 1):
				_power_flip(p, 0)
		"pressure":
			p = [0]
		"repair":
			p = [0, 0]
	rec.p = p
	return rec


static func _all_eq(p: Array, v: int) -> bool:
	for x in p:
		if int(x) != v:
			return false
	return true


static func _crystal_turn(p: Array, i: int, dir := 1) -> void:
	p[i] = posmod(int(p[i]) + dir, 4)
	if i + 1 < p.size():
		p[i + 1] = posmod(int(p[i + 1]) + dir, 4)


static func _power_flip(p: Array, i: int) -> void:
	for j in [i - 1, i, i + 1]:
		if j >= 0 and j < p.size():
			p[j] = 1 - int(p[j])


func _ensure(did: String) -> Dictionary:
	if not rooms.has(did):
		var rs := {}
		for r in room_defs(did):
			rs[String(r.id)] = _initial(did, r)
		rooms[did] = rs
	return rooms[did]


func room(did: String, rid: String) -> Dictionary:
	return _ensure(did).get(rid, {})


func is_solved(did: String, rid: String) -> bool:
	return bool(room(did, rid).get("solved", false))


## Exit door of room index i is open.
func door_open(did: String, i: int) -> bool:
	var rs := room_defs(did)
	if i < 0 or i >= rs.size():
		return false
	return is_solved(did, String(rs[i].id))


## First unsolved room index (rooms.size() when all solved).
func frontier_room(did: String) -> int:
	var rs := room_defs(did)
	for i in rs.size():
		if not is_solved(did, String(rs[i].id)):
			return i
	return rs.size()


# --- Discovery & entry ---------------------------------------------------------------

func discover(did: String) -> bool:
	if def(did).is_empty() or discovered.has(did):
		return false
	discovered[did] = true
	_ensure(did)
	_events.append({"kind": "discovered", "did": did})
	return true


## {ok, reason}. Silent Archive needs its quest; every dungeon must have been discovered.
func can_enter(did: String, quests: QuestState = null) -> Dictionary:
	var d := def(did)
	if d.is_empty():
		return {"ok": false, "reason": "Unknown site"}
	var rq := String(d.get("requires_quest", "")) if d.get("requires_quest") != null else ""
	if rq != "" and quests != null:
		var st := quests.status(rq)
		if st != QuestState.COMPLETED and st != QuestState.CLAIMED:
			var qn := String(quests.def(rq).get("name", rq))
			return {"ok": false, "reason": "Sealed · finish \"%s\" first" % qn}
	return {"ok": true, "reason": ""}


func enter(did: String, quests: QuestState = null) -> Dictionary:
	var ce := can_enter(did, quests)
	if not bool(ce.ok):
		return ce
	discover(did)
	inside = did
	return {"ok": true, "reason": ""}


func leave() -> void:
	inside = ""


func origin(did: String) -> Vector3:
	var o: Array = def(did).get("zone_origin", [0.0, -200.0, 0.0])
	return Vector3(float(o[0]), float(o[1]), float(o[2]))


func gate(did: String) -> Vector2:
	var g: Array = def(did).get("gate", [0.0, 0.0])
	return Vector2(float(g[0]), float(g[1]))


# --- Puzzle moves ----------------------------------------------------------------------

func _puzzle_room(did: String, rid: String, kind: String) -> Dictionary:
	if inside != did:
		return {}
	var rdef := room_def(did, rid)
	if rdef.is_empty() or String(rdef.kind) != "puzzle" or puzzle_type(rdef) != kind:
		return {}
	var idx := room_index(did, rid)
	if idx > 0 and not door_open(did, idx - 1):
		return {}
	return room(did, rid)


func _finish(did: String, rid: String, rec: Dictionary, solved: bool) -> Dictionary:
	if solved and not bool(rec.solved):
		rec.solved = true
		_events.append({"kind": "solved", "did": did, "rid": rid})
	return {"ok": true, "solved": bool(rec.solved)}


## Light: rotate mirror i by 90 degrees.
func rotate_mirror(did: String, rid: String, i: int) -> Dictionary:
	var rec := _puzzle_room(did, rid, "light")
	if rec.is_empty() or bool(rec.solved) or i < 0 or i >= (rec.p as Array).size():
		return {"ok": false, "solved": bool(rec.get("solved", false))}
	rec.p[i] = (int(rec.p[i]) + 1) % 4
	return _finish(did, rid, rec, beam_reach(did, rid) >= (rec.p as Array).size())


## Light: how many mirrors the beam passes (stops at the first mirror off its target).
func beam_reach(did: String, rid: String) -> int:
	var rec := room(did, rid)
	var p: Array = rec.get("p", [])
	for i in p.size():
		if int(p[i]) != light_target(did, rid, i):
			return i
	return p.size()


## Crystal: turn crystal i (and its right neighbour).
func turn_crystal(did: String, rid: String, i: int) -> Dictionary:
	var rec := _puzzle_room(did, rid, "crystal")
	if rec.is_empty() or bool(rec.solved) or i < 0 or i >= (rec.p as Array).size():
		return {"ok": false, "solved": bool(rec.get("solved", false))}
	_crystal_turn(rec.p, i, 1)
	return _finish(did, rid, rec, _all_eq(rec.p, 0))


## Power: switch relay i (flips its neighbours too).
func switch_relay(did: String, rid: String, i: int) -> Dictionary:
	var rec := _puzzle_room(did, rid, "power")
	if rec.is_empty() or bool(rec.solved) or i < 0 or i >= (rec.p as Array).size():
		return {"ok": false, "solved": bool(rec.get("solved", false))}
	_power_flip(rec.p, i)
	return _finish(did, rid, rec, _all_eq(rec.p, 1))


## Pressure: the explorer stepped onto plate i. {ok, solved, step, reset}.
func step_plate(did: String, rid: String, i: int) -> Dictionary:
	var rec := _puzzle_room(did, rid, "pressure")
	if rec.is_empty() or bool(rec.solved):
		return {"ok": false, "solved": bool(rec.get("solved", false)), "reset": false, "step": 0}
	var order := pressure_order(did, rid)
	if i < 0 or i >= order.size():
		return {"ok": false, "solved": false, "reset": false, "step": int(rec.p[0])}
	var k := int(rec.p[0])
	# Standing on the plate already counted does nothing.
	if k > 0 and int(order[k - 1]) == i:
		return {"ok": true, "solved": false, "reset": false, "step": k}
	var reset := false
	if int(order[k]) == i:
		k += 1
	else:
		reset = k > 0
		k = 1 if int(order[0]) == i else 0
	rec.p[0] = k
	var out := _finish(did, rid, rec, k >= order.size())
	out["reset"] = reset
	out["step"] = k
	return out


## Repair: pick up spare part i.
func pick_part(did: String, rid: String, i: int) -> Dictionary:
	var rec := _puzzle_room(did, rid, "repair")
	var n := _puzzle_n(room_def(did, rid))
	if rec.is_empty() or bool(rec.solved) or i < 0 or i >= n or (int(rec.p[0]) >> i) & 1 == 1:
		return {"ok": false, "solved": bool(rec.get("solved", false))}
	rec.p[0] = int(rec.p[0]) | (1 << i)
	return {"ok": true, "solved": false}


func part_picked(did: String, rid: String, i: int) -> bool:
	var rec := room(did, rid)
	return not (rec.get("p", []) as Array).is_empty() and (int(rec.p[0]) >> i) & 1 == 1


## Parts carried but not yet installed.
func parts_carried(did: String, rid: String) -> int:
	var rec := room(did, rid)
	if (rec.get("p", []) as Array).size() < 2:
		return 0
	var picked := 0
	for i in 16:
		if (int(rec.p[0]) >> i) & 1 == 1:
			picked += 1
	return maxi(0, picked - int(rec.p[1]) + int(rec.get("k", 0)))


## Repair: install everything carried at the machine; a Repair Kit (bag) covers one missing part.
## `bag` may be null (no kit). {ok, solved, installed, used_kit, reason}.
func install_parts(did: String, rid: String, bag: Inventory = null) -> Dictionary:
	var rec := _puzzle_room(did, rid, "repair")
	if rec.is_empty() or bool(rec.solved):
		return {"ok": false, "solved": bool(rec.get("solved", false)), "installed": 0, "used_kit": false, "reason": ""}
	var n := _puzzle_n(room_def(did, rid))
	var carried := parts_carried(did, rid)
	var used_kit := false
	if carried == 0:
		if bag != null and bag.count("repair_kit") > 0 and int(rec.p[1]) < n:
			bag.remove({"repair_kit": 1})
			rec.k = int(rec.k) + 1
			used_kit = true
			carried = 1
		else:
			return {"ok": false, "solved": false, "installed": 0, "used_kit": false,
				"reason": "Find a spare part (or bring a Repair Kit)"}
	rec.p[1] = mini(n, int(rec.p[1]) + carried)
	var out := _finish(did, rid, rec, int(rec.p[1]) >= n)
	out["installed"] = carried
	out["used_kit"] = used_kit
	out["reason"] = ""
	return out


# --- Fights ------------------------------------------------------------------------------

func enemy_defeated(did: String, rid: String, i: int) -> bool:
	var rec := room(did, rid)
	return not (rec.get("p", []) as Array).is_empty() and (int(rec.p[0]) >> i) & 1 == 1


## Marks fight-room enemy i defeated; the room solves when every enemy is down.
func defeat_enemy(did: String, rid: String, i: int) -> Dictionary:
	var rdef := room_def(did, rid)
	if rdef.is_empty() or String(rdef.kind) != "fight":
		return {"ok": false, "solved": false}
	var rec := room(did, rid)
	var n := (rdef.get("enemies", []) as Array).size()
	if i < 0 or i >= n or enemy_defeated(did, rid, i):
		return {"ok": false, "solved": bool(rec.solved)}
	rec.p[0] = int(rec.p[0]) | (1 << i)
	var all_down := true
	for j in n:
		if (int(rec.p[0]) >> j) & 1 == 0:
			all_down = false
	return _finish(did, rid, rec, all_down)


# --- Reward ----------------------------------------------------------------------------

## Claims the reward room once (atomic: everything fits or nothing changes).
## `gs` = GameState1B. {ok, reason, credits, items}.
func claim_reward(gs, did: String) -> Dictionary:
	if cleared.has(did):
		return {"ok": false, "reason": "Already claimed"}
	if inside != did:
		return {"ok": false, "reason": "Not inside"}
	var rs := room_defs(did)
	if rs.is_empty():
		return {"ok": false, "reason": "Unknown site"}
	var last: Dictionary = rs[rs.size() - 1]
	if rs.size() > 1 and not door_open(did, rs.size() - 2):
		return {"ok": false, "reason": "The way is still sealed"}
	var rw: Dictionary = def(did).get("reward", {})
	var test_bag: Inventory = Inventory.new(gs.db, gs.bag.slots)
	test_bag.load_array(gs.bag.to_array())
	for it in rw.get("items", []):
		if test_bag.add(String(it[0]), int(it[1])) != 0:
			return {"ok": false, "reason": "Bag full: make room for the reward"}
	for it in rw.get("items", []):
		gs.bag.add(String(it[0]), int(it[1]))
	var cr := int(rw.get("credits", 0))
	if gs.get("market") != null:
		gs.market.add_credits(cr)
	cleared[did] = true
	var rec := room(did, String(last.id))
	rec.solved = true
	_events.append({"kind": "cleared", "did": did})
	if gs.get("quests") != null:
		gs.quests.poll()
	return {"ok": true, "reason": "", "credits": cr, "items": rw.get("items", [])}


# --- Save -------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var dsc: Array = discovered.keys()
	dsc.sort()
	var clr: Array = cleared.keys()
	clr.sort()
	var rs := {}
	for did in rooms:
		var rr := {}
		for rid in rooms[did]:
			var rec: Dictionary = rooms[did][rid]
			var p: Array = []
			for v in rec.p:
				p.append(int(v))
			rr[rid] = {"solved": bool(rec.solved), "p": p, "k": int(rec.k)}
		rs[did] = rr
	return {"version": 1, "discovered": dsc, "cleared": clr, "rooms": rs, "inside": inside, "rng": rng}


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
	if not _whole(d.version) or int(d.version) != 1:
		return false
	if not d.discovered is Array or not d.cleared is Array or not d.rooms is Dictionary or not d.inside is String:
		return false
	if not _whole(d.rng) or int(d.rng) <= 0 or int(d.rng) >= EnemyRules.RNG_MOD:
		return false
	var dsc := {}
	for did in d.discovered:
		if not did is String or def(did).is_empty() or dsc.has(did):
			return false
		dsc[did] = true
	var clr := {}
	for did in d.cleared:
		if not did is String or not dsc.has(did) or clr.has(did):
			return false
		clr[did] = true
	var ins := String(d.inside)
	if ins != "" and not dsc.has(ins):
		return false
	var rs := {}
	for did in d.rooms:
		if not did is String or not dsc.has(did) or not d.rooms[did] is Dictionary:
			return false
		var src: Dictionary = d.rooms[did]
		var defs := room_defs(did)
		if src.size() != defs.size():
			return false
		var rr := {}
		for rdef in defs:
			var rid := String(rdef.id)
			if not src.has(rid) or not src[rid] is Dictionary:
				return false
			var rec: Dictionary = src[rid]
			if rec.size() != ROOM_KEYS.size():
				return false
			for key in ROOM_KEYS:
				if not rec.has(key):
					return false
			if not rec.solved is bool or not rec.p is Array or not _whole(rec.k) or int(rec.k) < 0:
				return false
			var fresh := _initial(did, rdef)
			if (rec.p as Array).size() != (fresh.p as Array).size():
				return false
			var p: Array = []
			for v in rec.p:
				if not _whole(v) or int(v) < 0:
					return false
				p.append(int(v))
			if not _valid_p(did, rdef, p, int(rec.k)):
				return false
			var kind := String(rdef.kind)
			if kind == "entry" and not bool(rec.solved):
				return false
			if kind == "reward" and bool(rec.solved) != clr.has(did):
				return false
			rr[rid] = {"solved": bool(rec.solved), "p": p, "k": int(rec.k)}
		rs[did] = rr
	# A cleared dungeon has every room solved; every discovered dungeon has its rooms.
	for did in dsc:
		if not rs.has(did):
			return false
	for did in clr:
		for rid in rs[did]:
			if not bool(rs[did][rid].solved):
				return false
	discovered = dsc
	cleared = clr
	rooms = rs
	inside = ins
	rng = int(d.rng)
	_events.clear()
	return true


func _valid_p(did: String, rdef: Dictionary, p: Array, k: int) -> bool:
	var kind := String(rdef.kind)
	if kind == "fight":
		var n := (rdef.get("enemies", []) as Array).size()
		return int(p[0]) < (1 << n)
	if kind != "puzzle":
		return p.is_empty() and k == 0
	var n := _puzzle_n(rdef)
	match puzzle_type(rdef):
		"light", "crystal":
			for v in p:
				if int(v) > 3:
					return false
		"power":
			for v in p:
				if int(v) > 1:
					return false
		"pressure":
			return int(p[0]) <= n
		"repair":
			return int(p[0]) < (1 << n) and int(p[1]) <= n and k <= n
	return k == 0
