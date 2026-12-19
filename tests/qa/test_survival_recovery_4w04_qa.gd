extends SceneTree
## Phase 4W-04 scene checks (real scene, real physics frames, production consumers).
##   S1  HP across scene transitions (caves, layers, Beacon travel), Medpatch / Restorative Broth transactions (Quickbar button,
##       Inventory "Use" button), downed handling, save / reload after use.
##   S2  hunger / thirst activation, ship rest, flashlight Efficiency Module, menu simulation policy.
## Labels: PRODUCTION = the function the player's input reaches; FIXTURE = state placed directly (stated in the check text).
## Writes only under user://test_saves/. Exit code 1 on any failure; the final line is "RESULT: n passed, m failed".

const MIN_CHECKS := 100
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
	scene._last_live_hp = v   # the fixture drop is not "damage": the hurt timers (rest, tips) must not see it
	scene._hurt_left = 0.0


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
	# completion guard: a section that silently stopped early must not look like a pass
	check(passed >= MIN_CHECKS, "all sections ran to the end (%d checks passed, at least %d expected)" % [passed, MIN_CHECKS])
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
	check(bool(r2.get("ok", false)) and st.bag.count("restorative_broth") == n0 - 1 and absf(st.route.hunger - 65.0) < 0.3 and scene.player.hp == scene.player.max_hp,
		"Broth at full HP but hungry: still useful, +25 Food, no wasted HP (%s hunger %.1f)" % [_hp(), st.route.hunger])
	_set_hp(2)
	st.route.hunger = 50.0
	st.route.thirst = 50.0
	var r3 := _quickbar_use("restorative_broth")
	await _step(2)
	check(bool(r3.get("ok", false)) and scene.player.hp == 5 and absf(st.route.hunger - 75.0) < 0.3 and absf(st.route.thirst - 65.0) < 0.3,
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


# --- S2 -----------------------------------------------------------------------------------------------------------

func _section_s2() -> void:
	await _activation_and_loading()
	await _efficiency_module()
	await _ship_rest()
	await _menu_policy()
	await _save_in_places()


func _activation_and_loading() -> void:
	# PRODUCTION: F9 "new game" path. A fresh save has not gathered anything.
	scene.new_game(true)
	var st: GameState1B = scene.state
	check(not st.route.started and st.route.hunger == 80.0 and st.route.thirst == 70.0, "fresh save: needs full of the starting values, nothing gathered (%.1f / %.1f)" % [st.route.hunger, st.route.thirst])
	await _step(3)
	check(st.route.started, "survival is active from the first simulated frame, with no gather, marker, craft or tutorial step")
	check(st.route.gathered.is_empty(), "nothing was gathered (the activation does not depend on a resource)")
	var h0: float = st.route.hunger
	var t0: float = st.route.thirst
	await _step(300)
	var dh: float = h0 - st.route.hunger
	check(dh > 0.5 and t0 - st.route.thirst > dh, "300 physics frames: both meters fall on their own (food -%.2f, water -%.2f)" % [dh, t0 - st.route.thirst])
	# loading does not deplete
	scene.save_game("manual")
	var saved_h: float = st.route.hunger
	var saved_t: float = st.route.thirst
	scene.load_game()
	var ls: GameState1B = scene.state
	check(absf(ls.route.hunger - saved_h) < 0.01 and absf(ls.route.thirst - saved_t) < 0.01, "load: meters equal the saved values (no depletion while loading)")
	await _step(2)
	check(ls.route.hunger >= saved_h - 0.05, "the first frames after loading cost one frame of time only (%.3f vs saved %.3f)" % [ls.route.hunger, saved_h])
	# legacy-style save: started=false on disk (never gathered): activates on play, drains from the saved values
	scene.state.route.started = false
	scene.save_game("manual")
	scene.load_game()
	check(not scene.state.route.started, "FIXTURE: a legacy save with started=false loads as saved (no hidden change while loading)")
	await _step(3)
	check(scene.state.route.started, "...and survival activates as soon as play runs")


func _efficiency_module() -> void:
	var st: GameState1B = scene.state
	var g: GuardianProgression4R = st.guardian4r
	g.equipped_modules.clear()
	st.flashlight_on = true
	scene.player.set_flashlight(true)
	st.flashlight_charge = 40.0
	st.bag.add("battery", 0)
	var c0: float = st.flashlight_charge
	await _step(120)
	var base_drain: float = c0 - st.flashlight_charge
	g.equipped_modules.clear()
	st.bag.add("mod_efficiency", 1)
	var r: Dictionary = g.equip_module("mod_efficiency", st.bag, st.locker)   # PRODUCTION: the Guardian Arsenal "Equip" button
	check(bool(r.get("ok", false)) and g.equipped_modules == ["mod_efficiency"], "Efficiency Module equipped through the Arsenal call")
	var charge_at_equip: float = st.flashlight_charge
	await _step(2)
	var c1: float = st.flashlight_charge
	await _step(120)
	var mod_drain: float = c1 - st.flashlight_charge
	check(base_drain > 1.0 and absf(mod_drain / base_drain - 0.75) < 0.04, "same light time: drain with the module is 75%% of the drain without (%.3f vs %.3f, ratio %.3f)" % [mod_drain, base_drain, mod_drain / base_drain])
	var r2: Dictionary = g.equip_module("mod_efficiency", st.bag, st.locker)
	check(not bool(r2.get("ok", true)) and g.equipped_modules.size() == 1, "the same module cannot be equipped twice (no stacking)")
	# equip / unequip never changes the charge
	st.flashlight_on = false
	scene.player.set_flashlight(false)
	st.flashlight_charge = 17.5
	g.unequip_module("mod_efficiency", st.bag, st.locker)
	check(st.flashlight_charge == 17.5, "unequip keeps the charge exactly (%.3f)" % st.flashlight_charge)
	g.equip_module("mod_efficiency", st.bag, st.locker)
	check(st.flashlight_charge == 17.5 and st.bag.count("battery") == 0, "equip keeps the charge exactly and spends no cell")
	# save / load keeps module and charge
	st.flashlight_charge = 9.25
	scene.save_game("manual")
	scene.load_game()
	await _step(2)
	var ls: GameState1B = scene.state
	check(ls.guardian4r.equipped_modules == ["mod_efficiency"] and absf(ls.flashlight_charge - 9.25) < 0.05, "save and load: module still equipped once, charge %.2f" % ls.flashlight_charge)
	# scene transition does not regenerate charge
	var before: float = ls.flashlight_charge
	scene.state.location = "planet"
	scene.cave_ctl.enter_cave()
	await _step(3)
	scene.cave_ctl.exit_cave()
	await _step(3)
	check(ls.flashlight_charge <= before + 0.0001, "cave round trip does not recharge the lamp (%.3f -> %.3f)" % [before, ls.flashlight_charge])
	# depletion to zero reports EMPTY and the lamp goes out
	ls.flashlight_on = true
	scene.player.set_flashlight(true)
	ls.flashlight_charge = 1.0
	await _step(120)
	check(ls.flashlight_charge == 0.0 and not ls.flashlight_on, "no cell: the lamp runs dry after ~1.33 s of light and goes out (charge %.3f)" % ls.flashlight_charge)
	scene.hud.refresh(ls, scene.player, "", "", "")
	check(scene.hud._light_label.text.contains("EMPTY"), "HUD shows EMPTY for the real charge (%s)" % scene.hud._light_label.text)
	ls.flashlight_charge = 2.0
	scene.hud.refresh(ls, scene.player, "", "", "")
	check(scene.hud._light_label.text.contains("LOW"), "HUD LOW follows the real seconds left (2.0 charge = %.2f s with the module: %s)" % [ls.lamp_seconds_left(), scene.hud._light_label.text])
	ls.guardian4r.equipped_modules.clear()



func _go_ship(pos_off := Vector3.ZERO) -> void:
	scene.state.location = "ship"
	scene.player.teleport_to(scene.clone_bay.global_position + pos_off)
	await _step(6)


func _ship_rest() -> void:
	var st: GameState1B = scene.state
	scene.state.guardian4r.equipped_modules.clear()
	await _go_ship()
	st.route.hunger = 80.0
	st.route.thirst = 70.0
	_set_hp(2)
	scene._hurt_left = 0.0
	scene.beacon_ctl._hurt_at_ms = -100000
	await _step(30)
	check(scene.player.hp == 2, "being on the ship does not heal (%s)" % _hp())
	# walking off the ship and back does not heal either
	scene.player.teleport_to(Vector3(0.0, 0.1, 30.0))
	await _step(10)
	await _go_ship()
	check(scene.player.hp == 2, "leaving and boarding the ship again does not heal (%s)" % _hp())
	scene._update_interaction()
	check(scene.interact_target != null and scene.interact_target.kind == "ship_rest", "the Clone Bay offers [E] rest: '%s'" % scene._prompt_text())
	var bag_total: int = st.bag.total() + st.locker.total()
	scene.sim_press(&"interact")   # PRODUCTION: the E key
	await _step(2)
	check(scene.ship_rest.resting, "E at the Clone Bay starts resting")
	scene.sim_press(&"interact")
	await _step(2)
	check(not scene.ship_rest.resting, "E again stops it")
	scene.sim_press(&"interact")
	await _step(2)
	var h_start: float = st.route.hunger
	await _step(300)
	check(scene.player.hp == 2, "5 s later: still 2 HP (+1 only every 6 s of simulation time) (%s)" % _hp())
	await _step(80)
	check(scene.player.hp == 3 and scene.state.hp == 3, "after ~6 s of physics time: +1 HP (%s)" % _hp())
	# a menu freezes the rest, closing it resumes (no duplicated timer)
	scene.menu_ui.open("main")
	await _step(600)
	check(scene.player.hp == 3 and scene.ship_rest.resting, "menu open for 10 s: no progress and the rest is kept (%s)" % _hp())
	scene.menu_ui.close()
	await _step(780)
	check(scene.player.hp == 5 and not scene.ship_rest.resting, "rest runs to effective Max HP and stops by itself (%s)" % _hp())
	check(st.route.hunger < h_start, "hunger kept running while resting (%.2f -> %.2f): resting costs time, not items" % [h_start, st.route.hunger])
	check(st.bag.total() + st.locker.total() == bag_total, "no item or resource was consumed by resting")
	scene.sim_press(&"interact")
	await _step(2)
	check(not scene.ship_rest.resting and scene.player.hp == 5, "at full HP E refuses (%s)" % scene.ship_rest.last_refusal)
	# Max HP is the cap, not 5: with Titan armour (Max 10) it continues past 5
	_wear("titan_guard_armor")
	await _step(2)
	_set_hp(9)
	scene.sim_press(&"interact")
	await _step(400)
	check(scene.player.hp == 10 and scene.player.max_hp == 10, "effective Max HP 10 is the cap (%s)" % _hp())
	_wear("")
	await _step(2)
	# interruptions
	_set_hp(2)
	scene.sim_press(&"interact")
	await _step(2)
	scene.player.take_hit(1)
	await _step(3)
	check(not scene.ship_rest.resting and scene.player.hp == 1, "damage ends the rest (%s)" % _hp())
	_set_hp(2)
	scene._hurt_left = 0.0
	scene.beacon_ctl._hurt_at_ms = -100000
	await _step(3)
	scene.sim_press(&"interact")
	await _step(2)
	check(scene.ship_rest.resting, "rest can start again once nothing is hurting")
	scene.player.teleport_to(scene.clone_bay.global_position + Vector3(0.0, 0.0, -2.0))
	await _step(3)
	check(not scene.ship_rest.resting, "moving away ends the rest")
	# refusals: combat, raid, outside, downed. FIXTURE: the danger flag is set directly; the real consumers are read.
	await _go_ship()
	_set_hp(2)
	scene._hurt_left = 4.0
	check(scene.ship_rest.refusal().contains("hurt"), "refused right after taking damage (%s)" % scene.ship_rest.refusal())
	scene._hurt_left = 0.0
	st.defense.raid = {"phase": "ASSAULT", "ms": 0, "wave": 1, "raiders": [], "anchor": [0.0, 0.0, 0.0], "number": 1, "result": ""}
	check(scene.ship_rest.refusal().contains("raid"), "refused during a raid (%s) (FIXTURE: raid phase set directly)" % scene.ship_rest.refusal())
	st.defense.raid = DefenseState._idle_raid()
	scene.player.teleport_to(Vector3(0.0, 0.1, 30.0))
	st.location = "planet"
	check(scene.ship_rest.refusal().contains("aboard the ship"), "refused outside the ship (%s)" % scene.ship_rest.refusal())
	await _go_ship()
	scene.player.take_hit(99)
	check(scene.ship_rest.refusal().contains("down") and not scene.ship_rest.start(), "refused while down: no revival outside the respawn")
	await _step(150)
	check(scene.player.hp == scene.player.max_hp, "the legitimate respawn still restores full HP (%s)" % _hp())
	# reload: nothing repeats
	await _go_ship()
	_set_hp(2)
	scene._hurt_left = 0.0
	scene.beacon_ctl._hurt_at_ms = -100000
	await _step(3)
	scene.sim_press(&"interact")
	await _step(200)
	scene.save_game("manual")
	var hp_saved: int = scene.player.hp
	scene.load_game()
	await _step(3)
	check(not scene.ship_rest.resting and scene.player.hp == hp_saved, "reload: no rest in progress and no free recovery (%s)" % _hp())
	await _step(500)
	check(scene.player.hp == hp_saved, "...and nothing heals afterwards (%s)" % _hp())


func _menu_policy() -> void:
	var st: GameState1B = scene.state
	st.guardian4r.equipped_modules.clear()
	await _go_ship()
	_set_hp(scene.player.max_hp)
	st.route.hunger = 90.0
	st.route.thirst = 90.0
	st.flashlight_on = true
	scene.player.set_flashlight(true)
	st.flashlight_charge = 30.0
	var t0: float = st.game_time_ms
	var rows := {}
	# Esc menu = explicit pause
	scene.menu_ui.open("main")
	await _step(90)
	rows["esc_menu"] = {"hunger": st.route.hunger, "lamp": st.flashlight_charge, "time": st.game_time_ms}
	check(st.route.hunger == 90.0 and st.route.thirst == 90.0 and st.flashlight_charge == 30.0 and st.game_time_ms == t0,
		"Esc menu open 90 frames: hunger, thirst, lamp and the game clock are frozen")
	check(scene.player.movement_locked and scene.combat_paused() and scene.explicit_pause(), "Esc menu: movement locked, Guardian fights frozen, explicit pause")
	# nested / rapid toggling
	for i in 25:
		scene.menu_ui.toggle()
		await physics_frame
	scene.menu_ui.close()
	await _step(3)
	check(not scene.menu_ui.is_open and not scene.player.movement_locked, "25 rapid toggles end closed with movement free")
	# held input while closing: no stuck movement
	scene.player.sim_move = Vector2(0.0, 0.0)
	var p0: Vector3 = scene.player.global_position
	await _step(2)
	scene.player.use_sim_input = true
	scene.player.sim_move = Vector2(1.0, 0.0)
	await _step(20)
	check(scene.player.global_position.distance_to(p0) > 0.3, "after the menu is closed the explorer moves again (%.2f m)" % scene.player.global_position.distance_to(p0))
	scene.player.sim_move = Vector2.ZERO
	await _step(10)
	scene.player.use_sim_input = false
	# saving while the menu is open works and time does not advance
	scene.menu_ui.open("main")
	var h_before: float = st.route.hunger
	var saved: bool = scene.save_game("manual")
	await _step(5)
	check(saved and st.route.hunger == h_before, "save while the menu is open: saved, meters unchanged")
	scene.menu_ui.close()
	await _step(2)
	# focus lost
	scene.focus_lost = true
	var h_f: float = st.route.hunger
	await _step(30)
	check(st.route.hunger == h_f, "window focus lost: the rules layer is frozen")
	scene.focus_lost = false
	await _step(30)
	check(st.route.hunger < h_f, "focus back: time runs again")
	# Star map
	var h_m: float = st.route.hunger
	scene.phase2b.open_map()
	await _step(30)
	check(st.route.hunger == h_m and scene.explicit_pause(), "Star Map open: frozen")
	scene.phase2b.close_map()
	await _step(2)
	# Inventory [I]: not a global pause (documented): drains, but blocks movement, attacks and freezes Guardian fights
	var h_i: float = st.route.hunger
	scene.phase4j_ui.open_panel("inventory")
	await _step(60)
	check(st.route.hunger < h_i and scene.player.ui_modal_open and scene.combat_paused() and not scene.explicit_pause(),
		"Inventory [I]: time runs, input blocked, Guardian fights frozen (documented policy, not a global pause)")
	scene.phase4j_ui.close()
	await _step(2)
	# load while the menu is open: the menu does not stay open over a freshly loaded world
	scene.menu_ui.open("main")
	scene.load_game()
	await _step(3)
	check(not (scene.menu_ui.is_open and not scene.player.movement_locked), "load while the menu is open: the explorer is never free while an interface is still open")
	scene.menu_ui.close()
	await _step(2)
	print("  MENU MATRIX (runtime): ", rows)


func _save_in_places() -> void:
	# SaveV3 in the three required places, isolated test file, partial HP, reload keeps place and HP exactly (never heals).
	scene.state.location = "planet"
	_set_hp(2)
	scene.cave_ctl.enter_cave()
	await _step(3)
	scene.save_game("manual")
	_set_hp(5)
	scene.load_game()
	await _step(4)
	check(scene.state.cave.in_cave and scene.player.hp == 2, "save inside the cave at 2 HP, reload: still in the cave with 2 HP (%s)" % _hp())
	scene.cave_ctl.exit_cave()
	await _step(3)
	# underwater: the Bioluminescent Wetlands pool, entered with [V]
	scene.player.teleport_to(Vector3(50.0, 0.1, -23.0))
	await _step(6)
	var dived: bool = scene.toggle_dive()   # PRODUCTION: [V]
	await _step(3)
	check(dived and scene.state.uw.diving, "[V] dives in the Wetlands pool")
	if dived:
		_set_hp(3)
		scene.save_game("manual")
		_set_hp(5)
		scene.load_game()
		await _step(6)
		check(scene.state.uw.diving and scene.player.hp == 3, "save underwater at 3 HP, reload: still diving with 3 HP (%s)" % _hp())
		scene.toggle_dive()
		await _step(3)
	# on the ship, after a legitimate recovery (rest), reload keeps the recovered HP and does not add more
	await _go_ship()
	_set_hp(4)
	scene.beacon_ctl._hurt_at_ms = -100000   # FIXTURE: the HP set above is not damage (the Beacon combat hold is wall-clock based)
	await _step(2)
	scene.sim_press(&"interact")
	await _step(400)
	var hp_now: int = scene.player.hp
	scene.save_game("manual")
	scene.load_game()
	await _step(4)
	check(hp_now == 5 and scene.player.hp == 5 and scene.state.location == "ship", "save on the ship after resting, reload: 5 HP, on the ship (%s)" % _hp())
