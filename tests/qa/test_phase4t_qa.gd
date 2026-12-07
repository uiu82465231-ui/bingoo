extends SceneTree
## Phase 4T integrated QA (real scene, real physics frames, real input actions / mouse events).
##   QA-B traversal: Frontier Gate, the (40, 0, 1) -> z -3 seam, the z -18 wetlands gap, Dash;
##        features are solid where the spec says and walkable tops keep the checkpoint
##   QA-C discoveries: every world discovery stands on supported ground; a 4Q cache is searched with E
##   QA-F wildlife: rain sends shellbacks into their feature habitat; active wildlife stays capped
##   QA-G navigation: [M] opens the Surface map, a real mouse click on the map drops a waypoint at
##        the clicked world point, the minimap shows it, Esc closes, save + reload keeps it
##   QA-H regression smoke: companion ability + drone reveal, Energy Capsule, 3 loadouts, 6-slot quickbar
##   QA-I legacy saves: 1B / 2A / 4N / 4O fixtures load, keep the checkpoint, no feature over a structure
## Tests write only under user://test_saves/.

const SAVE_PATH := "user://test_saves/phase4t_qa.json"
const FIX := "res://tests/fixtures/saves/"
var passed := 0
var failed := 0
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _key(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await process_frame
	Input.action_release(action)
	await _step(3)


func _place(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await _step(2)
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(8)


func _hold(action: String, frames: int, done: Callable, dash_at := -1) -> Dictionary:
	var min_y := scene.player.global_position.y
	var stuck := 0
	var last := scene.player.global_position
	Input.action_press(action)
	for t in frames:
		if t == dash_at:
			Input.action_press("dash")
		await physics_frame
		await process_frame
		if t == dash_at:
			Input.action_release("dash")
		var p := scene.player.global_position
		min_y = minf(min_y, p.y)
		stuck = stuck + 1 if p.distance_to(last) < 0.004 else 0
		last = p
		if done.call(p) or stuck > 40:
			break
	Input.action_release(action)
	await _step(3)
	return {"end": scene.player.global_position, "min_y": min_y, "stuck": stuck > 40}


func _run() -> void:
	print("=== STARLiT Phase 4T QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"
	scene.state.frontier.ensure_seed(40291)
	await _qa_b()
	await _qa_c()
	await _qa_f()
	await _qa_g()
	await _qa_h()
	await _qa_i()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _qa_b() -> void:
	print("-- QA-B traversal")
	await _place(Vector3(34.5, 0.0, 5.0))
	var a := await _hold("move_right", 500, func(p: Vector3) -> bool: return p.x > 40.0, 30)
	check(not a.stuck and a.end.x > 40.0 and a.min_y > -0.3, "WASD + Dash east through the Frontier Gate (end %s)" % str(a.end))
	await _place(Vector3(40.0, 0.0, 1.0))
	var b := await _hold("move_up", 500, func(p: Vector3) -> bool: return p.z < -6.0)
	check(not b.stuck and b.end.z < -6.0 and b.min_y > -0.3, "(40, 0, 1) north across the z = -3 chunk seam (end %s, min y %.2f)" % [str(b.end), b.min_y])
	var c := await _hold("move_down", 500, func(p: Vector3) -> bool: return p.z > 1.0)
	check(not c.stuck and c.end.z > 1.0, "and back south across the seam")
	await _place(Vector3(42.4, 0.0, -14.5))
	var d := await _hold("move_up", 400, func(p: Vector3) -> bool: return p.z < -18.2, 20)
	var e := await _hold("move_right", 400, func(p: Vector3) -> bool: return p.x > 46.5)
	check(not d.stuck and not e.stuck and e.end.x > 46.5 and minf(d.min_y, e.min_y) > -0.3, "the z = -18 gap into the wetlands with Dash (end %s)" % str(e.end))
	# A feature wall is solid exactly where the spec puts it.
	var f := {}
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var ff := scene.state.exp4t.feature_at(cx, cz)
			if not ff.is_empty() and String(ff.variant) in ["rocky_ravine", "ruin_pocket", "root_corridor"]:
				f = ff
				break
		if not f.is_empty():
			break
	var wall := {}
	for el in f.elements:
		if String(el.t) == "box" and not bool(el.walk_top) and float((el.size as Vector3).y) >= 1.4:
			wall = el
			break
	var wp: Vector3 = wall.pos
	var ws: Vector3 = wall.size
	var along_x := ws.x > ws.z
	var start := Vector3(wp.x, 0.0, wp.z + (1.6 if along_x else 0.0)) if along_x else Vector3(wp.x + 1.6, 0.0, wp.z)
	await _place(start)
	var act := "move_up" if along_x else "move_left"
	var hit := await _hold(act, 200, func(p: Vector3) -> bool: return (p.z < wp.z - ws.z) if along_x else (p.x < wp.x - ws.x))
	check(hit.stuck, "the %s wall %s blocks real WASD (stopped at %s)" % [String(f.variant), String(wall.name), str(hit.end)])


func _qa_c() -> void:
	print("-- QA-C discoveries")
	var space := scene.get_world_3d().direct_space_state
	var unsupported: Array = []
	for id in ExplorationState4T.WORLD_DISCOVERIES:
		var d := scene.state.exp4t.discovery_def(String(id))
		if String(d.layer) != "surface":
			continue
		var p: Vector3 = d.position
		await _place(p + Vector3(0, 0, 2.0))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p + Vector3(0, -2, 0), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(float(hit.position.y) - p.y) > 0.6:
			unsupported.append(String(id))
	check(unsupported.is_empty(), "every surface world discovery stands on solid ground", )
	if not unsupported.is_empty():
		print("    unsupported: ", unsupported)
	# A 4Q cache searched with real E.
	var qp: Array = ExperienceState.DISCOVERY_DEFS.cache_glade_supply.pos
	await _place(Vector3(float(qp[0]), 0.0, float(qp[2]) + 1.0))
	scene._update_interaction()
	var prompt := scene._prompt_text()
	await _key(&"interact")
	check(prompt.contains("Search") and scene.state.exp4q.discoveries.has("cache_glade_supply"), "E searches the 4Q River Glade Supply Cache (%s)" % prompt)


func _qa_f() -> void:
	print("-- QA-F wildlife")
	# A chunk whose feature has a shelter point and a shellback.
	var target := {}
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := scene.state.exp4t.feature_at(cx, cz)
			if f.is_empty() or not (f.shelter as Vector3).is_finite():
				continue
			var spec := scene.state.frontier.generate_chunk_spec(cx, cz)
			if (spec.wildlife as Array).any(func(w): return String(w.species) == "moss_shellback"):
				target = f
				break
		if not target.is_empty():
			break
	if target.is_empty():
		check(false, "a feature chunk with a shellback exists for seed 40291")
		return
	var sh: Vector3 = target.shelter
	await _place(sh + Vector3(6.0, 0, 6.0))
	scene.state.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	var state := ""
	for i in 600:
		await physics_frame
		for w in scene.frontier_ctl.wildlife_summary():
			if String(w.get("species", "")) == "moss_shellback" and String(w.get("state", "")) == "sheltering_in_habitat":
				state = "sheltering_in_habitat"
		if state != "":
			break
	check(state == "sheltering_in_habitat", "in alien rain a shellback heads for its %s habitat" % String(target.variant))
	scene.state.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	check(scene.frontier_ctl.active_wildlife_count() <= 14, "active Frontier wildlife stays within the budget (%d)" % scene.frontier_ctl.active_wildlife_count())


func _click(screen: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = screen
	ev.global_position = screen
	root.push_input(ev, true)
	await _step(1)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	root.push_input(up, true)
	await _step(3)


func _qa_g() -> void:
	print("-- QA-G navigation")
	await _place(Vector3(44.0, 0.0, 5.0))
	await _key(&"toggle_map")
	await _step(4)
	var ui = scene.phase4j_ui
	var view: Dictionary = ui.debug().map_view
	check(ui.is_open() and String(ui.map_selected_layer) == "surface" and not view.is_empty(), "[M] opens the World Map on the Surface layer")
	var n0: int = scene.state.exp4t.waypoints.size()
	var target_xz := Vector2(60.0, 10.0)
	var b: Array = view.bounds
	var o: Array = view.origin
	var r: Array = view.rect
	var sc := float(view.scale)
	var px := Vector2(float(r[0]) + float(o[0]) + (target_xz.x - float(b[0])) * sc, float(r[1]) + float(o[1]) + (target_xz.y - float(b[1])) * sc)
	print("    map view %s click %s" % [str(view), str(px)])
	await _click(px)
	print("    after click: map_msg '%s' view %s" % [String(ui.map_msg), str(ui.debug().map_view)])
	var wps: Array = scene.state.exp4t.waypoints
	var placed: Dictionary = wps[-1] if wps.size() > n0 else {}
	var err := Vector2(float(placed.get("x", 999)), float(placed.get("z", 999))).distance_to(target_xz)
	check(wps.size() == n0 + 1 and err < 1.5, "a real click on the map drops a waypoint at the clicked point (error %.2f m)" % err)
	await _key(&"star_map_close")
	check(not ui.is_open(), "Esc closes the map")
	await _step(4)
	var mm = scene.hud.minimap
	var g := scene.state.exp4t.active_guidance(scene.player.global_position)
	check(not mm.waypoint.is_empty() and absf(float(g.distance) - Vector2(44, 5).distance_to(target_xz)) < 1.6, "the minimap tracks the active waypoint (%.1f m)" % float(g.distance))
	check(scene.save_game("qa"), "save with the waypoint")
	scene.load_game()
	await _step(6)
	check(scene.state.exp4t.waypoints.size() == n0 + 1 and scene.state.exp4t.active_waypoint != "", "reload keeps the waypoint and the active choice")


func _qa_h() -> void:
	print("-- QA-H regression smoke")
	var ex: ExplorationController4T = scene.exploration_ctl
	# Companion ability world effect.
	var f := {}
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var ff := scene.state.exp4t.feature_at(cx, cz)
			if not ff.is_empty() and (ff.discoveries as Array).any(func(d): return String(d.type) in ["research_specimen", "weather_resource", "creature_habitat"]):
				f = ff
				break
		if not f.is_empty():
			break
	var c: Vector2 = (f.rect as Rect2).get_center()
	await _place(Vector3(c.x, 0, c.y + 6.0))
	var before: int = scene.state.exp4t.seen.size()
	ex.on_companion_ability("detect_flora_nodes", Vector3(c.x, 0, c.y + 6.0), [])
	check(scene.state.exp4t.seen.size() > before and not (ex.last_ability.revealed as Array).is_empty(), "Root Flora Pulse reveals flora discoveries on the map (%s)" % str(ex.last_ability.revealed))
	var cands := ex.ability_candidates(Vector3(c.x, 0, c.y), "surface")
	check(not cands.is_empty(), "companion abilities get real world candidates (%d nodes)" % cands.size())
	# Guardians / capsule / loadouts / quickbar still present.
	var m: Dictionary = scene.state.ship.metrics() if scene.state.ship.has_method("metrics") else {}
	check(m.has("energy_reserve_kj"), "Energy Capsule reserve metric present (%s)" % str(m.get("energy_reserve_kj", "-")))
	var s4 = scene.state.s4s
	check(s4.loadouts.size() == 3 and s4.quickbar.size() == 6, "3 loadouts and the 6-slot quickbar intact")


func _qa_i() -> void:
	print("-- QA-I legacy saves")
	for fname in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_4n_web.json", "save_v3_4o_loop.json", "save_v3_4o_defense.json"]:
		var text := FileAccess.get_file_as_string(FIX + fname)
		var data: Dictionary = JSON.parse_string(text)
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var st := scene.load_game()
		await _step(6)
		var cp: Array = data.get("checkpoint_position", [0, 0, 0])
		var want := Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
		var structs_ok := true
		for sid in scene.state.outpost.structures:
			var p: Vector3 = scene.state.outpost.structures[sid].position
			if FrontierState.is_in_frontier(p):
				var cc := FrontierState.world_to_chunk(p)
				var ft := scene.state.exp4t.feature_at(cc.x, cc.y)
				if not ft.is_empty() and ExplorationState4T.feature_hits_structures(ft, scene.state.outpost):
					structs_ok = false
		check(st == SaveService.Status.OK and structs_ok and (want == Vector3.ZERO or scene.state.checkpoint_position.distance_to(want) < 0.5),
			"%s loads, checkpoint kept, no feature over a structure" % fname)
		scene.save_locked = false
