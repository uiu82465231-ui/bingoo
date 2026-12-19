extends SceneTree
## Phase 4V-III scene checks (real scene, real physics frames, Input actions).
##   G. Guardian equipment effects are delivered in play (V3-05): a suit module / armour that promises speed or less
##      damage must change what the explorer actually does. Swapping the item removes the bonus.
## Tests write only under user://test_saves/.

const RealWalk := preload("res://tests/support/real_walk.gd")
const SAVE_PATH := "user://test_saves/audit_4v3_qa.json"
var passed := 0
var failed := 0
var scene: ForestLanding
var spot := Vector3.INF


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _place(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await _step(2)
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(8)


func _clear_ring(p: Vector3, r: float) -> bool:
	var space := scene.get_world_3d().direct_space_state
	for i in 16:
		var a := TAU * float(i) / 16.0
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(cos(a) * r, 0.5, sin(a) * r), 1)
		if not space.intersect_ray(q).is_empty():
			return false
	return true


## Distance walked east in `frames` physics frames of held move_right from the open spot (real input, no dash).
func _walk_dist(frames := 45) -> float:
	await _place(spot)
	await _step(20)
	var a := scene.player.global_position
	# Exactly `frames` physics ticks of held input: a slow render frame runs several physics ticks, so counting loop
	# iterations (physics_frame + process_frame) made the distance depend on the wall clock, not on the speed rule.
	var f0 := Engine.get_physics_frames()
	Input.action_press("move_right")
	while Engine.get_physics_frames() - f0 < frames:
		await physics_frame
	Input.action_release("move_right")
	await _step(2)
	return scene.player.global_position.distance_to(a)


func _g() -> GuardianProgression4R:
	return scene.state.guardian4r


func _run() -> void:
	print("=== STARLiT Phase 4V-III scene audit ===")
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
	scene.state.frontier.ensure_seed(40291)
	for gx in range(-30, 66, 4):
		for gz in range(-14, 31, 4):
			if spot != Vector3.INF:
				break
			var cand := Vector3(float(gx), 0.0, float(gz))
			await _place(cand)
			if _clear_ring(cand, 6.0):
				spot = cand
	check(spot != Vector3.INF, "an open 6 m ring exists for the speed probe (%s)" % str(spot))
	if spot != Vector3.INF:
		await _g_speed()
		await _g_damage()
		await _h_heal()
		await _h2_heal_edges()
		await _h3_heal_underground_down()
		await _g2_combined()
		await _g3_armour_max_hp_roundtrip()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _g_speed() -> void:
	print("-- G speed")
	var d0 := await _walk_dist()
	check(d0 > 2.0, "baseline walk: %.2f m in 45 frames" % d0)
	scene.state.bag.add("mod_mobility", 1)
	check(bool(_g().equip_module("mod_mobility", scene.state.bag, scene.state.locker).ok), "Thruster Mobility Module equipped")
	var d1 := await _walk_dist()
	check(d1 / d0 > 1.10 and d1 / d0 < 1.18, "Mobility Module (+14 %%): walked %.2f m vs %.2f m = x%.3f" % [d1, d0, d1 / d0])
	_g().unequip_module("mod_mobility", scene.state.bag, scene.state.locker)
	var d2 := await _walk_dist()
	check(absf(d2 / d0 - 1.0) < 0.02, "unequipped: back to baseline (x%.3f)" % (d2 / d0))
	_g().crafted_tech["titan_guard_armor"] = true
	_g().select_guardian_equipment("titan_guard_armor")
	var d3 := await _walk_dist()
	check(d3 / d0 > 0.93 and d3 / d0 < 0.97, "Titan Guard Armor (-5 %% speed): x%.3f" % (d3 / d0))
	_g().active_armor = ""
	# swimming speed with the Abyssal Pressure Suit: the player's speed scale while in the water
	_g().crafted_tech["abyssal_pressure_suit"] = true
	_g().select_guardian_equipment("abyssal_pressure_suit")
	await _place(Vector3(-8.4, 0.0, 8.6))
	var r: Dictionary = await RealWalk.walk_to(self, scene.player, Vector3(-12.2, 0.035, 8.6), 260, 0.3)
	await _step(4)
	var swimming: bool = scene.player.traverse == "swim"
	check(swimming and absf(scene.player.speed_scale - _g().swim_speed_mult()) < 0.01,
		"Abyssal Pressure Suit: swimming speed scale %.2f, expected %.2f (traverse %s)" % [scene.player.speed_scale, _g().swim_speed_mult(), scene.player.traverse])
	_g().active_armor = ""


func _g_damage() -> void:
	print("-- G damage taken")
	await _place(spot)
	# Rule measurement, not combat: 100 one-damage hits, HP topped up between hits so the explorer is never downed.
	var lost0 := 0
	for _i in 100:
		scene.player.hp = scene.player.max_hp
		scene.player.take_hit(1)
		lost0 += scene.player.max_hp - scene.player.hp
		scene.player._hit_left = 0.0
	check(lost0 == 100, "no armour: 100 hits of 1 take 100 HP (%d)" % lost0)
	_g().crafted_tech["brood_carapace_armor"] = true
	_g().select_guardian_equipment("brood_carapace_armor")
	await _step(4)
	var lost1 := 0
	for _i in 100:
		scene.player.hp = scene.player.max_hp
		scene.player.take_hit(1)
		lost1 += scene.player.max_hp - scene.player.hp
		scene.player._hit_left = 0.0
	check(lost1 >= 76 and lost1 <= 80, "Brood Carapace Armor (-22 %%): 100 hits of 1 take %d HP (expected 78)" % lost1)
	scene.state.bag.add("mod_shield", 1)
	_g().equip_module("mod_shield", scene.state.bag, scene.state.locker)
	await _step(4)
	var lost2 := 0
	for _i in 100:
		scene.player.hp = scene.player.max_hp
		scene.player.take_hit(1)
		lost2 += scene.player.max_hp - scene.player.hp
		scene.player._hit_left = 0.0
	check(lost2 >= 61 and lost2 <= 65, "plus Kinetic Shield Module (-15 %%, total -37 %%): %d HP (expected 63)" % lost2)
	_g().unequip_module("mod_shield", scene.state.bag, scene.state.locker)
	_g().active_armor = ""
	await _step(4)
	var lost3 := 0
	for _i in 100:
		scene.player.hp = scene.player.max_hp
		scene.player.take_hit(1)
		lost3 += scene.player.max_hp - scene.player.hp
		scene.player._hit_left = 0.0
	check(lost3 == 100, "swapped back: full damage again (%d)" % lost3)


## H. Healing items reach the explorer (BUG 4V3-06): Restorative Broth must raise the player's HP, survive the save sync,
## and cost the item exactly once. HP is set to 1 once as a measurement fixture (this is not a fight).
func _h_heal() -> void:
	print("-- H healing")
	var st: GameState1B = scene.state
	await _place(spot)
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 2)
	st.s4s.set_quickbar_slot(1, "restorative_broth")
	var r: Dictionary = st.s4s.use_quickbar_slot(1, st.bag, st.locker)
	await _step(6)
	check(bool(r.get("ok", false)) and st.bag.count("restorative_broth") == 1, "Restorative Broth is used once from the Quickbar (left %d)" % st.bag.count("restorative_broth"))
	check(scene.player.hp == 4, "the explorer's HP rises 1 -> 4 (+3), player %d, state %d" % [scene.player.hp, st.hp])
	scene._sync_player_into_state()
	check(st.hp == 4, "the save sync keeps the healed HP (state %d)" % st.hp)
	var r2: Dictionary = st.s4s.use_quickbar_slot(1, st.bag, st.locker)
	await _step(6)
	check(scene.player.hp == scene.player.max_hp and st.bag.count("restorative_broth") == 0, "a second broth tops up to max HP only (%d / %d) and is consumed once" % [scene.player.hp, scene.player.max_hp])


## H2. 4W-00 review: healing edge cases (save in the same frame, load in the same frame, heal + damage, two heals, full HP).
## HP is set between cases as a measurement fixture; no fight is involved.
func _saved_hp() -> int:
	var rd: Dictionary = scene.saver.read()
	return int(rd.get("data", {}).get("player", {}).get("hp", -1))


func _h2_heal_edges() -> void:
	print("-- H2 healing edge cases")
	var st: GameState1B = scene.state
	await _place(spot)
	scene.saver.delete_save()
	# 1. heal, then a save in the same frame (an autosave from a UI callback runs before the next physics frame)
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.save_game("review_same_frame")
	check(_saved_hp() == 4, "save in the same frame as the broth writes the healed HP (file hp %d)" % _saved_hp())
	await _step(4)
	check(scene.player.hp == 4 and st.pending_heal == 0, "the heal is applied once (player %d, queue %d)" % [scene.player.hp, st.pending_heal])
	# 2. a load in the same frame as a broth must not carry the heal into the loaded game
	scene.player.hp = 2
	st.hp = 2
	scene.save_game("review_hp2")
	await _step(2)
	check(_saved_hp() == 2, "saved at HP 2")
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.load_game()
	await _step(6)
	check(scene.player.hp == 2 and scene.state.pending_heal == 0, "loading in the same frame drops the queued heal (HP %d, queue %d)" % [scene.player.hp, scene.state.pending_heal])
	st = scene.state
	# 3. damage and heal in the same frame
	scene.player.hp = 3
	st.hp = 3
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.player.take_hit(2)
	await _step(4)
	check(scene.player.hp == 4, "hit for 2 then +3 in the same frame: 3 -> 1 -> 4 (got %d)" % scene.player.hp)
	scene.player._hit_left = 0.0
	# 4. two broths in one frame: capped at max HP, two items gone
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 2)
	var b0 := st.bag.count("restorative_broth")
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	await _step(4)
	check(scene.player.hp == scene.player.max_hp and st.bag.count("restorative_broth") == b0 - 2, "two broths in one frame: HP %d / %d, %d items used" % [scene.player.hp, scene.player.max_hp, b0 - st.bag.count("restorative_broth")])
	# 5. at full HP (existing rule: the broth is still eaten for its food / water) never exceeds max
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	await _step(4)
	check(scene.player.hp == scene.player.max_hp and st.pending_heal == 0, "at full HP the heal does not go past max (%d)" % scene.player.hp)
	scene.saver.delete_save()


## H3. 4W-00B review: healing underground, across a layer transition, then a save + reload, while downed, and ten broths in a row.
## HP is set between cases as a measurement fixture; no fight is involved.
func _h3_heal_underground_down() -> void:
	print("-- H3 healing underground / transition / downed / rapid")
	var st: GameState1B = scene.state
	scene.saver.delete_save()
	# 1. underground (Luminous Cavern): heal reaches the player, one item, exactly once
	var mouth := Vector3(46.0, 0.0, 1.2)
	scene.frontier_ctl.ensure_floor_for(mouth)
	scene.player.reset_to(mouth)
	scene.camera_rig.snap_to_target()
	await _step(8)
	var entered: bool = scene.cave_ctl.enter_cave()
	await _step(6)
	check(entered and st.cave.in_cave, "entered the cavern (underground)")
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 1)
	var n0 := st.bag.count("restorative_broth")
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	await _step(4)
	check(scene.player.hp == 4 and st.pending_heal == 0 and st.bag.count("restorative_broth") == n0 - 1, "underground: HP 1 -> 4, queue empty, one item used (HP %d, queue %d, items %d -> %d)" % [scene.player.hp, st.pending_heal, n0, st.bag.count("restorative_broth")])
	# 2. heal and a layer transition (leave the cavern) in the same frame: applied once, nothing lost or repeated
	scene.player.hp = 2
	st.hp = 2
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.cave_ctl.exit_cave()
	await _step(8)
	check(not st.cave.in_cave and scene.player.hp == 5 and st.hp == 5 and st.pending_heal == 0, "heal + exit the cavern in one frame: HP 2 -> 5 once (player %d, state %d, queue %d)" % [scene.player.hp, st.hp, st.pending_heal])
	# 3. heal then an immediate save, reload: the file holds the healed HP and the reload does not heal again
	await _place(spot)
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 1)
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	scene.save_game("h3_save")
	var items_saved := st.bag.count("restorative_broth")
	scene.load_game()
	await _step(8)
	st = scene.state
	check(scene.player.hp == 4 and st.hp == 4 and st.pending_heal == 0, "save in the heal frame then reload: HP 4, queue 0 (player %d, state %d, queue %d)" % [scene.player.hp, st.hp, st.pending_heal])
	check(st.bag.count("restorative_broth") == items_saved, "reload keeps the item count of the save (%d vs %d)" % [st.bag.count("restorative_broth"), items_saved])
	await _step(30)
	check(scene.player.hp == 4, "no later heal appears after the reload (HP %d)" % scene.player.hp)
	# 4. rapid repeated use: ten broths in ten frames from HP 1 -> capped, ten items used, no stale queue
	await _place(spot)
	scene.player.hp = 1
	st.hp = 1
	st.bag.add("restorative_broth", 10)
	var r0 := st.bag.count("restorative_broth")
	for _i in 10:
		st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
		await physics_frame
	await _step(3)
	# 4W-04: once nothing is left to restore (HP, Food and Water full) a broth is refused instead of spent, so fewer than ten are used
	var used_10 := r0 - st.bag.count("restorative_broth")
	check(scene.player.hp == scene.player.max_hp and st.pending_heal == 0 and used_10 >= 2 and used_10 <= 10, "ten broths in ten frames: HP %d / %d, queue %d, %d used (4W-04: refused once nothing can apply)" % [scene.player.hp, scene.player.max_hp, st.pending_heal, used_10])
	# 5. downed: 4W-04 refuses the broth (not consumed); nothing is queued
	scene.player.hp = 1
	st.hp = 1
	scene.player.take_hit(5)
	check(scene.player.is_down, "explorer is down")
	st.bag.add("restorative_broth", 1)
	var d0 := st.bag.count("restorative_broth")
	st.s4s.consume_supply("restorative_broth", st.bag, st.locker)
	await _step(2)
	# 4W0-05 (known, P3): a broth used while down is spent with no effect. The queue is not applied while the death sequence runs
	# (`_physics_process` returns early), so it waits for the respawn, which already restores full HP; it is then a no-op.
	check(scene.player.hp == 0 and scene.player.is_down, "healing while downed does not revive (HP %d, queue %d)" % [scene.player.hp, st.pending_heal])
	check(st.bag.count("restorative_broth") == d0, "4W0-05 (fixed in 4W-04): the broth is NOT spent while downed (%d -> %d)" % [d0, st.bag.count("restorative_broth")])
	for _i in 300:
		await physics_frame
		if not scene.dying and scene.player.hp == scene.player.max_hp:
			break
	await _step(6)
	check(scene.player.hp == scene.player.max_hp and st.pending_heal == 0, "respawn restores full HP and nothing is left queued (HP %d, queue %d)" % [scene.player.hp, st.pending_heal])
	scene.saver.delete_save()


## G3. 4W-00B: Guardian armour raises max HP at the next load / respawn; the file written after that must load again.
## (Before the fix the second load was rejected as "inconsistent player state" and the save was locked.)
func _g3_armour_max_hp_roundtrip() -> void:
	print("-- G3 armour max HP round trip")
	var g := _g()
	g.crafted_tech["titan_guard_armor"] = true
	g.select_guardian_equipment("titan_guard_armor")
	scene.saver.delete_save()
	scene.save_game("g3_a")
	scene.load_game()
	await _step(8)
	check(scene.player.max_hp == 10 and scene.state.max_hp == 10, "Titan armour: max HP 10 after the first load (%d)" % scene.player.max_hp)
	scene.save_game("g3_b")
	scene.load_game()
	await _step(8)
	check(scene.load_status == SaveService.Status.OK and not scene.save_locked and scene.player.max_hp == 10 and _g().active_armor == "titan_guard_armor", "the save written at max HP 10 loads again (status %s, locked %s, max %d)" % [SaveService.status_name(scene.load_status), str(scene.save_locked), scene.player.max_hp])
	_g().active_armor = ""
	scene.saver.delete_save()


## G2. 4W-00 review: combined modifiers, save / load does not stack them, respawn keeps them.
func _hits_lost(n: int) -> int:
	var lost := 0
	for _i in n:
		scene.player.hp = scene.player.max_hp
		scene.player.take_hit(1)
		lost += scene.player.max_hp - scene.player.hp
		scene.player._hit_left = 0.0
	return lost


func _g2_combined() -> void:
	print("-- G2 combined modifiers")
	var st: GameState1B = scene.state
	var g := _g()
	g.active_armor = ""
	for mid in g.equipped_modules.duplicate():
		g.unequip_module(String(mid), st.bag, st.locker)
	await _step(2)
	var d0 := await _walk_dist()
	st.bag.add("mod_mobility", 1)
	st.bag.add("mod_shield", 1)
	g.equip_module("mod_mobility", st.bag, st.locker)
	g.equip_module("mod_shield", st.bag, st.locker)
	g.crafted_tech["titan_guard_armor"] = true
	g.select_guardian_equipment("titan_guard_armor")
	await _step(2)
	var d1 := await _walk_dist()
	check(absf(d1 / d0 - 1.09) < 0.015, "Mobility (+14 %%) with Titan armour (-5 %%): x%.3f (expected 1.09)" % (d1 / d0))
	var lost := _hits_lost(100)
	check(lost >= 51 and lost <= 55, "Titan (-32 %%) + Kinetic Shield (-15 %%) = -47 %%: 100 hits of 1 take %d HP (expected 53)" % lost)
	# save and load: the bonuses come from the equipment, not from a stored value, so they cannot stack
	scene.saver.delete_save()
	scene.save_game("review_mods")
	await _step(2)
	scene.load_game()
	await _step(10)
	var d2 := await _walk_dist()
	var lost2 := _hits_lost(100)
	check(absf(d2 / d0 - 1.09) < 0.015 and lost2 >= 51 and lost2 <= 55, "after save + load: x%.3f speed, %d HP per 100 hits (unchanged, not stacked)" % [d2 / d0, lost2])
	# death and respawn keep the equipment
	scene.player.hp = 1
	scene.player.take_hit(5)
	for _i in 240:
		await physics_frame
		if not scene.dying and scene.player.hp == scene.player.max_hp:
			break
	await _step(10)
	var g2 := _g()
	check(g2.equipped_modules.has("mod_mobility") and g2.equipped_modules.has("mod_shield") and g2.active_armor == "titan_guard_armor", "after a death and respawn the modules and armour are still on (%s, %s)" % [str(g2.equipped_modules), g2.active_armor])
	var d3 := await _walk_dist()
	check(absf(d3 / d0 - 1.09) < 0.015, "and still apply after respawn (x%.3f)" % (d3 / d0))
	for mid in g2.equipped_modules.duplicate():
		g2.unequip_module(String(mid), scene.state.bag, scene.state.locker)
	g2.active_armor = ""
	scene.saver.delete_save()
