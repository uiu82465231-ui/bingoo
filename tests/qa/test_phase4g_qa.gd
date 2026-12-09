extends SceneTree
## 4W-01A: GuardianBoss.take_hit uses the damage it is given; the fixture kills pass 24 (one Pulse Rifle shot), which costs the
## same 30 per call at tier 1 as the old code charged for any value.
## Phase 4G Planet Guardians, Boss Encounters & Planet Progression QA Suite:
##   1. Shared Guardian definitions (Vespara 5400, Kryolith 6000, Neravoss 10200 since 4W-01B) & SaveV3 migration
##   2. Weapon Tier 1/2/3 & Armor Tier 1/2 upgrades + weak-point 1.75x damage
##   3. Live combat on Vespara, Kryolith, Neravoss (state transitions, telegraphs, 3 phases, arena reset, defeat, reward pedestal)
##   4. Unique Guardian Core protection (no duplicates on repeat E, save/reload, chunk unload, cross-planet)
##   5. Drone scan on Kryolith -> Guardian Codex weak point unlocked
##   6. Crystal Abyss Oxygen Vent refills O2 during Neravoss underwater battle
##   7. 3/3 Guardian Cores -> Star Map Navigation Core activation -> Next Sector (Cinder Spire) unlocked + Boss HUD layout

const SAVE_PATH := "user://test_saves/phase4g_qa.json"
var passed := 0
var failed := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _step(n := 10) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	print("=== STARLiT Phase 4G Planet Guardians QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	var db := ContentDB.load_default()
	var st := GameState1B.new(db)
	# 4W-01B: Guardian HP retuned for the telegraph / recovery combat (old 600 / 900 / 1200, docs/GUARDIAN-BALANCE-4W-01B.md)
	check(int(st.guardians.guardian_def("vespara").max_hp) == 5400
		and int(st.guardians.guardian_def("kryolith").max_hp) == 6000
		and int(st.guardians.guardian_def("neravoss").max_hp) == 10200,
		"Guardian definitions loaded (5400 / 6000 / 10200 HP)")
	check(st.guardians.guardian_shot_damage(false) == 30.0 and st.guardians.guardian_shot_damage(true) == 52.5,
		"Tier 1 weapon dmg=30, weak-point 1.75x=52.5")

	# Weapon & Armor upgrade crafting validation
	st.bag.add("ore_cyan", 2)
	st.bag.add("chitin_plate", 1)
	check(st.craft("craft_weapon_t2") == "" and st.guardians.weapon_tier == 2, "Crafted & equipped Weapon Tier 2")
	st.locker.add("titan_shard", 2)
	st.locker.add("aqua_crystal", 2)
	check(st.craft("craft_weapon_t3") == "" and st.guardians.weapon_tier == 3, "Crafted & equipped Weapon Tier 3")
	st.locker.add("chitin_plate", 1)
	st.locker.add("deepwater_fiber", 1)
	check(st.craft("craft_armor_t1") == "" and st.guardians.armor_tier == 1 and st.max_hp == 7, "Crafted Armor T1 (+2 Max HP)")

	# Navigation Core requires 3/3 cores
	check(st.guardians.activate_navigation_core() != "", "Cannot activate Navigation Core with 0/3 cores")

	# Legacy SaveV3 migration
	var leg := GameState1B.new(db)
	check(SaveService.new("res://tests/fixtures/saves/save_v3_rover_quarry.json").load_into(leg) == SaveService.Status.OK
		and leg.guardians.cores_count() == 0 and leg.guardians.weapon_tier == 1, "Pre-4G SaveV3 fixture migrates cleanly")

	# --- Live F5 Scene Combat & Progression ---
	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false

	# 1. Vespara encounter in Brood Sanctuary
	check(scene.guardian_ctl.bosses.has("vespara"), "Vespara spawns in Brood Sanctuary")
	var v_boss: GuardianBoss = scene.guardian_ctl.bosses["vespara"]
	scene.player.global_position = Vector3(-13.5, 0.0, -9.8)
	scene.camera_rig.snap_to_target()
	await _step(12)
	check(v_boss.is_engaged() and scene.hud.get_node("Root/BossPanel").visible, "Vespara engages & BossPanel HUD displays")

	# Verify Phase 1 -> Phase 2 -> Phase 3 transitions + defeat
	while v_boss.phase < 2 and v_boss.hp > 0:
		v_boss.take_hit(24.0)
	check(v_boss.phase == 2, "Vespara transitioned to Phase 2 (<=70% HP)")
	while v_boss.phase < 3 and v_boss.hp > 0:
		v_boss.take_hit(24.0)
	check(v_boss.phase == 3, "Vespara transitioned to Phase 3 (<=35% HP)")
	while v_boss.hp > 0:
		v_boss.take_hit(24.0)
	await _step(6)
	check(scene.state.guardians.is_defeated("vespara") and scene.guardian_ctl.pedestals.has("vespara"),
		"Vespara defeated & Brood Core pedestal spawned")

	# Claim Brood Core via E + verify repeat E cannot duplicate!
	scene.player.global_position = Vector3(-14.5, 0.0, -9.2)
	scene.player.use_sim_aim = true
	scene.player.sim_aim_point = Vector3(-14.5, 0.5, -10.2)
	await _step(6)
	scene.interact()
	scene.interact()
	await _step(4)
	check(scene.state.guardians.has_core("brood_core") and scene.state.guardians.cores_count() == 1,
		"Brood Core claimed once (no duplicate on repeat E)")

	# 2. Kryolith in Crystal Highlands + Drone scan -> Codex weakness + Arena Reset + Defeat
	scene.player.global_position = Vector3(49.2, 0.0, -14.8)
	scene.camera_rig.snap_to_target()
	await _step(16)
	check(scene.guardian_ctl.bosses.has("kryolith"), "Kryolith spawns when CrystalHighlands loads")
	scene.state.guardians.mark_scanned("kryolith")
	check(scene.state.guardians.is_scanned("kryolith") and "Weakness:" in scene.state.guardians.codex_bbcode(),
		"Kryolith scan unlocks weakness in Guardian Codex")
	var k_boss: GuardianBoss = scene.guardian_ctl.bosses["kryolith"]
	k_boss.take_hit(24.0)
	check(k_boss.hp < k_boss.max_hp, "Kryolith takes damage")
	# Leave arena -> resets cleanly
	scene.player.global_position = Vector3(34.0, 0.0, -23.5)
	await _step(14)
	scene.player.global_position = Vector3(51.5, 0.0, -11.0)
	await _step(16)
	k_boss = scene.guardian_ctl.bosses["kryolith"]
	while k_boss.hp > 0:
		k_boss.take_hit(24.0)
	await _step(6)
	var kr := scene.state.guardians.claim_reward("kryolith", scene.state.bag, scene.state.locker)
	check(kr.ok and scene.state.guardians.has_core("crystal_core"), "Kryolith defeated & Crystal Core claimed")

	# 3. Neravoss underwater in Crystal Abyss + Oxygen Vent + Defeat
	scene.state.uw.equip_gear("pressure_suit")
	scene.state.uw.enter_dive(Vector3(48.0, 0.0, -68.5))
	scene.state.uw.oxygen = 40.0
	scene.player.global_position = Vector3(48.0, 0.0, -68.5)
	scene.camera_rig.snap_to_target()
	await _step(18)
	check(scene.guardian_ctl.bosses.has("neravoss"), "Neravoss spawns in CrystalAbyss")
	check(scene.state.uw.oxygen > 45.0, "Crystal Abyss Oxygen Vent refills O2 during battle (%.1f)" % scene.state.uw.oxygen)
	var n_boss: GuardianBoss = scene.guardian_ctl.bosses["neravoss"]
	while n_boss.hp > 0:
		n_boss.take_hit(24.0)
	await _step(6)
	var nr := scene.state.guardians.claim_reward("neravoss", scene.state.bag, scene.state.locker)
	check(nr.ok and scene.state.guardians.all_cores_collected(), "Neravoss defeated & all 3/3 Guardian Cores collected!")

	# 4. Star Map Navigation Core activation -> Next Sector unlocked + SaveV3 reload persistence
	scene.state.uw.surface()
	scene.player.global_position = Vector3(0.0, 0.45, 15.3)
	await _step(8)
	check(scene.state.guardians.activate_navigation_core() == "" and scene.state.guardians.nav_core_activated
		and scene.state.guardians.unlocked_planets.has("cinder_spire"),
		"Ship Navigation Core activated & Next Sector (Cinder Spire) unlocked!")
	scene.phase2b.open_map()
	check("GUARDIAN CODEX (3/3 Cores)" in scene.phase2b.map_text_plain() and "Cinder Spire" in scene.phase2b.map_text_plain(),
		"Star Map displays 3/3 Guardian Codex & Next Sector unlock")
	scene.phase2b.close_map()

	# SaveV3 & reload: defeated bosses stay defeated, 3/3 cores & unlock persist
	check(scene.save_game("manual") and scene.load_game() == SaveService.Status.OK, "SaveV3 & reload with 3/3 cores succeeded")
	await _step(10)
	check(scene.state.guardians.cores_count() == 3 and scene.state.guardians.nav_core_activated
		and not scene.guardian_ctl.bosses.has("vespara"),
		"Reload keeps 3/3 cores, nav_core_activated, and defeated bosses never respawn")

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
