extends SceneTree
## Lookout survey route screenshots in the main scene (needs a display):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_survey.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_survey. Uses a throwaway save.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_survey")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_survey.json"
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
	await _at(Vector3(-18.2, 2.4, 6.4), Vector3(-18.2, 2.4, 2.0))
	await _shot("survey_01_entrance_from_lookout")
	await _at(Vector3(-17.6, 2.4, -7.6), Vector3(-17.6, 2.4, -9.0))
	await _shot("survey_02_station_offline")
	var sv := scene.state.survey
	sv.started = true
	for id in sv.part_ids():
		sv.parts[id] = true
	sv.repaired = true
	scene.survey_route.apply_world()
	await _at(Vector3(-17.6, 2.4, -7.6), Vector3(-17.6, 2.4, -9.0))
	await _shot("survey_03_station_online")
	await _at(Vector3(-17.4, 2.4, 2.0), Vector3(-12.0, 1.0, 2.0))
	await _shot("survey_04_return_ramp_open")
	await _at(Vector3(-8.6, 0.0, 2.0), Vector3(-12.0, 1.0, 2.0))
	await _shot("survey_05_ramp_bottom")
	scene.free()
	quit(0)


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
