extends SceneTree
## Phase 4W-05B combat balance scene QA (real ForestLanding scene, real physics frames, real held `shoot` through
## Input.action_press, RMB lock through click_orders.lock_target, PlayerController.fire_at and _deliver_hits).
##   V. Venom Pulse on an ordinary hostile bug: the burn attaches through the production delivery, ticks, refreshes without
##      stacking and adds damage over the direct hits; another weapon never attaches it.
##   A. Arc chain: hops to a second hostile bug, never to passive wildlife that the explorer did not lock.
##   B. Blade cleave: the 120-degree sweep hits a second hostile bug, never unlocked passive wildlife; locked wildlife is hit;
##      nothing behind the explorer is hit.
##   R. Bands at runtime: Shotgun / Venom / Tidal units per second vs the Pulse Rifle on the same fixture.
## FIXTURES (labelled): target AI off and large HP pools; weapons owned / Guardian weapons crafted through the state; explorer and
## targets placed with reset_to / global_position in open ground; passive wildlife is a plain WildlifeBody added to the scene.
## Tests write only under user://test_saves/.

const WEAPONS := ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]
const BASE := Vector3(6.0, 0.0, -8.0)
const DIR := Vector3(-1.0, 0.0, 0.0)
var passed := 0
var failed := 0
var scene: ForestLanding
var st: GameState1B
var results := {}


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame


func _hold(frames: int) -> void:
	Input.action_press("shoot")
	await _step(frames)
	Input.action_release("shoot")
	await _step(2)


func _equip(wid: String) -> void:
	st.s4s.equip_primary(wid)


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/combat_balance_4w05b_qa.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	st = scene.state
	scene.enemy.ai_enabled = false
	for gid in ["vespara", "kryolith", "neravoss"]:
		st.guardian4r.attuned[gid] = true
	for wid in WEAPONS:
		st.s4s.owned_weapons[wid] = true
		if wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
			st.guardian4r.crafted_tech[wid] = true
	await _venom()
	await _arc_and_blade()
	await _bands()
	print("RESULTS ", JSON.stringify(results))
	print("\n4W-05B combat QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _bug(pos: Vector3, hp := 100000) -> PrototypeEnemy:
	var en: PrototypeEnemy = scene.enemy
	en.reset_at(pos, [pos] as Array[Vector3])
	en.max_hp = hp
	en.hp = hp
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	return en


func _second_bug(pos: Vector3) -> PrototypeEnemy:
	var en2 := scene.enemy.duplicate() as PrototypeEnemy
	scene.add_child(en2)
	await _step(2)
	en2.ai_enabled = false
	en2.reset_at(pos, [pos] as Array[Vector3])
	en2.max_hp = 100000
	en2.hp = 100000
	en2.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	return en2


func _wildlife(pos: Vector3) -> WildlifeBody:
	var wb := WildlifeBody.new()
	wb.species_id = "qa_grazer"
	wb.max_hp = 1000
	scene.add_child(wb)
	wb.global_position = pos
	await _step(2)
	wb.hp = 1000
	return wb


func _venom() -> void:
	print("V. Venom on an ordinary hostile bug (production delivery)")
	var p := scene.player
	var en := _bug(BASE)
	p.reset_to(BASE + DIR * 4.0 + Vector3(0, 0.1, 0))
	await _step(6)
	p.click_orders.lock_target(en)
	# another weapon never attaches the burn
	_equip("pulse_rifle")
	await _hold(30)
	check(CreatureVenom.find_on(en) == null, "V0: Pulse Rifle hits attach no Venom burn")
	# one Venom trigger: direct hit + burn
	_equip("venom_pulse_weapon")
	await _step(20)
	en.hp = 100000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	Input.action_press("shoot")
	await _step(2)
	Input.action_release("shoot")
	await _step(1)
	var v := CreatureVenom.find_on(en)
	check(v != null and is_equal_approx(v.dps, 8.0), "V1: one Venom Pulse hit attaches the 8/s burn to the bug")
	var hp_after_hit := en.hp
	await _step(200)
	check(v == null or not is_instance_valid(v), "V2: the burn ends after 3 s")
	var direct_units := 100000 - hp_after_hit
	var total_units := 100000 - en.hp
	results["venom_one_trigger"] = {"direct_units": direct_units, "total_units": total_units}
	# 26 raw direct + 24 raw burn = 50 raw = 2.08 units at reference 24: 2 units, carry 0.08
	check(total_units == 2 and absf(float(en.get_meta(WeaponCombat4W.CARRY_META, 0.0)) - (50.0 / 24.0 - 2.0)) < 0.01,
		"V3: one trigger = 26 direct + 24 burn raw = 2 units + 0.08 carried (%d direct / %d total)" % [direct_units, total_units])
	# held fire: one burn node for the whole burst, refreshed every hit
	en.hp = 100000
	Input.action_press("shoot")
	var max_nodes := 0
	for _i in 240:
		await _step(1)
		var n := 0
		for c in en.get_children():
			if c is CreatureVenom:
				n += 1
		max_nodes = maxi(max_nodes, n)
	var vh := CreatureVenom.find_on(en)
	var left_while_firing := vh.left if vh != null else -1.0
	Input.action_release("shoot")
	check(max_nodes == 1 and left_while_firing > WeaponCombat4W.DOT_DURATION_S - 0.3,
		"V4: held fire keeps exactly one burn, refreshed by every hit (nodes %d, left %.2f s)" % [max_nodes, left_while_firing])
	await _step(200)
	# death cleans up: a 3-HP bug burned down
	_bug(BASE, 3)
	await _step(2)
	Input.action_press("shoot")
	var f := 0
	while en.hp > 0 and f < 600:
		await _step(1)
		f += 1
	Input.action_release("shoot")
	await _step(3)
	check(en.hp == 0 and CreatureVenom.find_on(en) == null, "V5: the burn is removed when the bug dies (%d frames)" % f)
	en.reset_at(BASE, [BASE] as Array[Vector3])
	await _step(5)


func _arc_and_blade() -> void:
	print("A/B. Arc chain and Blade cleave: hostile secondaries only, passive wildlife only when locked")
	var p := scene.player
	var en := _bug(BASE)
	var en2 := await _second_bug(BASE + Vector3(0.0, 0.0, 2.2))
	var wb := await _wildlife(BASE + Vector3(0.0, 0.0, -2.2))
	p.reset_to(BASE + DIR * 4.0 + Vector3(0, 0.1, 0))
	await _step(6)
	p.click_orders.lock_target(en)
	_equip("arc_blaster")
	await _step(20)
	await _hold(120)
	results["arc"] = {"primary": 100000 - en.hp, "hostile_secondary": 100000 - en2.hp, "wildlife": 1000 - wb.hp}
	check(en.hp < 100000 and en2.hp < 100000, "A1: Arc hops from the locked bug to the second hostile bug (%s)" % str(results["arc"]))
	check(wb.hp == 1000, "A2: Arc never hops into passive wildlife the explorer did not lock (wildlife hp %d)" % wb.hp)
	# Blade: both bugs and the grazer in front inside the 120-degree arc
	en.hp = 100000
	en2.hp = 100000
	wb.hp = 1000
	en.reset_at(BASE, [BASE] as Array[Vector3])
	en2.global_position = BASE + Vector3(0.0, 0.0, 1.2)
	wb.global_position = BASE + Vector3(0.0, 0.0, -1.2)
	var behind := await _second_bug(BASE + DIR * 4.0)   # behind the explorer
	p.reset_to(BASE + DIR * 1.6 + Vector3(0, 0.1, 0))
	await _step(6)
	p.click_orders.lock_target(en)
	_equip("plasma_blade")
	await _step(20)
	await _hold(120)
	results["blade"] = {"primary": 100000 - en.hp, "hostile_secondary": 100000 - en2.hp, "wildlife": 1000 - wb.hp, "behind": 100000 - behind.hp}
	check(en.hp < 100000 and en2.hp < 100000, "B1: Blade sweep hits the locked bug and the hostile bug beside it (%s)" % str(results["blade"]))
	check(wb.hp == 1000, "B2: Blade sweep never hits unlocked passive wildlife inside the arc (wildlife hp %d)" % wb.hp)
	check(behind.hp == 100000, "B3: nothing behind the explorer is hit (outside the 120-degree arc)")
	# locking the grazer on purpose: it is hit
	p.click_orders.lock_target(wb)
	await _step(10)
	await _hold(60)
	check(wb.hp < 1000, "B4: passive wildlife the explorer locked on purpose is hit (hp %d)" % wb.hp)
	p.click_orders.clear_target()
	en2.queue_free()
	behind.queue_free()
	wb.queue_free()
	await _step(5)


func _ups(wid: String, dist: float) -> float:
	var p := scene.player
	var en := _bug(BASE)
	p.reset_to(BASE + DIR * dist + Vector3(0, 0.1, 0))
	await _step(6)
	p.click_orders.lock_target(en)
	_equip(wid)
	await _step(40)
	en.hp = 100000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	await _hold(1200)
	await _step(200)   # let a Venom burn finish inside the window's count
	return float(100000 - en.hp) / 20.0


func _bands() -> void:
	print("R. runtime bands on an ordinary bug (20 s windows, units per second, Pulse = 100%)")
	var pulse := await _ups("pulse_rifle", 4.0)
	var sg := await _ups("plasma_shotgun", 2.0)
	var venom := await _ups("venom_pulse_weapon", 4.0)
	var tidal := await _ups("tidal_pulse_weapon", 4.0)
	results["bands"] = {"pulse": pulse, "shotgun_2m": sg / pulse * 100.0, "venom": venom / pulse * 100.0, "tidal_land": tidal / pulse * 100.0}
	check(pulse > 3.5 and pulse < 4.5, "R0: Pulse reference %.2f units/s" % pulse)
	check(sg / pulse >= 1.15 and sg / pulse <= 1.45, "R1: Shotgun at 2 m %.0f%% of Pulse (band 115-145)" % (sg / pulse * 100.0))
	check(venom / pulse >= 1.10 and venom / pulse <= 1.35, "R2: Venom incl. burn %.0f%% of Pulse (band 110-135)" % (venom / pulse * 100.0))
	check(tidal / pulse >= 0.95 and tidal / pulse <= 1.25, "R3: Tidal on land %.0f%% of Pulse (band 95-125)" % (tidal / pulse * 100.0))
