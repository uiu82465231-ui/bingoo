extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U U0: Mistfall Grotto (waterfall chamber) on cave layer L-1, additive to CaveGenerator v1.
##   - 10 seeds: the grotto exists, every room is BFS-reachable, v1 room ids / rects / resource ids unchanged;
##   - scene: waterfall, pool, terrace, mist, crystals built; walk in with stick input from the main hall
##     (Soft Sediment wall opened), swim in the pool and climb out, walk up the ramp, mine the terrace vein,
##     claim the discovery once, save + reload inside the grotto, walk back to the cave exit.

const W_SAVE := "user://test_saves/waterfall_4u.json"
const SEED := 40291
const V1_ROOMS := {"l1_main": Rect2(-10.0, -14.0, 24.0, 20.0), "l1_descent_hall": Rect2(-8.0, -32.0, 18.0, 12.0)}


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_generator()
	await _boot()
	scene.save_path = W_SAVE
	scene.saver = SaveService.new(W_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _scene()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _generator() -> void:
	var all_ok := true
	var legacy_ok := true
	for i in 10:
		var sd := 1000 + i * 7919
		var spec := CaveGenerator.generate_layer(sd, "underground_l1")
		var grotto := false
		for r in spec.rooms:
			if String(r.id) == "l1_mistfall":
				grotto = true
			if V1_ROOMS.has(String(r.id)) and (r.rect as Rect2) != V1_ROOMS[String(r.id)]:
				legacy_ok = false
		var ids := {}
		for res in spec.resources:
			ids[String(res.id)] = true
		for need in ["ug_l1_prism_e", "ug_l1_dust_e", "ug_l1_alloy_w", "ug_l1_basalt_n", "ug_l1_mistfall_prism"]:
			if not ids.has(need):
				legacy_ok = false
		var c: Dictionary = spec.connectivity
		if not (grotto and bool(c.ok) and bool(c.all_rooms_reachable) and spec.has("waterfall")):
			all_ok = false
	t.check(all_ok, "10 seeds: Mistfall Grotto present and every L-1 room BFS-reachable (exit + descent too)")
	t.check(legacy_ok, "10 seeds: generator v1 rooms and resource ids unchanged (grotto is additive)")
	var spec0 := CaveGenerator.generate_layer(SEED, "underground_l1")
	var pool: Rect2 = spec0.waterfall.pool
	t.check(CaveGenerator.water_at(spec0, Vector3(pool.get_center().x, -40.0, pool.get_center().y)), "the lower pool is water in the layer spec")
	t.check(CaveGenerator.point_in_walkable(spec0, Vector2((spec0.waterfall.exit_pos as Vector3).x, (spec0.waterfall.exit_pos as Vector3).z)), "the grotto exit corridor is walkable")


func _walk(points: Array, frames := 900) -> bool:
	var n := 0
	for p: Vector3 in points:
		while n < frames:
			var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
			if d.length() < 0.35:
				break
			player.sim_move = d.normalized()
			player.sim_aim_point = Vector3(player.global_position.x + d.normalized().x * 3.0, player.global_position.y, player.global_position.z + d.normalized().y * 3.0)
			await t.physics_frame
			n += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frames(3)
	var last: Vector3 = points[-1]
	return Vector2(last.x - player.global_position.x, last.z - player.global_position.z).length() < 0.6


func _scene() -> void:
	scene.state.frontier.ensure_seed(SEED)
	t.check(scene.cave_ctl.enter_cave(), "entered cave L-1")
	await t.physics_frames(20)
	var spec: Dictionary = scene.state.ug.current_spec()
	var wf: Dictionary = spec.waterfall
	var dz: float = (wf.exit_pos as Vector3).z + 4.0
	var g := scene.ug_ctl.layer_root.get_node_or_null("MistfallGrotto")
	t.check(g != null and g.get_node_or_null("Waterfall") != null and g.get_node_or_null("LowerPool") != null and g.get_node_or_null("Mist") != null
		and g.get_node_or_null("Terrace") != null, "grotto built: waterfall, pool, mist, terrace")
	# Open the Soft Sediment wall the way excavation leaves it.
	scene.state.ug.destroyed_walls["w_l1_east_sed"] = true
	scene.ug_ctl._sync_walls()
	await t.physics_frames(4)
	player.reset_to(Vector3(10.0, -39.9, -4.0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)
	var ok := await _walk([Vector3(16.0, -40, -4.0), Vector3(22.0, -40, -4.0 + dz), Vector3(30.0, -40, -4.0 + dz), Vector3(34.0, -40, -4.0 + dz), Vector3(40.0, -40, -2.0 + dz)])
	t.check(ok and scene.state.ug.current_spec().is_empty() == false and CaveGenerator.room_at(spec, player.global_position).get("id", "") == "l1_mistfall",
		"WASD walk from the main hall into the Mistfall Grotto", str(player.global_position))
	# Swim in the pool, climb back out.
	var pool: Rect2 = wf.pool
	ok = await _walk([Vector3(pool.get_center().x, -40, pool.get_center().y + 0.5)])
	await t.physics_frames(10)
	t.check(player.traverse == "swim", "the lower pool swims", player.traverse)
	ok = await _walk([Vector3(pool.get_center().x, -40, pool.end.y + 2.0)])
	await t.physics_frames(10)
	t.check(ok and player.traverse == "walk", "climbed out of the pool onto the grotto floor", player.traverse)
	# Ramp up to the terrace; mine the vein there.
	var a: Vector3 = wf.ramp_from
	var b: Vector3 = wf.ramp_to
	ok = await _walk([a + Vector3(0, 0, 1.0), a, b, b + Vector3(0, 0, -1.2)])
	t.check(ok and player.global_position.y > -39.4, "walked up the ramp onto the rock terrace", str(player.global_position))
	var before := state.bag.count("cavern_prism")
	scene._update_interaction()
	var tgt := scene.interact_target
	t.check(tgt != null and tgt.target_id == "ug_l1_mistfall_prism", "terrace vein is the E target", str(tgt.target_id if tgt else "none"))
	t.check(scene._prompt_text().contains("Tier 2"), "with the Tier 1 tool the prism vein asks for Tier 2", scene._prompt_text())
	scene.state.res4j.grant_tool("reinforced_mining_tool")
	scene.ug_ctl.apply_world()
	await t.physics_frames(4)
	scene._update_interaction()
	tgt = scene.interact_target
	if tgt != null and tgt.target_id == "ug_l1_mistfall_prism":
		for i in 3:
			await _press(&"interact")
			await t.physics_frames(60)
		t.check(state.bag.count("cavern_prism") > before, "mined cavern prism on the terrace", scene._prompt_text())
	# Discovery.
	var m: Node3D = scene.exploration_ctl.cave_markers.get("cdsc_wf")
	t.check(m != null, "Mistfall Grotto Spring discovery marker exists")
	if m != null:
		ok = await _walk([b + Vector3(0, 0, 1.5), a + Vector3(0, 0, 1.2), m.global_position + Vector3(0, 0, 1.0)])
		player.sim_aim_point = m.global_position + Vector3(0, 0.9, 0)
		await t.physics_frames(4)
		await _press(&"interact")
		await t.physics_frames(4)
		var claimed := scene.state.exp4t.is_claimed("cdsc_wf") or scene.state.exp4t.pending.has("cdsc_wf")
		t.check(claimed, "E claims the Mistfall Grotto Spring", scene._prompt_text())
		var total := state.bag.total() + state.locker.total()
		await _press(&"interact")
		await t.physics_frames(4)
		t.check(state.bag.total() + state.locker.total() == total, "second E gives nothing more")
	# Save + reload inside the grotto.
	var here: Vector3 = player.global_position
	scene.state.checkpoint_position = here
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(20)
	t.check(scene.state.ug.current_layer == "underground_l1" and player.global_position.distance_to(here) < 1.5, "reload: back in the grotto", str(player.global_position))
	t.check(scene.state.exp4t.is_claimed("cdsc_wf") or scene.state.exp4t.pending.has("cdsc_wf"), "reload: discovery state kept")
	t.check(scene.state.ug.is_wall_destroyed("w_l1_east_sed"), "reload: opened wall stays open")
	# Walk back out to the cave exit.
	player = scene.player
	state = scene.state
	ok = await _walk([Vector3(38.0, -40, -4.0 + dz), Vector3(30.0, -40, -4.0 + dz), Vector3(22.0, -40, -4.0 + dz), Vector3(16.0, -40, -4.0), Vector3(4.0, -40, 0.0), Vector3(0.5, -40, 3.0)], 1400)
	t.check(ok, "walked back from the grotto to the cave exit", str(player.global_position))
