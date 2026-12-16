extends SceneTree
## Phase 4V-II real-input audit (real scene, real physics frames, Input actions; no click orders, no teleports
## except the placements between probes).
##   M-A Dash in 8 directions on verified open ground: distance, height, no launch.
##   M-B Walk and Dash into a solid wall (ruin pocket) from 3 angles: the explorer never crosses the wall.
##   M-C Dash across the z = -3 chunk seam (start points on both sides of the seam), north and south.
##   M-D Focus loss with a held movement key: the explorer stops and stays stopped until the key is pressed again.
##   M-E Modal UI open: Shoot does not fire; after closing it fires again.
## Tests write only under user://test_saves/.

const SAVE_PATH := "user://test_saves/audit_4v2_qa.json"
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


func _initialize() -> void:
	_run()


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _place(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await _step(2)
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(8)


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "dash", "shoot"]:
		Input.action_release(a)


## Hold the given actions for `frames` physics frames, pressing Dash at `dash_at`. Returns the track.
func _drive(actions: Array, frames: int, dash_at := -1, stop_when := Callable()) -> Dictionary:
	var start := scene.player.global_position
	var min_y := start.y
	var max_y := start.y
	var max_step := 0.0
	var last := start
	for a in actions:
		Input.action_press(a)
	for f in frames:
		if f == dash_at:
			Input.action_press("dash")
		# One iteration per physics tick: also awaiting process_frame let a slow render frame run extra ticks unobserved,
		# so `frames` held keys walked or dashed a wall-clock-dependent distance (a 14-frame dash read 3.0..5.2 m).
		await physics_frame
		if f == dash_at:
			Input.action_release("dash")
		var p := scene.player.global_position
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
		max_step = maxf(max_step, Vector2(p.x - last.x, p.z - last.z).length())
		last = p
		if stop_when.is_valid() and bool(stop_when.call(p)):
			break
	_release_all()
	await _step(3)
	return {"start": start, "end": scene.player.global_position, "min_y": min_y, "max_y": max_y, "max_step": max_step}


func _clear_ring(p: Vector3, r: float) -> bool:
	var space := scene.get_world_3d().direct_space_state
	for i in 16:
		var a := TAU * float(i) / 16.0
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(cos(a) * r, 0.5, sin(a) * r), 1)
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _run() -> void:
	print("=== STARLiT Phase 4V-II real-input audit ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"
	scene.state.frontier.ensure_seed(40291)
	await _m_a()
	await _m_b()
	await _m_c()
	await _m_d()
	await _m_e()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _m_a() -> void:
	print("-- M-A dash in 8 directions")
	var spot := Vector3.INF
	for gx in range(-30, 66, 4):
		for gz in range(-14, 31, 4):
			if spot != Vector3.INF:
				break
			var cand := Vector3(float(gx), 0.0, float(gz))
			await _place(cand)
			if _clear_ring(cand, 4.0):
				spot = cand
	check(spot != Vector3.INF, "an open 4 m ring exists for the dash probe (%s)" % str(spot))
	if spot == Vector3.INF:
		return
	var dirs := {
		"E": ["move_right"], "W": ["move_left"], "N": ["move_up"], "S": ["move_down"],
		"NE": ["move_up", "move_right"], "NW": ["move_up", "move_left"],
		"SE": ["move_down", "move_right"], "SW": ["move_down", "move_left"]}
	for name in dirs:
		await _place(spot)
		await _step(50)
		var r := await _drive(dirs[name], 14, 3)
		var d := Vector2(r.end.x - r.start.x, r.end.z - r.start.z).length()
		# 4 frames of walking (4.5 m/s) + 0.18 s of dash at 17 m/s is about 3.3 m in 14 frames; accept a wide band
		check(d > 1.8 and d < 5.0 and r.min_y > -0.2 and r.max_y < 0.9,
			"[%s] Dash moves %.2f m, no launch, no fall (y %.2f..%.2f)" % [name, d, r.min_y, r.max_y])


func _m_b() -> void:
	print("-- M-B walk and Dash into a solid wall")
	var wall := {}
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := scene.state.exp4t.feature_at(cx, cz)
			if wall.is_empty() and not f.is_empty() and String(f.variant) == "ruin_pocket":
				for el in f.elements:
					if String(el.get("name", "")) == "RuinWallN":
						wall = {"pos": el.pos, "size": el.size}
	check(not wall.is_empty(), "a ruin pocket north wall exists near the gate on seed 40291")
	if wall.is_empty():
		return
	var wp: Vector3 = wall.pos
	var ws: Vector3 = wall.size
	# The wall's own footprint, shrunk by 5 cm: the explorer's centre must never be inside it. (Walking round the
	# end of the wall is allowed; crossing its centre line is not a test of tunnelling.)
	var body := Rect2(wp.x - ws.x * 0.5 + 0.05, wp.z - ws.z * 0.5 + 0.05, ws.x - 0.1, ws.z - 0.1)
	var tries := {"straight": ["move_down"], "down-left": ["move_down", "move_left"], "down-right": ["move_down", "move_right"]}
	for name in tries:
		await _place(Vector3(wp.x, 0.0, wp.z - ws.z * 0.5 - 1.4))
		var inside := false
		var r := await _drive(tries[name], 80, 6, func(p: Vector3) -> bool:
			if body.has_point(Vector2(p.x, p.z)):
				inside = true
			return inside)
		check(not inside and r.min_y > -0.3,
			"[%s] Walk + Dash into the wall never enters its footprint (end %.2f, %.2f; wall z %.2f)" % [name, r.end.x, r.end.z, wp.z])


func _m_c() -> void:
	print("-- M-C Dash across the z = -3 seam")
	for z0 in [0.5, -0.5, -1.5, -2.5]:
		await _place(Vector3(40.0, 0.0, z0))
		await _step(40)
		var n := await _drive(["move_up"], 200, 4, func(p: Vector3) -> bool: return p.z < -7.0)
		check(n.end.z < -4.0 and n.min_y > -0.3, "north from z %.1f with Dash: end z %.2f, min y %.2f" % [z0, n.end.z, n.min_y])
		await _step(40)
		var s := await _drive(["move_down"], 200, 4, func(p: Vector3) -> bool: return p.z > 1.0)
		check(s.end.z > -1.5 and s.min_y > -0.3, "and back south with Dash: end z %.2f, min y %.2f" % [s.end.z, s.min_y])


func _m_d() -> void:
	print("-- M-D focus loss with a held key")
	await _place(Vector3(34.5, 0.0, 5.0))
	Input.action_press("move_right")
	await _step(15)
	var moving := scene.player.global_position
	await _step(10)
	check(scene.player.global_position.distance_to(moving) > 0.3, "the explorer walks while the key is held")
	scene.player._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _step(4)
	var at_loss := scene.player.global_position
	await _step(30)
	var drift := scene.player.global_position.distance_to(at_loss)
	check(drift < 0.15, "after focus loss the held key no longer moves the explorer (drift %.2f m)" % drift)
	Input.action_release("move_right")
	await _step(4)
	var before := scene.player.global_position
	Input.action_press("move_right")
	await _step(20)
	var after := scene.player.global_position
	_release_all()
	check(after.distance_to(before) > 0.4, "a fresh key press moves it again (%.2f m)" % after.distance_to(before))


func _m_e() -> void:
	print("-- M-E modal UI blocks Shoot")
	await _place(Vector3(34.5, 0.0, 5.0))
	scene.player.ui_modal_open = true
	Input.action_press("shoot")
	var fired_while_open := false
	for i in 30:
		await physics_frame
		await process_frame
		if not scene.player.fire_cooldown.is_ready():
			fired_while_open = true
	Input.action_release("shoot")
	check(not fired_while_open, "Shoot does nothing while a modal window is open")
	scene.player.ui_modal_open = false
	await _step(4)
	var fired_after := false
	Input.action_press("shoot")
	for i in 10:
		await physics_frame
		await process_frame
		if not scene.player.fire_cooldown.is_ready():
			fired_after = true
	Input.action_release("shoot")
	check(fired_after, "after closing the window Shoot fires again")
