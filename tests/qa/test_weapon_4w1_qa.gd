extends SceneTree
## Phase 4W-01A scene QA (real scene, real physics frames, real held `shoot` through Input.action_press, RMB lock through
## click_orders.lock_target; RMB-by-mouse-event is covered by test_camera_rmb_boss_qa).
##   I. Intervals of all seven weapons while `shoot` is held; weapon switch, target switch, modal and focus loss cannot bypass.
##   S. Plasma Shotgun: point blank / medium / max range on an ordinary enemy, Guardian (all pellets count, summed once),
##      two enemies, cover, extra collider on one enemy, moving enemy, defeated enemy. Melee through a wall.
##   E. Guardian weapon effects: Venom tick / refresh / no stacking / cleanup at defeat and reload, stale selection does not leak,
##      Crystal weak point, Tidal underwater vs land.
##   R. Save / load: weapon and modifiers persist, no transient combat fields in the save, rewards exactly once.
## FIXTURES (labelled): target AI off and HP set for the measurement; explorer placed with reset_to; weapons owned / crafted
## through the state; Guardian weak point forced open in E; underwater through UnderwaterState.enter_dive at the arena.
## Tests write only under user://test_saves/.

const SAVE_PATH := "user://test_saves/weapon_4w1_qa.json"
const WEAPONS := ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]
var passed := 0
var failed := 0
var scene: ForestLanding
var st: GameState1B
var shots: Array = []
var frame := 0
var results := {}


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame
		frame += 1


func _on_shot(_r: Dictionary) -> void:
	shots.append(frame)


func _own_all() -> void:
	for gid in ["vespara", "kryolith", "neravoss"]:
		st.guardian4r.attuned[gid] = true
	for wid in WEAPONS:
		st.s4s.owned_weapons[wid] = true
		if wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
			st.guardian4r.crafted_tech[wid] = true


func _equip(wid: String) -> void:
	st.s4s.equip_primary(wid)


func _boss() -> GuardianBoss:
	return scene.guardian_ctl.bosses.get("vespara")


func _vespara_ready() -> GuardianBoss:
	var home: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
	scene.guardian_ctl.apply_world()
	await _step(20)
	var b := _boss()
	b.ai_enabled = false
	b.max_hp = 1000000.0
	b.hp = 1000000.0
	return b


## Hold `shoot` for n frames; returns the shot frames of that window.
func _hold(n: int) -> Array:
	shots.clear()
	Input.action_press("shoot")
	await _step(n)
	Input.action_release("shoot")
	await _step(1)
	return shots.duplicate()


func _run() -> void:
	print("STARLiT Phase 4W-01A weapon QA · Godot %s" % Engine.get_version_info().string)
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	st = scene.state
	scene.enemy.ai_enabled = false
	scene.player.shot_fired.connect(_on_shot)
	_own_all()
	await _intervals()
	await _cooldown_exploits()
	await _shotgun_and_melee()
	await _effects()
	await _save_and_rewards()
	scene.saver.delete_save()
	print("RESULTS_JSON ", JSON.stringify(results))
	print("Weapon 4W-01A QA: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


# --- I ------------------------------------------------------------------------------------------------------------
func _intervals() -> void:
	print("I. intervals (held shoot, 4 s per weapon, Vespara AI off)")
	var b: GuardianBoss = await _vespara_ready()
	scene.player.click_orders.lock_target(b)
	await _step(90)   # settle
	var rows := {}
	var ok := true
	for wid in WEAPONS:
		_equip(wid)
		scene.player.reset_to(b.global_position + Vector3(2.6 if wid == "plasma_blade" else 4.0, 0.1, 0.0))
		await _step(30)
		scene.player.click_orders.lock_target(b)
		await _step(10)
		var sf: Array = await _hold(240)
		var want := st.s4s.weapon_interval_s(wid)
		var mean := float(sf[-1] - sf[0]) / 60.0 / float(sf.size() - 1) if sf.size() > 1 else 0.0
		rows[wid] = {"want_ms": snappedf(want * 1000.0, 0.1), "mean_ms": snappedf(mean * 1000.0, 0.1), "shots": sf.size()}
		if absf(mean - want) > 1.0 / 60.0 * 0.5 or sf.size() < int(4.0 / want) - 1:
			ok = false
	results["intervals"] = rows
	check(ok, "I1: all seven weapons fire at their effective interval while shoot is held (mean within half a tick) %s" % str(rows))
	check(absf(float(rows["venom_pulse_weapon"].mean_ms) - 218.2) < 9.0 and absf(float(rows["tidal_pulse_weapon"].mean_ms) - 208.7) < 9.0,
		"I2: Guardian fire_rate_mult works at runtime (Venom %.1f ms, Tidal %.1f ms; base 240)" % [rows["venom_pulse_weapon"].mean_ms, rows["tidal_pulse_weapon"].mean_ms])


func _cooldown_exploits() -> void:
	print("I. cooldown cannot be bypassed")
	var b := _boss()
	var p := scene.player
	_equip("plasma_shotgun")
	p.reset_to(b.global_position + Vector3(4.0, 0.1, 0.0))
	await _step(20)
	p.click_orders.lock_target(b)
	await _step(40)
	# weapon switch during cooldown
	shots.clear()
	Input.action_press("shoot")
	await _step(1)
	var after_first := shots.size()
	_equip("pulse_rifle")
	await _step(20)   # 0.33 s: the rifle alone would have fired at 0.24 s
	var during := shots.size() - after_first
	await _step(20)
	Input.action_release("shoot")
	await _step(1)
	check(after_first == 1 and during == 0 and shots.size() == 2 and shots[1] - shots[0] >= 34,
		"I3: switching shotgun -> rifle mid-cooldown waits the shotgun's 580 ms (gap %d frames)" % (int(shots[1] - shots[0]) if shots.size() > 1 else -1))
	# swap_weapons path (quick swap) behaves the same
	st.s4s.equip_secondary("plasma_shotgun")
	await _step(40)
	shots.clear()
	Input.action_press("shoot")
	await _step(1)
	st.s4s.swap_weapons()   # rifle -> shotgun
	await _step(1)
	st.s4s.swap_weapons()   # back to rifle
	await _step(10)
	Input.action_release("shoot")
	await _step(1)
	check(shots.size() == 1, "I4: rapid primary / secondary swaps fire no extra shot (%d in 11 frames)" % shots.size())
	# target switching: second target, same timer
	_equip("crystal_resonance_weapon")
	var en: PrototypeEnemy = scene.enemy
	en.reset_at(b.global_position + Vector3(4.0, 0.0, 3.0), [b.global_position + Vector3(4.0, 0.0, 3.0)] as Array[Vector3])
	en.max_hp = 100000
	en.hp = 100000
	await _step(40)
	p.click_orders.lock_target(b)
	shots.clear()
	Input.action_press("shoot")
	await _step(1)
	p.click_orders.lock_target(en)
	await _step(12)
	p.click_orders.lock_target(b)
	await _step(12)
	Input.action_release("shoot")
	await _step(1)
	check(shots.size() == 1, "I5: switching targets back and forth inside the Lance's 460 ms fires once (%d)" % shots.size())
	en.reset_at(Vector3(6.0, 0.0, -8.0), [Vector3(6.0, 0.0, -8.0)] as Array[Vector3])
	# modal: no shots while the inventory / menu is open, cooldown keeps running, one shot after closing (no burst)
	_equip("pulse_rifle")
	p.click_orders.lock_target(b)
	await _step(30)
	shots.clear()
	p.ui_modal_open = true
	Input.action_press("shoot")
	await _step(60)
	var in_modal := shots.size()
	p.ui_modal_open = false
	await _step(15)
	Input.action_release("shoot")
	await _step(1)
	check(in_modal == 0 and shots.size() == 1, "I6: modal open: 0 shots in 1 s; closed: 1 shot in 15 frames, no queued burst (%d, %d)" % [in_modal, shots.size()])
	# focus loss: a held button needs a release and a new press
	await _step(30)
	shots.clear()
	Input.action_press("shoot")
	await _step(2)
	var before_focus := shots.size()
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _step(40)
	var after_focus := shots.size() - before_focus
	Input.action_release("shoot")
	await _step(2)
	Input.action_press("shoot")
	await _step(2)
	Input.action_release("shoot")
	await _step(1)
	check(before_focus == 1 and after_focus == 0 and shots.size() == 2, "I7: after focus loss the held trigger stops; release + press fires again (%d / %d / %d)" % [before_focus, after_focus, shots.size()])
	# repeated respawn-style resets do not stack shots in one frame
	shots.clear()
	for i in 5:
		p.fire_at(b.global_position + Vector3.UP, false)
	check(shots.size() <= 1, "I8: five fire_at calls in one frame fire at most once (%d)" % shots.size())
	await _step(20)


# --- S ------------------------------------------------------------------------------------------------------------
func _trigger_once(target_pos: Vector3) -> Dictionary:
	await _step(40)   # cooldown clear
	var r := scene.player.fire_at(target_pos, false)
	await _step(1)
	return r


func _shotgun_and_melee() -> void:
	print("S. shotgun / melee hit integrity")
	var p := scene.player
	var b := _boss()
	_equip("plasma_shotgun")
	# large Guardian at 3 m: five pellets, one delivery, 5 x 15 x 30/24 = 93.75 (4W-05B base 15)
	b.hp = b.max_hp
	b.weak_point_open = false
	p.reset_to(b.global_position + Vector3(3.0, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(b)
	var r := await _trigger_once(b.aim_center())
	var lh: Dictionary = b.last_hit
	results["shotgun_guardian_3m"] = {"pellets": r.get("pellets_hit"), "deliveries": r.get("deliveries"), "damage": b.last_damage_taken}
	check(int(r.get("pellets_hit", 0)) == 5 and int(r.get("deliveries", 0)) == 1 and int(lh.get("pellets", 0)) == 5
		and absf(b.last_damage_taken - 93.75) < 0.01,
		"S4: Guardian at 3 m: all 5 pellets count, summed in one delivery: %.2f (was 150 per trigger)" % b.last_damage_taken)
	# move the boss out of the way for ordinary-enemy cases
	b.collision_layer = 0
	b.global_position += Vector3(0.0, 0.0, -60.0)
	var en: PrototypeEnemy = scene.enemy
	var base := Vector3(6.0, 0.0, -8.0)
	var hp_calls := [0]
	var on_hp := func(_h: int, _m: int) -> void: hp_calls[0] += 1
	en.hp_changed.connect(on_hp)
	var dist_rows := {}
	for dist in [1.5, 4.0, 6.0, 7.4, 9.0]:
		en.reset_at(base, [base] as Array[Vector3])
		en.max_hp = 100000
		en.hp = 100000
		en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
		p.reset_to(base + Vector3(dist, 0.1, 0.0))
		await _step(10)
		p.click_orders.lock_target(en)
		var total := 0
		var pel := 0
		for k in 6:
			hp_calls[0] = 0
			var hp0 := en.hp
			var rr := await _trigger_once(en.global_position + Vector3.UP * 0.8)
			total += hp0 - en.hp
			pel += int(rr.get("pellets_hit", 0))
			if hp_calls[0] > 1:
				total = -9999
		dist_rows[str(dist)] = {"units_6_triggers": total, "pellets_6_triggers": pel}
	results["shotgun_ordinary"] = dist_rows
	check(int(dist_rows["1.5"].units_6_triggers) >= 18 and int(dist_rows["1.5"].units_6_triggers) <= 19,
		"S1: point blank: 6 triggers = 18-19 units (6 x 75 / 24 = 18.75, carried) %s" % str(dist_rows["1.5"]))
	check(int(dist_rows["4.0"].units_6_triggers) > 0 and int(dist_rows["6.0"].units_6_triggers) < int(dist_rows["1.5"].units_6_triggers),
		"S2: medium range deals less than point blank (spread + falloff) %s / %s" % [str(dist_rows["4.0"]), str(dist_rows["6.0"])])
	check(int(dist_rows["7.4"].pellets_6_triggers) >= 1 and int(dist_rows["9.0"].pellets_6_triggers) == 0,
		"S3: pellets still reach at 7.4 m, nothing beyond the 7.5 m range (9 m: %s)" % str(dist_rows["9.0"]))
	check(dist_rows.values().all(func(v) -> bool: return int(v.units_6_triggers) >= 0), "S7: one apply_shot per enemy per trigger (pellets summed, never one call per pellet)")
	# extra collider on the same enemy: still one delivery per trigger
	var extra := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5
	extra.shape = sh
	extra.position = Vector3(0.0, 0.8, 0.45)
	en.add_child(extra)
	en.reset_at(base, [base] as Array[Vector3])
	en.hp = 100000
	p.reset_to(base + Vector3(2.0, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(en)
	hp_calls[0] = 0
	var rx := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(hp_calls[0] == 1 and int(rx.get("deliveries", 0)) == 1, "S7b: enemy with two collision shapes: one delivery for %d pellets" % int(rx.get("pellets_hit", 0)))
	extra.queue_free()
	# two enemies side by side: pellets split, two deliveries
	var en2 := en.duplicate() as PrototypeEnemy
	scene.add_child(en2)
	await _step(2)
	en2.ai_enabled = false
	en.reset_at(base + Vector3(0.0, 0.0, -0.6), [base] as Array[Vector3])
	en2.reset_at(base + Vector3(0.0, 0.0, 0.6), [base] as Array[Vector3])
	en.hp = 100000
	en2.max_hp = 100000
	en2.hp = 100000
	p.reset_to(base + Vector3(2.2, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(en)
	var r2 := await _trigger_once(base + Vector3.UP * 0.8)
	check(int(r2.get("deliveries", 0)) == 2, "S5: two nearby enemies are both hit by one trigger (%d deliveries, %d pellets)" % [int(r2.get("deliveries", 0)), int(r2.get("pellets_hit", 0))])
	en2.queue_free()
	# cover: a wall between explorer and enemy
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wcs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.4, 3.0, 4.0)
	wcs.shape = bx
	wall.add_child(wcs)
	scene.add_child(wall)
	wall.global_position = base + Vector3(1.6, 1.0, 0.0)
	en.reset_at(base, [base] as Array[Vector3])
	en.hp = 100000
	p.reset_to(base + Vector3(3.2, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(en)
	var hpw := en.hp
	var rw := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(en.hp == hpw and int(rw.get("deliveries", 0)) == 0, "S6: enemy behind cover takes nothing from the shotgun even while locked")
	check(p.last_feedback == "BLOCKED", "S6b: blocked attack feedback shown ('%s')" % p.last_feedback)
	_equip("plasma_blade")
	var rb := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(en.hp == hpw, "S6c: Plasma Blade cannot cut through the wall (was: any enemy within 3.4 m and 60 deg)")
	wall.queue_free()
	await _step(2)
	p.reset_to(base + Vector3(2.0, 0.1, 0.0))
	await _step(10)
	var rb2 := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(en.hp < hpw and int(rb2.get("deliveries", 0)) == 1, "S6d: without the wall the Blade hits (%d -> %d)" % [hpw, en.hp])
	# out of range feedback
	_equip("plasma_shotgun")
	p.reset_to(base + Vector3(11.0, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(en)
	p._feedback_cd = 0.0
	await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(p.last_feedback == "OUT OF RANGE", "S3b: locked target beyond the shotgun's range shows OUT OF RANGE ('%s')" % p.last_feedback)
	# moving enemy, locked Pulse Rifle
	_equip("pulse_rifle")
	en.reset_at(base, [base] as Array[Vector3])
	en.hp = 100000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	p.reset_to(base + Vector3(5.0, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(en)
	await _step(10)
	var hpm := en.hp
	shots.clear()
	Input.action_press("shoot")
	for i in 180:
		en.global_position = base + Vector3(0.0, 0.0, 1.2 * sin(float(i) / 60.0 * 2.0 / 1.2))
		await _step(1)
	Input.action_release("shoot")
	await _step(1)
	check(hpm - en.hp >= shots.size() - 1 and shots.size() >= 11, "S8: locked rifle keeps hitting a target moving at 2 m/s (%d hits / %d shots)" % [hpm - en.hp, shots.size()])
	# defeated enemy: no further damage, no extra signals
	en.hp = 1
	var rk := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	hp_calls[0] = 0
	var rk2 := await _trigger_once(en.global_position + Vector3.UP * 0.8)
	check(en.hp == 0 and hp_calls[0] == 0 and int(rk2.get("deliveries", 0)) == 0, "S9: a defeated enemy receives nothing further")
	en.hp_changed.disconnect(on_hp)
	en.reset_at(base, [base] as Array[Vector3])
	b.collision_layer = 4
	b.global_position += Vector3(0.0, 0.0, 60.0)
	if rb == null or rk == null:
		pass


# --- E ------------------------------------------------------------------------------------------------------------
func _effects() -> void:
	print("E. Guardian weapon effects")
	var p := scene.player
	var b: GuardianBoss = await _vespara_ready()
	p.reset_to(b.global_position + Vector3(4.0, 0.1, 0.0))
	await _step(10)
	p.click_orders.lock_target(b)
	await _step(30)
	# Venom: one shot -> 6 ticks of 4 = 24 over 3 s, then nothing; AI off does not freeze the status
	_equip("venom_pulse_weapon")
	b.clear_dot()
	b.dot_damage_total = 0.0
	await _trigger_once(b.aim_center())
	check(b.dot_active() and is_equal_approx(b.last_damage_taken, 26.0 * 1.25), "E1: Venom hit %.1f (26 x 30/24) and Venom applied" % b.last_damage_taken)
	await _step(200)
	check(is_equal_approx(b.dot_damage_total, 24.0) and not b.dot_active(), "E2: one application = 6 ticks x 4 = 24 over 3 s, then ends (%.1f)" % b.dot_damage_total)
	# refresh, no stacking: hits at t=0 and t=1 s -> runs until 4 s -> 8 ticks = 32
	b.dot_damage_total = 0.0
	await _trigger_once(b.aim_center())
	await _step(20)   # _trigger_once already waited 40+1 frames: second hit at ~1.0 s after the first
	await _trigger_once(b.aim_center())
	await _step(260)
	check(is_equal_approx(b.dot_damage_total, 32.0), "E3: re-application refreshes to 3 s and never stacks (8 ticks = %.1f)" % b.dot_damage_total)
	# stale Guardian selection must not leak to the rifle
	st.s4s.primary_weapon = "pulse_rifle"
	check(st.guardian4r.active_weapon == "venom_pulse_weapon", "E4 fixture: Venom stays the selected Guardian weapon")
	await _trigger_once(b.aim_center())
	check(is_equal_approx(b.last_damage_taken, 30.0) and not b.dot_active(), "E4: Pulse Rifle with Venom selected: 30 and no Venom (before 4W-01A: 46 + Venom)")
	# Crystal weak point
	_equip("crystal_resonance_weapon")
	b.weak_point_open = false
	await _trigger_once(b.aim_center())
	var lance_closed := b.last_damage_taken
	b.weak_point_open = true
	await _trigger_once(b.aim_center())
	var lance_open := b.last_damage_taken
	_equip("pulse_rifle")
	await _trigger_once(b.aim_center())
	var rifle_open := b.last_damage_taken
	b.weak_point_open = false
	results["crystal"] = {"closed": lance_closed, "open": lance_open, "rifle_open": rifle_open}
	check(is_equal_approx(lance_closed, 60.0) and is_equal_approx(lance_open, 60.0 * 1.75 * 1.25) and is_equal_approx(rifle_open, 52.5),
		"E5: Lance 60 outside / %.2f in the weak point (x1.75 x1.25, once); rifle in the weak point 52.5" % lance_open)
	# Venom kills the Guardian: defeat once, Venom cleared
	_equip("venom_pulse_weapon")
	b.max_hp = 600.0
	b.hp = 600.0
	await _trigger_once(b.aim_center())
	b.hp = 3.0   # fixture: leave less than one Venom tick
	var defeats := [0]
	b.defeated.connect(func(_g: String) -> void: defeats[0] += 1)
	var dot_at_defeat := [true]
	b.defeated.connect(func(_g: String) -> void: dot_at_defeat[0] = b.dot_active())
	await _step(40)
	check(defeats[0] == 1 and not dot_at_defeat[0] and st.guardians.is_defeated("vespara"),
		"E6: Venom tick finishes the Guardian once (defeated signals %d); status cleared at defeat" % defeats[0])
	var cores_before := st.guardians.cores_count()
	await _step(60)
	check(st.guardians.cores_count() == cores_before, "E6b: no reward from leftover ticks after defeat")
	# Tidal underwater vs land (land on Kryolith-free Vespara is not possible now: use the rematch-free Neravoss arena)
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
		check(false, "E7: Neravoss spawned for the underwater check")
		return
	nb.ai_enabled = false
	nb.max_hp = 100000.0
	nb.hp = 100000.0
	await _step(60)
	p.click_orders.lock_target(nb)
	_equip("tidal_pulse_weapon")
	await _trigger_once(nb.aim_center())
	var wet := nb.last_damage_taken
	var want_wet := snappedf(25.0 * 1.35, 0.1) * 1.25 * (0.85 + 0.15 * 0.25)
	_equip("pulse_rifle")
	await _trigger_once(nb.aim_center())
	var rifle_wet := nb.last_damage_taken
	results["tidal"] = {"underwater": wet, "rifle_underwater": rifle_wet}
	check(absf(wet - want_wet) < 0.05 and absf(rifle_wet - 30.0 * 0.85) < 0.01,
		"E7: Tidal underwater on Neravoss %.2f (25 x 1.35 once x 30/24 x armour 0.85 with 25%% pen); rifle %.2f" % [wet, rifle_wet])
	# leaving the water: Neravoss takes nothing (existing rule); Tidal on land has no bonus (unit test covers the number)
	st.uw.surface()
	p.diving = false
	await _step(5)
	var hpn := nb.hp
	_equip("tidal_pulse_weapon")
	await _trigger_once(nb.aim_center())
	check(is_equal_approx(nb.hp, hpn), "E8: surfaced: Neravoss ignores the hit (underwater-only rule kept)")


# --- R ------------------------------------------------------------------------------------------------------------
func _save_and_rewards() -> void:
	print("R. save / load")
	var p := scene.player
	_equip("venom_pulse_weapon")
	p.reset_to(Vector3(6.0, 0.1, -4.0))
	await _step(10)
	check(scene.save_game(), "R1: save with Venom equipped")
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	check(txt.find("w4_dmg_carry") < 0 and txt.find("dot_damage_total") < 0 and txt.find("last_hit") < 0 and txt.find("interval_s") < 0,
		"R2: no transient combat field in the save file")
	var ped: Interactable = scene.guardian_ctl.pedestals.get("vespara")
	var cores0 := st.guardians.cores_count()
	var had_ped := ped != null and is_instance_valid(ped)
	var claimed := had_ped and scene.guardian_ctl.interact(ped)
	await _step(3)
	var cores1 := st.guardians.cores_count()
	var c2 := is_instance_valid(ped) and scene.guardian_ctl.interact(ped)
	var r2 := st.guardians.claim_reward("vespara", st.bag, st.locker)
	check(had_ped and claimed and cores0 == 0 and cores1 == 1 and not c2 and not bool(r2.get("ok", false)) and st.guardians.cores_count() == 1,
		"R5: first-clear reward claimed once (Venom kill), repeated claims pay nothing (ped %s, claimed %s, cores %d -> %d, again %s / %s)"
		% [str(had_ped), str(claimed), cores0, cores1, str(c2), str(r2.get("ok", false))])
	check(scene.save_game(), "R6: save after the claim")
	var st0 := scene.load_game()
	await _step(20)
	st = scene.state
	check(st0 == SaveService.Status.OK and st.s4s.primary_weapon == "venom_pulse_weapon" and absf(st.s4s.weapon_interval_s("venom_pulse_weapon") - 0.24 / 1.10) < 1e-4,
		"R3: after load: Venom equipped, interval %.1f ms (modifier from crafted state, not stored)" % (st.s4s.weapon_interval_s("venom_pulse_weapon") * 1000.0))
	check(st.guardians.cores_count() == 1 and st.guardians.is_defeated("vespara"), "R7: defeat and the one Core survive the reload")
	var nb: GuardianBoss = scene.guardian_ctl.bosses.get("neravoss")
	check(nb == null or not nb.dot_active(), "R4: no Venom / status carried into the loaded world")
	check(p.fire_cooldown.time_left() <= 0.0, "R8: cooldown after load is clear (a load is a full world reset; no shot is gained, the boss also resets)")
