extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U U0: Exploration Beacon fast travel in the main scene (real physics).
## Beacons are 4S `exploration_beacon` utilities; E activates, E again opens the destination panel.
## Covers: world visual + Interactable, activation, A->B and B->A, refusals that leave the explorer where they
## were (combat, vehicle, swimming, inactive / dismantled / blocked destination), item + companion
## conservation, panel buttons, SaveV3 `beacons_4u` persistence and strict validation.

const B_SAVE := "user://test_saves/beacon_travel_4u.json"
const A_POS := Vector3(6.0, 0.0, 17.0)
const B_POS := Vector3(48.0, 0.0, -6.0)
const C_POS := Vector3(-6.0, 0.0, 17.0)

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
	await _place_and_activate()
	await _travel_both_ways()
	await _refusals()
	await _blocked_and_dismantled()
	await _panel()
	await _save_load()
	_validation()
	await _far_frontier()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _ctl() -> BeaconController4U:
	return scene.beacon_ctl


func _give_cost(n: int) -> void:
	state.bag.add("ore_violet", n)
	state.bag.add("crystal_fragment", n)


func _place_b(pos: Vector3) -> String:
	_give_cost(1)
	var r: Dictionary = state.s4s.place_utility("exploration_beacon", pos, "surface", state.bag, state.locker)
	t.check(bool(r.ok), "placed a beacon at %s" % pos, str(r))
	return String(r.get("uid", ""))


func _go_to(p: Vector3) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(8)


func _at_beacon(uid: String) -> void:
	var b := bs.beacon(uid)
	await _go_to((b.pos as Vector3) + Vector3(0, 0, 1.3))
	player.sim_aim_point = (b.pos as Vector3) + Vector3(0, 0.9, 0)
	await t.physics_frames(3)
	scene._update_interaction()


func _items() -> int:
	return state.bag.total() + state.locker.total()


func _place_and_activate() -> void:
	ua = _place_b(A_POS)
	ub = _place_b(B_POS)
	_ctl().sync_visuals()
	await t.process_frame
	t.check(_ctl().visuals.has(ua) and _ctl().visuals.has(ub), "both beacons have a world visual on the surface")
	var it := (_ctl().visuals[ua] as Node3D).get_node("Use") as Interactable
	t.check(it.kind == "exploration_beacon" and it.target_id == ua, "visual carries an exploration_beacon Interactable with the stable uid")
	await _at_beacon(ua)
	t.check(scene.interact_target != null and scene.interact_target.target_id == ua and scene._prompt_text().contains("Activate"),
		"E prompt at an inactive beacon: Activate", scene._prompt_text())
	await _press(&"interact")
	t.check(bs.is_active(ua) and not bs.is_active(ub), "E activates beacon A only")
	t.check(_ctl().panel.is_open() == false, "activation does not open the travel panel")
	await _at_beacon(ua)
	var d := bs.destinations(ua)
	t.check(d.size() == 1 and not bool(d[0].ok) and String(d[0].reason) == "Not activated", "B listed but not a destination until activated")
	await _at_beacon(ub)
	await _press(&"interact")
	t.check(bs.is_active(ub), "E activates beacon B (frontier)")
	d = bs.destinations(ua)
	t.check(d.size() == 1 and bool(d[0].ok) and float(d[0].distance) > 40.0, "A -> B is a destination with its distance", str(d))


func _travel_both_ways() -> void:
	await _at_beacon(ua)
	var before: int = _items()
	var pet_status: String = state.pet_status
	_ctl().from_uid = ua
	var r: Dictionary = await _ctl().travel(ub)
	await t.physics_frames(6)
	t.check(bool(r.ok) and player.global_position.distance_to(B_POS) < 3.2 and player.is_on_floor(), "A -> B: explorer stands beside beacon B", str(player.global_position))
	t.check(_items() == before and state.pet_status == pet_status, "A -> B: same items, Lumen state kept")
	t.check(scene.pet.global_position.distance_to(player.global_position) < 4.0 or state.pet_status != GameState1B.STATUS_FOLLOWING, "a following Lumen arrives with the explorer")
	t.check(bs.travels == 1, "travel counted")
	await t.physics_frames(30)
	t.check(player.global_position.distance_to(B_POS) < 3.5 and player.global_position.y > -0.5, "explorer stays on the ground after arriving (no fall)")
	_ctl().from_uid = ub
	r = await _ctl().travel(ua)
	await t.physics_frames(6)
	t.check(bool(r.ok) and player.global_position.distance_to(A_POS) < 3.2, "B -> A: back beside beacon A", "%s %s" % [player.global_position, r])
	t.check(_items() == before and bs.travels == 2, "B -> A: no item change, 2 travels")


func _refusals() -> void:
	await _at_beacon(ua)
	var here: Vector3 = player.global_position
	_ctl().from_uid = ua
	# Hurt just now = in combat.
	_ctl()._hurt_at_ms = Time.get_ticks_msec()
	var r: Dictionary = await _ctl().travel(ub)
	t.check(not bool(r.ok) and String(r.reason).contains("combat") and player.global_position.distance_to(here) < 0.2, "in combat: refused, explorer not moved", String(r.get("reason", "")))
	_ctl()._hurt_at_ms = -100000
	var ctx: Dictionary = _ctl().travel_context()
	ctx.vehicle = true
	t.check(not bool(bs.check_travel(ua, ub, ctx).ok), "in a vehicle: refused")
	ctx.vehicle = false
	ctx.traverse = "swim"
	t.check(String(bs.check_travel(ua, ub, ctx).get("reason", "")).contains("swimming"), "swimming: refused")
	ctx.traverse = "walk"
	ctx.boss = true
	t.check(String(bs.check_travel(ua, ub, ctx).get("reason", "")).contains("Guardian"), "Guardian encounter: refused")
	ctx.boss = false
	ctx.raid = true
	t.check(not bool(bs.check_travel(ua, ub, ctx).ok), "raid: refused")
	ctx.raid = false
	ctx.planet = "away"
	t.check(not bool(bs.check_travel(ua, ub, ctx).ok), "away from the home planet: refused")
	ctx.planet = "home"
	t.check(bool(bs.check_travel(ua, ub, ctx).ok), "with nothing in the way: allowed")
	t.check(not bool(bs.check_travel(ua, ua, ctx).ok), "same beacon: refused")


func _blocked_and_dismantled() -> void:
	var uc := _place_b(C_POS)
	bs.activate(uc)
	_ctl().sync_visuals()
	await t.process_frame
	# Wall in every arrival spot around C.
	var block := StaticBody3D.new()
	block.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(7.0, 3.0, 7.0)
	cs.shape = bx
	block.add_child(cs)
	scene.add_child(block)
	block.global_position = C_POS + Vector3(0, 1.4, 0)
	await t.physics_frames(3)
	await _at_beacon(ua)
	var here: Vector3 = player.global_position
	var before: int = _items()
	_ctl().from_uid = ua
	var r: Dictionary = await _ctl().travel(uc)
	t.check(not bool(r.ok) and String(r.reason).contains("no safe ground") and player.global_position.distance_to(here) < 0.2 and _items() == before,
		"blocked destination: refused, explorer and items unchanged", String(r.get("reason", "")))
	block.queue_free()
	await t.physics_frames(2)
	# Dismantle C: the activation goes, items come back exactly once.
	var bag_v: int = state.bag.count("ore_violet") + state.locker.count("ore_violet")
	var dr: Dictionary = state.s4s.dismantle_utility(uc, state.bag, state.locker)
	t.check(bool(dr.ok) and state.bag.count("ore_violet") + state.locker.count("ore_violet") == bag_v + 1, "dismantling C refunds its cost once")
	r = await _ctl().travel(uc)
	t.check(not bool(r.ok) and String(r.reason).contains("no longer exists") and player.global_position.distance_to(here) < 0.2, "dismantled destination: refused, not moved")
	_ctl().sync_visuals()
	await t.process_frame
	t.check(not _ctl().visuals.has(uc), "dismantled beacon's visual is removed")
	bs.prune()
	t.check(not bs.activated.has(uc), "prune drops the dismantled activation")


func _panel() -> void:
	await _at_beacon(ua)
	t.check(scene.interact_target != null and scene.interact_target.target_id == ua and scene._prompt_text().contains("Fast travel"), "active beacon prompt: Fast travel", scene._prompt_text())
	await _press(&"interact")
	t.check(_ctl().panel.is_open() and player.ui_modal_open, "E at an active beacon opens the destination panel (modal)")
	var pts: Dictionary = _ctl().panel.button_points()
	t.check(pts.has("BeaconGo_" + ub) and bool(pts["BeaconGo_" + ub][2]), "panel lists beacon B as an enabled button", str(pts.keys()))
	await _press(&"star_map_close")
	t.check(not _ctl().panel.is_open() and not player.ui_modal_open, "Esc closes the panel")
	await t.physics_frames(6)
	await _at_beacon(ua)
	await _press(&"interact")
	t.check(_ctl().panel.is_open(), "E reopens the panel")
	var b := _ctl().panel.buttons.get("BeaconGo_" + ub) as Button
	b.pressed.emit()
	await t.physics_frames(12)
	t.check(player.global_position.distance_to(B_POS) < 3.2 and not _ctl().panel.is_open(), "panel button travels to B and closes", str(player.global_position))
	# After a panel trip, E at the arrival beacon opens the panel again (Web QA-K step 15).
	await t.physics_frames(10)
	await _at_beacon(ub)
	await _press(&"interact")
	t.check(_ctl().panel.is_open(), "after a panel trip, E at the arrival beacon reopens the panel",
		"modal=%s prompt=%s busy=%s" % [player.ui_modal_open, scene._prompt_text(), _ctl().busy])
	# Real mouse click on the destination button (Web QA-K step 15 regression).
	await t.physics_frames(4)
	var pts2: Dictionary = _ctl().panel.button_points()
	var key := "BeaconGo_" + ua
	if pts2.has(key):
		var at := Vector2(float(pts2[key][0]), float(pts2[key][1]))
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = at
		ev.global_position = at
		scene.get_viewport().push_input(ev, true)
		await t.physics_frame
		var up := ev.duplicate() as InputEventMouseButton
		up.pressed = false
		scene.get_viewport().push_input(up, true)
		await t.physics_frames(16)
	t.check(player.global_position.distance_to(A_POS) < 3.2, "a real mouse click on the destination row travels (after an earlier panel trip)",
		"pos=%s busy=%s last=%s open=%s pts=%s" % [player.global_position, _ctl().busy, _ctl().last_result, _ctl().panel.is_open(), pts2])
	if _ctl().panel.is_open():
		await _press(&"star_map_close")


func _save_load() -> void:
	scene.saver.save(state)
	var txt := FileAccess.get_file_as_string(B_SAVE)
	var j: Dictionary = JSON.parse_string(txt)
	t.check(j.has("beacons_4u") and (j.beacons_4u.activated as Array).size() == 2, "SaveV3 writes beacons_4u with both activations")
	bs.activated.clear()
	scene.load_game()
	await t.physics_frames(6)
	bs = scene.state.beacons4u
	t.check(bs.is_active(ua) and bs.is_active(ub) and bs.travels == 4, "reload: activations and travel count restored")
	_ctl().sync_visuals()
	await t.process_frame
	t.check(_ctl().visuals.has(ua) and (_ctl().visuals[ua] as Node3D).get_meta("active", false), "reload: beacon visual rebuilt as active")


func _validation() -> void:
	var placed := BeaconState4U.placed_ids(scene.state.s4s)
	var good := bs.to_dict()
	t.check(BeaconState4U.validate_dict(good, placed) == "", "own block validates")
	var bad := good.duplicate(true)
	bad.activated.append("u4s_999")
	t.check(BeaconState4U.validate_dict(bad, placed) != "", "unknown activated beacon rejected")
	bad = good.duplicate(true)
	bad.version = 2
	t.check(BeaconState4U.validate_dict(bad, placed) != "", "wrong version rejected")
	bad = good.duplicate(true)
	bad.erase("travels")
	t.check(BeaconState4U.validate_dict(bad, placed) != "", "missing key rejected")
	bad = good.duplicate(true)
	bad["extra"] = 1
	t.check(BeaconState4U.validate_dict(bad, placed) != "", "unknown key rejected")
	bad = good.duplicate(true)
	bad.travels = 1.5
	t.check(BeaconState4U.validate_dict(bad, placed) != "", "fractional travels rejected")
	# A full save with a bad block is refused and the running state is kept.
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(B_SAVE))
	j.beacons_4u.activated.append("u4s_999")
	var f := FileAccess.open(B_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(j))
	f.close()
	var keep: GameState1B = scene.state
	scene.load_game()
	t.check(scene.state == keep and keep.beacons4u.is_active(ua), "malformed beacons_4u: load refused, running game kept")
	# Legacy SaveV3 without the block loads with no beacons active.
	var gs := GameState1B.new()
	t.check(gs.beacons4u != null and gs.beacons4u.activated.is_empty(), "a new / legacy state has no active beacons")
	var wr: WeakRef = weakref(gs)
	gs = null
	t.check(wr.get_ref() == null, "GameState1B freed (BeaconState4U holds it weakly)")



## 4U-05: a Frontier destination whose chunks are not loaded (the streamer unloads them while the explorer is far).
func _far_frontier() -> void:
	state = scene.state
	player = scene.player
	bs = scene.state.beacons4u
	var uf := _place_b(Vector3(52.0, 0.0, 5.0))
	bs.activate(uf)
	await _go_to(A_POS + Vector3(0, 0, 1.4))
	await t.physics_frames(40)
	var ua2 := String(bs.activated[0])
	_ctl().from_uid = ua2
	var r: Dictionary = await _ctl().travel(uf)
	await t.physics_frames(10)
	t.check(bool(r.get("ok", false)) and player.global_position.distance_to(Vector3(52, 0, 5)) < 3.2 and player.global_position.y > -0.5,
		"travel to an unloaded Frontier beacon (52, 0, 5) arrives on its floor", "%s %s" % [r, player.global_position])
