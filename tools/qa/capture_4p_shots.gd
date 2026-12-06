extends SceneTree
## Captures 29 labeled Phase 4P in-game screenshots on real GPU (1280x720) into docs/screenshots/4p/.
## Shot #30 (live Web F3 SHA) is captured directly from https://uiu82465231-ui.github.io/bingoo/ after deploy.
##   godot --path . --resolution 1280x720 -s res://tools/qa/capture_4p_shots.gd

const SCENE := "res://scenes/world/forest_landing.tscn"
const OUT_DIR := "res://docs/screenshots/4p"
const L4M := preload("res://tools/qa/industry_layouts_4m.gd")

var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _wait(n := 6) -> void:
	for _i in n:
		await process_frame


func _snap(fname: String) -> void:
	if scene != null and scene.camera_rig != null:
		scene.camera_rig.snap_to_target()
	await _wait(4)
	var img := root.get_texture().get_image()
	if img != null:
		var abs_path := ProjectSettings.globalize_path(OUT_DIR + "/" + fname)
		img.save_png(abs_path)
		print("SHOT " + fname)


func _stock(gs: GameState1B) -> void:
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 0
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "reinforced_hull_plate", "thermal_ceramic",
			"navigation_matrix", "reactor_core_assembly", "thruster_assembly", "oxygen_membrane",
			"fuel_catalyst", "radiation_shield", "gravity_stabilizer", "cryogenic_fuel_cell",
			"reinforced_glass", "bio_polymer", "transport_container", "crystal_processor", "cavern_prism",
			"industrial_fuel", "ore_cyan", "alien_wood", "crystal_fragment"]:
		gs.locker.add(iid, 120)
	gs.survey.started = true
	for pid in gs.survey.part_ids():
		gs.survey.parts[String(pid)] = true
	gs.survey.repaired = true
	gs.rover.unlocked = true
	gs.drone.unlocked = true


func _put(mid: String, x: float, z: float, elev := 0, rot := 0.0, layer := "surface") -> String:
	var wy := ConstructionState.elevation_y(layer, elev)
	var p := scene.state.ind.snap(mid, Vector3(x, wy, z)) if scene.state.ind.is_industrial(mid) else Vector3(x, wy, z)
	var r := scene.state.outpost.place_module(mid, p, rot, scene.state.bag, scene.state.locker, layer, elev)
	scene.state.ind.refresh()
	return String(r.get("id", "")) if bool(r.ok) else ""


func _run() -> void:
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute("user://test_saves")

	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.save_path = "user://test_saves/shots_4p.json"
	root.add_child(scene)
	current_scene = scene
	await _wait(12)
	scene.saver = SaveService.new(scene.save_path)
	scene.player.use_sim_input = true
	var gs := scene.state
	_stock(gs)

	# 01: Ship Hub + Shipyard Terminal
	scene.player.reset_to(Vector3(-3.0, 0.0, 0.5))
	await _snap("01_ship_hub_and_shipyard_terminal.png")

	# Build multi-level industrial structure & platforms (Lv0 -> Lv1 -> Lv2)
	_put("const_foundation", 40.0, 3.0, 0)
	_put("const_pillar", 40.0, 3.0, 0)
	_put("const_platform", 40.0, 3.0, 1)
	_put("const_platform", 40.0, 5.0, 1)
	_put("const_platform", 42.0, 5.0, 1)
	_put("const_beam", 44.0, 5.0, 1)
	_put("const_hatch", 46.0, 5.0, 1)
	_put("const_stair", 38.0, 5.0, 0)
	_put("const_pillar", 40.0, 3.0, 1)
	_put("const_platform", 40.0, 3.0, 2)
	_put("const_platform", 42.0, 3.0, 2)
	_put("defense_turret", 42.0, 3.0, 2)
	_put("const_railing", 42.0, 6.0, 1)
	_put("const_bridge", 46.0, 3.0, 1)
	scene.construction_ctl.sync_all()
	scene.outpost_ctl.sync_all()
	scene.defense_ctl.sync_all()

	# 02: Multi-level construction tower overview
	scene.player.reset_to(Vector3(41.0, 0.0, 8.5))
	await _snap("02_multilevel_construction_overview.png")

	# 03: Explorer standing on Lv1 Elevated Platform
	scene.player.reset_to(Vector3(41.0, 2.55, 5.0))
	await _snap("03_standing_on_lv1_platform.png")

	# 04: Explorer standing on Lv2 Platform with Elevated Turret
	scene.player.reset_to(Vector3(40.5, 5.05, 3.0))
	await _snap("04_lv2_platform_with_turret.png")

	# 05: Explorer walking underneath cantilevered Lv1 Platform
	scene.player.reset_to(Vector3(42.0, 0.05, 5.0))
	await _snap("05_walk_underneath_lv1_platform.png")

	# 06: Build Mode with Construction category & Lv1 elevation
	scene.outpost_ctl.toggle_build_mode()
	scene.outpost_ctl.build_elevation = 1
	await _snap("06_build_mode_elevation_lv1.png")
	scene.outpost_ctl.exit_build_mode()

	# Build Vertical Logistics + Energy + Cargo + Vehicle Workshop wing
	var gen := _put("crystal_resonance_gen", 46.0, 8.0, 0)
	_put("solar_collector", 49.0, 8.0, 0)
	_put("industrial_battery_bank", 52.0, 8.0, 0)
	_put("emergency_backup_unit", 55.0, 8.0, 0)
	_put("power_distributor", 48.5, 5.5, 0)
	_put("power_switch", 51.5, 5.5, 0)
	_put("priority_controller", 54.5, 5.5, 0)
	_put("conveyor_ramp", 39.5, 5.5, 0)
	_put("conveyor_elevated", 40.5, 5.5, 1)
	_put("conveyor_covered", 41.5, 5.5, 1)
	_put("conveyor_ramp_down", 42.5, 5.5, 1)
	_put("vertical_item_lift", 41.5, 3.5, 0)
	_put("vertical_item_lift", 41.5, 3.5, 2)
	var cr := _put("ore_crusher", 44.0, 8.0, 0)
	_put("industrial_smelter", 41.0, 8.0, 0)
	_put("vehicle_workshop", 38.0, 8.0, 0)
	_put("remote_cargo_depot", 48.0, 3.0, 0)
	_put("surface_transfer_hub", 52.0, 3.0, 0)
	_put("cross_layer_dock", 55.0, 3.0, 0)
	gs.ind.accept(gen, "cavern_prism")
	gs.ind.accept(cr, "ore_cyan")
	gs.ind.accept(cr, "ore_cyan")
	gs.ind.tick_ms(12000)
	scene.industry_ctl.sync_all()

	# 07: Vertical Logistics (Ramps, Elevated/Covered Belts, Vertical Item Lift)
	scene.player.reset_to(Vector3(41.5, 0.0, 7.2))
	await _snap("07_vertical_logistics_ramps_and_lift.png")

	# 08: Advanced Energy Network (Crystal Resonance Gen, Solar, Batteries, Power Switch)
	scene.player.reset_to(Vector3(50.0, 0.0, 10.2))
	await _snap("08_advanced_energy_network.png")

	# 09: HD-2D Painted Industrial Machines & Status Lamps close-up
	scene.player.reset_to(Vector3(44.0, 0.0, 10.0))
	await _snap("09_hd2d_painted_machines_closeup.png")

	# 10: Blueprint Capture + 3D Translucent Ghost Plans
	var cap := gs.blueprints.capture_area(Vector2(44.0, 8.0), Vector2(4.0, 4.0), "surface", "Aerospace Wing")
	if bool(cap.ok):
		gs.blueprints.build_plan(String(cap.id), Vector2(46.0, 12.0), 0, "surface", 0)
	scene.industry_ctl.sync_all()
	scene.player.reset_to(Vector3(46.0, 0.0, 13.5))
	await _snap("10_blueprint_3d_ghost_plans.png")

	# 11: Vehicle Workshop & Upgraded Rover
	gs.vehicles.install_upgrade("rover", "cargo_rack", gs.bag, gs.locker)
	gs.vehicles.install_upgrade("rover", "high_traction_wheels", gs.bag, gs.locker)
	gs.vehicles.install_upgrade("rover", "protective_armor", gs.bag, gs.locker)
	gs.vehicles.install_upgrade("drone", "advanced_scanner", gs.bag, gs.locker)
	gs.vehicles.install_upgrade("drone", "cave_navigation", gs.bag, gs.locker)
	scene.player.reset_to(Vector3(38.0, 0.0, 10.0))
	await _snap("11_vehicle_workshop_bay.png")

	# 12: Cross-Layer Cargo Network (Remote Depot + Surface Transfer Hub + Cross-Layer Dock)
	scene.player.reset_to(Vector3(51.5, 0.0, 5.2))
	await _snap("12_cross_layer_cargo_hubs.png")

	# 13..22: Industry Management Panel Tabs (Overview, Production, Logistics, Power, Storage, Workers, Drones, Research, Blueprints, Analytics, Vehicles, Shipyard)
	var tab_shots := [
		["overview", "13_ui_industry_overview.png"],
		["production", "14_ui_industry_production.png"],
		["logistics", "15_ui_industry_logistics.png"],
		["power", "16_ui_industry_power_switch.png"],
		["drones", "17_ui_industry_drones_eta.png"],
		["research", "18_ui_research_aerospace_branches.png"],
		["blueprints", "19_ui_blueprints_library.png"],
		["analytics", "20_ui_factory_analytics_dashboard.png"],
		["vehicles", "21_ui_vehicle_engineering_upgrades.png"],
	]
	for pair in tab_shots:
		scene.phase4j_ui.ind_tab = String(pair[0])
		if not scene.phase4j_ui.is_open():
			scene.phase4j_ui.open_panel("industry")
		else:
			scene.phase4j_ui.refresh()
		await _snap(String(pair[1]))
	scene.phase4j_ui.close()

	# Build Modular Spaceship progressively!
	var sp := gs.ship
	for rid in ["bio_lab", "research_lab", "power_room", "cargo_bay", "companion_habitat"]:
		var r := sp.start_build("room", rid, gs.bag, gs.locker)
		sp.tick_ms(int(r.get("build_ms", 30000)))
	scene.spaceship_ctl.sync_all()
	# 22: Modular Ship mid-expansion (5 expansion rooms)
	scene.player.reset_to(Vector3(-6.2, 0.25, -4.0))
	await _snap("22_modular_ship_mid_expansion.png")

	for rid2 in ["engine_room", "life_support", "navigation_room", "airlock"]:
		var r2 := sp.start_build("room", rid2, gs.bag, gs.locker)
		sp.tick_ms(int(r2.get("build_ms", 30000)))
	for cid in ["hull_panels", "reinforced_hull", "landing_gear", "main_thrusters",
			"maneuvering_thrusters", "fuel_tank", "cooling_radiator", "sensor_array", "comm_antenna", "docking_port"]:
		var c := sp.start_build("component", cid, gs.bag, gs.locker)
		sp.tick_ms(int(c.get("build_ms", 30000)))
	sp.load_fuel(gs.bag, gs.locker, 4)
	gs.ug.aethron_defeated = true
	gs.ug.aethron_core_claimed = true
	scene.spaceship_ctl.sync_all()

	# 23: Completed 11-room Modular Spaceship + External Thrusters/Antennas/Fuel Tank
	scene.player.reset_to(Vector3(-6.2, 0.25, 0.5))
	await _snap("23_modular_ship_complete_exterior.png")

	# 24: Walking inside cutaway Modular Ship Power/Engine Wing
	scene.player.reset_to(Vector3(-6.2, 0.25, -2.5))
	await _snap("24_modular_ship_cutaway_interior.png")

	# 25: Shipyard UI Tab showing 9/9 Departure Readiness
	scene.phase4j_ui.ind_tab = "shipyard"
	scene.phase4j_ui.open_panel("industry")
	await _snap("25_ui_shipyard_9of9_readiness.png")
	scene.phase4j_ui.close()

	# 26: Cockpit Star Map showing 9/9 READY FOR DEPARTURE + Spore Moon intact
	scene.phase2b.open_map()
	await _snap("26_star_map_departure_readiness.png")
	scene.phase2b.close_map()

	# 27: Living Planet Rain Weather + Solar Attenuation + Ambient Audio
	gs.planet.seg["kind"] = PlanetState.KIND_RAIN
	gs.planet.world_ms = gs.planet.seg_start_ms + int(gs.planet.seg.get("calm_ms", 0)) + int(gs.planet.seg.get("forecast_ms", 0)) + 1000
	scene.player.reset_to(Vector3(48.0, 0.0, 9.5))
	await _snap("27_rain_weather_solar_factory.png")

	# 28: Inventory & Aerospace Resources Codex ([I])
	scene.phase4j_ui.open_panel("inventory")
	await _snap("28_ui_aerospace_inventory_icons.png")
	scene.phase4j_ui.close()

	# 29: F3 Diagnostic Overlay on local build
	scene.hud.toggle_debug()
	scene.player.reset_to(Vector3(42.0, 2.55, 5.0))
	await _snap("29_f3_diagnostic_overlay_4p.png")

	SaveService.new("user://test_saves/shots_4p.json").delete_save()
	print("CAPTURED 29/29 Phase 4P screenshots -> " + OUT_DIR)
	quit(0)
