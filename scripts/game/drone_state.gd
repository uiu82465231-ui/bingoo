class_name DroneState
extends RefCounted
## Phase 4B survey drone rules (no nodes). One drone: set up at the rover bay
## cradle once the rover runs (2 battery cells from the bag), then launched by
## hand. A scan within range of a survey site reveals it and places the one
## pin. Flying itself is never saved: a save made mid-flight reloads with the
## drone stowed (see DroneController). SaveV3 "drone" block; a save without it
## starts locked with no pin. Tuning: tuning_1b.json "drone".

var db: ContentDB
var unlocked := false
## Site ids revealed by a scan (stable ids from tuning "drone.sites").
var found: Array[String] = []
## The one pin: a found site id, or "".
var pin := ""
## Loop progress: ore from the scanned site unloaded into the locker, then crafted.
var hauled := false
var crafted := false
## Phase 4P P7: scan radius bonus granted by VehicleEngineering (Advanced Scanner).
var scan_radius_bonus_m := 0.0


func _init(p_db: ContentDB) -> void:
	db = p_db


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("drone." + key, fallback)


func site_ids() -> Array:
	return (cfg("sites", {}) as Dictionary).keys()


func site(id: String) -> Dictionary:
	return (cfg("sites", {}) as Dictionary).get(id, {})


func site_name(id: String) -> String:
	return String(site(id).get("name", id))


func site_position(id: String) -> Vector3:
	var a = GameState1B.array_to_vec(site(id).get("position"))
	return a if a != null else Vector3.ZERO


func site_ore(id: String) -> String:
	return String(site(id).get("ore_node", ""))


func unlock_cost() -> Dictionary:
	var out := {}
	for st in cfg("unlock_cost", []):
		out[String(st.item_id)] = int(out.get(String(st.item_id), 0)) + int(st.count)
	return out


## Fit the cells from the bag. Needs the rover running. Once; atomic.
func unlock(bag: Inventory, rover_unlocked: bool) -> String:
	if unlocked:
		return "The drone is already set up"
	if not rover_unlocked:
		return "Repair the rover first: the drone cradle runs from the rover bay"
	var cost := unlock_cost()
	for item_id: String in cost:
		if bag.count(item_id) < cost[item_id]:
			return "Need %d %s in your bag (have %d)" % [cost[item_id], db.item(item_id).get("name", item_id), bag.count(item_id)]
	bag.remove(cost)
	unlocked = true
	return ""


## Nearest site within scan range of `at` (ground distance), or "".
func site_in_range(at: Vector3) -> String:
	var best := ""
	var best_d := float(cfg("scan_radius_m", 7.0)) + scan_radius_bonus_m
	for id: String in site_ids():
		var q := site_position(id)
		var d := WorldWrap.wrapped_distance_xz(at, q)   # Sprint 4: the drone may be on the far side of the world seam
		if d <= best_d:
			best_d = d
			best = id
	return best


## Distance to the nearest site not yet found (scanner signal), or INF.
func nearest_unfound(at: Vector3) -> float:
	var best := INF
	for id: String in site_ids():
		if found.has(id):
			continue
		var q := site_position(id)
		best = minf(best, WorldWrap.wrapped_distance_xz(at, q))
	return best


## Scan from the drone position. Returns {"site": id or "", "new": bool}.
## Scanning a found site again keeps the same pin (no duplicate).
func scan(at: Vector3) -> Dictionary:
	if not unlocked:
		return {"site": "", "new": false}
	var id := site_in_range(at)
	if id == "":
		return {"site": "", "new": false}
	var is_new := not found.has(id)
	if is_new:
		found.append(id)
	pin = id
	return {"site": id, "new": is_new}


func note_hauled(moved: Dictionary, site_mined: bool) -> bool:
	if hauled or pin == "" or not site_mined:
		return false
	var item := String(db.ore_node(site_ore(pin)).get("item_id", ""))
	if int(moved.get(item, 0)) <= 0:
		return false
	hauled = true
	return true


func note_crafted() -> bool:
	if not hauled or crafted:
		return false
	crafted = true
	return true


func to_dict() -> Dictionary:
	return {"unlocked": unlocked, "found": found.duplicate(), "pin": pin, "hauled": hauled, "crafted": crafted}


## Strict: true and applied, or false and nothing changed.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var keys := ["unlocked", "found", "pin", "hauled", "crafted"]
	for k in data:
		if not keys.has(k):
			return false
	for k in ["unlocked", "hauled", "crafted"]:
		if not data.get(k) is bool:
			return false
	if not data.get("found") is Array or not data.get("pin") is String:
		return false
	var list: Array[String] = []
	for id in data.found:
		if not id is String or not site_ids().has(id) or list.has(id):
			return false
		list.append(id)
	if data.pin != "" and not list.has(data.pin):
		return false
	if (not data.unlocked and not list.is_empty()) or (data.hauled and data.pin == "") or (data.crafted and not data.hauled):
		return false
	unlocked = data.unlocked
	found = list
	pin = data.pin
	hauled = data.hauled
	crafted = data.crafted
	return true
