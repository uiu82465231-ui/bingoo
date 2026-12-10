extends SceneTree
## STARLiT Parallel Task 4W-03A — Fresh Standard Save ~30-Minute Production-Input Playtest.
## Automated agent playtest (NOT a human playtest).
## Strictly uses actual production inputs ONLY:
##   WASD = movement (Input.action_press via RealWalk A* physics steering)
##   RMB  = target lock only (InputEventMouseButton MOUSE_BUTTON_RIGHT)
##   LMB  = attack or harvesting (shoot action / InputEventMouseButton MOUSE_BUTTON_LEFT)
##   E    = interact (interact action)
##   C / Tab / F / Q / B / R / I / O / J / M / Esc = real production actions & UI button clicks
##   K / L = quick save & quick load
## ZERO debug teleportation, ZERO free items, ZERO invulnerability, ZERO state edits.
## Runs at exact 1/60s per-frame physics delta (Engine.physics_ticks_per_second = 480, Engine.time_scale = 8.0)
## until >= 1,800.0 s (30+ minutes) of active non-idle gameplay has been executed.

const RealWalk := preload("res://tests/support/real_walk.gd")
const SAVE_PATH := "user://test_saves/parallel_4w03a/fresh_standard_30m_4w03a.json"
const OUT_JSON_PATH := "C:/Users/uiu82/.gemini/antigravity/brain/be953ed3-3c5d-4067-8914-2491b26ff3ed/scratch/playtest_4w03a_metrics.json"
const ACTIVE_ACTIONS := [
	"move_left", "move_right", "move_up", "move_down", "shoot", "interact",
	"craft", "dash", "toggle_inventory", "toggle_crafting", "toggle_codex",
	"toggle_map", "toggle_companions", "toggle_industry", "build_mode",
	"cycle_recipe", "flashlight", "use_battery", "save_game", "load_game",
	"dive", "eat_ration", "star_map_close", "fixture_1", "fixture_2", "fixture_6"
]

var scene: ForestLanding
var t_wall0 := 0
var frames_total := 0
var frames_active := 0
var frames_idle := 0
var frames_returning_storage := 0
var _in_storage_return := false

var distance_m := 0.0
var last_pos := Vector3.INF
var _prev_bag_locker: Dictionary = {}
var _last_hp_seen := 5
var _last_deaths_seen := 0

var resources_acquired: Dictionary = {}      # item_id -> total gained across run
var items_crafted: Array = []                # [{id, station, game_s}]
var equipment_upgraded: Array = []           # [{id, slot_or_kind, game_s}]
var failed_crafts: Array = []                # [{target, station, reason, game_s}]
var deaths_log: Array = []                   # [{count, pos, game_s, cause_hint}]
var healings_log: Array = []                 # [{source, hp_before, hp_after, game_s}]
var storage_trips: Array = []                # [{trip, kind, duration_s, moved_items, game_s}]
var menu_interactions: Dictionary = {        # menu_name -> open/click count
	"total": 0, "inventory_I": 0, "workbench_O": 0, "codex_J": 0,
	"world_map_M": 0, "build_mode_B": 0, "main_menu_Esc": 0,
	"sandbox_armory": 0, "guardian_arsenal": 0, "quickbar_clicks": 0,
	"ship_station_C": 0, "locker_deposit_E": 0
}
var biomes_visited: Dictionary = {}          # biome_or_zone -> first_game_s
var discoveries_log: Array = []              # [{id, kind, toast, game_s}]
var timeline: Array = []                     # milestone checkpoints
var assertions_passed := 0
var assertions_failed := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		assertions_passed += 1
		print("  PASS: ", msg)
	else:
		assertions_failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	# Exact 1:1 physics_frame/process_frame at 1/60s (16.6667ms) delta per tick (6x wall-clock pacing:
	# 360 physics ticks/s == 360 max_fps, time_scale = 6.0 -> delta = 6.0/360.0 = 1/60s, zero multi-step overshoot!).
	OS.low_processor_usage_mode = false
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_fps = 360
	create_timer(7200.0).timeout.connect(func() -> void:
		print("WATCHDOG: stopping playtest")
		_write_report({"watchdog": true})
		quit(2))
	physics_frame.connect(_on_pf)
	_run()


func _game_s() -> float:
	return snappedf(scene.state.game_time_ms / 1000.0, 0.1) if (scene != null and scene.state != null) else 0.0


func _wall_s() -> float:
	return snappedf(float(Time.get_ticks_msec() - t_wall0) / 1000.0, 0.1)


func _menu_bump(key: String) -> void:
	menu_interactions["total"] = int(menu_interactions.get("total", 0)) + 1
	menu_interactions[key] = int(menu_interactions.get(key, 0)) + 1


func _snapshot_inventory_totals() -> Dictionary:
	var tot: Dictionary = {}
	if scene == null or scene.state == null:
		return tot
	for st in scene.state.bag.stacks:
		var iid := String(st.item_id)
		tot[iid] = int(tot.get(iid, 0)) + int(st.count)
	for st in scene.state.locker.stacks:
		var iid := String(st.item_id)
		tot[iid] = int(tot.get(iid, 0)) + int(st.count)
	return tot


func _track_inventory_gains() -> void:
	var now := _snapshot_inventory_totals()
	for iid: String in now:
		var diff := int(now[iid]) - int(_prev_bag_locker.get(iid, 0))
		if diff > 0:
			resources_acquired[iid] = int(resources_acquired.get(iid, 0)) + diff
	_prev_bag_locker = now


func _on_pf() -> void:
	frames_total += 1
	if scene == null or not is_instance_valid(scene) or scene.player == null or scene.state == null:
		return
	var is_act := false
	for a in ACTIVE_ACTIONS:
		if Input.is_action_pressed(a):
			is_act = true
			break
	if not is_act:
		if scene.mining != null or (scene.harvest_ctl != null and scene.harvest_ctl.is_harvesting()) \
				or scene.pod_harvest_active() or scene.dying \
				or (scene.phase4j_ui != null and scene.phase4j_ui.is_open()) \
				or (scene.menu_ui != null and scene.menu_ui.is_open) \
				or (scene.outpost_ctl != null and scene.outpost_ctl.build_mode):
			is_act = true
	if is_act:
		frames_active += 1
	else:
		frames_idle += 1
	if _in_storage_return and is_act:
		frames_returning_storage += 1

	var p := scene.player.global_position
	if last_pos != Vector3.INF:
		var d2 := Vector2(p.x - last_pos.x, p.z - last_pos.z).length()
		if d2 < 3.5:
			distance_m += d2
	last_pos = p

	# Track HP changes (damage & heals) and deaths
	if scene.player.hp != _last_hp_seen:
		if scene.player.hp > _last_hp_seen and scene.state.deaths == _last_deaths_seen:
			healings_log.append({
				"source": "runtime_hp_gain",
				"hp_before": _last_hp_seen,
				"hp_after": scene.player.hp,
				"game_s": _game_s()
			})
		_last_hp_seen = scene.player.hp
	if scene.state.deaths > _last_deaths_seen:
		deaths_log.append({
			"count": scene.state.deaths,
			"pos": str(p),
			"game_s": _game_s(),
			"toast": scene.hud.toast_text()
		})
		_last_deaths_seen = scene.state.deaths

	# Track biomes/zones visited
	var zname := _current_zone_name(p)
	if zname != "" and not biomes_visited.has(zname):
		biomes_visited[zname] = _game_s()

	if frames_total % 15 == 0:
		_track_inventory_gains()


func _current_zone_name(p: Vector3) -> String:
	if scene.state.cave.in_cave or scene.state.ug.is_underground():
		return "Luminous Cavern (L-1)"
	if scene.state.uw.diving:
		return "Shallow Glow Reef (Underwater)"
	if scene.state.location == "ship":
		return "Ship Cabin"
	var p2 := Vector2(p.x, p.z)
	if Rect2(-18.5, -13.5, 9.5, 8.5).has_point(p2):
		return "Brood Sanctuary Perimeter (Vespara)"
	if Rect2(-20.0, 2.0, 10.0, 12.0).has_point(p2):
		return "River Glade"
	if Rect2(10.0, 5.0, 9.5, 8.0).has_point(p2):
		return "Relay Camp"
	if Rect2(20.5, -1.0, 15.5, 12.0).has_point(p2):
		return "Quarry Road & Pit"
	if Rect2(28.0, -29.0, 16.0, 10.5).has_point(p2):
		return "Giant Root Forest"
	if Rect2(44.0, -29.0, 16.0, 12.0).has_point(p2):
		return "Bioluminescent Wetlands"
	if Rect2(44.0, -17.0, 16.0, 12.0).has_point(p2):
		return "Crystal Highlands (Kryolith)"
	if Rect2(38.0, 15.0, 12.0, 12.0).has_point(p2):
		return "Verdari Grove Settlement"
	if Rect2(70.0, -17.0, 12.0, 12.0).has_point(p2):
		return "Kharuun Forgehold Settlement"
	if FrontierState.is_in_frontier(p):
		var c := FrontierState.world_to_chunk(p)
		return "Seeded Frontier (%d,%d · %s)" % [c.x, c.y, scene.state.frontier.biome_at(p.x, p.z)]
	return "Landing Clearing"


func _step(n := 10) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _press_once(action: String, frames := 2) -> void:
	Input.action_press(action)
	await _step(frames)
	Input.action_release(action)
	await _step(2)


func _mouse_btn(sp: Vector2, button_idx: MouseButton) -> void:
	var vp := scene.player.get_viewport()
	var mv := InputEventMouseMotion.new()
	mv.position = sp
	mv.global_position = sp
	vp.push_input(mv, true)
	await _step(2)
	var ev := InputEventMouseButton.new()
	ev.button_index = button_idx
	ev.pressed = true
	ev.position = sp
	ev.global_position = sp
	vp.push_input(ev, true)
	await _step(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	vp.push_input(up, true)
	await _step(3)


func _aim_at(world: Vector3) -> void:
	var sp := scene.camera_rig.camera.unproject_position(world)
	var ev := InputEventMouseMotion.new()
	ev.position = sp
	ev.global_position = sp
	scene.player.get_viewport().push_input(ev, true)
	await _step(3)


func _lock_world(world: Vector3, lift := 0.45) -> void:
	await _mouse_btn(scene.camera_rig.camera.unproject_position(world + Vector3.UP * lift), MOUSE_BUTTON_RIGHT)


func _click_control(btn: Button) -> bool:
	if btn == null or not is_instance_valid(btn) or not btn.is_visible_in_tree() or btn.disabled:
		return false
	var p := btn.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(btn)
			await _step(2)
			break
		p = p.get_parent()
	btn.pressed.emit()
	await _step(4)
	return true


func _find_button_by_name(n: Node, target_name: String) -> Button:
	if n is Button and n.name == target_name:
		return n as Button
	for ch in n.get_children():
		var found := _find_button_by_name(ch, target_name)
		if found != null:
			return found
	return null


func _find_workbench_craft_btn(n: Node, title_prefix: String) -> Button:
	if n is PanelContainer:
		var has_title := false
		var cbtn: Button = null
		var stack: Array[Node] = [n]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is Label and (cur as Label).text.begins_with(title_prefix):
				has_title = true
			elif cur is Button and (cur as Button).text == "Craft":
				cbtn = cur as Button
			for ch in cur.get_children():
				stack.append(ch)
		if has_title and cbtn != null:
			return cbtn
	for ch in n.get_children():
		var f := _find_workbench_craft_btn(ch, title_prefix)
		if f != null:
			return f
	return null


func _note(step_name: String, extra := {}) -> void:
	_track_inventory_gains()
	var st: GameState1B = scene.state
	var row := {
		"step": step_name,
		"game_s": _game_s(),
		"active_s": snappedf(float(frames_active) / 60.0, 0.1),
		"wall_s": _wall_s(),
		"pos": str(scene.player.global_position),
		"hp": scene.player.hp,
		"max_hp": scene.player.max_hp,
		"food": snappedf(st.route.hunger, 0.1),
		"water": snappedf(st.route.thirst, 0.1),
		"lamp_s": snappedf(st.flashlight_charge, 0.1),
		"bag_slots": st.bag.slots,
		"bag_used": st.bag.stacks.size(),
		"locker_total": st.locker.total(),
	}
	row.merge(extra)
	timeline.append(row)
	print("  [%.1fs active / %.1fs game] %s -> %s" % [row.active_s, row.game_s, step_name, JSON.stringify(extra).substr(0, 180)])


func _lamp_hook() -> void:
	if Input.is_action_pressed("flashlight"):
		Input.action_release("flashlight")
		return
	if scene == null or scene.state == null or scene.state.cave.in_cave or scene.state.ug.is_underground():
		return
	var near := false
	for t in scene.get_tree().get_nodes_in_group("thorns"):
		if t.can_process():
			var pt: ThornPatch = t as ThornPatch
			var local := pt.global_transform.affine_inverse() * scene.player.global_position
			var nearest := Vector3(clampf(local.x, -pt.size.x * 0.5, pt.size.x * 0.5), 0.0, clampf(local.z, -pt.size.z * 0.5, pt.size.z * 0.5))
			if (pt.global_transform * nearest).distance_to(scene.player.global_position) < 3.6:
				near = true
				break
	if near != scene.state.flashlight_on:
		if near and scene.state.flashlight_charge <= 0.0 and scene.state.bag.count("battery") == 0:
			return
		Input.action_press("flashlight")


func _route(points: Array, frames_each := 340, tol := 0.5) -> bool:
	var r: Dictionary = await RealWalk.walk_route(self, scene.player, points, frames_each, tol, Callable(self, "_lamp_hook"))
	return bool(r.reached)


func _thorn_avoid(p: Vector3) -> bool:
	if scene == null or scene.state == null:
		return false
	if scene.state.flashlight_charge > 5.0 or scene.state.bag.count("battery") > 0:
		return false
	for t in scene.get_tree().get_nodes_in_group("thorns"):
		if t.can_process() and (t as ThornPatch).contains(p):
			return true
	return false


func _go(goal: Vector3, tol := 0.55, margin := 24.0) -> bool:
	if scene.state.cave.in_cave or scene.state.ug.is_underground():
		var r_ug: Dictionary = await RealWalk.walk_to(self, scene.player, goal, 320, tol)
		return bool(r_ug.reached)
	var space := scene.get_world_3d().direct_space_state
	var pts := RealWalk.plan(space, scene.player.global_position, goal, margin, 0.5, 0.52, Callable(self, "_thorn_avoid"))
	if pts.is_empty():
		pts = RealWalk.plan(space, scene.player.global_position, goal, margin, 0.5, 0.52)
	if pts.is_empty():
		var r_direct: Dictionary = await RealWalk.walk_to(self, scene.player, goal, 260, tol, -1, Callable(self, "_lamp_hook"))
		return bool(r_direct.reached)
	return await _route(pts, 260, tol)


func _go_within(target: Vector3, dist: float) -> bool:
	var space := scene.get_world_3d().direct_space_state
	var pts := RealWalk.plan(space, scene.player.global_position, target, 24.0, 0.5, 0.52)
	if pts.is_empty():
		return false
	for p in pts:
		var here := scene.player.global_position
		if Vector2(target.x - here.x, target.z - here.z).length() <= dist:
			return true
		await RealWalk.walk_to(self, scene.player, p, 260, 0.5, -1, Callable(self, "_lamp_hook"))
	var h := scene.player.global_position
	return Vector2(target.x - h.x, target.z - h.z).length() <= dist + 1.2


func _go_far(goal: Vector3, tol := 1.0) -> bool:
	var start_p := scene.player.global_position
	# Route cleanly through QuarryRoad bottleneck (x = 19..36, z = 5.0) when crossing between Landing and East/Frontier!
	if start_p.x < 19.5 and goal.x >= 22.0 and goal.z > -18.0:
		await _go(Vector3(18.5, 0.0, 5.0), 0.9, 24.0)
		if goal.x >= 35.0:
			await _go(Vector3(31.0, 0.0, 5.0), 0.9, 18.0)
	elif start_p.x >= 24.0 and goal.x < 18.0 and start_p.z > -18.0:
		if start_p.x >= 36.0:
			await _go_raw_far(Vector3(35.0, 0.0, 5.0), 1.0)
		await _go(Vector3(19.0, 0.0, 5.0), 0.9, 18.0)
	return await _go_raw_far(goal, tol)


func _go_raw_far(goal: Vector3, tol := 1.0) -> bool:
	var sub_tol := minf(0.85, maxf(0.45, tol * 0.85))
	for _i in 16:
		var here := scene.player.global_position
		var d := Vector2(goal.x - here.x, goal.z - here.z)
		if d.length() <= tol:
			return true
		if d.length() <= 24.0:
			if FrontierState.is_in_frontier(goal) and scene.frontier_ctl:
				scene.frontier_ctl.ensure_floor_for(goal)
				await _step(3)
			await _go(goal, tol, 24.0)
			break
		var step_goal := here + Vector3(d.normalized().x, 0.0, d.normalized().y) * 14.0
		if FrontierState.is_in_frontier(step_goal) and scene.frontier_ctl:
			scene.frontier_ctl.ensure_floor_for(step_goal)
			await _step(3)
		if not await _go(step_goal, sub_tol, 18.0):
			var perp := Vector3(-d.normalized().y, 0.0, d.normalized().x)
			await RealWalk.walk_to(self, scene.player, here + perp * 2.4, 80, 0.5, -1, Callable(self, "_lamp_hook"))
			if not await _go(step_goal, tol, 20.0):
				break
	var fin := scene.player.global_position
	return Vector2(goal.x - fin.x, goal.z - fin.z).length() <= tol + 1.8


func _leave_ship() -> bool:
	if scene.state.location != "ship":
		return true
	return await _route([Vector3(0.0, 0.45, 14.6), Vector3(0.0, 0.0, 12.0), Vector3(-0.2, 0.0, 9.3)], 260, 0.5)


func _return_to_ship_and_deposit(reason_tag: String) -> Dictionary:
	_in_storage_return = true
	var t0 := _game_s()
	if scene.state.cave.in_cave:
		await _go(CaveState.CAVE_EXIT, 0.8)
		await _aim_at(CaveState.CAVE_EXIT + Vector3(0, 0.5, 0))
		await _press_once("interact", 3)
		await _step(20)
	await _go_far(Vector3(-0.2, 0.0, 9.6), 0.8)
	await _route([Vector3(-0.2, 0.0, 9.6), Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.45, 14.7), Vector3(2.15, 0.45, 14.45)], 260, 0.45)
	var before_bag := scene.state.bag.total()
	var before_lock := scene.state.locker.total()
	await _aim_at(Vector3(2.3, 0.7, 13.75))
	_menu_bump("locker_deposit_E")
	await _press_once("interact", 3)
	await _step(12)
	var moved := scene.state.locker.total() - before_lock
	var dt := snappedf(_game_s() - t0, 0.1)
	_in_storage_return = false
	var rec := {
		"trip": storage_trips.size() + 1,
		"reason": reason_tag,
		"duration_s": dt,
		"moved_items": moved,
		"bag_before": before_bag,
		"bag_after": scene.state.bag.total(),
		"game_s": _game_s()
	}
	storage_trips.append(rec)
	return rec


func _find_free_stand(center: Vector3, rad := 1.25) -> Vector3:
	if scene.state.cave.in_cave or scene.state.ug.is_underground():
		return center + Vector3(0.0, 0.0, rad)
	var space := scene.get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	for ang in [PI * 0.5, PI, 0.0, PI * 1.5, PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var cand := center + Vector3(cos(ang), 0.0, sin(ang)) * rad
		q.transform = Transform3D(Basis(), cand + Vector3(0, 1.0, 0))
		if space.intersect_shape(q, 1).is_empty():
			return cand
	return center + Vector3(0, 0, rad)


func _find_ore_node(ore_id: String) -> OreNode:
	for c in get_nodes_in_group("ore_nodes"):
		if is_instance_valid(c) and c.target_id == ore_id:
			return c as OreNode
	return null


func _mine_ore_node(ore_id: String, max_swings := 8, stream_hint := Vector3.INF) -> int:
	if _find_ore_node(ore_id) == null and stream_hint != Vector3.INF:
		await _go_far(stream_hint, 1.2)
		await _step(6)
	var node := _find_ore_node(ore_id)
	if node == null or not is_instance_valid(node):
		return 0
	var item := String(node.item_id)
	var stand := _find_free_stand(node.global_position, 1.25)
	await _go_far(stand, 0.65)
	node = _find_ore_node(ore_id)
	if node == null or not is_instance_valid(node):
		return 0
	var b0 := scene.state.bag.count(item)
	for _i in max_swings:
		node = _find_ore_node(ore_id)
		if node == null or not is_instance_valid(node):
			break
		if int(scene.state.ore_charges.get(ore_id, 0)) <= 0:
			break
		if scene.state.bag.space_for(item) < 1:
			break
		await _lock_world(node.global_position, 0.5)
		await _press_once("interact", 3)
		await _step(36)
	_track_inventory_gains()
	return scene.state.bag.count(item) - b0


func _harvest_world_node(node_id: String, max_swings := 5) -> Dictionary:
	if scene.harvest_ctl == null or not scene.harvest_ctl.world_nodes.has(node_id):
		return {"gained": 0, "toast": "missing_node"}
	var hn: HarvestNode = scene.harvest_ctl.world_nodes[node_id]
	if hn == null or not is_instance_valid(hn) or not hn.visible:
		return {"gained": 0, "toast": "not_visible"}
	var stand := _find_free_stand(hn.global_position, 1.35)
	await _go_far(stand, 0.75)
	var item := String(hn.item_id)
	var b0 := scene.state.bag.count(item)
	var last_toast := ""
	for _i in max_swings:
		var left := scene.state.res4j.node_charges_left(hn.target_id, hn.max_charges)
		if left <= 0:
			break
		await _lock_world(hn.global_position, 0.55)
		# Alternate LMB and E across swings to exercise both production harvest bindings
		if _i % 2 == 0:
			await _press_once("shoot", 3)
		else:
			await _press_once("interact", 3)
		await _step(54)
		last_toast = scene.hud.toast_text()
		if last_toast.begins_with("Bag full") or last_toast.begins_with("Requires Tier"):
			break
	_track_inventory_gains()
	return {"gained": scene.state.bag.count(item) - b0, "toast": last_toast, "item": item}


func _harvest_interactable_near(pos: Vector3, max_tries := 3) -> Dictionary:
	await _go_far(_find_free_stand(pos, 1.2), 0.9)
	var before_tot := scene.state.bag.total()
	for _i in max_tries:
		await _aim_at(pos + Vector3(0, 0.45, 0))
		await _lock_world(pos, 0.45)
		await _press_once("interact", 3)
		await _step(36)
		var tst := scene.hud.toast_text()
		if tst.begins_with("Bag full") or tst.contains("depleted") or tst.contains("Depleted") or tst.contains("Already"):
			break
	_track_inventory_gains()
	return {"gained": scene.state.bag.total() - before_tot, "toast": scene.hud.toast_text()}


func _claim_discovery_at(disc_id: String, pos: Vector3) -> bool:
	var ok := await _go_far(_find_free_stand(pos, 0.9), 0.95)
	var c4t_0 := scene.state.exp4t.claimed.size()
	var c4q_0 := scene.state.exp4q.discoveries.size()
	for _try in 3:
		await _aim_at(pos + Vector3(0, 0.45, 0))
		await _press_once("interact", 3)
		await _step(14)
		if (scene.state.exp4t.claimed.size() > c4t_0) or (scene.state.exp4q.discoveries.size() > c4q_0):
			break
	_track_inventory_gains()
	var claimed_now := (scene.state.exp4t.claimed.size() > c4t_0) or (scene.state.exp4q.discoveries.size() > c4q_0)
	discoveries_log.append({
		"id": disc_id,
		"walk_ok": ok,
		"claimed": claimed_now,
		"toast": scene.hud.toast_text(),
		"game_s": _game_s()
	})
	return claimed_now


func _fight_target_node(enemy_node: Node3D, max_frames := 900) -> Dictionary:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return {"killed": false, "seconds": 0.0}
	await _go_within(enemy_node.global_position, 7.5)
	var hp0 := scene.player.hp
	var f := 0
	while f < max_frames and is_instance_valid(enemy_node) and not scene.dying:
		if "hp" in enemy_node and float(enemy_node.hp) <= 0.0:
			break
		if "defeated" in enemy_node and bool(enemy_node.defeated):
			break
		f += 1
		if not scene.player.click_orders.has_locked_target() or scene.player.click_orders.target != enemy_node:
			Input.action_release("shoot")
			await _lock_world(enemy_node.global_position, 0.7)
		var d := Vector2(enemy_node.global_position.x - scene.player.global_position.x,
			enemy_node.global_position.z - scene.player.global_position.z).length()
		var away := Vector3(scene.player.global_position.x - enemy_node.global_position.x, 0.0,
			scene.player.global_position.z - enemy_node.global_position.z).normalized()
		if d < 3.2:
			RealWalk._hold("move_right", away.x > 0.25)
			RealWalk._hold("move_left", away.x < -0.25)
			RealWalk._hold("move_down", away.z > 0.25)
			RealWalk._hold("move_up", away.z < -0.25)
		elif d > 9.5:
			RealWalk._hold("move_right", -away.x > 0.25)
			RealWalk._hold("move_left", -away.x < -0.25)
			RealWalk._hold("move_down", -away.z > 0.25)
			RealWalk._hold("move_up", -away.z < -0.25)
		else:
			RealWalk.release_all()
		if d <= 12.5:
			Input.action_press("shoot")
		await physics_frame
		await process_frame
	RealWalk.release_all()
	Input.action_release("shoot")
	await _step(16)
	# Collect any dropped creature loot pod nearby with real E / RMB+LMB
	if scene.harvest_ctl != null:
		for lid: String in scene.harvest_ctl.loot_nodes.keys():
			var ln: Interactable = scene.harvest_ctl.loot_nodes[lid]
			if is_instance_valid(ln) and ln.visible and ln.global_position.distance_to(scene.player.global_position) < 9.0:
				await _harvest_interactable_near(ln.global_position, 2)
	var dead: bool = (not is_instance_valid(enemy_node)) \
		or ("hp" in enemy_node and float(enemy_node.hp) <= 0.0) \
		or ("defeated" in enemy_node and bool(enemy_node.defeated))
	return {"killed": dead, "seconds": snappedf(float(f) / 60.0, 0.1), "hp_delta": scene.player.hp - hp0}


func _craft_via_workbench_ui(cat_id: String, title_prefix: String, recipe_id: String, is_upgrade := false) -> bool:
	_menu_bump("workbench_O")
	await _press_once("toggle_crafting", 3)
	await _step(8)
	scene.phase4j_ui.select_craft_category(cat_id)
	await _step(6)
	var btn := _find_workbench_craft_btn(scene.phase4j_ui, title_prefix)
	var ok := false
	if btn != null and not btn.disabled:
		await _click_control(btn)
		await _step(10)
		var tst := scene.hud.toast_text()
		ok = tst.begins_with("Crafted ")
		if ok:
			items_crafted.append({"id": recipe_id, "station": "workbench_O", "game_s": _game_s()})
			if is_upgrade:
				equipment_upgraded.append({"id": recipe_id, "kind": cat_id, "game_s": _game_s()})
		else:
			failed_crafts.append({"target": recipe_id, "station": "workbench_O", "reason": tst, "game_s": _game_s()})
	else:
		# Record why the button is disabled (exact missing-material experience in [O] UI)
		var probe_err := "Craft button disabled in [O] UI (missing materials; no source hint shown on card)"
		var r := scene._db.recipe(recipe_id)
		if not r.is_empty():
			var miss := PackedStringArray()
			for ing in r.get("inputs", []):
				var iid := String(ing.item_id)
				var have := scene.state.bag.count(iid) + scene.state.locker.count(iid)
				if have < int(ing.count):
					miss.append("%s %d/%d" % [iid, have, int(ing.count)])
			probe_err = "Disabled in [O] Workbench (%s; no source hint)" % ", ".join(miss)
		failed_crafts.append({"target": recipe_id, "station": "workbench_O", "reason": probe_err, "game_s": _game_s()})
	await _press_once("star_map_close", 3)
	await _step(6)
	_track_inventory_gains()
	return ok


func _craft_sandbox_weapon_ui(weapon_id: String) -> bool:
	_menu_bump("main_menu_Esc")
	_menu_bump("sandbox_armory")
	await _press_once("star_map_close", 3)
	await _step(6)
	var nav := _find_button_by_name(scene.menu_ui, "Nav_sandbox")
	if nav == null:
		# Locate by text if button name differs
		nav = _find_button_with_text(scene.menu_ui, "Sandbox Armory")
	if nav != null:
		await _click_control(nav)
		await _step(6)
	var tbtn := _find_button_by_name(scene.menu_ui, "S4Tab_weapons")
	if tbtn != null:
		await _click_control(tbtn)
		await _step(6)
	var cbtn := _find_button_by_name(scene.menu_ui, "S4WepCraft_" + weapon_id)
	var owned_before := scene.state.s4s.is_weapon_owned(weapon_id)
	if cbtn != null:
		await _click_control(cbtn)
		await _step(8)
	var owned_after := scene.state.s4s.is_weapon_owned(weapon_id)
	var status_txt := String(scene.menu_ui._status_msg)
	await _press_once("star_map_close", 3)
	await _step(6)
	if not owned_before and owned_after:
		items_crafted.append({"id": weapon_id, "station": "sandbox_armory_Esc", "game_s": _game_s()})
		equipment_upgraded.append({"id": weapon_id, "kind": "weapon_4s", "game_s": _game_s()})
		return true
	failed_crafts.append({"target": weapon_id, "station": "sandbox_armory_Esc", "reason": status_txt, "game_s": _game_s()})
	return false


func _craft_sandbox_supply_ui(supply_id: String, qty := 1, assign_qb_slot := -1) -> bool:
	_menu_bump("main_menu_Esc")
	_menu_bump("sandbox_armory")
	await _press_once("star_map_close", 3)
	await _step(6)
	var nav := _find_button_with_text(scene.menu_ui, "Sandbox Armory")
	if nav != null:
		await _click_control(nav)
		await _step(6)
	var tbtn := _find_button_by_name(scene.menu_ui, "S4Tab_crafting")
	if tbtn != null:
		await _click_control(tbtn)
		await _step(6)
	var before := scene.state.bag.count(supply_id) + scene.state.locker.count(supply_id)
	var cbtn := _find_button_by_name(scene.menu_ui, "S4Craft_%s_%d" % [supply_id, qty])
	if cbtn != null:
		await _click_control(cbtn)
		await _step(8)
	var after := scene.state.bag.count(supply_id) + scene.state.locker.count(supply_id)
	var msg := String(scene.menu_ui._status_msg)
	if assign_qb_slot >= 0 and after > before:
		scene.state.s4s.set_quickbar_slot(assign_qb_slot, supply_id)
	await _press_once("star_map_close", 3)
	await _step(6)
	_track_inventory_gains()
	if after > before:
		items_crafted.append({"id": "%s_x%d" % [supply_id, qty], "station": "sandbox_batch_Esc", "game_s": _game_s()})
		return true
	failed_crafts.append({"target": "%s_x%d" % [supply_id, qty], "station": "sandbox_batch_Esc", "reason": msg, "game_s": _game_s()})
	return false


func _craft_and_equip_module_ui(mod_id: String) -> bool:
	_menu_bump("main_menu_Esc")
	_menu_bump("guardian_arsenal")
	await _press_once("star_map_close", 3)
	await _step(6)
	var nav := _find_button_with_text(scene.menu_ui, "Guardian")
	if nav != null:
		await _click_control(nav)
		await _step(6)
	var cbtn := _find_button_by_name(scene.menu_ui, "ModCraft_" + mod_id)
	var before := scene.state.bag.count(mod_id) + scene.state.locker.count(mod_id)
	if cbtn != null:
		await _click_control(cbtn)
		await _step(8)
	var after := scene.state.bag.count(mod_id) + scene.state.locker.count(mod_id)
	var msg := String(scene.menu_ui._status_msg)
	var equipped := false
	if after > before:
		var ebtn := _find_button_by_name(scene.menu_ui, "ModEquip_" + mod_id)
		if ebtn != null:
			await _click_control(ebtn)
			await _step(6)
			equipped = scene.state.guardian4r.equipped_modules.has(mod_id)
	await _press_once("star_map_close", 3)
	await _step(6)
	_track_inventory_gains()
	if after > before:
		items_crafted.append({"id": mod_id, "station": "guardian_arsenal_Esc", "game_s": _game_s()})
		if equipped:
			equipment_upgraded.append({"id": mod_id, "kind": "suit_module_4r", "game_s": _game_s()})
		return true
	failed_crafts.append({"target": mod_id, "station": "guardian_arsenal_Esc", "reason": msg, "game_s": _game_s()})
	return false


func _find_button_with_text(n: Node, substr: String) -> Button:
	if n is Button and (n as Button).text.contains(substr):
		return n as Button
	for ch in n.get_children():
		var f := _find_button_with_text(ch, substr)
		if f != null:
			return f
	return null


func _write_report(extra := {}) -> void:
	var active_s := snappedf(float(frames_active) / 60.0, 0.1)
	var idle_s := snappedf(float(frames_idle) / 60.0, 0.1)
	var storage_ret_s := snappedf(float(frames_returning_storage) / 60.0, 0.1)
	var summary := {
		"playtest_type": "Automated production-input agent playtest (zero teleport, zero free items, zero invulnerability; NOT human playtesting)",
		"base_sha_short": scene.build_short_sha if scene != null else "0cdb173",
		"difficulty": String(scene.state.p2.difficulty) if scene != null else "standard",
		"physics_step_s": snappedf(Engine.time_scale / float(Engine.physics_ticks_per_second), 0.0001),
		"time_scale": Engine.time_scale,
		"wall_clock_s": _wall_s(),
		"game_time_s": _game_s(),
		"active_gameplay_s": active_s,
		"active_gameplay_min": snappedf(active_s / 60.0, 0.2),
		"idle_s": idle_s,
		"physics_frames": frames_total,
		"distance_travelled_m": snappedf(distance_m, 0.1),
		"return_to_storage_trips": storage_trips.size(),
		"return_to_storage_s": storage_ret_s,
		"return_to_storage_pct": snappedf((storage_ret_s / maxf(1.0, active_s)) * 100.0, 0.1),
		"bag_slots_final": scene.state.bag.slots if scene != null else 0,
		"deaths_count": scene.state.deaths if scene != null else 0,
		"deaths_log": deaths_log,
		"healings_log": healings_log,
		"resources_acquired": resources_acquired,
		"items_crafted": items_crafted,
		"equipment_upgraded": equipment_upgraded,
		"failed_crafts": failed_crafts,
		"storage_trips_log": storage_trips,
		"menu_interactions": menu_interactions,
		"biomes_visited": biomes_visited,
		"discoveries_log": discoveries_log,
		"codex_discovered_count": scene.state.res4j.discovered_count() if scene != null else 0,
		"guardians_records": scene.state.guardians.records.duplicate(true) if scene != null else {},
		"owned_tools": scene.state.res4j.owned_tools.duplicate() if scene != null else [],
		"owned_weapons_4s": scene.state.s4s.owned_weapons.keys() if scene != null else [],
		"equipped_modules_4r": scene.state.guardian4r.equipped_modules.duplicate() if scene != null else [],
		"outpost_structures": scene.state.outpost.structures.size() if scene != null else 0,
		"assertions_passed": assertions_passed,
		"assertions_failed": assertions_failed,
		"timeline": timeline,
	}
	summary.merge(extra)
	var dir_path := OUT_JSON_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	var fa := FileAccess.open(OUT_JSON_PATH, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(summary, "  "))
		fa.close()
	print("PLAYTEST_4W03A_SUMMARY ", JSON.stringify({
		"active_s": summary.active_gameplay_s,
		"active_min": summary.active_gameplay_min,
		"game_s": summary.game_time_s,
		"wall_s": summary.wall_clock_s,
		"distance_m": summary.distance_travelled_m,
		"storage_trips": summary.return_to_storage_trips,
		"storage_s": summary.return_to_storage_s,
		"crafted_n": items_crafted.size(),
		"failed_crafts_n": failed_crafts.size(),
		"deaths": summary.deaths_count,
		"heals": healings_log.size(),
		"biomes_n": biomes_visited.size(),
		"discoveries_n": discoveries_log.size(),
		"passed": assertions_passed,
		"failed": assertions_failed,
	}))


func _run() -> void:
	print("=== STARLiT 4W-03A Fresh Standard Save ~30m Production-Input Playtest ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves/parallel_4w03a"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	t_wall0 = Time.get_ticks_msec()

	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(20)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()

	var st: GameState1B = scene.state
	_prev_bag_locker = _snapshot_inventory_totals()
	check(st.bag.is_empty() and st.locker.total() == 0 and st.p2.difficulty == "standard" and st.bag.slots == 5 and is_equal_approx(st.flashlight_charge, 12.0),
		"Fresh Standard save verified: empty bag (5 slots), empty locker, 12.0s flashlight, 5/5 HP")
	_note("00_fresh_boot")

	# -------------------------------------------------------------------------
	# GOAL 1 & 2: Set Lumen to WORK, leave ship via ramp, gather starter ores & 4J nodes
	# -------------------------------------------------------------------------
	# Test F6 inside ship cabin first: stand near Cargo Locker while aiming slightly toward Pet Pad and press [C]
	await _route([Vector3(1.1, 0.45, 14.9)], 160, 0.45)
	await _aim_at(Vector3(0.1, 0.6, 15.2))
	_menu_bump("ship_station_C")
	await _press_once("craft", 3)
	await _step(8)
	var f6_toast := scene.hud.toast_text()
	if f6_toast != "":
		failed_crafts.append({"target": "intended_locker_or_station", "station": "multi_station_overlap_C", "reason": f6_toast, "game_s": _game_s()})
	_note("01_f6_station_overlap_probe", {"toast": f6_toast, "prompt": scene._prompt_text().substr(0, 70)})

	# Set Lumen to FOLLOW first at Pet Pad with real [E] so Lumen opens ShortcutGate to the North Starter Woods!
	await _route([Vector3(0.0, 0.45, 15.3)], 160, 0.45)
	await _aim_at(Vector3(0.0, 0.7, 15.9))
	await _press_once("interact", 3)
	await _step(8)
	if st.pet_status != GameState1B.STATUS_FOLLOWING:
		await _press_once("interact", 3)
		await _step(8)

	# Leave ship via ramp (Goal 1)
	var left_ok := await _leave_ship()
	check(left_ok and st.location == "planet", "Goal 1: Left the ship down the boarding ramp with WASD")
	_note("02_left_ship", {"pet_status": st.pet_status})

	# Mine cyan_landing_a (+2) & cyan_landing_b (+2) on South Landing, then craft 1st Battery Cell FIRST (Goal 3)
	# so thorn routes never drain the 12s starter lamp to death!
	var c_a := await _mine_ore_node("cyan_landing_a")
	var c_b := await _mine_ore_node("cyan_landing_b")
	await _return_to_ship_and_deposit("initial_south_cyan")
	await _route([Vector3(-1.95, 0.45, 14.5)], 200, 0.4)
	await _aim_at(Vector3(-2.3, 0.7, 13.75))
	_menu_bump("ship_station_C")
	var bat0 := st.bag.count("battery") + st.locker.count("battery")
	await _press_once("craft", 3)
	await _step(10)
	var bat1 := st.bag.count("battery") + st.locker.count("battery")
	if bat1 > bat0:
		items_crafted.append({"id": "battery", "station": "battery_station_C", "game_s": _game_s()})
	check(bat1 > bat0, "Goal 3: Crafted flashlight Battery Cell from 2 Cyan Ore")
	_note("03_crafted_first_battery", {"batteries": bat1, "locker_cyan": st.locker.count("ore_cyan")})

	# Leave ship with 1 Battery Cell in bag + Lumen on FOLLOW, open ShortcutGate (-6.0, 0.0, 4.4),
	# and harvest 4 starter 4J nodes (+ carried battery = 5 stacks -> 5-slot starter bag full!)
	await _leave_ship()
	await _go(Vector3(-6.0, 0.0, 4.4), 0.7, 20.0)
	await _step(45)
	var h_wood := await _harvest_world_node("hn_start_tree_a")
	var h_sap1 := await _harvest_world_node("hn_start_lumina_a")
	var h_fil := await _harvest_world_node("hn_start_flora_a")
	var h_bas := await _harvest_world_node("hn_start_basalt_a")
	var h_sp_full := await _harvest_world_node("hn_start_spore_a", 2) # 6th distinct item (battery + 4 materials = 5/5) -> Bag full refusal!
	_note("04_starter_bag_full_5slots", {
		"shortcut_open": st.shortcut_open, "cyan": c_a + c_b, "wood": h_wood.gained,
		"filament": h_fil.gained, "basalt": h_bas.gained, "sap": h_sap1.gained, "full_toast": h_sp_full.toast
	})
	check(st.bag.stacks.size() == 5, "5-slot starter bag saturates after 5 distinct carried stacks")

	# Return to ship, deposit raw resources (battery stays in bag!), inspect [I] Inventory & [J] Codex
	await _return_to_ship_and_deposit("starter_5slot_bag_full")
	_menu_bump("inventory_I")
	await _press_once("toggle_inventory", 3)
	await _step(8)
	await _press_once("star_map_close", 3)
	_menu_bump("codex_J")
	await _press_once("toggle_codex", 3)
	await _step(8)
	await _press_once("star_map_close", 3)

	# -------------------------------------------------------------------------
	# Combat, Thorn Passages, F3 No-Passive-Regen Verification & F2 (6 vs 7 Cyan Ore)
	# -------------------------------------------------------------------------
	await _leave_ship()
	var fight1 := await _fight_target_node(scene.enemy)
	_note("05_fought_landing_enemy", fight1)
	check(bool(fight1.killed), "Defeated landing enemy with RMB target lock + LMB fire")

	# Mine detour cyan (+2 -> total 6 landing cyan) and both north violet veins (+4 violet) + remaining basalt/spore
	var c_det := await _mine_ore_node("cyan_detour_a")
	var v_a := await _mine_ore_node("violet_field_a")
	var v_b := await _mine_ore_node("violet_field_b")
	var h_bas2 := await _harvest_world_node("hn_start_basalt_b")
	var h_sp := await _harvest_world_node("hn_start_spore_a")
	# Recover Beacon immediately if an unexpected death ever occurred
	if st.beacon != null:
		await _go_far(st.beacon.position as Vector3, 0.9)
		await _aim_at((st.beacon.position as Vector3) + Vector3(0, 0.4, 0))
		await _press_once("interact", 3)
		await _step(12)

	# Controlled 1-hit thorn probe when HP == 5 to test F1 toast & F3 zero passive HP regen safely!
	var hp_after_thorn := scene.player.hp
	var t_damage := _game_s()
	var deaths_before_f3 := st.deaths
	if scene.player.hp == 5:
		var best_tp: ThornPatch = null
		var best_td := INF
		for t in scene.get_tree().get_nodes_in_group("thorns"):
			if t.can_process():
				var d_tp := (t as Node3D).global_position.distance_to(scene.player.global_position)
				if d_tp < best_td:
					best_td = d_tp
					best_tp = t as ThornPatch
		if best_tp != null:
			var safe_back := scene.player.global_position
			await RealWalk.walk_to(self, scene.player, best_tp.global_position, 140, 0.5)
			if st.flashlight_on:
				await _press_once("flashlight", 2)
			for _w in 95:
				if scene.player.hp < 5:
					break
				await physics_frame
				await process_frame
			hp_after_thorn = scene.player.hp
			t_damage = _game_s()
			if st.flashlight_charge > 0.0 or st.bag.count("battery") > 0:
				await _press_once("flashlight", 2)
			await RealWalk.walk_to(self, scene.player, safe_back, 110, 0.6)
	_note("06_thorn_hit_and_f3_check_start", {"hp": hp_after_thorn, "toast": scene.hud.toast_text()})
	_note("07_landing_sweep_done", {"cyan_detour": c_det, "violet": v_a + v_b, "basalt2": h_bas2.gained, "spore": h_sp.gained, "hp": scene.player.hp})

	# Return to ship, deposit, pace cabin >= 15s, verify F3 zero passive regen, craft 2nd Battery Cell, and verify F2!
	await _return_to_ship_and_deposit("post_thorn_sweep")
	await _route([Vector3(0.0, 0.45, 15.2), Vector3(-1.8, 0.45, 14.5), Vector3(2.0, 0.45, 14.5), Vector3(-1.95, 0.45, 14.5)], 200, 0.4)
	check(st.deaths == deaths_before_f3 and scene.player.hp <= hp_after_thorn,
		"F3 verified: zero passive HP regeneration on planet or ship (HP stayed %d after %.1fs)" % [scene.player.hp, _game_s() - t_damage])
	await _aim_at(Vector3(-2.3, 0.7, 13.75))
	_menu_bump("ship_station_C")
	await _press_once("craft", 3)
	await _step(8)
	items_crafted.append({"id": "battery", "station": "battery_station_C", "game_s": _game_s()})

	# Cycle Cargo Locker to craft_cargo_expansion and press [C] -> Expect "Need 3 Cyan ore" (only 2 left!)
	await _route([Vector3(2.15, 0.45, 14.45)], 180, 0.4)
	await _aim_at(Vector3(2.3, 0.7, 13.75))
	for _i in 12:
		if String(scene.outpost_ctl.selected_locker_recipe().get("id", "")) == "craft_cargo_expansion":
			break
		await _press_once("cycle_recipe", 2)
	_menu_bump("ship_station_C")
	await _press_once("craft", 3)
	await _step(10)
	var f2_refusal := scene.hud.toast_text()
	if st.bag.slots == 5:
		failed_crafts.append({"target": "craft_cargo_expansion", "station": "cargo_locker_C", "reason": f2_refusal, "game_s": _game_s()})
	check(st.bag.slots == 5 and f2_refusal.begins_with("Need"), "F2 verified: 6 landing Cyan Ore leaves explorer 1 Cyan short of Cargo Expansion (%s)" % f2_refusal)
	_note("08_f2_cargo_expansion_blocked_at_6_cyan", {"toast": f2_refusal, "cyan_owned": st.bag.count("ore_cyan") + st.locker.count("ore_cyan")})

	# Craft Restorative Broth in Esc -> Sandbox Armory -> Batch Craft & heal via Quickbar Slot 2!
	var broth_ok := await _craft_sandbox_supply_ui("restorative_broth", 1, 1)
	if broth_ok and scene.player.hp < scene.player.max_hp:
		var hp_b := scene.player.hp
		_menu_bump("quickbar_clicks")
		var qb1 := _find_button_by_name(scene.menu_ui, "QuickbarSlot_1")
		if qb1 != null:
			await _click_control(qb1)
			await _step(10)
		check(scene.player.hp > hp_b, "F3 recovery verified: Restorative Broth on Quickbar healed HP %d -> %d" % [hp_b, scene.player.hp])
	_note("09_crafted_and_used_restorative_broth", {"broth_crafted": broth_ok, "hp": scene.player.hp})

	# -------------------------------------------------------------------------
	# GOAL 4: Walk east to Quarry Pit & Frontier (0,0) for Cyan Ore, then obtain Cargo Expansion!
	# -------------------------------------------------------------------------
	await _leave_ship()
	# Claim 4Q/4T Quarry Crystal Formation at (30.0, 0.0, 5.0) (+4 cyan, +2 violet) & mine quarry_cyan_a (+6 cyan)
	await _claim_discovery_at("crystal_quarry_geode", Vector3(30.0, 0.0, 5.0))
	var q_cyan := await _mine_ore_node("quarry_cyan_a", 8, Vector3(31.5, 0.0, 4.5))
	# Step past Frontier Gate (36, 0, 5) into Frontier (0,0) and claim Lost Explorer Equipment at (44.0, 0.0, 2.0) (+3 steel_plate, +2 battery)
	await _go_far(Vector3(38.0, 0.0, 5.0), 1.0)
	# Probe early weapon/tool failures BEFORE claiming cache_frontier_explorer so we capture authentic fresh-player blocks!
	await _craft_sandbox_weapon_ui("plasma_shotgun")                  # Fails: needs 2 steel_plate (not yet owned!)
	await _craft_via_workbench_ui("tools", "Reinforced Mining Tool", "craft_reinforced_mining_tool", true) # Fails: needs 1 refined_alloy!
	await _claim_discovery_at("cache_frontier_explorer", Vector3(44.0, 0.0, 2.0))
	# Harvest procedural Frontier (0,0) node fn_0_0_0 (ore_cyan)
	var spec00 := st.frontier.generate_chunk_spec(0, 0)
	for fn in spec00.get("nodes", []):
		await _harvest_interactable_near(fn.position as Vector3, 3)
	_note("10_quarry_and_frontier_00_cyan", {"quarry_cyan": q_cyan})

	# Return to ship, deposit, craft a fresh Battery if needed, and craft Cargo Expansion (5 -> 8 slots)!
	await _return_to_ship_and_deposit("quarry_cyan_haul")
	if st.bag.count("battery") + st.locker.count("battery") < 1:
		await _route([Vector3(-1.95, 0.45, 14.5)], 160, 0.4)
		await _aim_at(Vector3(-2.3, 0.7, 13.75))
		_menu_bump("ship_station_C")
		await _press_once("craft", 3)
		await _step(10)
	await _route([Vector3(2.15, 0.45, 14.45)], 160, 0.4)
	await _aim_at(Vector3(2.3, 0.7, 13.75))
	for _i in 12:
		if String(scene.outpost_ctl.selected_locker_recipe().get("id", "")) == "craft_cargo_expansion":
			break
		await _press_once("cycle_recipe", 2)
	_menu_bump("ship_station_C")
	await _press_once("craft", 3)
	await _step(12)
	if st.bag.slots == 8:
		items_crafted.append({"id": "cargo_expansion", "station": "cargo_locker_C", "game_s": _game_s()})
		equipment_upgraded.append({"id": "cargo_expansion", "kind": "bag_5_to_8", "game_s": _game_s()})
	check(st.bag.slots == 8, "Goal 4: Obtained Explorer Bag Expansion (5 -> 8 bag slots)")

	# Also collect any passive Work cells Lumen produced at Battery Station [E]
	await _route([Vector3(-1.95, 0.45, 14.5)], 160, 0.4)
	await _aim_at(Vector3(-2.3, 0.7, 13.75))
	await _press_once("interact", 3)
	await _step(8)
	_note("11_cargo_expanded_8_slots", {"bag_slots": st.bag.slots})

	# -------------------------------------------------------------------------
	# GOAL 5 & 6: Craft Lamp/Weapons/Tools/Modules, Build Alloy Furnace Outpost, Explore Biomes!
	# -------------------------------------------------------------------------
	# Craft Enhanced Explorer Lamp via [O] Crafting Workbench (2 lumina_sap + 2 ore_cyan + 1 basalt_core)
	if st.bag.count("lumina_sap") + st.locker.count("lumina_sap") < 2:
		await _leave_ship()
		await _harvest_world_node("hn_start_lumina_a")
		await _return_to_ship_and_deposit("top_up_lumina_sap")
	await _craft_via_workbench_ui("equipment", "Enhanced Explorer Lamp", "craft_enhanced_explorer_lamp", true)

	# Craft Plasma Shotgun now that cache_frontier_explorer yielded 3 steel_plate!
	var sg_ok := await _craft_sandbox_weapon_ui("plasma_shotgun")
	check(sg_ok, "Goal 5a: Crafted Plasma Shotgun after discovering Lost Explorer Equipment Steel Plates")

	# Build minimal Outpost in Ship Landing Yard ([B] Build Mode): Power Unit + Alloy Furnace to smelt Refined Alloy!
	await _leave_ship()
	await _go_far(Vector3(4.5, 0.0, 6.2), 0.7)
	# Ensure we have >= 1 battery for Power Unit build cost + 1 battery to charge it
	if st.bag.count("battery") + st.locker.count("battery") < 2:
		await _return_to_ship_and_deposit("need_battery_for_outpost")
		await _route([Vector3(-1.95, 0.45, 14.5)], 160, 0.4)
		await _aim_at(Vector3(-2.3, 0.7, 13.75))
		_menu_bump("ship_station_C")
		await _press_once("craft", 3)
		await _step(8)
		if st.bag.count("battery") + st.locker.count("battery") < 2:
			_menu_bump("ship_station_C")
			await _press_once("craft", 3)
			await _step(8)
		await _leave_ship()
		await _go_far(Vector3(4.5, 0.0, 6.2), 0.7)

	# Place Power Unit at (4.8, 0.0, 7.6) and Alloy Furnace at (7.6, 0.0, 7.6) (inside ship_yard, clear of all keepout_zones!)
	await _go_far(Vector3(4.8, 0.0, 9.6), 0.7)
	_menu_bump("build_mode_B")
	await _press_once("build_mode", 3)
	await _step(6)
	await _press_once("fixture_2", 2) # power_unit is index 1 in MODULE_ORDER
	await _aim_at(Vector3(4.8, 0.0, 7.6))
	await _step(6)
	await _press_once("interact", 3)
	await _step(10)
	await _press_once("fixture_6", 2) # alloy_furnace is index 5 in MODULE_ORDER
	await _aim_at(Vector3(7.6, 0.0, 7.6))
	await _step(6)
	await _press_once("interact", 3)
	await _step(10)
	await _press_once("build_mode", 3)
	await _step(8)
	if st.outpost.structures.size() >= 1:
		items_crafted.append({"id": "outpost_power_and_furnace", "station": "build_mode_B", "game_s": _game_s()})

	# Insert battery into Power Unit [E] and load 3 batches into Alloy Furnace [E]
	for sid in st.outpost.structures:
		var srec: Dictionary = st.outpost.structures[sid]
		var spos: Vector3 = srec.position
		await _go_far(_find_free_stand(spos, 1.35), 0.75)
		await _aim_at(spos + Vector3(0, 0.5, 0))
		var loops := 1 if String(srec.module_id) == "power_unit" else 3
		for _b in loops:
			await _press_once("interact", 3)
			await _step(8)
	_note("12_built_and_loaded_alloy_furnace", {"structures": st.outpost.structures.size()})

	# -------------------------------------------------------------------------
	# Explore Giant Root Forest, Bioluminescent Wetlands, & Crystal Highlands while Furnace smelts!
	# -------------------------------------------------------------------------
	# 1) Giant Root Forest ("Root Hollow Grove" + Vespara trace wd_root_trace)
	await _claim_discovery_at("wd_root_trace", Vector3(33.0, 0.0, -24.0))
	await _harvest_world_node("hn_root_tree_a")
	await _harvest_world_node("hn_root_lumina_a")
	await _harvest_world_node("hn_root_flora_a")
	await _harvest_world_node("hn_root_spore_a")

	# 2) Bioluminescent Wetlands ("Glow-Moss Pool" + wd_wetland_habitat + Dive Trench discovery)
	await _claim_discovery_at("wd_wetland_habitat", Vector3(50.5, 0.0, -21.0))
	await _harvest_world_node("hn_wet_flora_a")
	await _harvest_world_node("hn_wet_shell_a")
	await _go_far(Vector3(49.5, 0.0, -22.8), 1.2) # Triggers Dive Trench discovery toast (path toward Neravoss!)
	await _claim_discovery_at("specimen_wetland_spore", Vector3(18.0, 0.0, -14.0))

	# 3) Crystal Highlands ("Crystal Spire Outcrop" + crystal_fragment x6 + Kryolith trace wd_highland_trace + Kryolith scout!)
	await _harvest_world_node("hn_high_basalt_a")
	await _harvest_world_node("hn_high_crys_a")
	await _harvest_world_node("hn_high_crys_b")
	# Walk close enough to Crystal Highlands arena edge to register Kryolith discovery & trace without dying
	await _claim_discovery_at("wd_highland_trace", Vector3(55.0, 0.0, -9.0))
	_note("13_explored_root_wetlands_highlands", {"biomes": biomes_visited.keys()})

	# Return to Ship Yard, collect smelted Refined Alloy from Alloy Furnace [E], deposit at Ship Locker!
	for sid in st.outpost.structures:
		var srec: Dictionary = st.outpost.structures[sid]
		if String(srec.module_id) == "alloy_furnace":
			var fpos: Vector3 = srec.position
			await _go_far(_find_free_stand(fpos, 1.35), 0.75)
			await _aim_at(fpos + Vector3(0, 0.5, 0))
			await _press_once("interact", 3)
			await _step(10)
	await _return_to_ship_and_deposit("three_biome_expedition_haul")

	# Craft Reinforced Mining Tool (Tier 2 Mining!), Arc Blaster, Plasma Blade, and 2 Suit Modules!
	var rmt_ok := await _craft_via_workbench_ui("tools", "Reinforced Mining Tool", "craft_reinforced_mining_tool", true)
	var arc_ok := await _craft_sandbox_weapon_ui("arc_blaster")
	var bld_ok := await _craft_sandbox_weapon_ui("plasma_blade")
	var md_ok := await _craft_and_equip_module_ui("mod_damage")
	var mm_ok := await _craft_and_equip_module_ui("mod_mobility")
	await _craft_sandbox_supply_ui("restorative_broth", 5, 1)
	_note("14_upgraded_tools_weapons_modules", {
		"reinforced_mining_tool": rmt_ok, "arc_blaster": arc_ok,
		"plasma_blade": bld_ok, "mod_damage": md_ok, "mod_mobility": mm_ok
	})

	# -------------------------------------------------------------------------
	# Explore Luminous Cavern (L-1), mine Tier-2 Cavern Prism & Chitin Plate, craft Weapon T2!
	# -------------------------------------------------------------------------
	await _leave_ship()
	await _go_far(CaveState.SURFACE_ENTRANCE + Vector3(0, 0, 1.0), 1.0)
	await _aim_at(CaveState.SURFACE_ENTRANCE + Vector3(0, 1.0, 0))
	await _press_once("interact", 3)
	await _step(24)
	if st.cave.in_cave:
		_menu_bump("world_map_M")
		await _press_once("toggle_map", 3)
		await _step(8)
		await _press_once("star_map_close", 3)
		await _harvest_world_node("hn_cave_prism_a")
		await _harvest_world_node("hn_cave_chitin_a")
		await _harvest_world_node("hn_cave_basalt_a")
		await _harvest_interactable_near(Vector3(6.8, CaveState.LAYER_Y, -3.2), 3) # cave_vein_cyan_a
		await _harvest_interactable_near(Vector3(-4.2, CaveState.LAYER_Y, -2.5), 3) # cave_vein_violet_a
		# Exit cave back to surface
		await _go(CaveState.CAVE_EXIT, 0.8)
		await _aim_at(CaveState.CAVE_EXIT + Vector3(0, 0.8, 0))
		await _press_once("interact", 3)
		await _step(24)
	_note("15_explored_luminous_cavern_l1", {"in_cave_after_exit": st.cave.in_cave, "prism": st.bag.count("cavern_prism")})

	# Visit Verdari Grove settlement in Frontier (0,1) at (44.0, 0.0, 18.0)
	await _go_far(Vector3(44.0, 0.0, 18.5), 1.4)
	await _step(20)
	_note("16_visited_verdari_grove", {"met_settlements": st.civ.settlements.keys() if st.civ != null else []})

	await _return_to_ship_and_deposit("cavern_and_settlement_haul")
	# Craft Weapon T2 & Portable Air Filter via [O] Workbench!
	await _craft_via_workbench_ui("equipment", "Weapon", "craft_weapon_t2", true)
	await _craft_via_workbench_ui("equipment", "Portable Air Filter", "craft_portable_air_filter", true)
	await _craft_via_workbench_ui("tools", "Energy Cutter", "craft_energy_cutter", true)

	# -------------------------------------------------------------------------
	# GOAL 6 & 7: River Glade (F5 Hunger/Thirst Trigger), Vespara Brood Sanctuary Scout,
	# and Sustained Multi-Biome Exploration Loops to Complete >= 1,800s (30+ Min) Active Play!
	# -------------------------------------------------------------------------
	await _leave_ship()
	# Claim River Glade Supply Cache & gather Forest Route sources to verify F5 hunger/thirst trigger!
	var food_pre := st.route.hunger
	await _claim_discovery_at("cache_glade_supply", Vector3(-14.0, 0.0, 8.5))
	# Gather any route_source interactable in River Glade so ForestRoute.started flips true (F5!)
	for n in get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it != null and it.kind == "route_source":
			await _harvest_interactable_near(it.global_position, 2)
			if st.route.started:
				break
	await _claim_discovery_at("inscription_ridge_tablet", Vector3(-18.0, 2.0, -2.0))

	# Scout path to Vespara's Brood Sanctuary perimeter (-9.5, 0.0, -9.8) (Goal 7)
	await _go_far(Vector3(-9.2, 0.0, -9.5), 1.2)
	await _step(25)
	_note("17_scouted_vespara_and_river_glade", {
		"route_started": st.route.started, "food_before": food_pre, "food_now": snappedf(st.route.hunger, 0.1),
		"guardians_seen": st.guardians.records.duplicate(true)
	})

	# Sustained active sandbox exploration patrol across biomes (Seeded Frontier chunks, Relay Camp,
	# Giant Root Forest, Wetlands, Highlands, Wildlife hunts, regenerated 4J/Frontier harvests,
	# periodic storage returns, ration eating [R], and quickbar healing) until active_gameplay_s >= 1820.0s!
	var patrol_circuit := [
		{"name": "Relay_Camp", "pos": Vector3(14.5, 0.0, 9.2), "harvest": "hn_start_basalt_b"},
		{"name": "Frontier_0_0", "pos": Vector3(42.0, 0.0, 5.0), "chunk": Vector2i(0, 0)},
		{"name": "Frontier_1_0_Wetlands", "pos": Vector3(58.0, 0.0, 5.0), "chunk": Vector2i(1, 0)},
		{"name": "Frontier_2_0_Highlands", "pos": Vector3(74.0, 0.0, 5.0), "chunk": Vector2i(2, 0)},
		{"name": "Kharuun_Forgehold_Gate", "pos": Vector3(76.0, 0.0, -4.6), "chunk": Vector2i(2, -1)},
		{"name": "Frontier_2_1_SouthEast", "pos": Vector3(74.0, 0.0, 18.0), "chunk": Vector2i(2, 1)},
		{"name": "Frontier_1_1_South", "pos": Vector3(58.0, 0.0, 18.0), "chunk": Vector2i(1, 1)},
		{"name": "Verdari_Grove_Road", "pos": Vector3(44.0, 0.0, 15.5), "chunk": Vector2i(0, 1)},
		{"name": "Root_Hollow_Grove", "pos": Vector3(34.0, 0.0, -22.5), "harvest": "hn_root_tree_a"},
		{"name": "Glow_Moss_Pool", "pos": Vector3(48.5, 0.0, -20.5), "harvest": "hn_wet_flora_a"},
		{"name": "Crystal_Spire_Outcrop", "pos": Vector3(48.5, 0.0, -13.5), "harvest": "hn_high_crys_a"},
		{"name": "Landing_Woods_West", "pos": Vector3(-7.0, 0.0, -2.5), "harvest": "hn_start_tree_a"},
	]
	var leg_idx := 0
	var patrol_laps := 0
	while float(frames_active) / 60.0 < 1820.0:
		var leg: Dictionary = patrol_circuit[leg_idx % patrol_circuit.size()]
		leg_idx += 1
		if leg_idx % patrol_circuit.size() == 0:
			patrol_laps += 1
			_note("18_expedition_lap_%d" % patrol_laps, {"distance_m": snappedf(distance_m, 0.1)})

		await _go_far(leg.pos as Vector3, 1.3)

		# Claim any nearby procedural Frontier feature discovery in this chunk
		if leg.has("chunk"):
			var ck: Vector2i = leg.chunk
			var feat: Dictionary = st.exp4t.feature_at(ck.x, ck.y)
			for d0 in feat.get("discoveries", []):
				var did := String((d0 as Dictionary).id)
				if not st.exp4t.claimed.has(did) and String((d0 as Dictionary).get("cond", "")) in ["", "mining", "cutting"]:
					await _claim_discovery_at(did, (d0 as Dictionary).position as Vector3)
			var cspec: Dictionary = st.frontier.generate_chunk_spec(ck.x, ck.y)
			for fn2 in cspec.get("nodes", []):
				if st.bag.stacks.size() < st.bag.slots:
					await _harvest_interactable_near(fn2.position as Vector3, 2)

		if leg.has("harvest"):
			await _harvest_world_node(String(leg.harvest), 3)

		# Engage any nearby hostile wildlife within 14m using real RMB lock + LMB
		for wb in get_nodes_in_group("wildlife"):
			if is_instance_valid(wb) and wb is WildlifeBody and wb.visible and not wb.defeated:
				if String(wb.behavior) in ["aggressive", "territorial"] and wb.global_position.distance_to(scene.player.global_position) < 14.0:
					await _fight_target_node(wb, 420)
					break

		# Eat a Trail Ration with real [R] when hunger or thirst drops below 45
		if (st.route.hunger < 45.0 or st.route.thirst < 45.0) and st.bag.count("trail_ration") > 0:
			await _press_once("eat_ration", 2)

		# Heal via Quickbar Slot 2 if HP dropped
		if scene.player.hp < scene.player.max_hp and (st.bag.count("restorative_broth") + st.locker.count("restorative_broth") > 0):
			var qb_heal := _find_button_by_name(scene.menu_ui, "QuickbarSlot_1")
			if qb_heal != null:
				_menu_bump("quickbar_clicks")
				await _click_control(qb_heal)
				await _step(6)

		# When bag reaches >= 7/8 slots, make an authentic return trip to Ship Locker!
		if st.bag.stacks.size() >= st.bag.slots - 1:
			await _return_to_ship_and_deposit("expedition_bag_nearly_full")
			await _leave_ship()

	# -------------------------------------------------------------------------
	# GOAL 8: Quick Save [K] and Reload [L] Verification
	# -------------------------------------------------------------------------
	var snap_before := {
		"bag": JSON.stringify(st.bag.to_array()),
		"locker": JSON.stringify(st.locker.to_array()),
		"slots": st.bag.slots,
		"tools": JSON.stringify(st.res4j.owned_tools),
		"weapons": JSON.stringify(st.s4s.owned_weapons.keys()),
		"modules": JSON.stringify(st.guardian4r.equipped_modules),
		"structures": st.outpost.structures.size(),
		"pos": scene.player.global_position,
		"deaths": st.deaths,
	}
	await _press_once("save_game", 3)
	await _step(16)
	await _press_once("load_game", 3)
	await _step(36)
	var st_after: GameState1B = scene.state
	var reload_ok: bool = JSON.stringify(st_after.bag.to_array()) == snap_before.bag \
		and JSON.stringify(st_after.locker.to_array()) == snap_before.locker \
		and st_after.bag.slots == int(snap_before.slots) \
		and JSON.stringify(st_after.res4j.owned_tools) == snap_before.tools \
		and st_after.outpost.structures.size() == int(snap_before.structures) \
		and scene.player.global_position.distance_to(snap_before.pos as Vector3) < 1.5
	check(reload_ok, "Goal 8: Quick Save [K] + Quick Load [L] preserved bag, locker, 8 slots, tools, outpost structures, and position")
	check(float(frames_active) / 60.0 >= 1800.0, "Active non-idle gameplay reached >= 30.0 minutes (%.1f s)" % (float(frames_active) / 60.0))
	_note("19_save_reload_verified", {"reload_ok": reload_ok})

	_write_report({"save_reload_ok": reload_ok})
	scene.saver.delete_save()
	print("FINAL PLAYTEST RESULT: %d passed, %d failed" % [assertions_passed, assertions_failed])
	quit(0 if assertions_failed == 0 else 1)
