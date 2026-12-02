extends SceneTree
## STARLiT Wave 2 Automated QA — Curved Ponds, Frontier Wildlife, Playable Luminous Cavern
## Underground Layer, Pre-Cave SaveV3 Compatibility & Multi-Round Node-Leak Benchmark.
## Run: godot --headless --path . -s res://tests/qa/test_frontier_wildlife_cave_qa.gd

const SAVE_PATH := "user://test_saves/wave2_wildlife_cave_qa.json"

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


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _run() -> void:
	print("=== STARLiT Wave 2 Frontier Wildlife & Playable Cave QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	var db := ContentDB.load_default()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	# --- 1. Pre-Cave SaveV3 Compatibility (no "cave" block) ---
	var pre := GameState1B.new(db)
	pre.frontier.ensure_seed(40291)
	pre.frontier.mark_discovered(0, 0)
	pre.locker.add("ore_cyan", 6)
	var svc := SaveService.new(SAVE_PATH)
	var snap := svc.snapshot(pre)
	snap.erase("cave")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()

	var packed := load("res://scenes/world/forest_landing.tscn") as PackedScene
	var scene := packed.instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	root.add_child(scene)
	await _wait_physics(12)
	scene.enemy.ai_enabled = false

	_check(not scene.state.cave.in_cave and scene.state.frontier.world_seed == 40291 and scene.state.locker.count("ore_cyan") == 6,
		"Pre-cave SaveV3 (without 'cave' block) loads cleanly preserving Frontier seed & Locker")

	# --- 2. Curved Pond Single-Source-of-Truth (Visual + SWIM + Build + Rover) ---
	var spec10 := scene.state.frontier.generate_chunk_spec(1, 0)
	var wr: Rect2 = spec10.water_rect
	var p_center := Vector3(wr.get_center().x, 0.0, wr.get_center().y)
	var p_corner := Vector3(wr.position.x + 0.1, 0.0, wr.position.y + 0.1) # Outside curved contour inside bbox!
	var r_center := FrontierState.pond_radial(Vector2(p_center.x, p_center.z), wr)
	var r_corner := FrontierState.pond_radial(Vector2(p_corner.x, p_corner.z), wr)
	_check(r_center < FrontierState.POND_WATER_RADIUS and r_corner > 1.0,
		"Curved pond radial distinguishes water center (r=%.2f) from dry bbox corner (r=%.2f)" % [r_center, r_corner])
	_check(scene.state.frontier.water_at(p_center) and not scene.state.frontier.water_at(p_corner),
		"FrontierState.water_at matches curved contour (center=wet, bbox corner=dry)")
	var b_wet := scene.state.outpost.validate_placement("field_storage", p_center, 0.0)
	_check(not b_wet.ok and String(b_wet.reason).to_lower().contains("water"),
		"Outpost build blocked on curved pond water (%s)" % b_wet.reason)

	# Walk into pond center -> SWIM, then out to dry corner -> WALK
	scene.player.reset_to(p_center)
	scene.frontier_ctl.ensure_floor_for(p_center)
	await _wait_physics(10)
	var in_swim := scene.player.traverse == "swim"
	scene.player.reset_to(p_corner)
	await _wait_physics(10)
	var out_walk := scene.player.traverse == "walk"
	_check(in_swim and out_walk, "Curved pond triggers SWIM at center and WALK at dry outer bbox corner")
	_check(scene.rover_ctl._over_water(p_center) and not scene.rover_ctl._over_water(p_corner),
		"Rover water check matches curved pond shoreline")

	# --- 3. Frontier Wildlife Observable Behavior, Cap & Zero Duplication on Chunk Re-entry ---
	scene.player.reset_to(Vector3(38.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(12)
	var w_count_1 := scene.frontier_ctl.active_wildlife_count()
	var w_list := scene.frontier_ctl.wildlife_summary()
	_check(w_count_1 > 0 and w_count_1 <= FrontierController.MAX_WILDLIFE_TOTAL,
		"Frontier wildlife spawned and bounded (%d <= %d)" % [w_count_1, FrontierController.MAX_WILDLIFE_TOTAL])

	# Approach first creature and verify observable state transitions to retreating/fleeing
	var target_w: Dictionary = w_list[0]
	var wpos_arr: Array = target_w.pos
	scene.player.reset_to(Vector3(float(wpos_arr[0]) - 1.2, 0.0, float(wpos_arr[2])))
	await _wait_physics(25)
	var w_after := scene.frontier_ctl.wildlife_summary()
	var reacted := false
	for cw: Dictionary in w_after:
		if String(cw.id) == String(target_w.id) and String(cw.state) in ["retreating", "fleeing", "alert_retreat"]:
			reacted = true
	_check(reacted, "Wildlife (%s) reacts visibly when Explorer approaches (retreat/flee)" % String(target_w.species))

	# Mine 1 charge of chunk (0,0) node, leave to Ship (unload all chunks), return -> zero wildlife duplication & node delta kept!
	var spec00 := scene.state.frontier.generate_chunk_spec(0, 0)
	var n0: Dictionary = spec00.nodes[0]
	scene.state.frontier.harvest_node(String(n0.id), String(n0.item_id), int(n0.max_charges), scene.state.bag)
	var charges_before := scene.state.frontier.node_charges_left(String(n0.id), int(n0.max_charges))
	scene.player.reset_to(Vector3(0.0, 0.0, 14.0))
	await _wait_physics(10)
	var w_at_ship := scene.frontier_ctl.active_wildlife_count()
	scene.player.reset_to(Vector3(38.0, 0.0, 5.0))
	await _wait_physics(12)
	var w_count_2 := scene.frontier_ctl.active_wildlife_count()
	var charges_after := scene.state.frontier.node_charges_left(String(n0.id), int(n0.max_charges))
	_check(w_at_ship == 0 and w_count_2 == w_count_1 and charges_after == charges_before,
		"Chunk unload/re-entry does not duplicate wildlife (%d->0->%d) or re-grant resources (%d==%d)" % [
			w_count_1, w_count_2, charges_before, charges_after])

	# --- 4. Playable Luminous Cavern Full Loop (Enter -> Fauna -> Full Bag -> Mine -> Save/Reload -> Exit -> Re-enter) ---
	scene.state.bag.take_all()
	scene.player.reset_to(Vector3(46.0, 0.0, 0.5))
	await _wait_physics(8)
	var enter_it := scene.cave_ctl.mouth_root.get_node("EnterCave") as Interactable
	_check(enter_it != null and enter_it.can_use_from(scene.player.global_position, Vector3.FORWARD),
		"Surface Cave Mouth interactable reachable at (46.0, 0, -0.5) on seed 40291")

	var entered := scene.cave_ctl.enter_cave()
	await _wait_physics(12)
	_check(entered and scene.state.cave.in_cave and absf(scene.player.global_position.y - CaveState.LAYER_Y) < 0.3 and scene.player.is_on_floor(),
		"Entered Luminous Cavern underground layer grounded at y=%.2f" % scene.player.global_position.y)
	_check(scene.hud.minimap.layer_name == "Cave L-1" and scene.hud.minimap.zone_name.contains("Cave L-1"),
		"Minimap displays active underground layer (%s)" % scene.hud.minimap.zone_name)

	# Layer separation: surface pond coords at y=-40 are NOT water, while cave mineral pool IS water!
	_check(not scene.player.frontier_water_check.call(Vector3(p_center.x, CaveState.LAYER_Y, p_center.z))
		and scene.player.frontier_water_check.call(Vector3(CaveState.CAVE_POOL_RECT.get_center().x, CaveState.LAYER_Y, CaveState.CAVE_POOL_RECT.get_center().y)),
		"Underground layer separates water checks cleanly from surface Frontier ponds")

	# Underground creature proximity behavior
	scene.player.reset_to(Vector3(-3.0, CaveState.LAYER_Y, -5.2))
	await _wait_physics(25)
	var cave_dbg := scene.cave_ctl.debug()
	var cave_fauna_reacted := false
	for cc: Dictionary in cave_dbg.creatures:
		if String(cc.state) in ["alert_retreat", "fleeing"]:
			cave_fauna_reacted = true
	_check((cave_dbg.creatures as Array).size() == 3 and cave_fauna_reacted,
		"Underground cavern creatures (3) react visibly when Explorer approaches")

	# Full Bag check inside cave: mining rejected without consuming vein charge!
	scene.state.bag.take_all()
	for _s in range(scene.state.bag.slots):
		scene.state.bag.add("battery", 10)
	var vein_v := scene.cave_ctl.cavern_root.get_node("cave_vein_violet_a/Use") as Interactable
	scene.cave_ctl.interact(vein_v)
	_check(scene.state.cave.vein_charges_left("cave_vein_violet_a") == 2,
		"Full bag inside cave blocks mining without consuming vein charge (2/2 kept)")

	# Clear bag -> mine ore_violet & ancient_alloy -> verify inventory & charges!
	scene.state.bag.take_all()
	scene.cave_ctl.interact(vein_v)
	var vein_a := scene.cave_ctl.cavern_root.get_node("cave_vein_alloy_a/Use") as Interactable
	scene.cave_ctl.interact(vein_a)
	_check(scene.state.bag.count("ore_violet") == 1 and scene.state.bag.count("ancient_alloy") == 1
		and scene.state.cave.vein_charges_left("cave_vein_violet_a") == 1
		and scene.state.cave.vein_charges_left("cave_vein_alloy_a") == 1,
		"Mined ore_violet & ancient_alloy inside cave (charges 1/2 each)")

	# Save (K) mid-cave, free scene, reload from disk -> exact underground position, floor, veins & Minimap layer restored!
	scene.player.reset_to(Vector3(-3.5, CaveState.LAYER_Y, -2.5))
	await _wait_physics(6)
	var saved_cave_pos := scene.player.global_position
	_check(scene.save_game(), "SaveV3 mid-cave succeeded")
	scene.queue_free()
	await _wait_physics(4)

	var scene2 := packed.instantiate() as ForestLanding
	scene2.save_path = SAVE_PATH
	root.add_child(scene2)
	await _wait_physics(14)
	_check(scene2.state.cave.in_cave and scene2.player.global_position.distance_to(saved_cave_pos) < 0.5
		and scene2.player.is_on_floor() and scene2.state.cave.vein_charges_left("cave_vein_violet_a") == 1
		and scene2.hud.minimap.layer_name == "Cave L-1",
		"Reload mid-cave restores underground layer, grounded pos (%s), mined veins & Minimap layer" % str(scene2.player.global_position))

	# Exit cave -> returns to exact surface cave mouth (46, 0, 1.1), re-enter -> mined veins stay 1/2!
	var exited := scene2.cave_ctl.exit_cave()
	await _wait_physics(12)
	_check(exited and not scene2.state.cave.in_cave and scene2.player.global_position.distance_to(CaveState.SURFACE_RETURN) < 0.6
		and scene2.player.is_on_floor() and scene2.hud.minimap.layer_name == "",
		"Exit cave returns cleanly to surface mouth (%s) grounded with Surface Minimap" % str(scene2.player.global_position))

	scene2.cave_ctl.enter_cave()
	await _wait_physics(8)
	var charges_reenter := scene2.state.cave.vein_charges_left("cave_vein_violet_a")
	scene2.cave_ctl.exit_cave()
	await _wait_physics(8)
	_check(charges_reenter == 1, "Re-entering cave keeps mined veins depleted (1/2, zero duplicate loot)")

	# --- 5. Multi-Round Out-and-Back Node Count & Frame Time Stability Benchmark ---
	var round_nodes: Array[int] = []
	var round_ms: Array[float] = []
	for rnd in range(3):
		var t0 := Time.get_ticks_usec()
		for wx in [38.0, 54.0, 70.0, 86.0, 70.0, 54.0, 38.0]:
			scene2.player.reset_to(Vector3(wx, 0.0, 5.0))
			await _wait_physics(5)
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 35.0
		round_nodes.append(scene2.get_tree().get_node_count())
		round_ms.append(dt_ms)
	print("  [BENCH] Round1=%d nodes (%.2f ms/frame) | Round2=%d nodes (%.2f ms/frame) | Round3=%d nodes (%.2f ms/frame)" % [
		round_nodes[0], round_ms[0], round_nodes[1], round_ms[1], round_nodes[2], round_ms[2]])
	_check(absi(round_nodes[2] - round_nodes[0]) <= 6,
		"Zero node accumulation across 3 out-and-back Frontier loops (%d -> %d -> %d nodes)" % [
			round_nodes[0], round_nodes[1], round_nodes[2]])

	scene2.queue_free()
	await _wait_physics(3)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("----------------------------------------")
	print("WAVE 2 WILDLIFE & CAVE QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)
