extends SceneTree
## Phase 4W-01B Guardian combat QA (scene, deterministic). Real ForestLanding, real Guardians, real hit tests.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_guardian_combat_4w1b_qa.gd
##
## This is NOT a real-input fight (that is tests/qa/test_guardian_real_4v3_qa.gd). Here each attack is started on purpose
## (GuardianBoss._make_attack + TELEGRAPH, the same calls the scheduler makes) with the explorer placed at chosen spots, so
## every attack is checked the same way:
##   telegraph shown before any damage; telegraph / execute / recovery durations; inside -> one hit of the attack's damage;
##   outside, just outside the edge, moved away after the commit, behind a spire -> no hit; the hit happens exactly when the
##   explorer stands inside the marked shape (geometry = damage); heavy attacks open the weak point; markers and hazards are
##   cleaned up.
## Then: pause on menu / focus loss, defeat mid-attack, leaving the arena, reload during recovery, hazard cap, difficulty,
## Lance weak-point bonus, wildlife stand-down, rematch confirmation, reward overflow / save before-after claim, and 10
## cleanup cycles with node / orphan counts.
## FIXTURES (labelled): the explorer is placed and the HP / oxygen refilled BETWEEN isolated cases; a debug kill is used only
## in the "defeat mid-attack" case. Saves go to user://test_saves/ only.

const SAVE_PATH := "user://test_saves/guardian_combat_4w1b_qa.json"
const BS := GuardianBoss.BossState
var passed := 0
var failed := 0
var scene: ForestLanding
var results := {}

## Per Guardian: a free spot for the Guardian and a direction with room (checked against the arena grid below).
const SPOTS := {
	"vespara": {"b": Vector2(-12.4, -9.1), "d": Vector2(1.0, 0.0), "side": Vector2(0.0, 1.0)},
	"kryolith": {"b": Vector2(48.5, -11.0), "d": Vector2(1.0, 0.0), "side": Vector2(0.0, -1.0)},
	"neravoss": {"b": Vector2(50.0, -73.0), "d": Vector2(1.0, 0.0), "side": Vector2(0.0, 1.0)},
}


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("WATCHDOG: 1500 s wall clock")
		print("RESULT: %d passed, %d failed" % [passed, failed + 1])
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _run() -> void:
	print("=== STARLiT 4W-01B Guardian combat QA ===")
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
	for gid in ["vespara", "kryolith", "neravoss"]:
		await _guardian_attacks(gid)
	await _systems_kryolith()
	await _pause_and_focus()
	await _defeat_mid_attack()
	await _reload_during_recovery()
	await _difficulty()
	await _rewards_and_rematch()
	await _cleanup_cycles()
	scene.saver.delete_save()
	print("SUMMARY ", JSON.stringify(results))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


# --- helpers --------------------------------------------------------------------------------------------------------------

func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.1, p.y)


## Bring up the Guardian `gid` in its arena with the explorer at `ppos`, awake and idle (no scheduled attack).
func _boss(gid: String, ppos: Vector2) -> GuardianBoss:
	var cfg: Dictionary = GuardianController.ARENAS[gid]
	scene.frontier_ctl.ensure_floor_for(cfg.home)
	if bool(cfg.underwater):
		# FIXTURE: the legitimate dive gear (Basic Rebreather + Pressure Suit) crafted from granted materials, as in the
		# real-input fight; without it the depth itself hurts and every case would mix in pressure damage
		var st: GameState1B = scene.state
		for rid in ["craft_basic_rebreather", "craft_pressure_suit"]:
			var gear := "basic_rebreather" if rid == "craft_basic_rebreather" else "pressure_suit"
			if not st.uw.has_gear(gear):
				for ing in st.db.recipe(rid).inputs:
					st.locker.add(String(ing.item_id), int(ing.count))
				st.craft(rid)
		scene.state.uw.enter_dive(_v3(ppos))
		scene.player.diving = true
	if gid == "vespara" and scene.state.p2.nest.boss_alive:
		# FIXTURE (4W-05B arena ownership): the Phase 2A Brood Mother is recorded as cleared through Phase2AState.boss_defeated;
		# while it lives in the nest inside Vespara's arena, walking in is the Brood Mother's fight and Vespara keeps sleeping.
		scene.state.p2.boss_defeated((scene.phase2a.nest.get_node("DropPoint") as Node3D).global_position)
		scene.phase2a.apply_world()
	scene.player.reset_to(_v3(ppos))
	var b: GuardianBoss = null
	for _k in 90:
		await _step(1)
		b = scene.guardian_ctl.bosses.get(gid)
		if b != null and is_instance_valid(b):
			break
		if _k % 10 == 0:
			scene.guardian_ctl.apply_world()
	if b == null or not is_instance_valid(b):
		return null
	for _k in 120:
		if b.boss_state in [BS.COMBAT, BS.TELEGRAPH, BS.ATTACKING, BS.RECOVERING]:
			break
		await _step(1)
	b._gap = 999.0
	return b


## Isolated case setup (FIXTURE): Guardian at `bpos`, explorer at `ppos`, full HP / oxygen, no grace, no attack running.
func _prep(b: GuardianBoss, bpos: Vector2, ppos: Vector2) -> void:
	b._cancel_attack()
	b.clear_hazards()
	if b.boss_state != BS.COMBAT:
		b._enter_state(BS.COMBAT)
	b._gap = 999.0
	b._grace = 0.0
	b.position = Vector3(bpos.x, b.position.y, bpos.y)
	scene.player.reset_to(_v3(ppos))
	scene.player.hp = scene.player.max_hp
	scene.player.is_down = false
	if scene.player.diving:
		scene.state.uw.oxygen = scene.state.uw.max_oxygen()
	await _step(2)
	b.position = Vector3(bpos.x, b.position.y, bpos.y)
	b._grace = 0.0


func _tel_children(b: GuardianBoss) -> int:
	var n := 0
	if b == null or not is_instance_valid(b):
		return 0
	for c in b.get_children():
		if c.has_meta("shape") and not c.is_queued_for_deletion():
			n += 1
	return n


## Run one attack to its end. `move_to` (optional) relocates the explorer once the attack is committed (tracking over).
func _run_attack(b: GuardianBoss, aid: String, move_to = null, move_after_wave := false) -> Dictionary:
	var hp0 := scene.player.hp
	var hits0 := int(b.player_hits.get(aid, 0))
	b._make_attack(aid)
	b._enter_state(BS.TELEGRAPH)
	var a: Dictionary = b.attack
	var t_tel := float(a.get("t_tel", 0.0))
	var t_rec := float(a.get("t_rec", 0.0))
	var dmg := int(a.get("dmg", 0))
	var heavy := bool(a.get("heavy", false))
	var marker_at_start := _tel_children(b)
	var tel_f := 0
	var exec_f := 0
	var rec_f := 0
	var hp_drop_in_tel := false
	var moved := false
	var weak := false
	var shapes: Array = []
	var p_exec := Vector2.INF
	var in_shape := false
	var p_start := Vector2(scene.player.global_position.x, scene.player.global_position.z)
	var hit_while_out := false
	var f := 0
	var seen_exec := false
	while f < 900:
		await _step(1)
		f += 1
		var st: int = b.boss_state
		var pp := Vector2(scene.player.global_position.x, scene.player.global_position.z)
		if st == BS.TELEGRAPH:
			tel_f += 1
			if scene.player.hp < hp0:
				hp_drop_in_tel = true
			if move_to != null and not move_after_wave and not moved and float(b.attack.get("track_left", 0.0)) <= 0.0 and tel_f >= 3 and t_tel - float(tel_f) / 60.0 > 0.2:
				scene.player.reset_to(_v3(move_to))
				moved = true
		elif st == BS.ATTACKING:
			if not seen_exec:
				seen_exec = true
				for e in b.attack.get("shapes", []):
					shapes.append((e.shape as Dictionary).duplicate())
				for h in b.hazards:
					shapes.append((h.shape as Dictionary).duplicate())
				p_exec = pp
			exec_f += 1
			for e in b.attack.get("shapes", []):
				var t0 := float(e.delay)
				if b._state_t >= t0 and b._state_t <= t0 + float(e.active_s) + 1.0 / 60.0 and GuardianAttacks4W.contains(e.shape, pp):
					in_shape = true
			# "after the first wave": once the first shape's damage window is over
			if move_to != null and move_after_wave and not moved and b._state_t > float(b.attack.shapes[0].active_s) + 0.02:
				scene.player.reset_to(_v3(move_to))
				moved = true
		elif st == BS.RECOVERING:
			rec_f += 1
			weak = weak or b.weak_point_open
		elif seen_exec:
			b._gap = 999.0
			break
	# placed hazards keep working after the recovery: wait for them to expire
	var hz_f := 0
	while not b.hazards.is_empty() and hz_f < 600:
		var pp2 := Vector2(scene.player.global_position.x, scene.player.global_position.z)
		for h in b.hazards:
			if GuardianAttacks4W.contains(h.shape, pp2):
				in_shape = true
		b._gap = 999.0
		await _step(1)
		hz_f += 1
	await _step(2)
	var hits := int(b.player_hits.get(aid, 0)) - hits0
	return {"aid": aid, "t_tel": t_tel, "tel_s": float(tel_f) / 60.0, "t_rec": t_rec, "rec_s": float(rec_f) / 60.0, "exec_s": float(exec_f) / 60.0,
		"dmg": dmg, "heavy": heavy, "weak": weak, "marker_at_start": marker_at_start, "hp_drop_in_tel": hp_drop_in_tel,
		"hp_lost": hp0 - scene.player.hp, "hits": hits, "in_shape": in_shape, "p_exec": p_exec, "moved": moved,
		"markers_after": _tel_children(b), "hazards_after": b.hazards.size(), "hazard_s": hz_f / 60.0, "len": float(a.get("len", 0.0)), "p_start": p_start}


func _assert_case(gid: String, label: String, r: Dictionary, expect_hit: bool) -> void:
	var aid := String(r.aid)
	var tag := "%s %s [%s]" % [gid, aid, label]
	check(int(r.marker_at_start) >= 1 and not bool(r.hp_drop_in_tel), "%s: ground marker shown at telegraph start (%d), no damage during the %.2f s telegraph" % [tag, int(r.marker_at_start), float(r.tel_s)])
	check(absf(float(r.tel_s) - float(r.t_tel)) <= 0.05, "%s: telegraph lasts its data time (%.2f s, data %.2f)" % [tag, float(r.tel_s), float(r.t_tel)])
	check(absf(float(r.rec_s) - float(r.t_rec)) <= 0.05, "%s: recovery lasts %.2f s (data %.2f)" % [tag, float(r.rec_s), float(r.t_rec)])
	check(bool(r.weak) == bool(r.heavy), "%s: weak point open in recovery = heavy attack (%s)" % [tag, str(r.weak)])
	if int(r.dmg) > 0:
		check(bool(r.in_shape) == expect_hit, "%s: the explorer %s the marked area when it fired (expected %s)" % [tag, "was in" if bool(r.in_shape) else "was outside", "in" if expect_hit else "out"])
		check((int(r.hits) == 1) == bool(r.in_shape) and int(r.hits) <= 1, "%s: geometry = damage: %d hit(s), inside=%s" % [tag, int(r.hits), str(r.in_shape)])
		check(int(r.hp_lost) == (int(r.dmg) if int(r.hits) == 1 else 0), "%s: HP lost %d (attack damage %d, single hit)" % [tag, int(r.hp_lost), int(r.dmg)])
	check(int(r.markers_after) == 0 and int(r.hazards_after) == 0, "%s: markers and hazards cleaned up (markers %d, hazards %d)" % [tag, int(r.markers_after), int(r.hazards_after)])
	results["%s/%s/%s" % [gid, aid, label]] = {"hit": int(r.hits), "hp_lost": int(r.hp_lost), "tel_s": snappedf(float(r.tel_s), 0.01), "rec_s": snappedf(float(r.rec_s), 0.01),
		"weak": bool(r.weak), "len": snappedf(float(r.len), 0.01)}


# --- per-Guardian attack cases ----------------------------------------------------------------------------------------

func _guardian_attacks(gid: String) -> void:
	print("-- %s attacks" % gid)
	var sp: Dictionary = SPOTS[gid]
	var bpos: Vector2 = sp.b
	var d: Vector2 = sp.d
	var side: Vector2 = sp.side
	var b := await _boss(gid, bpos + d * 3.0)
	check(b != null, "%s: Guardian spawned and engaged" % gid)
	if b == null:
		return
	var g: Dictionary = b.arena_grid
	check(not g.is_empty() and GuardianAttacks4W.free_fraction(g) > 0.5, "%s: arena walkability grid scanned (%d x %d cells, %.0f%% free)" % [gid, int(g.get("c", 0)), int(g.get("r", 0)), GuardianAttacks4W.free_fraction(g) * 100.0])
	check(b.arena_rect.has_point(Vector2(b.home_pos.x, b.home_pos.z)) and GuardianAttacks4W.grid_free(g, Vector2(b.home_pos.x, b.home_pos.z)), "%s: home %s is inside the arena and on free floor" % [gid, str(b.home_pos)])
	var fixture_ok := true
	for k in range(0, 6):
		fixture_ok = fixture_ok and GuardianAttacks4W.grid_free(g, bpos + d * float(k))
	check(fixture_ok, "%s: fixture lane from %s along %s is free floor for 5 m" % [gid, str(bpos), str(d)])
	for aid in GuardianAttacks4W.attack_ids(gid):
		var a := GuardianAttacks4W.attack_def(gid, aid)
		var shape := String(a.shape)
		match shape:
			"rect":
				var hw := float(a.half_width)
				var dd := 4.0
				await _prep(b, bpos, bpos + d * dd)
				_assert_case(gid, "inside", await _run_attack(b, aid), true)
				await _prep(b, bpos, bpos + d * dd)
				_assert_case(gid, "edge in, moved after commit", await _run_attack(b, aid, bpos + d * dd + side * (hw - 0.3)), true)
				await _prep(b, bpos, bpos + d * dd)
				_assert_case(gid, "edge out, moved after commit", await _run_attack(b, aid, bpos + d * dd + side * (hw + 0.45)), false)
				await _prep(b, bpos, bpos + d * dd)
				_assert_case(gid, "lateral dodge after commit", await _run_attack(b, aid, bpos + d * dd + side * (hw + 1.6)), false)
			"fan":
				var r := float(a.radius)
				await _prep(b, bpos, bpos + d * 2.0)
				_assert_case(gid, "inside", await _run_attack(b, aid), true)
				await _prep(b, bpos, bpos + d * (r - 0.35))
				_assert_case(gid, "edge in", await _run_attack(b, aid), true)
				await _prep(b, bpos, bpos + d * 2.0)
				_assert_case(gid, "out of reach after commit", await _run_attack(b, aid, bpos + d * (r + 0.45)), false)
				await _prep(b, bpos, bpos + d * 2.0)
				_assert_case(gid, "behind the Guardian after commit", await _run_attack(b, aid, bpos - d * 1.6), false)
			"circle", "quake":
				var r := float(a.radius)
				await _prep(b, bpos, bpos + d * 2.0)
				_assert_case(gid, "inside", await _run_attack(b, aid), true)
				await _prep(b, bpos, bpos + d * (r - 0.35))
				_assert_case(gid, "edge in", await _run_attack(b, aid), true)
				await _prep(b, bpos, bpos + d * (r + 0.45))
				_assert_case(gid, "edge out", await _run_attack(b, aid), false)
				await _prep(b, bpos, bpos + d * 2.0)
				_assert_case(gid, "ran out after the telegraph started", await _run_attack(b, aid, bpos + d * (r + 0.8)), false)
				if shape == "quake":
					# phase 2: a second, ring-shaped wave; standing in the ring is hit once, back in the spent disk is safe
					b.phase = 2
					var ro := float(a.ring_outer)
					await _prep(b, bpos, bpos + d * ((r + ro) * 0.5))
					var rr := await _run_attack(b, aid)
					check(int(rr.hits) == 1 and int(rr.hp_lost) == int(rr.dmg), "%s %s phase 2: standing in the ring wave = one hit (%d)" % [gid, aid, int(rr.hits)])
					await _prep(b, bpos, bpos + d * ((r + ro) * 0.5))
					var r2 := await _run_attack(b, aid, bpos + d * (r - 1.5), true)
					check(int(r2.hits) == 0, "%s %s phase 2: stepping back into the spent disk avoids both waves (%d hits)" % [gid, aid, int(r2.hits)])
					await _prep(b, bpos, bpos + d * 1.5)
					var r3 := await _run_attack(b, aid)
					check(int(r3.hits) == 1, "%s %s phase 2: hit by the first wave only once, the ring never hits twice (%d)" % [gid, aid, int(r3.hits)])
					results["%s/%s/phase2" % [gid, aid]] = {"ring": int(rr.hits), "back_in": int(r2.hits), "disk_only": int(r3.hits)}
					b.phase = 1
			"zones":
				await _prep(b, bpos, bpos + d * 3.0)
				var rz := await _run_attack(b, aid)
				_assert_case(gid, "stood still in the zone", rz, true)
				check(int(rz.hits) == 1, "%s %s: standing in a zone for its whole %.1f s life is one hit, not repeated" % [gid, aid, float(rz.hazard_s)])
				# read the placed zones and walk to the escape point they leave
				await _prep(b, bpos, bpos + d * 3.0)
				b._make_attack(aid)
				var zs: Array = []
				for e in b.attack.shapes:
					zs.append(e.shape)
				var p3 := bpos + d * 3.0
				var esc = GuardianAttacks4W.escape_point(zs, p3, b.arena_rect, 3.0, Vector2.ZERO, g)
				b._cancel_attack()
				check(esc != null, "%s %s: the zone layout leaves a free spot within 3 m (%s)" % [gid, aid, str(esc)])
				if esc != null:
					await _prep(b, bpos, p3)
					var re := await _run_attack(b, aid, esc)
					_assert_case(gid, "stepped out of the zone", re, false)
			_:
				pass
	# displacement (Current Surge): pulled a bounded distance, no damage, control kept, never into a wall
	if gid == "neravoss":
		var a2 := GuardianAttacks4W.attack_def(gid, "current_surge")
		await _prep(b, bpos, bpos + d * 7.0)
		var p0 := Vector2(scene.player.global_position.x, scene.player.global_position.z)
		var rs := await _run_attack(b, "current_surge")
		var p1 := Vector2(scene.player.global_position.x, scene.player.global_position.z)
		var pulled := p0.distance_to(p1)
		var cap := PlayerController.CURRENT_MAX_SPEED * float(a2.execute_s) + 0.3
		check(int(rs.hp_lost) == 0 and pulled > 0.5 and pulled <= cap, "neravoss current_surge: pulls %.2f m toward the Guardian (cap %.2f), no damage" % [pulled, cap])
		check(GuardianAttacks4W.grid_free(g, p1) and b.arena_rect.has_point(p1) and scene.player.global_position.y > -2.0, "neravoss current_surge: the explorer ends on free floor in the arena (%s)" % str(scene.player.global_position))
		check(scene.player.current_push == Vector3.ZERO and not scene.player.movement_locked and not scene.player.is_down, "neravoss current_surge: no lasting push, movement not locked")
		# control during the pull: swimming away keeps the explorer's own speed
		await _prep(b, bpos, bpos + d * 7.0)
		b._make_attack("current_surge")
		b._enter_state(BS.TELEGRAPH)
		var q0 := scene.player.global_position
		Input.action_press("move_right")
		var fr := 0
		while b.boss_state != BS.COMBAT and fr < 300:
			await _step(1)
			fr += 1
		Input.action_release("move_right")
		var gain := scene.player.global_position.x - q0.x
		check(gain > 0.0, "neravoss current_surge: swimming away against the current still moves away (+%.2f m)" % gain)
		results["neravoss/current_surge/pull"] = {"pulled_m": snappedf(pulled, 0.01), "cap_m": snappedf(cap, 0.01), "swim_away_gain_m": snappedf(gain, 0.01)}
	scene.player.reset_to(_v3(bpos + d * 3.0))
	if gid == "neravoss":
		scene.state.uw.surface()
		scene.player.diving = false


# --- Kryolith: behind a spire, Lance weak point, wildlife stand-down -----------------------------------------------------

func _systems_kryolith() -> void:
	print("-- Kryolith systems")
	var b := await _boss("kryolith", Vector2(50.0, -11.0))
	if b == null:
		check(false, "Kryolith spawned for the systems cases")
		return
	var g: Dictionary = b.arena_grid
	# find a spire cell with free floor on both sides along x
	var found := false
	var sb := Vector2.ZERO
	var sp := Vector2.ZERO
	for cz in int(g.r):
		for cx in int(g.c):
			var c := GuardianAttacks4W.grid_cell_pos(g, cx, cz)
			if GuardianAttacks4W.grid_free(g, c):
				continue
			var bb := c - Vector2(3.0, 0.0)
			var pp := c + Vector2(3.0, 0.0)
			if GuardianAttacks4W.grid_free(g, bb) and GuardianAttacks4W.grid_free(g, pp) and b.arena_rect.grow(-1.0).has_point(bb) and b.arena_rect.grow(-1.0).has_point(pp):
				found = true
				sb = bb
				sp = pp
				break
		if found:
			break
	check(found, "a spire inside the Kryolith arena with free floor on both sides (Guardian %s, explorer %s)" % [str(sb), str(sp)])
	if found:
		await _prep(b, sb, sp)
		var r := await _run_attack(b, "resonance_beam")
		check(float(r.len) < sb.distance_to(sp) and int(r.hits) == 0, "Resonance Beam stops at the spire (%.2f m < %.2f m) and the explorer behind it is not hit" % [float(r.len), sb.distance_to(sp)])
		results["kryolith/resonance_beam/behind_spire"] = {"len": snappedf(float(r.len), 0.01), "dist": snappedf(sb.distance_to(sp), 0.01), "hits": int(r.hits)}
	# Lance weak-point bonus (FIXTURE: Lance crafted from granted materials, Kryolith attunement set)
	var st: GameState1B = scene.state
	var g4r: GuardianProgression4R = st.guardian4r
	g4r.attuned["kryolith"] = true
	var rec: Dictionary = g4r._recipe_by_id.get("crystal_resonance_weapon", {})
	for k in (rec.get("cost", {}) as Dictionary):
		st.locker.add(String(k), int(rec.cost[k]))
	var cr := g4r.craft_guardian_item("crystal_resonance_weapon", st.bag, st.locker)
	await _prep(b, Vector2(50.0, -11.0), Vector2(52.0, -11.0))
	b._make_attack("crystal_quake")
	b._enter_state(BS.RECOVERING)
	check(b.weak_point_open, "Kryolith core exposed (weak point) in the recovery of Crystal Quake")
	b.take_hit(24.0, b.global_position, "pulse_rifle")
	var m_rifle := float(b.last_hit.get("weak_mult", 0.0))
	b.take_hit(24.0, b.global_position, "crystal_resonance_weapon")
	var m_lance := float(b.last_hit.get("weak_mult", 0.0))
	check(bool(cr.get("ok", false)) and is_equal_approx(m_lance, m_rifle * 1.25) and m_rifle > 1.5, "Crystal Lance weak-point bonus works once (x%.3f vs rifle x%.3f, ratio %.2f)" % [m_lance, m_rifle, m_lance / maxf(0.01, m_rifle)])
	b._enter_state(BS.COMBAT)
	check(not b.weak_point_open, "the weak point closes when the recovery ends")
	b.take_hit(24.0, b.global_position, "crystal_resonance_weapon")
	check(is_equal_approx(float(b.last_hit.get("weak_mult", 0.0)), 1.0), "no weak-point multiplier outside the window (x%.2f), no armour lock" % float(b.last_hit.get("weak_mult", 0.0)))
	results["kryolith/lance_weak_point"] = {"rifle_mult": snappedf(m_rifle, 0.001), "lance_mult": snappedf(m_lance, 0.001)}
	# wildlife stand-down: the Crystal Highlands stalker never attacks during the encounter
	var stalker: Node = null
	for n in scene.find_children("*", "", true, false):
		if n.get_script() != null and String((n.get_script() as Script).resource_path).ends_with("crystal_guardian.gd"):
			stalker = n
			break
	if stalker != null and stalker.get("guardian") != null:
		var gnode: Node3D = stalker.guardian
		await _prep(b, Vector2(50.0, -11.0), Vector2(gnode.global_position.x + 1.5, gnode.global_position.z))
		var hp0 := scene.player.hp
		var states := {}
		for _i in 240:
			await _step(1)
			b._gap = 999.0
			states[stalker.state_name()] = true
		check(scene.player.hp == hp0 and not states.has("lunge"), "the Crystal Highlands stalker does not join the Kryolith fight (states seen %s, HP %d -> %d)" % [str(states.keys()), hp0, scene.player.hp])
	else:
		check(false, "Crystal Highlands stalker found for the stand-down check")


# --- pause ------------------------------------------------------------------------------------------------------------

func _pause_and_focus() -> void:
	print("-- pause")
	var b := await _boss("vespara", Vector2(-9.4, -9.1))
	if b == null:
		check(false, "Vespara for the pause case")
		return
	await _prep(b, Vector2(-12.4, -9.1), Vector2(-9.4, -9.1))
	b._make_attack("claw_rush")
	b._enter_state(BS.TELEGRAPH)
	await _step(10)
	var t0 := b._state_t
	scene.menu_ui.open()
	await _step(120)
	check(b.boss_state == BS.TELEGRAPH and is_equal_approx(b._state_t, t0) and scene.player.hp == scene.player.max_hp, "menu open: the telegraph is frozen (state %d, t %.2f -> %.2f), nothing lands" % [b.boss_state, t0, b._state_t])
	scene.menu_ui.close()
	await _step(5)
	check(b._state_t > t0, "menu closed: the encounter resumes where it stopped")
	scene.focus_lost = true
	var t1 := b._state_t
	await _step(60)
	check(is_equal_approx(b._state_t, t1), "window focus lost: the encounter is frozen")
	var ev := InputEventKey.new()
	ev.keycode = KEY_W
	ev.pressed = true
	scene._input(ev)
	await _step(3)
	check(not scene.focus_lost and b._state_t > t1, "a key press after focus returns resumes the fight")
	while b.boss_state != BS.COMBAT:
		await _step(1)
	b._gap = 999.0


# --- defeat mid-attack, leaving the arena ------------------------------------------------------------------------------

func _defeat_mid_attack() -> void:
	print("-- defeat mid-attack / leave arena")
	var b := await _boss("vespara", Vector2(-9.4, -9.1))
	if b == null:
		check(false, "Vespara for the defeat case")
		return
	# leave the arena with hazards and a telegraph up: everything is cleared, the Guardian walks home and heals
	await _prep(b, Vector2(-12.4, -9.1), Vector2(-9.4, -9.1))
	b._make_attack("spore_bloom")
	b._enter_state(BS.TELEGRAPH)
	while b.boss_state == BS.TELEGRAPH:
		await _step(1)
	await _step(3)
	var hz := b.hazards.size()
	b.hp = b.max_hp * 0.8
	scene.player.reset_to(Vector3(-2.0, 0.1, -9.0))
	await _step(30)
	check(hz > 0 and b.hazards.is_empty() and _tel_children(b) == 0 and b.boss_state in [BS.RESETTING, BS.DORMANT], "leaving the arena: %d hazards and the markers cleared, Guardian resetting (state %d)" % [hz, b.boss_state])
	for _i in 400:
		if b.boss_state == BS.DORMANT:
			break
		await _step(1)
	check(b.boss_state == BS.DORMANT and is_equal_approx(b.hp, b.max_hp), "the Guardian walks home and is back to full HP (%.0f / %.0f)" % [b.hp, b.max_hp])
	# defeat (FIXTURE debug kill) during a telegraph with hazards on the ground
	b = await _boss("vespara", Vector2(-9.4, -9.1))
	await _prep(b, Vector2(-12.4, -9.1), Vector2(-9.4, -9.1))
	b._make_attack("spore_bloom")
	b._enter_state(BS.TELEGRAPH)
	while b.boss_state == BS.TELEGRAPH:
		await _step(1)
	while b.boss_state != BS.COMBAT:
		await _step(1)
	b._gap = 0.0
	b._make_attack("claw_rush")
	b._enter_state(BS.TELEGRAPH)
	await _step(5)
	var hp0 := scene.player.hp
	var hz2 := b.hazards.size()
	scene.player.reset_to(Vector3(-9.0, 0.1, -9.1))
	var guard := 0
	while b.boss_state != BS.DEFEATED and guard < 2000:
		b.take_hit(400.0, b.global_position)
		guard += 1
	var gone_ok: bool = b.hazards.is_empty() and _tel_children(b) == 0 and b.attack.is_empty()
	await _step(120)
	check(hz2 > 0 and gone_ok and scene.player.hp >= hp0, "defeat mid-telegraph: attack cancelled, %d hazards removed, no hit after defeat (HP %d -> %d)" % [hz2, hp0, scene.player.hp])
	check(scene.state.guardians.is_defeated("vespara") and scene.guardian_ctl.pedestals.has("vespara"), "the defeat is recorded once and the reward pedestal appears")


# --- reload during recovery -------------------------------------------------------------------------------------------

func _reload_during_recovery() -> void:
	print("-- reload during recovery")
	var b := await _boss("kryolith", Vector2(52.0, -11.0))
	if b == null:
		check(false, "Kryolith for the reload case")
		return
	await _prep(b, Vector2(50.0, -11.0), Vector2(56.0, -11.0))
	check(scene.save_game(), "K: saved before the attack (Guardian fights are not stored mid-fight)")
	b._make_attack("crystal_eruption")
	b._enter_state(BS.TELEGRAPH)
	while b.boss_state != BS.RECOVERING:
		await _step(1)
	var hz := b.hazards.size()
	var nodes0 := get_node_count_total()
	scene.load_game()
	await _step(10)
	var bosses_live := 0
	for n in root.get_tree().get_nodes_in_group("guardian_boss"):
		if not n.is_queued_for_deletion():
			bosses_live += 1
	var nb: GuardianBoss = scene.guardian_ctl.bosses.get("kryolith")
	var fresh: bool = nb == null or (nb.hazards.is_empty() and nb.attack.is_empty() and nb != b and is_equal_approx(nb.hp, nb.max_hp))
	check(hz > 0 and bosses_live <= 1 and fresh and not is_instance_valid(b), "L during recovery: the old Guardian and its %d hazards are gone, %d Guardian node live, fresh state" % [hz, bosses_live])
	var hp0 := scene.player.hp
	for _i in 180:
		if nb != null and is_instance_valid(nb):
			nb._gap = 999.0
		await _step(1)
	check(scene.player.hp == hp0, "no stale hit after the reload (HP %d -> %d)" % [hp0, scene.player.hp])
	results["reload_during_recovery"] = {"hazards_before": hz, "bosses_live": bosses_live, "nodes_before": nodes0, "nodes_after": get_node_count_total()}


func get_node_count_total() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


# --- difficulty ---------------------------------------------------------------------------------------------------------

func _difficulty() -> void:
	print("-- difficulty")
	var rows := {}
	for diff in ["explorer", "standard", "hardcore"]:
		scene.state.p2.difficulty = diff
		scene.guardian_ctl.apply_world()
		var b := await _boss("kryolith", Vector2(52.0, -11.0))
		if b == null:
			check(false, "Kryolith for difficulty %s" % diff)
			continue
		await _prep(b, Vector2(50.0, -11.0), Vector2(52.0, -11.0))
		b._make_attack("crystal_quake")
		var q := b.attack.duplicate()
		b._cancel_attack()
		b._make_attack("crystal_eruption")
		var zones: int = b.attack.shapes.size()
		var hz_s := float(b.attack.get("hazard_s", 0.0))
		b._cancel_attack()
		rows[diff] = {"profile": b.difficulty, "quake_telegraph_s": snappedf(float(q.t_tel), 0.01), "quake_recover_s": snappedf(float(q.t_rec), 0.01), "quake_damage": int(q.dmg),
			"eruption_zones": zones, "eruption_hazard_s": snappedf(hz_s, 0.01), "gap_s": snappedf(GuardianAttacks4W.gap_s("kryolith", 1, b._prof), 0.01)}
	results["difficulty_kryolith"] = rows
	print("    ", JSON.stringify(rows))
	if rows.size() == 3:
		var ex: Dictionary = rows.explorer
		var sd: Dictionary = rows.standard
		var hc: Dictionary = rows.hardcore
		check(String(ex.profile) == "explorer" and String(hc.profile) == "hardcore", "the Guardian reads the save's difficulty (state.p2.difficulty)")
		check(float(ex.quake_telegraph_s) > float(sd.quake_telegraph_s) and float(sd.quake_telegraph_s) > float(hc.quake_telegraph_s), "telegraph: Explorer %.2f > Standard %.2f > Hardcore %.2f s" % [float(ex.quake_telegraph_s), float(sd.quake_telegraph_s), float(hc.quake_telegraph_s)])
		check(int(ex.quake_damage) <= int(sd.quake_damage) and int(hc.quake_damage) > int(sd.quake_damage), "damage of a heavy hit: Explorer %d <= Standard %d < Hardcore %d" % [int(ex.quake_damage), int(sd.quake_damage), int(hc.quake_damage)])
		check(int(ex.eruption_zones) <= int(sd.eruption_zones) and int(hc.eruption_zones) >= int(sd.eruption_zones) and float(ex.eruption_hazard_s) < float(hc.eruption_hazard_s), "hazards: Explorer fewer / shorter, Hardcore more / longer")
	scene.state.p2.difficulty = "standard"
	scene.guardian_ctl.apply_world()


# --- rewards, overflow, save before / after claim, rematch confirmation --------------------------------------------------

func _rewards_and_rematch() -> void:
	print("-- rewards / rematch confirmation")
	var st: GameState1B = scene.state
	var gid := "vespara"
	var core_id := String(st.guardians.guardian_def(gid).get("core_id", ""))
	check(st.guardians.is_defeated(gid) and not st.guardians.is_reward_claimed(gid), "Vespara defeated earlier in this QA, reward still pending")
	# save BEFORE the claim, reload: the pedestal is back and the claim still works once
	scene.player.reset_to(Vector3(-9.0, 0.1, -8.0))
	await _step(4)
	check(scene.save_game(), "K: save with the reward pending")
	scene.load_game()
	await _step(10)
	st = scene.state
	var ped: Interactable = scene.guardian_ctl.pedestals.get(gid)
	check(ped != null and is_instance_valid(ped) and st.guardians.is_defeated(gid) and not st.guardians.is_reward_claimed(gid), "L: defeated + pending reward restored, pedestal back")
	# full bag: the reward overflows into the locker, nothing is lost, one Core
	var filler := 0
	var guard := 0
	while guard < 400:
		var added := st.bag.add("fiber", 50)
		filler += added
		guard += 1
		if added <= 0:
			break
	var bag_space_core := st.bag.space_for("brood_shard")
	var locker0 := st.locker.total()
	var items0 := st.bag.total() + st.locker.total()
	var claimed := scene.guardian_ctl.interact(ped)
	await _step(5)
	var gained := st.bag.total() + st.locker.total() - items0
	check(claimed and st.guardians.has_core(core_id) and st.guardians.cores.count(core_id) == 1 and gained > 0 and st.locker.total() > locker0, "claim with a full bag (space %d): +%d items, overflow into the locker, exactly one Core" % [bag_space_core, gained])
	check(not bool(st.guardians.claim_reward(gid, st.bag, st.locker).ok), "a second claim is refused")
	# save AFTER the claim, reload: claimed, still one Core, item total unchanged
	var total_after := st.bag.total() + st.locker.total()
	check(scene.save_game(), "K: save after the claim")
	scene.load_game()
	await _step(10)
	st = scene.state
	check(st.guardians.is_reward_claimed(gid) and st.guardians.cores.count(core_id) == 1 and st.bag.total() + st.locker.total() == total_after, "L: claim, one Core and the item total (%d) persist" % total_after)
	st.bag.remove({"fiber": filler})
	# rematch confirmation
	var ctl := scene.guardian_ctl
	var g4r: GuardianProgression4R = st.guardian4r
	var altar: Interactable = ctl.altars.get(gid)
	check(altar != null and is_instance_valid(altar), "the Resonance Altar stands after the claim")
	if altar == null:
		return
	scene.player.reset_to(altar.global_position + Vector3(0.0, 0.1, 1.2))
	await _step(2)
	var items1 := st.bag.total() + st.locker.total()
	# 1. just spawned (or just reloaded): charging, a press does nothing
	ctl._altar_born[gid] = ctl._clock
	ctl.interact(altar)
	check(ctl.confirm_gid == "" and not g4r.rematch_active.has(gid), "E while the altar charges: nothing starts, no confirmation asked")
	await _step(100)
	# 2. armed: first E asks, an immediate second E (same burst) is ignored
	ctl.interact(altar)
	ctl.interact(altar)
	check(ctl.confirm_gid == gid and not g4r.rematch_active.has(gid), "first E asks to confirm; a second E in the same burst does not start the fight")
	# 3. cancel by walking away
	scene.player.reset_to(altar.global_position + Vector3(0.0, 0.1, 5.0))
	await _step(3)
	check(ctl.confirm_gid == "" and not g4r.rematch_active.has(gid), "walking away cancels the confirmation")
	# 4. cancel by opening the menu
	scene.player.reset_to(altar.global_position + Vector3(0.0, 0.1, 1.2))
	await _step(3)
	ctl.interact(altar)
	scene.menu_ui.open()
	await _step(3)
	scene.menu_ui.close()
	check(ctl.confirm_gid == "" and not g4r.rematch_active.has(gid), "opening the menu cancels the confirmation")
	# 5. cancel by time-out
	ctl.interact(altar)
	await _step(int(GuardianController.CONFIRM_WINDOW_S * 60.0) + 10)
	check(ctl.confirm_gid == "" and not g4r.rematch_active.has(gid), "the confirmation times out after %.0f s" % GuardianController.CONFIRM_WINDOW_S)
	check(st.bag.total() + st.locker.total() == items1 and not g4r.rematch_pending.has(gid), "cancelled confirmations change no items and no rematch state")
	# 6. confirm
	ctl.interact(altar)
	await _step(40)
	ctl.interact(altar)
	await _step(5)
	check(g4r.rematch_active.has(gid) and ctl.bosses.has(gid), "E, then E again 0.67 s later: the rematch starts")
	results["rematch_confirm"] = {"arm_s": GuardianController.ALTAR_ARM_S, "min_gap_s": GuardianController.CONFIRM_MIN_GAP_S, "window_s": GuardianController.CONFIRM_WINDOW_S}
	# finish the rematch (FIXTURE debug kill), claim at the altar once
	var rb: GuardianBoss = ctl.bosses.get(gid)
	var gk := 0
	while rb != null and is_instance_valid(rb) and rb.boss_state != BS.DEFEATED and gk < 2000:
		rb.take_hit(400.0, rb.global_position)
		gk += 1
	await _step(10)
	var alt2: Interactable = ctl.altars.get(gid)
	var before := st.bag.total() + st.locker.total()
	check(g4r.rematch_pending.has(gid) and alt2 != null, "rematch victory: materials pending at the altar")
	if alt2 != null:
		ctl.interact(alt2)
		await _step(3)
		var got := st.bag.total() + st.locker.total() - before
		ctl.interact(alt2)
		await _step(3)
		check(got > 0 and st.guardians.cores.count(core_id) == 1 and st.bag.total() + st.locker.total() == before + got and not g4r.rematch_active.has(gid), "rematch materials paid once (+%d), no second Core, the next E only asks to confirm" % got)


# --- 10 cleanup cycles ------------------------------------------------------------------------------------------------

func _cleanup_cycles() -> void:
	print("-- cleanup cycles")
	scene.guardian_ctl.apply_world()
	await _step(5)
	var nodes0 := get_node_count_total()
	var orph0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var peak := 0
	var cyc_nodes: Array = []
	for c in 10:
		var b := await _boss("kryolith", Vector2(52.0, -11.0))
		if b == null:
			check(false, "cycle %d: Kryolith spawned" % c)
			return
		await _prep(b, Vector2(50.0, -11.0), Vector2(56.0, -11.0))
		for k in 4:
			b._make_attack("crystal_eruption")
			b._enter_state(BS.TELEGRAPH)
			while b.boss_state != BS.RECOVERING:
				await _step(1)
			peak = maxi(peak, b.hazards.size())
			b._enter_state(BS.COMBAT)
			b._gap = 999.0
		b._make_attack("crystal_quake")
		b._enter_state(BS.TELEGRAPH)
		await _step(10)
		# alternate the two ways an encounter ends without a victory: walking out, and a reload of the world
		if c % 2 == 0:
			scene.player.reset_to(Vector3(51.8, 0.1, -21.0))
			for _i in 400:
				if b.boss_state == BS.DORMANT:
					break
				await _step(1)
		else:
			scene.guardian_ctl.apply_world()
		await _step(10)
		cyc_nodes.append(get_node_count_total())
	await _step(10)
	var nodes1 := get_node_count_total()
	var orph1 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(peak <= int(GuardianAttacks4W.data().get("max_hazards", 8)), "hazards never exceed the cap of %d (peak %d over 4 eruptions in a row)" % [int(GuardianAttacks4W.data().get("max_hazards", 8)), peak])
	# the two kinds of cycle leave the world in two states (Guardian at home / freshly respawned), so like is compared with like
	var drift_a := int(cyc_nodes[8]) - int(cyc_nodes[0])
	var drift_b := int(cyc_nodes[9]) - int(cyc_nodes[1])
	check(absi(drift_a) <= 8 and absi(drift_b) <= 8 and orph1 <= orph0, "10 cleanup cycles: no growth (cycle 1 -> 9: %+d nodes, cycle 2 -> 10: %+d), orphan nodes %d -> %d" % [drift_a, drift_b, orph0, orph1])
	results["cleanup_cycles"] = {"nodes_before": nodes0, "nodes_after": nodes1, "orphans_before": orph0, "orphans_after": orph1, "hazard_peak": peak, "nodes_per_cycle": cyc_nodes}
