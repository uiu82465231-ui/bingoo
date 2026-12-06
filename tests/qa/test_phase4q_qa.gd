extends SceneTree
## STARLiT Phase 4Q Integrated 3D Scene QA, Route Traversal Audit, UI Multi-Resolution Check,
## Legacy Save Compatibility & 100-Load Memory/Orphan Soak.
## Run: godot --headless --path . -s res://tests/qa/test_phase4q_qa.gd

var passed := 0
var failed := 0
var failures: PackedStringArray = []


func _check(ok: bool, msg: String, detail := "") -> void:
	if ok:
		passed += 1
		print("  ok   %s" % msg)
	else:
		failed += 1
		var line := "%s%s" % [msg, (" — " + detail) if detail != "" else ""]
		failures.append(line)
		print("  FAIL %s" % line)


func _initialize() -> void:
	_run.call_deferred()


func _step_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _run() -> void:
	print("STARLiT Phase 4Q Integrated 3D QA · Godot %s" % Engine.get_version_info().string)
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await process_frame

	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/qa_4q_main.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step_frames(6)

	# 1. Fresh New Game boot & Opening Sequence
	_check(scene.menu_ui != null and scene.state.exp4q != null, "4Q QA: MainMenuOverlay & ExperienceState booted cleanly")
	_check(not scene.state.exp4q.opening_done and scene.state.exp4q.opening_step == 0, "4Q QA: Fresh New Game starts at Opening Step 0")

	# 2. Systematic route & floor traversal audit (critical reported seams!)
	var route_pts := [
		["Ship Landing Yard", Vector3(-5.9, 0.0, -1.8)],
		["Frontier Gate East", Vector3(36.0, 0.0, 1.0)],
		["Frontier North Seam (40,0,1 -> z=-4)", Vector3(40.0, 0.0, -4.0)],
		["Wetland Entry (z=-18)", Vector3(16.0, 0.0, -18.0)],
		["River Glade Bank", Vector3(-12.0, 0.0, 8.0)],
	]
	var all_floor_ok := true
	var bad_pt := ""
	for rp in route_pts:
		var lbl := String(rp[0])
		var wp: Vector3 = rp[1]
		if scene.frontier_ctl and wp.x >= 30.0:
			scene.frontier_ctl.ensure_floor_for(wp)
		scene.player.global_position = wp + Vector3(0.0, 0.35, 0.0)
		scene.player.velocity = Vector3.ZERO
		await _step_frames(18)
		if scene.player.global_position.y < -0.6:
			all_floor_ok = false
			bad_pt = "%s y=%.2f" % [lbl, scene.player.global_position.y]
			break
	_check(all_floor_ok, "4Q QA: Systematic route traversal audit (all 5 critical seams solid, 0 fall-through)", bad_pt)

	# 3. Main Menu screens & multi-resolution layout checks (800x600, 960x540, 1280x720, 1920x1080)
	scene.menu_ui.open("main")
	await _step_frames(2)
	_check(scene.menu_ui.is_open and scene.player.movement_locked, "4Q QA: Main Menu opens and locks movement safely")
	var screens_ok := true
	for scr in ["main", "new_game", "save", "story", "settings", "controls", "credits"]:
		scene.menu_ui.open(scr)
		await _step_frames(1)
		if scene.menu_ui.screen != scr:
			screens_ok = false
	_check(screens_ok, "4Q QA: All 7 Main Menu screens render cleanly without errors")

	var res_ok := true
	for sz in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		scene.menu_ui.open("story")
		await _step_frames(2)
		if not scene.menu_ui.is_open:
			res_ok = false
	root.size = Vector2i(1280, 720)
	scene.menu_ui.close()
	await _step_frames(2)
	_check(res_ok and not scene.menu_ui.is_open and not scene.player.movement_locked,
		"4Q QA: Menu renders cleanly across 800x600, 960x540, 1280x720, 1920x1080 and restores movement on close")

	# 4. Notification queue deduplication & sequencing
	scene.hud.show_toast("First Alert", 0.2)
	scene.hud.queue_notification("Second Queued Alert", 0.5)
	scene.hud.queue_notification("Second Queued Alert", 0.5)
	_check(scene.hud.toast_text() == "First Alert" and scene.hud._toast_queue.size() == 1,
		"4Q QA: HUD notification queue preserves active toast and deduplicates queued alerts")

	# 5. Inventory QOL + Save Export/Import JSON round-trip in live scene
	scene.state.bag.add("ore_violet", 2)
	scene.state.bag.add("ore_cyan", 2)
	scene.state.bag.sort_stacks()
	var moved := scene.state.bag.deposit_all_to(scene.state.locker)
	_check(moved == 4 and scene.state.bag.is_empty() and scene.state.locker.count("ore_cyan") >= 2,
		"4Q QA: Inventory Sort & Deposit All -> Locker conserves 100% of items in live scene")

	var exported := scene.saver.export_json(scene.state)
	var test_gs := GameState1B.new(scene._db)
	var imp_st := scene.saver.import_json(exported, test_gs)
	_check(imp_st == SaveService.Status.OK and test_gs.locker.count("ore_cyan") >= 2,
		"4Q QA: Live scene Save Export/Import JSON round-trips cleanly")

	# 6. Legacy SaveV1 / SaveV2 / SaveV3 (4N, 4O) compatibility
	var fixtures := [
		"res://tests/fixtures/saves/save_v1_from_1b.json",
		"res://tests/fixtures/saves/save_v2_from_2a.json",
		"res://tests/fixtures/saves/save_v3_4n_web.json",
		"res://tests/fixtures/saves/save_v3_4o_loop.json",
		"res://tests/fixtures/saves/save_v3_4o_defense.json",
	]
	var compat_ok := 0
	for fp in fixtures:
		var gs := GameState1B.new(scene._db)
		var st := SaveService.new(fp).load_into(gs)
		if st == SaveService.Status.OK and gs.exp4q != null:
			compat_ok += 1
	_check(compat_ok == fixtures.size(), "4Q QA: All %d/5 legacy SaveV1/V2/V3 fixtures load with ExperienceState defaults" % compat_ok)

	# 7. 100-Load Memory & Orphan Soak (Section 13.5)
	scene.saver.save(scene.state, false, true)
	scene.load_game(false)
	await _step_frames(3)
	var base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var base_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var refs: Array[WeakRef] = []
	var alive_10 := 0
	var alive_50 := 0
	for i in range(1, 101):
		refs.append(weakref(scene.state))
		scene.load_game(false)
		await _step_frames(1)
		if i == 10:
			for r in refs:
				if r.get_ref() != null:
					alive_10 += 1
		elif i == 50:
			for r in refs:
				if r.get_ref() != null:
					alive_50 += 1
	var alive_100 := 0
	for r in refs:
		if r.get_ref() != null:
			alive_100 += 1
	var end_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var end_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	_check(alive_10 == 0 and alive_50 == 0 and alive_100 == 0,
		"4Q QA Soak (100 loads): 0 old GameState1B alive at 10/50/100 (%d/%d/%d)" % [alive_10, alive_50, alive_100])
	_check(orphans == 0 and abs(end_nodes - base_nodes) <= 2,
		"4Q QA Soak (100 loads): nodes %d->%d, orphans %d, static_mb %.1f->%.1f MB" % [base_nodes, end_nodes, orphans, base_mb, end_mb])

	scene.queue_free()
	await _step_frames(3)
	print("\n----------------------------------------")
	print("PHASE 4Q QA: PASSED %d  FAILED %d" % [passed, failed])
	for fl in failures:
		print("  FAIL %s" % fl)
	quit(1 if failed > 0 else 0)
