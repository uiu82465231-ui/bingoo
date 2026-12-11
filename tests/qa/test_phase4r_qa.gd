extends SceneTree
## STARLiT Phase 4R Integrated 3D Scene QA:
##   - Real 3D Guardian combat (Vespara), ground telegraph ring, Venom DoT, first-clear claim
##   - Resonance Altar spawn, Rematch start -> live boss hit -> defeat -> claim (0 duplicate cores)
##   - 3D Tri-Chamber Ship Guardian Energy Capsule inside Ship Hub (+120 kW)
##   - Guardian Arsenal & Settings Raid Mode UI across 4 resolutions (800x600..1920x1080)
##   - Legacy SaveV1/V2/V3 compatibility + 100-Load Memory & Orphan Soak.
## Run: godot --headless --path . -s res://tests/qa/test_phase4r_qa.gd

var passed := 0
var failed := 0
var failures: PackedStringArray = []


func _check(ok: bool, msg: String, detail := "") -> void:
	if ok:
		passed += 1
		print("  ok   %s" % msg)
	else:
		failed += 1
		var line := "%s%s" % [msg, (" — " + detail) if detail != "" else ""]
		failures.append(line)
		print("  FAIL %s" % line)


func _initialize() -> void:
	_run.call_deferred()


func _step_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _run() -> void:
	print("STARLiT Phase 4R Integrated 3D QA · Godot %s" % Engine.get_version_info().string)
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await process_frame

	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/qa_4r_main.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step_frames(6)

	# 1. Boot & telemetry check
	var dbg := scene.debug_state()
	_check(scene.state.guardian4r != null and dbg.has("guardians_4r"),
		"4R QA: ForestLanding boots with GuardianProgression4R & window.__starlit.guardians_4r")

	# 2. Move into Brood Sanctuary & run First-Clear Vespara combat + pedestal claim + Resonance Altar spawn
	var vesp_home: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.global_position = vesp_home + Vector3(0.0, 0.2, 2.6)
	scene.guardian_ctl.apply_world()
	await _step_frames(6)
	var vesp: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	_check(vesp != null and is_instance_valid(vesp), "4R QA: Vespara boss node spawned in 3D world")
	if vesp != null:
		var shots := 0
		while vesp.hp > 0.0 and shots < 400:   # 4W-01B: Guardian HP raised (GUARDIAN-BALANCE-4W-01B.md)
			vesp.take_hit(24.0, vesp.global_position)
			shots += 1
		await _step_frames(3)
		_check(scene.state.guardians.is_defeated("vespara"), "4R QA: Vespara first-clear defeat recorded")
		var ped: Interactable = scene.guardian_ctl.pedestals.get("vespara")
		_check(ped != null and ped.visible, "4R QA: Vespara first-clear reward pedestal spawned")
		if ped != null:
			var claimed := scene.guardian_ctl.interact(ped)
			await _step_frames(3)
			_check(claimed and scene.state.guardian4r.is_attuned("vespara"),
				"4R QA: Claiming pedestal grants permanent Vespara attunement")
			_check(scene.state.bag.count("brood_shard") >= 3 and scene.state.guardians.has_core("brood_core"),
				"4R QA: First-clear pedestal grants unique Brood Core + Brood Shards")

	# 3. Resonance Altar spawn & full 3D Rematch loop with Venom Pulse Rifle DoT
	var altar: Interactable = scene.guardian_ctl.altars.get("vespara")
	_check(altar != null and altar.visible and altar.kind == "guardian_altar",
		"4R QA: Resonance Altar spawned at Vespara arena after first-clear claim")
	var rem_started: bool = await _altar_rematch(scene, altar, "vespara")
	await _step_frames(3)
	var vesp_rem: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	_check(rem_started and vesp_rem != null and vesp_rem.is_rematch,
		"4R QA: [E] then [E] (confirm) at the Resonance Altar spawns live 3D Rematch Vespara")

	# Forge Venom Pulse Rifle & deal real hit + Venom DoT tick
	var craft_r := scene.state.guardian4r.craft_guardian_item("venom_pulse_weapon", scene.state.bag, scene.state.locker)
	_check(bool(craft_r.ok) and scene.state.guardian4r.active_weapon == "venom_pulse_weapon",
		"4R QA: Forged & auto-equipped Venom Pulse Rifle from Vespara first-clear materials")
	if vesp_rem != null:
		vesp_rem.ai_enabled = true
		var hp_before := vesp_rem.hp
		# 4W-01A: Guardian weapon effects follow the weapon that fires; one Venom Pulse shot = 26 raw (4W-05B) (sandbox_4s base_damage).
		vesp_rem.take_hit(26.0, vesp_rem.global_position, "venom_pulse_weapon")
		var dmg := hp_before - vesp_rem.hp
		_check(dmg >= 32.0 and vesp_rem._dot_left > 0.0,
			"4R QA: Venom Pulse Rifle boosts live boss damage (%.1f) and applies Venom DoT" % dmg)
		# Tick DoT for ~0.8s (48 physics frames at 60Hz)
		for _i in 48:
			await physics_frame
		_check(vesp_rem.hp < hp_before - dmg, "4R QA: Venom DoT visibly ticks down boss HP over time")
		# Finish rematch boss with real shots
		var rshots := 0
		while vesp_rem.hp > 0.0 and rshots < 400:
			vesp_rem.take_hit(24.0, vesp_rem.global_position)
			rshots += 1
		await _step_frames(3)
		_check(scene.state.guardian4r.rematch_pending.has("vespara"),
			"4R QA: Rematch defeat arms pending reward at Resonance Altar")
		var cores_before := scene.state.bag.count("brood_core") + scene.state.locker.count("brood_core")
		var claim_altar: Interactable = scene.guardian_ctl.altars.get("vespara")
		var rem_claimed := scene.guardian_ctl.interact(claim_altar)
		await _step_frames(2)
		var cores_after := scene.state.bag.count("brood_core") + scene.state.locker.count("brood_core")
		_check(rem_claimed and int(scene.state.guardian4r.rematch_clears.get("vespara", 0)) == 1 and cores_after == cores_before,
			"4R QA: Rematch reward claimed at Altar with repeatable shards & 0 duplicate Brood Cores")

	# 4. All 3 Guardians + 3D Tri-Chamber Ship Guardian Energy Capsule (+120 kW)
	scene.state.guardian4r.on_first_clear_claimed("kryolith", scene.state.bag, scene.state.locker)
	scene.state.guardian4r.on_first_clear_claimed("neravoss", scene.state.bag, scene.state.locker)
	var base_kw := int(scene.state.ship.metrics().power_gen_kw)
	var cap_start := scene.state.guardian4r.start_capsule_build(scene.state.bag, scene.state.locker)
	_check(bool(cap_start.ok), "4R QA: Started Ship Guardian Energy Capsule assembly with 3-Guardian materials")
	scene.state.guardian4r.tick_ms(20000)
	var cap_act := scene.state.guardian4r.activate_capsule()
	scene.spaceship_ctl.sync_all()
	await _step_frames(3)
	var cap_node: Node3D = scene.spaceship_ctl._capsule_node
	_check(bool(cap_act.ok) and cap_node != null and cap_node.visible,
		"4R QA: 3D Tri-Chamber GuardianEnergyCapsule3D rendered & active inside Ship Hub")
	var post_kw := int(scene.state.ship.metrics().power_gen_kw)
	_check(post_kw == base_kw + 120,
		"4R QA: Active Ship Energy Capsule delivers exact +120 kW (%d -> %d kW)" % [base_kw, post_kw])

	# 5. Guardian Arsenal & Settings Raid Frequency UI across 4 resolutions
	var res_ok := true
	for sz in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		scene.menu_ui.open("guardians")
		await _step_frames(2)
		if not scene.menu_ui.is_open or scene.menu_ui.screen != "guardians":
			res_ok = false
		scene.menu_ui.open("settings")
		await _step_frames(1)
		if scene.menu_ui.screen != "settings":
			res_ok = false
	root.size = Vector2i(1280, 720)
	scene.menu_ui.close()
	await _step_frames(2)
	_check(res_ok and not scene.menu_ui.is_open and not scene.player.movement_locked,
		"4R QA: Guardian Arsenal & Settings render cleanly across 4 resolutions and restore movement")

	# 6. Legacy SaveV1 / SaveV2 / SaveV3 fixtures compatibility
	var fixtures := [
		"res://tests/fixtures/save_v1_1b.json",
		"res://tests/fixtures/save_v2_2a.json",
		"res://tests/fixtures/save_v3_4n.json",
		"res://tests/fixtures/save_v3_4o.json",
	]
	var leg_ok := true
	var leg_err := ""
	for fx: String in fixtures:
		if FileAccess.file_exists(fx):
			var raw := FileAccess.get_file_as_string(fx)
			var fresh := GameState1B.new(scene._db)
			var st := scene.saver.import_json(raw, fresh)
			if st != SaveService.Status.OK or fresh.guardian4r == null:
				leg_ok = false
				leg_err = "%s -> %s" % [fx, SaveService.status_name(st)]
				break
	_check(leg_ok, "4R QA: All legacy SaveV1/V2/V3 fixtures load cleanly with default GuardianProgression4R", leg_err)

	# 7. 100-Load Memory & Orphan Node Soak (with active 4R Capsule + Rematch + Modules)
	scene.state.guardian4r.set_raid_mode("peaceful")
	scene.saver.save(scene.state, false, true)
	await _step_frames(4)
	var mem_start := OS.get_static_memory_usage()
	var orphans_start := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var load_ok := true
	for _i in 100:
		var st := scene.load_game(false)
		if st != SaveService.Status.OK:
			load_ok = false
			break
	await _step_frames(6)
	var mem_end := OS.get_static_memory_usage()
	var orphans_end := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var mem_delta_mb := float(mem_end - mem_start) / (1024.0 * 1024.0)
	var orphan_delta := int(orphans_end - orphans_start)
	_check(load_ok, "4R QA: 100 consecutive SaveV3 reloads completed with 0 failures")
	_check(orphan_delta <= 4, "4R QA: 100-load soak orphan node delta <= 4", "delta=%d" % orphan_delta)
	_check(mem_delta_mb < 16.0, "4R QA: 100-load soak static RAM delta < 16 MB", "delta=%.2f MB" % mem_delta_mb)
	_check(scene.state.guardian4r.capsule_state == "active" and scene.state.guardian4r.raid_mode == "peaceful",
		"4R QA: 4R Capsule & Raid Mode intact after 100 consecutive reloads")

	scene.saver.delete_save()
	scene.queue_free()
	await _step_frames(4)

	print("\n========================================")
	print("4R QA SUMMARY: PASSED %d  FAILED %d" % [passed, failed])
	for f in failures:
		print("  FAIL " + f)
	quit(1 if failed > 0 else 0)


## 4W-01B B6: the Resonance Altar charges for 1.5 s after it appears; then E asks for a confirmation and a second E (at least
## 0.5 s later) starts the rematch. Returns true only when the first press asked and the second one started the rematch.
func _altar_rematch(scene: ForestLanding, altar: Interactable, gid: String) -> bool:
	await _step_frames(100)
	var first := scene.guardian_ctl.interact(altar)
	var asked := scene.guardian_ctl.confirm_gid == gid and not scene.state.guardian4r.rematch_active.has(gid)
	await _step_frames(40)
	scene.guardian_ctl.interact(altar)
	return first and asked and scene.state.guardian4r.rematch_active.has(gid)
