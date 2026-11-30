extends SceneTree
## Phase 4A rover screenshots in the main scene (needs a display):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_rover.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_rover. Uses a throwaway save.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_rover")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_rover.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 12:
		await physics_frame
	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true
	await _at(Vector3(-8.9, 0.0, 2.0), Vector3(-5.0, 0.0, 5.0))
	await _shot("rover_01_bay_from_ramp_bottom_offline")
	var st := scene.state
	for id in st.survey.part_ids():
		st.survey.gather_part(id, st.bag)
	st.survey.repair(st.bag)
	st.bag.add("battery", 2)
	st.rover.repair(st.bag, true)
	scene.rover_ctl.apply_world()
	await _at(Vector3(-4.6, 0.0, 7.5), Vector3(-3.0, 0.0, 7.2))
	await _shot("rover_02_repaired_seat_prompt")
	scene.rover_ctl.board()
	await _drive_to(Vector3(16.0, 0, 5.0))
	await _shot("rover_03_driving_fork_band")
	await _drive_to(Vector3(27.5, 0, 5.0))
	await _shot("rover_04_quarry_road_seam")
	await _drive_to(Vector3(30.5, 0, 6.6))
	scene.rover_ctl.sim_handbrake = true
	for i in 60:
		await physics_frame
	scene.rover_ctl.sim_handbrake = false
	scene.rover_ctl.try_exit()
	await _shot("rover_05_quarry_pit_parked")
	scene.free()
	quit(0)


func _drive_to(target: Vector3) -> void:
	var b := scene.rover_ctl.body
	for i in 900:
		var d := target - b.global_position
		if Vector2(d.x, d.z).length() < 1.0:
			break
		var diff := wrapf(atan2(d.x, d.z) - b.rotation.y, -PI, PI)
		scene.player.sim_move = Vector2(-clampf(diff * 2.5, -1, 1), -0.7)
		await physics_frame
	scene.player.sim_move = Vector2.ZERO
	for i in 10:
		await physics_frame


func _at(pos: Vector3, aim: Vector3) -> void:
	scene.player.reset_to(pos + Vector3(0, 0.05, 0))
	scene.player.sim_aim_point = aim
	scene.camera_rig.snap_to_target()
	for i in 20:
		await physics_frame


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("captured ", name)
