extends SceneTree
## STARLiT Phase 4W-05E E3 · OreNode mining x mod_mining through the real [E] key.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_ore_mining_4w05e_qa.gd
## FIXTURES (labelled): the explorer is placed 1.3 m from an ore node, the module is granted + equipped through the shipped
## Guardian module API, ore charges are refilled between swings. [E] and the interrupting WASD key are real input events.

const SAVE_PATH := "user://test_saves/ore_mining_4w05e_qa.json"
const MIN_CHECKS := 19

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding
var st: GameState1B
var ore: OreNode
var findings := {}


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


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _tap(code: Key, frames := 3) -> void:
	_key(code, true)
	await _step(frames)
	_key(code, false)
	await _step(1)


func _g() -> GuardianProgression4R:
	return st.guardian4r


func _run() -> void:
	print("=== STARLiT Phase 4W-05E E3 OreNode x mod_mining QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(15)
	st = scene.state
	if not check(_pick_ore(), "fixture: a reachable ore node exists"):
		return _finish()
	await _sec_timing()
	await _sec_interrupt()
	await _sec_completion_once()
	_finish()


func _finish() -> void:
	check(passed >= MIN_CHECKS, "all E3 ore sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	scene.queue_free()
	SaveService.new(SAVE_PATH).delete_save()
	print("FINDINGS " + JSON.stringify(findings))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _pick_ore() -> bool:
	for n in scene.get_tree().get_nodes_in_group("ore_nodes"):
		var o := n as OreNode
		if o != null and o.visible and st.ore_charges.has(o.target_id):
			ore = o
			return true
	return false


## Stand 1.3 m south of the ore with a full charge count and an empty-enough bag.
func _stand() -> void:
	st.ore_charges[ore.target_id] = 3   # FIXTURE: refill
	scene.player.teleport_to(ore.global_position + Vector3(0.0, 0.0, 1.3))
	await _step(8)


## Press the real E key and measure gameplay time (physics frames at 60 Hz) to the strike and to the end of the swing.
func _swing() -> Dictionary:
	await _stand()
	var bag0: int = st.bag.count(ore.item_id)
	var ch0: int = int(st.ore_charges[ore.target_id])
	await _tap(KEY_E, 2)
	var started: bool = scene.mining != null
	var hit_ms := -1.0
	var end_ms := -1.0
	if started:
		hit_ms = scene.mining.hit_ms
		end_ms = scene.mining.total_ms
	var frames := 0
	var hit_frame := -1
	while scene.mining != null and frames < 240:
		await _step(1)
		frames += 1
		if hit_frame < 0 and st.bag.count(ore.item_id) > bag0:
			hit_frame = frames
	await _step(2)
	return {"started": started, "hit_ms": hit_ms, "total_ms": end_ms, "frames": frames, "hit_frame": hit_frame,
		"got": st.bag.count(ore.item_id) - bag0, "charges_used": ch0 - int(st.ore_charges[ore.target_id])}


func _sec_timing() -> void:
	print("-- E3.1 swing time off / on")
	var off := await _swing()
	check(bool(off.started), "[E] starts a swing on the ore node", str(off))
	check(int(off.got) == 1 and int(off.charges_used) == 1, "one swing grants exactly 1 ore and uses 1 charge (got %d, charges %d)" % [off.got, off.charges_used])
	check(is_equal_approx(float(off.total_ms), 510.0) and is_equal_approx(float(off.hit_ms), 250.0), "without a module the swing is the tuned 250 / 510 ms", str(off))
	st.bag.add("mod_mining", 1)
	var ok: bool = bool(_g().equip_module("mod_mining", st.bag, st.locker).ok)
	check(ok and is_equal_approx(_g().mining_speed_mult(), 1.3), "mod_mining equipped, rule mining_speed_mult 1.30")
	var on := await _swing()
	check(bool(on.started) and int(on.got) == 1, "with the module the swing still grants exactly 1 ore", str(on))
	var ratio_hit := float(off.hit_ms) / maxf(1.0, float(on.hit_ms))
	var ratio_total := float(off.total_ms) / maxf(1.0, float(on.total_ms))
	check(absf(ratio_total - 1.3) < 0.03, "swing time with mod_mining: %.0f ms vs %.0f ms (x%.3f, advertised +30%%)" % [on.total_ms, off.total_ms, ratio_total])
	check(absf(ratio_hit - 1.3) < 0.05, "strike time scales too: %.0f ms vs %.0f ms (x%.3f)" % [on.hit_ms, off.hit_ms, ratio_hit])
	check(int(on.frames) < int(off.frames), "measured in gameplay frames: %d frames with the module, %d without" % [on.frames, off.frames])
	findings["swing"] = {"off": off, "on": on, "ratio_total": ratio_total, "ratio_hit": ratio_hit}


func _sec_interrupt() -> void:
	print("-- E3.2 an interrupted swing grants nothing (module on)")
	await _stand()
	var bag0: int = st.bag.count(ore.item_id)
	var ch0: int = int(st.ore_charges[ore.target_id])
	await _tap(KEY_E, 2)
	check(scene.mining != null, "swing started")
	_key(KEY_D, true)   # real WASD while the strike is still pending
	await _step(6)
	_key(KEY_D, false)
	await _step(3)
	check(scene.mining == null, "moving cancels the swing before the strike")
	check(st.bag.count(ore.item_id) == bag0, "no ore granted by the interrupted swing (%d -> %d)" % [bag0, st.bag.count(ore.item_id)])
	check(int(st.ore_charges[ore.target_id]) == ch0, "no node charge consumed by the interrupted swing")
	await _step(30)
	check(st.bag.count(ore.item_id) == bag0, "nothing is granted late either")


func _sec_completion_once() -> void:
	print("-- E3.3 a completed swing grants ore exactly once (module on)")
	for i in range(3):
		var r := await _swing()
		check(bool(r.started) and int(r.got) == 1 and int(r.charges_used) == 1, "swing %d: exactly +1 ore, 1 charge (got %d / %d)" % [i + 1, r.got, r.charges_used], str(r))
	_g().unequip_module("mod_mining", st.bag, st.locker)
	check(is_equal_approx(_g().mining_speed_mult(), 1.0), "module removed: back to x1.00")
	var back := await _swing()
	check(is_equal_approx(float(back.total_ms), 510.0), "after unequip the swing is 510 ms again", str(back))
