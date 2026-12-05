extends SceneTree
## STARLiT Phase 4I Automated QA — Seeded Frontier Determinism, Traversal,
## Cross-Seam Outposts, Rover, Death/Beacon Recovery & Delta-Only Persistence.
## Run: godot --headless --path . -s res://tests/qa/test_phase4i_qa.gd

const SAVE_PATH := "user://test_saves/phase4i_qa_save.json"

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		print("  FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	print("=== STARLiT Phase 4I Seeded Frontier QA ===")
	var db := ContentDB.load_default()

	# --- 1. Determinism across load order, negative coords & different seeds ---
	var fa := FrontierState.new(db)
	fa.ensure_seed(40291)
	var fb := FrontierState.new(db)
	fb.ensure_seed(40291)
	var coords := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(-1, 1), Vector2i(2, -2)]
	var specs_a := {}
	for c: Vector2i in coords:
		specs_a[FrontierState.chunk_key(c.x, c.y)] = fa.generate_chunk_spec(c.x, c.y)
	var specs_b := {}
	for i in range(coords.size() - 1, -1, -1):
		var c: Vector2i = coords[i]
		specs_b[FrontierState.chunk_key(c.x, c.y)] = fb.generate_chunk_spec(c.x, c.y)
	_check(specs_a == specs_b, "Determinism: forward & reverse load order produce identical specs across +, 0, and - coords")

	var fc := FrontierState.new(db)
	fc.ensure_seed(77777)
	# Phase 4O: chunk (3, 0) now holds the handcrafted Ashen Trading Outpost (a fixed clearing,
	# the same for every seed), so the seed comparison uses the next road chunk (5, 0).
	var diff_seed := fa.generate_chunk_spec(5, 0) != fc.generate_chunk_spec(5, 0)
	_check(diff_seed and fc.generate_chunk_spec(5, 0).has_road and fc.generate_chunk_spec(3, 0).has_road,
		"Different seed (77777 vs 40291) generates different chunk while keeping main trail passable")

	# Continuous 4-chunk corner continuity check at (52.0, 13.0)
	var e_nw := fa.elevation_at(51.999, 12.999)
	var e_se := fa.elevation_at(52.001, 13.001)
	_check(absf(e_nw - e_se) < 0.01, "Continuous world noise has zero crack at 4-chunk corner (52,13) (delta=%.5f)" % absf(e_nw - e_se))

	# Reserved core zones check (supports both negative cx and negative cz outside core!)
	_check(FrontierState.is_reserved(-1, 0) and FrontierState.is_reserved(-2, 0) and not FrontierState.is_reserved(0, 0) and not FrontierState.is_reserved(-1, 2) and not FrontierState.is_reserved(2, -1),
		"Reserved core zones protected while Frontier (0,0), (-1,2), and (2,-1) remain open")

	# Cross-seam Outpost: Field Storage ON seam x=52.0, Power Unit (50.8) powering Condenser (53.2) across seam!
	var st_seam := GameState1B.new(db)
	st_seam.frontier.ensure_seed(40291)
	st_seam.locker.add("ore_cyan", 12)
	st_seam.locker.add("ore_violet", 12)
	st_seam.locker.add("battery", 3)
	var seam_box := st_seam.outpost.place_module("field_storage", Vector3(52.0, 0.0, 5.0), 45.0, st_seam.bag, st_seam.locker)
	var seam_pu := st_seam.outpost.place_module("power_unit", Vector3(50.4, 0.0, 5.0), 0.0, st_seam.bag, st_seam.locker)
	var seam_wc := st_seam.outpost.place_module("water_condenser", Vector3(53.6, 0.0, 5.0), 0.0, st_seam.bag, st_seam.locker)
	_check(seam_box.ok and seam_pu.ok and seam_wc.ok, "Cross-seam outpost modules placed cleanly straddling seam x=52.0")
	st_seam.outpost.insert_battery(seam_pu.id, st_seam.bag, st_seam.locker)
	st_seam.outpost.tick_ms(60000, true)
	_check(int(st_seam.outpost.structures[seam_wc.id].water_units) == 3 and int(st_seam.outpost.structures[seam_pu.id].power_ms) == 0,
		"Cross-seam Power Unit (chunk 0,0) powers Water Condenser (chunk 1,0) for 60s -> 3 water")

	# Reject building on Frontier wetland water
	var w_spec := st_seam.frontier.generate_chunk_spec(1, 0)
	var wr: Rect2 = w_spec.water_rect
	var bad_wet := st_seam.outpost.validate_placement("field_storage", Vector3(wr.get_center().x, 0.0, wr.get_center().y), 0.0)
	_check(not bad_wet.ok and String(bad_wet.reason).to_lower().contains("water"),
		"Frontier wetland pool blocks outpost placement (%s)" % bad_wet.reason)

	# --- 2. F5 Scene End-to-End First Slice + Traversal + Unload/Reload + Rover + Death ---
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	# Create a pre-4I SaveV3 fixture (with 4H Outpost + 4G Guardian Cores, NO "frontier" block!)
	var pre4i := GameState1B.new(db)
	pre4i.guardians.mark_defeated("vespara")
	pre4i.guardians.mark_defeated("kryolith")
	pre4i.guardians.mark_defeated("neravoss")
	pre4i.guardians.cores = ["brood_core", "crystal_core", "abyssal_core"]
	pre4i.guardians.nav_core_activated = true
	pre4i.guardians.unlocked_planets = ["cinder_spire"]
	pre4i.locker.add("ore_cyan", 12)
	pre4i.locker.add("ore_violet", 12)
	pre4i.locker.add("battery", 4)
	pre4i.outpost.place_module("field_storage", Vector3(4.5, 0.0, 3.8), 0.0, pre4i.bag, pre4i.locker)
	var pre_svc := SaveService.new(SAVE_PATH)
	var snap := pre_svc.snapshot(pre4i)
	snap.erase("frontier")   # pre-4I SaveV3!
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()

	var packed := load("res://scenes/world/forest_landing.tscn") as PackedScene
	var scene := packed.instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	root.add_child(scene)
	await _wait_frames(12)

	_check(scene.state.frontier.world_seed == 0 and scene.state.outpost.structures.size() == 1 and scene.state.guardians.cores_count() == 3,
		"Pre-4I SaveV3 loads cleanly preserving 4H Outpost & 4G Guardian Cores (world_seed=0)")

	# Cross Frontier Gate -> 3 Seams (x=36 -> 52 -> 68 -> 84) + diagonal 4-chunk corner (52,13)
	for wx in [38.0, 54.0, 70.0, 86.0]:
		scene.player.global_position = Vector3(wx, 0.0, 5.0)
		await _wait_frames(6)
	_check(scene.state.frontier.world_seed == FrontierState.DEFAULT_SEED,
		"Entering Frontier assigns & records world_seed=%d" % scene.state.frontier.world_seed)
	_check(scene.frontier_ctl.resident.size() <= 9 and scene.frontier_ctl.unloads > 0,
		"Bounded chunk streaming stays <=9 active (%d) and unloads behind (%d unloads)" % [scene.frontier_ctl.resident.size(), scene.frontier_ctl.unloads])

	# Diagonal 4-chunk corner traversal check at (52.0, 13.0)
	scene.player.global_position = Vector3(52.0, 0.0, 13.0)
	await _wait_frames(6)
	_check(scene._supported_checkpoint(Vector3(52.0, 0.0, 13.0)), "4-chunk diagonal corner (52, 0, 13) has continuous solid floor collider")

	# Bioluminescent Wetlands SWIM trigger check in chunk (1,0)
	var wet_rect: Rect2 = scene.state.frontier.generate_chunk_spec(1, 0).water_rect
	scene.player.global_position = Vector3(wet_rect.get_center().x, 0.0, wet_rect.get_center().y)
	await _wait_frames(6)
	_check(scene.player.traverse == "swim", "Frontier Bioluminescent Wetlands pool triggers SWIM state (%s)" % scene.player.traverse)

	# Mine Frontier node in (1,0), place Field Storage ON seam x=52.0, deposit mined ore!
	scene.player.global_position = Vector3(52.0, 0.0, 5.0)
	await _wait_frames(6)
	var spec10 := scene.state.frontier.generate_chunk_spec(1, 0)
	var nd0: Dictionary = spec10.nodes[0]
	var hres := scene.state.frontier.harvest_node(String(nd0.id), String(nd0.item_id), int(nd0.max_charges), scene.state.bag)
	_check(hres.ok and scene.state.bag.count(String(nd0.item_id)) == 1, "Harvested Frontier node %s (%s)" % [nd0.id, nd0.item_id])

	scene.outpost_ctl.toggle_build_mode()
	scene.outpost_ctl.set_ghost_for_test("field_storage", Vector3(52.0, 0.0, 5.0), 45.0)
	var fbox := scene.outpost_ctl.confirm_placement()
	scene.outpost_ctl.exit_build_mode()
	var fbox_id := String(fbox.id)
	scene.outpost_ctl.interact(scene.outpost_ctl._nodes[fbox_id].root.get_node("Use"))
	_check(fbox.ok and (scene.state.outpost.structures[fbox_id].storage as Inventory).total() == 1,
		"Placed Frontier Field Storage on seam x=52.0 and deposited harvested item")

	# Park Rover in Frontier (x=50, z=5), walk far away to Ship (0,0,14) until Frontier chunks unload!
	for pid in scene.state.survey.part_ids():
		scene.state.survey.parts[pid] = true
	scene.state.survey.started = true
	scene.state.survey.repaired = true
	scene.state.rover.unlocked = true
	scene.state.rover.position = Vector3(50.0, 0.0, 5.0)
	scene.rover_ctl.apply_world()
	scene.player.global_position = Vector3(0.0, 0.0, 14.0)
	await _wait_frames(8)
	_check(scene.frontier_ctl.resident.is_empty(), "Returning to Ship unloads all Frontier chunks (active=0)")

	# Return to seam x=52.0 -> Field Storage & Rover & mined delta intact!
	scene.player.global_position = Vector3(52.0, 0.0, 5.0)
	await _wait_frames(8)
	_check(scene.frontier_ctl.resident.has("1,0") and (scene.state.outpost.structures[fbox_id].storage as Inventory).total() == 1
		and scene.state.frontier.node_charges_left(String(nd0.id), int(nd0.max_charges)) == int(nd0.max_charges) - 1,
		"Returning after chunk unload restores Frontier Field Storage item & mined node delta")

	# Save in Frontier (K), free scene, reload from disk -> ensure_floor_for restores player & Rover in Frontier!
	_check(scene.save_game(), "SaveV3 inside Frontier succeeded")
	var save_bytes := FileAccess.get_file_as_string(SAVE_PATH).length()
	_check(save_bytes < 16384, "Delta-only SaveV3 remains compact (%d bytes)" % save_bytes)
	scene.queue_free()
	await _wait_frames(4)

	var scene2 := packed.instantiate() as ForestLanding
	scene2.save_path = SAVE_PATH
	root.add_child(scene2)
	await _wait_frames(12)
	_check(scene2.player.global_position.distance_to(Vector3(52.0, 0.0, 5.0)) < 1.0 and scene2.state.frontier.world_seed == FrontierState.DEFAULT_SEED,
		"Reload inside Frontier prepares floor first and restores exact Explorer pos & seed")
	_check(scene2.rover_ctl.body.global_position.distance_to(Vector3(50.0, 0.0, 5.0)) < 1.0 and not scene2.rover_ctl.recovered,
		"Reload preserves Rover parked in Frontier without resetting to bay")
	_check((scene2.state.outpost.structures[fbox_id].storage as Inventory).total() == 1,
		"Reload preserves Frontier Field Storage & stored item count")

	# Death & Beacon recovery in Frontier
	scene2.state.bag.add("ore_cyan", 2)
	var d_res := scene2.state.die(Vector3(52.0, 0.0, 5.0), Vector3(51.0, 0.0, 5.0), scene2.clone_bay.global_position)
	_check(d_res.beacon == "created" and scene2.state.bag.is_empty(), "Death in Frontier creates Beacon at safe Frontier pos")
	# Walk back to Ship (unload chunks), then return & recover Beacon once
	scene2.player.global_position = Vector3(0.0, 0.0, 14.0)
	await _wait_frames(6)
	scene2.player.global_position = Vector3(52.0, 0.0, 5.0)
	await _wait_frames(6)
	var rec := scene2.state.recover_beacon()
	_check(rec.cleared and scene2.state.bag.count("ore_cyan") == 2, "Returned to Frontier after unload and recovered Beacon items once")

	scene2.queue_free()
	await _wait_frames(3)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
