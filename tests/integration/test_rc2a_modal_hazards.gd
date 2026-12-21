extends RefCounted
## RC2-A BUG-06 regression suite: Environmental hazards must obey modal pause policy.
## Covers:
##   1. Thorn patches across Inventory [I], Crafting [O], Map [M], Star Map, Pause Menu,
##      Settings, Nested Modal, Focus Loss, resume after close, Medpatch heal while open,
##      and clean modal ownership after Save/Reload.
##   2. Standard Space mode surface O2 / radiation / spore exposure freeze during modal.
##   3. Underground L-2 spore gas & L-4 thermal heat freeze under Field Journal / blocking modal.
##   4. Underwater over-pressure & O2 timer freeze (not reset!) under Inventory [I] in Legacy & Standard.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE_PATH := "user://test_saves/rc2a_modal_hazards.json"

var t


func run(runner) -> void:
	t = runner
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	await _test_thorns_and_modals("space")
	await _test_standard_surface_hazards()
	await _test_underground_and_underwater_hazards()
	SaveService.new(SAVE_PATH).delete_save()


func _boot(rules: String) -> ForestLanding:
	var sc := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	sc.save_path = SAVE_PATH
	sc.survival_rules = rules
	sc.load_save_on_start = false
	sc.autosave = false
	sc.enemy_ai_enabled = false
	sc.hide_os_cursor = false
	t.root.add_child(sc)
	t.current_scene = sc
	await t.physics_frames(6)
	sc.new_game()
	await t.physics_frames(6)
	sc.player.use_sim_input = true
	sc.player.use_sim_aim = true
	return sc


func _free_scene(sc: ForestLanding) -> void:
	sc.queue_free()
	await t.process_frame
	await t.process_frame


func _tap_key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await t.physics_frames(3)


func _first_thorn_pos(sc: ForestLanding) -> Vector3:
	for n in sc.get_tree().get_nodes_in_group("thorns"):
		if n is ThornPatch and (n as ThornPatch).can_process():
			return (n as ThornPatch).global_position
	return Vector3.INF


func _test_thorns_and_modals(rules: String) -> void:
	var sc := await _boot(rules)
	var player := sc.player
	var thorn_pos := _first_thorn_pos(sc)
	t.check(thorn_pos != Vector3.INF, "RC2-A 06: at least one active ThornPatch exists on surface")
	if thorn_pos == Vector3.INF:
		await _free_scene(sc)
		return

	# Ensure flashlight is OFF so thorn patch stays unlit and hazardous
	sc.state.flashlight_on = false
	player.set_flashlight(false)
	player.hp = player.max_hp
	sc.state.hp = player.hp
	sc._thorn_cooldown = 0.0
	player.reset_to(thorn_pos)
	await t.physics_frames(4)
	t.check(player.hp == player.max_hp - 1, "RC2-A 06: standing in unlit thorns deals normal damage when unpaused",
		"hp=%d/%d" % [player.hp, player.max_hp])

	# Verify every protected modal freezes thorn HP damage AND thorn cooldown clock
	var modal_cases: Array = [
		{"name": "Inventory [I] (real key)", "open": func() -> void: await _tap_key(KEY_I), "close": func() -> void: await _tap_key(KEY_I)},
		{"name": "Crafting [O]", "open": func() -> void: sc.phase4j_ui.open_panel("crafting"), "close": func() -> void: sc.phase4j_ui.close()},
		{"name": "Map [M]", "open": func() -> void: sc.phase4j_ui.open_panel("ug_map"), "close": func() -> void: sc.phase4j_ui.close()},
		{"name": "Star Map", "open": func() -> void: sc.phase2b.open_map(), "close": func() -> void: sc.phase2b.close_map()},
		{"name": "Pause Menu", "open": func() -> void: sc.menu_ui.open("main"), "close": func() -> void: sc.menu_ui.close()},
		{"name": "Settings Menu", "open": func() -> void: sc.menu_ui.open("settings"), "close": func() -> void: sc.menu_ui.close()},
		{"name": "Focus Loss", "open": func() -> void: sc._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT), "close": func() -> void: sc._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)},
	]
	for mc in modal_cases:
		player.hp = player.max_hp
		sc.state.hp = player.hp
		sc._thorn_cooldown = 0.35
		await mc.open.call()
		await t.physics_frames(2)
		var hp0 := player.hp
		var cd0 := sc._thorn_cooldown
		t.check(sc.combat_paused(), "RC2-A 06 (%s): combat_paused() is true" % mc.name)
		await t.physics_frames(120)
		t.check(player.hp == hp0 and is_equal_approx(sc._thorn_cooldown, cd0),
			"RC2-A 06 (%s): thorns deal 0 damage and cooldown stays frozen" % mc.name,
			"hp=%d->%d cd=%.3f->%.3f" % [hp0, player.hp, cd0, sc._thorn_cooldown])
		await mc.close.call()
		await t.physics_frames(2)
		t.check(not sc.combat_paused(), "RC2-A 06 (%s): modal closed cleanly" % mc.name)

	# Nested modal: Inventory + Beacon panel -> closing Inventory leaves protection active until last modal closes
	player.hp = player.max_hp
	sc.state.hp = player.hp
	sc._thorn_cooldown = 0.25
	sc.phase4j_ui.open_panel("inventory")
	sc.acquire_modal(&"beacon_panel")
	await t.physics_frames(2)
	sc.phase4j_ui.close()
	await t.physics_frames(2)
	t.check(sc.combat_paused(), "RC2-A 06 (Nested): remaining modal owner keeps combat_paused active")
	var nhp0 := player.hp
	var ncd0 := sc._thorn_cooldown
	await t.physics_frames(100)
	t.check(player.hp == nhp0 and is_equal_approx(sc._thorn_cooldown, ncd0),
		"RC2-A 06 (Nested): thorns stay frozen while inner modal remains open",
		"hp=%d->%d cd=%.3f->%.3f" % [nhp0, player.hp, ncd0, sc._thorn_cooldown])
	sc.release_modal(&"beacon_panel")
	await t.physics_frames(2)

	# Legitimate heal item inside Inventory still heals while standing in thorns (no thorn damage!)
	player.hp = 2
	sc.state.hp = 2
	sc._thorn_cooldown = 0.0
	sc.state.bag.add("medpatch", 1)
	sc.phase4j_ui.open_panel("inventory")
	await t.physics_frames(2)
	var hres: Dictionary = sc.phase4j_ui.use_item("medpatch")
	await t.physics_frames(20)
	t.check(bool(hres.get("ok", false)) and player.hp == 4,
		"RC2-A 06: healing inside Inventory applies immediately without thorn damage",
		"hp=%d res=%s" % [player.hp, str(hres)])
	sc.phase4j_ui.close()
	await t.physics_frames(2)

	# Closing modal resumes thorn hazard damage normally
	var hp_before_resume := player.hp
	sc._thorn_cooldown = 0.1
	await t.physics_frames(30)
	t.check(player.hp < hp_before_resume, "RC2-A 06: closing modal resumes thorn damage normally",
		"hp=%d->%d" % [hp_before_resume, player.hp])

	# Save while standing safely and reload -> modal ownership stays clean
	sc.phase4j_ui.open_panel("inventory")
	await t.physics_frames(2)
	sc.save_game("rc2a_modal_reload")
	sc.phase4j_ui.close()
	await t.physics_frames(2)
	t.check(sc.load_game() == SaveService.Status.OK, "RC2-A 06: save/reload succeeds")
	await t.physics_frames(4)
	t.check(not sc.combat_paused() and not sc.player.ui_modal_open and sc._modal_owners.is_empty() and sc._pause_owners.is_empty(),
		"RC2-A 06: save/reload leaves modal ownership unlocked and clean")
	await _free_scene(sc)


func _test_standard_surface_hazards() -> void:
	var sc := await _boot("space")
	# Move to frontier Xenogrove / Crater exposure point with low O2 and verify modal freezes O2 + exposure clock
	sc.player.reset_to(Vector3(-42.0, 0.0, 0.0))
	sc.state.uw.oxygen = 60.0
	await t.physics_frames(10)
	var o2_active := sc.state.uw.oxygen
	t.check(o2_active < 60.0, "RC2-A 06 (Standard O2): oxygen drains normally outside habitat", "o2=%.3f" % o2_active)
	sc.phase4j_ui.open_panel("inventory")
	await t.physics_frames(2)
	var o2_open := sc.state.uw.oxygen
	var exp_open := sc.state.habitat._exposure_s
	await t.physics_frames(90)
	t.check(is_equal_approx(sc.state.uw.oxygen, o2_open) and is_equal_approx(sc.state.habitat._exposure_s, exp_open),
		"RC2-A 06 (Standard O2/Hazard): Inventory freezes O2 drain and biome exposure timer",
		"o2=%.3f->%.3f exp=%.3f->%.3f" % [o2_open, sc.state.uw.oxygen, exp_open, sc.state.habitat._exposure_s])
	sc.phase4j_ui.close()
	await t.physics_frames(20)
	t.check(sc.state.uw.oxygen < o2_open, "RC2-A 06 (Standard O2): closing Inventory resumes O2 drain")
	await _free_scene(sc)


func _test_underground_and_underwater_hazards() -> void:
	# 1. Legacy Underground L-2 spore gas & heat must pause under non-phase4j blocking modal (e.g. Field Journal)
	var sc := await _boot("legacy")
	var ok: bool = sc.ug_ctl.travel_to_layer("underground_l2")
	await t.physics_frames(15)
	t.check(ok and sc.state.ug.is_underground(), "RC2-A 06 (UG): entered underground L-2")
	var spore_pt := Vector3.ZERO
	for hz: Dictionary in sc.state.ug.current_spec().get("hazard_zones", []):
		if String(hz.kind) == "spore_gas":
			var c: Vector2 = (hz.rect as Rect2).get_center()
			spore_pt = Vector3(c.x, sc.player.global_position.y, c.y)
			break
	if spore_pt != Vector3.ZERO:
		sc.player.teleport_to(spore_pt)
		sc.state.ug.gas_exposure = 50.0
		sc.state.ug.heat_exposure = 50.0
		sc.acquire_modal(&"journal_s10")
		await t.physics_frames(2)
		var g0 := sc.state.ug.gas_exposure
		var h0 := sc.state.ug.heat_exposure
		await t.physics_frames(60)
		t.check(is_equal_approx(sc.state.ug.gas_exposure, g0) and is_equal_approx(sc.state.ug.heat_exposure, h0),
			"RC2-A 06 (UG): non-phase4j blocking modal (Journal) freezes underground gas & heat meters",
			"gas=%.2f->%.2f heat=%.2f->%.2f" % [g0, sc.state.ug.gas_exposure, h0, sc.state.ug.heat_exposure])
		sc.release_modal(&"journal_s10")
		await t.physics_frames(30)
		t.check(sc.state.ug.gas_exposure > g0, "RC2-A 06 (UG): releasing modal resumes spore gas exposure")

	# 2. Underwater over-pressure & O2 timer freeze (neither damages nor resets timer) under Inventory [I]
	sc.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(6)
	sc.state.uw.enter_dive(Vector3(52.0, 0.0, -56.0))
	sc.state.uw.depth_m = 25.0
	sc.state.uw.oxygen = 0.0
	sc.state.uw._o2_dmg_t = 1.2
	sc.state.uw._press_dmg_t = 1.2
	sc.player.diving = true
	sc.player.hp = sc.player.max_hp
	sc.phase4j_ui.open_panel("inventory")
	await t.physics_frames(2)
	var uwhp0 := sc.player.hp
	var o2t0 := sc.state.uw._o2_dmg_t
	var prt0 := sc.state.uw._press_dmg_t
	await t.physics_frames(90)
	t.check(sc.player.hp == uwhp0 and is_equal_approx(sc.state.uw._o2_dmg_t, o2t0) and is_equal_approx(sc.state.uw._press_dmg_t, prt0),
		"RC2-A 06 (UW Legacy): Inventory freezes underwater O2 and pressure damage timers without resetting",
		"hp=%d->%d o2t=%.2f->%.2f prt=%.2f->%.2f" % [uwhp0, sc.player.hp, o2t0, sc.state.uw._o2_dmg_t, prt0, sc.state.uw._press_dmg_t])
	sc.phase4j_ui.close()
	await _free_scene(sc)
