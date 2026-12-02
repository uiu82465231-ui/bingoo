class_name CaveState
extends RefCounted
## Pure-rules underground cavern layer state & delta persistence (SaveV3 "cave").
## Separates surface vs underground layer cleanly (floor, water, spawn & vein deltas).

const CAVE_ID := "luminous_cavern"
const LAYER_Y := -40.0
const SURFACE_ENTRANCE := Vector3(46.0, 0.0, -0.5)   # Frontier (0,0), accessible on seed 40291
const SURFACE_RETURN := Vector3(46.0, 0.0, 1.1)      # Safe dry spot right outside cave mouth
const CAVE_SPAWN := Vector3(0.0, LAYER_Y, 2.5)
const CAVE_EXIT := Vector3(0.0, LAYER_Y, 4.2)
const CHAMBER_RECT := Rect2(-10.0, -14.0, 24.0, 20.0) # x [-10..+14], z [-14..+6]
const CAVE_POOL_RECT := Rect2(-8.6, -11.8, 5.4, 4.4)

const VEINS := [
	{"id": "cave_vein_violet_a", "item_id": "ore_violet", "max_charges": 2, "position": Vector3(-4.2, LAYER_Y, -2.5)},
	{"id": "cave_vein_cyan_a", "item_id": "ore_cyan", "max_charges": 2, "position": Vector3(6.8, LAYER_Y, -3.2)},
	{"id": "cave_vein_alloy_a", "item_id": "ancient_alloy", "max_charges": 2, "position": Vector3(2.8, LAYER_Y, -9.8)},
]

var _db: ContentDB
var in_cave := false
var cave_id := ""
var discovered := false
var return_pos := SURFACE_RETURN
var vein_deltas: Dictionary = {}   # vein_id -> int (charges remaining)


func _init(p_db: ContentDB = null) -> void:
	_db = p_db
	reset()


func reset() -> void:
	in_cave = false
	cave_id = ""
	discovered = false
	return_pos = SURFACE_RETURN
	vein_deltas.clear()


func enter(p_return: Vector3 = SURFACE_RETURN) -> void:
	in_cave = true
	cave_id = CAVE_ID
	discovered = true
	return_pos = p_return


func exit() -> Vector3:
	in_cave = false
	cave_id = ""
	return return_pos


static func vein_def(vid: String) -> Dictionary:
	for v: Dictionary in VEINS:
		if String(v.id) == vid:
			return v
	return {}


func vein_charges_left(vid: String) -> int:
	var def := vein_def(vid)
	if def.is_empty():
		return 0
	if not vein_deltas.has(vid):
		return int(def.max_charges)
	return int(vein_deltas[vid])


func harvest_vein(vid: String, bag: Inventory) -> Dictionary:
	var def := vein_def(vid)
	if def.is_empty():
		return {"ok": false, "reason": "Unknown vein"}
	var left := vein_charges_left(vid)
	if left <= 0:
		return {"ok": false, "reason": "Vein depleted"}
	var iid := String(def.item_id)
	if bag.space_for(iid) < 1:
		return {"ok": false, "reason": "Bag full: deposit ore at ship locker or field storage"}
	bag.add(iid, 1)
	var new_left := left - 1
	vein_deltas[vid] = new_left
	return {"ok": true, "item_id": iid, "charges_left": new_left}


func water_at(pos: Vector3) -> bool:
	if not in_cave:
		return false
	if absf(pos.y - LAYER_Y) > 2.5:
		return false
	return FrontierState.pond_radial(Vector2(pos.x, pos.z), CAVE_POOL_RECT) <= FrontierState.POND_WATER_RADIUS


func to_dict() -> Dictionary:
	var vd := {}
	var keys := vein_deltas.keys()
	keys.sort()
	for k in keys:
		vd[k] = int(vein_deltas[k])
	return {
		"in_cave": in_cave,
		"cave_id": cave_id,
		"discovered": discovered,
		"return_pos": [snappedf(return_pos.x, 0.001), snappedf(return_pos.y, 0.001), snappedf(return_pos.z, 0.001)],
		"vein_deltas": vd,
	}


func load_dict(d) -> PackedStringArray:
	var errs := PackedStringArray()
	if typeof(d) != TYPE_DICTIONARY:
		errs.append("cave must be a Dictionary")
		return errs
	var allowed := ["in_cave", "cave_id", "discovered", "return_pos", "vein_deltas"]
	for k in d:
		if not (String(k) in allowed):
			errs.append("cave: unknown field '%s'" % String(k))
	if typeof(d.get("in_cave", false)) != TYPE_BOOL:
		errs.append("cave: in_cave must be bool")
	if typeof(d.get("discovered", false)) != TYPE_BOOL:
		errs.append("cave: discovered must be bool")
	var cid := String(d.get("cave_id", ""))
	if cid != "" and cid != CAVE_ID:
		errs.append("cave: unknown cave_id '%s'" % cid)
	var rp = GameState1B.array_to_vec(d.get("return_pos", [SURFACE_RETURN.x, SURFACE_RETURN.y, SURFACE_RETURN.z]))
	if rp == null:
		errs.append("cave: invalid return_pos")
	var vd_in = d.get("vein_deltas", {})
	if typeof(vd_in) != TYPE_DICTIONARY:
		errs.append("cave: vein_deltas must be Dictionary")
	var rebuilt_vd := {}
	if typeof(vd_in) == TYPE_DICTIONARY:
		for vid in vd_in:
			var def := vein_def(String(vid))
			if def.is_empty():
				errs.append("cave: unknown vein '%s'" % String(vid))
				continue
			var c_val = vd_in[vid]
			if not FrontierState._is_whole_int(c_val) or int(c_val) < 0 or int(c_val) > int(def.max_charges):
				errs.append("cave: bad charges for '%s'" % String(vid))
				continue
			rebuilt_vd[String(vid)] = int(c_val)
	if errs.is_empty():
		in_cave = d.get("in_cave", false) == true
		cave_id = cid if in_cave else ""
		discovered = d.get("discovered", false) == true
		return_pos = rp as Vector3
		vein_deltas = rebuilt_vd
	return errs
