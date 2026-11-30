extends RefCounted
## Phase 4B drone rules without scenes: unlock gated by the rover and paid once
## from the bag, scan range and the one pin (repeat scans keep it), haul and
## craft progress, and the strict SaveV3 "drone" block.

var t


func run(runner) -> void:
	t = runner
	_tuning()
	_unlock()
	_scan_and_pin()
	_progress()
	_save_block()


func _tuning() -> void:
	var db := ContentDB.load_default()
	var dr := DroneState.new(db)
	t.check(db.is_valid() and dr.site_ids() == ["hollow_cyan_vein"] and db.has_ore_node(dr.site_ore("hollow_cyan_vein")),
		"one scan site with a stable id and its ore node", ", ".join(db.errors))
	t.check(dr.unlock_cost() == {"battery": 2} and float(dr.cfg("radius_m", 0)) > 0.0 and float(dr.cfg("flight_s", 0)) > 0.0,
		"unlock cost, range and flight time come from tuning")
	t.check(not dr.unlocked and dr.pin == "" and dr.found.is_empty(), "new drone: locked, no pin")


func _unlock() -> void:
	var s := GameState1B.new()
	var dr := s.drone
	s.bag.add("battery", 2)
	t.check(dr.unlock(s.bag, false).contains("rover") and not dr.unlocked and s.bag.count("battery") == 2, "no drone before the rover runs; cells kept")
	s.bag.remove({"battery": 1})
	t.check(dr.unlock(s.bag, true).contains("have 1") and not dr.unlocked and s.bag.count("battery") == 1, "1 of 2 cells: nothing used")
	s.bag.add("battery", 1)
	t.check(dr.unlock(s.bag, true) == "" and dr.unlocked and s.bag.count("battery") == 0, "set up with exactly 2 cells")
	s.bag.add("battery", 2)
	t.check(dr.unlock(s.bag, true) != "" and s.bag.count("battery") == 2, "second set-up does nothing")


func _scan_and_pin() -> void:
	var s := GameState1B.new()
	var dr := s.drone
	var site := dr.site_position("hollow_cyan_vein")
	t.check(dr.scan(site).site == "", "a locked drone scans nothing")
	dr.unlocked = true
	var r := float(dr.cfg("scan_radius_m", 7.0))
	t.check(dr.scan(site + Vector3(r + 0.5, 3.5, 0)).site == "" and dr.pin == "", "out of range: no pin")
	t.check(is_equal_approx(dr.nearest_unfound(site + Vector3(10, 0, 0)), 10.0), "scanner signal gives the distance")
	var a := dr.scan(site + Vector3(r - 0.5, 3.5, 0))
	t.check(a.site == "hollow_cyan_vein" and a.new and dr.pin == "hollow_cyan_vein" and dr.found.size() == 1, "in range: found and pinned")
	var b := dr.scan(site + Vector3(1, 3.5, 1))
	t.check(b.site == "hollow_cyan_vein" and not b.new and dr.found.size() == 1 and dr.pin == "hollow_cyan_vein", "scan again: same pin, nothing new")
	t.check(dr.nearest_unfound(site) == INF, "no signal once found")


func _progress() -> void:
	var s := GameState1B.new()
	var dr := s.drone
	dr.unlocked = true
	t.check(not dr.note_hauled({"ore_cyan": 3}, true), "no haul before a pin")
	dr.scan(dr.site_position("hollow_cyan_vein"))
	t.check(not dr.note_hauled({"ore_cyan": 3}, false), "no haul while the site is untouched")
	t.check(not dr.note_hauled({"ore_violet": 1}, true), "the wrong ore is not the haul")
	t.check(not dr.note_crafted(), "no craft before the haul")
	t.check(dr.note_hauled({"ore_cyan": 3}, true) and dr.hauled, "scanned ore delivered")
	t.check(dr.note_crafted() and dr.crafted and not dr.note_crafted(), "craft completes the loop once")


func _snap(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _save_block() -> void:
	var s := GameState1B.new()
	for id in s.survey.part_ids():
		s.survey.gather_part(id, s.bag)
	s.survey.repair(s.bag)
	s.bag.add("battery", 4)
	s.rover.repair(s.bag, true)
	s.drone.unlock(s.bag, true)
	s.drone.scan(s.drone.site_position("hollow_cyan_vein"))
	var snap := _snap(s)
	t.check(snap.drone.unlocked and snap.drone.pin == "hollow_cyan_vein" and snap.drone.found == ["hollow_cyan_vein"], "snapshot carries the drone block")
	var a := GameState1B.new()
	t.check(a.load_dict(snap).is_empty() and a.drone.unlocked and a.drone.pin == "hollow_cyan_vein" and a.rover.unlocked, "round trip")
	var legacy := snap.duplicate(true)
	legacy.erase("drone")
	var b := GameState1B.new()
	t.check(b.load_dict(legacy).is_empty() and not b.drone.unlocked and b.drone.pin == "" and b.rover.unlocked and b.survey.repaired,
		"save without the block: drone locked, rover and survey kept")
	var cases := {
		"unknown field": func(d): d.drone.altitude = 3,
		"not a bool": func(d): d.drone.unlocked = 1,
		"found not an array": func(d): d.drone.found = "hollow_cyan_vein",
		"unknown site": func(d): d.drone.found = ["mystery_site"]; d.drone.pin = "",
		"duplicate site": func(d): d.drone.found = ["hollow_cyan_vein", "hollow_cyan_vein"],
		"pin not found": func(d): d.drone.found = []; d.drone.pin = "hollow_cyan_vein",
		"found while locked": func(d): d.drone.unlocked = false,
		"hauled without a pin": func(d): d.drone.found = []; d.drone.pin = ""; d.drone.hauled = true,
		"crafted before hauled": func(d): d.drone.crafted = true,
		"drone before the rover": func(d): d.rover.unlocked = false,
		"SaveV2 with the block": func(d): d.save_version = 2; d.erase("phase2b"); d.erase("forest_camp"); d.erase("forest_route"); d.erase("lookout_survey"); d.erase("rover"),
	}
	for label in cases:
		var d := snap.duplicate(true)
		cases[label].call(d)
		var c := GameState1B.new()
		var before := JSON.stringify(c.drone.to_dict())
		t.check(not c.load_dict(d).is_empty() and JSON.stringify(c.drone.to_dict()) == before, "rejected: %s" % label)
