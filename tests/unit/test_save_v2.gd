extends RefCounted
## SaveV2: opens a real SaveV1 written by the Phase 1B build (cbeee63) and
## keeps all of its data, rewrites it as SaveV2 with a .bak of the V1 text,
## validates the phase2a block strictly, and survives reloads at each step of
## the egg loop (egg on the ground, hatching, after claiming) without paying a
## reward twice. Only touches user://test_saves.

const DIR := "user://test_saves"
const V1_FIXTURE := "res://tests/fixtures/saves/save_v1_from_1b.json"


func run(t) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_migrate_v1(t)
	_reject_bad_v2(t)
	_reload_through_egg_loop(t)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


## Canonical JSON (numbers decoded the same way, sorted keys).
static func _canon(v: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


func _write(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _migrate_v1(t) -> void:
	var v1_text := FileAccess.get_file_as_string(V1_FIXTURE)
	var v1: Dictionary = JSON.parse_string(v1_text)
	t.check(int(v1.save_version) == 1 and not v1.has("phase2a"), "fixture is a real SaveV1 from the 1B build")
	var path := DIR + "/migrate.json"
	_write(path, v1_text)
	var svc := SaveService.new(path)
	var s := GameState1B.new()
	t.check(svc.load_into(s) == SaveService.Status.OK, "SaveV2 build opens the SaveV1 file", svc.last_error)
	t.check(s.pet_status == "working" and s.station.running and int(s.station.time_left_ms) == int(v1.station.time_left_ms), "Lumen still working, station timer kept")
	t.check(s.trips.size() == 1 and s.trips[0].role == "follow" and s.trips[0].routes == ["shortcut"], "trip history kept")
	t.check(s.locker.count("ore_violet") == 1 and s.locker.count("ore_cyan") == 2, "locker kept")
	t.check(s.beacon != null and _canon(s.beacon.loot) == _canon(v1.beacon.loot), "Beacon and its loot kept")
	t.check(s.deaths == int(v1.deaths) and int(s.game_time_ms) == int(v1.game_time_ms), "deaths and game time kept")
	t.check(s.p2.nest.boss_alive and not s.p2.has_ember() and s.p2.incubator_state() == "empty" and s.p2.difficulty == "standard",
		"Phase 2A starts fresh (Standard, nest live, no Emberling)")
	# Everything that was in V1 serializes back identically.
	var round_trip := s.to_dict()
	var same := true
	for k in round_trip:
		if k == "ore_nodes":
			# Phase 2B adds the Spore moon nodes; V1's own nodes keep their charges.
			var ok := true
			for nid in v1.ore_nodes:
				ok = ok and int(round_trip.ore_nodes.get(nid, -1)) == int(v1.ore_nodes[nid])
			for nid in round_trip.ore_nodes:
				if not v1.ore_nodes.has(nid):
					# Phase 2B Spore moon nodes and the Phase 4A quarry start full.
					ok = ok and (String(nid).begins_with("spore_") or String(nid).begins_with("quarry_") or String(nid).begins_with("hollow_")) \
						and int(round_trip.ore_nodes[nid]) == int(s.db.ore_node(nid).charges)
			same = same and ok
			t.check(ok, "V1 ore nodes kept, new Spore moon and quarry nodes start full", str(round_trip.ore_nodes))
			continue
		if _canon(round_trip[k]) != _canon(v1.get(k)):
			same = false
			t.check(false, "V1 field %s unchanged" % k, "%s vs %s" % [round_trip[k], v1.get(k)])
	t.check(same, "every SaveV1 field round-trips unchanged")
	t.check(svc.save(s), "next save writes", svc.last_error)
	var v2: Dictionary = svc.read().data
	t.check(int(v2.save_version) == SaveService.SAVE_VERSION and v2.has("phase2a"), "rewritten as the current save (V%d) with a phase2a block" % SaveService.SAVE_VERSION)
	t.check(FileAccess.get_file_as_string(path + ".bak") == v1_text, "the original SaveV1 text is kept as .bak")
	var again := GameState1B.new()
	t.check(svc.load_into(again) == SaveService.Status.OK and JSON.stringify(again.to_dict()) == JSON.stringify(s.to_dict())
		and JSON.stringify(again.p2.to_dict()) == JSON.stringify(s.p2.to_dict()), "SaveV2 round trip is lossless")


func _expect_reject(t, data: Dictionary, label: String, want := SaveService.Status.INVALID) -> void:
	var p := DIR + "/bad.json"
	var text := JSON.stringify(data)
	_write(p, text)
	var state := GameState1B.new()
	var before := JSON.stringify(state.to_dict()) + JSON.stringify(state.p2.to_dict())
	var svc := SaveService.new(p)
	var got := svc.load_into(state)
	t.check(got == want, "%s -> %s" % [label, SaveService.status_name(want)], "%s: %s" % [SaveService.status_name(got), svc.last_error])
	t.check(FileAccess.get_file_as_string(p) == text and JSON.stringify(state.to_dict()) + JSON.stringify(state.p2.to_dict()) == before,
		"%s: file and running state untouched" % label)


func _good_v2() -> Dictionary:
	var s := GameState1B.new()
	s.p2.boss_defeated(Vector3(-11, 0, -8))
	s.p2.pickup_drop()
	s.p2.insert_egg()
	s.p2.tick(60.0)
	s.p2.claim_hatch()
	var svc := SaveService.new(DIR + "/good.json")
	return JSON.parse_string(JSON.stringify(svc.snapshot(s)))


func _reject_bad_v2(t) -> void:
	var good := _good_v2()
	var no_block := good.duplicate(true)
	no_block.erase("phase2a")
	_expect_reject(t, no_block, "SaveV2 without phase2a")
	var v1_with := good.duplicate(true)
	v1_with.save_version = 1
	_expect_reject(t, v1_with, "SaveV1 carrying phase2a")
	var cases := {
		"difficulty": func(d): d.phase2a.difficulty = "nightmare",
		"dead pet in Standard": func(d): d.phase2a.pets[0].status = "dead"; d.phase2a.pets[0].hp = 0,
		"critical longer than 25 s": func(d): d.phase2a.pets[0].status = "critical"; d.phase2a.pets[0].hp = 0; d.phase2a.pets[0].incident = {"planet_id": "forest_planet", "position": [0, 0, 0], "remaining_ms": 99000},
		"critical without incident": func(d): d.phase2a.pets[0].status = "critical"; d.phase2a.pets[0].hp = 0,
		"xp/level mismatch": func(d): d.phase2a.pets[0].xp = 45,
		"skill level != pet level": func(d): d.phase2a.pets[0].skill_levels = {"ember_burn": 2},
		"unknown pet field": func(d): d.phase2a.pets[0]["mood"] = "happy",
		"two Emberlings": func(d): d.phase2a.pets.append(d.phase2a.pets[0].duplicate(true)),
		"drop while boss alive": func(d): d.phase2a.nest.boss_alive = true; d.phase2a.ground_drop = {"item_id": "egg_ember", "count": 1, "position": [0, 0, 0], "reason": "first"},
		"more eggs than clears": func(d): d.phase2a.nest.eggs_dropped = 5,
		"unknown thorn id": func(d): d.phase2a.cleared_thorns = ["ThornsMoon"],
		"incubator time too long": func(d): d.phase2a.incubator = {"egg_id": "egg_ember", "trait_id": "ember_red", "remaining_ms": 999999, "boosted": false},
		"incubator bad trait": func(d): d.phase2a.incubator = {"egg_id": "egg_ember", "trait_id": "ember_blue", "remaining_ms": 100, "boosted": false},
		"two companions following": func(d): d.phase2a.pets[0].status = "following"; d.pet.status = "following",
		"rng_state not a number": func(d): d.phase2a.rng_state = 12,
	}
	for label in cases:
		var d := good.duplicate(true)
		cases[label].call(d)
		_expect_reject(t, d, label)


## Save/reload at each step of the egg loop; rewards are never paid twice.
func _reload_through_egg_loop(t) -> void:
	var path := DIR + "/loop.json"
	var svc := SaveService.new(path)
	svc.delete_save()
	var s := GameState1B.new()
	s.p2.boss_defeated(Vector3(-11, 0, -8))
	t.check(svc.save(s), "save with the egg on the ground")
	var a := GameState1B.new()
	svc.load_into(a)
	t.check(a.p2.ground_drop != null and a.p2.ground_drop.item_id == "egg_ember" and not a.p2.nest.boss_alive, "reload before pickup: egg still on the ground, boss still dead")
	t.check(a.p2.pickup_drop() == "" and a.p2.pickup_drop() != "" and a.bag.count("egg_ember") == 1, "one egg from repeated pickups")
	svc.save(a)
	var b := GameState1B.new()
	svc.load_into(b)
	t.check(b.bag.count("egg_ember") == 1 and b.p2.ground_drop == null, "reload after pickup: one egg, nothing on the ground")
	b.p2.insert_egg()
	b.p2.tick(12.5)
	b.p2.tick(1.0 / 60.0)   # fractional ms, as in real play
	var left := ceilf(float(b.p2.incubator.remaining_ms))
	var trait_id: String = b.p2.incubator.trait_id
	svc.save(b)
	var c := GameState1B.new()
	svc.load_into(c)
	t.check(svc.last_status == SaveService.Status.OK and c.p2.incubator_state() == "hatching" and absf(float(c.p2.incubator.remaining_ms) - left) < 1.0 and c.p2.incubator.trait_id == trait_id,
		"reload during hatching: same egg, trait and time left")
	t.check(c.bag.count("egg_ember") == 0, "the egg is not back in the bag")
	c.p2.tick(30.0)
	t.check(c.p2.claim_hatch().result == "new_pet", "claim after reload")
	svc.save(c)
	var d := GameState1B.new()
	svc.load_into(d)
	t.check(d.p2.has_ember() and d.p2.pets.size() == 1 and d.p2.incubator_state() == "empty" and d.p2.hatched_total == 1,
		"reload after claim: one Emberling, empty incubator")
	t.check(d.p2.claim_hatch().error != "" and d.p2.pets.size() == 1, "nothing to claim again after reload")
	# Reload in the middle of Critical keeps the remaining time.
	d.p2.set_ember_follow(true, true, false)
	d.p2.damage_ember(9, Vector3(-10, 0, -8))
	d.tick(7.0)
	d.tick(1.0 / 60.0)
	svc.save(d)
	var e := GameState1B.new()
	svc.load_into(e)
	t.check(svc.last_status == SaveService.Status.OK and e.p2.ember_status() == "critical" and absf(float(e.p2.ember().incident.remaining_ms) - 17984.0) < 1.0 and e.p2.incident_position() == Vector3(-10, 0, -8),
		"reload during Critical: still down, 18 s left, same spot")
