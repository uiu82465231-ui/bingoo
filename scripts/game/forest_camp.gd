class_name ForestCamp
extends RefCounted

var powered := false
var claimed := false
var looted := false

func standing() -> String:
	if looted:
		return "HOSTILE"
	return "FRIENDLY" if powered else "NEUTRAL"

## An empty error means the entire interaction committed.
func act(action: String, bag: Inventory) -> String:
	if looted:
		return "Cache empty. The camp is hostile." if action == "camp_cache" else "The camp is hostile: no repairs, rewards or trade."
	match action:
		"camp_generator":
			if powered:
				return "Generator already running."
			if not bag.remove({"ore_cyan": 2}):
				return "Repair requires 2 cyan ore in your bag."
			powered = true
		"camp_trader":
			if not powered or claimed:
				return "Repair reward unavailable."
			if bag.space_for("battery") < 2:
				return "Make room for 2 cells."
			bag.add("battery", 2)
			claimed = true
		"camp_trade":
			if not powered:
				return "Repair the generator to trade."
			if bag.count("ore_cyan") == 0:
				return "Trade requires 1 cyan ore."
			if not bag.exchange({"ore_cyan": 1}, "battery", 1):
				return "Make room for a cell."
		"camp_cache":
			if bag.space_for("battery") < 3:
				return "Make room for 3 cells before raiding."
			bag.add("battery", 3)
			looted = true
		_:
			return "Unknown camp action."
	return ""

func to_dict() -> Dictionary:
	return {"powered": powered, "claimed": claimed, "looted": looted}

func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in ["powered", "claimed", "looted"]:
		if not data.get(key) is bool:
			return false
	if data.claimed and not data.powered:
		return false
	powered = data.powered
	claimed = data.claimed
	looted = data.looted
	return true
