class_name ForestRoute
extends RefCounted
## Phase 3 forest route rules (no nodes): food and water needs, gathered
## resource points (stable IDs), the trail ration recipe and eating.
## Saved as the SaveV3 "forest_route" block; a save without it starts fresh.
## Needs only drain once the route has started (first gather), so earlier
## phases are unaffected. Tuning: tuning_1b.json "route".

const MAX_NEED := 100.0
const RATION := "trail_ration"
const OUTBOUND := "outbound"
const RETURNING := "returning"
const COMPLETE := "complete"

var db: ContentDB
var started := false
var hunger := 80.0
var thirst := 70.0
## source id -> true. IDs come from tuning route.sources, never from nodes.
var gathered: Dictionary = {}
var progress := OUTBOUND


func _init(p_db: ContentDB) -> void:
	db = p_db
	hunger = float(cfg("hunger_start", 80.0))
	thirst = float(cfg("thirst_start", 70.0))


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("route." + key, fallback)


func sources() -> Dictionary:
	return cfg("sources", {})


func tick(delta: float) -> void:
	if not started:
		return
	hunger = maxf(0.0, hunger - float(cfg("hunger_drain_per_s", 0.2)) * delta)
	thirst = maxf(0.0, thirst - float(cfg("thirst_drain_per_s", 0.35)) * delta)


## Walk speed multiplier: slower once food or water runs out.
func speed_factor() -> float:
	return float(cfg("empty_speed_scale", 0.8)) if started and (hunger <= 0.0 or thirst <= 0.0) else 1.0


## Gather one resource point into the bag. All-or-nothing: on any error the
## point stays ungathered and the bag is unchanged. Returns "" or the reason.
func gather(source_id: String, bag: Inventory) -> String:
	var item_id := String(sources().get(source_id, ""))
	if item_id == "":
		return "Unknown resource point"
	if gathered.has(source_id):
		return "Already gathered here"
	if bag.space_for(item_id) < 1:
		return "Bag full: make room for %s" % db.item(item_id).get("name", item_id)
	bag.add(item_id, 1)
	gathered[source_id] = true
	started = true
	return ""


## Craft one ration from the bag (the camp is far from the ship's locker).
## Atomic through Inventory.exchange (uses the slot freed by the inputs).
func craft(bag: Inventory) -> String:
	var r := db.recipe(String(cfg("recipe_id", "craft_ration")))
	if r.is_empty():
		return "unknown recipe"
	var cost := {}
	for st in r.inputs:
		cost[String(st.item_id)] = int(cost.get(String(st.item_id), 0)) + int(st.count)
	for item_id: String in cost:
		if bag.count(item_id) < cost[item_id]:
			return "A trail ration needs 1 forest fruit and 1 clean water in your bag"
	if not bag.exchange(cost, String(r.output.item_id), int(r.output.count)):
		return "Bag full: no room for the ration"
	return ""


func eat(bag: Inventory) -> String:
	if bag.count(RATION) == 0:
		return "No trail ration to eat"
	if hunger >= MAX_NEED and thirst >= MAX_NEED:
		return "Not hungry or thirsty"
	bag.remove({RATION: 1})
	hunger = minf(MAX_NEED, hunger + float(cfg("ration_food", 35.0)))
	thirst = minf(MAX_NEED, thirst + float(cfg("ration_water", 45.0)))
	if started and progress == OUTBOUND:
		progress = RETURNING
	return ""


func arrive_at_ship() -> void:
	if progress == RETURNING:
		progress = COMPLETE


func to_dict() -> Dictionary:
	var ids := gathered.keys()
	ids.sort()
	return {"started": started, "hunger": snappedf(hunger, 0.01), "thirst": snappedf(thirst, 0.01),
		"gathered": ids, "progress": progress}


static func _need_ok(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v) and float(v) >= 0.0 and float(v) <= MAX_NEED


## Strict: true and applied, or false and nothing changed.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for k in data:
		if not ["started", "hunger", "thirst", "gathered", "progress"].has(k):
			return false
	if not data.get("started") is bool or not _need_ok(data.get("hunger")) or not _need_ok(data.get("thirst")) \
			or not data.get("gathered") is Array:
		return false
	var seen := {}
	for id in data.gathered:
		if not id is String or not sources().has(id) or seen.has(id):
			return false
		seen[id] = true
	var restored_progress: Variant = data.get("progress", OUTBOUND)
	if not restored_progress is String or not [OUTBOUND, RETURNING, COMPLETE].has(restored_progress):
		return false
	if not data.started and (not seen.is_empty() or restored_progress != OUTBOUND):
		return false
	started = data.started
	hunger = float(data.hunger)
	thirst = float(data.thirst)
	gathered = seen
	progress = restored_progress
	return true
