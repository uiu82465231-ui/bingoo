extends RefCounted
## Phase 4W-05A unit & lightweight contract tests:
##   1. Pause & modal ownership isolation (no competing manager, no cross-release clobbering)
##   2. SaveV3 contains no runtime UI pause state; invalid save rejection & partial/increased Max HP preserved
##   3. Beacon post-damage combat hold uses game time (does not expire during pause)

const SAVE_PATH := "user://test_saves/core_integrity_4w05a_unit.json"
var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	await _test_pause_ownership_unit()
	_test_save_contains_no_pause_state()
	_test_invalid_save_rejection()
	_test_beacon_combat_hold_game_time()
	SaveService.new(SAVE_PATH).delete_save()


func _test_pause_ownership_unit() -> void:
	# Exercise ForestLanding's pause/modal dictionaries and focus_lost setter cleanly on a real scene instance.
	var sc: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	sc.save_path = SAVE_PATH
	sc.load_save_on_start = false
	sc.autosave = false
	sc.enemy_ai_enabled = false
	t.root.add_child(sc)
	await t.physics_frames(3)

	t.check(not sc.explicit_pause() and not sc.get_tree().paused, "4W-05A: fresh scene starts unpaused")
	t.check(sc.pause_owners().is_empty() and sc.modal_owners().is_empty(), "4W-05A: zero pause/modal owners at boot")

	# Esc + FocusOut -> FocusIn must remain paused
	sc.menu_ui.open("main")
	t.check(sc.has_pause_owner(&"esc_menu") and sc.get_tree().paused and sc.player.movement_locked, "4W-05A: Esc acquires pause owner and pauses SceneTree")
	sc._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(sc.has_pause_owner(&"esc_menu") and sc.has_pause_owner(&"focus_lost"), "4W-05A: FocusOut adds &" + "focus_lost" + " alongside &" + "esc_menu")
	sc._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.check(sc.has_pause_owner(&"esc_menu") and not sc.has_pause_owner(&"focus_lost") and sc.get_tree().paused and sc.player.movement_locked,
		"4W-05A: FocusIn releases only focus_lost; Esc keeps SceneTree paused and movement locked")
	sc.menu_ui.close()
	t.check(sc.pause_owners().is_empty() and not sc.get_tree().paused and not sc.player.movement_locked,
		"4W-05A: closing Esc releases final pause owner and resumes cleanly")

	# Star Map + Esc -> close Esc must remain paused for Star Map
	sc.phase2b.open_map()
	sc.menu_ui.open("main")
	t.check(sc.has_pause_owner(&"star_map") and sc.has_pause_owner(&"esc_menu"), "4W-05A: Star Map and Esc hold distinct pause tokens")
	sc.menu_ui.close()
	t.check(sc.phase2b.map_open and sc.has_pause_owner(&"star_map") and sc.get_tree().paused and sc.player.movement_locked,
		"4W-05A: closing Esc does not release Star Map pause or unlock movement")
	sc.phase2b.close_map()
	t.check(sc.pause_owners().is_empty() and not sc.get_tree().paused and not sc.player.movement_locked,
		"4W-05A: closing Star Map clears remaining pause token")

	# Nested non-pausing modals: Inventory + Beacon -> close Beacon must keep ui_modal_open
	sc.phase4j_ui.open_panel("inventory")
	sc.beacon_ctl.panel.open("dummy_b")
	t.check(not sc.get_tree().paused and sc.has_modal_owner(&"phase4j_ui") and sc.has_modal_owner(&"beacon_panel"),
		"4W-05A: ordinary modals hold modal tokens without pausing SceneTree")
	sc.beacon_ctl.panel.close()
	t.check(sc.phase4j_ui.is_open() and sc.player.ui_modal_open and sc.has_modal_owner(&"phase4j_ui"),
		"4W-05A: closing Beacon panel does not clear Inventory modal ownership")
	sc.phase4j_ui.close()
	t.check(sc.modal_owners().is_empty() and not sc.player.ui_modal_open,
		"4W-05A: closing Inventory clears modal ownership")

	# Teardown while paused must never leave SceneTree stuck paused
	sc.menu_ui.open("main")
	t.check(sc.get_tree().paused, "4W-05A: paused before teardown")
	sc.queue_free()
	await t.physics_frames(2)
	t.check(not t.paused, "4W-05A: freeing paused ForestLanding resets SceneTree.paused = false")


func _test_save_contains_no_pause_state() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	gs.guardian4r.crafted_tech["titan_guard_armor"] = true
	gs.guardian4r.select_guardian_equipment("titan_guard_armor")
	gs.sync_max_hp()
	gs.hp = 4
	var svc := SaveService.new(SAVE_PATH)
	svc.delete_save()
	t.check(svc.save(gs), "4W-05A: SaveV3 writes cleanly")
	var raw := FileAccess.get_file_as_string(SAVE_PATH)
	t.check(not raw.contains("pause_owners") and not raw.contains("explicit_pause") and not raw.contains("focus_lost"),
		"4W-05A: SaveV3 persists zero runtime UI pause state")
	var gs2 := GameState1B.new(db)
	t.check(svc.load_into(gs2) == SaveService.Status.OK, "4W-05A: SaveV3 reloads cleanly")
	t.check(gs2.hp == 4 and gs2.effective_max_hp() == 10, "4W-05A: partial HP (4) and increased Max HP (10) preserved across save/load")


func _test_invalid_save_rejection() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	gs.hp = 3
	var svc := SaveService.new(SAVE_PATH)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 3, \"hp\": 0}")
	f.close()
	var st := svc.load_into(gs)
	t.check(st != SaveService.Status.OK and gs.hp == 3, "4W-05A: invalid save rejected without modifying live HP (%d)" % gs.hp)


func _test_beacon_combat_hold_game_time() -> void:
	var ctl := BeaconController4U.new()
	ctl._hurt_at_ms = Time.get_ticks_msec()
	t.check(ctl._hurt_left_ms == float(BeaconController4U.COMBAT_HOLD_MS), "4W-05A: _hurt_at_ms setter arms game-time combat hold")
	# Zero ticks -> does not decay regardless of wall clock
	ctl.tick(0.0)
	t.check(ctl._hurt_left_ms == float(BeaconController4U.COMBAT_HOLD_MS), "4W-05A: combat hold does not decay without simulated delta")
	ctl.tick(3.0)
	t.near(ctl._hurt_left_ms, 3000.0, 0.01, "4W-05A: 3s simulated delta reduces combat hold to 3000 ms")
	ctl.tick(3.1)
	t.check(ctl._hurt_left_ms == 0.0, "4W-05A: combat hold clears after 6s game time")
	ctl._hurt_at_ms = -100000
	t.check(ctl._hurt_left_ms == 0.0, "4W-05A: negative _hurt_at_ms fixture clears combat hold")
	ctl.free()
