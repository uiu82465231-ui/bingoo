extends SceneTree
## STARLiT Phase 4Q Real-GPU Performance Benchmark Matrix (RTX 3050, GL Compatibility).
## Measures Avg FPS, 1% low, Mean ms, p95, p99, Max spike, Draw Calls, VRAM MB, RAM MB, Nodes & Orphans
## across key First Planet scenarios including Combined Stress (240-bldg Factory + Active Raid + Rain).
## Run: godot --path . --script res://tools/qa/benchmark_4q.gd

const FRAMES := 90


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await process_frame


func _measure(label: String, res: Vector2i, vsync: bool) -> void:
	DisplayServer.window_set_size(res)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	await _step(15)
	var dts: Array[float] = []
	var t_prev := Time.get_ticks_usec()
	for _i in FRAMES:
		await process_frame
		var t_now := Time.get_ticks_usec()
		dts.append(float(t_now - t_prev) / 1000.0)
		t_prev = t_now
	var sum := 0.0
	for x in dts:
		sum += x
	var sorted := dts.duplicate()
	sorted.sort()
	var mean_ms := sum / float(dts.size())
	var fps := 1000.0 / maxf(0.001, mean_ms)
	var p95: float = sorted[mini(sorted.size() - 1, int(float(sorted.size()) * 0.95))]
	var p99: float = sorted[mini(sorted.size() - 1, int(float(sorted.size()) * 0.99))]
	var max_ms: float = sorted[-1]
	var low1_fps := 1000.0 / maxf(0.001, p99)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ram_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var vram_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("BENCH | %-34s | %dx%d %s | avg=%6.1f fps | 1%%low=%5.1f | mean=%5.2fms p95=%5.2fms p99=%5.2fms max=%5.2fms | draws=%d vram=%.1fMB ram=%.1fMB nodes=%d orphans=%d" % [
		label, res.x, res.y, "VSyncON " if vsync else "VSyncOFF", fps, low1_fps, mean_ms, p95, p99, max_ms, draws, vram_mb, ram_mb, nodes, orphans])


func _run() -> void:
	print("=== STARLiT Phase 4Q Real-GPU Benchmark · Adapter: %s ===" % RenderingServer.get_video_adapter_name())
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/bench_4q.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(20)

	# 1. Ship Hub
	await _measure("S1: Ship Hub + Opening", Vector2i(1280, 720), false)
	await _measure("S1: Ship Hub + Opening", Vector2i(1920, 1080), false)

	# 2. Dense Forest / Wetlands + Rain Weather
	scene.player.global_position = Vector3(16.0, 0.0, -14.0)
	scene.state.planet.seg = {"kind": PlanetState.KIND_RAIN, "calm_ms": 0, "forecast_ms": 0, "active_ms": 60000, "ending_ms": 0, "total_ms": 60000}
	await _step(10)
	await _measure("S2: Wetlands + Rain Weather", Vector2i(1280, 720), false)

	# 3. Build 200-structure Vertical Factory + Defense Turrets + Full Modular Spaceship + Active Raid!
	scene.state.locker.slots = 256
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "electronic_circuit", "copper_conductor", "battery", "energy_capacitor", "crystal_fragment", "ore_cyan", "ore_violet", "treated_timber", "aerospace_alloy", "crystal_processor", "thermal_ceramic", "turret_ammo"]:
		scene.state.locker.add(iid, 600)
	for n in scene.state.ind.research_nodes():
		scene.state.ind.research_done[String(n.id)] = true
	var placed := 0
	for gx in range(10):
		for gz in range(8):
			var wx := 36.0 + float(gx) * 2.0
			var wz := 4.0 + float(gz) * 2.0
			var rf := scene.state.outpost.place_module("const_foundation", Vector3(wx, 0.0, wz), 0.0, scene.state.bag, scene.state.locker, "surface", 0)
			if bool(rf.ok):
				placed += 1
			var rp := scene.state.outpost.place_module("const_pillar", Vector3(wx, 0.0, wz), 0.0, scene.state.bag, scene.state.locker, "surface", 0)
			if bool(rp.ok):
				placed += 1
			var rpl := scene.state.outpost.place_module("const_platform", Vector3(wx, 2.5, wz), 0.0, scene.state.bag, scene.state.locker, "surface", 1)
			if bool(rpl.ok):
				placed += 1
	for rid in scene.state.ship.room_defs:
		scene.state.ship.rooms_built[String(rid)] = true
	for cid in scene.state.ship.comp_defs:
		scene.state.ship.components_built[String(cid)] = true
	scene.state.ship.rev += 1
	scene.construction_ctl.sync_all()
	scene.spaceship_ctl.sync_all()
	scene.industry_ctl.sync_all()
	scene.state.defense.start_raid()
	scene.player.global_position = Vector3(42.0, 2.5, 10.0)
	await _step(20)

	print("Stress scene populated: %d multi-level structures + full 11-room/10-comp ship + active Raid + Rain" % placed)
	await _measure("S3: Combined Stress 720p", Vector2i(1280, 720), true)
	await _measure("S3: Combined Stress 720p", Vector2i(1280, 720), false)
	await _measure("S3: Combined Stress 1080p", Vector2i(1920, 1080), true)
	await _measure("S3: Combined Stress 1080p", Vector2i(1920, 1080), false)

	scene.queue_free()
	await _step(5)
	print("=== PHASE 4Q GPU BENCHMARK COMPLETE ===")
	quit(0)
