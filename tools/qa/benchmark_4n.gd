extends SceneTree
## Phase 4N performance benchmark: same scene, same seed, same factory, same warm-up
## on a 4M build and a 4N build (the script does not need 4N code to run).
##   godot --headless --path . -s res://tools/qa/benchmark_4n.gd -- 22 3
##     args: factory lines (11 buildings each; 22 = 242 buildings), route rounds
## Each round: ship (4 s) -> marsh (6 s) -> cave L-1 (4 s) -> ship (4 s), with the
## factory running. Reports per round: mean / p95 frame time, physics time, the
## 4N planet tick cost (if present), node count and static RAM, and the adapter.
## Headless or a software adapter is labelled "NOT a GPU benchmark".

const SCENE := "res://scenes/world/forest_landing.tscn"
const L := preload("res://tools/qa/industry_layouts_4m.gd")

var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _stay(seconds: float, times: Array, phys: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)


func _go(p: Vector3) -> void:
	scene.player.reset_to(p)
	scene.camera_rig.snap_to_target()
	for i in 4:
		await physics_frame


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var lines_n := int(args[0]) if args.size() > 0 else 22
	var rounds := int(args[1]) if args.size() > 1 else 3
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene.save_path = "user://test_saves/benchmark_4n.json"
	root.add_child(scene)
	current_scene = scene
	for i in 6:
		await physics_frame
	scene.saver = SaveService.new(scene.save_path)
	var g: GameState1B = scene.state
	var lines: Array = L.build(g, lines_n)
	for ln in lines:
		L.feed(g, ln, 12, 4)
	scene.industry_ctl.sync_all()
	scene.player.use_sim_input = true
	var has_planet := g.get("planet") != null
	var adapter := RenderingServer.get_video_adapter_name()
	var headless := DisplayServer.get_name() == "headless"
	var soft := headless or adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("swiftshader") \
		or adapter.to_lower().contains("basic render") or adapter.to_lower().contains("software")
	print("=== Phase 4N benchmark (%d lines, %d buildings, %d rounds, 4N code: %s) ===" % [lines.size(), g.outpost.structures.size(), rounds, str(has_planet)])
	print("display=%s adapter=%s renderer=%s kind=%s" % [DisplayServer.get_name(), adapter,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"NOT a GPU benchmark (headless/software renderer: CPU frame cost only)" if soft else "Real-GPU benchmark"])
	# Warm-up: one full route, not measured.
	var ship := Vector3(0.0, 0.45, 15.3)
	var marsh := Vector3(46.2, 0.0, -21.8)
	await _go(ship)
	await _stay(3.0, [], [])
	await _go(marsh)
	await _stay(3.0, [], [])
	await _go(ship)
	await _stay(2.0, [], [])
	for r in rounds:
		var times: Array = []
		var phys: Array = []
		await _go(ship)
		await _stay(4.0, times, phys)
		await _go(Vector3(40.0, 0.0, 1.0))
		await _stay(1.0, times, phys)
		await _go(marsh)
		await _stay(6.0, times, phys)
		var cave_ok: bool = scene.cave_ctl.enter_cave() if scene.cave_ctl else false
		for i in 6:
			await physics_frame
		await _stay(4.0, times, phys)
		if cave_ok:
			scene.cave_ctl.exit_cave()
		for i in 6:
			await physics_frame
		await _go(ship)
		await _stay(4.0, times, phys)
		for ln in lines:
			L.feed(g, ln, 6, 1)
		times.sort()
		var mean := 0.0
		for v in times:
			mean += v
		mean /= maxf(1.0, float(times.size()))
		var p95: float = times[int(times.size() * 0.95)] if not times.is_empty() else 0.0
		var pm := 0.0
		for v in phys:
			pm += v
		pm /= maxf(1.0, float(phys.size()))
		var planet_us := -1.0
		if has_planet:
			var s0 := Time.get_ticks_usec()
			for i in 100:
				g.planet.tick_ms(16)
			planet_us = float(Time.get_ticks_usec() - s0) / 100.0
		var s1 := Time.get_ticks_usec()
		g.ind.tick_ms(1000)
		var ind_us := float(Time.get_ticks_usec() - s1) / 10.0
		print("round=%d frames=%d mean_ms=%.2f p95_ms=%.2f physics_ms=%.3f planet_tick_us=%.1f industry_step_us=%.0f nodes=%d static_mb=%.1f cave=%s wildlife=%d" % [
			r + 1, times.size(), mean, p95, pm, planet_us, ind_us,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, str(cave_ok),
			int(scene.frontier_ctl.active_wildlife_count()) if scene.frontier_ctl else -1])
	scene.saver.delete_save()
	quit(0)
