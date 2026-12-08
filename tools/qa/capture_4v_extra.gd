extends SceneTree
## Phase 4V screenshots the 4U tool does not take (real main scene, Xvfb + OpenGL 3):
##   player front / back, wildlife, Guardian Arsenal, Settings audio rows, HUD Guardian tracker, Diagnostics.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       -s res://tools/qa/capture_4v_extra.gd -- <out_dir>
## Captions name shot, scenario, seed, position, resolution, renderer and SHA. Throwaway save in user://test_saves.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SEED := 40291

var scene: ForestLanding
var g: GameState1B
var out_dir := "docs/screenshots/4v/raw"
var sha := ""
var cap: Label
var captions := {}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _at(pos: Vector3, settle := 24) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(pos)
	await _frames(2)
	scene.player.reset_to(pos + Vector3(0, 0.05, 0))
	scene.camera_rig.snap_to_target()
	await _frames(settle)


func _shot(name: String, scenario: String, note := "") -> void:
	var p: Vector3 = scene.player.global_position
	var text := "%s · %s · seed %d · pos (%.1f, %.1f, %.1f) · %dx%d · %s · SHA %s%s" % [name, scenario, SEED, p.x, p.y, p.z,
		root.size.x, root.size.y, String(ProjectSettings.get_setting("rendering/renderer/rendering_method")), sha, (" · " + note) if note != "" else ""]
	cap.text = text
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	captions["%s.png" % name] = text
	print("captured ", text)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = String(args[0])
	sha = OS.get_environment("QA_SHA")
	if sha == "":
		var o: Array = []
		OS.execute("git", ["rev-parse", "--short", "HEAD"], o)
		sha = String(o[0]).strip_edges() if not o.is_empty() else "local"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_4v.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(12)
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	cap = Label.new()
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", Color(0.8, 0.95, 0.9))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.03, 0.08, 0.8)
	bg.content_margin_left = 8
	cap.add_theme_stylebox_override("normal", bg)
	cap.anchor_right = 1.0
	cap.anchor_top = 1.0
	cap.anchor_bottom = 1.0
	cap.offset_top = -20
	layer.add_child(cap)
	g = scene.state
	g.location = "planet"
	g.frontier.ensure_seed(SEED)
	scene.player.use_sim_input = true
	scene.enemy_ai_enabled = false
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)

	# Player front: idle at the landing, facing the camera side (the oblique camera shows the side sprite).
	await _at(Vector3(3.0, 0.0, 5.0))
	scene.player.sim_aim_point = scene.player.global_position + Vector3(0.0, 0.0, 4.0)
	await _frames(10)
	await _shot("v_player_front", "Explorer front (aim toward the camera); 4D frames, delivered sheet PENDING ART", "anim=%s" % scene.player.visual.anim_source)
	# Player back: walking away from the camera (north). No back-facing frames exist yet.
	scene.player.sim_aim_point = scene.player.global_position + Vector3(0.0, 0.0, -6.0)
	scene.player.sim_move = Vector2(0, -1)
	await _frames(14)
	await _shot("v_player_back", "Explorer walking away (north): side sprite; back-facing art PENDING ART (slot player.explorer_back)")
	scene.player.sim_move = Vector2.ZERO
	await _frames(4)
	# Wildlife in a Frontier clearing.
	var spot := Vector3(44.0, 0.0, 9.0)
	for cx in range(0, 6):
		var found := false
		for cz in range(-3, 3):
			var f := g.exp4t.feature_at(cx, cz)
			if not f.is_empty() and String(f.variant) == "moss_clearing":
				var c: Vector2 = (f.rect as Rect2).get_center()
				spot = Vector3(c.x, 0, c.y + 3.5)
				found = true
				break
		if found:
			break
	await _at(spot, 60)
	await _shot("v_wildlife", "Frontier wildlife (moss clearing)", "wildlife=%d" % scene.frontier_ctl.active_wildlife_count())
	# Guardian Arsenal.
	await _at(Vector3(3.0, 0.0, 5.0))
	scene.menu_ui.open("guardians")
	await _frames(6)
	await _shot("v_guardian_arsenal", "Guardian Arsenal: Guardian items, suit modules, Energy Capsule")
	# Settings with the 4V audio rows (scrolled to the bottom).
	scene.menu_ui.open("settings")
	await _frames(4)
	for sc in scene.menu_ui.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = 100000
	await _frames(4)
	await _shot("v_settings_audio", "Settings: 8 audio bus volumes (4V) + graphics / accessibility")
	scene.menu_ui.open("diagnostics")
	await _frames(4)
	await _shot("v_diagnostics", "Diagnostics: summary shown for review before Copy / Save")
	scene.menu_ui.close()
	await _frames(4)
	# HUD with the Guardian tracker at 1/3 and a full 8-slot bag.
	g.guardians.records.vespara.discovered = true
	g.guardians.records.vespara.defeated = true
	g.guardians.records.vespara.reward_claimed = true
	g.guardians.records.kryolith.discovered = true
	g.bag.slots = 8
	for it in ["ore_cyan", "ore_violet", "fruit_forest", "alien_wood", "water_clean", "survey_part", "egg_shard", "trail_ration"]:
		g.bag.add(it, 2)
	await _at(Vector3(3.0, 0.0, 6.0))
	await _shot("v_hud_tracker", "HUD: Guardian tracker 1/3 + next step, 8-slot bag with icons")
	var f2 := FileAccess.open("%s/captions_extra.json" % out_dir, FileAccess.WRITE)
	f2.store_string(JSON.stringify(captions, "\t"))
	f2.close()
	scene.saver.delete_save()
	quit(0)
