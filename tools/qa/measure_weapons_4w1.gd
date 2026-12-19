extends SceneTree
## Phase 4W-01A weapon measurement (a tool, not a pass / fail test). Replaces the 4W-00 probe `measure_weapon_rates_4w0.gd`
## (kept for history). It runs on the pre-fix code and on the fixed code with the same scenarios, so the two JSON files compare.
##
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/measure_weapons_4w1.gd -- label=after out=res://docs/data/weapon_measure_4w1_after.json
##   godot --headless --path . --fixed-fps 30 -s res://tools/qa/measure_weapons_4w1.gd -- label=t30 ticks=30 mode=intervals out=...
##
## FIXTURES (measurement only, never combat evidence): targets have AI off and their HP raised to 1,000,000 so nothing dies;
## the explorer is placed with reset_to; ownership of all seven weapons is set in the save state; Guardian weapons are marked
## crafted in GuardianProgression4R and selected; the weak-point scenario forces `weak_point_open`; the underwater scenario
## uses UnderwaterState.enter_dive + `player.diving` at the Neravoss arena. Shooting itself is the real `shoot` action held
## through Input.action_press, aimed by the real RMB target lock (`click_orders.lock_target`).
## `--fixed-fps` makes one physics tick per rendered frame so the run is not tied to wall-clock time; the physics delta is
## exactly 1 / ticks.

const WEAPONS := ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]
const GUARDIAN_WEAPONS := ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]
const BIG := 1000000

var scene: ForestLanding
var st: GameState1B
var frame := 0
var shot_frames: Array = []
var label := "run"
var out_path := ""
var mode := "full"
var ticks := 60
var warmup_frames := 30
var measure_frames := 360
var dot_tail_frames := 210


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"label": label = kv[1]
			"out": out_path = kv[1]
			"mode": mode = kv[1]
			"ticks": ticks = int(kv[1])
			"frames": measure_frames = int(kv[1])
	Engine.physics_ticks_per_second = ticks
	create_timer(1500.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n: int) -> void:
	for i in n:
		await physics_frame
		frame += 1


func _on_shot(_res: Dictionary) -> void:
	shot_frames.append(frame)


func _equip(wid: String) -> void:
	st.s4s.owned_weapons[wid] = true
	var g4r: GuardianProgression4R = st.guardian4r
	if wid in GUARDIAN_WEAPONS:
		g4r.crafted_tech[wid] = true
		g4r.select_guardian_equipment(wid)
	else:
		g4r.active_weapon = ""
	st.s4s.primary_weapon = wid


func _boss(gid: String) -> GuardianBoss:
	var b: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	if b == null or not is_instance_valid(b):
		return null
	return b


func _prepare_boss(gid: String, underwater: bool) -> GuardianBoss:
	var home: Vector3 = GuardianController.ARENAS[gid].home
	if underwater:
		st.uw.enter_dive(home + Vector3(4.0, 0.0, 0.0))
		scene.player.diving = true
	else:
		if st.uw.diving:
			st.uw.surface()
		scene.player.diving = false
	var b: GuardianBoss = null
	for attempt in 4:   # the arena chunk (CrystalHighlands / CrystalAbyss) streams in around the explorer first
		scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
		await _step(30)
		scene.guardian_ctl.apply_world()
		await _step(20)
		b = _boss(gid)
		if b != null:
			break
	if b == null:
		return null
	b.ai_enabled = false
	b.max_hp = float(BIG)
	b.hp = float(BIG)
	await _step(120)   # settle (the first scenario on a freshly spawned boss otherwise reads low: 4W-00 warm-up artefact)
	b.hp = float(BIG)
	return b


## One scenario: hold `shoot` for measure_frames after a warm-up, then (venom) record the damage-over-time tail.
func _measure(wid: String, target: Node3D, hp_get: Callable, hp_reset: Callable, pos_player: Vector3, mover: Callable = Callable(), tail := false, keep := false) -> Dictionary:
	if keep:
		st.s4s.primary_weapon = wid
	else:
		_equip(wid)
	hp_reset.call()
	scene.player.reset_to(pos_player)
	await _step(4)
	var locked: bool = scene.player.click_orders.lock_target(target)
	await _step(warmup_frames)   # warm-up: camera, aim and lock settle; not measured
	hp_reset.call()
	await _step(1)
	shot_frames.clear()
	var hp0: float = float(hp_get.call())
	var prev := hp0
	var trig_dmg: Array = []
	var other_dmg := 0.0
	var f0 := frame
	Input.action_press("shoot")
	for i in measure_frames:
		if mover.is_valid():
			mover.call(i)
		var n_before := shot_frames.size()
		await _step(1)
		var hp: float = float(hp_get.call())
		var d := prev - hp
		if shot_frames.size() > n_before:
			trig_dmg.append(d)
		elif d > 0.0001:
			other_dmg += d
		prev = hp
	Input.action_release("shoot")
	var trig_total := 0.0
	for x in trig_dmg:
		trig_total += float(x)
	var tail_dmg := 0.0
	if tail:
		var hp_t: float = float(hp_get.call())
		await _step(dot_tail_frames)
		tail_dmg = hp_t - float(hp_get.call())
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var dur := float(measure_frames) * dt
	var ivs: Array = []
	for k in range(1, shot_frames.size()):
		ivs.append(float(shot_frames[k] - shot_frames[k - 1]) * dt)
	var iv_mean := 0.0
	for v in ivs:
		iv_mean += float(v)
	iv_mean = iv_mean / maxf(1.0, float(ivs.size()))
	var steady_n := maxi(0, shot_frames.size() - 1)
	var steady_dur := float(shot_frames[-1] - shot_frames[0]) * dt if shot_frames.size() > 1 else 0.0
	var wdef: Dictionary = st.s4s.weapon_def(wid)
	var nonzero: Array = trig_dmg.filter(func(x) -> bool: return float(x) > 0.0001)
	return {
		"weapon": wid,
		"configured_interval_ms": int(wdef.get("attack_interval_ms", 0)),
		"shots": shot_frames.size(),
		"interval_mean_ms": snappedf(iv_mean * 1000.0, 0.1),
		"interval_min_ms": snappedf((ivs.min() if not ivs.is_empty() else 0.0) * 1000.0, 0.1),
		"interval_max_ms": snappedf((ivs.max() if not ivs.is_empty() else 0.0) * 1000.0, 0.1),
		"shots_per_s_steady": snappedf(float(steady_n) / steady_dur if steady_dur > 0.0 else 0.0, 0.01),
		"damage_per_trigger_first": snappedf(float(trig_dmg[0]) if not trig_dmg.is_empty() else 0.0, 0.01),
		"damage_per_trigger_mean": snappedf(trig_total / maxf(1.0, float(trig_dmg.size())), 0.01),
		"triggers_that_hit": nonzero.size(),
		"trigger_dps": snappedf(trig_total / dur, 0.1),
		"other_damage_during": snappedf(other_dmg, 0.1),
		"dot_tail_damage": snappedf(tail_dmg, 0.1),
		"duration_s": snappedf(dur, 0.001),
		"locked": locked,
		"start_frame": f0,
	}


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/measure_weapons_4w1.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	st = scene.state
	scene.enemy.ai_enabled = false
	var en_base: Vector3 = scene.enemy.global_position   # its own spawn (open ground; the Guardian arena floor sinks it)
	scene.player.shot_fired.connect(_on_shot)
	var report := {"label": label, "physics_ticks": Engine.physics_ticks_per_second, "godot": Engine.get_version_info().string,
		"warmup_frames": warmup_frames, "measure_frames": measure_frames, "dot_tail_frames": dot_tail_frames,
		"weapon_tier": st.guardians.weapon_tier, "scenarios": {}}
	var sc: Dictionary = report.scenarios

	# --- Large target: Vespara (AI off, armour 1.0) -------------------------------------------------------------
	var vb: GuardianBoss = await _prepare_boss("vespara", false)
	var boss_hp := func() -> float: return vb.hp
	var boss_reset := func() -> void:
		vb.hp = float(BIG)
		vb.weak_point_open = false
		if vb.has_method("clear_dot"):
			vb.call("clear_dot")
	# discarded warm-up pass (the very first measured scenario of a run reads low; 4W-00 noted the same)
	var _discard := await _measure("pulse_rifle", vb, boss_hp, boss_reset, vb.global_position + Vector3(4.0, 0.1, 0.0))
	print("[warm-up discarded] hits %d / %d" % [_discard.triggers_that_hit, _discard.shots])
	var rows: Array = []
	for wid in WEAPONS:
		var dist := 2.6 if wid == "plasma_blade" else 4.0
		rows.append(await _measure(wid, vb, boss_hp, boss_reset, vb.global_position + Vector3(dist, 0.1, 0.0), Callable(), wid == "venom_pulse_weapon"))
		print("[vespara] ", JSON.stringify(rows[-1]))
	sc["guardian_vespara_4m"] = rows
	if mode == "intervals":
		_finish(report)
		return

	# weak point open (state fixture), same distance
	rows = []
	var boss_reset_wp := func() -> void:
		vb.hp = float(BIG)
		vb.weak_point_open = true
		if vb.has_method("clear_dot"):
			vb.call("clear_dot")
	for wid in WEAPONS:
		var dist := 2.6 if wid == "plasma_blade" else 4.0
		rows.append(await _measure(wid, vb, boss_hp, boss_reset_wp, vb.global_position + Vector3(dist, 0.1, 0.0)))
		print("[vespara weak point] ", JSON.stringify(rows[-1]))
	sc["guardian_vespara_weak_point"] = rows
	vb.weak_point_open = false

	# Stale Guardian weapon bonus: Venom forged and selected earlier, then the Pulse Rifle is fired.
	_equip("venom_pulse_weapon")
	st.s4s.primary_weapon = "pulse_rifle"
	var stale := await _measure_keep("pulse_rifle", vb, boss_hp, boss_reset, vb.global_position + Vector3(4.0, 0.1, 0.0))
	print("[stale venom -> pulse rifle] ", JSON.stringify(stale))
	sc["stale_guardian_bonus_pulse_rifle"] = [stale]

	# Shotgun spread vs distance on the large target
	rows = []
	for dist in [1.5, 3.0, 4.2, 6.0, 7.4]:
		var r := await _measure("plasma_shotgun", vb, boss_hp, boss_reset, vb.global_position + Vector3(dist, 0.1, 0.0))
		r["distance_m"] = dist
		rows.append(r)
		print("[shotgun vespara %.1f m] " % dist, JSON.stringify(r))
	sc["shotgun_spread_vespara"] = rows

	# Ordinary enemy (1B PrototypeEnemy) at its spawn, explorer east of it.
	var en: PrototypeEnemy = scene.enemy
	en.reset_at(en_base, [en_base] as Array[Vector3])
	en.ai_enabled = false
	en.max_hp = BIG
	var en_hp := func() -> float: return float(en.hp)
	var en_reset := func() -> void:
		en.hp = BIG
		en.global_position = en_base
	rows = []
	for wid in WEAPONS:
		var dist := 2.4 if wid == "plasma_blade" else 4.0
		rows.append(await _measure(wid, en, en_hp, en_reset, en_base + Vector3(dist, 0.1, 0.0), Callable(), wid == "venom_pulse_weapon"))
		print("[ordinary static] ", JSON.stringify(rows[-1]))
	sc["ordinary_static_4m"] = rows

	# moving ordinary enemy (fixture moves it sideways at 2 m/s, +-1.2 m)
	rows = []
	var mover := func(i: int) -> void:
		var tt := float(i) / float(Engine.physics_ticks_per_second)
		en.global_position = en_base + Vector3(0.0, 0.0, 1.2 * sin(tt * 2.0 / 1.2))
	for wid in WEAPONS:
		var dist := 2.4 if wid == "plasma_blade" else 4.0
		rows.append(await _measure(wid, en, en_hp, en_reset, en_base + Vector3(dist, 0.1, 0.0), mover))
		print("[ordinary moving] ", JSON.stringify(rows[-1]))
	sc["ordinary_moving_4m"] = rows

	# Shotgun spread vs distance on the ordinary enemy
	rows = []
	for dist in [1.5, 3.0, 4.2, 6.0, 7.4]:
		var r := await _measure("plasma_shotgun", en, en_hp, en_reset, en_base + Vector3(dist, 0.1, 0.0))
		r["distance_m"] = dist
		rows.append(r)
		print("[shotgun ordinary %.1f m] " % dist, JSON.stringify(r))
	sc["shotgun_spread_ordinary"] = rows

	# --- Kryolith (armour 0.65): Pulse Rifle, Shotgun, Lance -------------------------------------------------------
	var kb: GuardianBoss = await _prepare_boss("kryolith", false)
	if kb != null:
		var k_hp := func() -> float: return kb.hp
		var k_reset := func() -> void:
			kb.hp = float(BIG)
			kb.weak_point_open = false
		rows = []
		for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon"]:
			rows.append(await _measure(wid, kb, k_hp, k_reset, kb.global_position + Vector3(4.0, 0.1, 0.0)))
			print("[kryolith] ", JSON.stringify(rows[-1]))
		sc["guardian_kryolith_4m"] = rows
	else:
		sc["guardian_kryolith_4m"] = "UNAVAILABLE (boss not spawned)"

	# --- Neravoss underwater: Pulse Rifle and Tidal Pulse --------------------------------------------------------------
	var nb: GuardianBoss = await _prepare_boss("neravoss", true)
	if nb != null:
		var n_hp := func() -> float: return nb.hp
		var n_reset := func() -> void:
			nb.hp = float(BIG)
			nb.weak_point_open = false
			st.uw.oxygen = st.uw.max_oxygen()   # measurement fixture: not a fight
		rows = []
		for wid in ["pulse_rifle", "tidal_pulse_weapon", "plasma_shotgun"]:
			rows.append(await _measure(wid, nb, n_hp, n_reset, nb.global_position + Vector3(4.0, 0.1, 0.0)))
			print("[neravoss underwater] ", JSON.stringify(rows[-1]))
		sc["guardian_neravoss_underwater_4m"] = rows
		st.uw.surface()
		scene.player.diving = false
	else:
		sc["guardian_neravoss_underwater_4m"] = "UNAVAILABLE (boss not spawned)"
	_finish(report)


## Like _measure but without re-equipping (keeps a deliberately stale Guardian selection).
func _measure_keep(wid: String, target: Node3D, hp_get: Callable, hp_reset: Callable, pos_player: Vector3) -> Dictionary:
	var g_sel: String = st.guardian4r.active_weapon
	var r := await _measure(wid, target, hp_get, hp_reset, pos_player, Callable(), false, true)
	st.guardian4r.active_weapon = g_sel
	r["guardian_selected_before_shooting"] = g_sel
	return r


func _finish(report: Dictionary) -> void:
	var txt := JSON.stringify(report, "  ")
	if out_path != "":
		var abs_path := ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") or out_path.begins_with("user://") else out_path
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		var f := FileAccess.open(abs_path, FileAccess.WRITE)
		f.store_string(txt)
		f.close()
		print("WROTE ", abs_path)
	print("MEASURE_DONE ", label)
	quit(0)
