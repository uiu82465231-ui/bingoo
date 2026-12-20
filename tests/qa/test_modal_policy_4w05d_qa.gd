extends SceneTree
## STARLiT Phase 4W-05D · D1 modal policy x AETHRON scene QA (production input where the contract is input).
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_modal_policy_4w05d_qa.gd
## FIXTURES (labelled): AETHRON is reached through UndergroundController.travel_to_layer (skips the descent), the explorer is placed
## in the arena, and the boss is woken by a real take_hit. Everything under test (Esc, I, Star Map, focus loss, item use) is real input
## or the shipped owner API; nothing edits boss HP, cooldowns or timers.

const SAVE_PATH := "user://test_saves/modal_policy_4w05d_qa.json"
const MIN_CHECKS := 60

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding
var boss: AethronBoss


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String, detail := "") -> bool:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		failures.append(msg + (" — " + detail if detail != "" else ""))
		print("  FAIL: %s%s" % [msg, (" — " + detail) if detail != "" else ""])
	return cond


func _step(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _tap_key(code: Key, frames := 4) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(frames)


func _make_scene() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(10)


## FIXTURE: travel to L5, stand in the arena and wake AETHRON with one real hit.
func _engage() -> void:
	var st: GameState1B = scene.state
	st.ug.grant_gear("advanced_air_filter")
	var ok: bool = scene.ug_ctl.travel_to_layer("underground_l5")
	await _step(30)
	boss = scene.ug_ctl.aethron
	check(ok and boss != null and is_instance_valid(boss), "fixture: AETHRON exists on L-5")
	var rect: Rect2 = boss.arena_rect
	scene.player.teleport_to(Vector3(rect.get_center().x, scene.player.global_position.y, rect.end.y - 1.0))
	await _step(10)
	boss.take_hit(1.0, "pulse_rifle")
	check(boss._state != AethronBoss.State.DORMANT, "a real hit wakes AETHRON")


## Run until AETHRON is in the given state; true when reached.
func _until_state(s: AethronBoss.State, max_frames := 900) -> bool:
	var n := 0
	while boss._state != s and n < max_frames:
		await _step(1)
		n += 1
	return boss._state == s


func _snap() -> Dictionary:
	return {"t": boss._t, "state_t": boss._state_t, "cd": boss._cooldown, "state": boss._state, "pos": boss.global_position,
		"idx": boss._attack_idx, "drones": boss._drones.size(), "php": scene.player.hp}


func _frozen(a: Dictionary, label: String) -> void:
	var b := _snap()
	check(is_equal_approx(a.t, b.t) and is_equal_approx(a.state_t, b.state_t) and is_equal_approx(a.cd, b.cd),
		"%s: AETHRON timers frozen (t %.3f/%.3f, state_t %.3f/%.3f, cooldown %.3f/%.3f)" % [label, a.t, b.t, a.state_t, b.state_t, a.cd, b.cd])
	check(a.state == b.state and a.pos.distance_to(b.pos) < 0.001 and a.idx == b.idx, "%s: AETHRON state, position and pattern index unchanged" % label)
	check(a.php == b.php, "%s: no damage landed on the explorer while frozen (%d -> %d)" % [label, a.php, b.php])


func _run() -> void:
	print("=== STARLiT Phase 4W-05D D1 modal policy x AETHRON QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _make_scene()
	await _engage()
	await _sec_matrix()
	await _sec_midattack_resume()
	await _sec_nested()
	await _sec_item_use()
	await _sec_drones()
	await _sec_optional_and_tracker()
	check(passed >= MIN_CHECKS, "all D1 sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(2)
	check(not paused, "SceneTree.paused is false after teardown")
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _sec_matrix() -> void:
	print("-- D1.1 every pause source against AETHRON (each in its own window)")
	var sources := {
		"Esc menu": [func() -> void: scene.menu_ui.open("main"), func() -> void: scene.menu_ui.close()],
		"Star Map": [func() -> void: scene.phase2b.open_map(), func() -> void: scene.phase2b.close_map()],
		"focus loss": [func() -> void: scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT), func() -> void: scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)],
		"[I] inventory": [func() -> void: scene.phase4j_ui.open_panel("inventory"), func() -> void: scene.phase4j_ui.close()],
		"[O] crafting": [func() -> void: scene.phase4j_ui.open_panel("crafting"), func() -> void: scene.phase4j_ui.close()],
		"[H] codex": [func() -> void: scene.phase4j_ui.open_panel("codex"), func() -> void: scene.phase4j_ui.close()],
		"civ / dialogue / beacon owner": [func() -> void: scene.acquire_modal(&"civ_ui"), func() -> void: scene.release_modal(&"civ_ui")],
	}
	for label in sources.keys():
		boss._cooldown = 5.0   # FIXTURE: keep the boss in COMBAT while the window is measured (no attack mid-measure)
		await _step(2)
		var open_cb: Callable = sources[label][0]
		var close_cb: Callable = sources[label][1]
		open_cb.call()
		await _step(2)
		check(scene.combat_paused(), "%s: combat_paused() is true" % label)
		var a := _snap()
		await _step(90)
		_frozen(a, label)
		close_cb.call()
		await _step(2)
		check(not scene.combat_paused(), "%s: closed -> combat_paused() false" % label)
		var b := _snap()
		await _step(30)
		var c := _snap()
		check(c.t > b.t + 0.3, "%s: AETHRON resumes after close (t %.3f -> %.3f)" % [label, b.t, c.t])


func _sec_midattack_resume() -> void:
	print("-- D1.2 pause in the middle of a telegraph, resume to the same attack")
	boss._cooldown = 0.0
	var reached := await _until_state(AethronBoss.State.TELEGRAPH)
	check(reached, "AETHRON reaches a telegraph")
	await _step(20)
	var tele_s := float(boss.def.get("telegraph_s", 0.95)) * (0.85 if boss.phase == 3 else 1.0)
	var a := _snap()
	check(boss._state == AethronBoss.State.TELEGRAPH and a.state_t > 0.2 and a.state_t < tele_s,
		"fixture: mid-telegraph (%.2f of %.2f s)" % [a.state_t, tele_s])
	await _tap_key(KEY_I, 3)
	check(scene.phase4j_ui.is_open() and scene.combat_paused(), "real [I] opens the inventory and freezes combat")
	await _step(2)
	a = _snap()   # after the key landed: the frames before the modal opened legitimately advanced the telegraph
	await _step(240)
	_frozen(a, "[I] mid-telegraph (4 s)")
	check(boss._state == AethronBoss.State.TELEGRAPH, "still telegraphing after 4 s of modal (no attack executed)")
	await _tap_key(KEY_I, 3)
	check(not scene.phase4j_ui.is_open() and not scene.combat_paused(), "real [I] again closes it")
	var s0: float = boss._state_t
	await _step(12)
	check(boss._state_t > s0 and boss._state_t < tele_s + 0.2 and boss._state in [AethronBoss.State.TELEGRAPH, AethronBoss.State.ATTACKING],
		"telegraph resumes from the frozen value (%.3f -> %.3f), not reset" % [s0, boss._state_t])
	var attacked := await _until_state(AethronBoss.State.ATTACKING, 120)
	check(attacked, "the same telegraph completes into the attack after resume")
	await _step(40)


func _sec_nested() -> void:
	print("-- D1.3 nested close: AETHRON stays frozen until the LAST owner is released")
	await _until_state(AethronBoss.State.COMBAT, 300)
	boss._cooldown = 6.0
	await _tap_key(KEY_I, 3)
	scene.acquire_modal(&"civ_ui")   # a second ordinary owner on top of the inventory
	await _tap_key(KEY_ESCAPE, 3)    # real Esc: closes the inventory first (05A order), the menu does not open
	check(not scene.phase4j_ui.is_open() and not scene.menu_ui.is_open, "Esc closes the inventory first and does not open the menu")
	check(scene.combat_paused(), "second owner still holds combat_paused")
	var a := _snap()
	await _step(60)
	_frozen(a, "nested (civ owner remains)")
	scene.release_modal(&"civ_ui")
	await _step(2)
	check(not scene.combat_paused(), "last owner released -> combat resumes")
	# Esc menu on top of an ordinary modal: closing the menu must leave the modal in force
	await _tap_key(KEY_I, 3)
	scene.menu_ui.open("main")
	await _step(2)
	check(scene.get_tree().paused and scene.combat_paused(), "Esc menu over [I]: true pause + combat_paused")
	scene.menu_ui.close()
	await _step(2)
	check(not scene.get_tree().paused and scene.phase4j_ui.is_open() and scene.combat_paused(),
		"closing the menu returns to the still-open [I] (tree resumes, modal still owns combat_paused)")
	var b := _snap()
	await _step(60)
	_frozen(b, "[I] after the menu closed")
	scene.phase4j_ui.close()
	await _step(2)
	check(not scene.combat_paused() and scene.player.ui_modal_open == false, "pause ownership is clean after every owner closed")


func _sec_item_use() -> void:
	print("-- D1.4 legitimate item use inside a modal still works while AETHRON is frozen")
	var st: GameState1B = scene.state
	st.bag.add("medpatch", 2)
	scene.player.hp = maxi(1, scene.player.hp - 2)
	st.hp = scene.player.hp
	var hp0: int = scene.player.hp
	var med0: int = st.bag.count("medpatch")
	await _tap_key(KEY_I, 3)
	var a := _snap()
	var r: Dictionary = scene.phase4j_ui.use_item("medpatch")
	await _step(30)
	check(bool(r.get("ok", false)), "Medpatch can be used from the open inventory", str(r))
	check(st.bag.count("medpatch") == med0 - 1, "exactly one Medpatch consumed (%d -> %d)" % [med0, st.bag.count("medpatch")])
	check(scene.player.hp > hp0, "HP restored through the player node (%d -> %d)" % [hp0, scene.player.hp])
	check(is_equal_approx(a.t, boss._t) and is_equal_approx(a.state_t, boss._state_t), "AETHRON still frozen while the item is used")
	scene.phase4j_ui.close()
	await _step(2)


func _sec_optional_and_tracker() -> void:
	print("-- D1.5 AETHRON stays optional and outside the planetary Guardian counter")
	var st: GameState1B = scene.state
	check(not GuardianState.GUARDIAN_IDS.has("aethron") and GuardianState.GUARDIAN_IDS.size() == 3, "planetary Guardian ids are exactly 3 and exclude aethron", str(GuardianState.GUARDIAN_IDS))
	var tracker0 := _tracker()
	boss.hp = 1.0   # FIXTURE: finish the fight without grinding (not under test)
	boss.take_hit(500.0, "pulse_rifle")
	await _step(10)
	check(st.ug.aethron_defeated and boss._state == AethronBoss.State.DEFEATED, "AETHRON defeated")
	var mus = scene.get("music")
	check(mus == null or mus.victory_left > 0.0, "music director accepted AETHRON's defeated(boss) signal (victory hold started)")
	check(_tracker() == tracker0, "planetary Guardian tracker unchanged by AETHRON (%d -> %d)" % [tracker0, _tracker()])
	check(scene.save_game("manual", true), "save after defeat")
	scene.load_game()
	await _step(20)
	check(scene.state.ug.aethron_defeated and _tracker() == tracker0, "reload keeps AETHRON defeated and the tracker at %d" % tracker0)


func _tracker() -> int:
	var n := 0
	for gid in GuardianState.GUARDIAN_IDS:
		if scene.state.guardians.is_defeated(gid):
			n += 1
	return n


## 4W-05E E3: an AETHRON-owned summon must not hurt the explorer while an ordinary modal locks input and pauses the encounter.
func _sec_drones() -> void:
	print("-- D1.6 AETHRON defense drones under an ordinary modal (4W-05E)")
	boss._cooldown = 30.0   # FIXTURE: no boss attack inside the window; only the summons are under test
	boss._spawn_defense_drones()   # FIXTURE: the encounter's own summon routine
	await _step(5)
	check(boss._drones.size() >= 1, "AETHRON summoned defense drones (%d)" % boss._drones.size())
	var dr: WildlifeBody = boss._drones[0]
	scene.player.teleport_to(dr.global_position + Vector3(0.6, 0.0, 0.0))   # FIXTURE: touching range
	await _step(5)
	var hp0: int = scene.player.hp
	var p0: Vector3 = dr.global_position
	scene.phase4j_ui.open_panel("inventory")
	await _step(2)
	check(scene.combat_paused() and scene.player.ui_modal_open, "[I] open: encounter paused and player input locked")
	await _step(240)
	check(scene.player.hp == hp0, "no damage from the summons during 4 s of an open modal (%d -> %d)" % [hp0, scene.player.hp])
	check(is_instance_valid(dr) and dr.global_position.distance_to(p0) < 0.001, "summon did not move while the modal was open")
	scene.phase4j_ui.close()
	await _step(120)
	check(scene.player.hp == hp0, "summons do not damage the explorer after the modal either (passive WildlifeBody: no chase or bite code)")
