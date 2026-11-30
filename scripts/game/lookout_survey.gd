class_name LookoutSurvey
extends RefCounted
## Lookout survey route rules (no nodes). North of the Lookout deck a cliff
## ridge holds three survey parts (stable IDs) and a broken survey station.
## Repairing it (3 parts, once) opens the short return ramp; the first-time
## reward (tuning survey.reward) is claimed separately so a full bag can come
## back later. Saved as the SaveV3 "lookout_survey" block; a save without it
## starts this area fresh. Tuning: tuning_1b.json "survey".

const STAGES := ["explore", "find_parts", "repair", "use_shortcut", "return", "complete"]

var db: ContentDB
var started := false
## part id -> true (picked up). IDs come from tuning survey.parts.
var parts: Dictionary = {}
var repaired := false
var reward_claimed := false
var shortcut_used := false
var complete := false


func _init(p_db: ContentDB) -> void:
	db = p_db


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("survey." + key, fallback)


func part_ids() -> Array:
	return cfg("parts", [])


func part_item() -> String:
	return String(cfg("part_item", "survey_part"))


func needed() -> int:
	return int(cfg("parts_needed", 3))


func reward() -> Array:
	return cfg("reward", [])


func begin() -> void:
	started = true


## Pick up one part into the bag. All-or-nothing; a point gives once.
func gather_part(id: String, bag: Inventory) -> String:
	if not part_ids().has(id):
		return "Unknown survey part"
	if parts.has(id):
		return "Already picked up"
	if bag.space_for(part_item()) < 1:
		return "Bag full: make room for the survey part"
	bag.add(part_item(), 1)
	parts[id] = true
	started = true
	return ""


## Repair the station with parts from the bag. Once; atomic.
func repair(bag: Inventory) -> String:
	if repaired:
		return "The survey station is already repaired"
	var have := bag.count(part_item())
	if have < needed():
		return "Need %d survey parts in your bag (have %d)" % [needed(), have]
	bag.remove({part_item(): needed()})
	repaired = true
	started = true
	return ""


## First-time reward. All items fit or nothing is given (claim later).
func claim_reward(bag: Inventory) -> String:
	if not repaired:
		return "Repair the station first"
	if reward_claimed:
		return "Reward already taken"
	var trial := Inventory.new(db, bag.slots)
	trial.load_array(bag.to_array())
	for st in reward():
		if trial.add(String(st.item_id), int(st.count)) > 0:
			return "Bag full: the reward waits at the station"
	bag.load_array(trial.to_array())
	reward_claimed = true
	return ""


func note_shortcut() -> bool:
	if repaired and not shortcut_used:
		shortcut_used = true
		return true
	return false


func arrive_at_ship() -> bool:
	if shortcut_used and not complete:
		complete = true
		return true
	return false


func stage() -> String:
	if complete:
		return "complete"
	if not started:
		return "explore"
	if not repaired:
		return "repair" if parts.size() >= needed() else "find_parts"
	if not shortcut_used:
		return "use_shortcut"
	return "return"


func to_dict() -> Dictionary:
	var ids := parts.keys()
	ids.sort()
	return {"started": started, "parts": ids, "repaired": repaired, "reward_claimed": reward_claimed,
		"shortcut_used": shortcut_used, "complete": complete}


## Strict: true and applied, or false and nothing changed.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var keys := ["started", "parts", "repaired", "reward_claimed", "shortcut_used", "complete"]
	for k in data:
		if not keys.has(k):
			return false
	for k in keys:
		if k != "parts" and not data.get(k) is bool:
			return false
	if not data.get("parts") is Array:
		return false
	var seen := {}
	for id in data.parts:
		if not id is String or not part_ids().has(id) or seen.has(id):
			return false
		seen[id] = true
	# Each step needs the one before it.
	if (data.repaired and seen.size() < needed()) or (data.reward_claimed and not data.repaired) \
			or (data.shortcut_used and not data.repaired) or (data.complete and not data.shortcut_used) \
			or (not data.started and (not seen.is_empty() or data.repaired)):
		return false
	started = data.started
	parts = seen
	repaired = data.repaired
	reward_claimed = data.reward_claimed
	shortcut_used = data.shortcut_used
	complete = data.complete
	return true
