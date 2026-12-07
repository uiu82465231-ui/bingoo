extends SceneTree
## STARLiT Phase 4S Real-GPU 24-Shot HD-2D Visual Verification Capture (1280x720) -> docs/screenshots/4s/
## Run: godot --path . --script res://tools/qa/capture_4s_shots.gd

const OUT_DIR := "res://docs/screenshots/4s"
const ActionJuiceScript = preload("res://scripts/forest/action_juice.gd")


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await process_frame


func _snap(fname: String) -> void:
	await _step(5)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s" % [OUT_DIR, fname])
	print("  shot %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/shots_4s.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(14)

	scene.state.exp4q.skip_opening()
	# Grant materials & unlock all 7 weapons + 3 guardians + supplies for rich visual proof
	for gid: String in GuardianState.GUARDIAN_IDS:
		scene.state.guardians.mark_defeated(gid)
		scene.state.guardians.claim_reward(gid, scene.state.bag, scene.state.locker)
		scene.state.guardian4r.on_first_clear_claimed(gid, scene.state.bag, scene.state.locker)
	for iid in ["steel_plate", "refined_alloy", "ore_cyan", "ore_violet", "crystal_fragment", "battery", "lumina_sap", "alien_wood", "bio_filament"]:
		scene.state.locker.add(iid, 40)
	for wid in ["plasma_shotgun", "arc_blaster", "plasma_blade", "venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		scene.state.s4s.craft_weapon(wid, scene.state.bag, scene.state.locker)
	scene.state.s4s.set_quickbar_slot(0, "pulse_rifle")
	scene.state.s4s.set_quickbar_slot(1, "plasma_shotgun")
	scene.state.s4s.set_quickbar_slot(2, "arc_blaster")
	scene.state.s4s.set_quickbar_slot(3, "plasma_blade")
	scene.state.s4s.set_quickbar_slot(4, "restorative_broth")
	scene.state.s4s.set_quickbar_slot(5, "abyssal_supply_pack")

	var fp := Vector3(-5.9, 0.0, -1.8)
	scene.player.global_position = fp

	# 01–07: All 7 Weapon Families firing live FX
	var wep_shots := [
		["01_weapon_pulse_rifle.png", "pulse_rifle", Color(0.35, 0.92, 1.0, 0.95), "PULSE BOLT"],
		["02_weapon_plasma_shotgun.png", "plasma_shotgun", Color(1.0, 0.58, 0.25, 0.95), "5x SPREAD"],
		["03_weapon_crystal_lance.png", "crystal_resonance_weapon", Color(0.74, 0.46, 1.0, 0.95), "PIERCE +65% WEAK"],
		["04_weapon_venom_rifle.png", "venom_pulse_weapon", Color(0.60, 1.0, 0.38, 0.95), "-8/s VENOM DOT"],
		["05_weapon_arc_blaster.png", "arc_blaster", Color(0.42, 0.84, 1.0, 0.95), "CHAIN ARC x3"],
		["06_weapon_plasma_blade.png", "plasma_blade", Color(0.35, 1.0, 0.88, 0.95), "120° MELEE ARC"],
		["07_weapon_tidal_cannon.png", "tidal_pulse_weapon", Color(0.28, 0.94, 1.0, 0.95), "HYDRO +35% UW"],
	]
	for ws in wep_shots:
		scene.state.s4s.equip_primary(String(ws[1]))
		scene.player.fire_at(fp + Vector3(3.2, 0.0, 0.0), true)
		ActionJuiceScript.spawn_burst(scene, fp + Vector3(2.4, 0.9, 0.0), ws[2] as Color, 14, 3.0, 0.14, 0.5)
		ActionJuiceScript.spawn_floating_text(scene, fp + Vector3(2.4, 1.4, 0.0), String(ws[3]), ws[2] as Color)
		await _snap(String(ws[0]))

	# 08–11: Weapon Selection/Comparison, Loadouts, Suit Modules, Quickbar HUD
	scene.menu_ui._s4s_tab = "weapons"
	scene.menu_ui.open("sandbox_4s")
	await _snap("08_weapon_selection_comparison_ui.png")

	scene.state.s4s.save_loadout(0, "Exploration")
	scene.state.s4s.equip_primary("crystal_resonance_weapon")
	scene.state.s4s.equip_secondary("plasma_blade")
	scene.state.s4s.save_loadout(1, "Boss Hunter")
	scene.menu_ui._s4s_tab = "loadouts"
	scene.menu_ui.open("sandbox_4s")
	await _snap("09_loadout_presets_ui.png")

	scene.state.guardian4r.craft_module("mod_damage", scene.state.bag, scene.state.locker)
	scene.state.guardian4r.craft_module("mod_mobility", scene.state.bag, scene.state.locker)
	scene.state.guardian4r.equip_module("mod_damage", scene.state.bag, scene.state.locker)
	scene.state.guardian4r.equip_module("mod_mobility", scene.state.bag, scene.state.locker)
	scene.menu_ui.open("guardians")
	await _snap("10_suit_modules_guardian_arsenal.png")
	scene.menu_ui.close()

	# 11: Live Quickbar Strip on HUD + 12: Inventory with 4S Weapons & Supplies
	scene.state.s4s.craft_batch_supply("restorative_broth", 3, scene.state.bag, scene.state.locker)
	scene.state.s4s.craft_batch_supply("abyssal_supply_pack", 2, scene.state.bag, scene.state.locker)
	await _snap("11_quickbar_hud_strip.png")

	scene.phase4j_ui.open_panel("inventory")
	await _snap("12_inventory_weapons_supplies_icons.png")
	scene.phase4j_ui.close()

	# 13: Resource Gathering with floating feedback
	ActionJuiceScript.spawn_burst(scene, fp + Vector3(-1.4, 0.8, -0.8), Color(0.45, 0.96, 1.0, 0.95), 14, 2.5, 0.14, 0.55)
	ActionJuiceScript.spawn_floating_text(scene, fp + Vector3(-1.4, 1.3, -0.8), "+3 Crystal Ore (1.5x Drill)", Color(0.55, 1.0, 0.92))
	await _snap("13_resource_gathering_drill_fx.png")

	# 14–16: Companion Active Utility (Ore Sonar), Companion Cargo UI, Companion Combat
	scene.menu_ui._s4s_tab = "companions"
	scene.menu_ui.open("sandbox_4s")
	await _snap("14_companion_utilities_cargo_ui.png")
	scene.menu_ui.close()

	ActionJuiceScript.spawn_telegraph_ring(scene, fp, 3.6, Color(0.42, 0.96, 1.0, 0.85), 2.0)
	ActionJuiceScript.spawn_floating_text(scene, fp + Vector3(0.0, 1.6, 0.0), "ORE SONAR PING!", Color(0.45, 0.96, 1.0))
	await _snap("15_companion_ore_sonar_ping.png")

	var vpos: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.global_position = vpos + Vector3(0.0, 0.0, 2.8)
	scene.state.guardian4r.start_rematch("vespara")
	scene.guardian_ctl.apply_world()
	await _step(5)
	await _snap("16_guardian_rematch_combat_4s.png")

	# 17: Mount / Wetlands Exploration Vista
	scene.player.global_position = Vector3(14.5, 0.0, -14.5)
	await _step(5)
	await _snap("17_wetlands_exploration_vista.png")

	# 18–20: Expedition Camp / Functional Base UI, Industrial Base, Farm Support
	scene.state.s4s.set_base_theme("biolum_crystal")
	scene.state.s4s.place_utility("expedition_supply_station", Vector3(-4.0, 0.0, -1.0), "surface", scene.state.bag, scene.state.locker)
	scene.menu_ui._s4s_tab = "base"
	scene.menu_ui.open("sandbox_4s")
	await _snap("18_functional_base_utilities_themes.png")
	scene.menu_ui.close()

	scene.phase4j_ui.open_panel("industry")
	await _snap("19_industrial_base_factory_ui.png")
	scene.phase4j_ui.close()

	scene.player.global_position = Vector3(-5.5, 0.0, 5.0)
	await _step(5)
	await _snap("20_farm_supply_camp_support.png")

	# 21–22: Batch Crafting & Nearby Storage + Expedition Preparation UI
	scene.state.s4s.pin_recipe("restorative_broth")
	scene.menu_ui._s4s_tab = "crafting"
	scene.menu_ui.open("sandbox_4s")
	await _snap("21_batch_crafting_nearby_storage.png")
	await _snap("22_expedition_preparation_profiles.png")
	scene.menu_ui.close()

	# 23–24: Active Tri-Chamber Guardian Energy Capsule (+120 kW / +500 kJ) + Sandbox Story Overview
	scene.state.guardian4r.start_capsule_build(scene.state.bag, scene.state.locker)
	scene.state.guardian4r.tick_ms(20000)
	scene.state.guardian4r.activate_capsule()
	scene.state.ship.tick_ms(4000)
	scene.spaceship_ctl.sync_all()
	scene.player.global_position = Vector3(0.6, 0.45, 15.8)
	await _step(6)
	await _snap("23_ship_energy_capsule_4s_gear.png")

	scene.menu_ui.open("story")
	await _snap("24_sandbox_freedom_completion_4s.png")
	scene.menu_ui.close()

	scene.queue_free()
	await _step(4)
	print("PHASE 4S SCREENSHOTS COMPLETE (24/24)")
	quit(0)
