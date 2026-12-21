extends RefCounted
## RC2-A BUG-07A regression suite: SaveV3 consistency, shared entry-point validation,
## controlled RC1 migration, and atomic rollback (live state & disk file untouched on rejection).

const SAVE_PATH := "user://test_saves/rc2a_save_invariants.json"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	var db := ContentDB.load_default()
	var saver := SaveService.new(SAVE_PATH)
	saver.delete_save()

	# 1. Valid Legacy SaveV3 fixture accepted cleanly (habitat_s14 absent -> habitat.enabled == false)
	var leg_text := FileAccess.get_file_as_string("res://tests/fixtures/saves/save_v3_from_2b.json")
	var leg_state := GameState1B.new(db)
	t.check(saver.import_json(leg_text, leg_state) == SaveService.Status.OK and not leg_state.habitat.enabled,
		"RC2-A 07A: valid Legacy SaveV3 fixture accepted with Legacy rules")

	# 2. Valid S14 Standard save (no claimed_parts / expedition_complete keys) migrates cleanly
	var s14 := GameState1B.new(db)
	s14.habitat.enabled = true
	s14.habitat.repaired = true
	s14.habitat.energy_kj = 32.0
	s14.guardians.mark_defeated("vespara")
	s14.guardians.claim_reward("vespara", s14.bag, s14.locker)
	var s14_snap := saver.snapshot(s14)
	s14_snap.habitat_s14.erase("claimed_parts")
	s14_snap.habitat_s14.erase("expedition_complete")
	var s14_out := GameState1B.new(db)
	t.check(saver.import_json(JSON.stringify(s14_snap), s14_out) == SaveService.Status.OK
		and s14_out.habitat.enabled and s14_out.habitat.repaired and s14_out.guardians.is_defeated("vespara")
		and s14_out.claim_ship_part("vespara"),
		"RC2-A 07A: valid S14 Standard save migrates cleanly and permits ship part claim")

	# 3. Valid S15 partial progression preserved + persisted to disk as our golden baseline
	var s15 := GameState1B.new(db)
	s15.habitat.enabled = true
	s15.habitat.repaired = true
	s15.habitat.console_seen = true
	s15.habitat.energy_kj = 45.0
	s15.game_time_ms = 123456.0
	s15.bag.add("ore_cyan", 4)
	s15.guardians.mark_defeated("neravoss")
	t.check(s15.claim_ship_part("neravoss") and s15.install_ship_part("thruster_core"),
		"RC2-A 07A: partial S15 progression setup (1/3 installed)")
	s15.guardians.mark_defeated("vespara")
	t.check(s15.claim_ship_part("vespara"),
		"RC2-A 07A: partial S15 progression setup (2nd part claimed in locker)")
	t.check(saver.save(s15), "RC2-A 07A: golden S15 save written to disk")
	var disk_before := FileAccess.get_file_as_string(SAVE_PATH)

	# Repeated loads remain deterministic and preserve exact partial state
	var loaded1 := GameState1B.new(db)
	var loaded2 := GameState1B.new(db)
	t.check(saver.load_into(loaded1) == SaveService.Status.OK and saver.load_into(loaded2) == SaveService.Status.OK
		and loaded1.habitat.installed == ["thruster_core"] and loaded1.habitat.claimed_parts == ["thruster_core", "life_support_regulator"]
		and loaded1.locker.count("life_support_regulator") == 1 and loaded1.bag.count("ore_cyan") == 4
		and JSON.stringify(saver.snapshot(loaded1)) == JSON.stringify(saver.snapshot(loaded2)),
		"RC2-A 07A: valid S15 partial progress preserved identically across repeated loads")

	# Helper to assert atomic rejection on BOTH import_json AND load_into (using a scratch file for load_into)
	var tmp_saver := SaveService.new("user://test_saves/rc2a_save_invalid_tmp.json")
	var live_before := JSON.stringify(saver.snapshot(loaded1))
	var invalid_cases: Array = []

	# Case C: Invalid scene_id and invalid planet_id
	var bad_scene := saver.snapshot(s15)
	bad_scene.scene_id = "INVALID_SCENE_XYZ"
	invalid_cases.append({"name": "invalid scene_id", "data": bad_scene, "status": SaveService.Status.INVALID})

	var bad_planet := saver.snapshot(s15)
	bad_planet.planet_id = "mars_invalid"
	invalid_cases.append({"name": "invalid planet_id", "data": bad_planet, "status": SaveService.Status.INVALID})

	# SaveV1 carrying phase2b block
	var bad_v1 := saver.snapshot(s15)
	bad_v1.save_version = 1
	invalid_cases.append({"name": "SaveV1 carrying later phase2b block", "data": bad_v1, "status": SaveService.Status.INVALID})

	# Duplicate installed ID
	var dup_inst := saver.snapshot(s15)
	dup_inst.habitat_s14.installed = ["thruster_core", "thruster_core"]
	invalid_cases.append({"name": "duplicate installed part ID", "data": dup_inst, "status": SaveService.Status.INVALID})

	# Unknown installed part ID
	var unk_inst := saver.snapshot(s15)
	unk_inst.habitat_s14.installed = ["warp_drive_fake"]
	invalid_cases.append({"name": "unknown installed part ID", "data": unk_inst, "status": SaveService.Status.INVALID})

	# Case A: 0 Guardians defeated, 3 installed, expedition_complete = true
	var fresh_std := GameState1B.new(db)
	fresh_std.habitat.enabled = true
	fresh_std.habitat.repaired = true
	var forged_a := saver.snapshot(fresh_std)
	forged_a.habitat_s14.claimed_parts = HabitatStateS14.PARTS.duplicate()
	forged_a.habitat_s14.installed = HabitatStateS14.PARTS.duplicate()
	forged_a.habitat_s14.expedition_complete = true
	invalid_cases.append({"name": "Case A forged 0-defeat 3-installed complete", "data": forged_a, "status": SaveService.Status.INVALID})

	# Partial forged: 0 defeated, 1 installed
	var forged_partial := saver.snapshot(fresh_std)
	forged_partial.habitat_s14.claimed_parts = ["thruster_core"]
	forged_partial.habitat_s14.installed = ["thruster_core"]
	invalid_cases.append({"name": "partial installed without defeat", "data": forged_partial, "status": SaveService.Status.INVALID})

	# Claimed in locker without defeat
	var forged_claim := saver.snapshot(fresh_std)
	forged_claim.habitat_s14.claimed_parts = ["thruster_core"]
	forged_claim.locker = [{"item_id": "thruster_core", "count": 1}]
	invalid_cases.append({"name": "claimed assembly in locker without defeat", "data": forged_claim, "status": SaveService.Status.INVALID})

	# Installed without claimed_parts entry
	var inst_unclaimed := saver.snapshot(s15)
	inst_unclaimed.habitat_s14.claimed_parts = []
	invalid_cases.append({"name": "installed without claimed_parts", "data": inst_unclaimed, "status": SaveService.Status.INVALID})

	# Legacy save holding a Standard ship part in locker
	var leg_part := saver.snapshot(leg_state)
	leg_part.locker = [{"item_id": "thruster_core", "count": 1}]
	invalid_cases.append({"name": "Legacy save carrying Standard ship assembly", "data": leg_part, "status": SaveService.Status.INVALID})

	# Case B-forged: habitat repaired = false, expedition_complete = true (no console_seen / zero time)
	var forged_b := saver.snapshot(fresh_std)
	for gid in ExpeditionS15.ENCOUNTERS:
		forged_b.guardians.records[gid].defeated = true
	forged_b.habitat_s14.repaired = false
	forged_b.habitat_s14.energy_kj = 0.0
	forged_b.habitat_s14.console_seen = false
	forged_b.habitat_s14.claimed_parts = HabitatStateS14.PARTS.duplicate()
	forged_b.habitat_s14.installed = HabitatStateS14.PARTS.duplicate()
	forged_b.habitat_s14.expedition_complete = true
	invalid_cases.append({"name": "Case B forged unrepaired habitat + complete", "data": forged_b, "status": SaveService.Status.INVALID})

	for c in invalid_cases:
		var text := JSON.stringify(c.data)
		var st_imp := saver.import_json(text, loaded1)
		t.check(st_imp == c.status, "RC2-A 07A (import): rejects %s" % c.name,
			"got=%s err=%s" % [SaveService.status_name(st_imp), saver.last_error])
		t.check(JSON.stringify(saver.snapshot(loaded1)) == live_before,
			"RC2-A 07A (import atomic): live state untouched after rejecting %s" % c.name)
		var f := FileAccess.open(tmp_saver.path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var st_load := tmp_saver.load_into(loaded1)
		t.check(st_load == c.status, "RC2-A 07A (load_into): rejects %s identically to import_json" % c.name,
			"got=%s err=%s" % [SaveService.status_name(st_load), tmp_saver.last_error])
		t.check(JSON.stringify(saver.snapshot(loaded1)) == live_before,
			"RC2-A 07A (load_into atomic): live state untouched after rejecting %s" % c.name)

	# Corrupt JSON and unsupported version leave live state & golden disk save untouched
	t.check(saver.import_json("{not valid json", loaded1) == SaveService.Status.CORRUPT
		and JSON.stringify(saver.snapshot(loaded1)) == live_before,
		"RC2-A 07A: corrupt JSON rejected atomically")
	var bad_ver := saver.snapshot(s15)
	bad_ver.save_version = 99
	t.check(saver.import_json(JSON.stringify(bad_ver), loaded1) == SaveService.Status.UNSUPPORTED_VERSION
		and JSON.stringify(saver.snapshot(loaded1)) == live_before,
		"RC2-A 07A: unsupported save_version rejected atomically")
	t.check(FileAccess.get_file_as_string(SAVE_PATH) == disk_before,
		"RC2-A 07A: golden save on disk never overwritten by rejected imports/loads")

	# Genuine RC1 production save (repaired=false, all 3 defeated, all 3 installed, console_seen=true, game_time_ms>0)
	var rc1_valid := forged_b.duplicate(true)
	rc1_valid.habitat_s14.console_seen = true
	rc1_valid.game_time_ms = 180000.0
	var rc1_migrated := GameState1B.new(db)
	t.check(saver.import_json(JSON.stringify(rc1_valid), rc1_migrated) == SaveService.Status.OK
		and rc1_migrated.habitat.repaired and rc1_migrated.habitat.expedition_complete
		and rc1_migrated.habitat.installed.size() == 3 and rc1_migrated.habitat.energy_kj == 0.0,
		"RC2-A 07A: genuine RC1 production completed save migrates safely without deleting progress or granting energy")

	saver.delete_save()
	tmp_saver.delete_save()
