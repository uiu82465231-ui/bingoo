extends SceneTree
## STARLiT Phase 4P Real-GPU Performance Benchmark Matrix (Scenarios A–E).
##   Real GPU (RTX 3050):
##     godot --path . --resolution 1280x720 -s res://tools/qa/benchmark_4p.gd -- 10 A
##     godot --path . --resolution 1920x1080 --disable-vsync -s res://tools/qa/benchmark_4p.gd -- 10 E
## Scenarios:
##   A: Multi-level factory (240+ buildings: Lv0-Lv2 decks, ramps, lifts, machines, power switches)
##   B: Full modular spaceship drydock (all 11 rooms + 10 external components) + Shipyard UI
##   C: Blueprint capture + atomic Build All + 3D Ghost Plans (48 ghosts)
##   D: Analytics dashboard open + running factory
##   E: Combined late-game mega-outpost + full 9/9 modular ship + elevated turrets + active weather

const SCENE := "res://scenes/world/forest_landing.tscn"
const L4M := preload("res://tools/qa/industry_layouts_4m.gd")


func _initialize() -> void:
	_run.call_deferred()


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
		gs.locker.add(iid, 200)


func _build_full_ship(gs: GameState1B) -> void:
	var sp := gs.ship
	for rid in ["bio_lab", "research_lab", "power_room", "cargo_bay", "companion_habitat",
			"engine_room", "life_support", "navigation_room", "airlock"]:
		var r := sp.start_build("room", rid, gs.bag, gs.locker)
		sp.tick_ms(int(r.get("build_ms", 30000)))
	for cid in ["hull_panels", "reinforced_hull", "landing_gear", "main_thrusters",
			"maneuvering_thrusters", "fuel_tank", "cooling_radiator", "sensor_array", "comm_antenna", "docking_port"]:
		var c := sp.start_build("component", cid, gs.bag, gs.locker)
		sp.tick_ms(int(c.get("build_ms", 30000)))
	sp.load_fuel(gs.bag, gs.locker, 4)


func _build_multi_level_wing(gs: GameState1B) -> void:
	var op := gs.outpost
	for ix in range(4):
		var x := 39.0 + ix * 4.0
		op.place_module("const_foundation", Vector3(x, 0.0, 2.0), 0.0, gs.bag, gs.locker, "surface", 0)
		op.place_module("const_pillar", Vector3(x, 0.0, 2.0), 0.0, gs.bag, gs.locker, "surface", 0)
		op.place_module("const_platform", Vector3(x, 2.5, 2.0), 0.0, gs.bag, gs.locker, "surface", 1)
		op.place_module("const_platform", Vector3(x + 2.0, 2.5, 2.0), 0.0, gs.bag, gs.locker, "surface", 1)
		op.place_module("const_pillar", Vector3(x, 2.5, 2.0), 0.0, gs.bag, gs.locker, "surface", 1)
		op.place_module("const_platform", Vector3(x, 5.0, 2.0), 0.0, gs.bag, gs.locker, "surface", 2)
		op.place_module("defense_turret", Vector3(x, 5.0, 2.0), 0.0, gs.bag, gs.locker, "surface", 2)


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args.size() > 0 else 10.0
	var scen := String(args[1]).to_upper() if args.size() > 1 else "A"
	var scene := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene.save_path = "user://test_saves/benchmark_4p.json"
	root.add_child(scene)
	current_scene = scene
	for _i in 6:
		await physics_frame
	scene.saver = SaveService.new(scene.save_path)
	var g: GameState1B = scene.state
	_stock(g)
	var lines: Array = []
	match scen:
		"A":
			lines = L4M.build(g, 20)
			for ln in lines:
				L4M.feed(g, ln, 10, 4)
			_build_multi_level_wing(g)
			scene.player.reset_to(Vector3(44.0, 0.0, 5.0))
		"B":
			_build_full_ship(g)
			scene.player.reset_to(Vector3(-4.0, 0.0, -2.0))
			scene.phase4j_ui.ind_tab = "shipyard"
			scene.phase4j_ui.open_panel("industry")
		"C":
			lines = L4M.build(g, 8)
			for ln in lines:
				L4M.feed(g, ln, 8, 2)
			var cap := g.blueprints.capture_area(Vector2(42.0, 5.0), Vector2(6.0, 6.0), "surface", "Bench BP")
			if bool(cap.ok):
				g.blueprints.build_plan(String(cap.id), Vector2(56.0, 5.0), 0, "surface", 0)
			scene.player.reset_to(Vector3(48.0, 0.0, 6.0))
		"D":
			lines = L4M.build(g, 16)
			for ln in lines:
				L4M.feed(g, ln, 12, 4)
			scene.phase4j_ui.ind_tab = "analytics"
			scene.phase4j_ui.open_panel("industry")
			scene.player.reset_to(Vector3(42.0, 0.0, 5.0))
		"E":
			lines = L4M.build(g, 20)
			for ln in lines:
				L4M.feed(g, ln, 12, 4)
			_build_multi_level_wing(g)
			_build_full_ship(g)
			g.planet.seg["kind"] = PlanetState.KIND_RAIN
			g.planet.world_ms = g.planet.seg_start_ms + int(g.planet.seg.get("calm_ms", 0)) + int(g.planet.seg.get("forecast_ms", 0)) + 1000
			scene.player.reset_to(Vector3(12.0, 0.0, 5.0))
	scene.construction_ctl.sync_all()
	scene.outpost_ctl.sync_all()
	scene.industry_ctl.sync_all()
	scene.spaceship_ctl.sync_all()
	scene.defense_ctl.sync_all()
	for _i in 25:
		await process_frame
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	var phys := 0.0
	var frames := 0
	var step0 := g.ind.step
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		frames += 1
	times.sort()
	var sum := 0.0
	for x in times:
		sum += x
	var mean := sum / maxf(1.0, float(times.size()))
	var p95 := times[mini(times.size() - 1, int(floor(times.size() * 0.95)))] if not times.is_empty() else 0.0
	var fps := 1000.0 / maxf(0.01, mean)
	var adapter := RenderingServer.get_video_adapter_name()
	var vsync_mode := DisplayServer.window_get_vsync_mode()
	var sz := root.size
	print("BENCH_4P scenario=%s res=%dx%d vsync=%d adapter=\"%s\" fps=%.1f mean_ms=%.2f p95_ms=%.2f phys_ms=%.2f structs=%d nodes=%d static_mb=%.1f steps=%d" % [
		scen, sz.x, sz.y, vsync_mode, adapter, fps, mean, p95, phys / maxf(1.0, float(frames)),
		g.outpost.structures.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, g.ind.step - step0])
	quit(0)
