extends SceneTree
## Phase 4M performance benchmark (main scene with a running factory).
##   Real GPU (desktop with a GPU, windowed — e.g. the RTX 3050 machine):
##     godot --path . -s res://tools/qa/benchmark_4m.gd -- 30 medium
##   Headless (CPU frame cost only, no rendering):
##     godot --headless --path . -s res://tools/qa/benchmark_4m.gd -- 20 medium
## Sizes: small (1 crusher line), medium (8), large (24); each line is 11
## buildings with belts, an inserter, a generator and a battery, fed every
## 10 s. The camera sits over the factory. Reports frames/s, mean / p95 frame
## time, physics time, the industry step cost and visual node count, and names
## the renderer/adapter. Headless or a software adapter (llvmpipe,
## SwiftShader, Microsoft Basic Render) is reported as "NOT a GPU benchmark".

const SCENE := "res://scenes/world/forest_landing.tscn"
const L := preload("res://tools/qa/industry_layouts_4m.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args.size() > 0 else 20.0
	var size := String(args[1]) if args.size() > 1 else "medium"
	var scene := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene.save_path = "user://test_saves/benchmark_4m.json"
	root.add_child(scene)
	current_scene = scene
	for i in 6:
		await physics_frame
	scene.saver = SaveService.new(scene.save_path)
	var g: GameState1B = scene.state
	var lines: Array = L.build(g, int(L.SIZES.get(size, 8)))
	for ln in lines:
		L.feed(g, ln, 12, 4)
	scene.industry_ctl.sync_all()
	if not lines.is_empty():
		var p: Vector3 = g.outpost.structures[String(lines[0].crusher)].position
		scene.player.use_sim_input = true
		scene.player.reset_to(p + Vector3(0, 0, 3.0))
	for i in 30:
		await process_frame
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	var phys := 0.0
	var frames := 0
	var next_feed := 10.0
	var step0 := g.ind.step
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		frames += 1
		if float(now - t0) / 1e6 > next_feed:
			next_feed += 10.0
			for ln in lines:
				L.feed(g, ln, 6, 1)
	times.sort()
	var mean := 0.0
	for v in times:
		mean += v
	mean /= maxf(1.0, float(times.size()))
	var p95: float = times[int(times.size() * 0.95)] if not times.is_empty() else 0.0
	# Industry step cost, measured on its own (same factory, 50 steps).
	var s0 := Time.get_ticks_usec()
	g.ind.tick_ms(5000)
	var step_us := float(Time.get_ticks_usec() - s0) / 50.0
	var adapter := RenderingServer.get_video_adapter_name()
	var vendor := RenderingServer.get_video_adapter_vendor()
	var headless := DisplayServer.get_name() == "headless"
	var soft := headless or adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("swiftshader") \
		or adapter.to_lower().contains("basic render") or adapter.to_lower().contains("software")
	print("=== Phase 4M benchmark (%s factory) ===" % size)
	print("display=%s adapter=%s vendor=%s renderer=%s" % [DisplayServer.get_name(), adapter, vendor,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	print("kind=%s" % ("NOT a GPU benchmark (headless/software renderer: CPU frame cost only)" if soft else "Real-GPU benchmark"))
	var dbg: Dictionary = scene.industry_ctl.debug()
	print("lines=%d buildings=%d visuals=%d steps_run=%d crafted=%d" % [lines.size(), int(dbg.buildings), int(dbg.nodes_shown),
		g.ind.step - step0, int(dbg.crafted)])
	print("frames=%d seconds=%.1f fps=%.1f mean_ms=%.2f p95_ms=%.2f physics_ms_mean=%.3f industry_step_us=%.0f" % [frames, seconds,
		float(frames) / maxf(0.001, seconds), mean, p95, phys / maxf(1.0, float(frames)), step_us])
	scene.saver.delete_save()
	quit(0)
