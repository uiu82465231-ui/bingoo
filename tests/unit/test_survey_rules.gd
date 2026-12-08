extends RefCounted
## Lookout survey rules without scenes: parts once by stable ID, bag-full
## pickups, repair needs 3 parts and happens once, the first-time reward is
## all-or-nothing and can be claimed later, shortcut/arrival ordering, stage
## progression, and the strict SaveV3 "lookout_survey" block.

var t


func run(runner) -> void:
	t = runner
	_content()
	_parts_and_repair()
	_reward()
	_stages()
	_save_block()


func _content() -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid() and db.has_item("survey_part"), "content valid with the survey part", ", ".join(db.errors))
	t.check(db.tune("survey.parts", []).size() == 3 and int(db.tune("survey.parts_needed", 0)) == 3, "three survey parts, three needed")


func _parts_and_repair() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var sv := s.survey
	t.check(sv.repair(s.bag).begins_with("Need 3") and not sv.repaired, "repair refused with no parts")
	t.check(sv.gather_part("survey_part_a", s.bag) == "" and s.bag.count("survey_part") == 1 and sv.started, "part A picked up; survey started")
	t.check(sv.gather_part("survey_part_a", s.bag) != "" and s.bag.count("survey_part") == 1, "the same part point gives once")
	t.check(sv.gather_part("survey_part_z", s.bag) != "", "unknown part refused")
	sv.gather_part("survey_part_b", s.bag)
	t.check(sv.repair(s.bag).contains("have 2") and s.bag.count("survey_part") == 2 and not sv.repaired, "2 of 3 parts: nothing used")
	s.bag.add("ore_cyan", 4)
	s.bag.add("battery", 3)
	s.bag.remove({"survey_part": 2})
	s.bag.add("ore_violet", 1)
	t.check(sv.gather_part("survey_part_c", s.bag).begins_with("Bag full") and not sv.parts.has("survey_part_c")
		and s.bag.count("survey_part") == 0, "bag full: part C stays on the ridge, nothing added")
	s.bag.remove({"ore_violet": 1})
	s.bag.add("survey_part", 2)
	t.check(sv.gather_part("survey_part_c", s.bag) == "" and s.bag.count("survey_part") == 3, "part C picked up")
	t.check(sv.repair(s.bag) == "" and sv.repaired and s.bag.count("survey_part") == 0, "repair uses exactly 3 parts")
	s.bag.add("survey_part", 1)
	t.check(sv.repair(s.bag) != "" and s.bag.count("survey_part") == 1, "second repair does nothing")


func _reward() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var sv := s.survey
	t.check(sv.claim_reward(s.bag).begins_with("Repair"), "no reward before the repair")
	for id in sv.part_ids():
		sv.gather_part(id, s.bag)
	sv.repair(s.bag)
	s.bag.add("ore_cyan", 4)
	s.bag.add("ore_violet", 2)
	s.bag.add("egg_shard", 1)
	var full := JSON.stringify(s.bag.to_array())
	t.check(sv.claim_reward(s.bag).begins_with("Bag full") and not sv.reward_claimed and JSON.stringify(s.bag.to_array()) == full,
		"bag full: no partial reward, it waits")
	t.check(sv.repaired, "repair and shortcut stay while the reward waits")
	s.bag.remove({"egg_shard": 1})
	t.check(sv.claim_reward(s.bag).begins_with("Bag full"), "one free slot is not enough for cells + ration")
	s.bag.remove({"ore_violet": 2})
	t.check(sv.claim_reward(s.bag) == "" and sv.reward_claimed and s.bag.count("battery") == 2 and s.bag.count("trail_ration") == 1,
		"room made: +2 cells, +1 trail ration")
	t.check(sv.claim_reward(s.bag) != "" and s.bag.count("battery") == 2, "the reward is given once")


func _stages() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var sv := s.survey
	t.check(sv.stage() == "explore", "explore before the ridge")
	sv.begin()
	t.check(sv.stage() == "find_parts", "find parts")
	t.check(not sv.note_shortcut() and not sv.arrive_at_ship(), "ramp and arrival mean nothing before the repair")
	for id in sv.part_ids():
		sv.gather_part(id, s.bag)
	t.check(sv.stage() == "repair", "repair once 3 parts are found")
	sv.repair(s.bag)
	t.check(sv.stage() == "use_shortcut", "use the return ramp")
	t.check(not sv.arrive_at_ship() and sv.note_shortcut() and sv.stage() == "return", "ramp used -> return to the ship")
	t.check(sv.arrive_at_ship() and sv.complete and sv.stage() == "complete" and not sv.arrive_at_ship(), "arrival completes the survey once")


func _snap(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _save_block() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	s.survey.gather_part("survey_part_a", s.bag)
	s.survey.gather_part("survey_part_b", s.bag)
	var snap := _snap(s)
	t.check(snap.lookout_survey.parts == ["survey_part_a", "survey_part_b"] and snap.lookout_survey.started, "snapshot carries lookout_survey")
	var a := GameState1B.new()
	a.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(a.load_dict(snap).is_empty() and a.survey.parts.size() == 2 and a.bag.count("survey_part") == 2, "round trip")
	var legacy := snap.duplicate(true)
	legacy.erase("lookout_survey")
	var b := GameState1B.new()
	b.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(b.load_dict(legacy).is_empty() and not b.survey.started and b.survey.parts.is_empty() and b.bag.count("survey_part") == 2,
		"save without the block: fresh survey, bag kept")
	var cases := {
		"repaired without 3 parts": func(d): d.lookout_survey.repaired = true,
		"reward without repair": func(d): d.lookout_survey.reward_claimed = true,
		"shortcut without repair": func(d): d.lookout_survey.shortcut_used = true,
		"unknown part": func(d): d.lookout_survey.parts = ["survey_part_q"],
		"duplicate part": func(d): d.lookout_survey.parts = ["survey_part_a", "survey_part_a"],
		"unknown field": func(d): d.lookout_survey.fuel = 1,
		"not a bool": func(d): d.lookout_survey.complete = "yes",
		"parts but not started": func(d): d.lookout_survey.started = false,
		"SaveV2 with the block": func(d): d.save_version = 2; d.erase("phase2b"); d.erase("forest_camp"); d.erase("forest_route"),
	}
	for label in cases:
		var d := snap.duplicate(true)
		cases[label].call(d)
		var c := GameState1B.new()
		c.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
		var before := JSON.stringify(c.survey.to_dict())
		t.check(not c.load_dict(d).is_empty() and JSON.stringify(c.survey.to_dict()) == before, "rejected: %s" % label)
