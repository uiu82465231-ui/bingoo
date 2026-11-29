extends RefCounted
## SaveV1: round trip, atomic write, corrupt / unsupported / invalid files are
## rejected without touching the file or the running state. Uses a test-only
## directory, never the player's profile save.

const DIR := "user://test_saves"


func run(t) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var svc := SaveService.new(DIR + "/round_trip.json")
	svc.delete_save()

	var s := GameState1B.new()
	s.assign_role("follow", true)
	s.set_location("planet")
	s.bag.add("ore_violet", 1)
	s.die(Vector3(1, 0, -5), Vector3(2, 0.6, -5), Vector3(0, 0.45, 16))
	s.bag.add("ore_cyan", 2)
	s.mine_hit("cyan_landing_a")
	s.station.stored = 0
	s.tick(3.5)
	t.check(svc.save(s), "save writes", svc.last_error)
	t.check(not FileAccess.file_exists(svc.path + ".tmp"), "temp file replaced atomically")
	var data: Dictionary = svc.read().data
	t.check(int(data.save_version) == SaveService.SAVE_VERSION and data.scene_id == "forest_landing",
		"current save_version (%d, Phase 2A SaveV2) + scene id" % SaveService.SAVE_VERSION)

	var loaded := GameState1B.new()
	t.check(svc.load_into(loaded) == SaveService.Status.OK, "load OK", svc.last_error)
	t.check(JSON.stringify(loaded.to_dict()) == JSON.stringify(s.to_dict()), "round trip is lossless")
	t.check(loaded.pet_status == "in_pod" and loaded.beacon != null and loaded.ore_charges.cyan_landing_a == 1,
		"pod, beacon and mined node restored")
	# Loading twice into the same state does not duplicate anything.
	svc.load_into(loaded)
	t.check(loaded.bag.count("ore_cyan") == s.bag.count("ore_cyan") and loaded.beacon.loot.size() == s.beacon.loot.size(),
		"second load does not duplicate items")

	# Second save keeps a .bak of the previous snapshot.
	s.tick(1.0)
	svc.save(s)
	t.check(FileAccess.file_exists(svc.path + ".bak"), "previous snapshot kept as .bak")
	# Failed save preserves the existing snapshot on disk.
	DirAccess.make_dir_recursive_absolute(svc.path + ".tmp")
	var fail_s := GameState1B.new()
	t.check(not svc.save(fail_s) and svc.last_status == SaveService.Status.WRITE_FAILED, "blocked temp path fails save cleanly")
	DirAccess.remove_absolute(svc.path + ".tmp")
	var after_fail := GameState1B.new()
	t.check(svc.has_save() and svc.load_into(after_fail) == SaveService.Status.OK and after_fail.pet_status == s.pet_status,
		"failed save leaves existing save intact")

	# Corrupt JSON.
	_write(DIR + "/corrupt.json", "{\"save_version\": 1, \"bag\": [")
	_expect_reject(t, DIR + "/corrupt.json", SaveService.Status.CORRUPT, "corrupt JSON")
	# Unsupported version (integer and fractional).
	var future := data.duplicate(true)
	future.save_version = SaveService.SAVE_VERSION + 1
	_write(DIR + "/future.json", JSON.stringify(future))
	_expect_reject(t, DIR + "/future.json", SaveService.Status.UNSUPPORTED_VERSION, "save_version %d (future)" % (SaveService.SAVE_VERSION + 1))
	var frac := data.duplicate(true)
	frac.save_version = 1.5
	_write(DIR + "/frac.json", JSON.stringify(frac))
	_expect_reject(t, DIR + "/frac.json", SaveService.Status.UNSUPPORTED_VERSION, "fractional save_version 1.5")
	# Bad nested JSON types must reject cleanly without crashing.
	var bad_types := data.duplicate(true)
	bad_types.player.tools = 123
	bad_types.trip = {"active": true, "role": "follow", "routes": "shortcut"}
	bad_types.trips = [{"role": "follow", "routes": 42}]
	_write(DIR + "/bad_types.json", JSON.stringify(bad_types))
	_expect_reject(t, DIR + "/bad_types.json", SaveService.Status.INVALID, "wrong nested JSON types")
	for field_value in [["hp", {}], ["max_hp", [5]], ["flashlight_on", "true"], ["hp", 1.5]]:
		var malformed := data.duplicate(true)
		malformed.player[field_value[0]] = field_value[1]
		_write(DIR + "/field.json", JSON.stringify(malformed))
		_expect_reject(t, DIR + "/field.json", SaveService.Status.INVALID, "bad player.%s" % field_value[0])
	for field_value in [["planet_id", {}], ["ore_nodes", {"cyan_landing_a": 1.8}], ["deaths", -1],
			["bag", [{"item_id": "battery", "count": {}}]],
			["trips", [{"role": "work", "routes": ["invalid"], "duration_ms": 1, "violet": 1}]]]:
		var malformed := data.duplicate(true)
		malformed[field_value[0]] = field_value[1]
		_write(DIR + "/field.json", JSON.stringify(malformed))
		_expect_reject(t, DIR + "/field.json", SaveService.Status.INVALID, "bad %s" % field_value[0])
	# Unknown IDs / cross-field problems.
	var bad := data.duplicate(true)
	bad.bag = [{"item_id": "ore_gold", "count": 1}]
	bad.pet.status = "working"
	bad.ore_nodes["violet_field_z"] = 1
	_write(DIR + "/bad_ids.json", JSON.stringify(bad))
	_expect_reject(t, DIR + "/bad_ids.json", SaveService.Status.INVALID, "unknown item/node + working pet without station")
	var neg := data.duplicate(true)
	neg.locker = [{"item_id": "ore_cyan", "count": -3}]
	_write(DIR + "/negative.json", JSON.stringify(neg))
	_expect_reject(t, DIR + "/negative.json", SaveService.Status.INVALID, "negative item count")
	var pod := data.duplicate(true)
	pod.pet.pod_position = null
	_write(DIR + "/pod.json", JSON.stringify(pod))
	_expect_reject(t, DIR + "/pod.json", SaveService.Status.INVALID, "in_pod without position")
	# This snapshot was written by the exported SaveService from commit 7654268.
	var legacy := GameState1B.new()
	var old_save := SaveService.new("res://tests/fixtures/saves/save_v1_7654268.json")
	t.check(old_save.load_into(legacy) == SaveService.Status.OK, "previous release SaveV1 loads")
	t.check(legacy.bag.count("ore_violet") == 1 and legacy.trip.routes == ["shortcut"]
			and legacy.pet_status == "following", "legacy inventory, route and Lumen restored")
	# Fixture files checked into the repo.
	for f in ["save_v1_corrupt.json", "save_v2_unsupported.json"]:
		var copy: String = DIR + "/" + f
		_write(copy, FileAccess.get_file_as_string("res://tests/fixtures/saves/" + f))
		var st := SaveService.new(copy).load_into(GameState1B.new())
		t.check(st != SaveService.Status.OK, "fixture %s rejected" % f, SaveService.status_name(st))
	t.check(SaveService.new(DIR + "/missing.json").load_into(GameState1B.new()) == SaveService.Status.NO_SAVE, "missing save -> NO_SAVE")
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


func _write(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _expect_reject(t, p: String, want: SaveService.Status, label: String) -> void:
	var before := FileAccess.get_file_as_string(p)
	var state := GameState1B.new()
	state.bag.add("battery", 1)
	var snapshot := JSON.stringify(state.to_dict())
	var svc := SaveService.new(p)
	var got := svc.load_into(state)
	t.check(got == want, "%s -> %s" % [label, SaveService.status_name(want)], "%s: %s" % [SaveService.status_name(got), svc.last_error])
	t.check(FileAccess.get_file_as_string(p) == before, "%s: file left untouched" % label)
	t.check(JSON.stringify(state.to_dict()) == snapshot, "%s: running state unchanged" % label)
