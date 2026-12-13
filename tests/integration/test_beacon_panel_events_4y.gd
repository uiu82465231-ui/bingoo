extends "res://tests/integration/test_forest_landing.gd"
## 4Y: Beacon panel open / close event trail and input-timing behaviour. NATIVE timing emulation only (sim_press / Input.action_press in the
## real physics loop); it is NOT a Web reproduction. Findings it pins: the panel opens ONLY from the E interaction at an active beacon, a held or
## repeated E never reopens it behind a close, the modal owner is never stale, and every open / close leaves one bounded diagnostic event.

const B_SAVE := "user://test_saves/beacon_events_4y.json"
const A_POS := Vector3(6.0, 0.0, 17.0)
const B_POS := Vector3(48.0, 0.0, -6.0)

var bs: BeaconState4U
var ua := ""
var ub := ""


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = B_SAVE
	scene.saver = SaveService.new(B_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(40291)
	bs = scene.state.beacons4u
	await _setup()
	await _open_event()
	await _esc_close_event()
	await _held_e_across_close()
	await _repeated_e_while_open()
	await _same_tick_close_and_e()
	await _no_stale_owner_walk()
	await _stray_e_after_stuck_walk()
	await _ring_is_bounded()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _ctl() -> BeaconController4U:
	return scene.beacon_ctl


func _place_b(pos: Vector3) -> String:
	state.bag.add("ore_violet", 1)
	state.bag.add("crystal_fragment", 1)
	var r: Dictionary = state.s4s.place_utility("exploration_beacon", pos, "surface", state.bag, state.locker)
	t.check(bool(r.ok), "placed a beacon at %s" % pos)
	return String(r.get("uid", ""))


func _go_to(p: Vector3) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(8)


func _at(uid: String) -> void:
	await _go_to((bs.beacon(uid).pos as Vector3) + Vector3(0, 0, 1.3))


func _last() -> Dictionary:
	var ev: Array = _ctl().panel.events
	return ev[ev.size() - 1] as Dictionary if not ev.is_empty() else {}


func _total() -> int:
	return _ctl().panel.event_total


func _setup() -> void:
	ua = _place_b(A_POS)
	ub = _place_b(B_POS)
	_ctl().sync_visuals()
	await t.process_frame
	await _at(ua)
	await _press(&"interact")
	await _at(ub)
	await _press(&"interact")
	t.check(bs.is_active(ua) and bs.is_active(ub), "setup: both beacons activated through E")
	t.check(_total() == 0, "setup: activation (E on an inactive beacon) never opens the panel nor logs an event (%d)" % _total())


func _open_event() -> void:
	await _at(ua)
	t.check(scene._prompt_text().contains("Fast travel"), "at the active beacon the prompt is the fast-travel one", scene._prompt_text())
	await _press(&"interact")
	var e := _last()
	t.check(_ctl().panel.is_open() and _total() == 1 and String(e.kind) == "open" and String(e.source) == "interact_key" and String(e.uid) == ua,
		"E opens the panel and logs ONE event: kind=open source=interact_key uid=%s" % e.get("uid", "?"), str(e))
	t.check(e.owners_before == [] and e.owners_after == ["beacon_panel"], "the event records the modal owners before [] and after [beacon_panel]", str(e))
	t.check(String(e.target) == "exploration_beacon:" + ua and int(e.pf) > 0 and e.has("t_ms") and e.has("pos") and e.has("e_held") and e.has("pause"),
		"the event records target, physics frame, simulation time, position, E state and pause", str(e))
	t.check((e.pos as Array).size() == 3 and absf(float(e.pos[0]) - A_POS.x) < 1.6, "the recorded position is the explorer's (beside beacon A)", str(e.pos))
	var dbg: Dictionary = _ctl().debug()
	t.check(dbg.has("events") and dbg.event_total == 1 and (dbg.events as Array).size() == 1, "debug() exposes the trail for the Web telemetry")


func _esc_close_event() -> void:
	await _press(&"star_map_close")
	var e := _last()
	t.check(not _ctl().panel.is_open() and _total() == 2 and String(e.kind) == "close" and String(e.source) == "esc" and e.owners_before == ["beacon_panel"] and e.owners_after == [],
		"Esc closes it: one close event, source=esc, owners [beacon_panel] -> []", str(e))
	t.check(not player.ui_modal_open and scene.modal_owners().is_empty() and not scene.is_gameplay_input_blocked(), "after the close no modal owner is left and gameplay input is free")


func _held_e_across_close() -> void:
	await t.physics_frames(4)
	var n0 := _total()
	Input.action_press(&"interact")
	await t.physics_frames(3)
	t.check(_ctl().panel.is_open() and _total() == n0 + 1, "a real E press (action_press) opens the panel exactly once")
	await t.physics_frames(30)
	t.check(_total() == n0 + 1, "E kept held for 30 physics frames adds no event while open (%d)" % (_total() - n0))
	await _press(&"star_map_close")
	await t.physics_frames(30)
	t.check(not _ctl().panel.is_open() and _total() == n0 + 2, "Esc while E is STILL held closes it and it does NOT reopen over 30 frames (events +%d)" % (_total() - n0))
	Input.action_release(&"interact")
	await t.physics_frames(10)
	t.check(not _ctl().panel.is_open() and _total() == n0 + 2 and scene.modal_owners().is_empty(), "releasing E afterwards changes nothing")


func _repeated_e_while_open() -> void:
	await _press(&"interact")
	t.check(_ctl().panel.is_open(), "reopened for the repeated-key check")
	var n0 := _total()
	for _i in 5:
		scene.sim_press(&"interact")
		await t.physics_frame
		Input.action_press(&"interact")
		await t.physics_frame
		Input.action_release(&"interact")
		await t.physics_frame
	t.check(_ctl().panel.is_open() and _total() == n0, "5 repeated E presses (sim + real) while open add no event and keep exactly one panel (%d new)" % (_total() - n0))
	t.check(scene.modal_owners() == [&"beacon_panel"], "the modal owner set stays exactly [beacon_panel]", str(scene.modal_owners()))
	await _press(&"star_map_close")


func _same_tick_close_and_e() -> void:
	await t.physics_frames(4)
	await _press(&"interact")
	var n0 := _total()
	scene.sim_press(&"star_map_close")
	scene.sim_press(&"interact")
	await t.physics_frame
	await t.physics_frames(20)
	t.check(not _ctl().panel.is_open() and _total() == n0 + 1 and String(_last().source) == "esc",
		"Esc and E in the same physics tick: the panel consumes the tick, closes once and is NOT reopened by the pending E (%d new events)" % (_total() - n0))
	t.check(scene.modal_owners().is_empty() and not player.ui_modal_open, "no stale owner after the same-tick close")


func _no_stale_owner_walk() -> void:
	await _at(ua)
	var n0 := _total()
	var p0 := player.global_position
	player.sim_move = Vector2(1, 0)
	await t.physics_frames(45)
	player.sim_move = Vector2.ZERO
	await t.physics_frames(4)
	t.check(player.global_position.distance_to(p0) > 1.0 and not scene.is_gameplay_input_blocked(), "after closes the explorer walks freely (%.2f m)" % player.global_position.distance_to(p0))
	t.check(_total() == n0 and not _ctl().panel.is_open() and scene.modal_owners().is_empty(), "walking away produces no panel event and no modal owner")


func _stray_e_after_stuck_walk() -> void:
	# Emulates the Web harness bug: the walk makes no progress, then the script presses E anyway while standing beside an ACTIVE beacon.
	await _at(ua)
	var n0 := _total()
	player.sim_move = Vector2.ZERO
	await t.physics_frames(30)
	t.check(_total() == n0 and scene.modal_owners().is_empty(), "standing still beside the active beacon for 30 frames: no modal, no event")
	await _press(&"interact")
	var e := _last()
	t.check(_ctl().panel.is_open() and _total() == n0 + 1 and String(e.source) == "interact_key" and e.owners_after == ["beacon_panel"] and scene.is_gameplay_input_blocked(),
		"[native emulation of the CI failure] one stray E at the active beacon opens the panel and blocks gameplay: the panel is a CONSEQUENCE of an E, not of walking", str(e))
	await _press(&"star_map_close")


func _ring_is_bounded() -> void:
	for _i in 40:
		await _press(&"interact")
		await _press(&"star_map_close")
	var p: BeaconTravelPanel = _ctl().panel
	t.check(p.events.size() <= BeaconTravelPanel.EVENT_CAP and p.event_total >= 80, "40 open/close cycles: the trail stays bounded (%d kept, %d counted)" % [p.events.size(), p.event_total])
	t.check(scene.modal_owners().is_empty() and not p.is_open(), "40 open/close cycles leave no modal owner")
