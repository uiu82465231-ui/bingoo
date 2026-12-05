extends SceneTree
## Phase 4O memory loop: Surface (ship) -> Frontier -> Wetlands -> Underground -> Surface,
## repeated N times on one scene. Reports nodes, orphan nodes, objects, resources and
## static RAM after a warm-up loop and after every loop, then the growth.
##   godot --headless --path . -s res://tools/qa/memory_loop_4o.gd -- 10 [extra_points.json]
## Exit 1 when orphan nodes grow or nodes grow by more than `node_budget` across the run.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/memory_loop_4o.json"

var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _go(p: Vector3, frames := 90) -> void:
	scene.player.reset_to(p)
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(p)
	scene.camera_rig.snap_to_target()
	await _frames(frames)


func _sample() -> Dictionary:
	return {
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	}


func _loop() -> bool:
	await _go(Vector3(0.0, 0.45, 15.3))          # Surface: aboard the ship
	await _go(Vector3(40.0, 0.0, 1.0))           # Frontier
	await _go(Vector3(46.2, 0.0, -21.8))         # Bioluminescent Wetlands
	var cave_ok: bool = scene.cave_ctl.enter_cave() if scene.cave_ctl else false
	await _frames(90)                            # Underground L-1
	if cave_ok:
		scene.cave_ctl.exit_cave()
	await _frames(10)
	await _go(Vector3(0.0, 0.0, 9.0))            # Surface again
	return cave_ok


func _run() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var loops := int(args[0]) if args.size() > 0 else 10
	var node_budget := int(args[1]) if args.size() > 1 else 40
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	scene.save_path = SAVE
	root.add_child(scene)
	current_scene = scene
	await _frames(8)
	scene.player.use_sim_input = true
	print("=== Phase 4O memory loop (%d loops, display=%s) ===" % [loops, DisplayServer.get_name()])
	var cave_ok := await _loop()
	var base := _sample()
	print("warmup nodes=%d orphans=%d objects=%d resources=%d static_mb=%.1f cave=%s" % [base.nodes, base.orphans, base.objects, base.resources, base.static_mb, str(cave_ok)])
	var last := base
	for i in loops:
		cave_ok = await _loop()
		last = _sample()
		print("loop=%d nodes=%d orphans=%d objects=%d resources=%d static_mb=%.1f cave=%s" % [i + 1, last.nodes, last.orphans, last.objects, last.resources, last.static_mb, str(cave_ok)])
	var dn: int = last.nodes - base.nodes
	var dorph: int = last.orphans - base.orphans
	print("growth nodes=%+d orphans=%+d objects=%+d resources=%+d static_mb=%+.1f" % [dn, dorph, last.objects - base.objects, last.resources - base.resources, last.static_mb - base.static_mb])
	var ok := dorph <= 0 and dn <= node_budget
	print("MEMORY LOOP %s" % ("PASS" if ok else "FAIL"))
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0 if ok else 1)
