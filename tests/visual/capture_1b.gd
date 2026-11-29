extends SceneTree
## Phase 1B renderer screenshots (needs a display, e.g. Xvfb):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_1b.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_1b. Uses a throwaway save.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_1b")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_1b.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	await _frames(12)
	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true
	p.sim_aim_point = p.global_position + Vector3(0, 0.9, -3)
	await _settle()
	await _shot("1b_01_spawn_in_ship_roof_hidden")

	await _teleport(Vector3(0, 0, 9.5), Vector3(0, 0.9, 5))
	await _shot("1b_02_landing_roof_shown")

	await _teleport(Vector3(0, 0, 5.2), Vector3(-6, 0.9, 2))
	await _shot("1b_03_fork")

	# Follow: Lumen at the gate.
	scene.state.assign_role("follow", true)
	scene.pet.set_status("following", true)
	await _teleport(Vector3(-6.5, 0, 1.6), Vector3(-6.5, 0.9, -3))
	scene.pet.global_position = p.global_position + Vector3(0.6, 0.9, 0.8)
	await _frames(20)
	await _shot("1b_04_shortcut_follow_gate")

	await _teleport(Vector3(17.6, 0, 3.6), Vector3(17.6, 0.3, 0.5))
	scene.state.flashlight_charge = 30.0
	scene.state.set_flashlight(true)
	p.set_flashlight(true)
	await _frames(10)
	await _shot("1b_05_detour_thorns_lit")

	await _teleport(Vector3(0, 0, -8.6), Vector3(0, 0.9, -10.5))
	await _shot("1b_06_violet_clearing")

	scene.state.assign_role("work", true)
	scene.pet.set_status("working", true)
	await _teleport(Vector3(-1.6, 0.45, 15.0), Vector3(-2.3, 0.9, 13.6))
	await _frames(20)
	await _shot("1b_07_station_work")
	print("CAPTURES: " + out_dir)
	quit(0)


func _teleport(pos: Vector3, aim: Vector3) -> void:
	scene.player.reset_to(pos)
	scene.player.sim_aim_point = aim
	await _settle()


func _settle() -> void:
	await _frames(4)
	scene.camera_rig.snap_to_target()
	await _frames(10)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("saved " + n)
