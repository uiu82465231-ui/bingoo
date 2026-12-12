extends SceneTree
## Phase 4V-III V3-06: a Guardian fought with the real input pipeline only.
##   godot --headless --path . -s res://tests/qa/test_guardian_real_4v3_qa.gd -- vespara|kryolith|neravoss
##
## What is allowed: a fixture that PLACES the explorer outside the arena (and the default starter loadout: Pulse Rifle tier 1,
## no armour, no modules, 5 HP). What is NOT done during the fight: no HP edit, no invulnerability, no boss HP edit, no debug
## kill, no teleport, no cooldown reset, no ammo cheat, no HP written by test code. Every action is a held key or a real mouse
## event: WASD, Dash, RMB (lock), LMB / shoot, E (claim, altar), V (dive), K (save), L (load).
## 4W-01B: healing is the game's own Restorative Broth used from the Quickbar (SandboxState4S.use_quickbar_slot, the call the
## Quickbar button makes); the broths are a labelled FIXTURE grant. It is used only BETWEEN fights (before the rematch), never
## mid-fight, so a fight result never depends on healing. The rematch altar needs E, then E again to confirm (4W-01B B6).
## The "agent" reads the boss state (telegraph, lunge line) the way a person reads the telegraph ring; it is not a human and its
## reaction time is one physics frame, so a win here shows the fight is possible, not that it is fair or fun to a person.
## Tests write only under user://test_saves/.

const RealWalk := preload("res://tests/support/real_walk.gd")
const SAVE_PATH := "user://test_saves/guardian_real_4v3.json"
const MAX_FRAMES := 14400   # 240 s of game time (4W-01B fights are 45-150 s by design)
var passed := 0
var failed := 0
var scene: ForestLanding
var gid := "vespara"
var no_dodge := false   # second argument "nododge": stand and shoot, never read a telegraph (measures how dangerous the fight is)
var m := {}
var fight_weapon := "pulse_rifle"
var trace := false   # "trace": print positions / lock / state every 2 s (diagnostics)
var difficulty := "standard"   # 4W-01B: optional "diff=explorer|standard|hardcore" (the save's state.p2.difficulty)
var shoot_max := 13.0
var keep_near := 6.0
var keep_far := 10.0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		gid = String(args[0])
	no_dodge = args.size() > 1 and String(args[1]) == "nododge"
	# 4W-01A: optional "weapon=<id>" (any position after the Guardian id) selects the fight weapon; default = starter Pulse Rifle.
	for a in args:
		if String(a).begins_with("weapon="):
			fight_weapon = String(a).substr(7)
		if String(a) == "trace":
			trace = true
		if String(a).begins_with("diff="):
			difficulty = String(a).substr(5)
	# watchdog: a script error inside a coroutine would otherwise leave the process running forever
	create_timer(2400.0).timeout.connect(func() -> void:
		print("WATCHDOG: 2400 s wall clock, stopping")
		print("METRICS ", JSON.stringify(m))
		quit(2))
	_run()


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
	await _step(2)


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## 4W-01B: walk with WASD along a grid path around walls and crystal spires (RealWalk.plan), not in a straight line. The
## 4W-01A "Kryolith + Venom pedestal 2.3 m short" case was the straight walk stopping against the central spire.
func _walk_planned(goal: Vector3) -> Dictionary:
	var space := scene.player.get_world_3d().direct_space_state
	var pts: Array = RealWalk.plan(space, scene.player.global_position, goal, 6.0, 0.5, 0.55)
	if pts.size() > 1:
		pts.remove_at(0)
	pts.append(goal)
	return await RealWalk.walk_route(self, scene.player, pts, 300, 0.6)


## 4W-05D: hostile nodes within r metres of the explorer (name, class, distance, state): the attribution for an unexplained hit.
func _near_hostiles(r: float) -> Array:
	var out: Array = []
	for n in get_nodes_in_group("enemy"):
		if n is Node3D and is_instance_valid(n):
			var d := (n as Node3D).global_position.distance_to(scene.player.global_position)
			if d <= r:
				out.append({"name": String(n.name), "class": String(n.get_class()), "script": String((n.get_script() as Script).resource_path) if n.get_script() != null else "", "dist": snappedf(d, 0.1)})
	for g in ["wildlife", "creature", "hostile"]:
		for n in get_nodes_in_group(g):
			if n is Node3D and is_instance_valid(n):
				var d2 := (n as Node3D).global_position.distance_to(scene.player.global_position)
				if d2 <= r:
					out.append({"name": String(n.name), "group": g, "dist": snappedf(d2, 0.1)})
	return out


## 4W-05D D2: the legitimate way from the ship to Kryolith's altar with WASD only (never a teleport). A straight line from the Gate
## is stopped by a crystal at (50.2, -3.6); the last approach is planned around it.
func _walk_ship_to_kryolith_altar() -> Dictionary:
	var legs: Array = []
	var ok := true
	for goal in [Vector3(0.0, 0.0, 12.6), Vector3(-0.2, 0.0, 9.4), Vector3(8.0, 0.0, 6.0), Vector3(34.5, 0.0, 5.0), Vector3(41.0, 0.0, 4.5), Vector3(44.5, 0.0, 0.0)]:
		var r: Dictionary = await RealWalk.walk_to(self, scene.player, goal, 900, 0.8)
		legs.append({"goal": str(goal), "reached": r.reached})
		if not bool(r.reached):
			ok = false
			break
	if ok:
		# the straight line toward the arena: a person tries it first and is stopped by the crystal near (50.2, -3.6)
		var straight: Dictionary = await RealWalk.walk_to(self, scene.player, Vector3(50.0, 0.0, -8.0), 600, 0.8)
		legs.append({"goal": "straight toward the arena (50, -8)", "reached": straight.reached, "stopped_at": str(straight.end)})
		await _step(30)
		var goal2 := Vector3(53.0, 0.0, -9.0)
		var pts: Array = RealWalk.plan(scene.player.get_world_3d().direct_space_state, scene.player.global_position, goal2, 14.0, 0.5, 0.55)
		if pts.size() > 1:
			pts.remove_at(0)
		pts.append(goal2)
		var rp: Dictionary = await RealWalk.walk_route(self, scene.player, pts, 300, 0.8)
		legs.append({"goal": "planned approach to the altar", "points": pts.size(), "reached": rp.reached})
		ok = bool(rp.reached)
	await _step(60)
	return {"reached": ok, "legs": legs}


func _steer(dir: Vector3) -> void:
	_hold("move_right", dir.x > 0.3)
	_hold("move_left", dir.x < -0.3)
	_hold("move_down", dir.z > 0.3)
	_hold("move_up", dir.z < -0.3)


func _run() -> void:
	print("=== STARLiT 4V-III real-input Guardian fight: %s ===" % gid)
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
	var st: GameState1B = scene.state
	st.p2.difficulty = difficulty
	if gid == "vespara":
		# FIXTURE (4W-05B arena ownership): the Phase 2A Brood Mother was cleared earlier on this trip. Its nest is inside
		# Vespara's arena; while it lives, walking in is the Brood Mother's fight and Vespara keeps sleeping.
		# Recorded through the real Phase2AState.boss_defeated (its drop stays on the ground, so the nest does not regrow on trip start).
		st.p2.boss_defeated((scene.phase2a.nest.get_node("DropPoint") as Node3D).global_position)
		scene.phase2a.apply_world()
	scene.guardian_ctl.apply_world()   # Guardians read the difficulty when they are set up
	m = {"guardian": gid, "difficulty": difficulty, "mode": "no_dodge (stands and shoots)" if no_dodge else "reads telegraphs, strafes + dashes", "fixture": "explorer placed outside the arena; starter loadout (weapon tier %d, armour tier %d, modules %d)" % [st.guardians.weapon_tier, st.guardians.armor_tier, st.guardian4r.equipped_modules.size()]}
	if fight_weapon != "pulse_rifle":
		# FIXTURE (preparation only, 4W-01A): the weapon is crafted through SandboxState4S.craft_weapon with granted materials;
		# a Guardian weapon also needs the earlier Guardian's attunement, which is set here (it is not the Guardian being fought).
		var wdef0: Dictionary = st.s4s.weapon_def(fight_weapon)
		for k in (wdef0.get("craft_cost", {}) as Dictionary):
			st.locker.add(String(k), int(wdef0.craft_cost[k]) * 2)
		var greq := String(wdef0.get("guardian_req", ""))
		if greq != "":
			check(greq != gid, "fixture: the Guardian weapon comes from another Guardian (%s), not from %s" % [greq, gid])
			st.guardian4r.attuned[greq] = true
		var cr := st.s4s.craft_weapon(fight_weapon, st.bag, st.locker)
		st.s4s.equip_primary(fight_weapon)
		check(bool(cr.ok) and st.s4s.primary_weapon == fight_weapon, "fixture: %s crafted with granted materials and equipped (%s)" % [fight_weapon, str(cr)])
		var rng := float(wdef0.get("range", 14.0))
		shoot_max = minf(13.0, rng - 0.3)
		keep_near = minf(6.0, rng * 0.5)
		keep_far = minf(10.0, rng * 0.85)
		m["fixture"] = String(m["fixture"]) + "; weapon %s crafted from granted materials%s; stand-off %.1f-%.1f m, fires within %.1f m" % [fight_weapon, (" (+ %s attunement set)" % greq) if greq != "" else "", keep_near, keep_far, shoot_max]
	m["weapon"] = fight_weapon
	# FIXTURE (4W-01B): three Restorative Broths in the bag, put on Quickbar slot 3; used only between fights.
	st.bag.add("restorative_broth", 3)
	st.s4s.set_quickbar_slot(2, "restorative_broth")
	m["fixture"] = String(m["fixture"]) + "; 3 Restorative Broth granted (Quickbar slot 3, used between fights only)"
	m["weapon_interval_ms"] = snappedf(st.s4s.weapon_interval_s(fight_weapon) * 1000.0, 0.1)
	var cfg: Dictionary = GuardianController.ARENAS[gid]
	var home: Vector3 = cfg.home
	var rect: Rect2 = cfg.rect
	# Start outside the arena, east of it (4-8 m from its edge), then walk in.
	var start := Vector3(rect.end.x + 8.0, 0.0, home.z)
	var route: Array = [home + Vector3(3.0, 0.0, 0.0)]
	if gid == "vespara":
		# the way 2A uses: from the violet clearing, west, then into the carved nest clearing
		start = Vector3(-3.0, 0.0, -9.0)
		route = [Vector3(-6.5, 0.0, -9.0), Vector3(-9.5, 0.0, -7.0), Vector3(-10.6, 0.0, -8.0)]
	if gid == "kryolith":
		# the Highlands are closed on the east, south and west; the only way in is the north passage from the wetlands (x 49.5..54)
		start = Vector3(51.8, 0.0, -19.0)
		route = [Vector3(51.8, 0.0, -15.2)]
	if gid == "neravoss":
		start = Vector3(52.0, 0.0, -21.0)
	scene.frontier_ctl.ensure_floor_for(start)
	await _step(2)
	scene.player.reset_to(start + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(30)
	check(not rect.has_point(Vector2(scene.player.global_position.x, scene.player.global_position.z)), "starts outside the arena rect (%s)" % str(scene.player.global_position))
	if gid == "neravoss":
		# FIXTURE (preparation only): the legitimate underwater progression is Basic Rebreather -> Pressure Suit. The materials are
		# granted, then the two real recipes are crafted with GameState1B.craft(); no gear flag is set by hand.
		var crafted: Array = []
		for rid in ["craft_basic_rebreather", "craft_pressure_suit"]:
			for ing in st.db.recipe(rid).inputs:
				st.locker.add(String(ing.item_id), int(ing.count))
			var cerr := st.craft(rid)
			crafted.append("%s:%s" % [rid, "ok" if cerr == "" else cerr])
		m["prep"] = crafted
		m["fixture"] = String(m["fixture"]) + "; plus crafted Basic Rebreather and Pressure Suit (materials granted, real recipes)"
		check(st.uw.has_gear("basic_rebreather") and st.uw.has_gear("pressure_suit"), "underwater gear crafted through the game's recipes %s (safe depth %.0f m, max O2 %.0f)" % [str(crafted), st.uw.safe_depth_m(), st.uw.max_oxygen()])
		# dive with the real V key, then swim to the Crystal Abyss arena with WASD
		await _press_once("dive", 3)
		check(scene.player.diving, "V toggles the dive (diving=%s, oxygen %.0f)" % [str(scene.player.diving), st.uw.oxygen])
		var r0: Dictionary = await RealWalk.walk_route(self, scene.player, [Vector3(52.0, 0.0, -45.0), Vector3(52.0, 0.0, -62.0), Vector3(home.x, 0.0, home.z + 5.0)], 600, 0.8)
		m["swim_in"] = {"reached": r0.reached, "end": str(r0.end), "oxygen_after": snappedf(st.uw.oxygen, 0.1)}
		check(bool(r0.reached), "swam to the Crystal Abyss arena with WASD (oxygen %.0f, route result %s)" % [st.uw.oxygen, str(r0)])
	else:
		var r1: Dictionary = await RealWalk.walk_route(self, scene.player, route, 500, 0.8)
		check(bool(r1.reached), "walked into the arena with WASD (%s)" % str(r1.end))
	await _step(20)
	var boss: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	check(boss != null and is_instance_valid(boss), "boss exists in its arena")
	if boss == null:
		print("METRICS ", JSON.stringify(m))
		quit(1)
		return
	check(boss.is_engaged() or boss.boss_state == GuardianBoss.BossState.AWAKENING, "walking in triggers the encounter (state %d)" % boss.boss_state)
	await _fight(boss)
	await _after(boss)
	await _rematch()
	scene.saver.delete_save()
	print("METRICS ", JSON.stringify(m))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _fight(boss: GuardianBoss, key := "fight") -> void:
	var st: GameState1B = scene.state
	var p: PlayerController = scene.player
	var hp0 := boss.max_hp
	var php0 := p.hp
	print("    [fight start] player hp %d/%d at %s, boss %s state %d, locked=%s" % [p.hp, p.max_hp, str(p.global_position), str(boss.global_position), boss.boss_state, str(p.click_orders.has_locked_target())])
	var frames := 0
	var telegraphs := 0
	var hits_taken := 0
	var dmg_taken := 0
	var shots := 0
	var weak_frames := 0
	var last_state: int = boss.boss_state
	var last_php := p.hp
	var last_ready := true
	var dodge_dir := Vector3.ZERO
	var dash_done := false
	var relock_cd := 0
	var first_hit_frame := -1
	var deaths := 0
	var hp_log: Array = []
	var last_boss_hp := boss.hp
	var prev_hp := boss.hp
	var hit_sum := 0.0
	var last_phase: int = boss.phase
	var healing := 0
	var seq_seen: int = boss.attack_seq
	var o2_start := st.uw.oxygen
	var o2_min := st.uw.oxygen
	var rep_live: Dictionary = boss.combat_report()
	# stuck detection: when an escape makes no progress (terrain, a crystal, a wall), try the side directions in turn
	var stuck_pos := p.global_position
	var stuck_frames := 0
	var stuck_turn := 0
	# line of sight: firing with no damage for 1.5 s (a rock / spire in the way: the game shows BLOCKED) -> strafe sideways
	var no_dmg_frames := 0
	var strafe_left := 0
	var strafe_sign := 1.0
	while frames < MAX_FRAMES:
		if not is_instance_valid(boss):
			boss = scene.guardian_ctl.bosses.get(gid)
			if boss == null or not is_instance_valid(boss):
				await physics_frame
				frames += 1
				if st.guardians.is_defeated(gid):
					break
				continue
		if boss.boss_state == GuardianBoss.BossState.DEFEATED:
			break
		frames += 1
		var pp := p.global_position
		var bb := boss.global_position
		var to_p := Vector3(pp.x - bb.x, 0.0, pp.z - bb.z)
		var dist := to_p.length()
		var bs: int = boss.boss_state
		# lock: a real right-click on the boss body when the lock is lost
		relock_cd -= 1
		if (not p.click_orders.has_locked_target() or p.click_orders.target != boss) and relock_cd <= 0 and bs != GuardianBoss.BossState.DEFEATED:
			Input.action_release("shoot")
			_steer(Vector3.ZERO)
			var sp := scene.camera_rig.camera.unproject_position(boss.global_position + Vector3.UP * 1.6)
			await _rmb(sp)
			relock_cd = 30
		# movement (4W-01B): read the marked danger areas (GuardianBoss.danger_zones(): the telegraphs and placed hazards a
		# person sees) and walk / dash / sprint-swim to the nearest free point; otherwise keep a stand-off distance.
		var p2 := Vector2(pp.x, pp.z)
		var arena: Rect2 = boss.arena_rect
		var next_wave: Array = []
		var urgent := 9.0
		var pulled := false
		if not no_dodge:
			var dz: Array = boss.danger_zones()
			var t_next := INF
			for z in dz:
				if float(z.t_end) > 0.0:
					t_next = minf(t_next, float(z.t_damage))
			for z in dz:
				if float(z.t_end) > 0.0 and float(z.t_damage) <= t_next + 0.3:
					next_wave.append(z.shape)
					if GuardianAttacks4W.contains(z.shape, p2):
						urgent = minf(urgent, float(z.t_damage))
						pulled = pulled or bool(z.get("pull", false))
			if seq_seen != boss.attack_seq:
				seq_seen = boss.attack_seq
				telegraphs += 1
		if no_dodge:
			_steer(Vector3.ZERO)
			Input.action_release("dash")
		elif urgent < 9.0:
			# prefer a spot outside every marked area (a quake's later ring too) when one is in reach; else outside the next wave
			var all_shapes: Array = []
			for z in boss.danger_zones():
				if float(z.t_end) > 0.0:
					all_shapes.append(z.shape)
			var pref := Vector2(to_p.x, to_p.z) if dist < keep_near else Vector2.ZERO
			var esc = GuardianAttacks4W.escape_point(all_shapes, p2, arena, minf(7.0, 4.0 * maxf(0.3, urgent + 0.2)), pref, boss.arena_grid)
			if esc == null:
				esc = GuardianAttacks4W.escape_point(next_wave, p2, arena, 7.0, pref, boss.arena_grid)
			var go := Vector3.ZERO
			if esc != null:
				var dv: Vector2 = esc - p2
				go = Vector3(dv.x, 0.0, dv.y).normalized() if dv.length() > 0.05 else Vector3.ZERO
			if go != Vector3.ZERO:
				stuck_frames += 1
				if stuck_frames >= 6:
					if pp.distance_to(stuck_pos) < 0.12:
						stuck_turn = (stuck_turn % 3) + 1
					else:
						stuck_turn = 0
					stuck_pos = pp
					stuck_frames = 0
				if stuck_turn != 0:
					go = go.rotated(Vector3.UP, [0.0, PI * 0.5, -PI * 0.5, PI][stuck_turn])
			dodge_dir = go
			_steer(go)
			# dash on foot when the hit is close; underwater the dash key is the sprint-swim and is held while escaping
			if scene.player.diving:
				_hold("dash", true)
			elif urgent < 0.45 and not dash_done:
				Input.action_press("dash")
				dash_done = true
			else:
				Input.action_release("dash")
		else:
			dodge_dir = Vector3.ZERO
			dash_done = false
			Input.action_release("dash")
			var want := Vector3.ZERO
			if strafe_left > 0:
				strafe_left -= 1
				want = Vector3(-to_p.z, 0.0, to_p.x).normalized() * strafe_sign
			elif dist < keep_near:
				want = to_p.normalized()
			elif dist > keep_far:
				want = -to_p.normalized()
			# keep inside the arena
			var ar: Rect2 = boss.arena_rect
			if not ar.grow(-1.2).has_point(Vector2(pp.x, pp.z)):
				var c := Vector3(ar.get_center().x, 0.0, ar.get_center().y)
				want = (c - pp).normalized()
			# never step into a marked area
			if want != Vector3.ZERO and not next_wave.is_empty() and GuardianAttacks4W.inside_any(next_wave, p2 + Vector2(want.x, want.z) * 0.8):
				want = Vector3.ZERO
			_steer(want)
		# shoot (real action) whenever the boss is locked and in the rifle's reach
		_hold("shoot", p.click_orders.has_locked_target() and dist <= shoot_max and bs not in [GuardianBoss.BossState.DORMANT, GuardianBoss.BossState.RESETTING])
		await physics_frame
		await process_frame
		if not is_instance_valid(boss):
			last_boss_hp = 0.0
			continue
		last_boss_hp = boss.hp
		last_phase = boss.phase
		rep_live = boss.combat_report()
		# bookkeeping (reads only)
		if boss.hp < prev_hp - 0.5:
			var drop := prev_hp - boss.hp
			if drop >= 5.0:
				shots += 1
				hit_sum += drop
		if boss.hp < prev_hp - 0.5 or not Input.is_action_pressed("shoot"):
			no_dmg_frames = 0
		else:
			no_dmg_frames += 1
			if no_dmg_frames >= 90 and strafe_left <= 0:
				strafe_left = 45
				strafe_sign = -strafe_sign
				no_dmg_frames = 0
		prev_hp = boss.hp
		if boss.weak_point_open:
			weak_frames += 1
		if p.hp < last_php:
			print("    [hit] frame %d  player hp %d -> %d  boss_state %d (phase %d) attack %s  dist %.2f  from %s  boss %s  player %s  dodge_dir %s" % [frames, last_php, p.hp, bs, boss.phase, boss.current_attack_id(), dist, str(p.last_hit_from), str(boss.global_position), str(p.global_position), str(dodge_dir)])
			hits_taken += 1
			dmg_taken += last_php - p.hp
			if first_hit_frame < 0:
				first_hit_frame = frames
		if p.hp > last_php:
			healing += p.hp - last_php
		last_php = p.hp
		last_state = bs
		if st.uw.diving:
			o2_min = minf(o2_min, st.uw.oxygen)
		if trace and frames % 120 == 0:
			print("    [trace] t %.0f  boss %s hp %.0f state %d  player %s hp %d  dist %.2f  locked %s  shoot %s  dz %d" % [frames / 60.0, str(boss.global_position), boss.hp, boss.boss_state, str(p.global_position), p.hp, dist, str(p.click_orders.has_locked_target()), str(Input.is_action_pressed("shoot")), boss.danger_zones().size()])
		if frames % 60 == 0:
			hp_log.append([frames / 60, int(boss.hp), p.hp])
		if p.is_down or scene.dying:
			deaths += 1
			break
	for a in ["move_left", "move_right", "move_up", "move_down", "dash", "shoot"]:
		Input.action_release(a)
	if is_instance_valid(boss):
		rep_live = boss.combat_report()
	var rep: Dictionary = rep_live
	var won := st.guardians.is_defeated(gid) if key == "fight" else (not scene.state.guardian4r.rematch_active.has(gid))
	var secs := float(frames) / float(Engine.physics_ticks_per_second)
	m[key] = {"won": won, "deaths": deaths, "seconds": snappedf(secs, 0.01), "frames": frames, "boss_max_hp": hp0, "boss_hp_end": int(last_boss_hp),
		"player_hp_start": php0, "player_hp_end": p.hp, "hits_taken": hits_taken, "damage_taken": dmg_taken, "healing_used": healing,
		"telegraphs": telegraphs, "attacks_executed": rep.get("attacks_executed", {}), "player_hits_by_attack": rep.get("player_hits", {}),
		"attacks_avoided": rep.get("dodged", {}), "hazards_spawned": rep.get("hazards_spawned", 0), "hazards_peak": rep.get("hazards_peak", 0),
		"weak_windows": rep.get("weak_windows", 0), "recover_windows": rep.get("recover_windows", 0), "difficulty": rep.get("difficulty", ""),
		"oxygen_start": snappedf(o2_start, 0.1), "oxygen_min": snappedf(o2_min, 0.1), "weapon": fight_weapon, "hits_landed": shots, "avg_damage_per_hit": snappedf(hit_sum / maxf(1.0, float(shots)), 0.1),
		"effective_dps": snappedf(float(hp0 - last_boss_hp) / maxf(0.01, secs), 0.1), "weak_point_seconds": snappedf(float(weak_frames) / 60.0, 0.1),
		"first_hit_at_s": snappedf(float(first_hit_frame) / 60.0, 0.1) if first_hit_frame >= 0 else -1.0, "phase_end": last_phase,
		"timeline_s_bosshp_playerhp": hp_log.slice(0, 40)}
	check(won, "%s %sdefeated by real input in %.1f s (deaths %d, hits taken %d, %d attacks)" % [gid, "rematch " if key != "fight" else "", secs, deaths, hits_taken, telegraphs])


func _after(_boss) -> void:
	var st: GameState1B = scene.state
	if not st.guardians.is_defeated(gid):
		return
	await _step(30)
	var ped: Interactable = scene.guardian_ctl.pedestals.get(gid)
	check(ped != null and is_instance_valid(ped), "reward pedestal appears after the victory")
	if ped == null:
		return
	var core_id := String(st.guardians.guardian_def(gid).get("core_id", ""))
	var before := st.bag.total() + st.locker.total()
	var wr: Dictionary = await _walk_planned(ped.global_position + Vector3(0.0, 0.0, 1.0))
	await _step(10)
	var it0: Interactable = scene.interact_target
	m["reward_walk"] = {"walk": str(wr), "pedestal": str(ped.global_position), "player": str(scene.player.global_position),
		"interact_target": (String(it0.kind) + " @ " + str(it0.global_position)) if it0 != null else "none"}
	print("    [reward] ", JSON.stringify(m["reward_walk"]))
	await _press_once("interact", 3)
	await _step(10)
	var claimed := st.guardians.is_reward_claimed(gid)
	m["reward"] = {"claimed": claimed, "core": core_id, "has_core": st.guardians.has_core(core_id), "items_gained": st.bag.total() + st.locker.total() - before,
		"bag": st.bag.to_array(), "locker_total": st.locker.total()}
	check(claimed and st.guardians.has_core(core_id), "E at the pedestal claims the reward and the Core %s" % core_id)
	# 4W-01B B6 (finding 4V3-03): the Resonance Altar appears on the pedestal's spot once the reward is claimed. Repeated real E
	# presses must not start a fight: the altar is still charging, and once it is ready a single E only asks for a confirmation.
	var g4r0: GuardianProgression4R = st.guardian4r
	var items_claimed := st.bag.total() + st.locker.total()
	for _k in 3:
		await _press_once("interact", 3)
	await _step(100)
	await _press_once("interact", 3)
	await _step(10)
	var asked := scene.guardian_ctl.confirm_gid == gid
	m["repeat_e"] = {"rematch_started": g4r0.rematch_active.has(gid), "confirm_asked": asked, "items_delta": st.bag.total() + st.locker.total() - items_claimed}
	check(not g4r0.rematch_active.has(gid) and asked and st.bag.total() + st.locker.total() == items_claimed, "four repeated E presses after the claim start no fight and change no items (confirmation asked: %s)" % str(asked))
	# cancel: walk away from the altar
	var away_from := scene.player.global_position
	var away_log: Array = []
	var away_hp := [scene.player.hp]
	m["walk_away_pre"] = {"hp": scene.player.hp, "max_hp": scene.player.max_hp, "hunger": snappedf(st.route.hunger, 0.1), "thirst": snappedf(st.route.thirst, 0.1), "lamp": st.flashlight_on, "lamp_charge": snappedf(st.flashlight_charge, 0.1),
		"unlit_hazard": scene.get("_in_unlit"), "game_time_s": snappedf(st.game_time_ms / 1000.0, 0.1)}
	var on_away := func() -> void:
		if scene.player.hp != away_hp[0] or scene.dying:
			if away_log.size() < 4:
				away_log.append({"hp": scene.player.hp, "dying": scene.dying, "pos": str(scene.player.global_position), "frame": Engine.get_physics_frames(), "hurt_left": scene._hurt_left,
					"near": _near_hostiles(6.0)})
			away_hp[0] = scene.player.hp
	var away: Dictionary = await RealWalk.walk_to(self, scene.player, scene.player.global_position + Vector3(0.0, 0.0, 5.0), 200, 0.8, -1, on_away)
	await _step(10)
	m["walk_away"] = {"from": str(away_from), "to": str(scene.player.global_position), "reached": away.get("reached"), "min_y": away.get("min_y"), "last_safe": str(scene.last_safe_position), "hp_events": away_log, "hp_now": scene.player.hp,
		"hazards": scene.guardian_ctl.bosses.keys()}
	check(scene.guardian_ctl.confirm_gid == "" and not g4r0.rematch_active.has(gid), "walking away cancels the rematch confirmation")
	var dup := st.guardians.claim_reward(gid, st.bag, st.locker)
	check(not bool(dup.ok) and st.guardians.cores.count(core_id) == 1, "a second claim is refused (%s) and the Core count stays %d" % [String(dup.get("reason", "")), st.guardians.cores.count(core_id)])
	if gid == "neravoss":
		# safe exit: V surfaces; the explorer must be on valid ground with oxygen restored, not stuck below the floor
		await _press_once("dive", 3)
		await _step(40)
		# 4W-01B: fights are longer, so the explorer surfaces with less oxygen; it refills at the surface rate (25 / s), so wait
		# for the refill (bounded at 6 s) instead of expecting it after 40 frames
		var o2_surf := st.uw.oxygen
		var wait_f := 0
		while st.uw.oxygen < st.uw.max_oxygen() - 1.0 and wait_f < 360:
			await _step(1)
			wait_f += 1
		m["exit_refill"] = {"oxygen_at_surface": snappedf(o2_surf, 0.1), "refill_s": snappedf(float(wait_f) / 60.0, 0.01)}
		var pp := scene.player.global_position
		m["exit"] = {"diving": scene.player.diving, "pos": str(pp), "oxygen": snappedf(st.uw.oxygen, 0.1), "max_oxygen": st.uw.max_oxygen()}
		check(not scene.player.diving and pp.y > -0.5 and st.uw.oxygen >= st.uw.max_oxygen() - 1.0, "V surfaces safely after the victory (pos %s, oxygen %.0f / %.0f)" % [str(pp), st.uw.oxygen, st.uw.max_oxygen()])
	# real K save, then L load
	# 4W-05D: record where the explorer stands when K is pressed and whether that checkpoint is a supported floor (the load puts
	# the explorer back there, or at the ship when it is not: "Save loaded: unsafe checkpoint, returned to ship").
	m["save_point"] = {"player": str(scene.player.global_position), "last_safe": str(scene.last_safe_position), "supported": scene._supported_checkpoint(scene.last_safe_position)}
	await _press_once("save_game", 3)
	await _step(10)
	var items_after_save := st.bag.total() + st.locker.total()
	await _press_once("load_game", 3)
	await _step(30)
	var st2: GameState1B = scene.state
	var reloaded_ok := st2.guardians.is_defeated(gid) and st2.guardians.is_reward_claimed(gid) and st2.guardians.cores.count(core_id) == 1 and st2.bag.total() + st2.locker.total() == items_after_save
	m["after_load_pos"] = str(scene.player.global_position)
	m["reload"] = {"defeated": st2.guardians.is_defeated(gid), "claimed": st2.guardians.is_reward_claimed(gid), "core_count": st2.guardians.cores.count(core_id), "items": st2.bag.total() + st2.locker.total()}
	check(reloaded_ok, "K then L: defeat, claim and exactly one Core persist, item total unchanged (%d)" % items_after_save)


func _rematch() -> void:
	var st: GameState1B = scene.state
	if not st.guardians.is_reward_claimed(gid):
		return
	var g4r: GuardianProgression4R = st.guardian4r
	var core_id := String(st.guardians.guardian_def(gid).get("core_id", ""))
	if gid == "neravoss":
		# back down: V at the wetlands pool, then the same swim
		await _press_once("dive", 3)
		var rs: Dictionary = await RealWalk.walk_route(self, scene.player, [Vector3(52.0, 0.0, -45.0), Vector3(52.0, 0.0, -62.0), Vector3(54.2, 0.0, -66.4)], 600, 0.8)
		check(bool(rs.reached), "rematch: swam back to the arena (%s)" % str(rs.end))
	await _step(120)
	var altar: Interactable = scene.guardian_ctl.altars.get(gid)
	if altar == null and gid == "kryolith" and scene.player.global_position.distance_to(GuardianController.ARENAS[gid].home) > 12.0:
		# 4W-05D D2: after K / L the explorer can stand at the ship (here the agent died at 1 HP right after the claim and the clone
		# bay is the checkpoint). A real player walks back: ship ramp -> Frontier Gate -> the seam -> a planned approach around the
		# crystal at (50.2, -3.6). WASD only (RealWalk), no teleport. The altar must then exist and answer E.
		var start_pos := scene.player.global_position
		var nav: Dictionary = await _walk_ship_to_kryolith_altar()
		altar = scene.guardian_ctl.altars.get(gid)
		m["post_reload_navigation"] = {"from": str(start_pos), "to": str(scene.player.global_position), "legs": nav.legs, "reached": nav.reached,
			"chunk_loaded": scene.guardian_ctl._chunk_loaded(String(GuardianController.ARENAS[gid].chunk)), "altar_present": altar != null and is_instance_valid(altar)}
	if altar == null:
		print("    [altar debug] defeated=%s claimed=%s rematch_on=%s bosses=%s altars=%s chunk_loaded=%s pos=%s" % [str(st.guardians.is_defeated(gid)), str(st.guardians.is_reward_claimed(gid)), str(g4r.rematch_active.has(gid)), str(scene.guardian_ctl.bosses.keys()), str(scene.guardian_ctl.altars.keys()), str(scene.guardian_ctl._chunk_loaded(String(GuardianController.ARENAS[gid].chunk))), str(scene.player.global_position)])
	check(altar != null and is_instance_valid(altar), "the Resonance Altar stands in the arena after the first clear")
	if altar == null or not is_instance_valid(altar):
		return
	# legal healing between fights: Restorative Broth from the Quickbar (the Quickbar button's call), until full or none left
	var hp_before := scene.player.hp
	var used := 0
	while scene.player.hp < scene.player.max_hp and st.bag.count("restorative_broth") > 0 and used < 3:
		var qr := st.s4s.use_quickbar_slot(2, st.bag, st.locker)
		used += 1
		await _step(3)
		if not bool(qr.get("ok", false)):
			break
	m["between_fights_heal"] = {"hp_before": hp_before, "hp_after": scene.player.hp, "broths_used": used}
	await _walk_planned(altar.global_position + Vector3(0.0, 0.0, 1.0))
	await _step(10)
	var it1: Interactable = scene.interact_target
	print("    [altar] target %s, player %s, altar %s, armed %s" % [(String(it1.kind) + " @ " + str(it1.global_position)) if it1 != null else "none", str(scene.player.global_position), str(altar.global_position), str(scene.guardian_ctl.altar_armed(gid))])
	await _press_once("interact", 3)
	await _step(30)
	check(not g4r.rematch_active.has(gid) and scene.guardian_ctl.confirm_gid == gid, "first E on the altar only asks to confirm")
	await _press_once("interact", 3)
	await _step(30)
	check(g4r.rematch_active.has(gid), "the second E (confirm) starts the %s rematch" % gid)
	var boss2: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	check(boss2 != null and is_instance_valid(boss2), "a fresh boss appears for the rematch")
	if boss2 == null or not is_instance_valid(boss2):
		return
	await RealWalk.walk_to(self, scene.player, scene.player.global_position + Vector3(0.0, 0.0, 0.0), 2, 0.5)
	await _fight(boss2, "rematch_fight")
	await _step(40)
	check(g4r.rematch_pending.has(gid) or g4r.rematch_clears.get(gid, 0) >= 1, "rematch victory recorded (pending claim %s, clears %s)" % [str(g4r.rematch_pending.has(gid)), str(g4r.rematch_clears.get(gid, 0))])
	var altar2: Interactable = scene.guardian_ctl.altars.get(gid)
	if altar2 != null and is_instance_valid(altar2):
		var before := st.bag.total() + st.locker.total()
		await _walk_planned(altar2.global_position + Vector3(0.0, 0.0, 1.0))
		await _step(10)
		await _press_once("interact", 3)
		await _step(10)
		var gained := st.bag.total() + st.locker.total() - before
		m["rematch_reward"] = {"items_gained": gained, "pending_after": g4r.rematch_pending.has(gid), "cores": st.guardians.cores.count(core_id)}
		check(gained > 0 and not g4r.rematch_pending.has(gid) and st.guardians.cores.count(core_id) == 1, "altar E pays the rematch materials once (+%d items) and no second Core (count %d)" % [gained, st.guardians.cores.count(core_id)])
		await _press_once("interact", 3)
		await _step(10)
		check(st.bag.total() + st.locker.total() == before + gained and not g4r.rematch_active.has(gid), "pressing E again pays nothing more and starts no fight")
	else:
		check(false, "the altar is back after the rematch to pay the materials")
