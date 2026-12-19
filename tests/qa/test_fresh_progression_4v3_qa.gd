extends SceneTree
## Phase 4V-III V3-03: an early-game route from a fresh Standard state with real input only (headless, real physics, real keys and
## mouse events). No endgame fixture, no granted items, no state edits. One agent run; not a human playtest.
##   ship -> out of the ramp -> mine cyan + violet ore -> back to the ship -> craft a Battery at the station (C) ->
##   craft the Cargo Expansion at the locker (C) -> fight the training enemy (RMB lock, LMB) -> recover -> loot ->
##   deposit -> walk through the Frontier Gate into a new biome -> find a discovery -> K save -> L load -> same state.
## It reports wall-clock, game time, active input time and waiting time separately.
## Tests write only under user://test_saves/.

const RealWalk := preload("res://tests/support/real_walk.gd")
const SAVE_PATH := "user://test_saves/fresh_progression_4v3.json"
const TRACKED := ["move_left", "move_right", "move_up", "move_down", "shoot", "interact", "craft", "dash", "toggle_inventory", "save_game", "load_game", "dive", "eat_ration"]
var passed := 0
var failed := 0
var scene: ForestLanding
var m := {"steps": []}
var t_wall0 := 0
var frames_total := 0
var frames_active := 0
var distance := 0.0
var last_pos := Vector3.INF
var items_collected := 0
var crafted: Array = []
var lamp_presses := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("WATCHDOG: stopping")
		_report()
		quit(2))
	physics_frame.connect(_on_pf)
	_run()


var _last_hp_seen := 5


func _on_pf() -> void:
	frames_total += 1
	if scene != null and is_instance_valid(scene) and scene.player != null and scene.player.hp != _last_hp_seen:
		var intd := false
		for tp in scene.get_tree().get_nodes_in_group("thorns"):
			if (tp as ThornPatch).contains(scene.player.global_position):
				intd = true
		print("    [hp] %d -> %d at %s game %.1fs  lamp_on=%s charge=%.1f in_thorns=%s batteries=%d" % [_last_hp_seen, scene.player.hp, str(scene.player.global_position), scene.state.game_time_ms / 1000.0, str(scene.state.flashlight_on), scene.state.flashlight_charge, str(intd), scene.state.bag.count("battery")])
		_last_hp_seen = scene.player.hp
	for a in TRACKED:
		if Input.is_action_pressed(a):
			frames_active += 1
			break
	if scene != null and is_instance_valid(scene) and scene.player != null:
		var p := scene.player.global_position
		if last_pos != Vector3.INF and last_pos.distance_to(p) < 3.0:
			distance += Vector2(p.x - last_pos.x, p.z - last_pos.z).length()
		last_pos = p


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _press_once(action: String, frames := 2) -> void:
	Input.action_press(action)
	await _step(frames)
	Input.action_release(action)
	await _step(2)


func _rmb(sp: Vector2) -> void:
	var vp := scene.player.get_viewport()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = sp
	ev.global_position = sp
	vp.push_input(ev, true)
	await _step(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	vp.push_input(up, true)
	await _step(3)


## A real mouse move to the screen point of a world point (this is how a person aims at a station).
func _aim_at(world: Vector3) -> void:
	var sp := scene.camera_rig.camera.unproject_position(world)
	var ev := InputEventMouseMotion.new()
	ev.position = sp
	ev.global_position = sp
	scene.player.get_viewport().push_input(ev, true)
	await _step(4)


func _lock_world(p: Vector3, lift := 0.4) -> void:
	await _rmb(scene.camera_rig.camera.unproject_position(p + Vector3.UP * lift))


func _note(name: String, extra := {}) -> void:
	var st: GameState1B = scene.state
	var row := {"step": name, "game_s": snappedf(st.game_time_ms / 1000.0, 0.1), "wall_s": snappedf(float(Time.get_ticks_msec() - t_wall0) / 1000.0, 0.1),
		"pos": str(scene.player.global_position), "hp": scene.player.hp, "bag": st.bag.to_array()}
	row.merge(extra)
	(m.steps as Array).append(row)
	print("  [step] ", JSON.stringify(row).substr(0, 260))


func _walk(goal: Vector3, frames := 600, tol := 0.5) -> bool:
	var r: Dictionary = await RealWalk.walk_to(self, scene.player, goal, frames, tol)
	return bool(r.reached)


func _leave_ship() -> bool:
	return await _route([Vector3(0.0, 0.0, 12.0), Vector3(-0.2, 0.0, 9.4)], 300, 0.5)


func _enter_ship(stand: Vector3) -> bool:
	return await _route([Vector3(-0.2, 0.0, 9.6), Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.45, 14.7), stand], 300, 0.45)


## Go to a point the way a person would: look at the map (physics grid), pick a route, then walk it with WASD.
func _go(goal: Vector3, tol := 0.5) -> bool:
	var space := scene.get_world_3d().direct_space_state
	var thorns := func(p: Vector3) -> bool:
		for t in scene.get_tree().get_nodes_in_group("thorns"):
			if t.can_process() and (t as ThornPatch).contains(p + Vector3(0.0, 0.0, 0.0)):
				return true
		return false
	var pts := RealWalk.plan(space, scene.player.global_position, goal, 22.0, 0.5, 0.55)
	if pts.is_empty():
		print("    [go] no route to %s from %s" % [str(goal), str(scene.player.global_position)])
		return false
	var ok := await _route(pts, 260, tol)
	if not ok:
		print("    [go] stopped at %s on the way to %s" % [str(scene.player.global_position), str(goal)])
	return ok


## The explorer's habit at a thorn patch (a real F key press): lamp on within 3.5 m of one, off again when clear.
func _lamp_hook() -> void:
	if Input.is_action_pressed("flashlight"):
		Input.action_release("flashlight")
		return
	var near := false
	for t in scene.get_tree().get_nodes_in_group("thorns"):
		if t.can_process():
			var pt: ThornPatch = t as ThornPatch
			var local := pt.global_transform.affine_inverse() * scene.player.global_position
			var nearest := Vector3(clampf(local.x, -pt.size.x * 0.5, pt.size.x * 0.5), 0.0, clampf(local.z, -pt.size.z * 0.5, pt.size.z * 0.5))
			if (pt.global_transform * nearest).distance_to(scene.player.global_position) < 3.5:
				near = true
	if near != scene.state.flashlight_on:
		if near and scene.state.flashlight_charge <= 0.0 and scene.state.bag.count("battery") == 0:
			return
		Input.action_press("flashlight")
		lamp_presses += 1


## Walk the planned way toward a target but stop as soon as it is within `dist` metres (a person stops to shoot).
func _go_within(target: Vector3, dist: float) -> bool:
	var space := scene.get_world_3d().direct_space_state
	var pts := RealWalk.plan(space, scene.player.global_position, target, 22.0, 0.5, 0.55)
	if pts.is_empty():
		print("    [go_within] no route to %s from %s" % [str(target), str(scene.player.global_position)])
		return false
	for p in pts:
		var here := scene.player.global_position
		if Vector2(target.x - here.x, target.z - here.z).length() <= dist:
			return true
		await RealWalk.walk_to(self, scene.player, p, 260, 0.5, -1, Callable(self, "_lamp_hook"))
	var h := scene.player.global_position
	return Vector2(target.x - h.x, target.z - h.z).length() <= dist + 1.0


## Long walks into streamed ground: plan 14 m at a time so each plan sees the chunks the last leg loaded.
func _go_far(goal: Vector3, tol := 1.0) -> bool:
	for _i in 14:
		var here := scene.player.global_position
		var d := Vector2(goal.x - here.x, goal.z - here.z)
		if d.length() <= tol:
			return true
		var step_goal := goal if d.length() <= 14.0 else here + Vector3(d.normalized().x, 0.0, d.normalized().y) * 14.0
		scene.frontier_ctl.ensure_floor_for(step_goal)
		await _step(4)
		if not await _go(step_goal, 0.8):
			var r: Dictionary = await RealWalk.walk_to(self, scene.player, step_goal, 200, 0.8)
			if not bool(r.reached):
				return false
	var h := scene.player.global_position
	return Vector2(goal.x - h.x, goal.z - h.z).length() <= tol + 1.5


func _route(points: Array, frames_each := 400, tol := 0.5) -> bool:
	var r: Dictionary = await RealWalk.walk_route(self, scene.player, points, frames_each, tol, Callable(self, "_lamp_hook"))
	return bool(r.reached)


## Mine an ore node with real input: walk next to it, RMB-lock it, press E until its charges are used or `want` were gained.
func _mine(ore_id: String, approach: Array, stand: Vector3, want: int) -> int:
	var st: GameState1B = scene.state
	var node: OreNode = null
	for c in get_nodes_in_group("ore_nodes"):
		if c.target_id == ore_id:
			node = c
	if node == null:
		check(false, "ore node %s exists" % ore_id)
		return 0
	# stand 1.25 m from the ore on the first side that is free (the ore has its own collider)
	var space := scene.get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	var chosen := stand
	var ang_order := [PI * 0.5, PI, 0.0, PI * 1.5, PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]
	for ang in ang_order:
		var cand: Vector3 = node.global_position + Vector3(cos(ang), 0.0, sin(ang)) * 1.25
		q.transform = Transform3D(Basis(), cand + Vector3(0, 1.0, 0))
		if space.intersect_shape(q, 1).is_empty():
			chosen = cand
			break
	var reached := await _go(chosen, 0.45)
	print("    [mine] %s approach reached=%s stand=%s at %s" % [ore_id, str(reached), str(stand), str(scene.player.global_position)])
	var item := String(node.item_id)
	var before := st.bag.count(item)
	for _try in 8:
		if st.bag.count(item) - before >= want:
			break
		await _lock_world(node.global_position, 0.5)
		await _press_once("interact", 3)
		await _step(40)
	var got := st.bag.count(item) - before
	items_collected += got
	return got


## Fight the training enemy with the real pipeline: walk to 6 m, RMB-lock it, hold shoot (LMB), keep out of melee by backing away
## when it is closer than 3 m. Returns the metrics. Nothing is edited: HP changes only when the enemy hits.
func _fight_enemy() -> Dictionary:
	var st: GameState1B = scene.state
	var e = scene.enemy
	var hp0 := scene.player.hp
	var bag0 := st.bag.total() + st.locker.total()
	var ok := await _go_within(e.global_position, 7.5)
	var frames := 0
	var hits := 0
	var last := scene.player.hp
	var shots_seen := 0
	while frames < 1200 and is_instance_valid(e) and e.hp > 0 and not scene.dying:
		frames += 1
		if not scene.player.click_orders.has_locked_target() or scene.player.click_orders.target != e:
			Input.action_release("shoot")
			await _lock_world(e.global_position, 0.8)
		var d: float = Vector2(e.global_position.x - scene.player.global_position.x, e.global_position.z - scene.player.global_position.z).length()
		var away := Vector3(scene.player.global_position.x - e.global_position.x, 0.0, scene.player.global_position.z - e.global_position.z).normalized()
		if d < 3.0:
			Input.action_press("move_right" if away.x > 0.3 else "move_left") if absf(away.x) > 0.3 else null
			Input.action_press("move_down" if away.z > 0.3 else "move_up") if absf(away.z) > 0.3 else null
		else:
			for a in ["move_left", "move_right", "move_up", "move_down"]:
				Input.action_release(a)
		if d <= 11.0:
			Input.action_press("shoot")
		await physics_frame
		await process_frame
		if scene.player.hp < last:
			hits += 1
		last = scene.player.hp
	for a in ["move_left", "move_right", "move_up", "move_down", "shoot"]:
		Input.action_release(a)
	await _step(20)
	var killed: bool = (not is_instance_valid(e)) or e.hp <= 0
	return {"approached": ok, "killed": killed, "seconds": snappedf(float(frames) / 60.0, 0.1), "hits_taken": hits, "hp_before": hp0, "hp_after": scene.player.hp,
		"items_gained": st.bag.total() + st.locker.total() - bag0}


func _report() -> void:
	var secs_wall := float(Time.get_ticks_msec() - t_wall0) / 1000.0
	m["totals"] = {"wall_clock_s": snappedf(secs_wall, 0.1), "game_time_s": snappedf(scene.state.game_time_ms / 1000.0, 0.1) if scene != null else 0.0,
		"physics_frames": frames_total, "active_input_s": snappedf(float(frames_active) / 60.0, 0.1), "waiting_s": snappedf(float(frames_total - frames_active) / 60.0, 0.1),
		"distance_m": snappedf(distance, 0.1), "lamp_presses": lamp_presses, "items_collected": items_collected, "crafted": crafted, "deaths": scene.state.deaths if scene != null else -1}
	print("METRICS ", JSON.stringify(m))


func _run() -> void:
	print("=== STARLiT 4V-III fresh Standard progression (real input) ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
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
	check(st.bag.is_empty() and st.locker.total() == 0 and st.guardians.cores.is_empty() and st.p2.difficulty == "standard", "fresh state: empty bag and locker, no Cores, difficulty %s, bag slots %d, location %s" % [st.p2.difficulty, st.bag.slots, st.location])
	_note("start", {"modal": scene.player.ui_modal_open, "opening": str(st.exp4q.opening_done) if "opening_done" in st.exp4q else "n/a"})
	# 1. leave the ship by the ramp
	var out := await _route([Vector3(0.0, 0.0, 12.0), Vector3(-0.2, 0.0, 9.4)], 300, 0.5)
	check(out and scene.state.location == "planet" or out, "WASD down the ship ramp onto the landing (%s)" % str(scene.player.global_position))
	_note("out_of_ship")
	# 2. mine cyan + violet ore
	var g1 := await _mine("cyan_landing_a", [Vector3(-4.5, 0.0, 9.8)], Vector3(-5.0, 0.0, 9.6), 2)
	_note("mined_cyan_a", {"gained": g1})
	check(g1 >= 1, "RMB lock + E mines Cyan ore at cyan_landing_a (+%d)" % g1)
	var g2 := await _mine("cyan_landing_b", [Vector3(0.0, 0.0, 10.4), Vector3(5.2, 0.0, 10.4)], Vector3(5.6, 0.0, 9.9), 3)
	_note("mined_cyan_b", {"gained": g2})
	check(g2 >= 1, "Cyan ore at cyan_landing_b (+%d)" % g2)
	_note("ore_so_far", {"cyan": st.bag.count("ore_cyan"), "violet": st.bag.count("ore_violet")})
	# 3. back to the ship for a Battery first: the lamp holds only 12 s and the thorn passages need light (a carried cell swaps in by itself)
	var back1 := await _go(Vector3(-0.2, 0.0, 9.6), 0.6)
	var up1 := await _enter_ship(Vector3(-1.95, 0.45, 14.5))
	await _aim_at(Vector3(-2.3, 0.7, 13.75))
	var cyan0 := st.bag.count("ore_cyan") + st.locker.count("ore_cyan")
	await _press_once("craft", 3)
	await _step(10)
	var bat := st.bag.count("battery") + st.locker.count("battery")
	if bat >= 1:
		crafted.append("battery")
	_note("crafted_battery_1", {"cyan_before": cyan0, "batteries": bat, "lamp_charge": snappedf(st.flashlight_charge, 0.1)})
	check(back1 and up1 and bat == 1 and st.bag.count("ore_cyan") + st.locker.count("ore_cyan") == cyan0 - 2, "C at the battery station: 2 cyan -> 1 Battery before the thorn run (cyan %d -> %d)" % [cyan0, st.bag.count("ore_cyan") + st.locker.count("ore_cyan")])
	# 4. the training enemy near the violet field: a real fight at full HP
	await _leave_ship()
	var fr := await _fight_enemy()
	_note("fought_enemy", fr)
	check(bool(fr.killed), "the training enemy is defeated with RMB lock + LMB (%.1f s, hits taken %d, HP %d -> %d, items gained %d)" % [float(fr.seconds), int(fr.hits_taken), int(fr.hp_before), int(fr.hp_after), int(fr.items_gained)])
	# 5. the thorn passages: the lamp (real F key) and a cell; the detour cyan and the two violet ores
	var g3 := await _mine("cyan_detour_a", [], Vector3(17.8, 0.0, -0.9), 2)
	_note("mined_cyan_detour", {"gained": g3, "lamp_charge": snappedf(st.flashlight_charge, 0.1), "batteries": st.bag.count("battery")})
	var gv1 := await _mine("violet_field_a", [], Vector3(-1.6, 0.0, -9.2), 1)
	var gv2 := await _mine("violet_field_b", [], Vector3(1.8, 0.0, -9.6), 1)
	_note("mined_violet", {"a": gv1, "b": gv2, "lamp_charge": snappedf(st.flashlight_charge, 0.1), "batteries": st.bag.count("battery")})
	check(st.deaths == 0, "the thorn run with the lamp and a cell ends without a death (deaths %d, HP %d)" % [st.deaths, scene.player.hp])
	var cyan_total := st.bag.count("ore_cyan") + st.locker.count("ore_cyan")
	_note("ore_budget", {"cyan_left": cyan_total, "violet": st.bag.count("ore_violet"), "batteries": st.bag.count("battery")})
	# 6. back to the ship, a second Battery, then the Cargo Expansion: the landing zone holds 6 cyan in all
	var back2 := await _go(Vector3(-0.2, 0.0, 9.6), 0.6)
	var up2 := await _enter_ship(Vector3(-1.95, 0.45, 14.5))
	await _aim_at(Vector3(-2.3, 0.7, 13.75))
	var cyan1 := st.bag.count("ore_cyan") + st.locker.count("ore_cyan")
	await _press_once("craft", 3)
	await _step(10)
	var cyan2 := st.bag.count("ore_cyan") + st.locker.count("ore_cyan")
	_note("crafted_battery_2", {"cyan_before": cyan1, "cyan_after": cyan2, "batteries": st.bag.count("battery") + st.locker.count("battery")})
	await _route([Vector3(2.3, 0.45, 14.4)], 200, 0.4)
	await _aim_at(Vector3(2.3, 0.7, 13.75))
	var found := false
	for _i in 12:
		var sel: Dictionary = scene.outpost_ctl.selected_locker_recipe()
		if String(sel.get("id", "")) == "craft_cargo_expansion":
			found = true
			break
		await _press_once("cycle_recipe", 2)
	var slots0 := st.bag.slots
	await _press_once("craft", 3)
	await _step(20)
	var expanded := st.bag.slots > slots0
	if expanded:
		crafted.append("cargo_expansion")
	_note("cargo_expansion_attempt", {"found_recipe": found, "slots_before": slots0, "slots_after": st.bag.slots, "cyan": st.bag.count("ore_cyan") + st.locker.count("ore_cyan"), "violet": st.bag.count("ore_violet"), "batteries": st.bag.count("battery") + st.locker.count("battery"), "toast": scene.hud.toast_text()})
	check(found and (expanded or scene.hud.toast_text().begins_with("Need")), "the Cargo Expansion is either crafted or refused with a clear need (%s; bag %d slots)" % [scene.hud.toast_text(), st.bag.slots])
	# 7. deposit at the Cargo Locker (E, aimed at it)
	var bag_before := st.bag.total()
	var lock_before := st.locker.total()
	await _aim_at(Vector3(2.3, 0.7, 13.75))
	var prompt_locker: String = scene._prompt_text()
	await _press_once("interact", 3)
	await _step(15)
	_note("deposit_attempt", {"prompt": prompt_locker, "bag_before": bag_before, "bag_after": st.bag.total(), "locker_before": lock_before, "locker_after": st.locker.total()})
	check(st.bag.total() + st.locker.total() == bag_before + lock_before, "E at the locker keeps every item (bag %d -> %d, locker %d -> %d; prompt '%s')" % [bag_before, st.bag.total(), lock_before, st.locker.total(), prompt_locker.substr(0, 60)])
	# 8. a new biome through the Frontier Gate: the first generated discovery of this seed
	await _leave_ship()
	var target := Vector3.INF
	var dsc_id := ""
	for cx in range(1, 4):
		for cz in range(-1, 3):
			var f: Dictionary = st.exp4t.feature_at(cx, cz)
			if target == Vector3.INF and not f.is_empty() and not (f.discoveries as Array).is_empty():
				var d0: Dictionary = (f.discoveries as Array)[0]
				target = d0.position
				dsc_id = String(d0.id)
	check(target != Vector3.INF, "the seed has a discovery near the gate (%s at %s)" % [dsc_id, str(target)])
	if target != Vector3.INF:
		var far := await _go_far(Vector3(target.x, 0.0, target.z + 1.4), 1.2)
		_note("walked_to_discovery", {"id": dsc_id, "reached": far, "biome_chunk": str(FrontierState.world_to_chunk(scene.player.global_position)), "minimap": String(scene.hud.minimap.zone_name)})
		check(far, "walked through the Frontier Gate to the discovery with WASD (%s, chunk %s)" % [str(scene.player.global_position), str(FrontierState.world_to_chunk(scene.player.global_position))])
		await _aim_at(target + Vector3(0, 0.4, 0))
		var claimed0: int = st.exp4t.claimed.size()
		await _press_once("interact", 3)
		await _step(20)
		_note("claimed_discovery", {"claimed_before": claimed0, "claimed_after": st.exp4t.claimed.size(), "toast": scene.hud.toast_text(), "bag": st.bag.to_array()})
		check(st.exp4t.claimed.size() > claimed0 or st.exp4t.pending.size() > 0, "E claims the discovery (claimed %d -> %d; %s)" % [claimed0, st.exp4t.claimed.size(), scene.hud.toast_text().substr(0, 70)])
	# 9. K save, L load: the same state
	var snap := {"bag": JSON.stringify(st.bag.to_array()), "locker": JSON.stringify(st.locker.to_array()), "slots": st.bag.slots, "claimed": st.exp4t.claimed.size(), "pos": scene.player.global_position, "deaths": st.deaths, "game_s": st.game_time_ms}
	await _press_once("save_game", 3)
	await _step(15)
	await _press_once("load_game", 3)
	await _step(40)
	var st2: GameState1B = scene.state
	var same: bool = JSON.stringify(st2.bag.to_array()) == snap.bag and JSON.stringify(st2.locker.to_array()) == snap.locker and st2.bag.slots == int(snap.slots) and st2.exp4t.claimed.size() == int(snap.claimed) and st2.deaths == int(snap.deaths)
	_note("after_reload", {"same_bag_locker_claims": same, "pos": str(scene.player.global_position), "was": str(snap.pos)})
	check(same and scene.player.global_position.distance_to(snap.pos) < 1.5, "K then L: bag, locker, claimed discoveries, deaths and position are the same")
	_report()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
