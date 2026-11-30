extends SceneTree
## Phase 4B drone screenshots in the main scene (needs a display):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_drone.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_drone. Throwaway save.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_drone")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_drone.json"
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
	var st := scene.state
	for id in st.survey.part_ids():
		st.survey.gather_part(id, st.bag)
	st.survey.repair(st.bag)
	st.survey.note_shortcut()
	st.survey.arrive_at_ship()
	st.bag.add("battery", 2)
	st.rover.repair(st.bag, true)
	await _at(Vector3(-0.4, 0.0, 7.4), Vector3(-0.4, 0.0, 6.3))
	await _shot("drone_01_cradle_offline")
	st.bag.add("battery", 2)
	st.drone.unlock(st.bag, true)
	await _at(Vector3(-1.0, 0.0, 5.0), Vector3(3.0, 0.0, 5.0))
	await _shot("drone_02_ready_g_hint")
	scene.drone_ctl.launch()
	await _fly(Vector3(26.0, 0, 5.0))
	await _shot("drone_03_flying_over_quarry_road")
	await _fly(Vector3(34.0, 0, 0.5))
	await _fly(Vector3(32.0, 0, -5.5))
	await _shot("drone_04_in_scan_range")
	scene.drone_ctl.scan()
	for i in 10:
		await physics_frame
	await _shot("drone_05_pinned")
	scene.drone_ctl.recall()
	for i in 600:
		await physics_frame
		if not scene.drone_ctl.flying():
			break
	await _at(Vector3(-1.0, 0.0, 5.0), Vector3(3.0, 0.0, 5.0))
	await _shot("drone_06_pin_hud_at_bay")
	scene.free()
	quit(0)


func _fly(target: Vector3) -> void:
	var b := scene.drone_ctl.body
	for i in 900:
		var d := Vector2(target.x - b.global_position.x, target.z - b.global_position.z)
		if d.length() < 0.8:
			break
		scene.player.sim_move = d.normalized()
		await physics_frame
	scene.player.sim_move = Vector2.ZERO
	for i in 30:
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
