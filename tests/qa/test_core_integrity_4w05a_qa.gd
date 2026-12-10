extends SceneTree
## STARLiT Phase 4W-05A Core Architecture, True Pause & Interaction Integrity QA Suite.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_core_integrity_4w05a_qa.gd

const SAVE_PATH := "user://test_saves/core_integrity_4w05a_qa.json"
const MIN_CHECKS := 45

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String, detail := "") -> bool:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		var line := msg + (" — " + detail if detail != "" else "")
		failures.append(line)
		print("  FAIL: %s" % line)
	return cond


func _step(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _make_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = true
	root.add_child(scene)
	await _step(5)


func _run() -> void:
	print("=== STARLiT Phase 4W-05A Core Integrity QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _make_scene()

	await _sec_true_pause_subsystems()
	await _sec_nested_ownership_and_cycles()
	await _sec_guardian_pause_integrity()
	await _sec_input_integrity()
	await _sec_save_load_and_transitions()

	check(passed >= MIN_CHECKS, "all A1 sections ran to completion (%d checks passed, at least %d expected)" % [passed, MIN_CHECKS])
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(2)
	check(not paused, "SceneTree.paused is false after scene teardown")
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _sec_true_pause_subsystems() -> void:
	print("-- A1.1 true pause across gameplay subsystems")
	var st: GameState1B = scene.state
	st.route.hunger = 80.0
	st.route.thirst = 70.0
	st.flashlight_on = true
	scene.player.set_flashlight(true)
	st.flashlight_charge = 30.0
	scene.player.fire_cooldown.trigger(2.5)
	scene.player.dash._cooldown_left = 1.5
	scene.beacon_ctl._hurt_left_ms = 5000.0
	# Companion morale / stamina baseline
	var c_uid := ""
	if st.comp != null:
		st.bag.add("capture_capsule_basic", 5)
		for _try in range(5):
			var cap := st.comp.attempt_capture("w_pause_%d" % _try, "prism_crawler", "capture_capsule_basic", 1, 4, st.bag)
			if bool(cap.get("ok", false)) and st.comp.roster.size() > 0:
				var cr: Dictionary = st.comp.roster[0]
				c_uid = String(cr.get("unique_creature_id", ""))
				cr["stamina"] = 50
				cr["hunger"] = 0
				cr["morale"] = 60
				break
	# Start ship rest at partial HP so recovery timer is active
	scene.player.teleport_to(scene.clone_bay.global_position)
	scene.player.hp = 2
	st.hp = 2
	await _step(2)
	scene._hurt_left = 0.0
	scene.beacon_ctl._hurt_at_ms = -100000
	var rest_started := scene.ship_rest.start()
	check(rest_started, "ship rest started before true pause check", scene.ship_rest.last_refusal)
	scene.player.fire_cooldown.trigger(2.5)
	scene.player.dash._cooldown_left = 1.5
	scene.beacon_ctl._hurt_left_ms = 5000.0
	if st.defense != null:
		st.defense.cooldown_ms = 5000

	# Snapshot every subsystem before Esc pause
	var e_t0: float = scene.enemy._state_time
	var e_pos0: Vector3 = scene.enemy.global_position
	var pet_t0: float = scene.pet._t
	var cd0: float = scene.player.fire_cooldown.time_left()
	var dash_cd0: float = scene.player.dash.cooldown_left()
	var h0: float = st.route.hunger
	var th0: float = st.route.thirst
	var lamp0: float = st.flashlight_charge
	var gt0: float = st.game_time_ms
	var rest_acc0: float = scene.ship_rest._acc
	var hurt_ms0: float = scene.beacon_ctl._hurt_left_ms
	var ind_ms0: int = st.ind._acc_ms if st.ind != null else 0
	var raid_ms0: int = st.defense.cooldown_ms if st.defense != null else 0
	var comp_sta0: int = int(st.comp.find(c_uid).get("stamina", -1)) if c_uid != "" else -1
	var comp_mor0: int = int(st.comp.find(c_uid).get("morale", -1)) if c_uid != "" else -1
	var tel := ActionJuice.spawn_guardian_telegraph(scene, scene.player.global_position, 1.5, "vespara", Color.RED, 0.35)

	# Pause via Esc
	scene.menu_ui.open("main")
	check(scene.get_tree().paused and scene.explicit_pause() and scene.has_pause_owner(&"esc_menu"),
		"Esc menu enables SceneTree.paused via esc_menu owner")
	await _step(45)

	check(is_equal_approx(scene.enemy._state_time, e_t0) and scene.enemy.global_position.distance_to(e_pos0) < 0.001,
		"PrototypeEnemy AI & movement frozen during Esc pause (dt=%.4f)" % (scene.enemy._state_time - e_t0))
	check(is_equal_approx(scene.pet._t, pet_t0), "PetController (Lumen) frozen during Esc pause")
	check(cd0 > 2.0 and dash_cd0 > 1.0 and is_equal_approx(scene.player.fire_cooldown.time_left(), cd0) and is_equal_approx(scene.player.dash.cooldown_left(), dash_cd0),
		"player fire_cooldown (%.2f) and dash cooldown (%.2f) frozen during Esc pause" % [cd0, dash_cd0])
	check(st.route.hunger == h0 and st.route.thirst == th0 and st.flashlight_charge == lamp0 and st.game_time_ms == gt0,
		"hunger, thirst, flashlight charge and game_time_ms frozen during Esc pause")
	check(is_equal_approx(scene.ship_rest._acc, rest_acc0) and scene.player.hp == 2,
		"ship recovery timer frozen during Esc pause")
	check(is_equal_approx(scene.beacon_ctl._hurt_left_ms, hurt_ms0),
		"Beacon combat hold timer frozen during Esc pause (game time, not wall clock)")
	check((st.ind == null or st.ind._acc_ms == ind_ms0) and (st.defense == null or st.defense.cooldown_ms == raid_ms0),
		"Industry simulation and raid cooldown timer frozen during Esc pause")
	if c_uid != "":
		var cr1 := st.comp.find(c_uid)
		check(int(cr1.get("stamina", -1)) == comp_sta0 and int(cr1.get("morale", -1)) == comp_mor0,
			"companion stamina & morale frozen during Esc pause")
	check(is_instance_valid(tel), "ActionJuice telegraph tween paused (still valid after 45 paused frames > 0.35s)")

	# UI remains responsive while paused (can navigate screens and use a valid healing item)
	scene.menu_ui.open("settings")
	check(scene.menu_ui.is_open and scene.menu_ui.screen == "settings" and scene.get_tree().paused,
		"Esc menu UI stays responsive while paused")
	st.bag.add("medpatch", 1)
	var heal_res: Dictionary = st.s4s.use_item("medpatch", st.bag, st.locker)
	await _step(2)
	check(bool(heal_res.ok) and scene.player.hp == 4 and st.game_time_ms == gt0,
		"legitimate healing item usable while paused (+2 HP -> 4) without advancing game time")

	# Resume and verify NO catch-up simulation (single frame delta only)
	scene.menu_ui.close()
	await _step(1)
	var dt_after: float = st.game_time_ms - gt0
	check(not scene.get_tree().paused and dt_after > 0.0 and dt_after <= 25.0,
		"resume advances only single frame delta (%.2f ms, zero catch-up)" % dt_after)
	await _step(35)
	check(not is_instance_valid(tel), "ActionJuice telegraph resumes and cleans up cleanly after unpause")
	check((not is_equal_approx(scene.enemy._state_time, e_t0) or scene.enemy.global_position.distance_to(e_pos0) > 0.01) and scene.player.fire_cooldown.time_left() < cd0,
		"enemy AI and player cooldowns resume normally after unpause",
		"e_t=%.3f->%.3f dist=%.3f cd=%.3f->%.3f" % [e_t0, scene.enemy._state_time, scene.enemy.global_position.distance_to(e_pos0), cd0, scene.player.fire_cooldown.time_left()])

	# Star Map true pause + Focus Loss true pause
	var e_sm0: float = scene.enemy._state_time
	var gt_sm0: float = st.game_time_ms
	scene.phase2b.open_map()
	check(scene.get_tree().paused and scene.has_pause_owner(&"star_map"), "Star Map acquires star_map pause and pauses tree")
	await _step(25)
	check(is_equal_approx(scene.enemy._state_time, e_sm0) and st.game_time_ms == gt_sm0,
		"Star Map freezes both rules layer and enemy nodes")
	scene.phase2b.close_map()
	await _step(2)

	var e_fl0: float = scene.enemy._state_time
	var gt_fl0: float = st.game_time_ms
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(scene.get_tree().paused and scene.has_pause_owner(&"focus_lost"), "Focus loss acquires focus_lost pause and pauses tree")
	await _step(25)
	check(is_equal_approx(scene.enemy._state_time, e_fl0) and st.game_time_ms == gt_fl0,
		"Focus loss freezes both rules layer and enemy nodes")
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _step(2)
	check(not scene.get_tree().paused and st.game_time_ms > gt_fl0, "Focus restoration resumes simulation")

	# Ordinary panel ([I] Inventory) preserves 4W-04 policy: NOT global pause
	var h_inv0: float = st.route.hunger
	scene.phase4j_ui.open_panel("inventory")
	await _step(30)
	check(not scene.get_tree().paused and scene.player.ui_modal_open and scene.combat_paused() and st.route.hunger < h_inv0,
		"Inventory [I] preserves 4W-04 policy: not global pause, blocks player input, freezes Guardians")
	scene.phase4j_ui.close()
	await _step(2)


func _sec_nested_ownership_and_cycles() -> void:
	print("-- A1.2 nested pause ownership & leak stability")
	# 1. Esc -> FocusOut -> FocusIn -> stays paused
	scene.menu_ui.open("main")
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(scene.get_tree().paused and scene.explicit_pause() and scene.player.movement_locked,
		"Esc + FocusOut -> FocusIn keeps game paused")
	scene.menu_ui.close()
	check(not scene.get_tree().paused and not scene.player.movement_locked, "closing Esc after FocusIn resumes")

	# 2. Star Map + Esc -> close Esc -> stays paused
	scene.phase2b.open_map()
	scene.menu_ui.open("main")
	scene.menu_ui.close()
	check(scene.phase2b.map_open and scene.get_tree().paused and scene.player.movement_locked,
		"Star Map + Esc -> close Esc keeps Star Map pause intact")
	scene.phase2b.close_map()
	check(not scene.get_tree().paused and not scene.player.movement_locked, "closing Star Map clears pause")

	# 3. Repeated pause/resume loop: zero monotonic node or orphan leak
	await _step(2)
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for _i in range(20):
		scene.menu_ui.open("main")
		await _step(1)
		scene.menu_ui.close()
		await _step(1)
	var nodes_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(not scene.get_tree().paused and nodes_after <= nodes_before + 2 and orphans_after <= orphans_before,
		"20 pause/resume cycles: no node or orphan growth (nodes %d -> %d, orphans %d -> %d)" % [
			nodes_before, nodes_after, orphans_before, orphans_after])


func _sec_guardian_pause_integrity() -> void:
	print("-- A1.3 Guardian encounter pause integrity (telegraph, execute, hazard, recovery, weak-point, phase)")
	var b: GuardianBoss = scene.guardian_ctl.bosses.get("vespara") as GuardianBoss
	if not check(b != null and is_instance_valid(b), "Vespara Guardian present"):
		return
	var BS := GuardianBoss.BossState
	scene.player.hp = scene.player.max_hp
	scene.state.hp = scene.player.hp
	b.ai_enabled = true
	b.position = Vector3(-12.4, 0.0, -9.1)
	scene.player.teleport_to(Vector3(-9.4, 0.0, -9.1))
	await _step(2)

	# 1. Telegraph freeze + resume
	b._make_attack("claw_rush")
	b._enter_state(BS.TELEGRAPH)
	await _step(10)
	var tel_t0: float = b._state_t
	var hp0: int = scene.player.hp
	var bhp0: float = b.hp
	scene.menu_ui.open("main")
	await _step(90)
	check(b.boss_state == BS.TELEGRAPH and is_equal_approx(b._state_t, tel_t0) and scene.player.hp == hp0 and b.hp == bhp0,
		"Guardian TELEGRAPH frozen over 90 paused frames (t=%.3f -> %.3f, no invisible damage, no HP reset)" % [tel_t0, b._state_t])
	scene.menu_ui.close()
	await _step(5)
	check(b._state_t > tel_t0 and b.boss_state == BS.TELEGRAPH,
		"Guardian TELEGRAPH resumes smoothly without skipping (t=%.3f)" % b._state_t)

	# 2. Attacking execution freeze
	b._enter_state(BS.ATTACKING)
	b._start_execute()
	await _step(3)
	var exec_t0: float = b._state_t
	var hits_before := 0
	var hp_exec0: int = scene.player.hp
	scene.menu_ui.open("main")
	await _step(45)
	check(b.boss_state == BS.ATTACKING and is_equal_approx(b._state_t, exec_t0) and scene.player.hp == hp_exec0,
		"Guardian ATTACKING state frozen during pause (t=%.3f -> %.3f)" % [exec_t0, b._state_t])
	scene.menu_ui.close()
	await _step(3)
	check(b._state_t > exec_t0 or b.boss_state == BS.RECOVERING, "Guardian ATTACKING resumes normally")

	# 3. Active hazard freeze (spore_bloom)
	b._make_attack("spore_bloom")
	b._enter_state(BS.TELEGRAPH)
	b._enter_state(BS.ATTACKING)
	b._start_execute()
	await _step(5)
	var hz_count0: int = b.hazards.size()
	var hz_life0: float = float(b.hazards[0].life) if hz_count0 > 0 else -1.0
	scene.menu_ui.open("main")
	await _step(60)
	var hz_life1: float = float(b.hazards[0].life) if b.hazards.size() > 0 else -1.0
	check(hz_count0 > 0 and b.hazards.size() == hz_count0 and is_equal_approx(hz_life1, hz_life0),
		"Guardian active hazard lifetime & count frozen during pause (count=%d, life=%.3f -> %.3f)" % [hz_count0, hz_life0, hz_life1])
	scene.menu_ui.close()
	await _step(5)
	var hz_life2: float = float(b.hazards[0].life) if b.hazards.size() > 0 else -1.0
	check(b.hazards.size() == hz_count0 and hz_life2 < hz_life0,
		"Guardian hazard resumes with zero duplication (count=%d, life=%.3f)" % [b.hazards.size(), hz_life2])

	# 4. Recovery & weak-point window freeze + phase transition preservation
	b._finish_execute()
	b._make_attack("claw_rush")
	b._enter_state(BS.RECOVERING)
	# Drive phase 2 threshold without defeating
	b.hp = b.max_hp * 0.55
	b.phase = 2
	await _step(5)
	var rec_t0: float = b._state_t
	var ph0: int = b.phase
	var bhp_p2: float = b.hp
	scene.menu_ui.open("main")
	await _step(60)
	check(b.boss_state == BS.RECOVERING and b.weak_point_open and is_equal_approx(b._state_t, rec_t0) and b.phase == ph0 and is_equal_approx(b.hp, bhp_p2),
		"Guardian RECOVERY + weak_point_open + phase %d + HP %.0f preserved during pause" % [b.phase, b.hp])
	scene.menu_ui.close()
	await _step(5)
	check(b._state_t > rec_t0 and b.phase == ph0 and is_equal_approx(b.hp, bhp_p2),
		"Guardian RECOVERY + phase resumes cleanly without HP reset")

	# Clean reset back to ship
	b.clear_hazards()
	b._enter_state(BS.DORMANT)
	scene.player.teleport_to(scene.spawn.global_position)
	await _step(3)


func _sec_input_integrity() -> void:
	print("-- A1.4 player input integrity (production Input actions & viewport events)")
	scene.player.use_sim_input = false
	scene.player.teleport_to(scene.spawn.global_position)
	await _step(3)

	# 1. No movement or shooting through Esc menu (production Input.action_press)
	var shots := [0]
	var shot_cb := func(_dir: Vector3) -> void: shots[0] += 1
	scene.player.shot_fired.connect(shot_cb)
	scene.menu_ui.open("main")
	var p0 := scene.player.global_position
	Input.action_press(&"move_right")
	Input.action_press(&"shoot")
	await _step(12)
	check(scene.player.global_position.distance_to(p0) < 0.001 and int(shots[0]) == 0,
		"production WASD + LMB blocked during Esc pause (moved=%.4f, shots=%d)" % [scene.player.global_position.distance_to(p0), int(shots[0])])

	# 2. Held shoot across Esc close: must NOT fire until released (no stuck/accidental shot)
	scene.menu_ui.close()
	await _step(8)
	check(int(shots[0]) == 0, "holding LMB while closing Esc does not fire accidentally (shots=%d)" % int(shots[0]))
	Input.action_release(&"move_right")
	Input.action_release(&"shoot")
	await _step(3)

	# 3. Real viewport mouse click on HUD Menu button must NOT click-through and fire weapon
	var btn: Button = scene.menu_ui._menu_btn
	var bpos := btn.get_global_rect().get_center()
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = bpos
	mb_down.global_position = bpos
	root.push_input(mb_down)
	Input.action_press(&"shoot")
	await _step(4)
	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = bpos
	mb_up.global_position = bpos
	root.push_input(mb_up)
	Input.action_release(&"shoot")
	await _step(2)
	check(int(shots[0]) == 0, "clicking HUD Menu [Esc] button via viewport event does not click-through to shoot (shots=%d)" % int(shots[0]))
	if scene.menu_ui.is_open:
		scene.menu_ui.close()
		await _step(2)

	# 4. Held movement across focus loss: no stuck movement after focus returns until released
	Input.action_press(&"move_right")
	await _step(5)
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene.player._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _step(5)
	var pf0 := scene.player.global_position
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _step(8)
	check(scene.player.global_position.distance_to(pf0) < 0.05,
		"held key after focus loss requires release (no stuck drift: %.4f m)" % scene.player.global_position.distance_to(pf0))
	Input.action_release(&"move_right")
	await _step(3)
	Input.action_press(&"move_right")
	await _step(12)
	var moved_after := scene.player.global_position.distance_to(pf0)
	Input.action_release(&"move_right")
	await _step(2)
	check(moved_after > 0.25, "fresh key press after release moves normally (%.2f m)" % moved_after)

	# 5. No accidental harvesting / mining request while modal open
	var ore: Interactable = scene.get_tree().get_first_node_in_group("ore_nodes") as Interactable
	if ore != null:
		scene.phase4j_ui.open_panel("inventory")
		scene._on_mine_requested(ore)
		check(scene.mining == null, "mining request refused while Inventory modal is open")
		scene.phase4j_ui.close()
		await _step(2)

	# 6. No unintended vehicle action (Rover) while Inventory [I] modal is open
	scene.state.rover.unlocked = true
	scene.rover_ctl.apply_world()
	scene.rover_ctl.driving = true
	scene.rover_ctl.speed = 0.0
	scene.player.in_vehicle = true
	scene.phase4j_ui.open_panel("inventory")
	Input.action_press(&"move_up")
	await _step(10)
	var rspd: float = absf(scene.rover_ctl.speed)
	Input.action_release(&"move_up")
	scene.phase4j_ui.close()
	scene.rover_ctl.driving = false
	scene.player.in_vehicle = false
	scene.state.rover.unlocked = false
	scene.rover_ctl.apply_world()
	await _step(2)
	check(rspd < 0.01, "Rover throttle blocked while Inventory [I] modal is open (speed=%.4f)" % rspd)

	scene.player.shot_fired.disconnect(shot_cb)


func _sec_save_load_and_transitions() -> void:
	print("-- A1.5 save/load while paused & scene transitions")
	var st: GameState1B = scene.state
	st.guardian4r.crafted_tech["titan_guard_armor"] = true
	st.guardian4r.select_guardian_equipment("titan_guard_armor")
	scene.sync_max_hp()
	scene.player.hp = 4
	st.hp = 4
	var h0: float = st.route.hunger

	# Save while Esc paused
	scene.menu_ui.open("main")
	var ok_save := scene.save_game("manual")
	await _step(10)
	check(ok_save and st.route.hunger == h0 and scene.player.hp == 4 and scene.player.max_hp == 10,
		"save while paused preserves partial HP (4/10) and hunger")

	# Mutate HP, then load while Esc still open -> must stay paused, restore 4/10, never heal to full
	scene.player.hp = 9
	var load_st := scene.load_game(false)
	await _step(10)
	check(load_st == SaveService.Status.OK and scene.get_tree().paused and scene.menu_ui.is_open and scene.player.movement_locked,
		"load while Esc paused stays paused with movement locked", "status=%s err=%s paused=%s" % [SaveService.status_name(load_st), scene.saver.last_error, str(scene.get_tree().paused)])
	check(scene.player.hp == 4 and scene.player.max_hp == 10 and absf(scene.state.route.hunger - h0) <= 0.01,
		"load while paused restores partial HP (4/10) and hunger with zero catch-up", "hp=%d/%d h=%.3f vs %.3f" % [scene.player.hp, scene.player.max_hp, scene.state.route.hunger, h0])

	# Resume after load -> unpauses cleanly, partial HP stays 4/10
	scene.menu_ui.close()
	await _step(3)
	check(not scene.get_tree().paused and not scene.player.movement_locked and scene.player.hp == 4 and scene.player.max_hp == 10,
		"resume after load unlocks cleanly and keeps partial HP (4/10)", "hp=%d/%d" % [scene.player.hp, scene.player.max_hp])

	# Star Map planet travel under paused interface unpauses cleanly & preserves HP
	scene.state.beacon = null
	scene.state.trip.active = false
	scene.player.teleport_to(scene.spawn.global_position)
	await _step(2)
	scene.phase2b.open_map()
	check(scene.get_tree().paused, "Star Map paused before travel")
	var flew := scene.phase2b.travel_to("spore_moon")
	await _step(3)
	check(flew and not scene.get_tree().paused and not scene.phase2b.map_open and scene.player.hp == 4,
		"Star Map travel to Spore Moon unpauses cleanly and preserves partial HP (4/10)", "flew=%s chk=%s hp=%d" % [str(flew), str(scene.state.p2b.travel_check("spore_moon")), scene.player.hp])
	scene.phase2b.open_map()
	scene.phase2b.travel_to(Phase2BState.HOME)
	await _step(3)
	check(not scene.get_tree().paused and scene.player.hp == 4,
		"Star Map return to Verdant Moon unpauses cleanly and preserves partial HP (4/10)", "hp=%d" % scene.player.hp)
