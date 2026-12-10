extends SceneTree
## Phase 4W-02A scene checks: Guardian armour Max HP follows the equipped armour at once (4W0-08), never heals, and the save
## round trip keeps it consistent. Real scene, real physics frames. Armour is equipped through the game's own
## `GuardianProgression4R.select_guardian_equipment` (what the Guardian Arsenal "Equip" button calls); "unequip" is
## `active_armor = ""` (the game has no armour-off button; labelled fixture). Writes only under user://test_saves/.

const SAVE_PATH := "user://test_saves/equipment_hp_4w02a_qa.json"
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


func _g() -> GuardianProgression4R:
	return scene.state.guardian4r


func _wear(rid: String) -> void:
	if rid == "":
		_g().active_armor = ""
		return
	_g().crafted_tech[rid] = true
	_g().select_guardian_equipment(rid)


func _hp() -> String:
	return "player %d/%d state %d/%d" % [scene.player.hp, scene.player.max_hp, scene.state.hp, scene.state.max_hp]


func _set_hp(v: int) -> void:
	scene.player.hp = v
	scene.state.hp = v


func _run() -> void:
	print("=== STARLiT Phase 4W-02A equipment max HP QA ===")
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
	await _equip_unequip()
	await _swap_and_repeat()
	await _save_roundtrips()
	await _downed_and_respawn()
	await _layers()
	await _heal_then_save()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _equip_unequip() -> void:
	print("-- equip without reload / unequip while damaged")
	_wear("")
	await _step(3)
	check(scene.player.max_hp == 5 and scene.state.max_hp == 5, "no armour: max HP 5 (%s)" % _hp())
	_set_hp(3)
	_wear("titan_guard_armor")
	await _step(3)
	check(scene.player.max_hp == 10 and scene.state.max_hp == 10, "Titan armour equipped, no reload: max HP 10 at once (%s)" % _hp())
	check(scene.player.hp == 3, "raising max HP grants no current HP: 3 stays 3 (%s)" % _hp())
	_set_hp(9)
	_wear("")
	await _step(3)
	check(scene.player.max_hp == 5 and scene.player.hp == 5 and scene.state.hp == 5, "unequip while damaged at 9/10: max 5, HP clamped to 5 (%s)" % _hp())
	_set_hp(2)
	_wear("titan_guard_armor")
	await _step(2)
	_wear("")
	await _step(2)
	check(scene.player.hp == 2 and scene.player.max_hp == 5, "equip then unequip at 2 HP: still 2 HP, max 5 (%s)" % _hp())


func _swap_and_repeat() -> void:
	print("-- swapping armour, repeated swapping")
	_set_hp(3)
	var want := {"brood_carapace_armor": 8, "titan_guard_armor": 10, "abyssal_pressure_suit": 9}
	for rid in ["brood_carapace_armor", "titan_guard_armor", "abyssal_pressure_suit"]:
		_wear(rid)
		await _step(2)
		check(scene.player.max_hp == int(want[rid]) and scene.state.max_hp == int(want[rid]), "%s: max HP %d (%s)" % [rid, int(want[rid]), _hp()])
	check(scene.player.hp == 3, "swapping to bigger armours never raised HP (%s)" % _hp())
	for _i in 8:
		_wear("titan_guard_armor")
		await _step(1)
		_wear("")
		await _step(1)
		_wear("brood_carapace_armor")
		await _step(1)
	check(scene.player.hp == 3, "eight rounds of equip / unequip / swap: HP still 3, no healing (%s)" % _hp())
	_set_hp(10)
	_wear("titan_guard_armor")
	await _step(2)
	_set_hp(10)
	_wear("brood_carapace_armor")
	await _step(2)
	check(scene.player.max_hp == 8 and scene.player.hp == 8, "Titan 10/10 -> Brood: max 8, HP clamped to 8 (%s)" % _hp())
	_wear("")
	await _step(2)


func _save_roundtrips() -> void:
	print("-- save / load twice with armour, and without")
	_wear("titan_guard_armor")
	await _step(3)
	_set_hp(7)
	scene.save_game("a")
	scene.load_game()
	await _step(8)
	check(scene.load_status == SaveService.Status.OK and scene.player.max_hp == 10 and scene.player.hp == 7, "armour save -> load: 7/10 (%s)" % _hp())
	scene.save_game("b")
	scene.load_game()
	await _step(8)
	check(scene.load_status == SaveService.Status.OK and not scene.save_locked and scene.player.max_hp == 10 and scene.player.hp == 7, "second save -> load: still 7/10, not locked (%s)" % _hp())
	# the stale-file case: armour crafted and equipped, saved in the same frame (before any sync): max HP is already 10 in the file
	_wear("")
	await _step(3)
	_set_hp(4)
	scene.save_game("c")
	scene.load_game()
	await _step(8)
	check(scene.load_status == SaveService.Status.OK and scene.player.max_hp == 5 and scene.player.hp == 4, "no armour save -> load: 4/5 (%s)" % _hp())
	_wear("abyssal_pressure_suit")
	_set_hp(4)
	scene.save_game("d")   # equipped and saved in the same frame, no physics step between
	scene.load_game()
	await _step(8)
	check(scene.player.max_hp == 9 and scene.player.hp == 4, "equip + save in one frame -> load: max 9, HP 4, no free HP (%s)" % _hp())
	_wear("")
	await _step(3)


func _downed_and_respawn() -> void:
	print("-- downed / respawn")
	_wear("")
	await _step(3)
	scene.player.hp = 1
	scene.state.hp = 1
	scene.player.take_hit(5)
	check(scene.player.is_down, "explorer is down")
	_wear("titan_guard_armor")
	await _step(3)
	check(scene.player.is_down and scene.player.hp == 0, "equipping while downed does not revive (%s)" % _hp())
	check(scene.state.max_hp == 10, "max HP follows the armour while downed (%s)" % _hp())
	_wear("")
	await _step(3)
	check(scene.player.is_down and scene.player.hp == 0, "unequipping while downed does not revive either (%s)" % _hp())
	_wear("titan_guard_armor")
	for _i in 400:
		await physics_frame
		if not scene.dying and scene.player.hp > 0:
			break
	await _step(6)
	check(scene.player.max_hp == 10 and scene.player.hp == 10 and scene.state.max_hp == 10 and scene.state.hp == 10, "respawn in Titan armour: full 10/10 (%s)" % _hp())
	_wear("")
	await _step(3)


func _layers() -> void:
	print("-- surface / underground")
	_wear("titan_guard_armor")
	await _step(3)
	_set_hp(6)
	var mouth := Vector3(46.0, 0.0, 1.2)
	scene.frontier_ctl.ensure_floor_for(mouth)
	scene.player.reset_to(mouth)
	scene.camera_rig.snap_to_target()
	await _step(8)
	scene.player.hp = 6
	scene.state.hp = 6
	var entered: bool = scene.cave_ctl.enter_cave()
	await _step(6)
	check(entered and scene.state.cave.in_cave, "entered the cavern")
	# Existing behaviour, not changed here (documented in HANDOFF-4W-02A): entering a cave runs `reset_to`, which sets HP to the maximum.
	check(scene.player.max_hp == 10 and scene.state.max_hp == 10, "underground: armour max HP kept (%s)" % _hp())
	_set_hp(6)
	_wear("brood_carapace_armor")
	await _step(3)
	check(scene.player.max_hp == 8, "swap underground: max HP 8 at once (%s)" % _hp())
	scene.cave_ctl.exit_cave()
	await _step(8)
	check(not scene.state.cave.in_cave and scene.player.max_hp == 8 and scene.player.hp <= 8 and scene.state.max_hp == 8, "back on the surface: max 8, HP within it (leaving a cave also runs reset_to = full HP, existing) (%s)" % _hp())
	_wear("")
	await _step(3)


func _heal_then_save() -> void:
	print("-- healing followed by an immediate save (queue unchanged)")
	var st: GameState1B = scene.state
	_wear("titan_guard_armor")
	await _step(3)
	_set_hp(1)
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.save_game("heal")
	scene.load_game()
	await _step(8)
	st = scene.state
	check(scene.player.max_hp == 10 and scene.player.hp == 4 and st.pending_heal == 0, "broth then save in the same frame: HP 1 -> 4 of 10, queue 0 (%s, queue %d)" % [_hp(), st.pending_heal])
	_wear("")
	await _step(3)
