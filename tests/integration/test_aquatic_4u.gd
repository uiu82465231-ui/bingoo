extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U U0 / Section 05-04: the three Phase 4T underwater discoveries, played through in the scene.
## Dive [V] at the Wetlands pool, swim with stick input, oxygen drains, pressure needs gear, Lumen needs
## aquatic pet gear, visual clues (dressing) around each marker, E claims (reef vent full reward; sunken ruin
## with a full bag = partial, then the rest; abyss trace = clue only), save before / after a claim and reload
## while diving, surface with [V], nothing duplicated, the Neravoss encounter still in the Crystal Abyss.

const A_SAVE := "user://test_saves/aquatic_4u.json"
const POOL := Vector3(52.0, 0.0, -24.0)


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = A_SAVE
	scene.saver = SaveService.new(A_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(40291)
	await _clues()
	await _dive_and_reef()
	await _ruin_partial()
	await _abyss_save_reload()
	await _surface()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _ex() -> ExplorationState4T:
	return scene.state.exp4t


func _marker(id: String) -> Node3D:
	return scene.exploration_ctl.world_markers.get(id)


func _swim(points: Array, frames := 900) -> bool:
	var n := 0
	for p: Vector3 in points:
		while n < frames:
			var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
			if d.length() < 0.4:
				break
			player.sim_move = d.normalized()
			player.sim_aim_point = Vector3(player.global_position.x + d.normalized().x * 3.0, player.global_position.y, player.global_position.z + d.normalized().y * 3.0)
			await t.physics_frame
			n += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frames(3)
	var last: Vector3 = points[-1]
	return Vector2(last.x - player.global_position.x, last.z - player.global_position.z).length() < 0.8


func _claim_at(id: String) -> void:
	var m := _marker(id)
	player.sim_aim_point = m.global_position + Vector3(0, 0.6, 0)
	await t.physics_frames(4)
	await _press(&"interact")
	await t.physics_frames(4)


func _clues() -> void:
	var ok := true
	for id in ["wd_reef_vent", "wd_sunken_ruin", "wd_abyss_trace"]:
		var m := _marker(id)
		var dr: Node = m.get_node_or_null("Dressing") if m != null else null
		if dr == null or dr.get_node_or_null("ClueLight") == null or dr.get_node_or_null("Bubbles") == null:
			ok = false
	t.check(ok, "each underwater discovery has a visual clue: dressing, light and bubbles")
	t.check(_marker("wd_sunken_ruin").get_node_or_null("Dressing/Inscription") != null, "the sunken ruin carries an ancient inscription")
	var no_cols := true
	for id in ["wd_reef_vent", "wd_sunken_ruin", "wd_abyss_trace"]:
		if not _marker(id).find_children("*", "CollisionObject3D", true, false).is_empty():
			no_cols = false
	t.check(no_cols, "clue dressing has no colliders (swim paths stay open)")


func _dive_and_reef() -> void:
	scene.frontier_ctl.ensure_floor_for(POOL)
	player.reset_to(POOL + Vector3(0, 0.1, 0))
	await t.physics_frames(8)
	await _press(&"dive")
	await t.physics_frames(10)
	t.check(scene.state.uw.diving and player.diving, "[V] at the Wetlands pool dives into the Shallow Glow Reef")
	var o2 := scene.state.uw.oxygen
	var ok := await _swim([Vector3(52.0, 0, -40.0), Vector3(52.0, 0, -44.8)])
	t.check(ok and player.traverse == "dive", "swam with stick input to the reef vent", "%s %s" % [player.global_position, player.traverse])
	t.check(scene.state.uw.oxygen < o2, "oxygen drains while diving", "%.1f -> %.1f" % [o2, scene.state.uw.oxygen])
	t.check(scene.state.uw.is_over_pressure(), "13 m without gear: over pressure (needs a rebreather)", "depth %.1f safe %.1f" % [scene.state.uw.depth_m, scene.state.uw.safe_depth_m()])
	scene.state.uw.equip_gear("basic_rebreather")
	await t.physics_frames(4)
	t.check(not scene.state.uw.is_over_pressure(), "with the rebreather the reef vent depth is safe")
	# Lumen follows only with aquatic pet gear.
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	await t.physics_frames(3)
	var hidden: bool = not scene.pet.visible
	scene.state.uw.equip_gear("aquatic_pet_gear")
	await t.physics_frames(3)
	t.check(hidden and scene.pet.visible, "Lumen stays back underwater until it has aquatic pet gear")
	var before := state.bag.count("bio_filament")
	await _claim_at("wd_reef_vent")
	t.check(_ex().is_claimed("wd_reef_vent") and state.bag.count("bio_filament") == before + 2, "E claims the Glow Reef Oxygen Vent (+2 bio filament)", scene._prompt_text())
	var total := state.bag.total() + state.locker.total()
	await _press(&"interact")
	await t.physics_frames(4)
	t.check(state.bag.total() + state.locker.total() == total, "second E at the vent gives nothing")


func _fill_bag() -> void:
	# Fill every slot with junk so the plinth reward cannot fit.
	for iid in ["fiber", "alien_wood", "ore_cyan", "ore_violet", "fruit_forest", "battery", "crystal_fragment", "basalt_core", "steel_plate", "repair_kit"]:
		state.bag.add(iid, 999)
	for iid in ["proto_tech_fragment", "ancient_circuit"]:
		if state.bag.space_for(iid) > 0:
			state.bag.add(iid, 0)


func _ruin_partial() -> void:
	scene.state.uw.equip_gear("pressure_suit")
	player.reset_to(_marker("wd_sunken_ruin").global_position + Vector3(0, 0.1, 1.2))
	await t.physics_frames(20)
	t.check(not scene.state.uw.is_over_pressure(), "pressure suit: the Abyssal Root Caverns are safe", "depth %.1f" % scene.state.uw.depth_m)
	_fill_bag()
	t.check(state.bag.space_for("proto_tech_fragment") == 0 or state.bag.space_for("ancient_circuit") == 0, "bag filled for the partial-pickup check")
	var total_full := state.bag.total() + state.locker.total()
	await _claim_at("wd_sunken_ruin")
	var pend := _ex().pending.has("wd_sunken_ruin")
	var got_first := state.bag.total() + state.locker.total() - total_full
	t.check(pend and not _ex().is_claimed("wd_sunken_ruin"), "full bag: partial pickup, the rest stays at the plinth", "got %d" % got_first)
	# Free the bag, claim the rest: exactly the reward in total.
	state.bag.stacks.clear()
	state.locker.stacks.clear()
	await _claim_at("wd_sunken_ruin")
	var proto := state.bag.count("proto_tech_fragment")
	var circ := state.bag.count("ancient_circuit")
	t.check(_ex().is_claimed("wd_sunken_ruin") and not _ex().pending.has("wd_sunken_ruin"), "after emptying the bag the rest is collected")
	t.check(proto + circ + got_first == 2, "total from the plinth = its reward exactly (no duplicate)", "first %d then %d+%d" % [got_first, proto, circ])


func _abyss_save_reload() -> void:
	player.reset_to(_marker("wd_abyss_trace").global_position + Vector3(0, 0.1, 1.2))
	await t.physics_frames(20)
	var here: Vector3 = player.global_position
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(20)
	player = scene.player
	state = scene.state
	t.check(state.uw.diving and player.diving, "reload while diving: still underwater", "%s" % player.global_position)
	t.check(_ex().is_claimed("wd_reef_vent") and _ex().is_claimed("wd_sunken_ruin"), "reload: claimed underwater discoveries kept")
	var items := state.bag.total() + state.locker.total()
	player.reset_to(here)
	await t.physics_frames(10)
	await _claim_at("wd_abyss_trace")
	t.check(_ex().is_claimed("wd_abyss_trace") and state.bag.total() + state.locker.total() == items, "Leviathan Scale Marks: a Neravoss clue, no items")
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(20)
	player = scene.player
	state = scene.state
	t.check(_ex().is_claimed("wd_abyss_trace") and state.bag.total() + state.locker.total() == items, "save after the claim + reload: claimed, nothing duplicated")
	# The Neravoss encounter is still where it was (spawns when the Crystal Abyss chunk is resident).
	var home: Vector3 = GuardianController.ARENAS.neravoss.home
	player.reset_to(home + Vector3(-4.0, 0.1, 4.0))
	var has_neravoss := false
	for i in 90:
		await t.physics_frame
		if scene.guardian_ctl.bosses.has("neravoss") and is_instance_valid(scene.guardian_ctl.bosses.neravoss):
			has_neravoss = true
			break
	t.check(has_neravoss and (GuardianController.ARENAS.neravoss.rect as Rect2).has_point(Vector2(home.x, home.z)), "the Neravoss Guardian encounter is still set up in the Crystal Abyss")


func _surface() -> void:
	player.reset_to(Vector3(52.0, 0.1, -36.0))
	await t.physics_frames(6)
	await _press(&"dive")
	await t.physics_frames(10)
	t.check(not state.uw.diving and not player.diving and player.global_position.z > -30.0, "[V] surfaces back at the Wetlands pool", str(player.global_position))
	t.check(_ex().is_claimed("wd_reef_vent") and _ex().is_claimed("wd_sunken_ruin") and _ex().is_claimed("wd_abyss_trace"), "all three underwater discoveries claimed once")
