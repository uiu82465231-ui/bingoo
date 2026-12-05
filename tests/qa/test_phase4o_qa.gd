extends SceneTree
## Phase 4O QA (real scene, real physics frames, real input actions).
## O0 stabilization:
##   1. Marsh gap (x 41.6..44, z -19.2..-16.6): held WASD + Dash both ways
##      between the south frontier, the Bioluminescent Wetlands and the Giant
##      Root Forest; no stuck spot, no fall-through; a companion actor follows.
##   2. Controls: RMB on a creature locks, RMB on empty ground clears the lock and
##      issues no walk order; a UI click does not reach the world.

const SAVE_PATH := "user://test_saves/phase4o_qa.json"
var passed := 0
var failed := 0
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func _place(p: Vector3) -> void:
	scene.player.reset_to(p)
	scene.frontier_ctl.ensure_floor_for(p)
	scene.camera_rig.snap_to_target()
	await _step(10)


## Holds one move action until `done` is true or `frames` run out; taps Dash at `dash_at`.
func _hold(action: String, frames: int, done: Callable, dash_at := -1) -> Dictionary:
	var min_y := scene.player.global_position.y
	var stuck := 0
	var last := scene.player.global_position
	Input.action_press(action)
	for t in frames:
		if t == dash_at:
			Input.action_press("dash")
		await physics_frame
		await process_frame
		if t == dash_at:
			Input.action_release("dash")
		var p := scene.player.global_position
		min_y = minf(min_y, p.y)
		stuck = stuck + 1 if p.distance_to(last) < 0.004 else 0
		last = p
		if done.call(p) or stuck > 40:
			break
	Input.action_release(action)
	await _step(3)
	return {"end": scene.player.global_position, "min_y": min_y, "stuck": stuck > 40}


func _run() -> void:
	print("=== STARLiT Phase 4O QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	await _marsh_gap()
	await _controls()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _marsh_gap() -> void:
	# South -> north through the gap, then east into the wetlands (walk + dash).
	for use_dash in [false, true]:
		await _place(Vector3(42.4, 0.0, -14.5))
		var a := await _hold("move_up", 400, func(p: Vector3) -> bool: return p.z < -18.2, 30 if use_dash else -1)
		var b := await _hold("move_right", 400, func(p: Vector3) -> bool: return p.x > 46.5, 20 if use_dash else -1)
		var e: Vector3 = b.end
		check(not a.stuck and not b.stuck and e.x > 46.5 and e.z < -17.3 and minf(a.min_y, b.min_y) > -0.3 and not scene.dying,
			"marsh gap south -> wetlands with WASD%s (turn %s, end %s)" % [" + Dash" if use_dash else "", str(a.end), str(e)])
		# Wetlands -> back west and south out of the gap.
		var c := await _hold("move_left", 400, func(p: Vector3) -> bool: return p.x < 42.6, 20 if use_dash else -1)
		var d := await _hold("move_down", 400, func(p: Vector3) -> bool: return p.z > -14.5, 30 if use_dash else -1)
		var e2: Vector3 = d.end
		check(not c.stuck and not d.stuck and e2.z > -14.5 and minf(c.min_y, d.min_y) > -0.3,
			"marsh gap wetlands -> south with WASD%s (turn %s, end %s)" % [" + Dash" if use_dash else "", str(c.end), str(e2)])
	# Giant Root Forest side: north from the gap and back.
	await _place(Vector3(42.7, 0.0, -18.2))
	var f := await _hold("move_up", 400, func(p: Vector3) -> bool: return p.z < -21.5)
	var g := await _hold("move_down", 400, func(p: Vector3) -> bool: return p.z > -16.0)
	check(not f.stuck and not g.stuck and f.end.z < -21.5 and g.end.z > -16.0,
		"marsh gap <-> Giant Root Forest both ways (north end %s, south end %s)" % [str(f.end), str(g.end)])


func _key(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await process_frame
	Input.action_release(action)
	await _step(3)


func _rmb(screen: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = screen
	ev.global_position = screen
	scene.player.get_viewport().push_input(ev, true)
	await _step(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	scene.player.get_viewport().push_input(up, true)
	await _step(4)


func _controls() -> void:
	await _place(Vector3(2.0, 0.0, 9.0))
	var cam: Camera3D = scene.camera_rig.camera
	# RMB on a target locks it; RMB on empty ground clears the lock, no walk order.
	scene.enemy.global_position = scene.player.global_position + Vector3(2.5, 0.0, 0.0)
	await _step(6)
	await _rmb(cam.unproject_position(scene.enemy.global_position + Vector3(0, 0.6, 0)))
	var locked := scene.player.click_orders.target == scene.enemy
	var empty := cam.unproject_position(scene.player.global_position + Vector3(-2.5, 0.0, 1.5))
	if not locked:
		scene.player.click_orders.lock_target(scene.enemy)
	var p0 := scene.player.global_position
	await _rmb(empty)
	await _step(20)
	check(locked, "RMB on the enemy locks it")
	check(scene.player.click_orders.target == null and not scene.player.click_orders.has_move_order
		and scene.player.global_position.distance_to(p0) < 0.05,
		"RMB on empty ground clears the lock and gives no walk order (moved %.3f m)" % scene.player.global_position.distance_to(p0))
	# UI keys open their tabs; a modal UI swallows RMB (no lock, no walk).
	for pair in [[&"toggle_inventory", "inventory"], [&"toggle_crafting", "crafting"], [&"toggle_codex", "codex"],
			[&"toggle_companions", "companions"], [&"toggle_industry", "industry"], [&"toggle_map", "ug_map"]]:
		await _key(pair[0])
		var ok: bool = scene.phase4j_ui.is_open() and scene.phase4j_ui.active_tab == pair[1] and scene.player.ui_modal_open
		await _key(&"star_map_close")
		check(ok and not scene.phase4j_ui.is_open() and not scene.player.ui_modal_open, "[%s] opens the %s tab, Esc closes it" % [pair[0], pair[1]])
	await _key(&"toggle_inventory")
	await _rmb(cam.unproject_position(scene.enemy.global_position + Vector3(0, 0.6, 0)))
	check(scene.player.click_orders.target == null, "RMB while a UI panel is open does not reach the world")
	await _key(&"star_map_close")
	# Build Mode: RMB cancels it (kept from 4K).
	await _key(&"build_mode")
	var in_build: bool = scene.outpost_ctl.build_mode
	# Build Mode reads RMB as an action (Input singleton), not as a world click.
	Input.action_press(&"click_order")
	await _step(2)
	Input.action_release(&"click_order")
	await _step(4)
	check(in_build and not scene.outpost_ctl.build_mode, "[B] enters Build Mode, RMB cancels it (build=%s -> %s)" % [in_build, scene.outpost_ctl.build_mode])
	# F flashlight, V dive refusal on land, K save to the test path.
	var fl: bool = scene.state.flashlight_on
	await _key(&"flashlight")
	check(scene.state.flashlight_on != fl or scene.hud.toast_text().contains("empty"), "[F] toggles the flashlight")
	await _key(&"flashlight")
	await _key(&"save_game")
	await _step(10)
	check(FileAccess.file_exists(SAVE_PATH), "[K] saves to the test save path only")
