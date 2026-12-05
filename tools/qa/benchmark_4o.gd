extends SceneTree
## Phase 4O performance benchmark, section 16 scenarios A–D on the real main scene:
##   godot --headless --path . -s res://tools/qa/benchmark_4o.gd -- 22 2
##     args: factory lines for scenario B (11 buildings each; 22 = 242 buildings), D round trips
## On the owner's machine run it WITHOUT --headless to measure the GPU path:
##   godot --path . -s res://tools/qa/benchmark_4o.gd -- 22 2
##  A  settlement: explorer inside Verdari Grove, every settlement's NPCs awake, nearby
##     wildlife, alien rain active, HUD on, the Trade window open
##  B  factory: 242 buildings (4M layouts) fed and running, companion labor + drones from the
##     layouts, market ticking, rain on the grow beds
##  C  base raid: turret + power unit at the landing, a wave-3 raid in ASSAULT (scouts,
##     marksman, heavy), the follower on Guard, turret tracers
##  D  travel: surface -> Sanctuary zone -> cave L-1 -> surface, `rounds` times
## Per scenario: frames, avg FPS, mean / p95 / p99 frame time, 1% low FPS, physics ms,
## NPC tick cost (per NPC), industry step cost, raid tick cost, nodes, static RAM, draw calls.
## Headless or a software adapter is labelled "NOT a GPU benchmark" (CPU frame cost only).

const SCENE := "res://scenes/world/forest_landing.tscn"
const L := preload("res://tools/qa/industry_layouts_4m.gd")

var scene: ForestLanding
var g: GameState1B


func _initialize() -> void:
	_run.call_deferred()


func _stay(seconds: float, times: Array, phys: Array, draws: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _go(p: Vector3) -> void:
	scene.player.reset_to(p)
	scene.camera_rig.snap_to_target()
	for i in 6:
		await physics_frame


func _usec(c: Callable, n: int) -> float:
	var s := Time.get_ticks_usec()
	for i in n:
		c.call()
	return float(Time.get_ticks_usec() - s) / float(n)


func _report(label: String, times: Array, phys: Array, draws: Array, extra: String) -> void:
	var t := times.duplicate()
	t.sort()
	var n := maxi(1, t.size())
	var mean := 0.0
	for v in t:
		mean += float(v)
	mean /= float(n)
	var worst := 0.0
	var k := maxi(1, n / 100)
	for i in k:
		worst += float(t[n - 1 - i])
	worst /= float(k)
	var pm := 0.0
	for v in phys:
		pm += float(v)
	pm /= maxf(1.0, float(phys.size()))
	var dm := 0.0
	for v in draws:
		dm += float(v)
	dm /= maxf(1.0, float(draws.size()))
	print("scenario=%s frames=%d avg_fps=%.1f mean_ms=%.2f p95_ms=%.2f p99_ms=%.2f low1_fps=%.1f physics_ms=%.3f draw_calls=%.0f nodes=%d static_mb=%.1f %s" % [
		label, t.size(), 1000.0 / maxf(0.001, mean), mean, float(t[int(n * 0.95)]) if t.size() > 0 else 0.0,
		float(t[mini(n - 1, int(n * 0.99))]) if t.size() > 0 else 0.0, 1000.0 / maxf(0.001, worst), pm, dm,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, extra])


func _place(mid: String, near: Vector3) -> String:
	var op := g.outpost
	for ring in 14:
		for k in 16:
			var c := near + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (0.8 * ring)
			if bool(op.validate_placement(mid, c, 0.0).ok):
				for item in op.module_def(mid).get("cost", {}):
					g.locker.add(String(item), int(op.module_def(mid).cost[item]))
				var r := op.place_module(mid, c, 0.0, g.bag, g.locker, "surface")
				if bool(r.ok):
					return String(r.id)
	return ""


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var lines_n := int(args[0]) if args.size() > 0 else 22
	var rounds := int(args[1]) if args.size() > 1 else 2
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene.save_path = "user://test_saves/benchmark_4o.json"
	root.add_child(scene)
	current_scene = scene
	for i in 6:
		await physics_frame
	scene.saver = SaveService.new(scene.save_path)
	g = scene.state
	scene.player.use_sim_input = true
	var adapter := RenderingServer.get_video_adapter_name()
	var headless := DisplayServer.get_name() == "headless"
	var soft := headless or adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("swiftshader") \
		or adapter.to_lower().contains("basic render") or adapter.to_lower().contains("software")
	print("=== Phase 4O benchmark (B: %d lines, D: %d rounds) ===" % [lines_n, rounds])
	print("display=%s adapter=%s renderer=%s kind=%s" % [DisplayServer.get_name(), adapter,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"NOT a GPU benchmark (headless/software renderer: CPU frame cost only)" if soft else "Real-GPU benchmark"])
	for sid in g.civ.cdb.settlements():
		g.civ.discover(String(sid))
	g.frontier.ensure_seed(40291)
	# Warm-up (not measured).
	await _go(Vector3(0.0, 0.45, 15.3))
	await _stay(2.0, [], [], [])

	# --- A: settlement, NPCs, wildlife, rain, HUD + Trade window.
	var times: Array = []
	var phys: Array = []
	var draws: Array = []
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	await _go(Vector3(44.0, 0.0, 19.0))
	await _stay(1.0, [], [], [])
	scene.settlement_ctl.open_dialogue("mira_sel")
	var tb: Button = scene.dialogue_ui.buttons.get("Opt_trade")
	if tb:
		tb.pressed.emit()
	await _stay(6.0, times, phys, draws)
	var sc: SettlementController = scene.settlement_ctl
	var npcs := sc.npc_nodes.size()
	var awake := 0
	for sid in sc.nodes:
		if sc.is_active(String(sid)):
			awake += 1
	var npc_us := _usec(func() -> void: sc.tick(1.0 / 60.0), 200)
	scene.dialogue_ui.close()
	_report("A_settlement", times, phys, draws, "npcs=%d settlements_awake=%d npc_tick_us=%.1f per_npc_us=%.2f wildlife=%d weather=%s trade_view=%s" % [
		npcs, awake, npc_us, npc_us / maxf(1.0, float(npcs)),
		int(scene.frontier_ctl.active_wildlife_count()) if scene.frontier_ctl else -1, g.planet.current_weather(), str(tb != null)])

	# --- B: 242-building factory.
	times = []
	phys = []
	draws = []
	var lines: Array = L.build(g, lines_n)
	for ln in lines:
		L.feed(g, ln, 12, 4)
	scene.industry_ctl.sync_all()
	await _go(Vector3(0.0, 0.45, 15.3))
	await _stay(1.0, [], [], [])
	await _stay(8.0, times, phys, draws)
	var ind_us := _usec(func() -> void: g.ind.tick_ms(100), 20)
	var mkt_us := _usec(func() -> void: g.market.tick_ms(100), 200)
	_report("B_factory", times, phys, draws, "buildings=%d industry_step_100ms_us=%.0f market_tick_us=%.1f drones=%d" % [
		g.outpost.structures.size(), ind_us, mkt_us, (g.ind.to_dict().get("drones", []) as Array).size()])

	# --- C: base raid in ASSAULT.
	times = []
	phys = []
	draws = []
	var base := Vector3(5.0, 0.0, 8.0)
	var pu := _place("power_unit", base + Vector3(2.4, 0.0, 0.0))
	if pu != "":
		g.outpost.structures[pu].power_ms = 170000
	var tsid := _place("defense_turret", base + Vector3(2.0, 0.0, 2.0))
	if tsid != "":
		g.defense.ammo[tsid] = 40
	scene.defense_ctl.sync_all()
	await _go(base)
	g.defense.raid.number = 2
	var started := g.defense.start_raid()
	g.defense.raid.ms = 1
	for i in 60:
		await physics_frame
		if g.defense.phase() == "APPROACH":
			g.defense.raid.ms = 1
	var C: CompanionController = scene.companion_ctl
	await _stay(8.0, times, phys, draws)
	var raid_us := _usec(func() -> void: scene.defense_ctl.tick(1.0 / 60.0), 100)
	_report("C_raid", times, phys, draws, "raid_started=%s phase=%s wave=%d raiders=%d turret=%s turret_shots=%d raid_tick_us=%.1f follower=%s" % [
		str(started), g.defense.phase(), int(g.defense.raid.wave), scene.defense_ctl.raiders.size(), str(tsid != ""),
		int(scene.defense_ctl.shots_fired), raid_us, str(C != null and C.actor != null)])
	g.defense.raid = DefenseState._idle_raid()
	scene.defense_ctl.apply_world()

	# --- D: surface -> dungeon -> underground -> surface.
	times = []
	phys = []
	draws = []
	var trips := 0
	for r in rounds:
		await _go(Vector3(40.0, 0.0, 27.2))
		await _stay(2.0, times, phys, draws)
		if scene.dungeon_ctl.enter("sanctuary_lost_roots"):
			trips += 1
		for i in 6:
			await physics_frame
		await _stay(3.0, times, phys, draws)
		scene.dungeon_ctl.leave()
		for i in 6:
			await physics_frame
		await _go(Vector3(40.0, 0.0, 1.0))
		var cave_ok: bool = scene.cave_ctl.enter_cave() if scene.cave_ctl else false
		for i in 6:
			await physics_frame
		await _stay(3.0, times, phys, draws)
		if cave_ok:
			scene.cave_ctl.exit_cave()
		for i in 6:
			await physics_frame
		await _go(Vector3(0.0, 0.45, 15.3))
		await _stay(2.0, times, phys, draws)
	_report("D_travel", times, phys, draws, "rounds=%d dungeon_trips=%d" % [rounds, trips])
	scene.saver.delete_save()
	quit(0)
