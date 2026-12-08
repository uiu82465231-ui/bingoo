class_name BeaconState4U
extends RefCounted
## Phase 4U Exploration Beacon fast travel (rules only; no nodes).
##
## Beacons are the 4S base utility `exploration_beacon` (`SandboxState4S.placed_utilities`, stable uid `u4s_N`).
## A placed beacon is a travel point once activated (E at the beacon). From an active beacon the explorer
## can travel to any other active beacon on the same layer, when nothing forbids it (combat, Guardian
## encounter, raid, vehicle, swimming, dungeon...). Travel itself (chunk preparation, safe floor check,
## rollback) is done by `BeaconController4U`; this state only decides and records.
##
## SaveV3 optional strict block "beacons_4u": {version, activated: [uid], names: {uid: name}, travels}.
## Activated uids must be placed exploration beacons in the same save (dismantled ones are pruned on save).
## Holds GameState1B only through a WeakRef (no RefCounted cycle).

const VERSION := 1
const SAVE_KEYS := ["version", "activated", "names", "travels"]
const UTIL_ID := "exploration_beacon"
const MAX_NAME := 28
const MIN_TRAVEL_M := 6.0

var activated: Array[String] = []
var names: Dictionary = {}          # uid -> custom name (optional)
var travels := 0
var _gs_ref: WeakRef = null


func _init(p_gs = null) -> void:
	bind(p_gs)


func bind(p_gs) -> void:
	_gs_ref = weakref(p_gs) if p_gs != null else null


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func reset() -> void:
	activated.clear()
	names.clear()
	travels = 0


func _s4s():
	var gs = _gs()
	return gs.s4s if gs != null else null


## Every placed exploration beacon (active or not), in placement order.
## [{uid, pos: Vector3, layer, name, active, index}]
func beacons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s = _s4s()
	if s == null:
		return out
	var n := 0
	for e in s.placed_utilities:
		var d: Dictionary = e
		if String(d.get("id", "")) != UTIL_ID:
			continue
		n += 1
		var p: Array = d.get("pos", [0, 0, 0])
		var uid := String(d.uid)
		out.append({"uid": uid, "pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "layer": String(d.get("layer", "surface")),
			"name": display_name(uid, n), "active": activated.has(uid), "index": n})
	return out


func beacon(uid: String) -> Dictionary:
	for b in beacons():
		if String(b.uid) == uid:
			return b
	return {}


func display_name(uid: String, index := 0) -> String:
	if names.has(uid):
		return String(names[uid])
	if index <= 0:
		var b := beacon(uid)
		index = int(b.get("index", 0))
	return "Beacon %d" % index


func is_active(uid: String) -> bool:
	return activated.has(uid)


func activate(uid: String) -> Dictionary:
	var b := beacon(uid)
	if b.is_empty():
		return {"ok": false, "reason": "No beacon here"}
	if activated.has(uid):
		return {"ok": false, "reason": "%s is already active" % String(b.name)}
	activated.append(uid)
	return {"ok": true, "uid": uid, "name": String(b.name)}


func rename(uid: String, new_name: String) -> Dictionary:
	if beacon(uid).is_empty():
		return {"ok": false, "reason": "No beacon here"}
	var nm := new_name.strip_edges().left(MAX_NAME)
	if nm == "":
		names.erase(uid)
	else:
		names[uid] = nm
	return {"ok": true, "name": display_name(uid)}


## Drops activations / names of beacons that were dismantled.
func prune() -> void:
	var live := {}
	for b in beacons():
		live[String(b.uid)] = true
	var keep: Array[String] = []
	for u in activated:
		if live.has(u):
			keep.append(u)
	activated = keep
	for k in names.keys():
		if not live.has(String(k)):
			names.erase(k)


## Destinations from beacon `from_uid`: every other placed beacon with distance, layer and why it is
## (not) a travel target. [{uid, name, pos, layer, distance, ok, reason}], active + eligible first.
func destinations(from_uid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from := beacon(from_uid)
	if from.is_empty():
		return out
	for b in beacons():
		if String(b.uid) == from_uid:
			continue
		var reason := ""
		if not bool(b.active):
			reason = "Not activated"
		elif String(b.layer) != String(from.layer):
			reason = "Different layer"
		elif (b.pos as Vector3).distance_to(from.pos) < MIN_TRAVEL_M:
			reason = "Too close"
		out.append({"uid": String(b.uid), "name": String(b.name), "pos": b.pos, "layer": String(b.layer),
			"distance": snappedf((b.pos as Vector3).distance_to(from.pos), 0.1), "ok": reason == "", "reason": reason})
	out.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
		if bool(a.ok) != bool(c.ok):
			return bool(a.ok)
		return float(a.distance) < float(c.distance))
	return out


## Can the explorer travel now? `ctx` is filled by the scene:
## {in_combat, boss, raid, dungeon, vehicle, remote, traverse, downed, layer, building, planet}.
func check_travel(from_uid: String, to_uid: String, ctx: Dictionary) -> Dictionary:
	var from := beacon(from_uid)
	var to := beacon(to_uid)
	if from.is_empty():
		return {"ok": false, "reason": "You are not at a beacon"}
	if to.is_empty():
		return {"ok": false, "reason": "That beacon no longer exists"}
	if not bool(from.active):
		return {"ok": false, "reason": "Activate this beacon first"}
	if not bool(to.active):
		return {"ok": false, "reason": "%s is not activated" % String(to.name)}
	if from_uid == to_uid:
		return {"ok": false, "reason": "Already here"}
	if String(to.layer) != String(from.layer):
		return {"ok": false, "reason": "Beacons only link on the same layer"}
	if String(ctx.get("planet", "home")) != "home":
		return {"ok": false, "reason": "Beacons work on the home planet only"}
	if bool(ctx.get("boss", false)):
		return {"ok": false, "reason": "A Guardian encounter is active"}
	if bool(ctx.get("raid", false)):
		return {"ok": false, "reason": "A raid is under way"}
	if bool(ctx.get("in_combat", false)):
		var why := String(ctx.get("combat_reason", ""))
		return {"ok": false, "reason": "Not while in combat" + (" (%s)" % why if why != "" else "")}
	if bool(ctx.get("dungeon", false)):
		return {"ok": false, "reason": "Not inside a dungeon"}
	if bool(ctx.get("vehicle", false)) or bool(ctx.get("remote", false)):
		return {"ok": false, "reason": "Leave the vehicle or drone first"}
	if bool(ctx.get("downed", false)):
		return {"ok": false, "reason": "Not while downed"}
	if bool(ctx.get("building", false)):
		return {"ok": false, "reason": "Close Build Mode first"}
	var tr := String(ctx.get("traverse", "walk"))
	if tr != "walk":
		return {"ok": false, "reason": "Stand on solid ground (no swimming or climbing)"}
	if String(ctx.get("layer", from.layer)) != String(from.layer):
		return {"ok": false, "reason": "You are not on this beacon's layer"}
	return {"ok": true, "from": from, "to": to}


func record_travel() -> void:
	travels += 1


# --- SaveV3 block "beacons_4u" -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	prune()
	var a: Array = []
	for u in activated:
		a.append(u)
	a.sort()
	var nm := {}
	for k in names:
		nm[String(k)] = String(names[k])
	return {"version": VERSION, "activated": a, "names": nm, "travels": travels}


## "" when valid; never changes this state. `placed` = uids of exploration beacons in the same save.
static func validate_dict(d: Variant, placed: Dictionary) -> String:
	if not d is Dictionary:
		return "beacons_4u is not an object"
	for k in SAVE_KEYS:
		if not (d as Dictionary).has(k):
			return "beacons_4u missing %s" % k
	for k in d:
		if not SAVE_KEYS.has(k):
			return "beacons_4u unknown key %s" % k
	if not (d.version is int or d.version is float) or int(d.version) != VERSION or float(d.version) != float(VERSION):
		return "beacons_4u version"
	if not d.activated is Array:
		return "beacons_4u activated"
	var seen := {}
	for u in d.activated:
		if not u is String or seen.has(u) or not placed.has(u):
			return "beacons_4u activated beacon %s is not placed" % str(u)
		seen[u] = true
	if not d.names is Dictionary:
		return "beacons_4u names"
	for k in d.names:
		if not k is String or not placed.has(k) or not d.names[k] is String or String(d.names[k]).length() > MAX_NAME:
			return "beacons_4u name %s" % str(k)
	if not (d.travels is int or d.travels is float) or float(int(d.travels)) != float(d.travels) or int(d.travels) < 0:
		return "beacons_4u travels"
	return ""


func load_dict(d: Dictionary) -> void:
	activated.clear()
	for u in d.activated:
		activated.append(String(u))
	names.clear()
	for k in d.names:
		names[String(k)] = String(d.names[k])
	travels = int(d.travels)


## Uids of exploration beacons in a sandbox_4s block (for validation before commit).
static func placed_ids(s4s_state) -> Dictionary:
	var out := {}
	if s4s_state == null:
		return out
	for e in s4s_state.placed_utilities:
		if String((e as Dictionary).get("id", "")) == UTIL_ID:
			out[String((e as Dictionary).uid)] = true
	return out
