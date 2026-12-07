extends SceneTree
## Phase 4T screenshot set (Section 06, shots 01-23) from the real main scene with a display:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       -s res://tools/qa/capture_4t_screens.gd -- docs/screenshots/4t
## Shot 24 (live Web F3 SHA) comes from tools/qa/capture_4o_live.mjs against the deployed site.
## Each shot carries a caption: shot, scenario, seed, coordinates, resolution, renderer, SHA.
## States are staged directly (placement, weather, claims); gameplay QA with real input lives in
## tests/qa/test_phase4t_qa.gd and tests/web/web_playthrough_4t.mjs. Throwaway save in user://test_saves.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SEED := 40291

var scene: ForestLanding
var g: GameState1B
var out_dir := "docs/screenshots/4t"
var sha := ""
var cap: Label
var captions := {}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _at(pos: Vector3, settle := 24) -> void:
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


func _feature(variants: Array) -> Dictionary:
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := g.exp4t.feature_at(cx, cz)
			if not f.is_empty() and String(f.variant) in variants:
				return f
	return {}


func _fc(f: Dictionary, dz := 3.2) -> Vector3:
	var c: Vector2 = (f.rect as Rect2).get_center()
	return Vector3(c.x, 0, c.y + dz)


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
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_4t.json"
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
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)

	await _at(Vector3(0.0, 0.0, 9.0))
	await _shot("01_ship_landing", "Ship landing clearing")
	await _at(Vector3(36.0, 0.0, -23.0))
	await _shot("02_giant_root_forest", "Giant Root Forest")
	var rc := _feature(["root_corridor"])
	await _at(_fc(rc, 1.6))
	await _shot("03_root_bridge", "Root bridge over a root mass (%s)" % String(rc.id))
	var mc := _feature(["moss_clearing"])
	await _at(_fc(mc, 3.0))
	await _shot("04_forest_clearing", "Moss clearing with expedition cache (%s)" % String(mc.id))
	await _at(Vector3(52.0, 0.0, -9.0))
	await _shot("05_crystal_highlands", "Crystal Highlands")
	var cr := _feature(["crystal_ridge", "elevated_plateau"])
	await _at(_fc(cr, 3.0))
	await _shot("06_cliff_and_ramp", "%s with natural ramp (%s)" % [String(cr.variant).replace("_", " "), String(cr.id)])
	var ep := _feature(["elevated_plateau"])
	if not ep.is_empty():
		await _at(_fc(ep, 3.0))
		await _shot("07_waterfall", "Elevated plateau waterfall (%s)" % String(ep.id))
	await _at(Vector3(50.5, 0.0, -19.5))
	await _shot("08_wetlands", "Bioluminescent Wetlands")
	await _at(Vector3(60.0, 0.0, 11.0))
	await _shot("09_organic_shoreline", "Frontier wetland pond shoreline")
	await _at(Vector3(33.0, 0.0, 6.5))
	await _shot("10_frontier_transition", "Frontier Gate transition")
	var rp := _feature(["ruin_pocket", "rocky_ravine"])
	await _at(_fc(rp, 3.2))
	await _shot("11_hidden_resource", "%s (%s)" % [String(rp.variant).replace("_", " "), String(rp.id)])
	await _at(Vector3(46.0, 0.0, 2.5))
	await _shot("12_cave_entrance", "Luminous Cavern entrance")
	if scene.cave_ctl.enter_cave():
		await _frames(12)
		var d1 := g.exp4t.discovery_def("cdsc_l1")
		await _at((d1.position as Vector3) + Vector3(0, 0, 2.0), 12)
		await _shot("13_crystal_chamber", "Luminous Cavern hall + prism seam (cdsc_l1)")
		scene.cave_ctl.exit_cave()
		await _frames(10)
	if scene.ug_ctl.travel_to_layer("underground_l3"):
		await _frames(14)
		await _shot("14_underground_lake", "Underground L-3 Emerald Lake")
		scene.ug_ctl.travel_to_layer("underground_l5")
		await _frames(14)
		await _shot("15_ancient_ruins", "Underground L-5 Forgotten Civilization")
		scene.ug_ctl.travel_to_layer("surface", Vector3(46.0, 0.0, 1.0))
		await _frames(14)
	await _at(Vector3(52.0, 0.0, -44.0))
	g.uw.enter_dive(scene.player.global_position)
	scene.player.diving = true
	await _frames(10)
	await _shot("16_underwater_region", "Shallow Glow Reef dive (oxygen vent discovery)")
	await _at(Vector3(52.0, 0.0, -60.0), 10)
	await _shot("17_aquatic_habitat", "Abyssal Root Caverns habitat")
	g.uw.surface()
	scene.player.diving = false
	await _frames(6)
	# 18 wildlife weather response.
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	await _at(_fc(mc, 5.0), 240)
	var states: Array = scene.frontier_ctl.wildlife_summary().map(func(w): return "%s %s" % [String(w.species), String(w.state)])
	await _shot("18_wildlife_weather", "Alien rain: shellbacks shelter in the clearing habitat", ", ".join(states.slice(0, 3)))
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	await _frames(10)
	# 19 companion ability.
	await _at(_fc(mc, 4.0), 10)
	var msg: String = scene.exploration_ctl.on_companion_ability("detect_flora_nodes", scene.player.global_position, [])
	await _frames(4)
	await _shot("19_companion_ability", "Root Flora Pulse reveals discoveries", msg)
	# 20 discovery reward.
	var dsc: Dictionary = mc.discoveries[0]
	await _at((dsc.position as Vector3) + Vector3(0, 0, 1.0), 10)
	var r := g.exp4t.claim(String(dsc.id))
	scene.exploration_ctl._reward_toast(String(r.name), r.granted, r.left, String(r.info))
	scene.exploration_ctl.refresh_markers()
	await _frames(4)
	await _shot("20_discovery_reward", "Discovery reward claimed (%s)" % String(dsc.id), str(r.granted))
	# 21-22 map and waypoint.
	g.exp4t.add_waypoint("Ruins", _fc(rp, 0.0))
	await _at(Vector3(44.0, 0.0, 4.0), 10)
	scene.phase4j_ui.map_selected_layer = "surface"
	scene.phase4j_ui.open_panel("ug_map")
	await _frames(8)
	await _shot("21_world_map", "World Map surface layer with waypoint and discoveries")
	scene.phase4j_ui.close()
	await _frames(6)
	await _shot("22_waypoint_navigation", "Minimap waypoint guidance", str(g.exp4t.active_guidance(scene.player.global_position)))
	# 23 guardian clue.
	await _at(Vector3(33.0, 0.0, -22.8), 12)
	var tr := g.exp4t.claim("wd_root_trace")
	scene.exploration_ctl._reward_toast(String(tr.name), tr.granted, tr.left, String(tr.info))
	await _frames(4)
	await _shot("23_guardian_clue", "Guardian Trace: Brood Silk Trail (Vespara)")
	var f := FileAccess.open("%s/captions.json" % out_dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(captions, "\t"))
	f.close()
	if scene.saver:
		scene.saver.delete_save()
	quit(0)
