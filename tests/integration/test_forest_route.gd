extends "res://tests/integration/test_phase2b_scene.gd"
## Phase 3 forest route in the main scene (F5), real physics at 60 Hz:
## ship -> fruit -> swim the river -> spring -> climb to the lookout ->
## craft and eat a ration -> climb down -> swim back -> ship. Checks the rules
## of each state (swim: no dash / no click orders / no E; climb: input
## ignored) and that walking, right-click orders, dash and E work again after
## leaving each state. Then saves and reloads mid-route, unsafe checkpoints
## (river, ladder) and older saves. Test-only save path.

const RealWalk := preload("res://tests/support/real_walk.gd")
const ROUTE_SAVE := "user://test_saves/forest_route_it.json"
const V1 := "res://tests/fixtures/saves/save_v1_from_1b.json"
const V2 := "res://tests/fixtures/saves/save_v2_from_2a.json"
const V3_2B := "res://tests/fixtures/saves/save_v3_from_2b.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = ROUTE_SAVE
	scene.saver = SaveService.new(ROUTE_SAVE)
	scene.saver.delete_save()
	await _layout()
	await _ship_to_fruit()
	await _swim_west()
	await _spring_and_ladder()
	await _deck_craft_eat()
	await _down_and_swim_back()
	await _save_reload_mid_route()
	await _stream_round_trip()
	await _unsafe_checkpoints()
	await _older_saves()
	await _moon_has_no_river()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


# --- helpers ------------------------------------------------------------------------

func R(path: String) -> Vector3:
	return _point("Level/ForestRoute/" + path)


func _frames(n: int) -> void:
	await t.physics_frames(n)


## Dash once with the given move direction; returns metres covered in 12 frames.
func _dash_distance(dir: Vector2) -> float:
	var a := player.global_position
	player.sim_move = dir
	player.request_dash()
	await t.physics_frames(12)
	player.sim_move = Vector2.ZERO
	await t.physics_frame
	return Vector2(player.global_position.x - a.x, player.global_position.z - a.z).length()


## Walk to a floor point with the real WASD actions (sim input off). V3-01: this used a click order, a path the
## shipped game does not have. Returns the distance moved, as before.
func _click_to(target: Vector3, frames := 120) -> float:
	var a := player.global_position
	player.use_sim_input = false
	await RealWalk.walk_to(t, player, target, frames, 0.4)
	player.use_sim_input = true
	return Vector2(player.global_position.x - a.x, player.global_position.z - a.z).length()


func _wait_climb() -> int:
	var frames := 0
	while player.traverse == "climb" and frames < 300:
		await t.physics_frame
		frames += 1
	await t.physics_frames(3)
	return frames


# --- tests --------------------------------------------------------------------------

func _layout() -> void:
	t.check(scene.has_node("Level/ForestRoute") and scene.forest_route != null, "route glade and controller in the main scene")
	t.check(player.water_areas.size() == 1 and scene.state.planet_id == "forest_planet", "river registered as a water area on the forest")
	var hit := get_world_3d_hit(Vector3(-12.25, 3, 9.0))
	t.check(hit.y < -1.0, "river trench is open to its bed (floor at %.2f)" % hit.y)
	t.check(scene.get_node("Level/Ground/Tiles").get_child_count() > 30, "ground tiles split around the river")
	t.check(not scene.forest_route.hud_line.visible, "food/water HUD hidden at the ship before the route")


func get_world_3d_hit(from: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 10, ShotResolver.LAYER_WORLD)
	var r := scene.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if not r.is_empty() else Vector3(0, -99, 0)


func _ship_to_fruit() -> void:
	await _place(Vector3(0, 0.45, 15.3), Vector3(0, 0.45, 12))
	var ok := await _walk([Vector3(0.3, 0, 14.2), Vector3(0, 0, 12.6), Vector3(0, 0, 10.2), Vector3(-7.0, 0, 10.2), Vector3(-8.6, 0, 10.7)], 1600)
	t.check(ok and player.is_on_floor() and st().location == "planet", "walked from the ship into the glade", str(player.global_position))
	player.sim_aim_point = R("RiverEast/RouteFruitA")
	await _frames(3)
	t.check(scene.hud.get_node("Root/Objective").text == "River Glade: Pick a forest fruit (E)", "the top HUD shows the glade's first objective")
	st().beacon = {"loot": []}
	t.check(scene._objective_text().begins_with("Recover your Beacon"), "Beacon recovery takes priority inside the glade")
	st().beacon = null
	t.check(scene.interact_target != null and scene.interact_target.target_id == "route_fruit_a", "fruit bush is the E target")
	await _press(&"interact")
	t.check(scene._objective_text().contains("Swim west to the spring"), "fruit advances the objective to crossing the river")
	t.check(st().bag.count("fruit_forest") == 1 and st().route.started and scene.forest_route.hud_line.visible, "E picks a fruit; route started, HUD shows food/water",
		scene.forest_route.hud_line.text)
	await _press(&"interact")
	t.check(st().bag.count("fruit_forest") == 1, "pressing E again gives nothing")


func _swim_west() -> void:
	t.check(await _walk([Vector3(-10.6, 0, 9.0)]), "to the east bank")
	var ok := await _walk([Vector3(-12.2, 0, 9.0)])
	await _frames(4)
	var p := player.global_position
	t.check(ok and player.traverse == "swim" and absf(p.y - 0.035) < 0.08, "into the river: swimming at the surface", str(p))
	t.check(scene.forest_route.hud_line.text.begins_with("SWIM"), "HUD shows SWIM")
	t.check(scene.interact_target == null, "no E target while swimming")
	var d := await _dash_distance(Vector2(0, -1))
	t.check(not player.dash.is_active() and d < 0.6 and player.traverse == "swim", "dash does nothing in water (%.2f m in 12 frames)" % d)
	var c := await _click_to(Vector3(-12.2, 0, 10.6), 60)
	player.clear_orders()
	t.check(c > 0.5 and player.traverse == "swim", "click_orders steer while in water (moved %.3f m)" % c)
	var depth := 0.0
	var a := player.global_position
	player.sim_move = Vector2(-1, 0)
	for i in 50:
		await t.physics_frame
		depth = maxf(depth, absf(player.global_position.y - 0.035))
	player.sim_move = Vector2.ZERO
	t.check(depth < 0.05 and player.global_position.x < a.x - 1.5, "swims at swim speed without sinking (max off surface %.3f m)" % depth)
	t.check(await _walk([Vector3(-14.4, 0, 9.0)]), "swam to the west bank")
	await _frames(6)
	t.check(player.traverse == "walk" and player.is_on_floor() and absf(player.global_position.y) < 0.06, "climbed out on the west bank: walking",
		str(player.global_position))
	t.check(scene._objective_text().contains("Collect clean water"), "the west bank objective points to the spring")
	var dd := await _dash_distance(Vector2(0, 1))
	t.check(dd > 1.5, "dash works again on the bank (%.2f m)" % dd)
	var cc := await _click_to(Vector3(-15.0, 0, 9.3), 90)
	t.check(cc > 0.5, "click_orders steer on the bank (moved %.2f m)" % cc)


func _spring_and_ladder() -> void:
	await _walk([Vector3(-14.9, 0, 10.3)])
	player.sim_aim_point = R("RiverWest/Spring")
	await _frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == "route_spring", "E works again after swimming: spring is the target")
	await _press(&"interact")
	t.check(st().bag.count("water_clean") == 1 and st().route.gathered.has("route_spring"), "filled a flask of clean water")
	t.check(scene._objective_text().contains("Climb to the lookout"), "full ingredients point to the ladder")
	t.check(await _walk([Vector3(-14.6, 0, 8.6), Vector3(-15.6, 0, 6.3)]), "to the ladder foot")
	player.sim_aim_point = R("LookoutFoot/Ladder")
	await _frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == "route_ladder_foot", "ladder foot is the E target")
	var base := player.global_position
	var inventory := st().bag.to_array()
	var sources := st().route.gathered.duplicate()
	await _press(&"interact")
	await _frames(35)
	t.check(player.is_climbing() and player.global_position.y > 0.5, "saving during ascent")
	t.check(scene.save_game("manual"), "save before reload", scene.saver.last_error)
	# At the default view distance both chunks normally fit. Probe outside
	# that distance during CLIMB to distinguish a pin from ordinary proximity.
	var route := scene.forest_route
	var far := Vector3(8, 0, 10.2)
	player.global_position = far
	route.apply_world()
	t.check(route.resident.has("LookoutFoot") and route.resident.has("LookoutDeck"),
		"active climb pins both endpoint chunks outside the unload distance")
	player.reset_to(far)
	route.apply_world()
	t.check(not route.resident.has("LookoutFoot") and not route.resident.has("LookoutDeck"),
		"cancelling the climb releases both distant chunks")
	scene.load_game()
	await _frames(3)
	t.check(player.traverse == "walk" and player.is_on_floor() and player.global_position.distance_to(base) < 0.15,
		"mid-climb reload cancels climb at last safe foot position")
	t.check(st().bag.to_array() == inventory and st().route.gathered == sources and scene._objective_text().contains("Climb to the lookout"),
		"mid-climb reload retains ingredients, harvested sources and ladder objective")
	await _press(&"interact")
	t.check(player.traverse == "climb", "E starts the climb")
	player.sim_move = Vector2(1, 0)          # input must be ignored while climbing
	player.request_dash()
	await _frames(10)
	t.check(player.traverse == "climb" and not player.dash.is_active() and scene.interact_target == null, "climbing: no dash, no E target, input ignored")
	player.sim_move = Vector2.ZERO
	await _wait_climb()
	var p := player.global_position
	t.check(player.traverse == "walk" and player.is_on_floor() and absf(p.y - 2.4) < 0.08, "reached the lookout deck", str(p))
	t.check(scene._objective_text().contains("Craft a trail ration"), "the deck objective points to crafting")


func _deck_craft_eat() -> void:
	var dd := await _dash_distance(Vector2(-1, 0))
	t.check(dd > 0.5 and player.global_position.y > 2.3 and player.global_position.x > -19.9, "dash on the deck stays on the deck (rails)",
		str(player.global_position))
	await _walk([Vector3(-18.0, 0, 6.6)])
	player.sim_aim_point = R("LookoutDeck/Camp")
	await _frames(3)
	t.check(scene._prompt_text().contains("Craft trail ration"), "lookout camp prompt", scene._prompt_text())
	var bag_before := JSON.stringify(st().bag.to_array())
	st().bag.remove({"water_clean": 1})
	await _press(&"craft")
	t.check(st().bag.count("trail_ration") == 0 and st().bag.count("fruit_forest") == 1, "not enough (no water): nothing crafted, fruit kept")
	st().bag.add("water_clean", 1)
	t.check(JSON.stringify(st().bag.to_array()) == bag_before, "bag restored for the real craft")
	await _press(&"craft")
	t.check(st().bag.count("trail_ration") == 1 and st().bag.count("fruit_forest") == 0 and st().bag.count("water_clean") == 0,
		"C crafts one ration: inputs and output in one step")
	# Lookout survey: supplied on the deck -> the objective points north;
	# R (or the survey rest point) eats the ration.
	t.check(scene._objective_text().contains("Survey: Walk north"), "a crafted ration on the deck points along the survey ridge",
		scene._objective_text())
	await _press(&"craft")
	t.check(st().bag.count("trail_ration") == 1, "pressing C again crafts nothing")
	st().route.hunger = 40.0
	st().route.thirst = 30.0
	await _press(&"eat_ration")
	t.check(st().bag.count("trail_ration") == 0 and absf(st().route.hunger - 75.0) < 0.1 and absf(st().route.thirst - 75.0) < 0.1,
		"R eats the ration: food 40 -> %.2f, water 30 -> %.2f" % [st().route.hunger, st().route.thirst])
	# Lookout survey: once supplied, the deck points north along the ridge;
	# the River Glade return objective is still recorded underneath.
	t.check(st().route.progress == ForestRoute.RETURNING and scene._objective_text().contains("Survey: Walk north"),
		"eating begins the return progress; the deck points to the survey ridge", scene._objective_text())
	await _reload()
	t.check(st().route.progress == ForestRoute.RETURNING and scene._objective_text().contains("Survey: Walk north"),
		"reload on the deck preserves the progress and the survey hint", scene._objective_text())


func _down_and_swim_back() -> void:
	t.check(await _walk([Vector3(-17.3, 0, 6.3)]), "back to the ladder top")
	player.sim_aim_point = R("LookoutFoot/LadderFoot")
	await _frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == "route_ladder_top", "ladder top is the E target")
	await _press(&"interact")
	await _wait_climb()
	var p := player.global_position
	t.check(player.traverse == "walk" and player.is_on_floor() and p.y < 0.06 and p.x > -16.3, "climbed down to the ladder foot", str(p))
	var c := await _click_to(Vector3(-14.6, 0, 8.4), 90)
	t.check(c > 0.5, "right-click works after climbing (moved %.2f m)" % c)
	t.check(await _walk([Vector3(-14.4, 0, 9.0), Vector3(-12.2, 0, 9.0)]) and player.traverse == "swim", "back into the river from the west bank")
	t.check(await _walk([Vector3(-10.4, 0, 9.0)]), "swam to the east bank")
	await _frames(6)
	t.check(player.traverse == "walk" and player.is_on_floor() and absf(player.global_position.y) < 0.06, "out on the east bank: walking")
	t.check(await _walk([Vector3(-7.0, 0, 10.2)]) and scene._objective_text() == "River Glade: Return to the ship",
		"the return objective follows the player beyond the glade")
	var ok := await _walk([Vector3(-7.0, 0, 10.2), Vector3(0, 0, 10.2), Vector3(0, 0, 12.6), Vector3(0.3, 0.45, 14.2)], 1600)
	await _frames(4)
	t.check(ok and st().location == "ship", "walked back aboard the ship")
	t.check(st().route.progress == ForestRoute.COMPLETE and scene._objective_text() == st().objective(), "boarding restores the main objective")


func _save_reload_mid_route() -> void:
	# Out to the river again, K while swimming, reload at once.
	await _walk([Vector3(0, 0, 12.6), Vector3(0, 0, 10.2), Vector3(-7.0, 0, 10.2), Vector3(-10.6, 0, 9.0), Vector3(-12.2, 0, 9.0)], 1600)
	t.check(player.traverse == "swim", "swimming again mid-route")
	var hunger := st().route.hunger
	await _reload()
	var p := player.global_position
	t.check(player.traverse == "walk" and player.is_on_floor() and absf(p.x - -10.6) < 1.2 and absf(p.y) < 0.06,
		"reload after K in the river: back on the east bank (last safe spot)", str(p))
	t.check(st().route.gathered.size() == 2 and absf(st().route.hunger - hunger) < 0.05 and st().bag.count("trail_ration") == 0,
		"reload keeps gathered points and needs")
	t.check(scene._objective_text() == "River Glade: Route complete", "reloading on the recovered bank remembers the completed route")
	t.check(not (scene.get_node("Level/ForestRoute/RiverEast/RouteFruitA/Use") as Interactable).enabled
		and (scene.get_node("Level/ForestRoute/RiverEast/RouteFruitB/Use") as Interactable).enabled, "gathered bush stays empty, the other still has fruit")


func _stream_round_trip() -> void:
	var route := scene.forest_route
	var old_ladder: WeakRef = weakref(route.resident["LookoutFoot"])
	var old_deck: WeakRef = weakref(route.resident["LookoutDeck"])
	var previous: WeakRef = weakref(route.resident["RiverEast"])
	await _walk([Vector3(-7,0,10.2), Vector3(5.5,0,10.2)])
	t.check(route.resident.has("RiverEast") and not route.resident.has("RiverWest"), "halves stream independently")
	t.check(await _walk([Vector3(8,0,10.2)]), "walk far enough to evict both river chunks")
	await _frames(3)
	t.check(route.resident.is_empty() and previous.get_ref() == null and player.water_areas.is_empty(),
		"river nodes freed and swim area unregistered")
	t.check(old_ladder.get_ref() == null and old_deck.get_ref() == null, "foot and deck chunks were freed")
	t.check(await _walk([Vector3(-7,0,10.2), Vector3(-10.5,0,9)]), "return to east bank")
	t.check(route.resident.has("RiverWest") and route.resident.has("RiverEast") and not route._source_node("route_fruit_a").get_node("Use").enabled
			and not route._source_node("route_fruit_a").get_node("Visual/Fruit0").visible,
		"reinstanced east bank restores harvested fruit state")
	for x in [-12.6, -12.25, -11.8]:
		t.near(get_world_3d_hit(Vector3(x, 3, 9)).y, -1.2, 0.03, "river bed restored at x=%.2f" % x)
	for side in [-1, 1]:
		var crossed := false
		var surface := true
		player.sim_move = Vector2(side, 0)
		var last_x := player.global_position.x
		for frame in 200:
			await t.physics_frame
			var pos := player.global_position
			if absf(pos.x + 12.25) < 0.45:
				surface = surface and player.traverse == "swim" and absf(pos.y - 0.035) < 0.06
			if (pos.x + 12.25) * (last_x + 12.25) <= 0:
				crossed = true
			last_x = pos.x
			if (side < 0 and pos.x < -14.4) or (side > 0 and pos.x > -10.5):
				break
		player.sim_move = Vector2.ZERO
		await _frames(4)
		t.check(crossed and surface and player.traverse == "walk" and player.is_on_floor(),
			"cross reloaded water seam and land, direction %d" % side)
	await _reload()
	t.check(not route._source_node("route_fruit_a").get_node("Use").enabled and st().bag.count("fruit_forest") == 0,
		"save/reload after streaming preserves consumed fruit")

	await _walk([Vector3(-14.4,0,9), Vector3(-15.6,0,6.3)])
	for target in ["route_ladder_foot", "route_ladder_top"]:
		var up: bool = target == "route_ladder_foot"
		var end := R("ClimbTop") if up else R("ClimbFoot")
		var start := player.global_position
		player.sim_aim_point = R("LookoutFoot/Ladder")
		await _frames(3)
		var matches := 0
		for node in scene.get_tree().get_nodes_in_group("interactables"):
			if node.target_id == target:
				matches += 1
		t.check(matches == 1 and scene.interact_target != null and scene.interact_target.target_id == target, "single usable " + target)
		t.check(route.root_node.find_children("Ladder", "", true, false).size() == 1
			and route.root_node.find_children("DeckRails", "", true, false).size() == 1
			and route.resident["LookoutDeck"].get_node("DeckRails").get_child_count() == 3,
			"one ladder and three deck rails on return (north side opens onto the survey ridge)")
		await _press(&"interact")
		var crossed := false
		var pinned := true
		var last_x := start.x
		player.use_sim_input = false
		for frame in 180:
			if not player.is_climbing():
				break
			var x := player.global_position.x
			if (x < ForestRouteController.DECK_BOUNDS.end.x) != (last_x < ForestRouteController.DECK_BOUNDS.end.x):
				crossed = true
			last_x = x
			pinned = pinned and route.resident.has("LookoutFoot") and route.resident.has("LookoutDeck")
			player.request_dash()
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_RIGHT
			click.pressed = true
			click.position = player.camera.unproject_position(end + Vector3.FORWARD)
			player._unhandled_input(click)
			scene.sim_press(&"interact")
			await t.physics_frame
		player.use_sim_input = true
		await _frames(8)
		t.check(crossed and pinned and player.is_on_floor() and player.global_position.distance_to(end) < 0.12,
			"crossed lookout seam to grounded endpoint " + target)
		t.check(player.traverse == "walk" and not player.dash.is_active() and not player.click_orders._queued,
			"mid-climb inputs discarded on arrival " + target)


func _write_with_checkpoint(cp: Vector3) -> void:
	scene.save_game("manual")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_SAVE))
	d.checkpoint_position = [cp.x, cp.y, cp.z]
	d.location = "planet"
	var f := FileAccess.open(ROUTE_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _unsafe_checkpoints() -> void:
	var gathered := st().route.gathered.duplicate()
	for case in [["in the river", Vector3(-12.3, 0.035, 9.0)], ["mid-ladder", Vector3(-15.95, 1.3, 6.3)]]:
		await _write_with_checkpoint(case[1])
		scene.load_game()
		await _frames(4)
		var p := player.global_position
		var safe := INF
		for m in scene.get_node("Level/ForestRoute/SafePoints").get_children():
			safe = minf(safe, (m as Node3D).global_position.distance_to(p))
		t.check(safe < 0.3 and player.is_on_floor() and player.traverse == "walk" and st().location == "planet",
			"checkpoint %s: loads at the nearest safe point" % case[0], str(p))
		t.check(st().route.gathered == gathered, "checkpoint %s: progress kept" % case[0])
	await _write_with_checkpoint(Vector3(-18.0, 2.4, 6.8))
	scene.load_game()
	await _frames(4)
	t.check(player.global_position.distance_to(Vector3(-18.0, 2.4, 6.8)) < 0.1 and player.is_on_floor(), "a checkpoint on the deck is kept")


func _older_saves() -> void:
	for f in [V1, V2, V3_2B]:
		var w := FileAccess.open(ROUTE_SAVE, FileAccess.WRITE)
		w.store_string(FileAccess.get_file_as_string(f))
		w.close()
		t.check(scene.load_game() == SaveService.Status.OK and not st().route.started and st().route.gathered.is_empty(),
			"%s loads with a fresh route" % f.get_file(), scene.saver.last_error)
	t.check(st().p2.ember_following() and st().p2b.ember_gear() == "spore_rebreather", "2B save: Emberling and its gear intact")
	await _frames(2)
	t.check((scene.get_node("Level/ForestRoute/RiverEast/RouteFruitA/Use") as Interactable).enabled, "fresh route: fruit back on the bush")


func _moon_has_no_river() -> void:
	await _at_cockpit()
	await _press(&"interact")
	await _press(&"interact")
	await _frames(3)
	t.check(st().planet_id == "spore_moon" and player.water_areas.is_empty() and not scene.get_node("Level/ForestRoute").can_process(),
		"on the Spore moon: no river, route nodes disabled")
	var hit := get_world_3d_hit(Vector3(-11.5, 3, 9.0))
	t.check(absf(hit.y) < 0.05, "moon floor covers the forest river trench (%.2f)" % hit.y)
	await _at_cockpit()
	await _press(&"interact")
	await _press(&"interact")
	await _frames(3)
	t.check(st().planet_id == "forest_planet" and player.water_areas.size() == 1, "home again: river back")
