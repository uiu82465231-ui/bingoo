extends SceneTree
## Phase 4W-04 scene checks (real scene, real physics frames, production consumers).
##   S1  HP across scene transitions (caves, layers, Beacon travel), Medpatch / Restorative Broth transactions (Quickbar button,
##       Inventory "Use" button), downed handling, save / reload after use.
##   S2  hunger / thirst activation, ship rest, flashlight Efficiency Module, menu simulation policy.
## Labels: PRODUCTION = the function the player's input reaches; FIXTURE = state placed directly (stated in the check text).
## Writes only under user://test_saves/. Exit code 1 on any failure; the final line is "RESULT: n passed, m failed".

const SAVE_PATH := "user://test_saves/survival_recovery_4w04_qa.json"
const A_POS := Vector3(6.0, 0.0, 17.0)
const B_POS := Vector3(48.0, 0.0, -6.0)
var passed := 0
var failed := 0
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 4) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _hp() -> String:
	return "player %d/%d state %d/%d" % [scene.player.hp, scene.player.max_hp, scene.state.hp, scene.state.max_hp]


func _set_hp(v: int) -> void:   # FIXTURE: sets the live HP the way damage would have left it
	scene.player.hp = v
	scene.state.hp = v
	scene.player.is_down = false
	if scene.beacon_ctl:
		scene.beacon_ctl._last_hp = v


func _wear(rid: String) -> void:   # PRODUCTION: GuardianProgression4R.select_guardian_equipment (the Arsenal "Equip" button)
	var g: GuardianProgression4R = scene.state.guardian4r
	if rid == "":
		g.active_armor = ""
		return
	g.crafted_tech[rid] = true
	g.select_guardian_equipment(rid)


func _boot() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"


func _run() -> void:
	print("=== STARLiT Phase 4W-04 survival & recovery QA ===")
	await _boot()
	await _transitions_keep_hp()
	await _downed_transitions()
	await _beacon_keeps_hp()
	await _medpatch_runtime()
	await _broth_transactions()
	await _downed_items_and_save()
	await _section_s2()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# --- S1 -----------------------------------------------------------------------------------------------------------

func _transitions_keep_hp() -> void:
	var cave = scene.cave_ctl
	for armour in ["", "titan_guard_armor"]:
		_wear(armour)
		await _step(2)
		var mx: int = scene.player.max_hp
		for hp0 in [1, 3, mx]:
			_set_hp(hp0)
			scene.state.location = "planet"
			var ok: bool = cave.enter_cave()   # PRODUCTION: what [E] at the Luminous Cavern mouth runs
			await _step(3)
			check(ok and scene.state.cave.in_cave and scene.player.hp == hp0, "enter cave (armour '%s', HP %d/%d): HP stays (%s)" % [armour, hp0, mx, _hp()])
			var ok2: bool = scene.ug_ctl.travel_to_layer("underground_l2")   # PRODUCTION: the mining elevator
			await _step(3)
			if ok2:
				check(scene.player.hp == hp0, "layer change L-1 to L-2 (HP %d): unchanged (%s)" % [hp0, _hp()])
			var ok3: bool = scene.ug_ctl.travel_to_layer("surface")
			await _step(3)
			check(ok3 and not scene.state.cave.in_cave and scene.player.hp == hp0, "return to the surface by the elevator (HP %d): unchanged (%s)" % [hp0, _hp()])
	_wear("")
	await _step(2)
	_set_hp(2)
	for i in 6:
		scene.cave_ctl.enter_cave()
		await _step(2)
		scene.cave_ctl.exit_cave()
		await _step(2)
	check(scene.player.hp == 2 and scene.state.hp == 2, "6 repeated cave round trips at 2 HP: still 2 (%s)" % _hp())
	# Max HP rules still apply across a transition
	_wear("titan_guard_armor")
	await _step(2)
	_set_hp(4)
	check(scene.player.max_hp == 10 and scene.player.hp == 4, "Titan armour: Max 10, raising never fills HP (%s)" % _hp())
	scene.cave_ctl.enter_cave()
	await _step(2)
	_wear("")
	await _step(2)
	check(scene.player.max_hp == 5 and scene.player.hp == 4, "armour removed in the cave: Max back to 5, HP 4 kept (%s)" % _hp())
	_wear("titan_guard_armor")
	await _step(2)
	_set_hp(9)
	_wear("")
	await _step(2)
	check(scene.player.hp == 5, "lower Max HP clamps current HP (%s)" % _hp())
	scene.cave_ctl.exit_cave()
	await _step(2)
	check(scene.player.hp == 5, "leave cave at the clamped HP: unchanged (%s)" % _hp())


func _downed_transitions() -> void:
	_wear("")
	await _step(2)
	_set_hp(1)
	scene.state.location = "planet"
	scene.cave_ctl.enter_cave()
	await _step(2)
	# FIXTURE: the explorer is downed in the cave (HP 0) and a transition runs before the death sequence completes.
	scene.player.take_hit(99)
	var down_before: bool = scene.player.is_down
	scene.player.teleport_to(Vector3(0.0, 0.1, 0.0))
	check(down_before and scene.player.is_down and scene.player.hp == 0, "downed explorer is not revived by an ordinary transition (%s down=%s)" % [_hp(), scene.player.is_down])
	await _step(150)
	# legitimate respawn: full HP at the Clone Bay, back on the ship
	check(not scene.player.is_down and scene.player.hp == scene.player.max_hp and not scene.state.cave.in_cave,
		"legitimate respawn still restores full HP at the Clone Bay (%s, location %s)" % [_hp(), scene.state.location])
	scene.state.location = "planet"


func _place_beacon(pos: Vector3) -> String:
	var g: GameState1B = scene.state
	g.bag.add("ore_violet", 1)
	g.bag.add("crystal_fragment", 1)
	var r: Dictionary = g.s4s.place_utility("exploration_beacon", pos, "surface", g.bag, g.locker)
	return String(r.get("uid", ""))


func _beacon_keeps_hp() -> void:
	var g: GameState1B = scene.state
	g.frontier.ensure_seed(40291)
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(A_POS)
		scene.frontier_ctl.ensure_floor_for(B_POS)
	var ua := _place_beacon(A_POS)
	var ub := _place_beacon(B_POS)
	g.beacons4u.activate(ua)
	g.beacons4u.activate(ub)
	scene.beacon_ctl.sync_visuals()
	scene.player.teleport_to(A_POS + Vector3(0, 0.1, 1.3))
	await _step(8)
	_set_hp(2)
	scene.beacon_ctl.from_uid = ua
	scene.beacon_ctl._hurt_at_ms = -100000   # FIXTURE: no recent damage, so the travel is not refused as "just hurt"
	var r: Dictionary = await scene.beacon_ctl.travel(ub)   # PRODUCTION: the destination panel button
	await _step(6)
	check(bool(r.get("ok", false)) and scene.player.global_position.distance_to(B_POS) < 3.5, "Beacon travel A to B happened (%s)" % str(r.get("reason", "ok")))
	check(scene.player.hp == 2 and scene.state.hp == 2, "Beacon travel does not heal: 2 HP stays 2 (%s)" % _hp())
	scene.player.teleport_to(Vector3(0, 0.1, 5.0))
	await _step(3)


func _quickbar_use(iid: String) -> Dictionary:
	# PRODUCTION: the Quickbar slot button calls SandboxState4S.use_quickbar_slot with the live bag / locker
	var s4s: SandboxState4S = scene.state.s4s
	s4s.set_quickbar_slot(2, iid)
	return s4s.use_quickbar_slot(2, scene.state.bag, scene.state.locker)


func _medpatch_runtime() -> void:
	var st: GameState1B = scene.state
	st.bag.slots = 8
	st.bag.add("medpatch", 3)
	_set_hp(2)
	var r := _quickbar_use("medpatch")
	check(bool(r.get("ok", false)) and st.bag.count("medpatch") == 2, "Medpatch via Quickbar: ok, exactly one consumed (%s)" % str(r.get("reason", r.get("message", ""))))
	await _step(2)
	check(scene.player.hp == 4 and st.hp == 4, "Medpatch healed exactly +2 on the player node, once (%s)" % _hp())
	check(scene.hud._hp.value == 4.0, "HUD HP bar shows the real HP (%s)" % str(scene.hud._hp.value))
	await _step(30)
	check(scene.player.hp == 4, "healing is not repeated on later frames (%s)" % _hp())
	var r2 := _quickbar_use("medpatch")
	await _step(2)
	check(bool(r2.get("ok", false)) and scene.player.hp == 5 and st.bag.count("medpatch") == 1, "Medpatch at 4/5 heals to Max only (%s, %d left)" % [_hp(), st.bag.count("medpatch")])
	var r3 := _quickbar_use("medpatch")
	await _step(2)
	check(not bool(r3.get("ok", true)) and st.bag.count("medpatch") == 1 and scene.player.hp == 5, "Medpatch at full HP: refused, nothing consumed (%s)" % str(r3.get("reason", "")))
	# Rapid repeated input in one frame: the second input sees the projected HP
	st.bag.add("medpatch", 2)
	_set_hp(3)
	var n_before: int = st.bag.count("medpatch")
	var rr1 := _quickbar_use("medpatch")
	var rr2 := _quickbar_use("medpatch")
	var used: int = n_before - st.bag.count("medpatch")
	await _step(2)
	check(bool(rr1.get("ok", false)) and not bool(rr2.get("ok", true)) and used == 1 and scene.player.hp == 5,
		"3/5 + two inputs in one frame: one patch used (+2 to Max), the second refused (%s, used %d)" % [_hp(), used])
	# Inventory panel "Use" button
	_set_hp(2)
	scene.phase4j_ui.open_panel("inventory")
	scene.phase4j_ui.inv_selected_id = "medpatch"
	scene.phase4j_ui.refresh()
	await _step(2)
	var btn := scene.phase4j_ui.find_child("Act_use_medpatch", true, false) as Button
	var before: int = st.bag.count("medpatch")
	check(btn != null and not btn.disabled, "Inventory detail shows an enabled Use button for Medpatch")
	if btn != null:
		btn.pressed.emit()   # PRODUCTION: the button's own handler
	await _step(2)
	check(st.bag.count("medpatch") == before - 1 and scene.player.hp == 4, "Inventory Use: one Medpatch, +2 HP (%s)" % _hp())
	scene.phase4j_ui.close()
	# immediate save, reload
	_set_hp(1)
	var cnt_before: int = st.bag.count("medpatch")
	_quickbar_use("medpatch")
	scene.save_game("manual")   # saved in the same frame as the use, before any physics frame ran
	_set_hp(5)
	scene.load_game()
	await _step(3)
	check(scene.player.hp == 3 and scene.state.bag.count("medpatch") == cnt_before - 1,
		"use, immediate save, reload: HP 3, one fewer patch, healing neither lost nor repeated (%s, %d patches)" % [_hp(), scene.state.bag.count("medpatch")])
	scene.load_game()
	await _step(3)
	check(scene.player.hp == 3 and scene.state.bag.count("medpatch") == cnt_before - 1, "a second reload changes nothing (%s)" % _hp())


func _broth_transactions() -> void:
	var st: GameState1B = scene.state
	st.route.hunger = 100.0
	st.route.thirst = 100.0
	st.bag.add("restorative_broth", 4)
	_set_hp(scene.player.max_hp)
	var n0: int = st.bag.count("restorative_broth")
	var r := _quickbar_use("restorative_broth")
	check(not bool(r.get("ok", true)) and st.bag.count("restorative_broth") == n0, "Broth with HP, food and water all full: refused, not consumed (%s)" % str(r.get("reason", "")))
	st.route.hunger = 40.0
	var r2 := _quickbar_use("restorative_broth")
	await _step(2)
	check(bool(r2.get("ok", false)) and st.bag.count("restorative_broth") == n0 - 1 and absf(st.route.hunger - 65.0) < 0.01 and scene.player.hp == scene.player.max_hp,
		"Broth at full HP but hungry: still useful, +25 Food, no wasted HP (%s hunger %.1f)" % [_hp(), st.route.hunger])
	_set_hp(2)
	st.route.hunger = 50.0
	st.route.thirst = 50.0
	var r3 := _quickbar_use("restorative_broth")
	await _step(2)
	check(bool(r3.get("ok", false)) and scene.player.hp == 5 and absf(st.route.hunger - 75.0) < 0.01 and absf(st.route.thirst - 65.0) < 0.01,
		"Broth at 2/5: +3 HP (value unchanged), +25 Food, +15 Water (%s)" % _hp())
	_set_hp(2)
	_quickbar_use("restorative_broth")
	scene.player.take_hit(1)
	await _step(2)
	check(scene.player.hp == 4, "damage 1 and Broth +3 in the same interval: 2 - 1 + 3 = 4 (%s)" % _hp())


func _downed_items_and_save() -> void:
	var st: GameState1B = scene.state
	st.bag.add("medpatch", 2)
	st.bag.add("restorative_broth", 2)
	_set_hp(1)
	var m0: int = st.bag.count("medpatch")
	var b0: int = st.bag.count("restorative_broth")
	scene.player.take_hit(99)
	check(scene.player.is_down and st.hp == 0, "explorer is down (rules layer sees HP 0 at once)")
	var r1 := _quickbar_use("medpatch")
	var r2 := _quickbar_use("restorative_broth")
	check(not bool(r1.get("ok", true)) and not bool(r2.get("ok", true)) and st.bag.count("medpatch") == m0 and st.bag.count("restorative_broth") == b0,
		"downed: Medpatch and Broth refused, nothing consumed (%s / %s)" % [str(r1.get("reason", "")), str(r2.get("reason", ""))])
	check(st.pending_heal == 0, "downed: no healing queued")
	scene.saver.delete_save()
	var saved: bool = scene.save_game("manual")
	check(not saved and not FileAccess.file_exists(SAVE_PATH), "a save requested while down is refused instead of writing an unloadable HP 0 file")
	await _step(150)
	check(not scene.player.is_down and scene.player.hp == scene.player.max_hp, "respawned at full HP after the death sequence (%s)" % _hp())
	scene.state.location = "planet"


# --- S2 (filled in by the S2 checkpoint) ------------------------------------------------------------------------

func _section_s2() -> void:
	pass
