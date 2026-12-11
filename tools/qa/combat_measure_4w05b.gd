extends SceneTree
## Phase 4W-05B runtime combat measurement (diagnostic tool, not a suite). Run:
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/combat_measure_4w05b.gd
## Production pipeline: real held `shoot` (Input.action_press), RMB lock through click_orders.lock_target, PlayerController.fire_at,
## SandboxState4S.effective_damage, PrototypeEnemy.apply_shot / GuardianBoss.take_hit. 30 s windows of simulation time.
## FIXTURES (labelled in the output): target AI off; durable targets get a large HP pool; weapons owned / Guardian weapons crafted
## through the state; "underwater" sets player.diving (the flag effective_damage reads); "armoured Guardian" sets Vespara's def armour
## to Kryolith's 0.65; weak point forced open for the weak-point window.

const WEAPONS := ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]
const ENEMY_SCENE := preload("res://scenes/actors/prototype_enemy.tscn")
const WINDOW := 1800   # 30 s at 60 Hz
const UW_WINDOW := 480   # 8 s underwater (one breath)
var BASE := Vector3(6.0, 0.0, -8.0)
var DIR := Vector3(-1.0, 0.0, 0.0)
var scene: ForestLanding
var st: GameState1B
var shots := 0
var out := {}


func _initialize() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame


func _on_shot(_r: Dictionary) -> void:
	shots += 1


func _equip(wid: String) -> void:
	st.s4s.equip_primary(wid)


func _hold(frames: int) -> void:
	Input.action_press("shoot")
	await _step(frames)
	Input.action_release("shoot")
	await _step(2)


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/combat_measure_4w05b.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	st = scene.state
	scene.enemy.ai_enabled = false
	scene.player.shot_fired.connect(_on_shot)
	for gid in ["vespara", "kryolith", "neravoss"]:
		st.guardian4r.attuned[gid] = true
	for wid in WEAPONS:
		st.s4s.owned_weapons[wid] = true
		if wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
			st.guardian4r.crafted_tech[wid] = true
	for wid in WEAPONS:
		out[wid] = {"interval_s": st.s4s.weapon_interval_s(wid), "range": float(st.s4s.weapon_def(wid).get("range", 0.0))}
	if OS.get_cmdline_user_args().has("uw"):
		await _underwater()
		print("MEASURE_JSON ", JSON.stringify(out))
		quit(0)
		return
	if OS.get_cmdline_user_args().has("probe2"):
		await _probe2()
		quit(0)
		return
	if OS.get_cmdline_user_args().has("probe"):
		await _probe()
		quit(0)
		return
	await _ordinary()
	await _multi()
	await _guardian()
	await _underwater()
	print("MEASURE_JSON ", JSON.stringify(out))
	quit(0)


func _ordinary_window(en: PrototypeEnemy, dist: float, frames: int, underwater := false) -> Dictionary:
	var base := BASE
	en.reset_at(base, [base] as Array[Vector3])
	en.max_hp = 1000000
	en.hp = 1000000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	var p := scene.player
	p.reset_to(base + DIR * dist + Vector3(0, 0.1, 0))
	p.diving = underwater
	await _step(6)
	p.click_orders.lock_target(en)
	shots = 0
	var hp0 := en.hp
	await _hold(frames)
	p.diving = false
	return {"units": hp0 - en.hp, "shots": shots, "ups": float(hp0 - en.hp) * 60.0 / float(frames)}


func _ttk(en: PrototypeEnemy, dist: float) -> float:
	var base := BASE
	en.reset_at(base, [base] as Array[Vector3])
	en.max_hp = 5
	en.hp = 5
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	var p := scene.player
	p.reset_to(base + DIR * dist + Vector3(0, 0.1, 0))
	await _step(6)
	p.click_orders.lock_target(en)
	shots = 0
	Input.action_press("shoot")
	var f := 0
	while en.hp > 0 and f < 900:
		await _step(1)
		f += 1
	Input.action_release("shoot")
	await _step(30)
	return float(f) / 60.0 if en.hp <= 0 else -1.0


func _ordinary() -> void:
	print("-- ordinary target (PrototypeEnemy, 1 unit = one Pulse Rifle hit)")
	var en: PrototypeEnemy = scene.enemy
	for wid in WEAPONS:
		_equip(wid)
		var rng := float(st.s4s.weapon_def(wid).get("range", 14.0))
		var rows := {}
		for dist in [2.0, 6.0, 12.0]:
			if dist > rng:
				continue
			rows[str(dist)] = await _ordinary_window(en, dist, WINDOW)
		out[wid]["ordinary"] = rows
		out[wid]["ttk_5hp_s"] = await _ttk(en, 2.0 if rng < 6.0 else 6.0)
		out[wid]["ttk_5hp_2m_s"] = await _ttk(en, 2.0)
		print("  ", wid, " ", JSON.stringify(rows), " ttk ", out[wid]["ttk_5hp_s"])


func _multi() -> void:
	print("-- three ordinary targets in a cluster (aggregate units / s)")
	var main_en: PrototypeEnemy = scene.enemy
	var extra: Array[PrototypeEnemy] = []
	for i in 2:
		var e := ENEMY_SCENE.instantiate() as PrototypeEnemy
		e.ai_enabled = false
		scene.add_child(e)
		extra.append(e)
	await _step(4)
	var base := BASE
	var offs := [Vector3.ZERO, Vector3(0.0, 0.0, 1.4), Vector3(0.0, 0.0, -1.4)]
	var all: Array[PrototypeEnemy] = [main_en, extra[0], extra[1]]
	for wid in ["pulse_rifle", "plasma_shotgun", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		_equip(wid)
		var dist := 2.0 if wid in ["plasma_blade", "plasma_shotgun"] else 6.0
		for i in 3:
			var pos: Vector3 = base + offs[i]
			all[i].reset_at(pos, [pos] as Array[Vector3])
			all[i].max_hp = 1000000
			all[i].hp = 1000000
			all[i].set_meta(WeaponCombat4W.CARRY_META, 0.0)
		scene.player.reset_to(base + DIR * dist + Vector3(0, 0.1, 0))
		await _step(6)
		scene.player.click_orders.lock_target(main_en)
		await _hold(WINDOW)
		var per := all.map(func(e: PrototypeEnemy) -> int: return 1000000 - e.hp)
		var tot := 0
		for v in per:
			tot += int(v)
		out[wid]["multi3"] = {"per_target": per, "ups_total": float(tot) * 60.0 / float(WINDOW)}
		print("  ", wid, " ", JSON.stringify(out[wid]["multi3"]))
	for e in extra:
		e.queue_free()
	await _step(3)


func _guardian() -> void:
	print("-- Vespara as a durable Guardian fixture (AI off)")
	var home: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
	scene.guardian_ctl.apply_world()
	await _step(20)
	var b: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	b.ai_enabled = false
	scene.enemy.global_position += Vector3(0.0, 0.0, 80.0)
	var orig_armor = b.def.get("armor", 1.0)
	for wid in WEAPONS:
		_equip(wid)
		var rng := float(st.s4s.weapon_def(wid).get("range", 14.0))
		var dist := 2.5 if rng < 6.0 else 5.0
		var rows := {}
		for mode in ["neutral", "armoured_0.65", "weak_open"]:
			b.max_hp = 1.0e9
			b.hp = 1.0e9
			b.clear_dot()
			b.dot_damage_total = 0.0
			b.def["armor"] = 0.65 if mode == "armoured_0.65" else orig_armor
			b.weak_point_open = mode == "weak_open"
			scene.player.reset_to(b.global_position + Vector3(dist, 0.1, 0.0))
			await _step(6)
			scene.player.click_orders.lock_target(b)
			shots = 0
			var hp0 := b.hp
			await _hold(WINDOW)
			await _step(200)   # let a running DoT finish
			rows[mode] = {"hp_lost": hp0 - b.hp, "dps": (hp0 - b.hp) / 30.0, "dot_total": b.dot_damage_total, "shots": shots}
		b.def["armor"] = orig_armor
		b.weak_point_open = false
		out[wid]["guardian"] = rows
		print("  ", wid, " ", JSON.stringify(rows))


func _probe() -> void:
	_equip("pulse_rifle")
	for b in [Vector3(6, 0, -8), Vector3(4, 0, 4), Vector3(-2, 0, 6), Vector3(8, 0, 6)]:
		for d in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			BASE = b
			DIR = d
			var ok := true
			var txt := ""
			for dist in [2.0, 6.0, 12.0]:
				var r := await _ordinary_window(scene.enemy, dist, 60)
				txt += " %s:%d/%d" % [dist, r.units, r.shots]
				if int(r.units) < int(r.shots):
					ok = false
			print("PROBE base ", b, " dir ", d, txt, " OK" if ok else "")


func _probe2() -> void:
	_equip("pulse_rifle")
	var en: PrototypeEnemy = scene.enemy
	for dist in [2.0, 6.0]:
		en.reset_at(BASE, [BASE] as Array[Vector3])
		en.max_hp = 1000000
		en.hp = 1000000
		scene.player.reset_to(BASE + DIR * dist + Vector3(0, 0.1, 0))
		await _step(6)
		scene.player.click_orders.lock_target(en)
		Input.action_press("shoot")
		for k in 12:
			var h0 := en.hp
			shots = 0
			await _step(150)
			print("P2 d=", dist, " t=", (k + 1) * 2.5, "s hits=", h0 - en.hp, "/", shots, " p=", scene.player.global_position, " e=", en.global_position, " lock=", scene.player.click_orders.has_locked_target(), " blocked=", scene.player.aim_blocked, " last=", scene.player.last_shot.get("collider"))
		Input.action_release("shoot")
		await _step(4)


func _underwater() -> void:
	print("-- Neravoss underwater (st.uw.enter_dive; AI off; durable fixture HP), 8 s per weapon")
	var p := scene.player
	var nhome: Vector3 = GuardianController.ARENAS["neravoss"].home
	st.uw.enter_dive(nhome + Vector3(4.0, 0.0, 0.0))
	p.diving = true
	var nb: GuardianBoss = null
	for attempt in 4:
		p.reset_to(nhome + Vector3(4.0, 0.1, 0.0))
		await _step(30)
		scene.guardian_ctl.apply_world()
		await _step(20)
		nb = scene.guardian_ctl.bosses.get("neravoss")
		if nb != null:
			break
	if nb == null:
		print("  Neravoss did not spawn")
		return
	nb.ai_enabled = false
	for wid in WEAPONS:
		_equip(wid)
		# FIXTURE: a fresh dive per weapon (oxygen restored); an 8 s window fits inside one breath.
		st.uw.enter_dive(nhome + Vector3(4.0, 0.0, 0.0))
		st.uw.oxygen = 100.0
		st.hp = st.effective_max_hp()
		p.hp = p.max_hp
		p.diving = true
		nb = scene.guardian_ctl.bosses.get("neravoss")
		if nb == null or not is_instance_valid(nb):
			print("  Neravoss gone before ", wid, " diving=", p.diving, " uw=", st.uw.diving)
			break
		nb.ai_enabled = false
		var rng := float(st.s4s.weapon_def(wid).get("range", 14.0))
		nb.max_hp = 1.0e9
		nb.hp = 1.0e9
		nb.clear_dot()
		nb.dot_damage_total = 0.0
		nb.weak_point_open = false
		p.teleport_to(nb.global_position + Vector3(2.5 if rng < 6.0 else 5.0, 0.1, 0.0))
		await _step(6)
		p.click_orders.lock_target(nb)
		await _hold(10)   # warm-up: aim settles before the window opens
		shots = 0
		var hp0 := nb.hp
		await _hold(UW_WINDOW)
		if not is_instance_valid(nb):
			print("  Neravoss freed during ", wid, " diving=", p.diving, " uw=", st.uw.diving, " pos=", p.global_position)
			break
		out[wid]["neravoss_underwater"] = {"dps": (hp0 - nb.hp) / (float(UW_WINDOW) / 60.0), "shots": shots, "diving": p.diving, "dot_total": nb.dot_damage_total, "raw_uw_4m": st.s4s.effective_damage(wid, 4.0, false, true), "raw_land_4m": st.s4s.effective_damage(wid, 4.0, false, false), "per_hit": nb.last_damage_taken, "hits_est": (hp0 - nb.hp - nb.dot_damage_total) / maxf(0.001, nb.last_damage_taken), "landed_dps": nb.last_damage_taken / float(out[wid]["interval_s"])}
		print("  ", wid, " ", JSON.stringify(out[wid]["neravoss_underwater"]))
	st.uw.surface()
	p.diving = false
