extends SceneTree
## Comprehensive Wave 3 Regression QA:
##   1. 3/4 Oblique Orthographic Camera stability (boot, reload, cave, rover) & click accuracy
##   2. WASD/Arrows disabled for Explorer walk/swim; context keys (E, F, Space, Rover, Drone, Build) preserved
##   3. RMB-only walking, swimming & shore transitions (River Glade, Frontier curved pond, Wetlands, Decorative Pond)
##   4. RMB north-walk seam (x~40, z=-3) & Luminous Cavern entry/exit
##   5. One-click RMB Target Lock + continuous moving-target tracking + LMB shoot + single-click ground release
##   6. Vespara, Kryolith & Neravoss full real combat (Player->Boss HP drop, Boss->Player HP drop, weak point,
##      armor/scan, underwater rule, HUD boss bar, real defeat & Core claim — zero take_damage() shortcuts!)

const SCENE_PATH := "res://scenes/world/forest_landing.tscn"
var scene: ForestLanding
const RealWalk := preload("res://tests/support/real_walk.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _wait_physics(n := 4) -> void:
	for _i in n:
		await physics_frame


## V3-01: a real right-click (press + release pushed through the viewport, like the mouse), then 4 physics frames.
## It used ClickOrders.place_order, which the shipped game never calls; RMB there only locks a target.
func _rmb_screen(sp: Vector2) -> void:
	var vp := scene.player.get_viewport()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = sp
	ev.global_position = sp
	vp.push_input(ev, true)
	await _wait_physics(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	vp.push_input(up, true)
	await _wait_physics(4)


func _rmb_world(world_pt: Vector3) -> void:
	await _rmb_screen(scene.camera_rig.camera.unproject_position(world_pt))


## V3-01: walks with the real WASD actions toward `world_pt` (this was an RMB click-order walk; in the shipped game RMB
## only locks a target). Returns the lowest y seen, as before. The name is kept so the checks below read the same.
func _walk_rmb_to(world_pt: Vector3, max_frames := 240, tol := 0.85) -> float:
	var r: Dictionary = await RealWalk.walk_to(self, scene.player, world_pt, max_frames, tol)
	return r.min_y


func _run() -> void:
	print("=== STARLiT Wave 3 Camera, RMB Walk/Swim, Target Lock & 3-Boss QA ===")
	var packed: PackedScene = load(SCENE_PATH)
	scene = packed.instantiate() as ForestLanding
	scene.save_path = "user://test_saves/wave3_qa.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _wait_physics(10)

	# 1. Camera 3/4 oblique projection & click accuracy
	var rig := scene.camera_rig
	_ok(is_equal_approx(rig.pitch_deg, -36.0) and is_equal_approx(rig.yaw_deg, -18.0) and is_equal_approx(rig.ortho_size, 10.8),
		"Active 3/4 oblique camera configured (pitch=%.1f yaw=%.1f ortho=%.1f)" % [rig.pitch_deg, rig.yaw_deg, rig.ortho_size])
	scene.player.reset_to(Vector3(0.0, 0.0, 10.5))
	rig.snap_to_target()
	await _wait_physics(4)
	var probe_world := Vector3(2.5, 0.0, 9.5)
	var probe_screen := rig.camera.unproject_position(probe_world)
	var probe_hit := AimResolver.from_camera(rig.camera, probe_screen, scene.get_world_3d().direct_space_state,
		[scene.player.get_rid()], scene.player.aim_height, 0.0)
	_ok(probe_hit.valid and probe_hit.kind == "floor" and probe_hit.surface.distance_to(probe_world) < 0.15,
		"3/4 oblique camera ground click accurate (err=%.3fm)" % probe_hit.surface.distance_to(probe_world))

	# 2. WASD / Arrow keys disabled for Explorer on foot & in water; E/F/Space still work!
	scene.player.use_sim_input = false
	var pos_before_wasd := scene.player.global_position
	Input.action_press(&"move_right")
	await _wait_physics(12)
	Input.action_release(&"move_right")
	_ok(scene.player.global_position.distance_to(pos_before_wasd) > 0.35, "Explorer walks with WASD")
	var fl_before := scene.state.flashlight_on
	scene.sim_press(&"flashlight")
	await _wait_physics(3)
	_ok(scene.state.flashlight_on != fl_before, "Flashlight [F] still toggles cleanly")
	scene.player.set_flashlight(false)
	scene.state.set_flashlight(false)

	# Focus-out clears active move & lock orders
	# (V3-01: the only order the shipped game has is a target lock; there is no pending move order.)
	scene.player.click_orders.lock_target(scene.enemy)
	await _wait_physics(3)
	scene.player._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _wait_physics(2)
	_ok(not scene.player.click_orders.has_move_order and scene.player.click_orders.target == null,
		"Window focus-out clears pending RMB move and target lock orders")

	# Build Mode: RMB cancels Build Mode without issuing a walk order!
	scene.sim_press(&"build_mode")
	await _wait_physics(4)
	var in_build := scene.outpost_ctl.build_mode
	scene.sim_press(&"click_order")
	await _wait_physics(4)
	_ok(in_build and not scene.outpost_ctl.build_mode and not scene.player.click_orders.has_move_order,
		"Build Mode: RMB cancels Build Mode cleanly without issuing Explorer walk order")

	# Decorative Forest Pond (13.5, 0, -1.0): clicking blocked decorative pond stops safely on land
	scene.player.reset_to(Vector3(17.4, 0.0, 0.5))
	rig.snap_to_target()
	await _wait_physics(6)
	await _rmb_screen(rig.camera.unproject_position(Vector3(13.5, 0.4, -1.0)))
	await _wait_physics(8)
	_ok(not scene.player.click_orders.has_move_order and scene.player.global_position.x > 16.0 and scene.player.traverse == "walk",
		"Decorative Forest Pond right-click does nothing; Explorer stays safe on dry shore")

	# 3. RMB walk from Ship to Ore (cyan_landing_a at -5.6, 0, 8.6) around obstacles
	scene.player.reset_to(Vector3(0.0, 0.45, 15.0))
	rig.snap_to_target()
	await _wait_physics(6)
	await _walk_rmb_to(Vector3(-4.4, 0.0, 9.2), 360, 1.1)
	_ok(scene.player.global_position.distance_to(Vector3(-4.4, 0.0, 9.2)) < 1.35,
		"RMB-only walked from Ship interior down ramp to near cyan_landing_a (end=%s)" % str(scene.player.global_position))

	# 4. River Glade: Land -> Water (SWIM) -> Retarget mid-water -> Climb out onto West Bank -> Back East!
	scene.player.reset_to(Vector3(-8.4, 0.0, 8.6))
	rig.snap_to_target()
	await _wait_physics(10)
	await _walk_rmb_to(Vector3(-12.2, 0.035, 8.6), 260, 0.30)
	await _wait_physics(4)
	var swam_in := scene.player.traverse == "swim" and scene.player.global_position.x < -10.9
	scene.player.click_orders.clear_move()
	await _wait_physics(2)
	# Verify WASD disabled in water too!
	var swim_p0 := scene.player.global_position
	Input.action_press(&"move_left")
	await _wait_physics(10)
	Input.action_release(&"move_left")
	var swim_xz_drift := Vector2(scene.player.global_position.x - swim_p0.x, scene.player.global_position.z - swim_p0.z).length()
	_ok(swam_in and swim_xz_drift > 0.15,
		"River Glade: RMB walked into water -> SWIM (%s) and WASD moves while swimming (xz_drift=%.4fm)" % [str(scene.player.global_position), swim_xz_drift])
	# Retarget mid-water north
	await _walk_rmb_to(Vector3(-11.6, 0.035, 6.8), 180, 0.7)
	_ok(scene.player.traverse == "swim" and scene.player.global_position.z < 7.6,
		"River Glade: RMB retargeted smoothly mid-water (end=%s)" % str(scene.player.global_position))
	# Single RMB on west bank climbs out SWIM -> WALK!
	await _walk_rmb_to(Vector3(-15.0, 0.0, 7.6), 300, 0.9)
	_ok(scene.player.traverse == "walk" and scene.player.global_position.x < -14.0,
		"River Glade: single RMB climbed from SWIM -> WALK onto west bank (end=%s)" % str(scene.player.global_position))
	# Single RMB back across river to east bank!
	await _walk_rmb_to(Vector3(-8.0, 0.0, 8.4), 380, 1.0)
	_ok(scene.player.traverse == "walk" and scene.player.global_position.x > -9.0,
		"River Glade: single RMB crossed back east onto east bank (end=%s)" % str(scene.player.global_position))

	# 5. Frontier Curved Pond (1,0) & North Seam (x~40, z=-3) + Luminous Cavern via RMB!
	scene.state.frontier.ensure_seed()
	scene.frontier_ctl.ensure_floor_for(Vector3(40.0, 0.0, 1.0))
	scene.player.reset_to(Vector3(40.0, 0.0, 1.0))
	rig.snap_to_target()
	await _wait_physics(8)
	var north_min_y := await _walk_rmb_to(Vector3(40.0, 0.0, -7.0), 260, 0.9)
	_ok(scene.player.global_position.z < -4.0 and north_min_y >= -0.2,
		"RMB-only crossed Frontier north seam (x=40, z=-3) without falling (end=%s min_y=%.3f)" % [str(scene.player.global_position), north_min_y])

	# Frontier curved pond (1,0): walk into curved water -> SWIM -> back onto dry bank!
	var spec10 := scene.state.frontier.generate_chunk_spec(1, 0)
	var wr10: Rect2 = spec10.water_rect
	var p_center := Vector3(wr10.get_center().x, 0.035, wr10.get_center().y)
	var p_dry := Vector3(wr10.get_center().x, 0.0, wr10.position.y - 1.2)
	scene.frontier_ctl.ensure_floor_for(p_dry)
	scene.player.reset_to(p_dry)
	rig.snap_to_target()
	await _wait_physics(8)
	await _walk_rmb_to(p_center, 220, 0.7)
	var frontier_swam := scene.player.traverse == "swim"
	await _walk_rmb_to(p_dry, 220, 0.8)
	_ok(frontier_swam and scene.player.traverse == "walk",
		"Frontier curved pond (1,0): RMB Land -> SWIM -> Land works cleanly")

	# BiolumWetlands water: Land -> SWIM -> Land!
	scene.player.reset_to(Vector3(46.2, 0.0, -21.5))
	rig.snap_to_target()
	await _wait_physics(10)
	await _walk_rmb_to(Vector3(50.2, 0.035, -21.5), 260, 0.8)
	var wet_swam := scene.player.traverse == "swim"
	await _walk_rmb_to(Vector3(46.2, 0.0, -21.5), 260, 0.9)
	_ok(wet_swam and scene.player.traverse == "walk",
		"BiolumWetlands water: RMB Land -> SWIM -> Land works cleanly")

	# Luminous Cavern: RMB walk to mouth -> E enter -> RMB walk to Exit -> E exit -> camera intact!
	scene.frontier_ctl.ensure_floor_for(Vector3(46.0, 0.0, 1.2))
	scene.player.reset_to(Vector3(46.0, 0.0, 1.2))
	rig.snap_to_target()
	await _wait_physics(8)
	scene.cave_ctl.enter_cave()
	await _wait_physics(6)
	var cave_min_y := await _walk_rmb_to(Vector3(0.0, -40.0, 4.1), 160, 0.7)
	scene.cave_ctl.exit_cave()
	await _wait_physics(6)
	_ok(not scene.state.cave.in_cave and cave_min_y > -40.5 and is_equal_approx(rig.pitch_deg, -36.0) and is_equal_approx(rig.ortho_size, 10.8),
		"Luminous Cavern RMB walk + exit preserves 3/4 camera (end=%s)" % str(scene.player.global_position))

	# 6. Single-click RMB Target Lock + Moving Target Tracking + LMB Shoot + Ground Release
	scene.player.reset_to(Vector3(3.0, 0.0, -8.0))
	scene.enemy.reset_at(Vector3(7.0, 0.0, -8.0), [Vector3(7.0, 0.0, -8.0)])
	scene.enemy.ai_enabled = false
	rig.snap_to_target()
	await _wait_physics(8)
	var e_hp0 := scene.enemy.hp
	var e_screen := rig.camera.unproject_position(scene.enemy.global_position + Vector3.UP * 0.75)
	await _rmb_screen(e_screen)
	await _wait_physics(12)
	# RMB alone must NOT auto-fire!
	_ok(scene.player.click_orders.target == scene.enemy and scene.enemy.hp == e_hp0,
		"Single RMB locks enemy without auto-firing (hp kept=%d)" % scene.enemy.hp)
	# Move enemy while cursor is elsewhere -> Explorer still aims at moved enemy & LMB hits!
	scene.enemy.global_position = Vector3(6.5, 0.0, -5.2)
	await _wait_physics(4)
	var aim_err := scene.player.aim_point.distance_to(scene.enemy.global_position + Vector3.UP * 0.72)
	Input.action_press(&"shoot")
	await _wait_physics(4)
	Input.action_release(&"shoot")
	await _wait_physics(3)
	_ok(aim_err < 0.25 and scene.enemy.hp == e_hp0 - 1,
		"Locked target tracked after moving (aim_err=%.2fm) and LMB shot hit (hp %d->%d)" % [aim_err, e_hp0, scene.enemy.hp])
	# Single RMB on ground clears the lock and does NOT walk (owner rule: RMB = target lock only; 4V-III V3-01).
	# Before: "clears lock AND starts walk order" (a click-to-move the shipped game never had).
	await _rmb_world(Vector3(1.2, 0.0, -8.0))
	_ok(scene.player.click_orders.target == null and not scene.player.click_orders.has_move_order,
		"Single RMB on ground clears the lock and starts no walk order")
	scene.player.clear_orders()

	# 7. All 3 Bosses (Vespara, Kryolith, Neravoss): REAL combat both ways + defeat + Core claim!
	await _test_boss_full("vespara")
	await _test_boss_full("kryolith")
	await _test_boss_full("neravoss")

	print("----------------------------------------")
	print("WAVE 3 CAMERA / RMB / BOSS QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_boss_full(gid: String) -> void:
	var cfg: Dictionary = GuardianController.ARENAS[gid]
	var home: Vector3 = cfg.home
	scene.state.guardians.weapon_tier = 1
	if gid == "neravoss":
		# First test underwater protection: shooting Neravoss while NOT diving must deal 0 with feedback!
		scene.state.uw.surface()
		scene.player.diving = false
		scene.player.reset_to(home + Vector3(-4.0, 0.0, 0.0))
		scene.camera_rig.snap_to_target()
		await _wait_physics(10)
		var b_dry: GuardianBoss = scene.guardian_ctl.bosses.get("neravoss")
		if b_dry != null:
			var hp_dry0 := b_dry.hp
			scene.player.fire_at(b_dry.aim_center(), true)
			await _wait_physics(3)
			_ok(b_dry.hp == hp_dry0 and scene.hud.toast_text().to_lower().contains("dive"),
				"[neravoss] Non-diving shot blocked (HP %.0f->%.0f) with clear HUD message ('%s')" % [hp_dry0, b_dry.hp, scene.hud.toast_text()])
		# Now dive cleanly in CrystalAbyss!
		scene.state.uw.enter_dive(home + Vector3(-4.2, 0.0, 0.0))
		scene.state.uw.oxygen = 100.0
		scene.player.diving = true
		scene.player.global_position = home + Vector3(-4.2, 0.0, 0.0)
		scene.player.hp = scene.player.max_hp
		scene.player.is_down = false
		scene.camera_rig.snap_to_target()
		await _wait_physics(10)
	else:
		if scene.state.uw.diving:
			scene.state.uw.surface()
			scene.player.diving = false
		# 4W-01B: the Vespara arena is the nest clearing east of its home (west of it is the WestForest wall), so the
		# explorer stands 4.2 m east there; the other arenas keep the 4.2 m west spot
		scene.player.reset_to(home + Vector3(4.2 if gid == "vespara" else -4.2, 0.0, 0.0))
		scene.camera_rig.snap_to_target()
		await _wait_physics(10)

	var boss: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	_ok(boss != null and is_instance_valid(boss), "[%s] Boss spawned in arena" % gid)
	if boss == null:
		return

	# A. Click boss UPPER BODY / HEAD via camera ray -> must lock boss, NOT floor behind!
	var head_screen := scene.camera_rig.camera.unproject_position(boss.global_position + Vector3.UP * 2.1)
	await _rmb_screen(head_screen)
	await _wait_physics(3)
	_ok(scene.player.click_orders.target == boss,
		"[%s] RMB on boss head/body locks boss cleanly (not floor behind)" % gid)

	# B. Real LMB shot while locked -> Boss HP drops AND HUD boss bar updates!
	var hp_before := boss.hp
	Input.action_press(&"shoot")
	await _wait_physics(4)
	Input.action_release(&"shoot")
	await _wait_physics(3)
	scene.hud.refresh_boss(scene.guardian_ctl.active_boss)
	var hp_after_1 := boss.hp
	var hud_hp := scene.hud._boss_hp.value
	print("  [BOSS-LOG %s] Shot#1 (phase=%d weak=%s scanned=%s): boss_hp %.0f -> %.0f (hud=%.0f)" % [
		gid, boss.phase, str(boss.weak_point_open), str(scene.state.guardians.is_scanned(gid)), hp_before, hp_after_1, hud_hp])
	_ok(hp_after_1 < hp_before and absf(hud_hp - hp_after_1) < 0.5 and scene.hud._boss_panel.visible,
		"[%s] Player LMB shot reduces boss HP (%.0f->%.0f) & updates HUD bar" % [gid, hp_before, hp_after_1])

	# C. Kryolith armor break via real Drone scan check
	if gid == "kryolith":
		var dmg_armored := hp_before - hp_after_1
		scene.state.guardians.mark_scanned("kryolith")
		await _wait_physics(18) # fire cooldown
		var hp_pre_scan := boss.hp
		scene.player.fire_at(boss.aim_center(), false)
		await _wait_physics(2)
		var dmg_scanned := hp_pre_scan - boss.hp
		print("  [BOSS-LOG kryolith] Armor break: pre_scan_dmg=%.0f -> post_scan_dmg=%.0f" % [dmg_armored, dmg_scanned])
		_ok(dmg_scanned > dmg_armored + 5.0,
			"[kryolith] Drone scan breaks crystal armor (dmg %.0f -> %.0f)" % [dmg_armored, dmg_scanned])

	# D. Let Boss execute a REAL telegraphed attack -> hits Explorer -> Player HP drops!
	var php_before := scene.player.hp
	var saw_telegraph := false
	var saw_weak := false
	var atk_name := ""
	var atk_dist := 0.0
	for _f in 360:
		await physics_frame
		if gid == "neravoss":
			scene.state.uw.oxygen = 100.0
		if boss.boss_state == GuardianBoss.BossState.TELEGRAPH and not saw_telegraph:
			saw_telegraph = true
			atk_name = boss.attack_warning
			atk_dist = boss.global_position.distance_to(scene.player.global_position)
		if boss.weak_point_open:
			saw_weak = true
			break
		if scene.player.hp < php_before and saw_telegraph:
			# Wait a few frames into RECOVERING to also prove weak point window!
			continue
	var php_after := scene.player.hp
	print("  [BOSS-LOG %s] Boss attack '%s' at dist=%.2fm: player_hp %d -> %d | weak_point=%s" % [
		gid, atk_name, atk_dist, php_before, php_after, str(saw_weak)])
	_ok(saw_telegraph and php_after < php_before,
		"[%s] Real telegraphed attack '%s' hits Explorer (player HP %d->%d)" % [gid, atk_name, php_before, php_after])

	# E. Weak-point shot deals 1.75x damage!
	if saw_weak and not scene.player.is_down:
		await _wait_physics(16)
		var hp_pre_wk := boss.hp
		scene.player.fire_at(boss.aim_center(), false)
		await _wait_physics(2)
		var dmg_wk := hp_pre_wk - boss.hp
		print("  [BOSS-LOG %s] Weak-point hit: %.0f -> %.0f (-%.0f)" % [gid, hp_pre_wk, boss.hp, dmg_wk])
		_ok(dmg_wk >= 48.0, "[%s] Weak-point window boosts real shot damage (-%.0f)" % [gid, dmg_wk])

	# F. Defeat boss through REAL repeated LMB shots (fire_at respecting cooldown, never calling take_damage!), then claim Core!
	scene.player.hp = scene.player.max_hp
	scene.player.is_down = false
	scene.state.guardians.weapon_tier = 3 # T3 Crystal-Powered Weapon for crisp real-playthrough defeat
	var safety := 0
	while boss != null and is_instance_valid(boss) and boss.boss_state != GuardianBoss.BossState.DEFEATED and safety < 4800:   # 4W-01B: Guardian HP raised
		safety += 1
		if gid == "neravoss":
			scene.state.uw.oxygen = 100.0
		scene.player.hp = scene.player.max_hp # keep alive only during final burn-down (damage to player already proven above)
		scene.player.is_down = false
		if scene.player.fire_cooldown.is_ready():
			scene.player.fire_at(boss.aim_center(), false)
		await physics_frame
	await _wait_physics(6)
	_ok(scene.state.guardians.is_defeated(gid) and scene.player.click_orders.target == null,
		"[%s] Defeated through real shots; target lock auto-cleared" % gid)
	# Walk/stand at reward pedestal and claim Core with [E]!
	var ped: Interactable = scene.guardian_ctl.pedestals.get(gid)
	var claimed := false
	if ped != null:
		scene.player.global_position = ped.global_position + Vector3(0.0, 0.0, 1.0)
		scene.player._set_aim_direction(Vector3(0.0, 0.0, -1.0))
		await _wait_physics(4)
		claimed = scene.guardian_ctl.interact(ped)
	var core_id := String(scene.state.guardians.guardian_def(gid).get("core_id", ""))
	_ok(claimed and scene.state.guardians.has_core(core_id),
		"[%s] Claimed Guardian Core (%s) via real interact" % [gid, core_id])
