extends SceneTree
## Phase 4W-05B combat balance scene QA (real ForestLanding scene, real physics frames, real held `shoot` through
## Input.action_press, RMB lock through click_orders.lock_target, PlayerController.fire_at and _deliver_hits).
##   V. Venom Pulse on an ordinary hostile bug: the burn attaches through the production delivery, ticks, refreshes without
##      stacking and adds damage over the direct hits; another weapon never attaches it.
##   A. Arc chain: hops to a second hostile bug, never to passive wildlife that the explorer did not lock.
##   B. Blade cleave: the 120-degree sweep hits a second hostile bug, never unlocked passive wildlife; locked wildlife is hit;
##      nothing behind the explorer is hit.
##   N. Vespara / Phase 2A Brood Mother arena ownership: walking into the nest clearing is the Brood Mother's fight (Vespara keeps
##      sleeping); a deliberate hit on Vespara starts its encounter and the Brood Mother withdraws, returning unchanged when the
##      encounter ends. Brood first, Vespara first, leave, re-enter, death and respawn, save / reload, defeat, reward claim, rematch.
##   K. Brood Carapace bio_resist 0.35: real GuardianBoss._hit_player deliveries, spore_bloom vs claw_rush, armour on / off.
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
	if OS.get_cmdline_user_args().has("bio"):
		await _bio()
		print("RESULTS ", JSON.stringify(results))
		print("\n4W-05B combat QA (bio): PASSED %d  FAILED %d" % [passed, failed])
		quit(1 if failed > 0 or passed == 0 else 0)
		return
	if OS.get_cmdline_user_args().has("arena"):
		await _arena()
		print("RESULTS ", JSON.stringify(results))
		print("\n4W-05B combat QA (arena): PASSED %d  FAILED %d" % [passed, failed])
		quit(1 if failed > 0 or passed == 0 else 0)
		return
	await _venom()
	await _arc_and_blade()
	await _bands()
	await _bio()
	await _arena()
	print("RESULTS ", JSON.stringify(results))
	print("\n4W-05B combat QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)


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


# --- N. Vespara / Brood Mother arena ownership -------------------------------------------------------------------------

const NEST_IN := Vector3(-10.6, 0.1, -8.0)     # the 2A route's end point, inside both the nest and Vespara's arena
const OUTSIDE := Vector3(-3.0, 0.1, -9.0)      # violet clearing, outside the arena (and > 2.5 m from it)


func _vesp() -> GuardianBoss:
	return scene.guardian_ctl.bosses.get("vespara")


func _brood() -> PrototypeEnemy:
	return scene.phase2a.boss


func _brood_active() -> bool:
	var bm := _brood()
	return bm != null and is_instance_valid(bm) and bm.visible and bm.can_process() and bm.collision_layer != 0 and ClickOrders.is_target_alive(bm)


func _walk_to(pos: Vector3, frames := 30) -> void:
	scene.player.reset_to(pos)
	await _step(frames)


func _arena() -> void:
	print("N. Vespara / Brood Mother arena ownership")
	var BS := GuardianBoss.BossState
	var p := scene.player
	st.p2.nest.boss_alive = true
	scene.phase2a.apply_world()
	scene.guardian_ctl.apply_world()
	# FIXTURE: the 1B bug and the Brood Mother keep their AI off (enemy.ai_enabled false), so ownership is measured on encounter
	# state, not on whether an automated explorer survives a lunge; ownership does not depend on the Brood Mother's AI.
	await _walk_to(OUTSIDE, 20)
	var v := _vesp()
	check(v != null and _brood_active() and v.boss_state == BS.DORMANT, "N0: both encounters present, Vespara dormant, Brood Mother in its nest")
	# N1 walking in (Brood Mother alive): only the Brood Mother fight; Vespara keeps sleeping, with a hint
	p.hp = p.max_hp
	await _walk_to(NEST_IN, 90)
	results["arena_walk_in"] = {"vespara_state": v.boss_state, "brood_active": _brood_active(), "toast": scene.hud.toast_text()}
	check(v.boss_state == BS.DORMANT and not v.is_engaged() and _brood_active(),
		"N1: walking into the nest with the Brood Mother alive does not wake Vespara (state %d) and the Brood Mother stays active" % v.boss_state)
	check(scene.hud.toast_text().contains("Brood Mother"), "N1b: the explorer is told why Vespara sleeps ('%s')" % scene.hud.toast_text())
	# N2 an Arc hop from the Brood Mother never wakes Vespara (secondary hits do not start a Guardian fight)
	_equip("arc_blaster")
	p.click_orders.lock_target(_brood())
	await _step(10)
	var bm_hp0 := _brood().hp
	_brood().max_hp = 100000
	_brood().hp = 100000
	await _hold(90)
	check(v.boss_state == BS.DORMANT and is_equal_approx(v.hp, v.max_hp), "N2: Arc hops around the Brood Mother never hit or wake the sleeping Vespara (state %d)" % v.boss_state)
	_brood().max_hp = int(st.p2.cfg("boss.max_hp", 14))
	_brood().hp = bm_hp0
	# N3 Vespara first: a deliberate hit wakes Vespara and the Brood Mother withdraws (cannot attack, be targeted or be hit)
	await _walk_to(OUTSIDE, 20)
	p.hp = p.max_hp
	await _walk_to(Vector3(-9.0, 0.1, -10.5), 6)
	var brood_hp_before := _brood().hp
	_equip("pulse_rifle")
	p.click_orders.lock_target(v)
	await _hold(20)
	await _step(5)
	check(v.is_engaged() and not _brood_active() and scene.phase2a.get("brood_withdrawn") == true,
		"N3: a deliberate hit wakes Vespara (state %d); the Brood Mother withdraws (visible %s)" % [v.boss_state, str(_brood().visible)])
	var php := p.hp
	await _step(60)
	check(not _brood().can_process() and not ClickOrders.is_target_alive(_brood()), "N3b: the withdrawn Brood Mother cannot be targeted and does not act")
	results["arena_vespara_first"] = {"vespara_state": v.boss_state, "brood_withdrawn": scene.phase2a.get("brood_withdrawn") == true, "player_hp": [php, p.hp]}
	# N4 leaving: Vespara resets and walks home; the Brood Mother returns unchanged (no damage, no reward)
	await _walk_to(OUTSIDE, 30)
	for _i in 600:
		if v.boss_state == BS.DORMANT:
			break
		await _step(1)
	await _step(3)
	check(v.boss_state == BS.DORMANT and _brood_active() and _brood().hp == brood_hp_before and st.p2.nest.boss_alive and int(st.p2.nest.clears) == 0,
		"N4: leaving ends Vespara's encounter; the Brood Mother returns with the same HP (%d) and nothing was granted" % _brood().hp)
	# N5 re-entering: same ownership again (no lockout either way)
	await _walk_to(NEST_IN, 60)
	check(v.boss_state == BS.DORMANT and _brood_active(), "N5: re-entering: the Brood Mother's fight again, Vespara asleep")
	# N6 death and respawn during Vespara's encounter: the encounter resets, the Brood Mother returns
	await _walk_to(Vector3(-9.0, 0.1, -10.5), 6)
	p.click_orders.lock_target(v)
	await _hold(10)
	check(v.is_engaged() and not _brood_active(), "N6a: Vespara engaged again, Brood Mother withdrawn")
	var guard := 0
	while not p.is_down and guard < 50:
		p.take_hit(1, v.global_position)   # real damage path until the explorer goes down
		guard += 1
		await _step(1)
	for _i in 400:
		if not scene.dying and v.boss_state == BS.DORMANT:
			break
		await _step(1)
	await _step(5)
	check(not v.is_engaged() and _brood_active() and st.p2.nest.boss_alive, "N6: death and respawn end Vespara's encounter; the Brood Mother is back (Vespara state %d)" % v.boss_state)
	p.hp = p.max_hp
	st.hp = st.effective_max_hp()
	# N7 save / reload while Vespara is engaged: nothing transient is saved, the Brood Mother is in place after loading
	await _walk_to(Vector3(-9.0, 0.1, -10.5), 6)
	p.click_orders.lock_target(_vesp())
	await _hold(10)
	check(scene.save_game(), "N7a: save during Vespara's encounter")
	scene.load_game()
	await _step(20)
	st = scene.state   # load_game builds a fresh GameState1B
	v = _vesp()
	check(v != null and v.boss_state == BS.DORMANT and _brood_active() and not scene.phase2a.get("brood_withdrawn") == true and st.p2.nest.boss_alive,
		"N7: after reload Vespara is dormant and the Brood Mother is in its nest (withdrawal is transient)")
	# N8 Brood Mother first: defeat it with real shots, then Vespara wakes on arena entry as before
	await _walk_to(OUTSIDE, 20)
	var bm := _brood()
	p.reset_to(bm.global_position + Vector3(4.0, 0.1, 0.0))
	await _step(6)
	_equip("pulse_rifle")
	p.click_orders.lock_target(bm)
	Input.action_press("shoot")
	var f := 0
	while st.p2.nest.boss_alive and f < 900:
		await _step(1)
		f += 1
	Input.action_release("shoot")
	await _step(10)
	var clears := int(st.p2.nest.clears)
	check(not st.p2.nest.boss_alive and clears == 1 and st.p2.ground_drop != null, "N8a: the Brood Mother falls to real shots (%d frames), one clear, one drop" % f)
	await _walk_to(OUTSIDE, 30)
	for _i in 200:
		if v.boss_state == BS.DORMANT:
			break
		await _step(1)
	await _walk_to(NEST_IN, 30)
	check(v.is_engaged() or v.boss_state == BS.AWAKENING, "N8: with the nest cleared, walking in wakes Vespara as before (state %d)" % v.boss_state)
	# N9 defeat Vespara (FIXTURE debug kill: the fight itself is measured in the Guardian runs) and claim once
	guard = 0
	while v.boss_state != BS.DEFEATED and guard < 2000:
		v.take_hit(400.0, v.global_position)
		guard += 1
	await _step(20)
	var ped: Interactable = scene.guardian_ctl.pedestals.get("vespara")
	var core_id := String(st.guardians.guardian_def("vespara").get("core_id", ""))
	var claimed: bool = ped != null and scene.guardian_ctl.interact(ped)
	await _step(5)
	check(st.guardians.is_defeated("vespara") and claimed and st.guardians.is_reward_claimed("vespara")
		and (core_id == "" or st.guardians.cores.count(core_id) == 1) and not bool(st.guardians.claim_reward("vespara", st.bag, st.locker).ok)
		and int(st.p2.nest.clears) == clears,
		"N9: Vespara defeated and its reward claimed exactly once; the Brood Mother's clears unchanged (%d)" % int(st.p2.nest.clears))
	# N10 rematch with a regrown nest: same ownership (walk-in = Brood Mother; deliberate hit = Vespara, Brood withdraws)
	st.p2.ground_drop = null
	st.p2.on_trip_start()
	scene.phase2a.apply_world()
	st.guardian4r.rematch_active["vespara"] = 1   # FIXTURE: the altar confirmation flow is covered by the 4W-01B QA
	scene.guardian_ctl.apply_world()
	await _walk_to(OUTSIDE, 20)
	var rv := _vesp()
	await _walk_to(NEST_IN, 60)
	check(rv != null and rv.is_rematch and rv.boss_state == BS.DORMANT and _brood_active(), "N10a: rematch Vespara also sleeps while the regrown Brood Mother holds the nest")
	await _walk_to(Vector3(-9.0, 0.1, -10.5), 6)
	p.click_orders.lock_target(rv)
	await _hold(10)
	check(rv.is_engaged() and not _brood_active(), "N10: a deliberate hit starts the rematch and the Brood Mother withdraws")
	await _walk_to(OUTSIDE, 30)
	for _i in 600:
		if rv.boss_state == BS.DORMANT:
			break
		await _step(1)
	await _step(3)
	check(_brood_active() and st.guardians.cores.count(core_id) <= 1, "N11: leaving the rematch returns the Brood Mother; still one Core")


# --- K. Brood Carapace bio resistance ----------------------------------------------------------------------------------

## Ten hits of 3 from attack `aid`, delivered in one frame through the Guardian's real hit function (grace cleared between hits,
## FIXTURE). Returns the HP the explorer lost.
func _ten_hits(v: GuardianBoss, aid: String) -> int:
	var p := scene.player
	p.max_hp = 1000
	p.hp = 1000
	p._dmg_carry = 0.0
	var h0 := p.hp
	for _i in 10:
		v._grace = 0.0
		v._hit_player(3, aid)
	return h0 - p.hp


func _bio() -> void:
	print("K. Brood Carapace bio_resist (spore_bloom only)")
	var v := _vesp()
	if v == null:
		check(false, "Vespara present for the bio-resistance case")
		return
	var g4r := st.guardian4r
	var prev_armor := g4r.active_armor
	g4r.active_armor = ""
	await _step(3)   # forest_landing._apply_gear_effects copies the armour values onto the explorer
	var p := scene.player
	var off_spore := _ten_hits(v, "spore_bloom")
	var off_claw := _ten_hits(v, "claw_rush")
	g4r.crafted_tech["brood_carapace_armor"] = true   # FIXTURE: armour owned (crafting is covered by the 4R / 4W-02D suites)
	check(g4r.select_guardian_equipment("brood_carapace_armor"), "K0: Brood Carapace equipped")
	await _step(3)
	var dr := p.damage_reduction
	var br := p.bio_resist
	var on_spore := _ten_hits(v, "spore_bloom")
	var on_claw := _ten_hits(v, "claw_rush")
	results["bio_resist"] = {"off_spore": off_spore, "off_claw": off_claw, "on_spore": on_spore, "on_claw": on_claw, "dr": dr, "bio": br}
	check(off_spore == 30 and off_claw == 30, "K1: without armour spore_bloom and claw_rush both deal the full 30")
	check(is_equal_approx(br, 0.35) and is_equal_approx(dr, 0.22), "K2: the explorer carries the armour's 22% reduction and 35% bio resistance")
	# claw: 30 x 0.78 = 23.4 -> 23 (carry); spore: 30 x 0.78 x 0.65 = 15.21 -> 15: the 35 % applies once, on top of the 22 %
	check(on_claw == 23 and on_spore == 15, "K3: with the Carapace claw_rush %d (30 x 0.78) and spore_bloom %d (30 x 0.78 x 0.65, 35%% once)" % [on_claw, on_spore])
	g4r.active_armor = prev_armor
	await _step(3)
	p.max_hp = 5
	p.hp = 5
