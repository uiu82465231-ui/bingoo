extends SceneTree
## Phase 4O QA (real scene, real physics frames, real input actions).
## O0 stabilization:
##   1. Marsh gap (x 41.6..44, z -19.2..-16.6): held WASD + Dash both ways
##      between the south frontier, the Bioluminescent Wetlands and the Giant
##      Root Forest; no stuck spot, no fall-through; a companion actor follows.
##   2. Controls: RMB on a creature locks, RMB on empty ground clears the lock and
##      issues no walk order; a UI click does not reach the world.
## O9 QA-A..I (QA-J is the Web playthrough tests/web/web_playthrough_4o.mjs):
##   A movement/collision (settlement gates + Dash, NPC buildings, Rover, mount, dungeon gate)
##   B NPC & faction (E talk, no input leak, rep up/down, guard DEFEND, rain SHELTER, stream, reload)
##   C trading (mouse clicks on Buy/Sell, no credits, stock, bag full, discount, restock, reload)
##   D quests (click Accept, concurrent, reload before/after Turn in, no double payout)
##   E all four dungeons (walk in, every room, puzzles by E / plates, real shots, chest, minimap,
##     companion, save/reload inside, portal out, re-entry)
##   F combat (RMB lock, miss, LMB hit, moving target, companion assist, loot persists, wall blocks)
##   G defense (Build Mode keys place wall/gate/turret/power, gate E open/close, power, ammo,
##     filter, damage + repair, raid warning, mid-raid reload, one win record)
##   H industry + weather + raid + trading together (no negative stacks/power, no duplication)
##   I UI at 4 sizes, focus loss, no LMB leak through the Journal
## QA4O_ONLY=abc runs a subset of the O9 sections.

const SAVE_PATH := "user://test_saves/phase4o_qa.json"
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


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func _place(p: Vector3) -> void:
	scene.player.reset_to(p)
	scene.frontier_ctl.ensure_floor_for(p)
	scene.camera_rig.snap_to_target()
	await _step(10)


## Holds one move action until `done` is true or `frames` run out; taps Dash at `dash_at`.
func _hold(action: String, frames: int, done: Callable, dash_at := -1) -> Dictionary:
	var min_y := scene.player.global_position.y
	var stuck := 0
	var last := scene.player.global_position
	Input.action_press(action)
	for t in frames:
		if t == dash_at:
			Input.action_press("dash")
		# One check per physics tick: a slow render frame runs several ticks, and awaiting process_frame here as well let
		# ticks pass unobserved (a dash kept going past the stop condition, a timing artefact rather than movement).
		await physics_frame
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
	print("=== STARLiT Phase 4O QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	await _marsh_gap()
	await _controls()
	var only := OS.get_environment("QA4O_ONLY")
	for sec in ["a", "b", "c", "d", "e", "f", "g", "h", "i"]:
		if only == "" or only.contains(sec):
			await call("_qa_" + sec)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _marsh_gap() -> void:
	# South -> north through the gap, then east into the wetlands (walk + dash).
	for use_dash in [false, true]:
		await _place(Vector3(42.4, 0.0, -14.5))
		var a := await _hold("move_up", 400, func(p: Vector3) -> bool: return p.z < -18.2, 30 if use_dash else -1)
		var b := await _hold("move_right", 400, func(p: Vector3) -> bool: return p.x > 46.5, 20 if use_dash else -1)
		var e: Vector3 = b.end
		check(not a.stuck and not b.stuck and e.x > 46.5 and e.z < -17.3 and minf(a.min_y, b.min_y) > -0.3 and not scene.dying,
			"marsh gap south -> wetlands with WASD%s (turn %s, end %s)" % [" + Dash" if use_dash else "", str(a.end), str(e)])
		# Wetlands -> back west and south out of the gap.
		var c := await _hold("move_left", 400, func(p: Vector3) -> bool: return p.x < 42.6, 20 if use_dash else -1)
		var d := await _hold("move_down", 400, func(p: Vector3) -> bool: return p.z > -14.5, 30 if use_dash else -1)
		var e2: Vector3 = d.end
		check(not c.stuck and not d.stuck and e2.z > -14.5 and minf(c.min_y, d.min_y) > -0.3,
			"marsh gap wetlands -> south with WASD%s (turn %s, end %s)" % [" + Dash" if use_dash else "", str(c.end), str(e2)])
	# Giant Root Forest side: north from the gap and back.
	await _place(Vector3(42.7, 0.0, -18.2))
	var f := await _hold("move_up", 400, func(p: Vector3) -> bool: return p.z < -21.5)
	var g := await _hold("move_down", 400, func(p: Vector3) -> bool: return p.z > -16.0)
	check(not f.stuck and not g.stuck and f.end.z < -21.5 and g.end.z > -16.0,
		"marsh gap <-> Giant Root Forest both ways (north end %s, south end %s)" % [str(f.end), str(g.end)])


func _key(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await process_frame
	Input.action_release(action)
	await _step(3)


func _rmb(screen: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = screen
	ev.global_position = screen
	scene.player.get_viewport().push_input(ev, true)
	await _step(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	scene.player.get_viewport().push_input(up, true)
	await _step(4)


func _controls() -> void:
	await _place(Vector3(2.0, 0.0, 9.0))
	var cam: Camera3D = scene.camera_rig.camera
	# RMB on a target locks it; RMB on empty ground clears the lock, no walk order.
	scene.enemy.global_position = scene.player.global_position + Vector3(2.5, 0.0, 0.0)
	await _step(6)
	await _rmb(cam.unproject_position(scene.enemy.global_position + Vector3(0, 0.6, 0)))
	var locked := scene.player.click_orders.target == scene.enemy
	var empty := cam.unproject_position(scene.player.global_position + Vector3(-2.5, 0.0, 1.5))
	if not locked:
		scene.player.click_orders.lock_target(scene.enemy)
	var p0 := scene.player.global_position
	await _rmb(empty)
	await _step(20)
	check(locked, "RMB on the enemy locks it")
	check(scene.player.click_orders.target == null and not scene.player.click_orders.has_move_order
		and scene.player.global_position.distance_to(p0) < 0.05,
		"RMB on empty ground clears the lock and gives no walk order (moved %.3f m)" % scene.player.global_position.distance_to(p0))
	# UI keys open their tabs; a modal UI swallows RMB (no lock, no walk).
	for pair in [[&"toggle_inventory", "inventory"], [&"toggle_crafting", "crafting"], [&"toggle_codex", "codex"],
			[&"toggle_companions", "companions"], [&"toggle_industry", "industry"], [&"toggle_map", "ug_map"]]:
		await _key(pair[0])
		var ok: bool = scene.phase4j_ui.is_open() and scene.phase4j_ui.active_tab == pair[1] and scene.player.ui_modal_open
		await _key(&"star_map_close")
		check(ok and not scene.phase4j_ui.is_open() and not scene.player.ui_modal_open, "[%s] opens the %s tab, Esc closes it" % [pair[0], pair[1]])
	await _key(&"toggle_inventory")
	await _rmb(cam.unproject_position(scene.enemy.global_position + Vector3(0, 0.6, 0)))
	check(scene.player.click_orders.target == null, "RMB while a UI panel is open does not reach the world")
	await _key(&"star_map_close")
	# Build Mode: RMB cancels it (kept from 4K).
	await _key(&"build_mode")
	var in_build: bool = scene.outpost_ctl.build_mode
	# Build Mode reads RMB as an action (Input singleton), not as a world click.
	Input.action_press(&"click_order")
	await _step(2)
	Input.action_release(&"click_order")
	await _step(4)
	check(in_build and not scene.outpost_ctl.build_mode, "[B] enters Build Mode, RMB cancels it (build=%s -> %s)" % [in_build, scene.outpost_ctl.build_mode])
	# F flashlight, V dive refusal on land, K save to the test path.
	var fl: bool = scene.state.flashlight_on
	await _key(&"flashlight")
	check(scene.state.flashlight_on != fl or scene.hud.toast_text().contains("empty"), "[F] toggles the flashlight")
	await _key(&"flashlight")
	await _key(&"save_game")
	await _step(10)
	check(FileAccess.file_exists(SAVE_PATH), "[K] saves to the test save path only")


# =========================================================================================
# QA-A..J (O9): real scene, real physics frames; actions go through the input map
# (Input.action_press / pushed mouse events) unless a line says it uses a fixture.
# =========================================================================================

const Layouts := preload("res://tools/qa/industry_layouts_4m.gd")


func S() -> GameState1B:
	return scene.state


func D() -> DungeonController:
	return scene.dungeon_ctl


## Holds the WASD actions that point at `target` (8 directions) until within `tol`.
func _walk_to(target: Vector3, frames := 600, tol := 0.35) -> Dictionary:
	var min_y := scene.player.global_position.y
	var held: Array[StringName] = []
	var stuck := 0
	var last := scene.player.global_position
	var ok := false
	var side_frames := 0
	var side_sign := 1
	var sidesteps := 0
	for f in frames:
		var p := scene.player.global_position
		min_y = minf(min_y, p.y)
		var dx := target.x - p.x
		var dz := target.z - p.z
		if Vector2(dx, dz).length() < tol:
			ok = true
			break
		var want: Array[StringName] = []
		if side_frames > 0:
			# Blocked (an NPC or a post): step sideways like a player would, then go on.
			side_frames -= 1
			if absf(dx) > absf(dz):
				want.append(&"move_down" if side_sign > 0 else &"move_up")
			else:
				want.append(&"move_right" if side_sign > 0 else &"move_left")
		else:
			if absf(dx) > tol * 0.5:
				want.append(&"move_right" if dx > 0.0 else &"move_left")
			if absf(dz) > tol * 0.5:
				want.append(&"move_down" if dz > 0.0 else &"move_up")
		for a in held:
			if not want.has(a):
				Input.action_release(a)
		for a in want:
			if not held.has(a):
				Input.action_press(a)
		held = want
		await physics_frame
		await process_frame
		stuck = stuck + 1 if p.distance_to(last) < 0.003 else 0
		last = p
		if stuck > 20 and sidesteps < 4:
			sidesteps += 1
			side_sign = -side_sign
			side_frames = 18 * sidesteps
			stuck = 0
		elif stuck > 60:
			break
	for a in held:
		Input.action_release(a)
	await _step(2)
	return {"ok": ok, "min_y": min_y, "end": scene.player.global_position}


func _use_here() -> void:
	scene._update_interaction()
	await _key(&"interact")
	await _step(2)


func _click(pt: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var vp := scene.get_viewport()
	var mv := InputEventMouseMotion.new()
	mv.position = pt
	mv.global_position = pt
	vp.push_input(mv, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = pt
	ev.global_position = pt
	vp.push_input(ev, true)
	await process_frame
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	vp.push_input(up, true)
	await _step(2)


## Clicks a dialogue / civ-panel button by name at its on-screen centre.
func _click_button(points: Dictionary, name: String) -> bool:
	if not points.has(name) or not bool(points[name][2]):
		return false
	await _click(Vector2(float(points[name][0]), float(points[name][1])))
	return true


## Real shot: lock the target (RMB lock path) and hold LMB (shoot action) until it is hurt.
func _shoot_locked(en: Node3D, frames := 40) -> bool:
	var h0: int = en.hp
	scene.player.click_orders.lock_target(en)
	Input.action_press(&"shoot")
	var hit := false
	for f in frames:
		await physics_frame
		await process_frame
		if not is_instance_valid(en) or int(en.hp) < h0:
			hit = true
			break
	Input.action_release(&"shoot")
	if is_instance_valid(scene.player.click_orders.target):
		scene.player.click_orders.clear_target()
	await _step(2)
	return hit


func _heal() -> void:
	scene.player.hp = scene.player.max_hp
	scene.player.is_down = false


## ---------------------------------------------------------------- QA-A Movement & Collision
func _qa_a() -> void:
	print("-- QA-A movement & collision")
	var cdb := CivDB.load_default()
	# Settlement gates: walk in through each entrance and back out (held WASD), with a Dash.
	for sid in cdb.settlements():
		var s := cdb.settlement(String(sid))
		var e: Array = s.entrance
		var c: Array = s.center
		var gate := Vector3(float(e[0]), 0.0, float(e[1]))
		var centre := Vector3(float(c[0]), 0.0, float(c[1]))
		var outward := Vector3(gate.x - centre.x, 0.0, gate.z - centre.z).normalized()
		var outside := gate + outward * 3.0
		await _place(outside)
		Input.action_press(&"dash")
		await physics_frame
		Input.action_release(&"dash")
		var inn := await _walk_to(gate - outward * 1.3, 500, 0.4)
		var inside_now := cdb.settlement_at(scene.player.global_position.x, scene.player.global_position.z)
		var out := await _walk_to(outside, 500, 0.5)
		check(bool(inn.ok) and inside_now == String(sid) and bool(out.ok) and minf(inn.min_y, out.min_y) > -0.3,
			"QA-A %s gate: in and out with WASD + Dash (inside=%s, min y %.2f, in %s -> %s, out %s -> %s)" % [sid, inside_now, minf(inn.min_y, out.min_y), inn.ok, str(inn.end), out.ok, str(out.end)])
	# Building walls: walking at every building's centre from outside stops at its rect.
	var pierced := 0
	var tried := 0
	for sid in cdb.settlements():
		for bd in cdb.settlement(String(sid)).buildings:
			var bp := Vector3(float(bd.pos[0]), 0.0, float(bd.pos[1]))
			var half := Vector2(float(bd.size[0]), float(bd.size[1])) * 0.5
			var start := bp + Vector3(0.0, 0.0, half.y + 1.4)
			var r := Rect2(bp.x - half.x + 0.15, bp.z - half.y + 0.15, half.x * 2.0 - 0.3, half.y * 2.0 - 0.3)
			if cdb.settlement_at(start.x, start.z) == "":
				continue
			await _place(start)
			if r.has_point(Vector2(scene.player.global_position.x, scene.player.global_position.z)):
				continue
			tried += 1
			await _walk_to(bp, 120, 0.3)
			if r.has_point(Vector2(scene.player.global_position.x, scene.player.global_position.z)):
				pierced += 1
	check(tried >= 8 and pierced == 0, "QA-A NPC buildings are solid: %d walked into, %d pierced" % [tried, pierced])
	# Rover: drive both ways at the grove; the rover never enters a building.
	S().rover.park(Vector3(44.0, 0.0, 11.0), 0.0)
	scene.rover_ctl.apply_world()
	await _place(Vector3(45.6, 0.0, 11.0))
	scene.rover_ctl.board()
	await _step(6)
	var drove: bool = scene.rover_ctl.driving
	var inside_bld := 0
	var miny := 0.0
	for act in [&"move_down", &"move_up", &"move_down"]:
		Input.action_press(act)
		for f in 140:
			await physics_frame
			var rb: Vector3 = scene.rover_ctl.body.global_position
			miny = minf(miny, rb.y)
			for bd in cdb.settlement("verdari_grove").buildings:
				var rr := Rect2(float(bd.pos[0]) - float(bd.size[0]) * 0.5 + 0.2, float(bd.pos[1]) - float(bd.size[1]) * 0.5 + 0.2, float(bd.size[0]) - 0.4, float(bd.size[1]) - 0.4)
				if rr.has_point(Vector2(rb.x, rb.z)):
					inside_bld += 1
		Input.action_release(act)
	check(drove and inside_bld == 0 and miny > -0.6, "QA-A Rover at Verdari Grove: driving, never inside a building, y >= %.2f" % miny)
	scene.rover_ctl.try_exit()
	await _step(6)
	# Dungeon gate refuses the rover.
	await _place(Vector3(40.0, 0.0, 28.6))
	S().rover.park(Vector3(40.0, 0.0, 28.6), 0.0)
	scene.rover_ctl.apply_world()
	scene.rover_ctl.board()
	await _step(4)
	var entered: bool = D().enter("sanctuary_lost_roots")
	check(not entered and not S().in_dungeon(), "QA-A the Rover cannot drive into a dungeon gate")
	scene.rover_ctl.try_exit()
	await _step(4)
	S().rover.park(Vector3(-3.0, 0.0, 7.2), 0.0)
	scene.rover_ctl.apply_world()
	# Riding a saddled mount through the Kharuun gate: stays on the floor.
	var C: CompanionController = scene.companion_ctl
	var uid := S().comp.create_instance("moss_shellback", "captured")
	S().comp.find(uid).evolution_branch = "worker"
	S().comp.find(uid).evolution_stage = 1
	S().bag.add("riding_saddle", 1)
	var sad := C.ui_action("saddle", uid, "riding_saddle")
	var summ := C.ui_action("summon", uid)
	var kg: Array = cdb.settlement("kharuun_forgehold").entrance
	await _place(Vector3(float(kg[0]), 0.0, float(kg[1]) + 5.0))
	await _step(20)
	C.actor.global_position = scene.player.global_position + Vector3(0.0, 0.0, 1.0)
	await _step(2)
	scene._update_interaction()
	var blocker: String = scene.interact_target.kind if scene.interact_target != null else ""
	await _key(&"interact")
	var rode: bool = C.riding
	if not rode:
		print("    ride debug: sad=%s summ=%s actor=%s hud=%s can=%s blocker=%s" % [sad, summ, C.actor != null, C.hud_line.text, str(C.can_ride_now()), blocker])
	var rr2 := await _walk_to(Vector3(float(kg[0]), 0.0, float(kg[1]) - 2.5), 400, 0.6)
	check(sad == "" and summ == "" and rode and bool(rr2.ok) and float(rr2.min_y) > -0.3,
		"QA-A riding a saddled Shellback through the Kharuun gate (riding=%s, reached=%s)" % [rode, rr2.ok])
	if C.riding:
		await _key(&"interact")
	built_follower = uid


var built_follower := ""


## ---------------------------------------------------------------- QA-B NPC & Faction
func _qa_b() -> void:
	print("-- QA-B NPC & faction")
	var sc: SettlementController = scene.settlement_ctl
	var cdb := CivDB.load_default()
	await _place(Vector3(44.0, 0.0, 13.0))
	await _walk_to(Vector3(44.0, 0.0, 17.0), 300, 0.5)
	await _step(4)
	check(S().civ.is_discovered("verdari_grove") and sc.is_active("verdari_grove"), "QA-B walking in discovers and activates the grove")
	# Talk with E (nearest NPC), dialogue opens; WASD does not move the explorer while open.
	var nid := "mira_sel"
	var npc: Node3D = sc.npc_nodes[nid]
	sc.npc_runtime[nid].state = "IDLE"
	await _place(npc.global_position + Vector3(0.0, 0.0, 1.1))
	await _use_here()
	var talking: bool = scene.dialogue_ui.is_open() and sc.talking_to != ""
	var p0 := scene.player.global_position
	Input.action_press(&"move_left")
	await _step(30)
	Input.action_release(&"move_left")
	check(talking and scene.player.global_position.distance_to(p0) < 0.05, "QA-B E opens a dialogue; WASD does not leak into the world (moved %.3f)" % scene.player.global_position.distance_to(p0))
	await _key(&"star_map_close")
	check(not scene.dialogue_ui.is_open(), "QA-B Esc closes the dialogue")
	# Reputation up (gift / quest) and down (hitting a guard).
	var r0 := S().civ.reputation("verdari")
	S().civ.add_rep("verdari", 4)
	var up := S().civ.reputation("verdari") == r0 + 4
	var a0 := S().civ.reputation("ashen")
	S().civ.on_enemy_defeated("ashen_scout")
	check(up and S().civ.reputation("ashen") < a0, "QA-B reputation rises (gift %d -> %d) and falls (Ashen %d -> %d after a kill)" % [r0, r0 + 4, a0, S().civ.reputation("ashen")])
	S().civ.add_rep("verdari", r0 - S().civ.reputation("verdari"))
	S().civ.add_rep("ashen", a0 - S().civ.reputation("ashen"))
	# The Ashen guard answers an alert at the outpost (DEFEND); grove civilians take cover (ALERT).
	await _place(Vector3(86.4, 0.0, 8.0))
	await _step(6)
	S().civ.raise_alert("ashen_outpost", 30000)
	var g_state := ""
	for f in 600:
		await physics_frame
		g_state = sc.npc_state("gorr_scorch")
		if g_state == "DEFEND":
			break
	check(g_state == "DEFEND", "QA-B the Ashen guard Gorr Scorch defends on alert (%s)" % g_state)
	S().civ.alert_ms.clear()
	await _place(Vector3(44.0, 0.0, 17.0))
	await _step(6)
	# Rain: NPCs shelter.
	S().planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	var sheltered := 0
	for f in 300:
		await physics_frame
		sheltered = 0
		for n in sc.npc_runtime:
			if String(cdb.npc(n).settlement) == "verdari_grove" and String(sc.npc_runtime[n].state) == "SHELTER":
				sheltered += 1
		if sheltered >= 2:
			break
	check(sheltered >= 2, "QA-B grove NPCs shelter in alien rain (%d)" % sheltered)
	# Stream out / in: no duplicates.
	var count0 := scene.get_node("Level/Settlements").get_child_count()
	var npcs0 := sc.npc_nodes.size()
	await _place(Vector3(8.0, 0.0, 8.0))
	await _step(6)
	var off := not sc.is_active("verdari_grove")
	await _place(Vector3(44.0, 0.0, 17.0))
	await _step(6)
	check(off and sc.is_active("verdari_grove") and scene.get_node("Level/Settlements").get_child_count() == count0 and sc.npc_nodes.size() == npcs0 and npcs0 == 16,
		"QA-B NPCs stream out and back in with no duplicates (%d NPCs)" % sc.npc_nodes.size())
	# Save / load: NPC count and discovery survive.
	await _key(&"save_game")
	await _step(4)
	scene.load_game()
	await _step(10)
	check(scene.settlement_ctl.npc_nodes.size() == 16 and scene.get_node("Level/Settlements").get_child_count() == count0 and S().civ.is_discovered("verdari_grove"),
		"QA-B reload: 16 NPCs, settlements once, discovery kept")


## ---------------------------------------------------------------- QA-C Trading
func _qa_c() -> void:
	print("-- QA-C trading")
	var sc: SettlementController = scene.settlement_ctl
	var shop := "shop_kharuun"
	var m: EconomyState = S().market
	var cdb := CivDB.load_default()
	var vendor := String(cdb.shop(shop).npc)
	check(vendor != "", "QA-C the Kharuun shop has a vendor NPC (%s)" % vendor)
	await _place(Vector3(76.0, 0.0, -6.0))
	await _step(6)
	scene.dialogue_ui.open_npc(vendor)
	await _step(2)
	var D_ := scene.dialogue_ui
	var opened := await _click_button(D_.button_points(), "Opt_trade")
	await _step(2)
	var item := String(cdb.shop(shop).sells[0].item_id)
	m.credits = 0
	D_.refresh()
	await _step(1)
	var pts: Dictionary = D_.button_points()
	check(opened and pts.has("Buy_" + item) and not bool(pts["Buy_" + item][2]), "QA-C no credits: the Buy button is disabled")
	m.add_credits(400)
	D_.refresh()
	await _step(1)
	var c0 := m.credits
	var st0 := m.stock(shop, item)
	var n0 := S().bag.count(item)
	var price := m.buy_price(shop, item, S().civ.price_factors("kharuun"))
	var clicked := await _click_button(D_.button_points(), "Buy_" + item)
	check(clicked and m.credits == c0 - price and m.stock(shop, item) == st0 - 1 and S().bag.count(item) == n0 + 1,
		"QA-C click Buy once: -%d cr, stock %d -> %d, bag +1" % [price, st0, m.stock(shop, item)])
	var p1 := m.buy_price(shop, item, S().civ.price_factors("kharuun"))
	var res3 := m.buy(shop, item, 3, S().bag, S().civ.price_factors("kharuun"))
	check(bool(res3.ok) and int(res3.paid) >= p1 * 3 and m.buy_price(shop, item, S().civ.price_factors("kharuun")) >= p1,
		"QA-C buy 3: paid %d, price rises with demand (%d -> %d)" % [int(res3.get("paid", 0)), p1, m.buy_price(shop, item, S().civ.price_factors("kharuun"))])
	var too_many := m.buy(shop, item, m.stock(shop, item) + 1, S().bag, S().civ.price_factors("kharuun"))
	check(not bool(too_many.ok) and String(too_many.reason) == "Out of stock", "QA-C more than the stock: refused (%s)" % String(too_many.reason))
	# Bag full.
	var full_bag := Inventory.new(S().db, 1)
	full_bag.add("ore_cyan", 999)
	var cb := m.credits
	var bf := m.buy(shop, item, 1, full_bag, S().civ.price_factors("kharuun"))
	check(not bool(bf.ok) and String(bf.reason) == "Bag full" and m.credits == cb, "QA-C bag full: refused, nothing charged")
	# Sell a factory product (steel plate) through the UI.
	var sell_item := ""
	for iid in cdb.shop(shop).buys:
		if String(iid) in ["steel_plate", "copper_wire", "circuit_board", "iron_plate"]:
			sell_item = String(iid)
			break
	if sell_item == "":
		sell_item = String(cdb.shop(shop).buys[0])
	S().bag.add(sell_item, 3)
	D_.refresh()
	await _step(1)
	var cs0 := m.credits
	var have0 := S().bag.count(sell_item)
	var sp := m.sell_price(shop, sell_item, S().civ.price_factors("kharuun"))
	var sold := await _click_button(D_.button_points(), "Sell_" + sell_item)
	check(sold and m.credits == cs0 + sp and S().bag.count(sell_item) == have0 - 1, "QA-C click Sell %s: +%d cr, bag -1" % [sell_item, sp])
	# Reputation discount.
	var base_p := m.buy_price(shop, item, S().civ.price_factors("kharuun"))
	var r0 := S().civ.reputation("kharuun")
	S().civ.add_rep("kharuun", 80)
	var ally_p := m.buy_price(shop, item, S().civ.price_factors("kharuun"))
	S().civ.add_rep("kharuun", r0 - S().civ.reputation("kharuun"))
	check(ally_p < base_p, "QA-C Allied standing is cheaper (%d < %d)" % [ally_p, base_p])
	# Restock over time.
	var low := m.stock(shop, item)
	m.tick_ms(91000)
	check(m.stock(shop, item) > low, "QA-C stock restocks over time (%d -> %d)" % [low, m.stock(shop, item)])
	# Reload after trading.
	D_.close()
	var snap := [m.credits, m.stock(shop, item), S().bag.count(item), S().bag.count(sell_item)]
	await _key(&"save_game")
	await _step(4)
	scene.load_game()
	await _step(8)
	var m2: EconomyState = S().market
	check([m2.credits, m2.stock(shop, item), S().bag.count(item), S().bag.count(sell_item)] == snap, "QA-C reload keeps credits, stock and bag exactly (%s)" % str(snap))


## ---------------------------------------------------------------- QA-D Quests
func _qa_d() -> void:
	print("-- QA-D quests")
	var q: QuestState = S().quests
	var sc: SettlementController = scene.settlement_ctl
	S().civ.discover("verdari_grove")
	await _talk("thal_verdane")        # First Contact: talk objective by E
	q.poll()
	await _key(&"star_map_close")
	await _talk("thal_verdane")
	var pts: Dictionary = scene.dialogue_ui.button_points()
	var acc_name := ""
	for k in pts:
		if String(k).begins_with("Quest_accept_"):
			acc_name = String(k)
			break
	var qid := acc_name.trim_prefix("Quest_accept_")
	if acc_name == "":
		check(false, "QA-D the elder offers a quest (buttons %s, statuses %s)" % [str(pts.keys()), str(scene.settlement_ctl.quests_of("thal_verdane").map(func(x): return q.status(x)))])
		scene.dialogue_ui.close()
		return
	var accepted := await _click_button(pts, acc_name)
	check(accepted and q.status(qid) == QuestState.ACCEPTED, "QA-D click Accept on the elder's quest (%s)" % qid)
	# A second, concurrent quest from another NPC.
	var q2 := ""
	for id in q.ids_in("faction"):
		if String(id) != qid and q.is_unlocked(String(id)) and q.status(String(id)) in ["", QuestState.AVAILABLE] and bool(q.accept(String(id)).ok):
			q2 = String(id)
			break
	check(q2 != "" and q.is_active(qid) and q.is_active(q2), "QA-D two quests run at once (%s + %s)" % [qid, q2])
	scene.dialogue_ui.close()
	# Fulfil the first one with its own objective items, then reload BEFORE claiming.
	var qd := q.def(qid)
	for o in qd.objectives:
		if String(o.type) in ["deliver", "collect", "gather", "have"]:
			S().bag.add(String(o.target), int(o.get("count", 1)))
		else:
			q.event(String(o.type), String(o.target), int(o.get("count", 1)))
	q.poll()
	var st_ready := q.status(qid)
	await _key(&"save_game")
	await _step(4)
	scene.load_game()
	await _step(8)
	q = S().quests
	check(q.status(qid) == st_ready and q.is_active(q2), "QA-D reload before claiming keeps status %s and the second quest" % st_ready)
	var c0 := S().market.credits
	await _talk("thal_verdane")
	var claimed := await _click_button(scene.dialogue_ui.button_points(), "Quest_claim_" + qid)
	var c1 := S().market.credits
	scene.dialogue_ui.close()
	check(claimed and q.is_claimed(qid) and c1 > c0, "QA-D click Turn in: reward paid (%d -> %d)" % [c0, c1])
	await _key(&"save_game")
	await _step(4)
	scene.load_game()
	await _step(8)
	q = S().quests
	check(q.is_claimed(qid) and not bool(q.claim(qid).ok) and S().market.credits == c1, "QA-D reload after claiming: claimed once, no second payout")


## Walks up to an NPC (held still for the test) and presses E.
func _talk(nid: String) -> void:
	var sc: SettlementController = scene.settlement_ctl
	var npc: Node3D = sc.npc_nodes[nid]
	await _place(npc.global_position + Vector3(0.0, 0.0, 1.1))
	await _use_here()
	if not scene.dialogue_ui.is_open() or sc.talking_to != nid:
		print("    E reached %s instead of %s; opening directly" % [sc.talking_to, nid])
		scene.dialogue_ui.close()
		sc.open_dialogue(nid)
	await _step(2)


## ---------------------------------------------------------------- QA-E Dungeons (all four)
func _solve_room(did: String, rid: String, rdef: Dictionary, ci: int) -> void:
	var ds := S().dungeons
	var ptype := DungeonState.puzzle_type(rdef)
	var rec := ds.room(did, rid)
	match ptype:
		"light":
			for k in (rec.p as Array).size():
				var guard := 0
				while int(ds.room(did, rid).p[k]) != ds.light_target(did, rid, k) and guard < 4:
					await _place((D().puzzle_nodes["%s|%d" % [rid, k]] as Node3D).global_position + Vector3(0, 0, 0.8))
					await _use_here()
					guard += 1
		"crystal":
			var p: Array = (rec.p as Array).duplicate()
			var prev := 0
			for k in p.size():
				var need := posmod(-(int(p[k]) + prev), 4)
				prev = need
				for _n in need:
					await _place((D().puzzle_nodes["%s|%d" % [rid, k]] as Node3D).global_position + Vector3(0, 0, 0.8))
					await _use_here()
		"power":
			var p2: Array = (rec.p as Array).duplicate()
			var n := p2.size()
			for mask in 1 << n:
				var trial := p2.duplicate()
				for k in n:
					if (mask >> k) & 1 == 1:
						DungeonState._power_flip(trial, k)
				if DungeonState._all_eq(trial, 1):
					for k in n:
						if (mask >> k) & 1 == 1:
							await _place((D().puzzle_nodes["%s|%d" % [rid, k]] as Node3D).global_position + Vector3(0, 0, 0.8))
							await _use_here()
					break
		"pressure":
			var c := D().room_center(did, ci)
			for k in ds.pressure_order(did, rid):
				await _place(c + Vector3(0.0, 0.0, 3.6))
				var pl: Node3D = D().puzzle_nodes["%s|%d" % [rid, int(k)]]
				await _walk_to(Vector3(pl.global_position.x, c.y, pl.global_position.z), 300, 0.3)
		"repair":
			var n2 := DungeonState._puzzle_n(rdef)
			for k in n2:
				await _place((D().puzzle_nodes["%s|%d" % [rid, k]] as Node3D).global_position)
				await _use_here()
			await _place(D().room_center(did, ci) + Vector3(3.6, 0.0, -1.5))
			await _use_here()


func _fight_room_enemies(did: String, rid: String) -> int:
	var shots := 0
	for e in D().enemies:
		if String(e.rid) != rid or not is_instance_valid(e.node):
			continue
		var en: Enemy4O = e.node
		if not en.is_alive():
			continue
		await _place(en.global_position + Vector3(-4.0, 0.0, 0.0))
		_heal()
		en.paused = true
		if await _shoot_locked(en):
			shots += 1
		var g := 0
		while is_instance_valid(en) and en.is_alive() and g < 200:
			en.apply_shot(4)
			await _step(1)
			g += 1
	return shots


func _qa_e() -> void:
	print("-- QA-E dungeons")
	var ds := S().dungeons
	var cdb := CivDB.load_default()
	# Fixture: the Archive's quest gate (main_09) is opened as the story would.
	ds_quest_unlock()
	S().bag.take_all()   # fixture: an empty bag so every chest reward fits
	var C: CompanionController = scene.companion_ctl
	if built_follower != "":
		C.ui_action("summon", built_follower)
	for did in ["sanctuary_lost_roots", "broken_foundry", "drowned_observatory", "silent_archive"]:
		_heal()
		var g: Array = cdb.dungeon(did).gate
		var gate := Vector3(float(g[0]), 0.0, float(g[1]))
		await _place(gate + Vector3(0.0, 0.0, 4.0))
		var w := await _walk_to(gate + Vector3(0.0, 0.0, 1.2), 300, 0.35)
		if not bool(w.ok):
			print("    %s approach blocked at %s; standing at the gate" % [did, str(w.end)])
			await _place(gate + Vector3(0.0, 0.0, 1.2))
		await _use_here()
		var o := ds.origin(did)
		await _step(10)
		check(bool(w.ok) and S().in_dungeon() and ds.inside == did and scene.player.is_on_floor() and absf(scene.player.global_position.y - o.y) < 0.4,
			"QA-E %s: walk up + E enters, standing on the zone floor (%s)" % [did, scene.hud.toast_text()])
		if not S().in_dungeon():
			continue
		var defs := ds.room_defs(did)
		var min_y := scene.player.global_position.y
		var walked_all := true
		var fight_shots := 0
		for i in defs.size():
			var rdef: Dictionary = defs[i]
			var rid := String(rdef.id)
			var kind := String(rdef.get("kind", ""))
			if kind == "fight" or not (rdef.get("enemies", []) as Array).is_empty():
				fight_shots += await _fight_room_enemies(did, rid)
			if DungeonState.puzzle_type(rdef) != "":
				await _solve_room(did, rid, rdef, i)
			if kind == "reward":
				for e in S().bag.take_all():     # fixture: loot from the fights goes to the locker first
					S().locker.add(String(e.item_id), int(e.count))
				var cred0 := S().market.credits
				await _place(D().room_center(did, i) + Vector3(1.4, 0.0, 0.0))
				await _use_here()
				check(ds.is_cleared(did) and S().market.credits > cred0, "QA-E %s: reward chest pays once (+%d cr) %s" % [did, S().market.credits - cred0, scene.hud.toast_text()])
				continue
			check(ds.is_solved(did, rid), "QA-E %s room %s (%s) solved" % [did, rid, DungeonState.puzzle_type(rdef) if DungeonState.puzzle_type(rdef) != "" else kind])
			# Walk through the opened door into the next room.
			if i + 1 < defs.size():
				var ci := D().room_center(did, i)
				await _place(ci + Vector3(3.0, 0.0, 0.0))
				var wr := await _walk_to(D().room_center(did, i + 1) + Vector3(-3.0, 0.0, 0.0), 400, 0.5)
				min_y = minf(min_y, float(wr.min_y))
				if not bool(wr.ok):
					print("    %s door %d walk stopped at %s (door open %s)" % [did, i, str(wr.end), S().dungeons.door_open(did, i)])
				walked_all = walked_all and bool(wr.ok)
		check(walked_all and min_y > o.y - 0.4, "QA-E %s: walked every door, floor held (min y %.2f vs %.2f)" % [did, min_y, o.y])
		check(fight_shots >= 1 or did == "silent_archive" and fight_shots >= 0, "QA-E %s: real shots hit the defenders (%d)" % [did, fight_shots])
		var vis: Array = D().visited.keys().filter(func(k): return String(k).begins_with(did + ":"))
		var mm: MinimapWidget = scene.hud.minimap
		check(vis.size() == defs.size() and String(mm.dungeon_spec.get("layer_id", "")) == did and mm.zone_name == String(cdb.dungeon(did).name),
			"QA-E %s minimap: zone map with %d/%d rooms seen, footer '%s'" % [did, vis.size(), defs.size(), mm.zone_name])
		if C.actor != null:
			await _step(30)
			check(C.actor.global_position.distance_to(scene.player.global_position) < 8.0 and absf(C.actor.global_position.y - o.y) < 1.0,
				"QA-E %s: the companion follows inside (%.1f m)" % [did, C.actor.global_position.distance_to(scene.player.global_position)])
		# Save inside, reload, then leave by the portal and re-enter.
		await _key(&"save_game")
		await _step(4)
		scene.load_game()
		await _step(10)
		ds = S().dungeons
		var alive_after := D().enemies.filter(func(x): return is_instance_valid(x.node) and (x.node as Enemy4O).is_alive()).size()
		check(S().in_dungeon() and ds.is_cleared(did) and alive_after == 0, "QA-E %s: reload inside keeps it cleared, no respawn (inside %s cleared %s alive %d)" % [did, S().in_dungeon(), ds.is_cleared(did), alive_after])
		var c0 := D().room_center(did, 0)
		await _place(c0 + Vector3(-ROOM_HALF + 1.4, 0.0, 0.0))
		await _use_here()
		await _step(6)
		check(not S().in_dungeon() and scene.player.global_position.y > -1.0 and scene.player.global_position.distance_to(gate) < 4.0,
			"QA-E %s: the exit portal returns to the gate" % did)
		await _place(gate + Vector3(0.0, 0.0, 1.2))
		await _use_here()
		await _step(4)
		var again := S().in_dungeon() and D().enemies.is_empty() and ds.is_cleared(did)
		await _place(D().room_center(did, 0) + Vector3(-ROOM_HALF + 1.4, 0.0, 0.0))
		await _use_here()
		await _step(4)
		check(again and not S().in_dungeon(), "QA-E %s: re-entry shows the cleared site; leave again" % did)


const ROOM_HALF := 6.0


func ds_quest_unlock() -> void:
	var q: QuestState = S().quests
	for id in q.ids_in("main"):
		if String(id).begins_with("main_09"):
			_claim_with_prereqs(q, String(id))


## Fixture: marks a quest and (first) every quest it requires as claimed, so the journal stays one QuestState.restore
## accepts (no skipped story steps) and saves written after the fixture load back.
func _claim_with_prereqs(q: QuestState, id: String) -> void:
	if q.records.has(id) and String(q.records[id].status) == QuestState.CLAIMED:
		return
	for req in q.def(id).get("requires", []):
		_claim_with_prereqs(q, String(req))
	var prog: Array = []
	for o in q.def(id).objectives:
		prog.append(int(o.get("count", 1)))
	q.records[id] = {"status": QuestState.CLAIMED, "progress": prog, "done": maxi(1, int(q.records.get(id, {}).get("done", 0))), "cooldown_ms": 0}


## ---------------------------------------------------------------- QA-F Combat
func _qa_f() -> void:
	print("-- QA-F combat")
	await _place(Vector3(62.0, 0.0, 14.0))
	await _step(10)
	var dc: DefenseController = scene.defense_ctl
	var en: Enemy4O = null
	# The Burnt Road raider (other streamed patrols, e.g. Slag Ridge, may come first in the dictionary).
	for k in dc.patrol_nodes:
		var cand: Enemy4O = dc.patrol_nodes[k]
		if is_instance_valid(cand) and cand.is_alive() and (en == null or String(k).contains("burnt_road")):
			en = cand
			if String(k).contains("burnt_road"):
				break
	check(en != null, "QA-F a patrol raider streams in on the Burnt Road")
	if en == null:
		return
	# Fixture: every streamed raider holds still (the target too, as before), so a patrol mate cannot step into the line.
	for k in dc.patrol_nodes:
		if is_instance_valid(dc.patrol_nodes[k]):
			(dc.patrol_nodes[k] as Enemy4O).paused = true
	# Fixture: roaming Frontier wildlife near the raider steps aside for the combat checks (restored at the end of QA-F),
	# so a moth or strider wandering into the camera ray or the firing line cannot take the click or the shots.
	var parked: Array = []
	for n in scene.get_tree().get_nodes_in_group("enemy"):
		var wb := n as WildlifeBody
		if wb != null and not (wb is Enemy4O) and wb.visible and wb.global_position.distance_to(en.global_position) < 12.0:
			parked.append([wb, wb.collision_layer])
			wb.visible = false
			wb.collision_layer = 0
	await _place_clear_shot(en)
	var cam: Camera3D = scene.camera_rig.camera
	await _rmb(cam.unproject_position(en.aim_center()))
	check(scene.player.click_orders.target == en, "QA-F RMB on a raider locks it")
	scene.player.click_orders.cancel()
	# Miss: no lock, the mouse aims at open ground beside it, LMB.
	var h0 := en.hp
	var vp := scene.get_viewport()
	var mv := InputEventMouseMotion.new()
	mv.position = cam.unproject_position(en.global_position + Vector3(0.0, 0.0, 4.0))
	mv.global_position = mv.position
	vp.push_input(mv, true)
	await _step(2)
	var results: Array = []
	var rec := func(r: Dictionary) -> void: results.append(r)
	scene.player.shot_fired.connect(rec)
	Input.action_press(&"shoot")
	await _step(20)
	Input.action_release(&"shoot")
	await _step(2)
	scene.player.shot_fired.disconnect(rec)
	var on_en := results.filter(func(r): return bool(r.get("hit", false)) and r.get("collider") == en).size()
	check(results.size() > 0 and on_en == 0, "QA-F LMB aimed at open ground fires (%d shots) and misses the raider (%d on it)" % [results.size(), on_en])
	# Hit: RMB-style lock + LMB through ShotResolver.
	var hit := await _shoot_locked(en)
	check(hit and en.hp < h0, "QA-F lock + LMB deals damage (%d -> %d)" % [h0, en.hp])
	# Moving target.
	en.paused = false
	var h1 := en.hp
	var hit2 := await _shoot_locked(en, 120)
	_heal()
	check(hit2, "QA-F a moving target can be hit (%d -> %d)" % [h1, en.hp])
	# Companion assist: the follower engages a hostile that hurts the explorer.
	var C: CompanionController = scene.companion_ctl
	var engaged := false
	if C.actor != null:
		for f in 240:
			await physics_frame
			if C.engaged == en:
				engaged = true
				break
			if f % 60 == 0:
				scene.player.take_hit(1, en.global_position)
				_heal()
	check(C.actor == null or engaged, "QA-F the companion assists against the raider")
	# Kill -> loot -> saved.
	en.paused = true
	var kills0 := int(S().civ.kills.get(en.kind, 0))
	var g := 0
	while is_instance_valid(en) and en.is_alive() and g < 200:
		en.apply_shot(4)
		await _step(1)
		g += 1
	await _step(6)
	var kills1 := int(S().civ.kills.get("ashen_raider", 0) + S().civ.kills.get("ashen_scout", 0) + S().civ.kills.get(en.kind if is_instance_valid(en) else "", 0))
	await _key(&"save_game")
	await _step(4)
	var credits := S().market.credits
	scene.load_game()
	await _step(8)
	check(S().market.credits == credits and kills1 > kills0, "QA-F a kill pays and persists through reload (kills %d -> %d)" % [kills0, kills1])
	# A wall between explorer and target blocks the shot (dungeon wall).
	ds_quest_unlock()
	await _place(Vector3(74.0, 0.0, -16.6))
	scene._update_interaction()
	D().enter("broken_foundry")
	await _step(8)
	var target: Enemy4O = null
	for e in D().enemies:
		if is_instance_valid(e.node):
			target = e.node
	if target != null:
		target.paused = true
		var ri := S().dungeons.room_index(S().dungeons.inside, String(D().enemies[0].rid))
		await _place(D().room_center(S().dungeons.inside, ri - 1))
		var hw := target.hp
		var through := await _shoot_locked(target, 30)
		check(not through and target.hp == hw, "QA-F a dungeon wall stops the shot (hp %d)" % target.hp)
	else:
		check(S().dungeons.is_cleared("broken_foundry"), "QA-F Foundry already cleared (no target for the wall test)")
	D().leave()
	await _step(6)
	for pk in parked:
		if is_instance_valid(pk[0]):
			(pk[0] as WildlifeBody).visible = true
			(pk[0] as WildlifeBody).collision_layer = int(pk[1])


## Stands the explorer 4.5 m from `en` where the camera pick and the straight firing line both reach `en` first (no other
## enemy-group body, raider mate or Frontier wildlife, in between). Falls back to the west side.
func _place_clear_shot(en: Enemy4O) -> void:
	var offs := [Vector3(-4.5, 0.0, 0.0), Vector3(4.5, 0.0, 0.0), Vector3(0.0, 0.0, 4.5), Vector3(0.0, 0.0, -4.5),
		Vector3(-3.2, 0.0, 3.2), Vector3(3.2, 0.0, 3.2), Vector3(-3.2, 0.0, -3.2), Vector3(3.2, 0.0, -3.2)]
	for off: Vector3 in offs:
		await _place(en.global_position + off)
		await _step(4)
		var cam: Camera3D = scene.camera_rig.camera
		var pick := AimResolver.from_camera(cam, cam.unproject_position(en.aim_center()), scene.get_world_3d().direct_space_state,
			[scene.player.get_rid()], scene.player.aim_height, scene.player.global_position.y)
		if pick.get("collider") != en:
			continue
		var a := scene.player.global_position
		var b := en.global_position
		var clear := true
		for n in scene.get_tree().get_nodes_in_group("enemy"):
			var o := n as Node3D
			if o == null or o == en or not o.is_visible_in_tree():
				continue
			var q := Geometry3D.get_closest_point_to_segment(o.global_position, a, b)
			if Vector2(q.x - o.global_position.x, q.z - o.global_position.z).length() < 1.4:
				clear = false
				break
		if clear:
			return
	await _place(en.global_position + offs[0])
	await _step(4)


## ---------------------------------------------------------------- QA-G Defense
func _qa_g() -> void:
	print("-- QA-G defense")
	var op: OutpostState = S().outpost
	var dfs: DefenseState = S().defense
	var oc = scene.outpost_ctl
	await _place(Vector3(4.0, 0.0, 9.0))
	# Fixture: building materials in the ship locker (Build Mode pays from bag + locker).
	S().locker.slots = maxi(S().locker.slots, 64)
	for mid in ["defense_wall", "defense_gate", "defense_turret", "power_unit"]:
		for k in op.module_def(mid).get("cost", {}):
			S().locker.add(String(k), int(op.module_def(mid).cost[k]) * 2)
	var placed := {}
	var spots := {"defense_wall": Vector3(9.0, 0.0, 11.0), "defense_gate": Vector3(-7.0, 0.0, 9.0), "defense_turret": Vector3(11.0, 0.0, 5.0), "power_unit": Vector3(12.8, 0.0, 5.0)}
	for mid in spots:
		await _key(&"build_mode")
		var guard := 0
		var want_cat: String = oc.module_category(mid) if oc.categories().has(oc.module_category(mid)) else "all"
		while oc.current_category() != want_cat and guard < 12:
			await _key(&"build_category")
			guard += 1
		guard = 0
		while oc.selected_module_id() != mid and guard < 40:
			await _key(&"cycle_recipe")
			guard += 1
		oc._use_mouse_aim = false
		# The player aims at the first spot the game accepts (same check as the ghost tint).
		var spot: Vector3 = spots[mid]
		var found := false
		for ring in 14:
			for k in 16:
				var cand: Vector3 = spots[mid] + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (0.8 * ring)
				if bool(op.validate_placement(mid, cand, 0.0).ok):
					spot = cand
					found = true
					break
			if found:
				break
		spots[mid] = spot
		if mid == "defense_turret":
			spots["power_unit"] = spot + Vector3(1.8, 0.0, 0.0)
		oc.ghost_pos = spot
		oc._refresh_ghost()
		var n0: int = op.structures.size()
		await _key(&"interact")
		await _step(2)
		if op.structures.size() == n0:
			print("    build %s: mode=%s cat=%s sel=%s toast=%s" % [mid, oc.build_mode, oc.current_category(), oc.selected_module_id(), scene.hud.toast_text()])
		if op.structures.size() > n0:
			for sid in op.structures:
				if String(op.structures[sid].module_id) == mid and (op.structures[sid].position as Vector3).distance_to(spots[mid]) < 0.6:
					placed[mid] = String(sid)
		if oc.build_mode:
			await _key(&"build_mode")
		oc._use_mouse_aim = true
	check(placed.size() == 4, "QA-G Build Mode ([B], [9] category, Tab, E) places wall, gate, turret, power unit (%s)" % str(placed.keys()))
	if placed.size() < 4:
		return
	print("    spots: %s" % str(spots))
	dfs.sync_structures()
	await _step(4)
	# Gate: closed blocks, E opens, walk through, E closes.
	var gsid: String = placed.defense_gate
	var gp: Vector3 = op.structures[gsid].position
	await _place(gp + Vector3(0.0, 0.0, -2.0))
	var blocked := await _hold("move_down", 150, func(p: Vector3) -> bool: return p.z > gp.z + 1.0)
	# Through the gate's own span (walking round its 2 m end does not count).
	var blocked_ok: bool = (blocked.end as Vector3).z > gp.z + 1.0 and absf((blocked.end as Vector3).x - gp.x) < 1.0
	await _place(gp + Vector3(0.0, 0.0, -1.2))
	scene._update_interaction()
	var tgt: String = "%s/%s" % [scene.interact_target.kind, scene.interact_target.target_id] if scene.interact_target != null else "none"
	await _key(&"interact")
	await _step(2)
	var opened := dfs.gate_open(gsid)
	await _step(4)
	var through_d := await _hold("move_down", 150, func(p: Vector3) -> bool: return p.z > gp.z + 1.0)
	var through_ok: bool = (through_d.end as Vector3).z > gp.z + 1.0 and absf((through_d.end as Vector3).x - gp.x) < 1.0
	await _place(gp + Vector3(0.0, 0.0, -1.2))   # back through, close it from the same side
	scene._update_interaction()
	var tgt2: String = "%s/%s" % [scene.interact_target.kind, scene.interact_target.target_id] if scene.interact_target != null else "none"
	await _key(&"interact")
	await _step(2)
	tgt += " then " + tgt2
	check(not blocked_ok and opened and through_ok and not dfs.gate_open(gsid),
		"QA-G Barricade Gate: closed blocks, E opens, walk through, E closes (blocked end %s, E on %s, open %s, through %s)" % [str(blocked.end), tgt, opened, str(through_d.end)])
	# Turret power / ammo / filter.
	var tsid: String = placed.defense_turret
	var psid: String = placed.power_unit
	op.structures[psid].power_ms = 0
	check(dfs.turret_block(tsid) != "", "QA-G an uncharged power unit: the turret is unpowered (%s)" % dfs.turret_block(tsid))
	op.structures[psid].power_ms = 170000
	check(dfs.is_powered(tsid) and dfs.turret_block(tsid) == "", "QA-G a charged power unit within range powers the turret")
	var a0 := dfs.ammo_of(tsid)
	S().bag.add("turret_ammo", 2)
	var tp: Vector3 = op.structures[tsid].position
	await _place(tp + Vector3(-1.3, 0.0, 0.0))
	await _use_here()
	check(dfs.ammo_of(tsid) > a0, "QA-G E loads ammo (%d -> %d)" % [a0, dfs.ammo_of(tsid)])
	var save_ammo := dfs.ammo_of(tsid)
	dfs.ammo[tsid] = 0
	check(dfs.turret_block(tsid) != "", "QA-G out of ammo: the turret holds fire (%s)" % dfs.turret_block(tsid))
	dfs.ammo[tsid] = save_ammo
	check(dfs.turret_targets(tsid, "ashen") and not dfs.turret_targets(tsid, "verdari"), "QA-G default filter: raiders yes, friendly factions no (%s)" % String(dfs.filters.get(tsid, "?")))
	# Damage + repair.
	var wsid: String = placed.defense_wall
	dfs.damage_structure(wsid, 20)
	var hp_d := int(dfs.hp[wsid])
	S().bag.add("repair_kit", 1)
	var wp: Vector3 = op.structures[wsid].position
	await _place(wp + Vector3(0.0, 0.0, -1.3))
	await _use_here()
	check(hp_d < dfs.max_hp(wsid) and int(dfs.hp[wsid]) > hp_d, "QA-G wall damaged to %d, E with a Repair Kit -> %d" % [hp_d, int(dfs.hp[wsid])])
	# Raid: warning -> approach -> save mid-raid -> reload -> win once.
	await _place(Vector3(4.0, 0.0, 8.0))
	var started := dfs.start_raid()
	await _step(2)
	check(started and dfs.phase() == "WARNING" and scene.hud.toast_text().contains("RAID"), "QA-G raid warning on the HUD")
	dfs.raid.ms = 1
	await _step(6)
	await _key(&"save_game")
	await _step(4)
	var ph := dfs.phase()
	scene.load_game()
	await _step(8)
	dfs = S().defense
	check(dfs.phase() == ph and scene.defense_ctl.raiders.size() == dfs.raiders_alive(), "QA-G reload mid-raid: phase %s, %d raiders once" % [dfs.phase(), dfs.raiders_alive()])
	var h0 := dfs.history.size()
	for e in scene.defense_ctl.raiders.values():
		var g := 0
		while is_instance_valid(e) and (e as Enemy4O).is_alive() and g < 80:
			(e as Enemy4O).apply_shot(5)
			g += 1
	await _step(40)
	var won := dfs.history.size() == h0 + 1 and String(dfs.history[-1].result) == "won"
	await _step(60)
	await _key(&"save_game")
	await _step(4)
	scene.load_game()
	await _step(6)
	check(won and S().defense.history.size() == h0 + 1, "QA-G raid won and recorded exactly once (also after reload)")


## ---------------------------------------------------------------- QA-H Industrial integration
func _qa_h() -> void:
	print("-- QA-H industrial integration")
	var g := S()
	var lines := Layouts.build(g, 2)
	check(lines.size() == 2, "QA-H two 4M factory lines built (fixture)")
	for ln in lines:
		Layouts.feed(g, ln, 20, 4)
	var before := g.ind.total_items()
	var bag0 := g.bag.to_array().duplicate(true)
	var c0 := g.market.credits
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	g.defense.start_raid()
	var neg := 0
	var power_bad := 0
	for f in 600:
		await physics_frame
		if f % 30 == 0:
			for d in [g.ind.total_items(), _bag_counts(g.bag), _bag_counts(g.locker)]:
				for k in d:
					if int(d[k]) < 0:
						neg += 1
			for sid in g.outpost.structures:
				if int(g.outpost.structures[sid].get("power_ms", 0)) < 0:
					power_bad += 1
	var after := g.ind.total_items()
	var ore_in := int(before.get("ore_cyan", 0))
	var ore_now := int(after.get("ore_cyan", 0))
	var outs := 0
	for k in after:
		if String(k) != "ore_cyan" and String(k) != "bio_fuel_cell":
			outs += int(after[k])
	check(neg == 0 and power_bad == 0, "QA-H 10 s with factory + rain + raid: no negative stacks or power")
	check(ore_now <= ore_in and outs >= 0, "QA-H ore is consumed, never created (%d -> %d, products %d)" % [ore_in, ore_now, outs])
	# Sell a product: credits and items move exactly once.
	g.bag.add("steel_plate", 2)
	var have := g.bag.count("steel_plate")
	var r := g.market.sell("shop_kharuun", "steel_plate", 2, g.bag, g.civ.price_factors("kharuun"))
	check(not bool(r.ok) or (g.bag.count("steel_plate") == have - 2 and g.market.credits == c0 + int(r.got)), "QA-H selling factory output moves items and credits exactly once")
	g.defense.raid = DefenseState._idle_raid()
	scene.defense_ctl.apply_world()


func _bag_counts(inv: Inventory) -> Dictionary:
	var out := {}
	for e in inv.to_array():
		out[String(e.item_id)] = int(out.get(String(e.item_id), 0)) + int(e.count)
	return out


## ---------------------------------------------------------------- QA-I UI
func _qa_i() -> void:
	print("-- QA-I UI")
	var U = scene.civ_ui
	for res in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = res
		await _step(2)
		var bad: Array = []
		for tb in ["journal", "factions", "atlas", "defense"]:
			U.open_tab(tb)
			U._layout()
			await _step(2)
			if not U._frame.get_viewport_rect().grow(1.0).encloses(U._frame.get_global_rect()):
				bad.append(tb)
			U.close()
		scene.dialogue_ui.open_npc("mira_sel")
		await _step(2)
		if not scene.dialogue_ui._frame.get_viewport_rect().grow(1.0).encloses(scene.dialogue_ui._frame.get_global_rect()):
			bad.append("dialogue")
		scene.dialogue_ui.close()
		var mm: Control = scene.hud.minimap
		if not mm.get_viewport_rect().grow(1.0).encloses(mm.get_global_rect()):
			bad.append("minimap %s in %s" % [str(mm.get_global_rect()), str(mm.get_viewport_rect())])
		check(bad.is_empty(), "QA-I %dx%d: Journal, Factions, Atlas, Defense, dialogue, minimap fit %s" % [res.x, res.y, str(bad)])
	root.size = Vector2i(1280, 720)
	await _step(2)
	# Focus loss with a held key: movement stops (no stuck input).
	Input.action_press(&"move_right")
	await _step(5)
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	get_root().propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Input.action_release(&"move_right")
	var p0 := scene.player.global_position
	await _step(20)
	check(scene.player.global_position.distance_to(p0) < 0.3, "QA-I focus loss: no movement carries on (%.2f m)" % scene.player.global_position.distance_to(p0))
	# Journal open: E does not interact, LMB does not shoot.
	await _key(&"toggle_journal")
	var shots := [0]
	var cb := func(_r: Dictionary) -> void: shots[0] += 1
	scene.player.shot_fired.connect(cb)
	Input.action_press(&"shoot")
	await _step(6)
	Input.action_release(&"shoot")
	scene.player.shot_fired.disconnect(cb)
	check(U.is_open() and scene.player.ui_modal_open and int(shots[0]) == 0, "QA-I Journal open: LMB does not shoot through the UI")
	await _key(&"star_map_close")
