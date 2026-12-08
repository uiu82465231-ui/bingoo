extends RefCounted
## Phase 4A rover rules without scenes: repair gated by the survey station
## and paid once from the bag, cargo moves (ore only, partial when full, no
## loss or duplication, repeat presses move nothing), unloading into the ship
## locker, haul progress, and the strict SaveV3 "rover" block.

var t


func run(runner) -> void:
	t = runner
	_tuning()
	_repair()
	_cargo()
	_unload_and_craft()
	_save_block()


func _total(inv: Inventory, item_id: String) -> int:
	return inv.count(item_id)


func _tuning() -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid() and db.has_ore_node("quarry_cyan_a") and db.ore_node("quarry_cyan_a").item_id == "ore_cyan",
		"content valid with the quarry ore point", ", ".join(db.errors))
	var rv := RoverState.new(db)
	t.check(rv.repair_cost() == {"battery": 2} and rv.cargo.slots == 2, "repair costs 2 cells; 2 cargo slots")
	t.check(not rv.unlocked and rv.position == RoverState.BAY and rv.cargo.is_empty(), "new rover: broken at the bay, empty")


func _repair() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var rv := s.rover
	s.bag.add("battery", 2)
	t.check(rv.repair(s.bag, false).contains("survey station") and not rv.unlocked and s.bag.count("battery") == 2,
		"no repair before the survey station is online; cells kept")
	s.bag.remove({"battery": 1})
	t.check(rv.repair(s.bag, true).contains("have 1") and not rv.unlocked and s.bag.count("battery") == 1, "1 of 2 cells: nothing used")
	s.bag.add("battery", 1)
	t.check(rv.repair(s.bag, true) == "" and rv.unlocked and s.bag.count("battery") == 0, "repair uses exactly 2 cells")
	s.bag.add("battery", 2)
	t.check(rv.repair(s.bag, true) != "" and s.bag.count("battery") == 2, "second repair does nothing")


func _cargo() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var rv := s.rover
	s.bag.add("ore_cyan", 3)
	t.check(rv.load_from(s.bag).is_empty() and s.bag.count("ore_cyan") == 3, "locked rover takes no cargo")
	rv.unlocked = true
	s.bag.add("battery", 1)
	var moved := rv.load_from(s.bag)
	t.check(moved == {"ore_cyan": 3} and rv.cargo.count("ore_cyan") == 3 and s.bag.count("ore_cyan") == 0
		and s.bag.count("battery") == 1, "loads ore only (cells stay in the bag); reports 3 moved")
	t.check(rv.load_from(s.bag).is_empty() and rv.cargo.count("ore_cyan") == 3, "repeat press moves nothing")
	# Fill: cargo 2 slots x 4 cyan = 8. Bag 3 slots x 4.
	s.bag.remove({"battery": 1})
	s.bag.add("ore_cyan", 8)
	moved = rv.load_from(s.bag)
	t.check(moved == {"ore_cyan": 5} and rv.cargo.count("ore_cyan") == 8 and s.bag.count("ore_cyan") == 3,
		"cargo full: 5 of 8 moved, 3 stay in the bag (total 11 kept)")
	s.bag.add("ore_violet", 2)
	t.check(rv.load_from(s.bag).is_empty() and s.bag.count("ore_violet") == 2, "no slot for violet: nothing lost")
	# Back into the bag (3 cyan + 2 violet, one free slot): only what fits.
	moved = rv.unload_to(s.bag)
	t.check(moved == {"ore_cyan": 5} and s.bag.count("ore_cyan") == 8 and rv.cargo.count("ore_cyan") == 3,
		"bag fills up: 5 cyan taken, 3 stay in the cargo", str(moved))
	t.check(rv.unload_to(s.bag).is_empty() and rv.cargo.count("ore_cyan") == 3, "bag full: repeat press moves nothing")
	t.check(s.bag.count("ore_cyan") + rv.cargo.count("ore_cyan") == 11 and s.bag.count("ore_violet") == 2, "nothing lost or duplicated")


func _unload_and_craft() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var rv := s.rover
	rv.unlocked = true
	s.bag.add("ore_cyan", 4)
	s.bag.add("ore_violet", 1)
	rv.load_from(s.bag)
	var r := s.deposit_from(rv.cargo)
	rv.note_unloaded_to_ship(r.moved)
	t.check(r.moved == {"ore_cyan": 4, "ore_violet": 1} and rv.cargo.is_empty() and s.locker.count("ore_cyan") == 4
		and rv.delivered, "unload at the bay: all ore into the locker")
	t.check(s.deposit_from(rv.cargo).moved.is_empty() and s.locker.count("ore_cyan") == 4, "repeat unload moves nothing")
	t.check(s.craft("craft_battery") == "" and s.locker.count("ore_cyan") == 2 and s.bag.count("battery") == 1,
		"craft_battery uses the hauled cyan from the locker; cell in the bag")
	rv.note_crafted()
	t.check(rv.crafted, "haul loop marked done")
	var fresh := RoverState.new(s.db)
	fresh.note_crafted()
	t.check(not fresh.crafted, "a craft before any delivery is not the haul")


func _snap(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _save_block() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	for id in s.survey.part_ids():
		s.survey.gather_part(id, s.bag)
	s.survey.repair(s.bag)
	s.bag.add("battery", 2)
	s.rover.repair(s.bag, true)
	s.bag.add("ore_cyan", 3)
	s.rover.load_from(s.bag)
	s.rover.park(Vector3(30.5, 0.0, 6.0), 1.25)
	var snap := _snap(s)
	t.check(snap.rover.unlocked and snap.rover.cargo.size() == 1 and snap.rover.cargo[0].item_id == "ore_cyan" and int(snap.rover.cargo[0].count) == 3
		and GameState1B.array_to_vec(snap.rover.position).is_equal_approx(Vector3(30.5, 0, 6)), "snapshot carries the rover block", str(snap.rover))
	var a := GameState1B.new()
	a.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(a.load_dict(snap).is_empty() and a.rover.unlocked and a.rover.cargo.count("ore_cyan") == 3
		and a.rover.position.is_equal_approx(Vector3(30.5, 0, 6)) and is_equal_approx(a.rover.yaw, 1.25), "round trip")
	var legacy := snap.duplicate(true)
	legacy.erase("rover")
	var b := GameState1B.new()
	b.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(b.load_dict(legacy).is_empty() and not b.rover.unlocked and b.rover.position == RoverState.BAY and b.rover.cargo.is_empty(),
		"save without the block: broken rover at the bay")
	var cases := {
		"unknown field": func(d): d.rover.fuel = 3,
		"not a bool": func(d): d.rover.unlocked = "yes",
		"bad position": func(d): d.rover.position = [1, 2],
		"yaw text": func(d): d.rover.yaw = "north",
		"cargo not an array": func(d): d.rover.cargo = {},
		"unknown item": func(d): d.rover.cargo = [{"item_id": "ore_mystery", "count": 1}],
		"non-ore cargo": func(d): d.rover.cargo = [{"item_id": "battery", "count": 1}],
		"over the stack": func(d): d.rover.cargo = [{"item_id": "ore_cyan", "count": 5}],
		"three slots": func(d): d.rover.cargo = [{"item_id": "ore_cyan", "count": 1}, {"item_id": "ore_cyan", "count": 1}, {"item_id": "ore_violet", "count": 1}],
		"cargo while locked": func(d): d.rover.unlocked = false,
		"crafted before delivered": func(d): d.rover.crafted = true,
		"rover before the survey": func(d): d.lookout_survey.repaired = false; d.lookout_survey.reward_claimed = false; d.lookout_survey.shortcut_used = false; d.lookout_survey.complete = false,
		"SaveV2 with the block": func(d): d.save_version = 2; d.erase("phase2b"); d.erase("forest_camp"); d.erase("forest_route"); d.erase("lookout_survey"),
	}
	for label in cases:
		var d := snap.duplicate(true)
		cases[label].call(d)
		var c := GameState1B.new()
		c.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
		var before := JSON.stringify(c.rover.to_dict())
		t.check(not c.load_dict(d).is_empty() and JSON.stringify(c.rover.to_dict()) == before, "rejected: %s" % label)
