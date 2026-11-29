extends SceneTree
## Phase 3 first-planet traverse screenshots (needs a display, e.g. Xvfb):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_phase3.gd
## Output: STARLIT_CAPTURE_DIR or user://captures_phase3. Uses a throwaway save.

const SCENE := "res://experiments/phase_3_first_planet/first_planet_traverse.tscn"

var out_dir := ""
var lab


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_phase3")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	lab = (load(SCENE) as PackedScene).instantiate()
	lab.save_path = "user://test_saves/capture_phase3.json"
	root.add_child(lab)
	lab.set_physics_process(false)
	await _go(3.0, 4.2)
	lab.interact()
	await _shot("p3_01_west_bank_fruit")
	await _go(12.0, 3.0)
	await _shot("p3_02_swimming_on_chunk_seam")
	await _go(17.3, 3.0)
	lab.interact()
	await _go(20.0, -10.95)
	lab.interact()
	for i in 45:
		await physics_frame
		lab.step_player(Vector2.ZERO, 1.0 / 60.0)
	await _shot("p3_03_climbing_across_seam")
	while lab.climbing:
		await physics_frame
		lab.step_player(Vector2.ZERO, 1.0 / 60.0)
	await _go(20.0, -15.0)
	lab.craft_at_camp()
	await _shot("p3_04_lookout_camp_ration")
	lab.free()
	quit(0)


func _go(x: float, z: float) -> void:
	for i in 900:
		var p: Vector3 = lab.player.global_position
		var d := Vector2(x - p.x, z - p.z)
		if d.length() < 0.25:
			break
		await physics_frame
		lab.step_player(d.normalized(), 1.0 / 60.0)
	for i in 4:
		await physics_frame
		lab.step_player(Vector2.ZERO, 1.0 / 60.0)


func _shot(name: String) -> void:
	lab._update_hud()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("captured ", name)
