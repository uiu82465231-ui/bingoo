extends RefCounted
## SaveV3: opens a real SaveV2 written by the Phase 2A build (929b454) and a
## real SaveV1 from the 1B build, keeps their data, rewrites them as SaveV3
## (phase2b block), and round-trips a save made on the Spore moon (planet,
## position, bag, gear, Emberling, home progress). Bad files are refused and
## left untouched. Only touches user://test_saves.

const DIR := "user://test_saves"
const V1_FIXTURE := "res://tests/fixtures/saves/save_v1_from_1b.json"
const V2_FIXTURE := "res://tests/fixtures/saves/save_v2_from_2a.json"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	_migrate_v2()
	_migrate_v1()
	_moon_round_trip()
	_reject_bad_files()
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


static func _canon(v: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


func _write(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _migrate_v2() -> void:
	var v2_text := FileAccess.get_file_as_string(V2_FIXTURE)
	var v2: Dictionary = JSON.parse_string(v2_text)
	t.check(int(v2.save_version) == 2 and v2.has("phase2a") and not v2.has("phase2b"), "fixture is a real SaveV2 from the 2A build")
	var path := DIR + "/migrate_v2.json"
	_write(path, v2_text)
	var svc := SaveService.new(path)
	var s := GameState1B.new()
	t.check(svc.load_into(s) == SaveService.Status.OK, "SaveV3 build opens the SaveV2 file", svc.last_error)
	t.check(s.planet_id == "forest_planet" and s.p2b.travels == 0 and s.p2b.visited == ["forest_planet"], "Phase 2B starts fresh at home")
	t.check(s.p2.ember_following() and s.p2.ember().gear_id == null and int(s.p2.ember().xp) == 10, "Emberling kept (following, Lv1, 10 XP, no gear)")
	t.check(s.p2.cleared_thorns == ["ThornsSouth"] and not s.p2.nest.boss_alive and s.p2.hatched_total == 1, "2A progress kept")
	t.check(s.pet_status == "working" and s.bag.count("battery") == 3 and s.locker.count("ore_violet") == 1 and s.trips.size() == 1,
		"Lumen, bag, locker and trips kept")
	var round_trip := s.to_dict()
	var same := true
	for k in round_trip:
		if k == "ore_nodes":
			for nid in v2.ore_nodes:
				same = same and int(round_trip.ore_nodes[nid]) == int(v2.ore_nodes[nid])
			continue
		if _canon(round_trip[k]) != _canon(v2.get(k)):
			same = false
			t.check(false, "V2 field %s unchanged" % k, "%s vs %s" % [round_trip[k], v2.get(k)])
	t.check(same and _canon(s.p2.to_dict()) == _canon(v2.phase2a), "every SaveV2 field and the phase2a block round-trip unchanged")
	t.check(svc.save(s), "next save writes", svc.last_error)
	var v3: Dictionary = svc.read().data
	t.check(int(v3.save_version) == 3 and v3.has("phase2a") and v3.has("phase2b"), "rewritten as SaveV3 with phase2a + phase2b")
	t.check(FileAccess.get_file_as_string(path + ".bak") == v2_text, "the original SaveV2 text is kept as .bak")


func _migrate_v1() -> void:
	var path := DIR + "/migrate_v1.json"
	_write(path, FileAccess.get_file_as_string(V1_FIXTURE))
	var svc := SaveService.new(path)
	var s := GameState1B.new()
	t.check(svc.load_into(s) == SaveService.Status.OK and s.planet_id == "forest_planet" and not s.p2.has_ember(), "SaveV1 still opens", svc.last_error)
	t.check(svc.save(s) and int(svc.read().data.save_version) == 3, "SaveV1 is rewritten as SaveV3")


func _moon_round_trip() -> void:
	var path := DIR + "/moon.json"
	_write(path, FileAccess.get_file_as_string(V2_FIXTURE))
	var svc := SaveService.new(path)
	var s := GameState1B.new()
	svc.load_into(s)
	var home := [_canon(s.p2.cleared_thorns), _canon(s.p2.nest), _canon(s.trips), _canon(s.locker.to_array())]
	t.check(s.p2b.travel("spore_moon").ok, "fly to the Spore moon")
	s.set_location("planet")
	s.mine_hit("spore_a")
	s.mine_hit("spore_a")
	s.checkpoint_position = Vector3(-6.5, 0.0, -1.0)
	t.check(svc.save(s), "save out on the moon", svc.last_error)
	var a := GameState1B.new()
	t.check(svc.load_into(a) == SaveService.Status.OK, "reload on the moon", svc.last_error)
	t.check(a.planet_id == "spore_moon" and a.location == "planet" and a.checkpoint_position == Vector3(-6.5, 0.0, -1.0),
		"planet, location and position kept")
	t.check(a.bag.count("ore_spore") == 2 and int(a.ore_charges.spore_a) == 0, "spore crystals in the bag; node stays mined")
	t.check(a.p2.ember_status() == "ship" and a.pet_status == "working", "Emberling still waits aboard, Lumen still works")
	t.check([_canon(a.p2.cleared_thorns), _canon(a.p2.nest), _canon(a.trips), _canon(a.locker.to_array())] == home, "home planet progress kept")
	a.set_location("ship")
	t.check(a.p2b.craft_rebreather() == "" and a.p2b.fit_rebreather(true) == "" and a.p2.set_ember_follow(true, true, false) == "",
		"craft + fit + Emberling follows on the moon")
	t.check(svc.save(a), "save with gear", svc.last_error)
	var b := GameState1B.new()
	t.check(svc.load_into(b) == SaveService.Status.OK and b.p2.ember().gear_id == "spore_rebreather" and b.p2.ember_following()
		and b.p2b.gear_items() == 0 and b.bag.count("ore_spore") == 0, "reload: gear fitted, Emberling following, nothing duplicated", svc.last_error)
	t.check(_canon(b.to_dict()) == _canon(a.to_dict()) and _canon(b.p2.to_dict()) == _canon(a.p2.to_dict())
		and _canon(b.p2b.to_dict()) == _canon(a.p2b.to_dict()), "SaveV3 round trip is lossless")


func _expect_reject(data: Dictionary, label: String, want := SaveService.Status.INVALID) -> void:
	var p := DIR + "/bad.json"
	var text := JSON.stringify(data)
	_write(p, text)
	var st := GameState1B.new()
	var before := JSON.stringify(st.to_dict()) + JSON.stringify(st.p2b.to_dict())
	var svc := SaveService.new(p)
	var got := svc.load_into(st)
	t.check(got == want, "%s -> %s" % [label, SaveService.status_name(want)], "%s: %s" % [SaveService.status_name(got), svc.last_error])
	t.check(FileAccess.get_file_as_string(p) == text and JSON.stringify(st.to_dict()) + JSON.stringify(st.p2b.to_dict()) == before,
		"%s: file and running state untouched" % label)


func _reject_bad_files() -> void:
	var v2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(V2_FIXTURE))
	var on_moon := v2.duplicate(true)
	on_moon.planet_id = "spore_moon"
	_expect_reject(on_moon, "SaveV2 claiming the Spore moon")
	var v2_with_b := v2.duplicate(true)
	v2_with_b.phase2b = {"travels": 0, "visited": ["forest_planet"]}
	_expect_reject(v2_with_b, "SaveV2 carrying a phase2b block")
	var s := GameState1B.new()
	var v3: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new(DIR + "/x.json").snapshot(s)))
	var no_b := v3.duplicate(true)
	no_b.erase("phase2b")
	_expect_reject(no_b, "SaveV3 without phase2b")
	var future := v3.duplicate(true)
	future.save_version = 4
	_expect_reject(future, "save_version 4", SaveService.Status.UNSUPPORTED_VERSION)
	var moon_no_gear: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(V2_FIXTURE))
	moon_no_gear.save_version = 3
	moon_no_gear.planet_id = "spore_moon"
	moon_no_gear.phase2b = {"travels": 1, "visited": ["forest_planet", "spore_moon"]}
	_expect_reject(moon_no_gear, "Emberling following on the moon without gear")
	moon_no_gear.phase2a.pets[0].gear_id = "spore_rebreather"
	var p := DIR + "/ok.json"
	_write(p, JSON.stringify(moon_no_gear))
	var st := GameState1B.new()
	t.check(SaveService.new(p).load_into(st) == SaveService.Status.OK and st.p2.ember_following() and st.planet_id == "spore_moon",
		"same file with the rebreather fitted is valid")
