extends RefCounted
## Phase 2B rules without scenes: content (planet, local resource, recipe,
## PetGear), the atmosphere rule, Star Map travel checks, travelling with
## Lumen on Work and Emberling without gear, the Spore rebreather, and that
## the home planet's progress survives a round trip.

var t


func run(runner) -> void:
	t = runner
	_content()
	_travel_checks()
	_travel_alone_and_back()
	_rebreather()
	_death_and_blockers_on_moon()
	_load_validation()


func _with_ember(s: GameState1B, following := true) -> void:
	s.p2.boss_defeated(Vector3(-11, 0, -8))
	s.p2.pickup_drop()
	s.p2.insert_egg()
	s.tick(45.0)
	s.p2.claim_hatch()
	if following:
		s.p2.set_ember_follow(true, true, false)


func _content() -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid(), "content + tuning valid with 2B data", ", ".join(db.errors))
	t.check(db.has_planet("spore_moon") and db.planet("spore_moon").environment_id == "spore_haze", "Spore moon has the spore_haze environment")
	t.check(db.item("ore_spore").kind == "resource" and db.recipe("craft_rebreather").station_id == "pet_pad", "spore crystal + rebreather recipe at the pet pad")
	t.check(db.pet_gear("spore_rebreather").supported_environments == ["spore_haze"], "PetGear spore_rebreather supports spore_haze")
	t.check(db.can_breathe("ember_beetle", null, "forest_planet") and not db.can_breathe("ember_beetle", null, "spore_moon"),
		"Emberling breathes forest air, not spore haze")
	t.check(db.can_breathe("ember_beetle", "spore_rebreather", "spore_moon"), "Emberling + rebreather breathes spore haze")
	t.check(not db.can_breathe("glow_pet", null, "spore_moon"), "Lumen cannot breathe spore haze")
	var bad := ContentDB.from_dictionaries(_gear_without_recipe(db), db.tuning)
	t.check(not bad.is_valid(), "PetGear with an unknown recipe is rejected", ", ".join(bad.errors))
	var spore_nodes := 0
	for nid in db.ore_node_ids():
		if db.ore_node(nid).item_id == "ore_spore":
			spore_nodes += 1
	t.check(spore_nodes == 3, "three spore crystal nodes in tuning")


func _gear_without_recipe(db: ContentDB) -> Dictionary:
	var c: Dictionary = db.content.duplicate(true)
	c.pet_gear[0].recipe_id = "craft_nothing"
	return c


func _travel_checks() -> void:
	var s := GameState1B.new()
	var chk := s.p2b.travel_check("spore_moon")
	t.check(chk.ok and chk.blockers.is_empty(), "fresh game on the ship may fly to the Spore moon", str(chk))
	t.check(not s.p2b.travel_check("forest_planet").ok, "cannot fly to where you already are")
	t.check(not s.p2b.travel_check("nowhere").ok, "unknown destination refused")
	s.set_location("planet")
	t.check(not s.p2b.travel_check("spore_moon").ok and s.p2b.travel_check("spore_moon").blockers.has("Board the ship to fly"),
		"must be on the ship to fly")
	s.set_location("ship")
	s.beacon = {"id": "beacon_1", "planet_id": "forest_planet", "position": Vector3(1, 0, 1), "loot": [{"item_id": "ore_cyan", "count": 1}]}
	t.check(not s.p2b.travel_check("spore_moon").ok, "a Beacon left here blocks travel")
	s.beacon = null
	s.assign_role("follow", true)
	s.pet_status = GameState1B.STATUS_IN_POD
	s.pod_position = Vector3(2, 0, 2)
	t.check(not s.p2b.travel_check("spore_moon").ok, "Lumen in a stasis pod blocks travel")
	var e := GameState1B.new()
	_with_ember(e)
	e.set_location("planet")
	e.p2.damage_ember(10, Vector3(1, 0, 1))
	e.set_location("ship")   # leaving it behind resolves Critical (Standard): back on the ship
	t.check(e.p2b.travel_check("spore_moon").ok, "Emberling recovered to the ship: travel allowed")
	var notes := GameState1B.new()
	_with_ember(notes)
	notes.assign_role("work", true)
	var n: Array = notes.p2b.travel_check("spore_moon").notes
	t.check(n.size() == 2 and String(n[0]).contains("Lumen (WORK) stays on the ship") and String(n[1]).contains("cannot breathe spore haze")
		and String(n[1]).contains("explore alone"), "Star Map notes: Lumen works on, Emberling waits aboard without gear", str(n))


func _travel_alone_and_back() -> void:
	var s := GameState1B.new()
	_with_ember(s)
	s.assign_role("work", true)
	s.set_location("planet")
	s.p2.use_skill("ThornsSouth")
	s.mine_hit("cyan_landing_a")
	s.set_location("ship")
	var forest_before := [JSON.stringify(s.ore_charges), JSON.stringify(s.p2.cleared_thorns), JSON.stringify(s.p2.nest),
		JSON.stringify(s.trips), s.shortcut_open, JSON.stringify(s.locker.to_array())]
	var r := s.p2b.travel("spore_moon")
	t.check(r.ok and s.planet_id == "spore_moon" and r.rested == ["Emberling"], "travel: Emberling without gear rests on the ship", str(r))
	t.check(s.p2.ember_status() == "ship" and s.pet_status == "working" and s.station.running, "Lumen still on Work, station running")
	t.check(s.p2.set_ember_follow(true, true, false).contains("cannot breathe"), "Emberling cannot be sent out in spore haze without gear")
	t.check(s.assign_role("follow", true).contains("cannot breathe"), "Lumen cannot follow in spore haze")
	s.set_location("planet")
	t.check(not s.trip.active, "walking out on the Spore moon starts no forest trip")
	var stored := s.station.stored
	s.tick(20.0)
	t.check(s.station.stored > stored, "Lumen's station keeps producing while you explore the moon", "%d -> %d" % [stored, s.station.stored])
	t.check(s.mine_hit("spore_a") == "" and s.bag.count("ore_spore") == 1, "spore crystal mined on the moon")
	t.check(s.objective().contains("spore crystals (1/2)"), "objective guides to the rebreather", s.objective())
	s.set_location("ship")
	t.check(s.p2b.travel("forest_planet").ok and s.planet_id == "forest_planet" and s.p2b.travels == 2, "flew home")
	var forest_after := [JSON.stringify(s.ore_charges.duplicate().merged({"spore_a": 2}, true)), JSON.stringify(s.p2.cleared_thorns), JSON.stringify(s.p2.nest),
		JSON.stringify(s.trips), s.shortcut_open, JSON.stringify(s.locker.to_array())]
	t.check(JSON.stringify(forest_after) == JSON.stringify(forest_before), "home progress (ores, thorns, nest, trips, shortcut, locker) unchanged after the round trip",
		"%s vs %s" % [forest_after, forest_before])
	t.check(s.p2.set_ember_follow(true, true, false) == "", "at home Emberling can follow again")


func _rebreather() -> void:
	var s := GameState1B.new()
	_with_ember(s, false)
	s.p2b.travel("spore_moon")
	s.bag.add("ore_spore", 1)
	t.check(s.p2b.craft_rebreather() != "" and s.bag.count("ore_spore") == 1 and s.p2b.gear_items() == 0, "craft needs 2 spore crystals; nothing consumed on failure")
	s.bag.add("ore_spore", 1)
	t.check(s.p2b.craft_rebreather().contains("Battery") and s.bag.count("ore_spore") == 2, "craft also needs a battery cell")
	s.locker.add("battery", 1)
	t.check(s.p2b.craft_rebreather() == "" and s.p2b.gear_items() == 1 and s.bag.count("ore_spore") == 0 and s.locker.count("battery") == 0,
		"crafted: 2 spore + 1 cell (from the locker) -> 1 rebreather")
	s.bag.add("ore_spore", 2)
	s.bag.add("battery", 1)
	t.check(s.p2b.craft_rebreather() != "" and s.p2b.gear_items() == 1, "only one rebreather")
	t.check(s.p2b.fit_rebreather(false) != "", "gear is fitted on the ship only")
	t.check(s.p2b.fit_rebreather(true) == "" and s.p2.ember().gear_id == "spore_rebreather" and s.p2b.gear_items() == 0, "fitted on Emberling")
	t.check(s.p2b.fit_rebreather(true) != "" and s.p2b.craft_rebreather() != "", "no second fit or craft once fitted")
	t.check(s.p2.set_ember_follow(true, true, false) == "", "with the rebreather Emberling goes out in spore haze")
	s.set_location("planet")
	t.check(s.p2.ember_following(), "Emberling follows on the Spore moon")
	s.set_location("ship")
	var home_notes: Array = s.p2b.travel_check("forest_planet").notes
	t.check(home_notes.has("Emberling breathes forest air"), "map note at home", str(home_notes))
	var r := s.p2b.travel("forest_planet")
	t.check(r.ok and r.rested.is_empty() and s.p2.ember_following(), "gear on: Emberling stays following when flying home")
	t.check(s.p2b.travel_check("spore_moon").notes.has("Emberling: Spore rebreather fitted, it can go out in spore haze"), "map note: gear fitted")
	var r2 := s.p2b.travel("spore_moon")
	t.check(r2.ok and r2.rested.is_empty() and s.p2.ember_following(), "and back to the moon")
	var nogear := GameState1B.new()
	t.check(nogear.p2b.fit_rebreather(true).contains("No pet"), "no Emberling, nothing to fit")


func _death_and_blockers_on_moon() -> void:
	var s := GameState1B.new()
	_with_ember(s)
	s.p2.ember().gear_id = "spore_rebreather"
	s.p2b.travel("spore_moon")
	s.set_location("planet")
	s.mine_hit("spore_b")
	var res := s.die(Vector3(1, 0, 4), Vector3(1, 0, 4.5), Vector3(-2, 0.45, 16.3), Vector3(1.5, 0, 4.0))
	t.check(res.beacon == "created" and s.beacon.planet_id == "spore_moon", "death on the moon leaves the Beacon on the moon")
	t.check(res.ember == "pod" and s.p2.ember().incident.planet_id == "spore_moon", "Emberling's Pod is on the moon")
	var chk := s.p2b.travel_check("forest_planet")
	t.check(not chk.ok and chk.blockers.size() == 2, "Beacon + Emberling Pod block flying home", str(chk.blockers))
	t.check(s.objective().contains("Emberling") or s.objective().contains("Beacon"), "objective: rescue first", s.objective())
	s.set_location("planet")
	s.recover_beacon()
	s.p2.release_ember_pod()
	s.set_location("ship")
	t.check(s.p2b.travel_check("forest_planet").ok, "after recovering both, the ship may fly")


func _snapshot(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _load_validation() -> void:
	var s := GameState1B.new()
	_with_ember(s)
	s.assign_role("work", true)
	s.p2b.travel("spore_moon")
	var good := _snapshot(s)
	var fresh := GameState1B.new()
	t.check(fresh.load_dict(good).is_empty() and fresh.planet_id == "spore_moon" and fresh.p2b.travels == 1, "SaveV3 body on the moon loads")
	var cases := {
		"Emberling following on the moon without gear": func(d): d.phase2a.pets[0].status = "following",
		"Lumen following on the moon": func(d): d.pet.status = "following"; d.station.running = false,
		"unknown gear": func(d): d.phase2a.pets[0].gear_id = "magic_mask",
		"Beacon on another planet": func(d): d.beacon = {"id": "beacon_1", "planet_id": "forest_planet", "position": [0, 0, 0], "loot": [{"item_id": "ore_cyan", "count": 1}]},
		"away without travelling": func(d): d.phase2b.travels = 0,
		"current planet not visited": func(d): d.phase2b.visited = ["forest_planet"],
		"unknown planet": func(d): d.planet_id = "mars",
		"phase2b unknown field": func(d): d.phase2b.fuel = 3,
		"SaveV3 without phase2b": func(d): d.erase("phase2b"),
		"ore node charges not a number": func(d): d.ore_nodes.spore_a = "two",
	}
	for label in cases:
		var d: Dictionary = good.duplicate(true)
		cases[label].call(d)
		var st := GameState1B.new()
		var before := JSON.stringify(st.to_dict())
		var errs := st.load_dict(d)
		t.check(not errs.is_empty() and JSON.stringify(st.to_dict()) == before, "rejected: %s" % label, ", ".join(errs))
