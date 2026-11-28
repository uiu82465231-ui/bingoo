extends SceneTree
## Renders reference screenshots of the greybox with the real renderer.
## Needs a display (not --headless), e.g. on Linux CI:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture.gd
## Output: user://captures/*.png (path printed at the end), or STARLIT_CAPTURE_DIR.

const MAIN_SCENE := "res://scenes/prototype/greybox_1a.tscn"

var out_dir := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(out_dir)
	InputSetup.ensure_actions()
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate() as Greybox1A
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(10)
	# 0. Boot frame exactly as the game starts (no input, AI running).
	await _shot("00_boot")
	var player := scene.player
	player.use_sim_input = true
	player.use_sim_aim = true
	scene.set_enemy_ai(false)
	var cam := scene.camera_rig.camera

	# 1. Overview: spawn, real mouse aim (camera ray) at the ramp foot.
	scene.set_fixture("upper")
	player.use_sim_aim = false
	await _settle(scene)
	Input.warp_mouse(cam.unproject_position(Vector3(1, 0, 1.5)))
	await _frames(4)
	await _shot("01_overview_spawn_mouse_aim")

	# 2. Lower floor -> upper floor shot with muzzle flash and impact.
	player.reset_to(Vector3(3, 0, 5))
	await _settle(scene)
	Input.warp_mouse(cam.unproject_position(scene.enemy.global_position + Vector3(0, 0.6, 0)))
	await _frames(4)
	# Slow time so 40-115 ms FX frames survive a software-rendered frame.
	Engine.time_scale = 0.05
	player.fire_at(player.aim_point, true)
	await _frames(2)
	await _shot("02_shoot_upper_from_lower")
	Engine.time_scale = 1.0
	player.use_sim_aim = true

	# 3. Behind-wall fixture: blocked shot, reticle over the bug.
	scene.set_fixture("behind_wall")
	scene.set_enemy_ai(false)
	player.reset_to(Vector3(-5, 0, 2.5))
	var bug := scene.enemy.global_position + Vector3(0, 0.9, 0)
	player.sim_aim_point = bug
	await _settle(scene)
	Input.warp_mouse(cam.unproject_position(bug))
	Engine.time_scale = 0.05
	player.fire_at(bug, true)
	await _frames(2)
	await _shot("03_blocked_by_wall")
	Engine.time_scale = 1.0

	# 4/5. Dark zone, flashlight on and off.
	scene.set_fixture("upper")
	player.reset_to(Vector3(8, 0, 4))
	player.use_sim_aim = false
	await _settle(scene)
	Input.warp_mouse(cam.unproject_position(Vector3(9.5, 0, -1.5)))
	await _frames(4)
	await _shot("04_dark_zone_flashlight_on")
	player.set_flashlight(false)
	await _frames(3)
	await _shot("05_dark_zone_flashlight_off")
	player.set_flashlight(true)
	player.use_sim_aim = true

	# 6. Close-up on the ramp: feet pivot on a slope, sprite scale vs 2.2 m wall.
	player.reset_to(Vector3(1, 1, -1))
	player.sim_aim_point = Vector3(-5, 0.9, -1)
	scene.camera_rig.ortho_size = 6.0
	scene.camera_rig.apply_projection()
	await _settle(scene)
	await _shot("06_closeup_ramp")

	# 7. Close-up: walk frame + dash streak.
	player.reset_to(Vector3(-6, 0, 3))
	player.sim_aim_point = Vector3(0, 0.9, 3)
	await _settle(scene)
	player.sim_move = Vector2(1, 0)
	Engine.time_scale = 0.1
	player.request_dash()
	await _frames(3)
	await _shot("07_closeup_dash")
	Engine.time_scale = 1.0
	player.sim_move = Vector2.ZERO

	print("CAPTURES: " + out_dir)
	quit(0)


func _settle(scene: Greybox1A) -> void:
	await _frames(3)
	scene.camera_rig.snap_to_target()
	await _frames(12)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved " + path)
