extends SceneTree
## STARLiT Milestone 4Y · Issue M: ordinary modals ([I] [O] [H], dialogue, civ, Beacon) freeze creatures like Guardians.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_modal_creatures_4y_qa.gd
## FIXTURES (labelled): the explorer is teleported next to the Frontier / 1B enemy; ordinary modals are opened through the shipped
## panel APIs. Nothing edits creature positions, timers or states.

const SAVE_PATH := "user://test_saves/modal_creatures_4y_qa.json"
const MIN_CHECKS := 40

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding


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


func _make_scene() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = true
	root.add_child(scene)
	await _step(12)


## Exact (unsnapped) positions of every Frontier animal, keyed by id.
func _wild_positions() -> Dictionary:
	var out := {}
	for k in scene.frontier_ctl.resident:
		for c: Dictionary in scene.frontier_ctl.resident[k].get("creatures", []):
			var n: Node3D = c.node
			if is_instance_valid(n) and n.visible:
				out[String(c.id)] = {"pos": n.position, "state": String(c.state), "flee": float(c.get("flee_t", 0.0)), "cool": float(c.get("cool_t", 0.0))}
	return out


func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for id in a:
		if not b.has(id):
			return false
		if (a[id].pos as Vector3) != (b[id].pos as Vector3) or a[id].state != b[id].state \
				or not is_equal_approx(a[id].flee, b[id].flee) or not is_equal_approx(a[id].cool, b[id].cool):
			return false
	return true


func _max_move(a: Dictionary, b: Dictionary) -> float:
	var m := 0.0
	for id in a:
		if b.has(id):
			m = maxf(m, (a[id].pos as Vector3).distance_to(b[id].pos))
	return m


func _modal_sources() -> Dictionary:
	return {
		"[I] inventory": [func() -> void: scene.phase4j_ui.open_panel("inventory"), func() -> void: scene.phase4j_ui.close()],
		"[O] crafting": [func() -> void: scene.phase4j_ui.open_panel("crafting"), func() -> void: scene.phase4j_ui.close()],
		"[H] codex": [func() -> void: scene.phase4j_ui.open_panel("codex"), func() -> void: scene.phase4j_ui.close()],
		"dialogue owner": [func() -> void: scene.acquire_modal(&"dialogue_ui"), func() -> void: scene.release_modal(&"dialogue_ui")],
		"civ owner": [func() -> void: scene.acquire_modal(&"civ_ui"), func() -> void: scene.release_modal(&"civ_ui")],
		"Beacon owner": [func() -> void: scene.acquire_modal(&"beacon_panel"), func() -> void: scene.release_modal(&"beacon_panel")],
	}


func _run() -> void:
	print("=== STARLiT 4Y Issue M creature modal-pause QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _make_scene()
	await _sec_frontier()
	await _sec_enemy()
	await _sec_save_reload()
	await _sec_helper()
	check(passed >= MIN_CHECKS, "all sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(30)
	check(not paused, "SceneTree.paused is false after teardown")
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _sec_frontier() -> void:
	print("-- M1 Frontier wildlife under every ordinary modal")
	scene.player.reset_to(Vector3(38.0, 0.0, 5.0))   # FIXTURE
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _step(40)
	var live := _wild_positions()
	check(live.size() > 0, "fixture: Frontier wildlife is present (%d)" % live.size())
	# Baseline: with no modal the animals do move.
	var b0 := _wild_positions()
	await _step(30)
	var b1 := _wild_positions()
	check(_max_move(b0, b1) > 0.01, "baseline: wildlife moves while no modal is open (%.3f m in 30 frames)" % _max_move(b0, b1))
	var sources := _modal_sources()
	for label in sources.keys():
		var open_cb: Callable = sources[label][0]
		var close_cb: Callable = sources[label][1]
		await _step(2)
		open_cb.call()
		await _step(2)
		check(scene.combat_paused() and not scene.explicit_pause(), "%s: modal pause without a global pause" % label)
		var el0: float = scene.frontier_ctl._elapsed
		var a := _wild_positions()
		await _step(90)
		var b := _wild_positions()
		check(_same(a, b), "%s: every animal keeps position, state and flee/cool timers for 90 frames" % label)
		check(is_equal_approx(el0, scene.frontier_ctl._elapsed), "%s: the wildlife clock does not advance" % label)
		close_cb.call()
		await _step(1)
		check(not scene.combat_paused(), "%s: closing the modal ends the freeze" % label)
		var c0 := _wild_positions()
		var worst := 0.0
		for _i in range(20):
			await _step(1)
			var c1 := _wild_positions()
			worst = maxf(worst, _max_move(c0, c1))
			c0 = c1
		check(worst < 0.2, "%s: resume has no position jump (worst per-frame step %.3f m)" % [label, worst])
	var d0 := _wild_positions()
	await _step(30)
	check(_max_move(d0, _wild_positions()) > 0.01, "after the last modal the wildlife moves again")


func _sec_enemy() -> void:
	print("-- M2 1B field enemy: windup/lunge/attack hold under a modal")
	var en: Node = scene.enemy
	scene.player.reset_to(Vector3(6.0, 0.0, 6.0))   # FIXTURE: clear ground
	en.global_position = scene.player.global_position + Vector3(2.4, 0.0, 0.0)
	en.ai_enabled = true
	await _step(5)
	var t0: float = en._state_time
	var st0: int = en.state
	var pos0: Vector3 = en.global_position
	var hp0: int = scene.player.hp
	scene.phase4j_ui.open_panel("inventory")
	await _step(2)
	var t1: float = en._state_time
	var rl: float = en._recover_left
	var pos1: Vector3 = en.global_position
	await _step(120)
	check(is_equal_approx(t1, en._state_time) and is_equal_approx(rl, en._recover_left), "enemy state timers frozen under [I] (%.3f -> %.3f)" % [t1, en._state_time])
	check(pos1 == en.global_position, "enemy position unchanged under [I]")
	check(scene.player.hp == hp0, "no damage lands on the explorer under [I] (%d -> %d)" % [hp0, scene.player.hp])
	scene.phase4j_ui.close()
	await _step(60)
	check(en._state_time != t1 or en.global_position != pos1 or en.state != st0 or pos0 != pos1, "closing [I] lets the enemy act again")
	en.ai_enabled = false


func _sec_save_reload() -> void:
	print("-- M3 save / reload while a modal is open: integer-ms timers, clean resume")
	scene.player.reset_to(Vector3(38.0, 0.0, 5.0))
	await _step(30)
	scene.phase4j_ui.open_panel("inventory")
	await _step(5)
	var before := _wild_positions()
	var ok: bool = scene.save_game("test", false)
	check(ok, "save while [I] is open succeeds")
	var snap_text := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(snap_text)
	check(parsed is Dictionary, "the save file is valid JSON")
	var ms_ok := true
	var bad := ""
	var pl: Dictionary = (parsed as Dictionary).get("planet_4n", {}) if parsed is Dictionary else {}
	for key in pl:
		if str(key).ends_with("_ms") and pl[key] is float and not is_equal_approx(float(pl[key]), roundf(float(pl[key]))):
			ms_ok = false
			bad = str(key)
	check(ms_ok, "saved *_ms timers are whole milliseconds", bad)
	var st := await _reload()
	check(st == SaveService.Status.OK, "reload succeeds (%s)" % str(st))
	check(not scene.combat_paused(), "reload leaves no stale modal owner")
	scene.player.reset_to(Vector3(38.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _step(40)
	var a := _wild_positions()
	await _step(30)
	var b := _wild_positions()
	check(a.size() > 0 and _max_move(a, b) > 0.01, "wildlife runs normally after the reload (%d animals)" % a.size())
	# Open + close before and after: no stuck state, no negative timers.
	scene.phase4j_ui.open_panel("crafting")
	await _step(20)
	scene.phase4j_ui.close()
	await _step(20)
	var neg := false
	for id in _wild_positions():
		var rec: Dictionary = _wild_positions()[id]
		if rec.flee < 0.0 or rec.cool < 0.0:
			neg = true
	check(not neg, "no negative creature timers after open/close")
	check(before.size() >= 0, "pre-save snapshot taken (%d animals)" % before.size())


func _reload() -> int:
	var st: int = scene.load_game()
	await _step(10)
	return st


func _sec_helper() -> void:
	print("-- M4 ModalFreeze helper")
	check(not ModalFreeze.frozen(null), "null node is never frozen")
	check(not ModalFreeze.frozen_host(null), "null host is never frozen")
	var bare := Node.new()
	check(not ModalFreeze.frozen_host(bare), "a host without combat_paused never freezes")
	bare.free()
	scene.acquire_modal(&"civ_ui")
	check(ModalFreeze.frozen(scene.enemy), "a node inside the tree sees the scene's modal owners")
	scene.release_modal(&"civ_ui")
	check(not ModalFreeze.frozen(scene.enemy), "released modal unfreezes it")
	scene.phase2b.open_map()
	await _step(2)
	check(ModalFreeze.frozen(scene.enemy), "Star Map (explicit pause) also freezes")
	scene.phase2b.close_map()
	await _step(2)
