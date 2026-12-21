extends SceneTree
## Fixture tests for transactions and SaveV3 validation. Actual progression is tested separately.

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, line: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
	print("%s %s" % ["PASS" if condition else "FAIL", line])


func _run() -> void:
	var db := ContentDB.load_default()
	var saver := SaveService.new("user://test_saves/s15_rules.json")
	var ids := ExpeditionS15.ENCOUNTERS.keys()
	for first in ids:
		for second in ids:
			if first == second:
				continue
			var rest := ids.duplicate()
			rest.erase(first)
			rest.erase(second)
			var source := GameState1B.new(db)
			source.habitat.enabled = true
			source.habitat.repaired = true
			source.bag.slots = 1
			source.bag.add("ore_cyan", 1)
			var order := [first, second, rest[0]]
			for index in order.size():
				var gid: String = order[index]
				var part: String = ExpeditionS15.ENCOUNTERS[gid].part
				_check(not source.claim_ship_part(gid) and not source.install_ship_part(part),
					"%s cannot claim or install before defeat" % gid)
				source.guardians.mark_defeated(gid)
				_check(source.claim_ship_part(gid) and not source.claim_ship_part(gid),
					"%s one-time claim with a full bag" % gid)
				_check(source.locker.transfer_item_to(part, 1, source.bag) == 0, "assembly stays secured")
				source.die(Vector3(3, 0, 8), Vector3.ZERO, Vector3(0, 0, 15))
				_check(source.locker.count(part) == 1, "%s survives death and field recovery" % part)
				_check(source.install_ship_part(part) and not source.install_ship_part(part)
					and source.habitat.installed.size() == index + 1 and source.locker.count(part) == 0,
					"%s consumes one part for bay %d/3" % [part, index + 1])
				var loaded := GameState1B.new(db)
				_check(saver.import_json(JSON.stringify(saver.snapshot(source)), loaded) == SaveService.Status.OK
					and loaded.habitat.installed == source.habitat.installed and not loaded.claim_ship_part(gid),
					"SaveV3 preserves installation, defeat and claim")
				source = loaded
			source.habitat.expedition_complete = true
			_check(saver.import_json(JSON.stringify(saver.snapshot(source)), GameState1B.new(db)) == SaveService.Status.OK,
				"all systems and completion round-trip in order %s" % [order])
	var broken := GameState1B.new(db)
	broken.habitat.enabled = true
	var raw := saver.snapshot(broken)
	raw.habitat_s14.expedition_complete = true
	_check(saver.import_json(JSON.stringify(raw), GameState1B.new(db)) == SaveService.Status.INVALID,
		"completion requires three installed systems")
	raw.habitat_s14.expedition_complete = false
	raw.habitat_s14.claimed_parts = ["thruster_core", "thruster_core"]
	_check(saver.import_json(JSON.stringify(raw), GameState1B.new(db)) == SaveService.Status.INVALID, "duplicate claims rejected")
	raw.habitat_s14.claimed_parts = ["thruster_core"]
	_check(saver.import_json(JSON.stringify(raw), GameState1B.new(db)) == SaveService.Status.INVALID, "missing claimed assembly rejected")
	var forged_a := saver.snapshot(broken)
	forged_a.habitat_s14.repaired = true
	forged_a.habitat_s14.claimed_parts = HabitatStateS14.PARTS.duplicate()
	forged_a.habitat_s14.installed = HabitatStateS14.PARTS.duplicate()
	forged_a.habitat_s14.expedition_complete = true
	_check(saver.import_json(JSON.stringify(forged_a), GameState1B.new(db)) == SaveService.Status.INVALID,
		"installed assemblies and completion require defeated Guardians")
	var forged_b := saver.snapshot(broken)
	for gid in ids:
		forged_b.guardians.records[gid].defeated = true
	forged_b.habitat_s14.repaired = false
	forged_b.habitat_s14.console_seen = false
	forged_b.habitat_s14.claimed_parts = HabitatStateS14.PARTS.duplicate()
	forged_b.habitat_s14.installed = HabitatStateS14.PARTS.duplicate()
	forged_b.habitat_s14.expedition_complete = true
	_check(saver.import_json(JSON.stringify(forged_b), GameState1B.new(db)) == SaveService.Status.INVALID,
		"forged completed save with unrepaired habitat rejected")
	var rc1_mig := forged_b.duplicate(true)
	rc1_mig.habitat_s14.console_seen = true
	rc1_mig.game_time_ms = 60000.0
	var rc1_out := GameState1B.new(db)
	_check(saver.import_json(JSON.stringify(rc1_mig), rc1_out) == SaveService.Status.OK
		and rc1_out.habitat.repaired and rc1_out.habitat.expedition_complete and rc1_out.habitat.energy_kj == 0.0,
		"genuine RC1 completed save migrates repaired flag without granting energy")
	var bad_scene := saver.snapshot(broken)
	bad_scene.scene_id = "INVALID_SCENE_XYZ"
	_check(saver.import_json(JSON.stringify(bad_scene), GameState1B.new(db)) == SaveService.Status.INVALID,
		"import_json rejects unknown scene_id")
	var from_s14 := GameState1B.new(db)
	from_s14.habitat.enabled = true
	from_s14.guardians.mark_defeated("vespara")
	from_s14.guardians.claim_reward("vespara", from_s14.bag, from_s14.locker)
	var migrated := GameState1B.new(db)
	raw = saver.snapshot(from_s14)
	raw.habitat_s14.erase("expedition_complete")
	raw.habitat_s14.erase("claimed_parts")
	_check(saver.import_json(JSON.stringify(raw), migrated) == SaveService.Status.OK
		and migrated.guardians.is_reward_claimed("vespara") and migrated.claim_ship_part("vespara")
		and not migrated.claim_ship_part("vespara"), "S14 Standard historical Core claim permits one assembly")
	for gid in ids:
		var config := ExpeditionS15.encounter_attacks(gid)
		_check(config.attacks.size() == 3 and config.patterns[0].size() == 3, "%s has all three early attack patterns" % gid)
		for attack in config.attacks.values():
			_check(attack.telegraph_s >= 0.95 and attack.recover_s >= 1.0, "%s readable warning and recovery" % attack.name)
	_check(not GuardianAttacks4W.contains(GuardianAttacks4W.fan(Vector2.ZERO, Vector2.RIGHT, 6, PI / 6),
		Vector2(3, 3)), "sweep cannot hit beyond its drawn angle")
	_check(not GuardianAttacks4W.contains(GuardianAttacks4W.ring(Vector2.ZERO, 2, 4), Vector2(1, 0)),
		"delayed annulus leaves an inner refuge")
	print("PASSED %d FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)
