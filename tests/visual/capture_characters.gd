extends SceneTree
## Character art check in the main scene with the real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_characters.gd
## Loads a copy of tests/fixtures/saves/save_v3_lookout_presurvey.json (an
## Emberling follows), sets Lumen to Follow, then films the three characters
## near the ship exit and in the River Glade: idle, run (frame strip), shoot,
## dash, swim, climb, flashlight off/on. STARLIT_CHAR_PLACEHOLDER=1 shows the
## old art (CharacterArt.force_placeholder) for before/after shots.
## Output: STARLIT_CAPTURE_DIR (default user://captures_chars), prefix
## STARLIT_CAPTURE_TAG. Throwaway save under user://test_saves/.

const SCENE := "res://scenes/world/forest_landing.tscn"
const FIXTURE := "res://tests/fixtures/saves/save_v3_lookout_presurvey.json"
const SAVE := "user://test_saves/capture_chars.json"

var out_dir := ""
var tag := ""
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://captures_chars")
	tag = OS.get_environment("STARLIT_CAPTURE_TAG")
	CharacterArt.force_placeholder = OS.get_environment("STARLIT_CHAR_PLACEHOLDER") == "1"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURE), ProjectSettings.globalize_path(SAVE))
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = true
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await physics_frame
	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status("following", true)
	_lamp(false)
	print("ember: ", scene.state.p2.ember_status(), " pet: ", scene.state.pet_status)
	# Ship exit: idle trio, then a run strip heading west toward the bay.
	await _at(Vector3(-0.5, 0, 10.6), Vector3(2.0, 0, 10.6))
	await _wait(60)
	await _shot("c01_ship_exit_idle")
	await _strip("c02_ship_exit_run", Vector2(-1, 0), 6, 5)
	# River Glade east bank: run strip toward the river, shoot, dash.
	await _at(Vector3(-8.6, 0, 8.6), Vector3(-12.0, 0, 8.6))
	await _wait(60)
	await _shot("c03_glade_idle")
	await _strip("c04_glade_run", Vector2(-1, 0), 6, 4)
	p.sim_aim_point = p.global_position + Vector3(-4, 0, 0)
	p.fire_at(p.sim_aim_point, true)
	await _wait(2)
	await _shot("c05_glade_shoot")
	await _wait(30)
	p.sim_move = Vector2(1, 0)
	p.request_dash()
	await _wait(3)
	await _shot("c06_glade_dash")
	p.sim_move = Vector2.ZERO
	await _wait(40)
	# Swim and climb.
	await _at(Vector3(-12.2, 0, 9.0), Vector3(-14.0, 0, 9.0))
	await _strip("c07_swim", Vector2(-1, 0), 6, 4)
	await _at(Vector3(-15.85, 0, 6.3), Vector3(-16.4, 0, 6.3))
	scene.interact()
	await _wait(45)
	await _shot("c08_climb")
	while p.traverse == "climb":
		await physics_frame
	await _wait(60)
	await _shot("c09_lookout_deck_trio")
	# Flashlight off / on on the bank.
	await _at(Vector3(-10.2, 0, 10.2), Vector3(-12.5, 0, 10.2))
	await _wait(60)
	await _shot("c10_bank_lamp_off")
	_lamp(true)
	await _wait(10)
	await _shot("c11_bank_lamp_on")
	scene.free()
	quit(0)


func _lamp(on: bool) -> void:
	scene.state.flashlight_on = on
	scene.player.set_flashlight(on)


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _at(pos: Vector3, aim: Vector3) -> void:
	scene.player.reset_to(pos + Vector3(0, 0.05, 0))
	scene.player.sim_aim_point = aim
	scene.camera_rig.snap_to_target()
	await _wait(20)


## Holds a direction and saves `count` frames `every` physics frames apart
## (then stitches them side by side, cropped around the explorer).
func _strip(name: String, dir: Vector2, count: int, every: int) -> void:
	var p := scene.player
	p.sim_move = dir
	await _wait(20)
	var frames: Array[Image] = []
	for i in count:
		await _wait(every)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var c := scene.camera_rig.camera.unproject_position(p.global_position + Vector3(0, 0.6, 0))
		var r := Rect2i(int(c.x) - 150, int(c.y) - 170, 300, 300).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		frames.append(img.get_region(r))
	p.sim_move = Vector2.ZERO
	var w := 0
	for f in frames:
		w += f.get_width()
	var strip := Image.create(w, 300, false, frames[0].get_format())
	var x := 0
	for f in frames:
		strip.blit_rect(f, Rect2i(Vector2i.ZERO, f.get_size()), Vector2i(x, 0))
		x += f.get_width()
	strip.save_png("%s/%s%s.png" % [out_dir, tag + "_" if not tag.is_empty() else "", name])
	print("captured ", name)


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, tag + "_" if not tag.is_empty() else "", name])
	print("captured ", name)
