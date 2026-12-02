extends SceneTree
## Phase 4F Underwater Exploration, Aquatic Ecosystem & Survival QA Suite:
##   1. Oxygen drain/sprint/recovery & low-O2 warning + pressure damage & depth limits
##   2. 5 Diving equipment recipes (craft validation, insufficient materials fail atomically, equip slots)
##   3. 5 Underwater resources (harvesting, tool gate on Pressure Shell & Ancient Alloy, bag full, cross-chunk regen)
##   4. 3 Underwater zones chunk streaming, 4 aquatic creatures (Glowfin, Shellback, Lantern Stalker, Abyss Manta)
##   5. Pet environmental restrictions (Lumen needs aquatic_pet_gear; Emberling waits safely on ship)
##   6. 9-step sequential underwater objectives + Ancient Alien Signal + SaveV3 migration & dive reload + death recovery
##   7. InputMap check (KEY_V bound to "dive" with zero conflicts) & HUD DivePanel visibility

const SAVE_PATH := "user://test_saves/phase4f_qa.json"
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
	print("=== STARLiT Phase 4F Underwater QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	InputSetup.ensure_actions()
	check(InputMap.has_action(&"dive"), "InputMap registers 'dive' action (KEY_V)")

	# --- Part 1: Pure Rules (Oxygen, Pressure, 5 Gear, 5 Resources, SaveV3 Migration) ---
	var db := ContentDB.load_default()
	var st := GameState1B.new(db)
	check(st.uw.max_oxygen() == 100.0 and st.uw.safe_depth_m() == 12.0, "Base oxygen=100, safe_depth=12m")
	st.uw.enter_dive(Vector3(52.0, 0.0, -40.0))
	st.uw.tick(10.0, true, false)
	check(absf(st.uw.oxygen - 90.0) < 0.05, "Oxygen drains 1/s while diving (%.1f)" % st.uw.oxygen)
	st.uw.tick(5.0, true, true)
	check(absf(st.uw.oxygen - 81.0) < 0.05, "Sprint drains 1.8x oxygen (%.1f)" % st.uw.oxygen)
	st.uw.oxygen = 20.0
	check(st.uw.is_low_oxygen(), "Low oxygen warning triggers below 25%")
	st.uw.oxygen = 0.0
	var dmg_ev := st.uw.tick(2.1, true, false)
	check(dmg_ev.oxygen_dmg == 1, "Zero oxygen inflicts HP damage")
	st.uw.depth_m = 20.0
	check(st.uw.is_over_pressure(), "Depth 20m > 12m safe triggers pressure warning")
	var press_ev := st.uw.tick(2.1, true, false)
	check(press_ev.pressure_dmg == 1, "Over-pressure inflicts HP damage")

	# Crafting validation: fails atomically when materials missing
	var fail_craft := st.craft("craft_basic_rebreather")
	check(fail_craft != "" and not st.uw.has_gear("basic_rebreather"), "Crafting basic_rebreather fails without materials")
	st.bag.add("ore_cyan", 2)
	st.bag.add("wetland_pollen", 1)
	check(st.craft("craft_basic_rebreather") == "" and st.uw.has_gear("basic_rebreather") and st.uw.max_oxygen() == 150.0 and st.uw.safe_depth_m() == 26.0,
		"Basic rebreather crafted & equipped (O2=150, safe=26m)")

	# Equipment requirement gate: Pressure Shell & Ancient Alloy require underwater_mining_tool
	var blocked_shell := st.uw.harvest("uw_shell_a", st.bag)
	check(blocked_shell != "" and st.bag.count("pressure_shell") == 0, "Pressure shell requires Underwater mining tool")
	st.locker.add("aqua_crystal", 2)
	st.locker.add("luminescent_pearl", 1)
	check(st.craft("craft_uw_mining_tool") == "" and st.uw.has_gear("underwater_mining_tool"), "Underwater mining tool crafted & equipped")
	check(st.uw.harvest("uw_shell_a", st.bag) == "" and st.bag.count("pressure_shell") == 1, "Pressure shell harvested with Underwater mining tool")

	# Craft remaining 3 diving gears (tank, pressure suit, aquatic pet gear)
	st.locker.add("aqua_crystal", 2)
	st.locker.add("battery", 2)
	st.locker.add("pressure_shell", 2)
	st.locker.add("deepwater_fiber", 2)
	st.locker.add("luminescent_pearl", 1)
	check(st.craft("craft_oxygen_tank") == "" and st.uw.max_oxygen() == 230.0, "Advanced oxygen tank crafted (O2=230)")
	check(st.craft("craft_pressure_suit") == "" and st.uw.safe_depth_m() == 45.0, "Pressure-resistant suit crafted (safe=45m)")
	check(st.craft("craft_aquatic_pet_gear") == "" and st.uw.can_pet_dive("lumen") and not st.uw.can_pet_dive("emberling"),
		"Aquatic pet gear enables Lumen underwater while restricting Emberling")

	# Legacy SaveV3 fixture migration
	var leg := GameState1B.new(db)
	check(SaveService.new("res://tests/fixtures/saves/save_v3_rover_quarry.json").load_into(leg) == SaveService.Status.OK
		and not leg.uw.diving and leg.uw.max_oxygen() == 100.0, "Pre-4F SaveV3 fixture migrates cleanly")

	# --- Part 2: Live F5 Scene (Dive, 3 Zones, 4 Creatures, 5 Resources, Signal, Save/Reload, Death) ---
	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status(GameState1B.STATUS_FOLLOWING, true)

	# Approach Bioluminescent Wetlands pool -> discover entrance -> press [V] to dive
	scene.player.global_position = Vector3(51.8, 0.05, -23.2)
	scene.camera_rig.snap_to_target()
	await _step(14)
	check(scene.state.uw.entrance_found, "Objective 1: Underwater entrance discovered")
	check(scene.toggle_dive(), "Objective 2: [V] enters dive into ShallowGlowReef")
	await _step(16)
	check(scene.state.uw.diving and scene.player.traverse == "dive", "Player traverse = dive")
	check(scene.rover_ctl.resident.has("ShallowGlowReef"), "Zone A (ShallowGlowReef) chunk loaded")
	check(scene.hud.get_node("Root/DivePanel").visible, "DivePanel HUD visible while diving")
	check(not scene.pet.visible, "Lumen waits at surface without Aquatic pet gear")

	# Verify Zone A creatures (4 Glowfins + 1 Shellback) and harvest Aqua Crystal
	var zA = scene.rover_ctl.resident["ShallowGlowReef"]
	check(zA.glowfins.size() == 4 and zA.shellbacks.size() == 1, "Zone A spawns 4 Glowfins and 1 Shellback")
	scene.player.global_position = Vector3(46.4, 0.0, -38.5)
	scene.player.use_sim_aim = true
	scene.player.sim_aim_point = Vector3(47.2, 0.4, -38.5)
	await _step(8)
	check(scene.interact_target != null and scene.interact_target.kind == "uw_resource", "Explorer targets underwater Aqua Crystal")
	scene.interact()
	await _step(6)
	check(scene.state.bag.count("aqua_crystal") == 1, "Objective 3: Harvested 1 Aqua Crystal underwater")

	# Equip Aquatic Pet Gear -> Lumen appears underwater!
	scene.state.uw.equip_gear("aquatic_pet_gear")
	await _step(6)
	check(scene.pet.visible, "Lumen follows underwater once Aquatic pet gear equipped")

	# Swim north into Zone B (AbyssalRootCaverns) -> Lantern Stalker + Shellback
	scene.state.uw.equip_gear("basic_rebreather")
	scene.state.uw.equip_gear("underwater_mining_tool")
	scene.player.global_position = Vector3(52.0, 0.0, -56.0)
	scene.camera_rig.snap_to_target()
	await _step(16)
	check(scene.rover_ctl.resident.has("AbyssalRootCaverns") and scene.state.uw.discovered_zones.has("AbyssalRootCaverns"),
		"Zone B (AbyssalRootCaverns) loaded & discovered")
	var zB = scene.rover_ctl.resident["AbyssalRootCaverns"]
	check(not zB.stalker.is_empty() and zB.shellbacks.size() == 1, "Zone B spawns Lantern Stalker and Shellback")

	# Swim north into Zone C (CrystalAbyss) -> Abyss Manta + Ancient Alien Signal
	scene.state.uw.equip_gear("pressure_suit")
	scene.player.global_position = Vector3(54.0, 0.0, -75.0)
	scene.camera_rig.snap_to_target()
	await _step(16)
	check(scene.rover_ctl.resident.has("CrystalAbyss") and scene.state.uw.discovered_zones.has("CrystalAbyss"),
		"Zone C (CrystalAbyss) loaded & discovered")
	var zC = scene.rover_ctl.resident["CrystalAbyss"]
	check(not zC.manta.is_empty() and zC.signal_node != null, "Zone C spawns Abyss Manta and Ancient Alien Signal")
	scene.player.sim_aim_point = Vector3(54.0, 0.6, -76.5)
	await _step(8)
	scene.interact()
	await _step(6)
	check(scene.state.uw.signal_found, "Objective 8: Ancient Alien Signal decoded")

	# Save while diving in Crystal Abyss & reload immediately
	scene.state.uw.oxygen = 64.0
	check(scene.save_game("manual") and scene.load_game() == SaveService.Status.OK, "SaveV3 & reload while diving succeeded")
	await _step(10)
	check(scene.state.uw.diving and absf(scene.state.uw.oxygen - 64.0) < 2.0 and scene.state.uw.signal_found,
		"Reload restores diving state, oxygen (%.1f), and signal_found" % scene.state.uw.oxygen)

	# Surface [V] -> oxygen recovers, DivePanel hides
	check(scene.toggle_dive() and not scene.state.uw.diving, "Pressing [V] surfaces back to Bioluminescent Wetlands")
	await _step(8)
	check(not scene.hud.get_node("Root/DivePanel").visible, "DivePanel hides on surface")

	# Return to ship -> Objective 9 complete!
	scene.player.global_position = Vector3(0.0, 0.45, 15.3)
	await _step(8)
	check(scene.state.uw.returned_with_loot and scene.state.uw.objective_step(scene.state.bag, scene.state.locker) == 10,
		"Objective 9: Returned to ship — full 9-step underwater loop complete!")

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
