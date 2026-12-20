extends "res://tests/qa/test_s14_survival_qa.gd"
## Play a fresh expedition through the scene. State and telegraphs are observed for steering and assertions.

const RELEASE_SAVE := "user://test_saves/s15_release.json"
const RESTART_TEST := "--verify-saved-expedition"
const EVIDENCE := "user://test_saves/s15_evidence"


func _run() -> void:
	if OS.get_cmdline_user_args().has(RESTART_TEST):
		await _verify_restart()
		return
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(RELEASE_SAVE).delete_save()
	game = (load(LANDING) as PackedScene).instantiate()
	game.save_path = RELEASE_SAVE
	game.survival_rules = "space"
	game.load_save_on_start = false
	root.add_child(game)
	current_scene = game
	await _frames(6)
	game.title_screen.open()
	await _frames(3)
	var title_new := game.title_screen.find_child("Btn_title_new_world", true, false) as Button
	var chose_new_game := title_new != null
	if chose_new_game:
		title_new.pressed.emit()
	await _frames(3)
	var overwrite := game.title_screen.find_child("Title_launch_warn", true, false) as Button
	if overwrite != null:
		overwrite.pressed.emit()
		await _frames(2)
	var title_launch := game.title_screen.find_child("Title_launch", true, false) as Button
	var launched := title_launch != null
	if launched:
		title_launch.pressed.emit()
	print("NEW WORLD menu=%s launch=%s screen=%s status=%s" % [chose_new_game, launched, game.title_screen.screen, game.saver.last_error])
	player = game.player
	player.use_sim_input = true
	player.use_sim_aim = true
	await _frames(8)
	await _evidence("landing")
	if not chose_new_game or not launched or not await _standard_loop() or not await _expedition():
		_check(false, "complete native Standard expedition from the New World menu")
	game.queue_free()
	await process_frame
	await process_frame
	if failed == 0:
		var output: Array = []
		var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"-s", "res://tests/qa/test_s15_release.gd", "--", RESTART_TEST]
		var result := OS.execute(OS.get_executable_path(), args, output, true)
		print("RESTART ", str(output).strip_edges())
		_check(result == 0 and str(output).contains("EXPEDITION_RESTART_OK"), "fresh process loads the completed expedition")
	SaveService.new(RELEASE_SAVE).delete_save()
	print("PASSED %d FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _verify_restart() -> void:
	game = (load(LANDING) as PackedScene).instantiate()
	game.save_path = RELEASE_SAVE
	game.load_save_on_start = true
	root.add_child(game)
	current_scene = game
	await _frames(16)
	var h := game.state.habitat
	var ok := game.load_status == SaveService.Status.OK and h.enabled and h.expedition_complete \
		and h.installed.size() == 3 and not game.finale.active
	game.queue_free()
	await process_frame
	await process_frame
	if ok:
		print("EXPEDITION_RESTART_OK")
	quit(0 if ok else 1)


func _evidence(stage: String) -> void:
	var perf: Dictionary = game.debug_state().performance_s15
	print("METRIC %s oxygen=%.1f charge=%.1f hp=%d nodes=%d objects=%d orphans=%d" % [
		stage, game.state.uw.oxygen, game.state.flashlight_charge, player.hp, perf.nodes, perf.objects, perf.orphans])
	if not OS.get_cmdline_user_args().has("--capture-release") or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(EVIDENCE)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [EVIDENCE, stage])


func _route(points: Array) -> bool:
	for p in points:
		player.sim_aim_point = p
		if not await _walk(p, 0.35, 650) or player.is_down:
			print("ROUTE FAIL destination=%s HP=%d O2=%.1f damage_source=%s deaths=%d" % [
				p, player.hp, game.state.uw.oxygen, player.last_hit_from, game.state.deaths])
			return false
	return not player.is_down


func _button(node: Node, id: String) -> bool:
	var button := node.find_child(id, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree():
		print("BUTTON unavailable %s tab=%s console=%s player=%s" % [
			id, game.phase4j_ui.active_tab, game.habitat_ctl.console_in_use(), player.global_position])
		return false
	button.pressed.emit()
	await _frames(5)
	return true


func _fight(gid: String) -> bool:
	var boss: GuardianBoss = game.guardian_ctl.bosses.get(gid)
	if not is_instance_valid(boss):
		return false
	await _evidence(gid + "-entry")
	var watched := false
	var recovery := false
	var measured_pause := false
	var last_seq := -1
	var escape: Variant = null
	var dash_at := -1
	var taken := 0
	for i in 4300:
		if game.state.guardians.is_defeated(gid) or not is_instance_valid(boss) or player.is_down:
			break
		var pos := player.global_position
		var p := Vector2(pos.x, pos.z)
		var body := boss.global_position
		var dist := Vector2(body.x, body.z).distance_to(p)
		var move := Vector2.ZERO
		var shapes: Array = []
		for zone in boss.danger_zones():
			shapes.append(zone.shape)
		if boss.boss_state == GuardianBoss.BossState.TELEGRAPH:
			watched = watched or not shapes.is_empty()
			if not measured_pause and not shapes.is_empty():
				var tick := boss._state_t
				var hp := player.hp
				await _press(&"toggle_inventory")
				await _frames(60)
				measured_pause = is_equal_approx(tick, boss._state_t) and hp == player.hp
				await _press(&"star_map_close")
			if last_seq != boss.attack_seq:
				last_seq = boss.attack_seq
				escape = null
			if escape == null and GuardianAttacks4W.inside_any(shapes, p):
				escape = GuardianAttacks4W.escape_point(shapes, p, boss.arena_rect.grow(-0.25),
					6.0, Vector2.ZERO, boss.arena_grid)
		elif boss.boss_state != GuardianBoss.BossState.ATTACKING:
			escape = null
		if escape != null and p.distance_to(escape) > 0.22:
			move = (escape - p).normalized()
			if not player.diving and dash_at != boss.attack_seq and p.distance_to(escape) > 1.8 \
					and boss.boss_state == GuardianBoss.BossState.TELEGRAPH:
				player.request_dash()
				dash_at = boss.attack_seq
		elif dist > 4.4 or not boss.arena_rect.grow(-0.35).has_point(p):
			move = (boss.arena_rect.get_center() - p).normalized()
		player.sim_move = move
		player.sim_aim_point = boss.aim_center()
		recovery = recovery or boss.weak_point_open
		player.sim_shoot = i > 105 and (boss.weak_point_open or boss.attack_seq > 1)
		taken = boss.hits_taken
		if i % 600 == 0:
			print("FIGHT %s player=%s O2=%.1f HP=%d boss=%.1f state=%s hits=%d" % [
				gid, pos, game.state.uw.oxygen, player.hp, boss.hp, boss.state_name(), taken])
		await physics_frame
	player.sim_move = Vector2.ZERO
	player.sim_shoot = false
	await _frames(6)
	_check(watched and recovery and measured_pause and taken > 0 and game.state.guardians.is_defeated(gid),
		"%s actual telegraphs, pause, recovery, shots and defeat" % gid)
	if not game.state.guardians.is_defeated(gid):
		return false
	await _evidence(gid + "-defeated")
	var part: String = ExpeditionS15.ENCOUNTERS[gid].part
	_check(game.state.locker.count(part) == 0, "%s available before claim" % part)
	_check(game.save_game("s15_before_claim") and game.load_game() == SaveService.Status.OK, "%s reload before claim" % gid)
	await _frames(12)
	var pedestal: Interactable = game.guardian_ctl.pedestals.get(gid)
	if pedestal == null or not await _use(pedestal):
		return false
	await _press(&"interact")
	_check(game.state.locker.count(part) == 1, "%s actual one-time claim" % part)
	_check(game.save_game("s15_after_claim") and game.load_game() == SaveService.Status.OK
		and game.state.locker.count(part) == 1, "%s reload after claim" % gid)
	await _frames(10)
	_check(not game.guardian_ctl.pedestals.has(gid), "%s consumed pedestal does not respawn" % gid)
	return true


func _expedition() -> bool:
	var center := HomeControllerS11.CENTER
	if game.state.habitat.life_support():
		if not await _use(game.habitat_ctl.points[HabitatControllerS14.CHARGER]):
			return false
		await _frames(315)
		_check(game.state.flashlight_charge >= 38.0, "suit charged before the Guardian sortie")
	var outside := center + (HomeControllerS11.DOOR_TOWARD - center).normalized() * 2.0
	if not await _route([center, outside, Vector3(14.7, 0, 8.15), Vector3(10, 0, 8.0),
			Vector3(9.5, 0, 8.5), Vector3(7.5, 0, 8.5), Vector3(7.5, 0, 6.5),
			Vector3(8.0, 0, 6.0), Vector3(13, 0, 6.0), Vector3(13.5, 0, 5.5),
			Vector3(16.5, 0, 5.0), Vector3(17.5, 0, 4.0)]):
		return false
	await _press(&"flashlight")
	if not await _route([Vector3(17.5, 0, -6.0), Vector3(16.5, 0, -7.0), Vector3(7, 0, -7)]):
		return false
	if game.state.flashlight_on:
		await _press(&"flashlight")
	if not await _route([Vector3(-4.5, 0, -7.0), Vector3(-5.0, 0, -6.5), Vector3(-9.5, 0, -7.0)]):
		return false
	var spore: GuardianBoss = game.guardian_ctl.bosses.get("vespara")
	if not is_instance_valid(spore):
		return false
	await _frames(100)
	var seen := spore.is_engaged()
	if not await _route([Vector3(-5.5, 0, -6.5)]):
		return false
	await _frames(135)
	_check(seen and not spore.is_engaged() and spore.danger_zones().is_empty()
		and is_equal_approx(spore.hp, spore.max_hp), "retreat clears the live hazards and resets an undefeated Guardian")
	if not await _route([Vector3(-9.5, 0, -7.0)]) or not await _fight("vespara"):
		return false
	if not await _route([Vector3(-6.5, 0, -6.7), Vector3(6.0, 0, -6.6), Vector3(7.0, 0, -7.0)]):
		return false
	await _press(&"flashlight")
	if not await _route([Vector3(16.5, 0, -7.0), Vector3(17.5, 0, -6.0), Vector3(17.5, 0, 4.0)]):
		return false
	if game.state.flashlight_on:
		await _press(&"flashlight")
	if not await _route([Vector3(22.0, 0, 4.5), Vector3(30.0, 0, 4.0), Vector3(30.5, 0, 3.5),
			Vector3(33, 0, 3.5), Vector3(33.5, 0, 3.0), Vector3(33.5, 0, -18.0), Vector3(33, 0, -20.5),
			Vector3(34.0, 0, -21.0), Vector3(36, 0, -21), Vector3(36.5, 0, -21.5),
			Vector3(40.5, 0, -21.5), Vector3(41, 0, -20.5), Vector3(42, 0, -20.5), Vector3(43, 0, -19.5),
			Vector3(51.8, 0, -19.5), Vector3(51.8, 0, -15.1)]):
		return false
	if not await _fight("kryolith"):
		return false
	var stalker := game.find_child("CrystalGuardian", true, false) as WildlifeBody
	_check(stalker != null and not stalker.combat_hostile,
		"the original highland stalker stays non-hostile after the Standard Guardian claim")
	if not await _route([Vector3(51.8, 0, -15.1), Vector3(51.8, 0, -19.3), Vector3(52.0, 0, -22.7)]):
		return false
	await _press(&"dive")
	_check(game.state.uw.diving, "dive through the Alien Sea pool")
	await _frames(470)
	_check(game.state.uw.oxygen >= 97 and player.hp >= 4, "reef recovery vent replenishes the suit outside the fight")
	if not game.state.uw.diving or not await _route([Vector3(52, 0, -39.2)]):
		return false
	if not await _fight("neravoss"):
		return false
	await _press(&"dive")
	if game.state.uw.diving or not await _route([Vector3(43, 0, -23), Vector3(42.5, 0, -22.5),
			Vector3(41.5, 0, -22.5), Vector3(40.5, 0, -21.5), Vector3(36.5, 0, -21.5),
			Vector3(36, 0, -21), Vector3(33.5, 0, -21), Vector3(33, 0, -20.5),
			Vector3(33, 0, -8.5), Vector3(33.5, 0, -8.0), Vector3(33.5, 0, 3.5), Vector3(30, 0, 4),
			Vector3(22, 0, 4.5), Vector3(17.5, 0, 4), Vector3(16.5, 0, 5), Vector3(13.5, 0, 5.5),
			Vector3(8, 0, 6), Vector3(7.5, 0, 6.5), Vector3(7.5, 0, 8.5), Vector3(9.5, 0, 8.5),
			Vector3(10, 0, 8.0), Vector3(14.7, 0, 8.15), outside, center]):
		return false
	await _evidence("habitat-return")
	var console: Interactable = game.habitat_ctl.points[HabitatControllerS14.CONSOLE]
	for part in HabitatStateS14.PARTS:
		if not await _use(console):
			return false
		if not await _button(game.phase4j_ui, "Act_install_" + part):
			return false
		_check(game.state.habitat.installed.has(part) and game.state.locker.count(part) == 0,
			"%s installed from the locker through the console" % part)
		_check(game.space_art.core_bays[part].get_meta("filled"), "%s visible in the matching bay" % part)
		var expected := game.state.habitat.installed.size()
		_check((game.phase4j_ui.find_child("Act_launch_checks", true, false) != null) == (expected == 3),
			"launch readiness matches %d/3 installations" % expected)
		_check(game.save_game("s15_install") and game.load_game() == SaveService.Status.OK
			and game.state.habitat.installed.size() == expected, "installation %d/3 persists" % expected)
		await _frames(8)
	if not await _use(console) or not await _button(game.phase4j_ui, "Act_launch_checks"):
		return false
	_check(not game.finale.active and not game.state.habitat.expedition_complete, "launch checks require a second action")
	if not await _button(game.phase4j_ui, "Act_confirm_launch"):
		return false
	await _evidence("finale-start")
	_check(game.finale.active and not game.finale.ending, "explicit launch starts the engine cinematic")
	_check(not game.menu_ui.visible and not game.hud.get_node("Root").visible,
		"launch hides the menu button, quickbar and suit HUD")
	for frame in 1800:
		if game.finale.ending:
			break
		await process_frame
	_check(game.finale.ending and game.finale.persisted and game.finale.elapsed >= FinaleS15.LENGTH,
		"timed finale completes and saves expedition")
	await _evidence("ending")
	if not game.finale.ending or not await _button(game.finale, "ContinueWorld"):
		return false
	_check(not game.finale.active and game.home_ctl.player_inside and game.menu_ui.visible,
		"Continue World restores the play camera, controls and safe checkpoint")
	_check(game.load_game() == SaveService.Status.OK and game.state.habitat.expedition_complete
		and not game.finale.active, "completed SaveV3 reload does not replay launch")
	return true
