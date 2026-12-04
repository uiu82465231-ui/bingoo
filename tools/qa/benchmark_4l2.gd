extends SceneTree
## Phase 4L-II performance benchmark.
##   Real GPU (run on a desktop with a GPU, windowed):
##     godot --path . -s res://tools/qa/benchmark_4l2.gd -- 30
##   Headless (CPU frame cost only, no rendering):
##     godot --headless --path . -s res://tools/qa/benchmark_4l2.gd -- 20
## Loads the main scene with the 4L-II fixture save (habitat, 2 workers,
## active Terra Shellback), fills the habitat (4 housed), then measures for
## N seconds: frames/s, mean and p95 frame time, physics process time.
## The report names the renderer/adapter. A software adapter (llvmpipe,
## SwiftShader, Microsoft Basic Render) or headless is reported as
## "NOT a GPU benchmark" so those numbers are never mistaken for GPU results.

const SCENE := "res://scenes/world/forest_landing.tscn"
const FIX := "res://tests/fixtures/saves/save_v3_4l2_web.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args.size() > 0 else 20.0
	var scene := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 6:
		await physics_frame
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var path := "user://test_saves/benchmark_4l2.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIX))
	f.close()
	scene.save_path = path
	scene.saver = SaveService.new(path)
	scene.load_game()
	for i in 10:
		await physics_frame
	if scene.state.compx.jobs.is_empty():
		print("benchmark: fixture failed to load (%s)" % scene.load_status)
		quit(1)
		return
	var cx: CompanionAdvanced = scene.state.compx
	var hab := ""
	for sid in scene.state.outpost.structures:
		if String(scene.state.outpost.structures[sid].module_id) == "creature_habitat":
			hab = sid
	scene.state.comp.roster_modules = 3
	for i in 6:
		var uid := scene.state.comp.create_instance(["hollow_grazer", "root_weaver", "prism_crawler"][i % 3], "captured")
		if uid != "" and cx.capacity_of(hab) > (cx._rec(hab).assigned as Array).size():
			cx.assign_habitat(uid, hab)
	for i in 30:
		await process_frame
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	var phys := 0.0
	var frames := 0
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		frames += 1
	times.sort()
	var mean := 0.0
	for v in times:
		mean += v
	mean /= maxf(1.0, float(times.size()))
	var p95: float = times[int(times.size() * 0.95)] if not times.is_empty() else 0.0
	var adapter := RenderingServer.get_video_adapter_name()
	var vendor := RenderingServer.get_video_adapter_vendor()
	var headless := DisplayServer.get_name() == "headless"
	var soft := headless or adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("swiftshader") \
		or adapter.to_lower().contains("basic render") or adapter.to_lower().contains("software")
	print("=== Phase 4L-II benchmark ===")
	print("display=%s adapter=%s vendor=%s renderer=%s" % [DisplayServer.get_name(), adapter, vendor,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	print("kind=%s" % ("NOT a GPU benchmark (headless/software renderer: CPU frame cost only)" if soft else "Real-GPU benchmark"))
	print("workers=%d jobs=%d roster=%d" % [scene.companion_ctl.worker_nodes.size(), cx.jobs.size(), scene.state.comp.roster.size()])
	scene.saver.delete_save()
	print("frames=%d seconds=%.1f fps=%.1f mean_ms=%.2f p95_ms=%.2f physics_ms_mean=%.3f" % [frames, seconds,
		float(frames) / maxf(0.001, seconds), mean, p95, phys / maxf(1.0, float(frames))])
	quit(0)
