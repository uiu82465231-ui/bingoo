extends SceneTree
## STARLiT Sprint 11 "Calm Planet" QA (real scene, real physics frames):
##   A. keybindings: every new key is free (no two actions share a key beyond the documented pre-S11 pairs), the wheel is no action;
##      camera zoom (wheel + keys, clamp 10..26, smooth, saved in Settings), 90 deg rotate (smooth, base yaw stays -18, WASD
##      camera-relative under real input), model-tree canopy fade, idle props stay unprocessed, Explore HUD + collapsible tracker.
##   B. life density: S3 fauna / ambient wildlife / megafauna caps, the global life_density multiplier, S3 drop caps, one giant at
##      a time in its home biome (the Behemoth of the S8 loop in the Crystal Highlands).
##   C. walk-in camp home: enter through the door, upper walls / roof hide inside and come back outside, walls block elsewhere,
##      bedroll rest + save, storage chest, cook pot; no lights; the camp cache spot stays free.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_calm_planet_s11_qa.gd
const MIN_CHECKS := 60
const SAVE := "user://test_saves/calm_planet_s11.json"
## Key pairs that already shared a key before Sprint 11 (1A test-room R reset vs 1B R ration; Esc closes the Star Map and opens
## the menu through one action). Anything else sharing a key is a collision.
const LEGACY_SHARED := {"R": ["eat_ration", "reset_test"]}
var passed := 0
var failed := 0
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _frames(n: int) -> void:
	for i in n:
		if scene != null and is_instance_valid(scene) and scene.player != null:
			scene.player.hp = scene.player.max_hp
		await physics_frame


func _stand(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await physics_frame
	scene.player.sim_move = Vector2.ZERO
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _frames(6)


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	print("=== STARLiT Sprint 11 Calm Planet QA ===")
	_check_keys()
	_check_density_rules()
	_check_drops()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _frames(20)
	scene.saver = SaveService.new(SAVE)
	scene.saver.delete_save()
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	scene.player.use_sim_input = true
	var st: SettingsState = scene.menu_ui.settings
	st.path = "user://test_saves/calm_planet_s11_settings.json"   # never write the shared settings file from a test
	var keep_zoom := st.camera_zoom
	var keep_explore := st.explore_hud
	var keep_collapsed := st.quest_tracker_collapsed
	await _check_camera()
	await _check_canopy_fade()
	await _check_explore_hud()
	await _check_density_scene()
	await _check_home()
	# leave the shared Settings file as it was
	st.camera_zoom = keep_zoom
	st.explore_hud = keep_explore
	st.quest_tracker_collapsed = keep_collapsed
	st.save()
	scene.saver.delete_save()
	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# --- A. keys ---------------------------------------------------------------------------------------------------------------------

func _check_keys() -> void:
	print("-- A1 keybindings")
	var by_key := {}
	var wheel_bound := PackedStringArray()
	for a in InputMap.get_actions():
		var an := String(a)
		if an.begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				var k := OS.get_keycode_string((ev as InputEventKey).physical_keycode)
				if not by_key.has(k):
					by_key[k] = []
				if not (an in (by_key[k] as Array)):
					(by_key[k] as Array).append(an)
			elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				wheel_bound.append(an)
	var clashes := PackedStringArray()
	for k in by_key:
		var acts: Array = by_key[k]
		acts.sort()
		if acts.size() > 1 and not (LEGACY_SHARED.has(k) and acts == LEGACY_SHARED[k]):
			clashes.append("%s: %s" % [k, ", ".join(acts)])
	check(clashes.is_empty(), "no two actions share a key (beyond the documented 1A R pair): %s" % ", ".join(clashes))
	check(wheel_bound.is_empty(), "the mouse wheel is bound to no action (scroll lists keep it; the camera reads it unhandled)")
	var want := {"camera_rotate_left": KEY_COMMA, "camera_rotate_right": KEY_PERIOD, "camera_zoom_out": KEY_MINUS, "camera_zoom_in": KEY_EQUAL,
		"toggle_explore_hud": KEY_BACKSLASH}
	for a in want:
		var ok := InputMap.has_action(a)
		if ok:
			ok = false
			for ev in InputMap.action_get_events(a):
				ok = ok or (ev is InputEventKey and (ev as InputEventKey).physical_keycode == int(want[a]))
		check(ok, "%s is bound to %s" % [a, OS.get_keycode_string(int(want[a]))])
	for forbidden in [KEY_E, KEY_QUOTELEFT]:
		var k2 := OS.get_keycode_string(forbidden)
		var acts2: Array = by_key.get(k2, [])
		check(not acts2.has("camera_rotate_left") and not acts2.has("camera_rotate_right") and not acts2.has("toggle_explore_hud"),
			"no camera / HUD action on %s" % k2)


func _check_camera() -> void:
	print("-- A2 camera zoom / rotate")
	var rig: CameraRig = scene.camera_rig
	var cc: CameraControlS11 = scene.cam_ctl
	var st: SettingsState = scene.menu_ui.settings
	await _stand(Vector3(10.0, 0.0, 9.0))
	cc.set_zoom(SettingsState.ZOOM_DEFAULT, false, true)
	check(cc != null and is_equal_approx(rig.ortho_size, 10.8) and is_equal_approx(rig.yaw_deg, -18.0) and rig.view_yaw_offset == 0.0,
		"default view = the shipped framing (ortho 10.8, yaw -18, no rotation)")
	# wheel through the real viewport (unhandled input)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	ev.position = Vector2(640, 360)
	root.push_input(ev)
	await process_frame
	check(cc.zoom_target > 10.8 and is_equal_approx(st.camera_zoom, cc.zoom_target), "mouse wheel down zooms out; the zoom is kept in Settings (%.1f)" % cc.zoom_target)
	await process_frame
	check(rig.ortho_size > 10.8 and rig.ortho_size < cc.zoom_target, "the zoom eases (no jump): %.2f -> %.2f" % [rig.ortho_size, cc.zoom_target])
	for i in 40:
		cc.zoom_step(1, false)
	check(is_equal_approx(cc.zoom_target, SettingsState.ZOOM_MAX), "zoom out clamps at 26")
	await _frames(60)
	check(is_equal_approx(rig.ortho_size, 26.0) and rig.camera.size == rig.ortho_size, "the camera settles at 26")
	check(scene.frontier_ctl.view_radius_chunks == 2, "zoomed far out the Frontier streams a 5x5 window")
	for i in 40:
		cc.zoom_step(-1, false)
	check(is_equal_approx(cc.zoom_target, SettingsState.ZOOM_MIN), "zoom in clamps at 10")
	scene.sim_press(&"camera_zoom_out")
	await _frames(2)
	check(cc.zoom_target > SettingsState.ZOOM_MIN, "[-] zooms out (keyboard)")
	scene.sim_press(&"camera_zoom_in")
	await _frames(2)
	check(is_equal_approx(cc.zoom_target, SettingsState.ZOOM_MIN), "[=] zooms in (keyboard)")
	cc.set_zoom(SettingsState.ZOOM_DEFAULT, false, true)
	await _frames(2)
	check(scene.frontier_ctl.view_radius_chunks == 1, "back at the shipped zoom: the 3x3 stream window")
	var d := SettingsState.new("user://test_saves/s11_settings.json")
	d.camera_zoom = 99.0
	d.load_dict({"camera_zoom": 99.0, "explore_hud": true})
	check(is_equal_approx(d.camera_zoom, 26.0) and d.explore_hud, "Settings clamp a saved zoom to 10..26")
	var d2 := SettingsState.new()
	d2.load_dict({})
	check(is_equal_approx(d2.camera_zoom, 10.8) and not d2.explore_hud, "an older settings file keeps the shipped zoom")
	# rotate
	var basis0 := rig.camera.global_basis
	scene.sim_press(&"camera_rotate_right")
	await _frames(2)
	check(cc.yaw_target == 90.0 and rig.view_yaw_offset > 0.0 and rig.view_yaw_offset < 90.0, "[.] starts a smooth 90 deg turn (%.1f)" % rig.view_yaw_offset)
	await _frames(70)
	check(is_equal_approx(rig.view_yaw_offset, 90.0) and is_equal_approx(rig.yaw_deg, -18.0) and is_equal_approx(rig.view_yaw_deg(), 72.0),
		"the view settles 90 deg on; the shipped yaw is untouched")
	check(absf(rig.camera.global_basis.z.dot(basis0.x)) > 0.5, "the camera really turned")
	# WASD camera-relative under real input: "up" walks into the screen (camera forward on the ground)
	scene.player.use_sim_input = false
	await _stand(Vector3(10.0, 0.0, 9.0))
	var p0 := scene.player.global_position
	Input.action_press(&"move_up")
	await _frames(20)
	Input.action_release(&"move_up")
	await _frames(3)
	var mv := scene.player.global_position - p0
	var fwd := -rig.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var mvf := Vector3(mv.x, 0.0, mv.z)
	check(mvf.length() > 0.5 and mvf.normalized().dot(fwd) > 0.9, "after a turn, W walks toward the top of the screen (dot %.2f)" % (mvf.normalized().dot(fwd) if mvf.length() > 0.01 else 0.0))
	scene.player.use_sim_input = true
	scene.sim_press(&"camera_rotate_left")
	await _frames(70)
	check(rig.view_yaw_offset == 0.0 and rig.camera.global_basis.is_equal_approx(basis0), "[,] turns back: the shipped view again")
	for i in 4:
		cc.rotate_step(1)
	await _frames(90)
	check(absf(rig.view_yaw_offset) < 0.01, "four turns are a full circle (offset normalised to 0)")
	cc.reset_view()
	scene.acquire_modal(&"s11_test")
	scene.sim_press(&"camera_rotate_right")
	await _frames(2)
	check(cc.yaw_target == 0.0, "no camera keys under a modal")
	scene.release_modal(&"s11_test")
	await _frames(2)


func _check_canopy_fade() -> void:
	print("-- A3 canopy fade")
	var tree := scene.get_node_or_null("Level/Decor/GiantTreeEastTrail") as ForestProp
	check(tree != null and tree.model3d != null, "a landing giant tree is drawn as a 3D model")
	if tree == null or tree.model3d == null:
		return
	var cam := scene.camera_rig.camera
	var fwd := -cam.global_basis.z
	var box := OcclusionFadeController.model_box(tree)
	# a walkable spot behind the tree (north of it, the camera looks north) whose body ray toward the camera crosses the canopy box
	var spot := Vector3.INF
	var dz := -0.8
	while dz > -6.0 and not spot.is_finite():
		for dx in [0.0, 0.8, -0.8]:
			await _stand(tree.global_position + Vector3(dx, 0.0, dz))
			var pp := scene.player.global_position
			for h in [0.85, 1.5]:
				var torso := pp + Vector3(0.0, h, 0.0)
				if box.intersects_segment(torso - fwd * 45.0, torso - fwd * 0.12) != null:
					spot = pp
			if spot.is_finite():
				break
		dz -= 0.6
	check(spot.is_finite(), "found a spot where the canopy is between camera and explorer (%s)" % str(spot))
	if not spot.is_finite():
		return
	await _frames(30)
	check(tree.current_occlude_alpha() < 0.6, "the canopy between camera and explorer fades (alpha %.2f)" % tree.current_occlude_alpha())
	await _stand(tree.global_position + Vector3(0.0, 0.0, 6.0))
	await _frames(40)
	check(tree.current_occlude_alpha() > 0.98, "in front of the tree it is opaque again (alpha %.2f)" % tree.current_occlude_alpha())
	await _frames(20)
	var busy := PackedStringArray()
	var total := 0
	for fp in scene.find_children("*", "ForestProp", true, false):
		var f := fp as ForestProp
		total += 1
		if f.occlude_fade or not f.is_processing():
			continue
		if f.global_position.distance_to(scene.player.global_position) > OcclusionFadeController.MAX_QUERY_RADIUS + 2.0:
			busy.append(String(f.name))
	check(total > 50 and busy.is_empty(), "props far from the explorer never process (%d props; busy: %s)" % [total, ", ".join(busy)])


func _check_explore_hud() -> void:
	print("-- A4 Explore HUD")
	var hud: Hud1B = scene.hud
	var civ: CivPanel = scene.civ_ui
	scene.set_explore_hud(false, false)
	civ.set_tracker_collapsed(false)
	await _frames(3)
	var full_lines := civ.shown_tracker_text().split("\n").size()
	scene.sim_press(&"toggle_explore_hud")
	await _frames(3)
	var hs := hud.explore_hud_state()
	check(bool(hs.on) and not bool(hs.bag_row) and not bool(hs.locker) and not bool(hs.weather), "[\\] Explore HUD hides the bag strip, locker and weather / region line")
	check(civ.tracker_collapsed and civ.shown_tracker_text().split("\n").size() == 1 and civ.tracker_toggle.text == "+",
		"the quest tracker collapses to its first line (was %d lines)" % full_lines)
	check(scene.menu_ui.settings.explore_hud, "Explore HUD is kept in Settings")
	check(not scene.combat_paused() and scene.modal_owners().is_empty(), "Explore HUD is not a modal (nothing freezes)")
	scene.sim_press(&"toggle_explore_hud")
	await _frames(3)
	hs = hud.explore_hud_state()
	check(not bool(hs.on) and bool(hs.bag_row) and not civ.tracker_collapsed, "[\\] again restores the full HUD")
	civ.tracker_toggle.pressed.emit()
	await _frames(2)
	check(civ.tracker_collapsed and scene.menu_ui.settings.quest_tracker_collapsed and civ.tracker_toggle.focus_mode == Control.FOCUS_NONE,
		"the tracker's own [-] button collapses it (never takes keyboard focus)")
	civ.tracker_toggle.pressed.emit()
	await _frames(2)
	check(not civ.tracker_collapsed, "[+] expands it again")
	scene.sim_press(&"star_map_close")
	await _frames(3)
	check(scene.menu_ui.is_open, "Esc still opens the menu as before")
	scene.sim_press(&"toggle_explore_hud")
	await _frames(2)
	check(not hud.explore_hud, "the Explore HUD key does nothing while the menu is open")
	scene.menu_ui.escape_layer()
	await _frames(3)


# --- B. density ----------------------------------------------------------------------------------------------------------------

func _check_density_rules() -> void:
	print("-- B1 density rules")
	var sd := SurvivalS3Data.load_default()
	var ft: Dictionary = sd.data.fauna_tuning
	check(int(ft.spawn_chunk_permille) == 120 and int(ft.max_total) == 3 and int(ft.respawn_ms) == 900000 and int(ft.safe_chunk_radius) == 2,
		"fauna_tuning: 120 permille, max 3, respawn 900000 ms, safe radius 2")
	check(is_equal_approx(LifeDensityS11.mult(), 1.0) and is_equal_approx(float(ContentDB.load_default().tune("life_density", -1.0)), 1.0),
		"life_density = 1.0 in tuning_1b.json")
	check(FrontierController.MAX_WILDLIFE_TOTAL == 3 and FrontierController.wildlife_cap() == 3, "ambient Frontier wildlife cap 10 -> 3")
	check(MegafaunaS7.MAX_ACTIVE == 1, "one megafauna at a time")
	for sid in MegafaunaS7.ids():
		var d := MegafaunaS7.def(sid)
		check((d.biomes as Array).size() == 1 and String(d.biomes[0]) == MegafaunaS7.home_biome(sid) and MegafaunaS7.home_biome(sid) != "",
			"%s lives only in its home biome (%s)" % [sid, MegafaunaS7.home_biome(sid)])
	check(MegafaunaS7.home_biome("basalt_behemoth") == SymbiosisS8.MONOLITH_BIOME, "the Behemoth's home is the monoliths' Crystal Highlands (S8 loop)")
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var chunks := 0
	var with_fauna := 0
	var near_landing := 0
	for cx in range(-12, 13):
		for cz in range(-12, 13):
			if not FrontierState.has_frontier_floor(cx, cz):
				continue
			var spec := fs.generate_chunk_spec(cx, cz)
			if spec.is_empty() or bool(spec.get("is_partial", false)):
				continue
			chunks += 1
			if not FaunaS3.plan_chunk(spec, fs.world_seed, sd).is_empty():
				with_fauna += 1
				if absi(cx) <= 2 and absi(cz) <= 2:
					near_landing += 1
	var share := float(with_fauna) / float(maxi(1, chunks))
	check(chunks > 200 and share < 0.2 and share > 0.02, "about 12%% of full chunks plan S3 fauna (%d of %d, %.1f%%)" % [with_fauna, chunks, share * 100.0])
	check(near_landing == 0, "no S3 fauna within 2 chunks of the landing")
	LifeDensityS11.set_override(0.0)
	var none := 0
	for cx in range(-8, 9):
		for cz in range(-8, 9):
			if FrontierState.has_frontier_floor(cx, cz):
				none += FaunaS3.plan_chunk(fs.generate_chunk_spec(cx, cz), fs.world_seed, sd).size()
	check(none == 0 and FrontierController.wildlife_cap() == 0, "life_density 0: no ambient life")
	LifeDensityS11.set_override(2.0)
	check(FrontierController.wildlife_cap() == 6 and LifeDensityS11.scale_permille(120) == 240 and LifeDensityS11.scale_count(MegafaunaS7.MAX_ACTIVE) == 2,
		"life_density 2: caps and chances double")
	LifeDensityS11.set_override(-1.0)
	check(is_equal_approx(LifeDensityS11.mult(), 1.0), "the override clears back to the data value")
	# every giant still has territories somewhere (S7 / S8 / S10 journal catalog stay complete)
	for sid in MegafaunaS7.ids():
		var found := false
		for cx in range(-20, 21):
			for cz in range(-20, 21):
				if not MegafaunaS7.territory(fs, sid, cx, cz).is_empty():
					found = true
					break
			if found:
				break
		check(found, "%s still has territories (journal entry reachable)" % sid)


func _check_drops() -> void:
	print("-- B2 drop caps")
	var sd := SurvivalS3Data.load_default()
	for sid in sd.fauna_ids():
		var f := sd.fauna(String(sid))
		var guaranteed := 0
		var ok := true
		for dr in f.get("drops", []):
			var c := float((dr as Dictionary).get("chance", 0.0))
			if c >= 1.0:
				guaranteed += int((dr as Dictionary).get("count", 1))
			elif c > 0.25:
				ok = false
		check(guaranteed <= 1 and ok, "%s: at most 1 guaranteed item, extras <= 25%% (guaranteed %d)" % [sid, guaranteed])
		var fdef := f.duplicate()
		fdef["id"] = sid
		var most := 0
		for i in 200:
			var r := FaunaS3.roll_drops(fdef, i * 7919 + 1)
			var n := 0
			for it in r.items:
				n += int((it as Array)[1])
			most = maxi(most, n)
		check(most <= 3, "%s: 200 kills never drop more than 3 items at once (%d)" % [sid, most])


func _check_density_scene() -> void:
	print("-- B3 density in the world")
	var fc: FrontierController = scene.frontier_ctl
	var mc: MegafaunaControllerS7 = fc.megafauna_s7
	var most_fauna := 0
	var most_wild := 0
	var most_giants := 0
	for p in [Vector3(70, 0, 30), Vector3(120, 0, -60), Vector3(-90, 0, 80), Vector3(200, 0, 150), Vector3(40, 0, -120)]:
		await _stand(p)
		await _frames(10)
		mc.rescan()
		await _frames(4)
		most_fauna = maxi(most_fauna, fc.fauna_s3.bodies().size())
		var wild := 0
		for k in fc.resident:
			for c in fc.resident[k].get("creatures", []):
				if is_instance_valid((c as Dictionary).get("node")):
					wild += 1
		most_wild = maxi(most_wild, wild)
		most_giants = maxi(most_giants, mc.active_count())
	check(most_fauna <= 3, "S3 fauna alive at once <= 3 (%d)" % most_fauna)
	check(most_wild <= 3, "ambient wildlife alive at once <= 3 (%d)" % most_wild)
	check(most_giants <= 1, "megafauna alive at once <= 1 (%d)" % most_giants)
	# the S8 loop: in the Crystal Highlands next to a Behemoth territory, the one giant is the Behemoth
	var terr := {}
	for r in range(1, 12):
		for cx in range(-r, r + 1):
			for cz in range(-r, r + 1):
				if terr.is_empty() and maxi(absi(cx), absi(cz)) == r:
					terr = MegafaunaS7.territory(scene.state.frontier, "basalt_behemoth", cx, cz)
	check(not terr.is_empty(), "a Behemoth territory exists")
	if not terr.is_empty():
		await _stand((terr.home as Vector3) + Vector3(6.0, 0.0, 0.0))
		mc.rescan()
		await _frames(3)
		check(mc.bodies.has("basalt_behemoth") and mc.active_count() == 1 and mc.explorer_biome() == "crystal_highlands",
			"in the Crystal Highlands the one active giant is the Basalt Behemoth (bait / monolith loop)")
	var tt := {}
	for r in range(1, 12):
		for cx in range(-r, r + 1):
			for cz in range(-r, r + 1):
				if tt.is_empty() and maxi(absi(cx), absi(cz)) == r:
					tt = MegafaunaS7.territory(scene.state.frontier, "canopy_titan", cx, cz)
	if not tt.is_empty():
		await _stand((tt.home as Vector3) + Vector3(0.0, 0.0, 6.0))
		mc.rescan()
		await _frames(3)
		check(mc.bodies.has("canopy_titan") and mc.active_count() == 1, "in the Giant Root Forest the one giant is the Canopy Titan (riding)")
	mc.clear_all()


# --- C. home ---------------------------------------------------------------------------------------------------------------------

func _walk(dir: Vector2, frames: int) -> void:
	scene.player.sim_move = dir
	for i in frames:
		scene.player.hp = scene.player.max_hp
		await physics_frame
	scene.player.sim_move = Vector2.ZERO
	await _frames(3)


func _check_home() -> void:
	print("-- C walk-in camp home")
	var hc: HomeControllerS11 = scene.home_ctl
	check(hc != null and hc.root != null and hc.root.get_parent() == scene.get_node("Level/ForestCamp"), "CampHomeS11 lives under Level/ForestCamp")
	var tent := scene.get_node("Level/Decor/CampArt/DomeTent") as Node3D
	var tent_cols := 0
	for b in tent.find_children("*", "CollisionObject3D", true, false):
		tent_cols += (b as CollisionObject3D).collision_layer
	check(not tent.visible and tent_cols == 0, "the old painted tent is retired (hidden, no collider)")
	var lights := hc.root.find_children("*", "OmniLight3D", true, false).size() + hc.root.find_children("*", "SpotLight3D", true, false).size()
	check(lights == 0, "no light nodes in the home")
	var space := scene.get_world_3d().direct_space_state
	var free_spots := {"camp cache spot (Web QA)": Vector3(17.0, 0.6, 8.85), "camp gate": Vector3(14.0, 0.6, 7.9), "trader front": Vector3(14.0, 0.6, 9.9)}
	for nm in free_spots:
		var q := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.35
		q.shape = sp
		q.transform = Transform3D(Basis.IDENTITY, free_spots[nm])
		q.collision_mask = 1
		var hits := space.intersect_shape(q, 4)
		var home_hit := false
		for h in hits:
			home_hit = home_hit or hc.root.is_ancestor_of(h.collider)
		check(not home_hit, "the home leaves the %s free" % nm)
	for far in [Vector3(6, 0, 17), Vector3(52, 0, 5), Vector3(36, 0, 5)]:
		check(Vector2(far.x - HomeControllerS11.CENTER.x, far.z - HomeControllerS11.CENTER.z).length() > 9.0, "far from %s" % str(far))
	# walk in through the door
	var door := HomeControllerS11.CENTER + Vector3(cos(hc.door_angle), 0.0, sin(hc.door_angle)) * (HomeControllerS11.R_OUT + 1.0)
	await _stand(door)
	scene.state.set_location("planet")
	check(not hc.player_inside and hc.upper.visible, "outside: walls and roof shown")
	var to_c := HomeControllerS11.CENTER - door
	await _walk(Vector2(to_c.x, to_c.z).normalized(), 50)
	check(hc.player_inside and not hc.upper.visible and hc.enters >= 1, "walked in through the door: upper walls and roof hide (inside %s)" % str(scene.player.global_position))
	var dist_in := Vector2(scene.player.global_position.x - HomeControllerS11.CENTER.x, scene.player.global_position.z - HomeControllerS11.CENTER.z).length()
	check(dist_in < HomeControllerS11.R_IN, "the explorer stands on the interior floor (%.2f m from the centre)" % dist_in)
	# furniture
	scene.player.hp = scene.player.max_hp - 1
	scene.state.hp = scene.player.hp
	await _stand(HomeControllerS11.CENTER + Vector3(0.1, 0.0, 0.35))
	scene.player.hp = scene.player.max_hp - 1
	scene.state.hp = scene.player.hp
	scene._hurt_left = 0.0   # (the test lowered HP itself: not a fresh hit)
	scene.beacon_ctl._hurt_left_ms = 0.0
	hc.interact(hc.points[HomeControllerS11.KIND_BED])
	check(scene.ship_rest.resting and scene.saver.has_save(), "bedroll: rest through the ShipRest rules + the game is saved")
	scene.ship_rest.cancel()
	hc.interact(hc.points[HomeControllerS11.KIND_CHEST])
	await _frames(2)
	check(scene.phase4j_ui.is_open() and scene.phase4j_ui.active_tab == "inventory", "storage chest opens the inventory (bag + ship locker)")
	scene.phase4j_ui.close()
	await _frames(2)
	hc.interact(hc.points[HomeControllerS11.KIND_POT])
	await _frames(2)
	check(scene.farm_ctl.panel.is_open(), "cook pot opens Campfire Cooking")
	scene.farm_ctl.panel.close()
	await _frames(2)
	# walk out again
	await _stand(HomeControllerS11.CENTER)
	var out_dir := -to_c
	await _walk(Vector2(out_dir.x, out_dir.z).normalized(), 60)
	check(not hc.player_inside and hc.upper.visible and hc.exits >= 1, "walked out: walls and roof come back")
	# the wall blocks everywhere but the door
	var east := HomeControllerS11.CENTER + Vector3(HomeControllerS11.R_OUT + 0.8, 0.0, 0.0)
	await _stand(east)
	await _walk(Vector2(-1.0, 0.0), 50)
	var px := scene.player.global_position.x
	check(px > HomeControllerS11.CENTER.x + HomeControllerS11.R_IN and not hc.player_inside, "the wall stops the explorer away from the door (x %.2f)" % px)
