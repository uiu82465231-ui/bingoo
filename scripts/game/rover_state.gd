class_name RoverState
extends RefCounted
## Phase 4A rover rules (no nodes). One rover on the forest planet: locked
## until the Lookout survey station is repaired and 2 battery cells are fitted,
## then drivable. Parked position/heading and a small cargo hold (same stack
## rules as the bag) are saved in the SaveV3 "rover" block; a save without it
## starts with the rover broken at the bay. All cargo moves are per item and
## report what really moved; nothing is lost or duplicated when the
## destination fills up. Tuning: tuning_1b.json "rover".

const BAY := Vector3(-3.0, 0.0, 7.2)
const BAY_YAW := PI     # nose toward -Z (north, toward the ridge)
## The cargo hold takes ore only (what the rover is for).
const HAUL := ["ore_cyan", "ore_violet"]

var db: ContentDB
var unlocked := false
var position := BAY
var yaw := BAY_YAW
var cargo: Inventory
## Loop progress: first unload of ore at the bay, then a craft that used it.
var delivered := false
var crafted := false


func _init(p_db: ContentDB) -> void:
	db = p_db
	cargo = Inventory.new(db, int(cfg("cargo_slots", 2)))


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("rover." + key, fallback)


func repair_cost() -> Dictionary:
	var out := {}
	for st in cfg("repair_cost", []):
		out[String(st.item_id)] = int(out.get(String(st.item_id), 0)) + int(st.count)
	return out


## Fit the parts from the bag. Needs the survey station online. Once; atomic.
func repair(bag: Inventory, survey_repaired: bool) -> String:
	if unlocked:
		return "The rover already runs"
	if not survey_repaired:
		return "The rover needs the survey station online first (Lookout ridge)"
	var cost := repair_cost()
	for item_id: String in cost:
		if bag.count(item_id) < cost[item_id]:
			return "Need %d %s in your bag (have %d)" % [cost[item_id], db.item(item_id).get("name", item_id), bag.count(item_id)]
	bag.remove(cost)
	unlocked = true
	return ""


## Move as much of `from` into `to` as fits (only `only` items when given).
## Returns {item_id: moved}.
static func move_all(from: Inventory, to: Inventory, only: Array = []) -> Dictionary:
	var moved := {}
	for st in from.to_array():
		var item_id := String(st.item_id)
		if not only.is_empty() and not only.has(item_id):
			continue
		var n := mini(int(st.count), to.space_for(item_id))
		if n <= 0:
			continue
		if from.remove({item_id: n}):
			var left := to.add(item_id, n)
			if left > 0:
				from.add(item_id, left)   # never lose items (cannot happen after space_for)
				n -= left
			moved[item_id] = int(moved.get(item_id, 0)) + n
	return moved


func load_from(bag: Inventory) -> Dictionary:
	if not unlocked:
		return {}
	return move_all(bag, cargo, HAUL)


func unload_to(dest: Inventory) -> Dictionary:
	return move_all(cargo, dest)


static func describe(moved: Dictionary, db_: ContentDB) -> String:
	var parts := PackedStringArray()
	for item_id: String in moved:
		parts.append("%d %s" % [moved[item_id], db_.item(item_id).get("name", item_id)])
	return ", ".join(parts)


func note_unloaded_to_ship(moved: Dictionary) -> void:
	if moved.get("ore_cyan", 0) > 0 or moved.get("ore_violet", 0) > 0:
		delivered = true


func note_crafted() -> void:
	if delivered:
		crafted = true


func park(at: Vector3, heading: float) -> void:
	position = at
	yaw = heading


func recall() -> void:
	position = BAY
	yaw = BAY_YAW


func to_dict() -> Dictionary:
	return {"unlocked": unlocked, "position": GameState1B.vec_to_array(position), "yaw": snappedf(yaw, 0.001),
		"cargo": cargo.to_array(), "delivered": delivered, "crafted": crafted}


## Strict: true and applied, or false and nothing changed.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var keys := ["unlocked", "position", "yaw", "cargo", "delivered", "crafted"]
	for k in data:
		if not keys.has(k):
			return false
	for k in ["unlocked", "delivered", "crafted"]:
		if not data.get(k) is bool:
			return false
	var pos = GameState1B.array_to_vec(data.get("position"))
	var y = data.get("yaw")
	if pos == null or not (y is int or y is float) or not is_finite(y) or not data.get("cargo") is Array:
		return false
	var hold := Inventory.new(db, int(cfg("cargo_slots", 2)))
	if not hold.load_array(data.cargo).is_empty():
		return false
	for st in hold.to_array():
		if not HAUL.has(String(st.item_id)):
			return false
	if (not data.unlocked and (not hold.is_empty() or data.delivered)) or (data.crafted and not data.delivered):
		return false
	unlocked = data.unlocked
	position = pos
	yaw = float(y)
	cargo = hold
	delivered = data.delivered
	crafted = data.crafted
	return true
