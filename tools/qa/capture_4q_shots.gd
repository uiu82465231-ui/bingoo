extends SceneTree
## STARLiT Phase 4Q Real-GPU Screenshot Capture (1280x720) -> docs/screenshots/4q/
## Run: godot --path . --script res://tools/qa/capture_4q_shots.gd

const OUT_DIR := "res://docs/screenshots/4q"


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await process_frame


func _snap(fname: String) -> void:
	await _step(4)
	var img := root.get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, fname]
	img.save_png(path)
	print("  shot %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/shots_4q.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(12)

	# 01: Opening Sequence Banner + Ship Hub
	await _snap("01_opening_sequence_ship_hub.png")

	# 02-07: Main Menu, New Game Setup, Save Export/Import, Settings, Controls, 7-Chapter Story Summary
	scene.menu_ui.open("main")
	await _snap("02_main_menu_overlay.png")
	scene.menu_ui.open("new_game")
	await _snap("03_new_game_setup_difficulties.png")
	scene.menu_ui.open("save")
	await _snap("04_save_export_import_manager.png")
	scene.menu_ui.open("settings")
	await _snap("05_settings_graphics_audio_access.png")
	scene.menu_ui.open("controls")
	await _snap("06_controls_reference.png")

	# Populate full First Planet Completion for Story Summary + Star Map shots
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.state.civ.settlements["verdari_grove"] = true
	for i in 5:
		scene.state.res4j.codex_discovered["item_%d" % i] = true
	scene.state.ug.explored_rooms["l1_start"] = true
	for c in ["vespara_core", "kryolith_core", "neravoss_core", "aethron_core"]:
		scene.state.guardians.cores.append(c)
	scene.state.ug.aethron_defeated = true
	scene.state.guardians.nav_core_activated = true
	for n in scene.state.ind.research_nodes():
		scene.state.ind.research_done[String(n.id)] = true
	for rid in scene.state.ship.room_defs:
		scene.state.ship.rooms_built[String(rid)] = true
	for cid in scene.state.ship.comp_defs:
		scene.state.ship.components_built[String(cid)] = true
	scene.state.ship.fuel_units = 100
	scene.state.ship.rev += 1
	scene.spaceship_ctl.sync_all()

	scene.menu_ui.open("story")
	await _snap("07_planet_completion_summary_7of7.png")
	scene.menu_ui.close()

	# 08: Inventory QOL (Merge/Sort + Deposit All -> Locker)
	scene.state.bag.add("ore_cyan", 3)
	scene.state.bag.add("ore_violet", 2)
	scene.phase4j_ui.open_panel("inventory")
	await _snap("08_inventory_qol_merge_deposit.png")
	scene.phase4j_ui.close()

	# 09: Cockpit Star Map with 7/7 Story & Planet Complete Banner
	scene.phase2b.open_map()
	await _snap("09_star_map_planet_complete_banner.png")
	scene.phase2b.close_map()

	# 10: Contextual Tip Pill + Outdoor Exploration
	scene.player.global_position = Vector3(-5.9, 0.0, -1.8)
	scene.state.exp4q.skip_opening()
	scene.state.exp4q.trigger_tip("build_mode")
	await _snap("10_contextual_tip_and_world.png")

	scene.queue_free()
	await _step(4)
	print("PHASE 4Q SCREENSHOTS COMPLETE (10/10)")
	quit(0)
