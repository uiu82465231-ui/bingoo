extends SceneTree
## STARLiT Hotfix Regression QA — Floor Seam Fall Bug & Scrolling Tactical Minimap.
## Run BEFORE and AFTER fix with the exact same real-input physics cases:
##   godot --headless --path . -s res://tests/qa/test_frontier_floor_minimap_qa.gd

const SAVE_PATH := "user://test_saves/hotfix_floor_minimap_qa.json"

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		print("  FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _floor_collider_under(scene: ForestLanding, pos: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, pos.y + 1.2, pos.z),
		Vector3(pos.x, pos.y - 3.0, pos.z),
		ShotResolver.LAYER_WORLD
	)
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "NONE"
	var col = hit.collider
	return "%s (y=%.3f)" % [String(col.get_path()) if col is Node else str(col), float(hit.position.y)]


func _walk_input(scene: ForestLanding, actions: Array[String], ticks: int, dash_at_tick: int = -1) -> Dictionary:
	var min_y := scene.player.global_position.y
	var last_grounded := scene.player.global_position
	var first_fall: Variant = null
	var fall_chunk := Vector2i.ZERO
	var fall_loaded := []
	var fall_collider := ""
	var respawned := false
	# Explorer walks via RMB click orders (WASD is disabled on foot); Rover still drives via WASD!
	var on_foot := not scene.player.in_vehicle
	var dir_xz := Vector3.ZERO
	if on_foot:
		for a in actions:
			if a == "move_up":
				dir_xz.z -= 1.0
			elif a == "move_down":
				dir_xz.z += 1.0
			elif a == "move_left":
				dir_xz.x -= 1.0
			elif a == "move_right":
				dir_xz.x += 1.0
		if dir_xz.length_squared() > 0.01:
			dir_xz = dir_xz.normalized()
	else:
		for a in actions:
			Input.action_press(a)
	for t in range(ticks):
		if on_foot and dir_xz != Vector3.ZERO and (t % 20 == 0 or not scene.player.click_orders.has_move_order):
			var goal := scene.player.global_position + dir_xz * 12.0
			scene.player.click_orders.place_order({"valid": true, "kind": "floor", "surface": goal}, scene.player.global_position)
		if t == dash_at_tick:
			Input.action_press("dash")
		await physics_frame
		if t == dash_at_tick:
			Input.action_release("dash")
		var p := scene.player.global_position
		if p.y < min_y:
			min_y = p.y
		if scene.player.is_on_floor() and p.y >= -0.15:
			last_grounded = p
		elif first_fall == null and (not scene.player.is_on_floor() or p.y < -0.20):
			first_fall = p
			fall_chunk = FrontierState.world_to_chunk(p)
			fall_loaded = scene.frontier_ctl.resident.keys()
			fall_loaded.sort()
			fall_collider = _floor_collider_under(scene, p)
		if scene.dying or p.y < -1.5 or (p.distance_to(scene.spawn.global_position) < 4.0 and last_grounded.distance_to(scene.spawn.global_position) > 15.0):
			respawned = true
			break
	if on_foot:
		scene.player.click_orders.clear_move()
	else:
		for a in actions:
			Input.action_release(a)
	await _wait_physics(2)
	return {
		"last_grounded": last_grounded,
		"first_fall": first_fall,
		"fall_chunk": fall_chunk,
		"fall_loaded": fall_loaded,
		"fall_collider": fall_collider,
		"min_y": min_y,
		"respawned": respawned,
		"end_pos": scene.player.global_position,
	}


func _run() -> void:
	print("=== STARLiT Hotfix Floor Seam & Tactical Minimap QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	var packed := load("res://scenes/world/forest_landing.tscn") as PackedScene
	var scene := packed.instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	root.add_child(scene)
	await _wait_physics(15)

	# Keep player alive against enemies while testing geometry
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(40291)

	# --- 1. Exact Repro from Owner Screenshot: Frontier (0,0) walking North (W) across z=-3 ---
	# Standing at (40.0, 0, 1.0): HOLLOW ^ is on left (34,-0.7), FRONTIER GATE lower-left (36,5), amber lantern below (40,2.5)
	scene.player.reset_to(Vector3(40.0, 0.0, 1.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var pre_col := _floor_collider_under(scene, scene.player.global_position)
	print("  [REPRO-NORTH] start=%s collider=%s frontier_chunks=%s rover_chunks=%s" % [
		str(scene.player.global_position), pre_col,
		str(scene.frontier_ctl.resident.keys()), str(scene.rover_ctl.resident.keys())])
	var r_north := await _walk_input(scene, ["move_up"], 180)
	print("  [REPRO-NORTH] last_grounded=%s first_fall=%s chunk=%s loaded=%s collider=%s min_y=%.3f respawned=%s end=%s" % [
		str(r_north.last_grounded), str(r_north.first_fall), str(r_north.fall_chunk),
		str(r_north.fall_loaded), String(r_north.fall_collider), float(r_north.min_y),
		str(r_north.respawned), str(r_north.end_pos)])
	_check(float(r_north.min_y) >= -0.20 and not bool(r_north.respawned) and r_north.first_fall == null,
		"North walk (W) from (40,0,1) across z=-3 seam (0,0)->(0,-1) stays grounded (min_y=%.3f, end=%s)" % [
			float(r_north.min_y), str(r_north.end_pos)])

	# --- 2. North walk along Crystal Highlands south border (x=48, z=1 -> z=-5) ---
	scene.player.reset_to(Vector3(48.0, 0.0, 0.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_ch_south := await _walk_input(scene, ["move_up"], 140)
	print("  [CH-SOUTH] last_grounded=%s first_fall=%s min_y=%.3f end=%s" % [
		str(r_ch_south.last_grounded), str(r_ch_south.first_fall), float(r_ch_south.min_y), str(r_ch_south.end_pos)])
	_check(float(r_ch_south.min_y) >= -0.20 and not bool(r_ch_south.respawned) and r_ch_south.first_fall == null,
		"North walk (W) at x=48 across z=-3 toward Crystal Highlands wall never falls (min_y=%.3f, end=%s)" % [
			float(r_ch_south.min_y), str(r_ch_south.end_pos)])

	# --- 3. North walk from (1,0) at x=64 across z=-3 into (1,-1) ---
	scene.player.reset_to(Vector3(64.0, 0.0, 0.5))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_1m1 := await _walk_input(scene, ["move_up"], 160)
	_check(float(r_1m1.min_y) >= -0.20 and not bool(r_1m1.respawned) and r_1m1.first_fall == null,
		"North walk (W) at x=64 across z=-3 seam (1,0)->(1,-1) stays grounded (min_y=%.3f, end=%s)" % [
			float(r_1m1.min_y), str(r_1m1.end_pos)])

	# --- 4. West walk from (2,-1) at (70, 0, -10) across x=68 toward (1,-1) / Crystal Highlands East ---
	scene.player.reset_to(Vector3(70.0, 0.0, -10.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_west_ch := await _walk_input(scene, ["move_left"], 160)
	_check(float(r_west_ch.min_y) >= -0.20 and not bool(r_west_ch.respawned) and r_west_ch.first_fall == null,
		"West walk (A) from (70,0,-10) across x=68 into (1,-1) never falls (min_y=%.3f, end=%s)" % [
			float(r_west_ch.min_y), str(r_west_ch.end_pos)])

	# --- 5. West walk from (0,1) at (38, 0, 16) across x=36 into (-1,1) ---
	scene.player.reset_to(Vector3(38.0, 0.0, 16.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_west_s := await _walk_input(scene, ["move_left"], 150)
	_check(float(r_west_s.min_y) >= -0.20 and not bool(r_west_s.respawned) and r_west_s.first_fall == null,
		"West walk (A) from (38,0,16) across x=36 into (-1,1) stays grounded (min_y=%.3f, end=%s)" % [
			float(r_west_s.min_y), str(r_west_s.end_pos)])

	# --- 6. South-West corner of (0,0) at (38, 0, 12.2) walking West across x=36 ---
	scene.player.reset_to(Vector3(38.0, 0.0, 12.2))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_sw_00 := await _walk_input(scene, ["move_left"], 120)
	_check(float(r_sw_00.min_y) >= -0.20 and not bool(r_sw_00.respawned) and r_sw_00.first_fall == null,
		"West walk (A) at z=12.2 across x=36 stays grounded (min_y=%.3f, end=%s)" % [
			float(r_sw_00.min_y), str(r_sw_00.end_pos)])

	# --- 7. Diagonal + Dash across 4-chunk corner (52, 13) and (0,0)->(0,-1) ---
	scene.player.reset_to(Vector3(50.5, 0.0, 11.5))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(8)
	var r_diag := await _walk_input(scene, ["move_right", "move_down"], 100, 20)
	_check(float(r_diag.min_y) >= -0.20 and not bool(r_diag.respawned) and r_diag.first_fall == null,
		"Diagonal + Dash across 4-chunk corner (52,13) stays grounded (min_y=%.3f, end=%s)" % [
			float(r_diag.min_y), str(r_diag.end_pos)])

	# --- 8. Return through Frontier Gate BOTH ways (39,5 -> 33,5 -> 39,5) ---
	scene.player.reset_to(Vector3(39.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(8)
	var r_gate_w := await _walk_input(scene, ["move_left"], 120)
	var r_gate_e := await _walk_input(scene, ["move_right"], 120)
	_check(float(r_gate_w.min_y) >= -0.20 and r_gate_w.end_pos.x < 35.0 and float(r_gate_e.min_y) >= -0.20 and r_gate_e.end_pos.x > 37.5,
		"Frontier Gate passable BOTH ways (west_end=%.2f, east_end=%.2f)" % [r_gate_w.end_pos.x, r_gate_e.end_pos.x])

	# --- 9. Drone flight away from Explorer: Explorer remains grounded ---
	scene.player.reset_to(Vector3(40.0, 0.0, 1.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	scene.state.drone.unlocked = true
	if scene.drone_ctl:
		scene.drone_ctl.launch()
		await _wait_physics(5)
		if scene.drone_ctl.body:
			scene.drone_ctl.body.global_position = Vector3(84.0, 3.0, 5.0)
			await _wait_physics(20)
		var p_after_drone := scene.player.global_position
		var p_grounded := scene.player.is_on_floor() and p_after_drone.y >= -0.15
		scene.drone_ctl.recall()
		scene.drone_ctl.apply_world()
		await _wait_physics(5)
		_check(p_grounded, "Explorer stays supported on floor while Drone flies far east (pos=%s)" % str(p_after_drone))
	else:
		_check(false, "DroneController missing")

	# --- 10. World outer edge barrier check at cx=MAX_COORD ---
	var edge_x := FrontierState.ORIGIN.x + float(FrontierState.MAX_COORD + 1) * FrontierState.CHUNK_SIZE - 1.5
	scene.player.reset_to(Vector3(edge_x, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var r_edge := await _walk_input(scene, ["move_right"], 120)
	_check(float(r_edge.min_y) >= -0.20 and not bool(r_edge.respawned) and r_edge.first_fall == null,
		"World outer edge at cx=%d blocks fall with cliff boundary (min_y=%.3f, end_x=%.2f)" % [
			FrontierState.MAX_COORD, float(r_edge.min_y), r_edge.end_pos.x])

	# --- 11. Save (K) + Reload near (0,0)->(0,-1) seam ---
	scene.player.reset_to(Vector3(40.0, 0.0, -3.5))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var saved_pos := scene.player.global_position
	scene.save_game()
	await _wait_physics(4)
	scene.load_game()
	await _wait_physics(12)
	var reload_dist := scene.player.global_position.distance_to(saved_pos)
	_check(reload_dist < 0.6 and scene.player.is_on_floor() and scene.player.global_position.y >= -0.15,
		"Save + Reload near seam (40,0,-3.5) keeps explorer grounded at exact spot (dist=%.2f, pos=%s)" % [
			reload_dist, str(scene.player.global_position)])

	# --- 12. Tactical Minimap Continuous Scrolling & Equal Scale ---
	var mm: MinimapWidget = scene.hud.minimap
	mm.size = Vector2(168.0, 118.0)
	mm.update_radar(Vector3(40.0, 0.0, 5.0), Vector3.RIGHT, null, null,
		Vector3(44.0, 0.0, 5.0), null, Vector3(48.0, 0.0, 5.0), null, true)
	var ep_00 := mm._to_px(Vector2(40.0, 5.0))
	var gate_before := mm._to_px(Vector2(36.0, 5.0))
	# Move +6m within the SAME chunk (0,0): x=40 -> x=46
	mm.update_radar(Vector3(46.0, 0.0, 5.0), Vector3.RIGHT, null, null,
		Vector3(44.0, 0.0, 5.0), null, Vector3(48.0, 0.0, 5.0), null, true)
	var ep_00b := mm._to_px(Vector2(46.0, 5.0))
	var gate_after := mm._to_px(Vector2(36.0, 5.0))
	# Move far to chunk (19,0): x=348, z=5
	mm.update_radar(Vector3(348.0, 0.0, 5.0), Vector3.RIGHT, null, null,
		Vector3(352.0, 0.0, 5.0), null, null, null, true)
	var ep_190 := mm._to_px(Vector2(348.0, 5.0))
	var rv_190 := mm._to_px(Vector2(352.0, 5.0))
	var up_190 := mm._to_px(Vector2(348.0, 1.0))
	print("  [MINIMAP] ep(0,0)=%s ep(0,0+6m)=%s gate_dx=%.2f ep(19,0)=%s rv_dx=%.2f up_dy=%.2f" % [
		str(ep_00), str(ep_00b), gate_after.x - gate_before.x, str(ep_190),
		rv_190.x - ep_190.x, ep_190.y - up_190.y])
	_check(gate_after.x < gate_before.x - 4.0,
		"Minimap scrolls continuously inside same chunk (0,0): Gate shifted left by %.2fpx when walking +6m East" % [gate_before.x - gate_after.x])
	_check(absf(ep_190.x - mm.size.x * 0.5) < 6.0 and ep_190.y < mm.size.y - 24.0,
		"Minimap at chunk (19,0) keeps Explorer centered (%s), never stuck at right edge" % str(ep_190))
	_check(absf((rv_190.x - ep_190.x) - (ep_190.y - up_190.y)) < 0.2 and (rv_190.x - ep_190.x) > 4.0,
		"Minimap uses equal X and Z scale (dx=%.2fpx for +4m E, dy=%.2fpx for -4m N)" % [rv_190.x - ep_190.x, ep_190.y - up_190.y])

	# --- 13. HUD Panel Non-Overlap Check (with F3 Debug ON + Items in Bag) ---
	scene.state.bag.add("ore_cyan", 2)
	scene.hud.toggle_debug()
	scene.hud.refresh(scene.state, scene.player, "Test Objective", "Test Prompt", "pos 348.0 0.0 5.0 · FPS 60 · sha test")
	await _wait_physics(4)
	var inv_panel := scene.hud.find_child("InventoryPanel", true, false) as Control
	var map_panel := scene.hud.find_child("MinimapPanel", true, false) as Control
	var overlap := inv_panel != null and map_panel != null and inv_panel.get_global_rect().intersects(map_panel.get_global_rect())
	print("  [HUD] inv_rect=%s map_rect=%s overlap=%s" % [
		str(inv_panel.get_global_rect()) if inv_panel else "null",
		str(map_panel.get_global_rect()) if map_panel else "null",
		str(overlap)])
	_check(not overlap, "HUD InventoryPanel + F3 Debug does not overlap MinimapPanel")

	# --- 14. Minimap Home/Gate arrow direction from world vector at (1,0), (19,0), and returning ---
	mm.update_radar(Vector3(56.0, 0.0, 5.0), Vector3.RIGHT, null, null, null, null, null, null, true)
	var dir_10: Vector2 = mm.home_world_dir()
	mm.update_radar(Vector3(348.0, 0.0, 21.0), Vector3.LEFT, null, null, null, null, null, null, true)
	var dir_190: Vector2 = mm.home_world_dir()
	var exp_190 := (Vector2(36.0, 5.0) - Vector2(348.0, 21.0)).normalized()
	_check(dir_10.x < -0.99 and dir_190.distance_to(exp_190) < 0.01,
		"Minimap Home arrow computed from un-clamped world vector at (1,0) and (19,0) (dir19=%s)" % str(dir_190))

	# --- 15. Handcrafted two-way entrances (QuarryPit <-> Hollow, Hollow <-> RootForest, Wetlands <-> Highlands) ---
	scene.player.reset_to(Vector3(34.0, 0.0, 1.5))
	await _wait_physics(10)
	var r_hollow_n := await _walk_input(scene, ["move_up"], 90)
	var c_n := scene.player.get_last_slide_collision()
	var c_n_name := String(c_n.get_collider().get_path()) if c_n and c_n.get_collider() is Node else "none"
	var r_hollow_s := await _walk_input(scene, ["move_down"], 90)
	var c_s := scene.player.get_last_slide_collision()
	var c_s_name := String(c_s.get_collider().get_path()) if c_s and c_s.get_collider() is Node else "none"
	print("  [HOLLOW] n=%s (col=%s) s=%s (col=%s) trav=%s vel=%s" % [
		str(r_hollow_n.end_pos), c_n_name, str(r_hollow_s.end_pos), c_s_name,
		scene.player.traverse, str(scene.player.velocity)])
	_check(float(r_hollow_n.min_y) >= -0.20 and r_hollow_n.end_pos.z < -2.0 and float(r_hollow_s.min_y) >= -0.20 and r_hollow_s.end_pos.z > 0.5,
		"QuarryPit <-> QuarryHollow entrance passable both ways (n_z=%.2f, s_z=%.2f)" % [r_hollow_n.end_pos.z, r_hollow_s.end_pos.z])

	scene.player.reset_to(Vector3(52.0, 0.0, -18.5))
	await _wait_physics(10)
	var r_hi_s := await _walk_input(scene, ["move_down"], 70)
	var r_hi_n := await _walk_input(scene, ["move_up"], 70)
	_check(float(r_hi_s.min_y) >= -0.20 and r_hi_s.end_pos.z > -16.5 and float(r_hi_n.min_y) >= -0.20 and r_hi_n.end_pos.z < -18.0,
		"BiolumWetlands <-> CrystalHighlands passable both ways (s_z=%.2f, n_z=%.2f)" % [r_hi_s.end_pos.z, r_hi_n.end_pos.z])

	# --- 16. Rover driving through Frontier Gate into (0,0) and turning north across z=-3 ---
	scene.state.rover.unlocked = true
	scene.state.rover.position = Vector3(34.5, 0.0, 5.0)
	scene.state.rover.yaw = PI * 0.5 # Facing East (+X)
	scene.rover_ctl.apply_world()
	scene.player.reset_to(Vector3(34.5, 0.0, 6.2))
	await _wait_physics(8)
	scene.rover_ctl.board()
	await _wait_physics(4)
	Input.action_press("move_up")
	var rover_min_y := scene.rover_ctl.body.global_position.y
	for _t in range(90):
		await physics_frame
		rover_min_y = minf(rover_min_y, scene.rover_ctl.body.global_position.y)
	Input.action_release("move_up")
	var rv_pos_e := scene.rover_ctl.body.global_position
	# Now park inside (0,0) facing North (-Z) and drive across z=-3 seam!
	scene.rover_ctl.body.global_position = Vector3(40.0, 0.0, 0.5)
	scene.rover_ctl.body.rotation = Vector3(0.0, PI, 0.0) # Facing North (-Z)
	await _wait_physics(4)
	Input.action_press("move_up")
	for _t in range(90):
		await physics_frame
		rover_min_y = minf(rover_min_y, scene.rover_ctl.body.global_position.y)
	Input.action_release("move_up")
	var rv_pos_n := scene.rover_ctl.body.global_position
	scene.rover_ctl.try_exit()
	await _wait_physics(4)
	_check(rover_min_y >= -0.25 and rv_pos_e.x > 37.0 and rv_pos_n.z < -3.5,
		"Rover drives through Gate (x=%.2f) and across (0,0)->(0,-1) north seam (z=%.2f, min_y=%.3f)" % [
			rv_pos_e.x, rv_pos_n.z, rover_min_y])

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("----------------------------------------")
	print("HOTFIX FLOOR & MINIMAP QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)
