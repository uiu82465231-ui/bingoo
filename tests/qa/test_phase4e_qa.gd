extends SceneTree
## Phase 4E Living Ecosystem QA & Regression Suite:
##   1. Rules & SaveV3 persistence (no double-pollinate, full bag / stack-into-pollen, cross-chunk & cross-planet timers, legacy SaveV3 load)
##   2. Real gameplay loop: Wetlands moth pollination -> dry-bank [E] harvest -> Ship Cargo Locker [C] craft -> [R] eat (Food/H2O) -> K/L reload
##   3. Weather 2-phase cycle (calm / spore_breeze) & Crystal Highlands Guardian (calm -> warn -> retreat, no duplicate on reload)

const SAVE_PATH := "user://test_saves/phase4e_qa.json"
var passed := 0
var failed := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	print("=== STARLiT Phase 4E Living Ecosystem QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	# --- Part 1: Pure Rules & SaveV3 Validation ---
	var db := ContentDB.load_default()
	var st := GameState1B.new(db)
	check(st.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_DORMANT, "Pod starts dormant")
	check(st.eco.pollinate("wetland_pod_nw"), "First moth feeding pollinates dormant -> ready")
	check(not st.eco.pollinate("wetland_pod_nw"), "Second moth feeding on ready pod does NOT stack duplicate reward")

	# Full bag (3 distinct non-pollen items) rejects harvest and preserves ready pod
	st.bag.slots = 3   # full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	st.bag.add("ore_cyan", 1)
	st.bag.add("ore_violet", 1)
	st.bag.add("battery", 1)
	var full_err := st.eco.harvest("wetland_pod_nw", st.bag, st.route)
	check(full_err != "" and st.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_READY and st.bag.count("wetland_pollen") == 0,
		"Full bag rejects harvest and keeps pod ready (%s)" % full_err)

	# Stack into existing pollen slot even when all 3 slots are occupied
	st.bag.remove({"battery": 1})
	st.bag.add("wetland_pollen", 1)
	var stack_err := st.eco.harvest("wetland_pod_nw", st.bag, st.route)
	check(stack_err == "" and st.bag.count("wetland_pollen") == 2 and st.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_RECOVERING,
		"3/3 occupied bag still stacks +1 wetland_pollen into existing stack")

	# Recovery timer ticks on forest_planet, pauses on Spore moon
	var ms_before := st.eco.pod_recover_ms("wetland_pod_nw")
	st.tick(2.0)
	check(st.eco.pod_recover_ms("wetland_pod_nw") < ms_before, "Recovery timer advances on forest_planet")
	var ms_moon := st.eco.pod_recover_ms("wetland_pod_nw")
	st.planet_id = "spore_moon"
	st.tick(3.0)
	check(st.eco.pod_recover_ms("wetland_pod_nw") == ms_moon, "Recovery timer pauses on Spore moon")
	st.planet_id = Phase2BState.HOME

	# Strict SaveV3 restore rejects fractional ms and unknown fields
	var bad := st.eco.to_dict()
	bad["weather_ms"] = 123.5
	check(not st.eco.restore(bad), "Rejects fractional weather_ms")
	var bad2 := st.eco.to_dict()
	bad2["extra_field"] = true
	check(not st.eco.restore(bad2), "Rejects unknown ecosystem key")

	# Legacy pre-4E SaveV3 fixture loads cleanly with fresh 4E defaults
	var legacy_saver := SaveService.new("res://tests/fixtures/saves/save_v3_rover_quarry.json")
	var legacy_state := GameState1B.new(db)
	var lstatus := legacy_saver.load_into(legacy_state)
	check(lstatus == SaveService.Status.OK and legacy_state.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_DORMANT,
		"Pre-4E SaveV3 fixture loads cleanly with fresh ecosystem defaults")

	# --- Part 2: Live F5 Scene Gameplay Loop ---
	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false

	# Enter Bioluminescent Wetlands and observe pollination
	# Phase 4N: moths carry pollen only while the spore wind blows. Start state: the
	# first spore wind's active phase (the clock then runs through the real tick).
	check(scene.state.planet.qa_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 0), "4N start state: spore wind blowing")
	scene.player.global_position = Vector3(46.2, 0.0, -24.2)
	scene.camera_rig.snap_to_target()
	await _step(20)
	check(scene.rover_ctl.resident.has("BiolumWetlands"), "BiolumWetlands chunk loaded")
	var wet = scene.rover_ctl.resident["BiolumWetlands"]
	check(wet.moths.size() == 3 and wet.pods.size() == 4, "3 moths and 4 dry-bank pollen pods active")
	# Step ecology so moth 0 feeds at lily 0 -> pollinates wetland_pod_nw
	wet._physics_process(0.1)
	check(scene.state.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_READY, "Moth feeding pollinates wetland_pod_nw to ready")

	# Stand on dry west bank facing wetland_pod_nw (46.8, 0, -25.1)
	scene.player.global_position = Vector3(46.2, 0.0, -25.1)
	scene.player.use_sim_aim = true
	scene.player.sim_aim_point = Vector3(46.8, 0.4, -25.1)
	await _step(8)
	check(scene.interact_target != null and scene.interact_target.kind == "wetland_pollen" and scene.interact_target.target_id == "wetland_pod_nw",
		"Dry-bank explorer targets wetland_pod_nw")
	check(scene._prompt_text() == "[E] Harvest wetland pollen", "Prompt shows [E] Harvest wetland pollen")

	# Press E (and rapid repeat E -> single reward!)
	scene.interact()
	scene.interact()
	# Phase 4N: the pod harvest is a 0.9 s hold (was instant) -> wait it out.
	await _step(70)
	check(scene.state.bag.count("wetland_pollen") == 1, "Rapid E awards exactly 1 wetland_pollen")
	check(scene.state.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_RECOVERING, "Pod transitions to recovering after harvest")
	var rec_ms_saved := scene.state.eco.pod_recover_ms("wetland_pod_nw")
	check(rec_ms_saved > 0, "Recovery timer active (%d ms)" % rec_ms_saved)

	# Save (K) and reload (L) immediately after harvest
	check(scene.save_game("manual"), "SaveV3 succeeded after pollen harvest")
	check(scene.load_game() == SaveService.Status.OK, "Reload succeeded after pollen harvest")
	await _step(8)
	check(scene.state.bag.count("wetland_pollen") == 1 and scene.state.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_RECOVERING,
		"Reload preserves 1 wetland_pollen and recovering pod state")

	# Return to Ship Cargo Locker -> craft pollen ration [C] -> eat [R] -> verify Food/H2O
	scene.player.global_position = Vector3(2.2, 0.45, 14.5)
	scene.player.sim_aim_point = Vector3(2.3, 0.8, 13.75)
	await _step(12)
	check("Craft ration (1 pollen)" in scene._prompt_text(), "Cargo Locker prompt advertises [C] Craft ration (1 pollen)")
	scene.craft_at_station()
	await _step(6)
	check(scene.state.bag.count("wetland_pollen") == 0 and scene.state.bag.count("trail_ration") == 1,
		"Cargo Locker [C] crafted 1 trail_ration from 1 wetland_pollen")

	# Drain Food/H2O slightly, eat ration, verify recovery + save/reload
	scene.state.route.hunger = 50.0
	scene.state.route.thirst = 40.0
	var eat_err := scene.state.route.eat(scene.state.bag)
	check(eat_err == "" and absf(scene.state.route.hunger - 85.0) < 0.1 and absf(scene.state.route.thirst - 85.0) < 0.1,
		"Eating ration restored Food 50->%.1f and H2O 40->%.1f" % [scene.state.route.hunger, scene.state.route.thirst])
	check(scene.save_game("manual") and scene.load_game() == SaveService.Status.OK, "Save & reload after crafting/eating succeeded")

	# Cross-chunk recovery: Wetlands unloaded while at Ship; advance 19s -> pod returns to dormant!
	check(not scene.rover_ctl.resident.has("BiolumWetlands"), "BiolumWetlands unloaded while on ship")
	scene.state.tick(19.0)
	check(scene.state.eco.pod_status("wetland_pod_nw") == EcosystemState.STATUS_DORMANT, "Pod recovered to dormant across unloaded chunk")

	# Weather cycle check: calm -> spore_breeze
	scene.state.eco.weather_ms = 2000
	check(scene.state.eco.weather_phase() == "calm", "Weather phase = calm at 2000 ms")
	scene.state.eco.weather_ms = 16000
	check(scene.state.eco.weather_phase() == "spore_breeze", "Weather phase = spore_breeze at 16000 ms")

	# --- Part 3: Crystal Highlands Guardian ---
	scene.player.global_position = Vector3(49.2, 0.0, -14.8)
	scene.camera_rig.snap_to_target()
	await _step(16)
	check(scene.rover_ctl.resident.has("CrystalHighlands"), "CrystalHighlands chunk loaded")
	var ch = scene.rover_ctl.resident["CrystalHighlands"]
	check(ch.guardian != null and ch.state_name() == "calm", "Crystal Guardian spawns calm away from entrance")
	var hp_before := scene.player.hp
	scene.player.global_position = Vector3(52.2, 0.0, -9.6)
	await _step(12)
	# 4W-01B: the stalker's home lies inside the Kryolith arena; while that Guardian encounter runs it stays out of the
	# fight (no second attacker). Outside an encounter (here: Kryolith already defeated, a FIXTURE) it behaves as in 4E.
	var kb: GuardianBoss = scene.guardian_ctl.bosses.get("kryolith")
	check(kb != null and kb.is_engaged() and ch.state_name() in ["calm", "return"] and scene.player.hp == hp_before,
		"4W-01B: during the Kryolith encounter the stalker does not engage (%s, Guardian state %d)" % [ch.state_name(), kb.boss_state if kb != null else -1])
	scene.state.guardians.mark_defeated("kryolith")
	scene.guardian_ctl.apply_world()
	scene.player.global_position = Vector3(49.2, 0.0, -14.8)
	await _step(30)
	scene.player.global_position = Vector3(52.2, 0.0, -9.6)
	await _step(12)
	check(ch.state_name() == "warn", "Approaching guardian triggers WARN state (%s)" % ch.state_name())
	scene.player.global_position = Vector3(48.0, 0.0, -14.8)
	await _step(18)
	check(ch.state_name() in ["return", "calm"] and scene.player.hp == hp_before,
		"Retreating cancels threat with zero damage (state=%s, hp=%d)" % [ch.state_name(), scene.player.hp])

	# Unload & return: still 1 guardian, no duplicates
	scene.player.global_position = Vector3(0.0, 0.45, 15.3)
	await _step(12)
	check(not scene.rover_ctl.resident.has("CrystalHighlands"), "CrystalHighlands unloaded when far away")
	scene.player.global_position = Vector3(49.2, 0.0, -14.8)
	await _step(14)
	var ch2 = scene.rover_ctl.resident["CrystalHighlands"]
	var gcount := 0
	for c in ch2.get_children():
		if c.name == "CrystalGuardian":
			gcount += 1
	check(gcount == 1, "Returning to CrystalHighlands spawns exactly 1 guardian (got %d)" % gcount)

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
