extends SceneTree
## Painted-forest art pass: fixed before/after shots in the main scene
## (needs a display):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_painted.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_painted. Prefix with
## STARLIT_CAPTURE_TAG (e.g. "before"/"after"). Uses a throwaway save.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var tag := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_painted")
	tag = OS.get_environment("STARLIT_CAPTURE_TAG")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_painted.json"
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
	# Same spots and aim for every run, so shots line up before/after.
	# Flashlight off unless the name says "_lamp" (the scene mirrors state).
	scene.state.flashlight_on = false
	p.set_flashlight(false)
	await _at(Vector3(-10.4, 0, 8.6), Vector3(-12.5, 0, 8.6))
	await _shot("01_river_east_bank")
	scene.state.flashlight_on = true
	p.set_flashlight(true)
	await _at(Vector3(-10.4, 0, 8.6), Vector3(-12.5, 0, 8.6))
	await _shot("01b_river_east_bank_lamp")
	scene.state.flashlight_on = false
	p.set_flashlight(false)
	await _at(Vector3(-12.2, 0, 9.0), Vector3(-14, 0, 9.0))
	await _shot("02_river_swimming")
	await _at(Vector3(-15.4, 0, 6.3), Vector3(-16.4, 0, 6.3))
	await _shot("03_lookout_ladder_foot")
	await _at(Vector3(-18.0, 2.4, 6.6), Vector3(-18.7, 2.4, 5.7))
	await _shot("04_lookout_camp")
	await _at(Vector3(0.0, 0.0, 12.2), Vector3(0.0, 0.0, 9.0))
	await _shot("05_landing_pad")
	await _at(Vector3(-4.6, 0.0, 9.0), Vector3(-3.0, 0.0, 7.2))
	await _shot("06_rover_bay")
	await _at(Vector3(-8.9, 0.0, 2.0), Vector3(-5.0, 0.0, 5.0))
	await _shot("07_return_ramp_bottom")
	await _at(Vector3(-4.2, 0.0, 8.6), Vector3(-5.6, 0.0, 8.6))
	await _shot("08_cyan_ore_landing")
	await _at(Vector3(14.0, 0.0, 8.2), Vector3(14.0, 0.0, 10.0))
	await _shot("09_alien_camp")
	await _at(Vector3(-8.6, 0.0, -8.6), Vector3(-11.5, 0.0, -9.6))
	await _shot("10_brood_nest")
	await _at(Vector3(0.0, 0.0, -8.4), Vector3(0.0, 0.0, -10.4))
	await _shot("11_violet_clearing")
	await _at(Vector3(0.0, 0.45, 15.3), Vector3(0.0, 0.45, 14.0))
	await _shot("12_ship_interior")
	if scene.phase2b.travel_to("spore_moon"):
		for i in 60:
			await physics_frame
		await _at(Vector3(0.0, 0.0, 9.0), Vector3(-2.0, 0.0, 6.0))
		await _shot("13_spore_moon")
		await _at(Vector3(-6.0, 0.0, -1.0), Vector3(-7.5, 0.0, -2.1))
		await _shot("14_spore_moon_ore")
	else:
		print("spore moon travel refused: ", scene.hud.toast_text())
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
	var file := ("%s_%s" % [tag, name]) if not tag.is_empty() else name
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, file])
	print("captured ", file)
