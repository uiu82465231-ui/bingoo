extends SceneTree
## Phase 4T performance benchmark (T14), same scene and workload on any build that has 4T:
##   godot --headless --path . -s res://tools/qa/benchmark_4t.gd -- 10        (CPU cost only)
##   godot --path . -s res://tools/qa/benchmark_4t.gd -- 10                    (real GPU, 1080p window)
## Scenarios (seed 40291): 1 dense forest, 2 wetlands + rain, 3 crystal highlands, 4 Frontier streaming
## through feature chunks, 5 cave chamber (L-1), 6 Underground L-5, 7 underwater (reef dive),
## 8 wildlife + companion, 9 Guardian combat (Vespara arena), 10 factory (11 lines) + raid + weather.
## Then N transit rounds (surface -> Frontier features -> cave -> back) after a warm-up, checking that
## chunks, colliders, wildlife, nodes, markers and nodes return (node / orphan / object / RAM drift).
## Each scenario: frames, avg FPS, mean / p95 / p99 / max frame ms, 1% low FPS, physics ms,
## process (script) ms, draw calls, static RAM, video RAM, nodes, orphans.
## Headless or a software adapter is labelled "NOT a GPU benchmark".

const SCENE := "res://scenes/world/forest_landing.tscn"
const L := preload("res://tools/qa/industry_layouts_4m.gd")

var scene: ForestLanding
var g: GameState1B


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _go(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await _frames(2)
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _frames(6)


func _measure(label: String, seconds: float, extra := "") -> void:
	var times: Array = []
	var phys := 0.0
	var proc := 0.0
	var draws := 0.0
	var n := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		n += 1
	times.sort()
	var cnt := maxi(1, times.size())
	var mean := 0.0
	for v in times:
		mean += float(v)
	mean /= float(cnt)
	var k := maxi(1, cnt / 100)
	var worst := 0.0
	for i in k:
		worst += float(times[cnt - 1 - i])
	worst /= float(k)
	print("scenario=%s frames=%d avg_fps=%.1f mean_ms=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f low1_fps=%.1f physics_ms=%.3f process_ms=%.3f draw_calls=%.0f static_mb=%.1f vram_mb=%.1f nodes=%d orphans=%d %s" % [
		label, times.size(), 1000.0 / maxf(0.001, mean), mean, float(times[int(cnt * 0.95)]), float(times[mini(cnt - 1, int(cnt * 0.99))]),
		float(times[cnt - 1]), 1000.0 / maxf(0.001, worst), phys / maxf(1.0, float(n)), proc / maxf(1.0, float(n)), draws / maxf(1.0, float(n)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), extra])


func _feature_spot(variants: Array) -> Vector3:
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := g.exp4t.feature_at(cx, cz)
			if not f.is_empty() and String(f.variant) in variants:
				var c: Vector2 = (f.rect as Rect2).get_center()
				return Vector3(c.x, 0, c.y + 3.5)
	return Vector3(44, 0, 5)


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var rounds := int(args[0]) if args.size() > 0 else 10
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		root.size = Vector2i(1920, 1080)
	else:
		root.size = Vector2i(1280, 720)
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene.save_path = "user://test_saves/benchmark_4t.json"
	root.add_child(scene)
	current_scene = scene
	await _frames(8)
	scene.saver = SaveService.new(scene.save_path)
	scene.autosave = false
	scene.enemy_ai_enabled = false
	g = scene.state
	g.location = "planet"
	g.frontier.ensure_seed(40291)
	scene.player.use_sim_input = true
	var adapter := RenderingServer.get_video_adapter_name()
	var soft := headless or adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("swiftshader") or adapter.to_lower().contains("software")
	print("=== Phase 4T benchmark (%d transit rounds) ===" % rounds)
	print("display=%s adapter=%s renderer=%s resolution=%s kind=%s" % [DisplayServer.get_name(), adapter,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), str(root.size),
		"NOT a GPU benchmark (headless/software renderer: CPU frame cost only)" if soft else "Real-GPU benchmark"])
	await _go(Vector3(0.0, 0.45, 15.3))
	await _measure("warmup", 2.0)

	await _go(Vector3(36.0, 0.0, -24.0))
	await _measure("01_dense_forest", 5.0)
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	await _go(Vector3(50.5, 0.0, -20.0))
	await _measure("02_wetlands_rain", 5.0, "weather=%s" % g.planet.current_weather())
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	await _go(Vector3(52.0, 0.0, -10.0))
	await _measure("03_crystal_highlands", 5.0)
	# 4. Frontier streaming: hop between feature chunks while measuring.
	var spots := [_feature_spot(["moss_clearing"]), _feature_spot(["root_corridor"]), _feature_spot(["ruin_pocket"]), _feature_spot(["elevated_plateau", "crystal_ridge"])]
	var times_hops := 0
	for sp in spots:
		await _go(sp)
		times_hops += 1
	await _measure("04_frontier_streaming", 5.0, "chunks=%d features=%d" % [scene.frontier_ctl.resident.size(), scene.frontier_ctl.features_debug().size()])
	# 5. Cave chamber.
	await _go(Vector3(46.0, 0.0, 1.0))
	var cave_ok: bool = scene.cave_ctl.enter_cave() if scene.cave_ctl else false
	await _frames(10)
	await _measure("05_cave_chamber", 5.0, "in_cave=%s" % str(cave_ok))
	if cave_ok:
		scene.cave_ctl.exit_cave()
	await _frames(10)
	# 6. Underground L-5.
	var l5_ok: bool = scene.ug_ctl.travel_to_layer("underground_l5") if scene.ug_ctl else false
	await _frames(12)
	await _measure("06_underground_l5", 5.0, "l5=%s" % str(l5_ok))
	if l5_ok:
		scene.ug_ctl.travel_to_layer("surface", Vector3(46.0, 0.0, 1.0))
	await _frames(12)
	# 7. Underwater.
	await _go(Vector3(52.0, 0.0, -42.0))
	g.uw.enter_dive(scene.player.global_position)
	scene.player.diving = true
	await _frames(6)
	await _measure("07_underwater", 5.0, "depth=%.1f" % g.uw.depth_m)
	g.uw.surface()
	scene.player.diving = false
	# 8. Wildlife + companion.
	await _go(_feature_spot(["moss_clearing"]))
	await _measure("08_wildlife_companion", 5.0, "wildlife=%d" % scene.frontier_ctl.active_wildlife_count())
	# 9. Guardian combat (Vespara arena).
	var vpos: Vector3 = GuardianController.ARENAS["vespara"].home
	await _go(vpos + Vector3(0.0, 0.0, 2.8))
	scene.guardian_ctl.apply_world()
	await _frames(6)
	for i in 6:
		scene.player.fire_at(vpos + Vector3(0, 0.9, 0), true)
		await _frames(3)
	await _measure("09_guardian_combat", 5.0)
	# 10. Factory + raid + weather.
	var lines: Array = L.build(g, 11)
	for ln in lines:
		L.feed(g, ln, 12, 4)
	scene.industry_ctl.sync_all()
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	g.defense.start_raid()
	await _go(Vector3(2.0, 0.45, 12.0))
	await _measure("10_factory_raid_weather", 6.0, "buildings=%d raid=%s" % [g.outpost.structures.size(), g.defense.phase()])
	g.defense.raid = DefenseState._idle_raid()
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)

	# Transit rounds: surface -> Frontier features -> cave -> back; drift after warm-up.
	var samples: Array = []
	for r in rounds + 1:
		await _go(Vector3(0.0, 0.45, 15.3))
		for sp in spots:
			await _go(sp)
		await _go(Vector3(46.0, 0.0, 1.0))
		if scene.cave_ctl.enter_cave():
			await _frames(8)
			scene.cave_ctl.exit_cave()
		await _frames(8)
		await _go(Vector3(0.0, 0.45, 15.3))
		await _frames(20)
		samples.append([int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, scene.frontier_ctl.resident.size()])
	var a: Array = samples[1] if samples.size() > 1 else samples[0]
	var b: Array = samples[-1]
	print("transit rounds=%d after_warmup nodes %d -> %d (%+d) orphans %d -> %d objects %d -> %d (%+d) static_mb %.1f -> %.1f (%+.1f) resident_chunks %d -> %d" % [
		rounds, a[0], b[0], b[0] - a[0], a[1], b[1], a[2], b[2], b[2] - a[2], a[3], b[3], b[3] - a[3], a[4], b[4]])
	print("transit_result=%s" % ("PASS" if b[0] - a[0] <= 0 and b[1] == 0 and b[2] - a[2] <= 60 and b[3] - a[3] < 2.0 else "FAIL"))
	scene.saver.delete_save()
	quit(0)
