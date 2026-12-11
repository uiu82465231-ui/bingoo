extends SceneTree
## STARLiT Phase 4W-05A Core Architecture, True Pause & Interaction Integrity QA Suite.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_core_integrity_4w05a_qa.gd

const SAVE_PATH := "user://test_saves/core_integrity_4w05a_qa.json"
const MIN_CHECKS := 90
const FIXTURE_4M := "res://tests/fixtures/saves/save_v3_4m_web.json"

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
	await _sec_interaction_reachability_and_prompts()
	await _sec_industry_fixture_4m()

	check(passed >= MIN_CHECKS, "all A1+A2 sections ran to completion (%d checks passed, at least %d expected)" % [passed, MIN_CHECKS])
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
	# Also verify real KEY_ESCAPE event opens Esc cleanly and stays open (no same-frame re-close)
	for down in [true, false]:
		var kev := InputEventKey.new()
		kev.keycode = KEY_ESCAPE
		kev.physical_keycode = KEY_ESCAPE
		kev.pressed = down
		Input.parse_input_event(kev)
		Input.flush_buffered_events()
		await _step(3)
	check(scene.menu_ui.is_open and scene.get_tree().paused, "production KEY_ESCAPE opens Esc pause cleanly and stays open")
	var shots := [0]
	var shot_cb := func(_dir: Vector3) -> void: shots[0] += 1
	scene.player.shot_fired.connect(shot_cb)
	var p0 := scene.player.global_position
	Input.action_press(&"move_right")
	Input.action_press(&"shoot")
	await _step(12)
	check(scene.player.global_position.distance_to(p0) < 0.001 and int(shots[0]) == 0,
		"production WASD + LMB blocked during Esc pause (moved=%.4f, shots=%d)" % [scene.player.global_position.distance_to(p0), int(shots[0])])

	# 2. Held shoot across Esc close: must NOT fire until released (no stuck/accidental shot)
	for down in [true, false]:
		var kev2 := InputEventKey.new()
		kev2.keycode = KEY_ESCAPE
		kev2.physical_keycode = KEY_ESCAPE
		kev2.pressed = down
		Input.parse_input_event(kev2)
		Input.flush_buffered_events()
		await _step(2)
	check(not scene.menu_ui.is_open and not scene.get_tree().paused, "production KEY_ESCAPE closes Esc pause cleanly")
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


func _make_wall(pos: Vector3, size := Vector3(4.0, 2.5, 0.35)) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.name = "TestWall_4W05A"
	w.collision_layer = 1
	w.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = Vector3(0.0, size.y * 0.5, 0.0)
	w.add_child(cs)
	scene.get_node("Level").add_child(w)
	w.global_position = pos
	return w


func _make_point(kind: String, tid: String, prompt: String, pos: Vector3, rng := 2.0) -> Interactable:
	var it := Interactable.new()
	it.name = "TestPt_" + tid
	it.kind = kind
	it.target_id = tid
	it.prompt = prompt
	it.range_m = rng
	it.needs_facing = false
	scene.get_node("Level").add_child(it)
	it.global_position = pos
	return it


func _sec_interaction_reachability_and_prompts() -> void:
	print("-- A2 interaction reachability (walls, priority, prompt consistency, lifecycle)")
	scene.player.use_sim_input = false
	scene.player.use_sim_aim = true
	var test_origin := Vector3(0.0, 0.0, 8.0)   # open landing apron clear of trees and rocks

	# 1. Station & Cargo behind solid wall (E & C both blocked)
	var locker_use: Interactable = scene.get_node("Level/Ship/CargoLocker/Use")
	var lp := locker_use.global_position
	var wall_l := _make_wall(lp + Vector3(0.0, 0.0, 0.45), Vector3(4.0, 2.5, 0.3))
	scene.player.teleport_to(lp + Vector3(0.0, 0.0, 0.95))
	scene.player.sim_aim_point = lp + Vector3(0.0, 0.8, 0.0)
	await _step(3)
	check(not locker_use.can_use_from(scene.player.global_position, scene.player.aim_dir) and scene.interact_target != locker_use,
		"CargoLocker behind solid wall is unreachable (not selected by E)")
	wall_l.queue_free()
	await _step(3)
	check(locker_use.can_use_from(scene.player.global_position, scene.player.aim_dir) and scene.interact_target == locker_use,
		"CargoLocker becomes reachable & selected once wall is removed")

	# 2. BatteryStation behind wall: production [C] key must NOT craft through the wall
	var batt_use: Interactable = scene.get_node("Level/Ship/BatteryStation/Use")
	var bp := batt_use.global_position
	scene.state.bag.add("ore_cyan", 4)
	var cells_before := scene.state.bag.count("battery") + scene.state.locker.count("battery")
	var wall_b := _make_wall(bp + Vector3(0.45, 0.0, 0.0), Vector3(0.25, 2.5, 4.0))
	scene.player.teleport_to(bp + Vector3(0.95, 0.0, 0.0))
	scene.player.sim_aim_point = bp + Vector3(0.0, 0.8, 0.0)
	await _step(3)
	check(not batt_use.can_use_from(scene.player.global_position, scene.player.aim_dir),
		"BatteryStation behind solid wall is unreachable")
	Input.action_press(&"craft")
	await _step(2)
	Input.action_release(&"craft")
	await _step(2)
	var cells_after_wall := scene.state.bag.count("battery") + scene.state.locker.count("battery")
	check(cells_after_wall == cells_before, "production [C] does not craft through solid wall (cells %d -> %d)" % [cells_before, cells_after_wall])
	wall_b.queue_free()
	await _step(3)
	check(scene.interact_target == batt_use and scene._prompt_text().contains("Craft cell"),
		"BatteryStation prompt appears cleanly with unobstructed LOS", "target=%s prompt=%s" % [scene.interact_target.target_id if scene.interact_target else "null", scene._prompt_text()])
	Input.action_press(&"craft")
	await _step(2)
	Input.action_release(&"craft")
	await _step(2)
	var cells_after_clear := scene.state.bag.count("battery") + scene.state.locker.count("battery")
	check(cells_after_clear == cells_before + 1, "production [C] crafts cleanly when unobstructed (%d -> %d)" % [cells_before, cells_after_clear])

	# 3. Decorative visual-only prop does NOT block interaction
	var deco := MeshInstance3D.new()
	deco.mesh = BoxMesh.new()
	scene.get_node("Level").add_child(deco)
	deco.global_position = bp + Vector3(0.0, 0.6, 0.40)
	await _step(2)
	check(batt_use.can_use_from(scene.player.global_position, scene.player.aim_dir),
		"visual-only decorative object without collision does not block interaction")
	deco.queue_free()

	# 4. Two nearby stations: obstructed nearer station yields to reachable farther station
	scene.player.teleport_to(test_origin)
	scene.player.sim_aim_point = test_origin + Vector3(0.0, 0.8, 2.0)
	var st_near := _make_point("station", "st_near_4w05a", "Near Station", test_origin + Vector3(0.0, 0.0, 0.9), 2.2)
	var st_far := _make_point("station", "st_far_4w05a", "Far Station", test_origin + Vector3(0.0, 0.0, -1.4), 2.2)
	var wall_s := _make_wall(test_origin + Vector3(0.0, 0.0, 0.45), Vector3(3.0, 2.5, 0.25))
	await _step(3)
	check(scene.interact_target == st_far, "obstructed nearer station yields to reachable farther station",
		"got=%s" % [scene.interact_target.target_id if scene.interact_target else "null"])
	wall_s.queue_free()
	st_near.queue_free()
	st_far.queue_free()
	await _step(2)

	# 5. Reachability BEFORE priority: obstructed high-priority station must NOT block reachable ore or discovery marker
	var st_hi := _make_point("station", "st_hi_4w05a", "Blocked Station", test_origin + Vector3(0.0, 0.0, 1.0), 2.2)
	var ore_lo := _make_point("ore", "ore_lo_4w05a", "Reachable Ore", test_origin + Vector3(1.3, 0.0, 0.0), 2.2)
	var disc_lo := _make_point("discovery_4t", "disc_lo_4w05a", "Reachable Marker", test_origin + Vector3(0.8, 0.0, 0.0), 2.2)
	# First unobstructed: station outranks both discovery marker and ore (preserves 4U priority)
	scene.player.sim_aim_point = test_origin + Vector3(0.0, 0.8, 1.0)
	await _step(3)
	check(scene.interact_target == st_hi, "unobstructed station outranks closer discovery marker (4U priority preserved)")
	# Now obstruct the station with a wall: reachability runs BEFORE priority so nearer discovery marker wins!
	var wall_p := _make_wall(test_origin + Vector3(0.0, 0.0, 0.5), Vector3(3.0, 2.5, 0.25))
	await _step(3)
	check(scene.interact_target == disc_lo, "obstructed high-priority station does not block reachable discovery marker",
		"got=%s" % [scene.interact_target.target_id if scene.interact_target else "null"])
	# Remove discovery marker -> reachable ore wins!
	disc_lo.queue_free()
	await _step(3)
	check(scene.interact_target == ore_lo, "obstructed station does not block reachable resource node (ore)",
		"got=%s" % [scene.interact_target.target_id if scene.interact_target else "null"])
	wall_p.queue_free()
	st_hi.queue_free()
	ore_lo.queue_free()
	await _step(2)

	# 6. NPC behind solid wall (settlement NPC)
	var npc_id := "thal_verdane"
	if scene.settlement_ctl != null and scene.settlement_ctl.npc_nodes.has(npc_id):
		var npc_body: Node3D = scene.settlement_ctl.npc_nodes[npc_id]
		var npc_pos := npc_body.global_position
		scene.player.teleport_to(npc_pos + Vector3(0.0, 0.0, 1.2))
		scene.player.sim_aim_point = npc_pos + Vector3(0.0, 0.8, 0.0)
		await _step(5)
		var npc_it: Interactable = npc_body.get_node_or_null("Talk") as Interactable
		if npc_it != null:
			check(npc_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
				"NPC reachable in open (own AnimatableBody3D does not self-block)")
			var wall_n := _make_wall(npc_pos + Vector3(0.0, 0.0, 0.6), Vector3(3.0, 2.5, 0.25))
			await _step(3)
			check(not npc_it.can_use_from(scene.player.global_position, scene.player.aim_dir) and scene.interact_target != npc_it,
				"NPC behind solid wall is unreachable")
			wall_n.queue_free()
			await _step(2)

	# 7. Beacon behind obstruction
	scene.state.s4s.placed_utilities.append({"uid": "b_wall_test", "id": "exploration_beacon", "pos": [test_origin.x, test_origin.y, test_origin.z], "layer": "surface"})
	scene.beacon_ctl.sync_visuals()
	await _step(2)
	var b_vis: Node3D = scene.beacon_ctl.visuals.get("b_wall_test")
	if b_vis != null:
		var b_it: Interactable = b_vis.get_node_or_null("Use") as Interactable
		var bpos := b_vis.global_position
		scene.player.teleport_to(bpos + Vector3(0.0, 0.0, 1.3))
		scene.player.sim_aim_point = bpos + Vector3(0.0, 0.8, 0.0)
		await _step(3)
		check(b_it != null and b_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Beacon reachable in open (own Body collider does not self-block)", "bpos=%s ppos=%s" % [str(bpos), str(scene.player.global_position)])
		var wall_bc := _make_wall(bpos + Vector3(0.0, 0.0, 0.65), Vector3(3.0, 2.5, 0.25))
		await _step(3)
		check(not b_it.can_use_from(scene.player.global_position, scene.player.aim_dir) and scene.interact_target != b_it,
			"Beacon behind solid obstruction is unreachable")
		wall_bc.queue_free()
	scene.state.s4s.placed_utilities = scene.state.s4s.placed_utilities.filter(func(u): return String(u.get("uid", "")) != "b_wall_test")
	scene.beacon_ctl.sync_visuals()
	await _step(2)

	# 8. Rover & cargo interaction (open vs behind solid wall)
	scene.state.rover.unlocked = true
	scene.rover_ctl.apply_world()
	await _step(2)
	if scene.rover_ctl.body != null and scene.rover_ctl.seat != null:
		var rpos := scene.rover_ctl.seat.global_position
		scene.player.teleport_to(rpos + Vector3(1.1, 0.0, 0.0))
		scene.player.sim_aim_point = rpos + Vector3(0.0, 0.8, 0.0)
		await _step(3)
		check(scene.rover_ctl.seat.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Rover seat reachable in open (Rover body does not self-block)")
		var wall_rv := _make_wall(rpos + Vector3(0.55, 0.0, 0.0), Vector3(0.25, 2.5, 4.0))
		await _step(3)
		check(not scene.rover_ctl.seat.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Rover seat behind solid wall is unreachable")
		wall_rv.queue_free()
	scene.state.rover.unlocked = false
	scene.rover_ctl.apply_world()
	await _step(2)

	# 9. Cave entrance (open vs behind solid wall)
	if scene.cave_ctl != null and scene.cave_ctl.mouth_root != null:
		var cave_it: Interactable = scene.cave_ctl.mouth_root.get_node_or_null("EnterCave") as Interactable
		if cave_it != null:
			var cpos := cave_it.global_position
			scene.player.teleport_to(cpos + Vector3(0.0, 0.0, 1.4))
			scene.player.sim_aim_point = cpos + Vector3(0.0, 0.8, 0.0)
			await _step(3)
			check(cave_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
				"Cave entrance reachable in open")
			var wall_cv := _make_wall(cpos + Vector3(0.0, 0.0, 0.7), Vector3(3.0, 2.5, 0.25))
			await _step(3)
			check(not cave_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
				"Cave entrance behind solid wall is unreachable")
			wall_cv.queue_free()
			await _step(2)

	# 10. Guardian reward pedestal (open vs behind solid wall)
	scene.state.guardians.mark_defeated("vespara")
	scene.guardian_ctl._sync_all()
	await _step(2)
	var ped_it: Interactable = scene.guardian_ctl.pedestals.get("vespara")
	if check(ped_it != null and is_instance_valid(ped_it), "Guardian reward pedestal spawned for defeated Vespara"):
		var ppos := ped_it.global_position
		scene.player.teleport_to(ppos + Vector3(0.0, 0.0, 1.3))
		scene.player.sim_aim_point = ppos + Vector3(0.0, 0.8, 0.0)
		await _step(3)
		check(ped_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Guardian reward pedestal reachable in open")
		var wall_gd := _make_wall(ppos + Vector3(0.0, 0.0, 0.65), Vector3(3.0, 2.5, 0.25))
		await _step(3)
		check(not ped_it.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Guardian reward pedestal behind solid wall is unreachable")
		wall_gd.queue_free()
		await _step(2)

	# 11. Door / gateway lever interaction (closed gate blocks from locked side; open side reachable)
	if scene.lever != null and scene.gate != null:
		scene.gate.set_open(false)
		var lpos := scene.lever.global_position
		scene.player.teleport_to(lpos + Vector3(0.0, 0.0, -1.0))
		scene.player.sim_aim_point = lpos + Vector3(0.0, 0.8, 0.0)
		await _step(3)
		check(scene.lever.can_use_from(scene.player.global_position, scene.player.aim_dir) and scene.interact_target == scene.lever,
			"Shortcut gate lever reachable from open side")
		var wall_gt := _make_wall(lpos + Vector3(0.0, 0.0, -0.5), Vector3(3.0, 2.5, 0.25))
		await _step(3)
		check(not scene.lever.can_use_from(scene.player.global_position, scene.player.aim_dir),
			"Shortcut gate lever blocked behind solid wall")
		wall_gt.queue_free()
		await _step(2)

	# 12. Deterministic tie-breaking + target destroyed / disabled / out-of-range prompt cleanup
	scene.player.teleport_to(test_origin)
	scene.player.sim_aim_point = test_origin + Vector3(0.0, 0.8, 1.0)
	var tie_b := _make_point("station", "tie_b", "Tie B", test_origin + Vector3(1.0, 0.0, 0.0), 2.0)
	var tie_a := _make_point("station", "tie_a", "Tie A", test_origin + Vector3(-1.0, 0.0, 0.0), 2.0)
	await _step(3)
	var first_pick := scene.interact_target
	check(first_pick == tie_a, "deterministic tie-breaking picks stable key (tie_a before tie_b)")
	# Destroy selected target mid-frame -> _prompt_text & interact immediately drop stale cached node!
	tie_a.queue_free()
	var prompt_after_free := scene._prompt_text()
	check(not prompt_after_free.contains("Tie A"), "destroyed target clears stale prompt immediately (%s)" % prompt_after_free)
	await _step(2)
	check(scene.interact_target == tie_b, "remaining reachable target takes over cleanly after destruction",
		"got=%s" % [scene.interact_target.target_id if scene.interact_target else "null"])
	# Disable target -> prompt clears
	tie_b.enabled = false
	check(scene._prompt_text() == "", "disabled/unloaded target clears prompt immediately")
	# Re-enable and move out of range -> prompt clears
	tie_b.enabled = true
	await _step(2)
	check(scene.interact_target == tie_b, "re-enabled target in range selected")
	scene.player.teleport_to(test_origin + Vector3(5.0, 0.0, 0.0))
	await _step(2)
	check(scene.interact_target != tie_b, "moving out of range drops target and clears prompt")
	tie_b.queue_free()
	scene.player.use_sim_aim = false
	await _step(2)


# ---- 4W-05A hotfix: the Phase 4M Web fixture, industrial interaction vs the wall -------------------------------------

func _load_4m_fixture(behind_fence: bool) -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(3)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_4M))
	if behind_fence:
		# The pre-hotfix fixture: the explorer stands north of the landing's SouthEdge fence (z 18.5..19), the factory behind it.
		d["checkpoint_position"] = [7.0, 0.0, 18.0]
		d["frontier"] = {"discovered": [], "generator_version": 1, "node_deltas": {}, "world_seed": 0}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	var fh := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	fh.store_string(JSON.stringify(d))
	fh.close()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = true
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(40)


func _tap_key(code: Key, frames := 4) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(frames)


func _bag_count(item: String) -> int:
	return scene.state.bag.count(item)


func _storage_count(sid: String, item: String) -> int:
	return (scene.state.ind.ent[sid].inv as Inventory).count(item)


func _cyan_on_map() -> int:
	var total := _bag_count("ore_cyan")
	var I = scene.state.ind
	for sid in I.ent:
		var e: Dictionary = I.ent[sid]
		if e.get("inv", null) is Inventory:
			total += (e.inv as Inventory).count("ore_cyan")
		for k in ["inb", "outb"]:
			if e.get(k, null) is Dictionary:
				total += int((e[k] as Dictionary).get("ore_cyan", 0))
	return total


func _industry_it(sid: String) -> Interactable:
	for n in get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it != null and it.kind == "industry" and it.target_id == sid:
			return it
	return null


func _sec_industry_fixture_4m() -> void:
	print("-- A2 hotfix: industrial storage on the Web 4M fixture (reachable, behind the fence, own collider, production, drone, pause, save)")
	var src := "outpost_1"
	# --- B. the factory behind a solid fence: E must not reach it (this is what the old fixture relied on) ---
	await _load_4m_fixture(true)
	var ppos: Vector3 = scene.player.global_position
	check(absf(ppos.x - 7.0) < 0.3 and absf(ppos.z - 18.0) < 0.3, "behind-fence fixture: explorer north of the SouthEdge fence", str(ppos))
	var it0 := _industry_it(src)
	check(it0 != null and it0.distance_from(ppos) < it0.range_m, "behind-fence: the storage is inside its range (2.0 m < 2.4 m)")
	check(it0 != null and not it0.has_line_of_sight_from(ppos), "behind-fence: line of sight to the storage is blocked")
	check(not scene._prompt_text().begins_with("Industrial Storage") and scene.interact_target == null, "behind-fence: no Industrial Storage prompt", scene._prompt_text())
	var bag_before := _bag_count("ore_cyan")
	await _tap_key(KEY_E, 4)
	await _step(10)
	check(_bag_count("ore_cyan") == bag_before and _storage_count(src, "ore_cyan") == 0, "behind-fence: real [E] moves no ore through the wall (bag=%d store=%d)" % [_bag_count("ore_cyan"), _storage_count(src, "ore_cyan")])
	# F. a reachable neighbour beside the obstructed storage is still selected
	var near_pt := _make_point("station", "hotfix_near", "Near Point", ppos + Vector3(-1.0, 0.0, 0.0), 2.0)
	await _step(3)
	check(scene.interact_target == near_pt, "behind-fence: a reachable neighbour is selected, the obstructed storage does not steal E",
		"got=%s" % [scene.interact_target.target_id if scene.interact_target else "null"])
	near_pt.queue_free()

	# --- A. the shipped fixture: the explorer stands on the real Frontier floor beside the storage ---
	await _load_4m_fixture(false)
	ppos = scene.player.global_position
	check(absf(ppos.x - 5.4) < 0.3 and absf(ppos.z - 20.0) < 0.3, "shipped fixture: explorer stands on the factory side (not sent back to the ship)", str(ppos))
	var it := _industry_it(src)
	check(it != null and it.enabled and it.distance_from(ppos) <= it.range_m, "shipped fixture: storage in range and enabled")
	check(it != null and it.has_line_of_sight_from(ppos), "shipped fixture: line of sight to the storage is clear")
	# C. the target's own collider is in the way of a bare ray, but never blocks its own interaction
	var sp := scene.get_world_3d().direct_space_state
	var from := Vector3(ppos.x, ppos.y + 0.65, ppos.z)
	var to := Vector3(it.global_position.x, from.y, it.global_position.z)
	var bare := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, []))
	check(not bare.is_empty() and String((bare.collider as Node).get_path()).contains("Ind_" + src), "the storage's own collider is what a bare ray hits", str(bare.get("collider")))
	check(sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, it._los_exclude_rids())).is_empty(),
		"own collider is excluded for its own interaction")
	check(scene._prompt_text().begins_with("Industrial Storage") and scene.interact_target == it, "shipped fixture: prompt shows Industrial Storage", scene._prompt_text())
	# D. real [E]: exactly the bag's Cyan Ore moves into the storage
	var bag_ore := _bag_count("ore_cyan")
	check(bag_ore == 12, "bag holds 12 Cyan Ore before [E]", str(bag_ore))
	await _tap_key(KEY_E, 4)
	await _step(10)
	check(_bag_count("ore_cyan") == 0 and _storage_count(src, "ore_cyan") >= 10 and _cyan_on_map() <= 12,
		"real [E] moves the bag's 12 Cyan Ore into the factory (bag=%d store=%d on map=%d; the inserter and crusher may already hold or have used some)" % [_bag_count("ore_cyan"), _storage_count(src, "ore_cyan"), _cyan_on_map()])
	# Production through the real consumer: the crusher crafts, the drone works, nothing is duplicated.
	var I = scene.state.ind
	var states := {}
	for _i in 30:
		await _step(60)
		for dr in I.air.drones.values():
			states[String(dr.get("state", ""))] = true
		if int(I.stats.crafted) >= 2 and (states.has("Loading") or states.has("Flying") or states.has("Unloading")):
			break
	check(int(I.stats.crafted) >= 2, "crusher line crafts at least 2 (crafted=%d)" % int(I.stats.crafted))
	check(states.has("Loading") or states.has("Flying") or states.has("Unloading"), "cargo drone works its route (%s)" % ", ".join(states.keys()))
	var cyan_total := _cyan_on_map()
	check(cyan_total <= 12, "Cyan Ore is never duplicated (total on the map = %d, started 12)" % cyan_total)
	# H. pause and resume: no crafting while the Esc menu is open, work resumes afterwards
	await _tap_key(KEY_ESCAPE, 3)
	check(scene.menu_ui.is_open and scene.get_tree().paused, "Esc pauses the factory scene")
	var crafted_p := int(I.stats.crafted)
	await _step(240)
	check(int(I.stats.crafted) == crafted_p, "no crafting while paused (crafted stays %d)" % crafted_p)
	await _tap_key(KEY_ESCAPE, 3)
	check(not scene.menu_ui.is_open and not scene.get_tree().paused, "Esc again resumes")
	# I. save and load keep the factory, the drone and a legitimate spawn
	check(scene.save_game("hotfix", true), "manual save on the factory side succeeds")
	var snap_crafted := int(I.stats.crafted)
	scene.load_game()
	await _step(30)
	check(scene.state.outpost.structures.size() >= 13 and scene.state.ind.air.drones.size() == 1, "save -> load keeps 13+ buildings and the drone")
	check(scene.player.global_position.distance_to(Vector3(5.4, 0.0, 20.0)) < 8.0 or scene.state.location == "planet", "save -> load keeps the explorer on the planet near the factory")
	check(int(scene.state.ind.stats.crafted) >= snap_crafted - 0, "save -> load keeps the crafted counter")
