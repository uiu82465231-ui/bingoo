extends "res://tests/integration/test_forest_route.gd"
## Lookout survey route in the main scene (F5), real physics at 60 Hz.
## From the ladder foot: climb, walk north off the deck onto the survey ridge
## (deck -> ridge -> across the z = -2.5 chunk seam), pick up the 3 parts,
## repair the station (not enough / confirm / repeat), claim the reward with
## a full bag and later, walk down the return ramp, reach the ship. Three
## K + reloads (parts before repair, after repair before reward, after the
## ramp), chunk unload + return up the open ramp, Beacon recovery of parts,
## unsafe checkpoint on the ramp, and a save from before the survey route.

const SURVEY_SAVE := "user://test_saves/lookout_survey_it.json"
const PRESURVEY := "res://tests/fixtures/saves/save_v3_lookout_presurvey.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = SURVEY_SAVE
	scene.saver = SaveService.new(SURVEY_SAVE)
	scene.saver.delete_save()
	await _to_deck()
	await _onto_ridge_and_parts()
	await _repair_station()
	await _reward_full_bag_then_claim()
	await _down_the_ramp_and_home()
	await _unload_and_return_up_the_ramp()
	await _beacon_keeps_parts()
	await _unsafe_ramp_checkpoint()
	await _presurvey_save()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func S() -> LookoutSurveyController:
	return scene.survey_route


func _go(points: Array, frames := 1200) -> bool:
	return await _walk(points, frames)


func _aim_e(target: Vector3) -> void:
	player.sim_aim_point = target
	await _frames(3)
	await _press(&"interact")


func _part_node(id: String) -> Node3D:
	for chunk in S().resident.values():
		for n in (chunk as Node).find_children("*", "Node3D", true, false):
			if n.has_meta("part_id") and n.get_meta("part_id") == id:
				return n
	return null


# --- tests --------------------------------------------------------------------------

func _to_deck() -> void:
	# Supplies first (as the route intends): a fruit, water and a ration.
	st().route.gather("route_fruit_a", st().bag)
	st().route.gather("route_spring", st().bag)
	st().route.craft(st().bag)
	# The foot chunk streams in once the explorer is near; aim at the ladder's
	# fixed spot (x -16.43) rather than reading a node that may not exist yet.
	await _place(Vector3(-15.6, 0, 6.3), Vector3(-16.43, 0, 6.3))
	t.check(scene.interact_target != null and scene.interact_target.target_id == "route_ladder_foot", "the original ladder is the E target")
	await _press(&"interact")
	await _wait_climb()
	t.check(absf(player.global_position.y - 2.4) < 0.08 and player.is_on_floor(), "climbed the original ladder to the deck")
	t.check(S().resident.has("SurveySouth") and S().resident.has("SurveyNorth") and S().resident.has("SurveyRamp"), "survey chunks resident near the lookout")
	t.check(not st().survey.started, "survey not started on the deck")
	t.check(st().bag.count("trail_ration") == 1 and scene._objective_text().contains("Survey: Walk north"),
		"a crafted ration in the bag already points north along the ridge", scene._objective_text())


func _onto_ridge_and_parts() -> void:
	var low_toast := ""
	st().route.hunger = 20.0
	t.check(await _go([Vector3(-18.2, 0, 4.0), Vector3(-18.2, 0, 3.4)]), "walked north off the deck onto the ridge")
	low_toast = scene.hud.toast_text()
	t.check(st().survey.started and scene._objective_text().contains("Find survey parts on the ridge (0/3)"), "ridge starts the survey: find parts",
		scene._objective_text())
	t.check(low_toast.contains("Low on food or water"), "low food warns before the long ridge (needs unchanged)", low_toast)
	st().route.hunger = 70.0
	await _go([Vector3(-19.0, 0, 3.6)])
	await _aim_e(_part_node("survey_part_a").global_position)
	t.check(st().bag.count("survey_part") == 1 and scene._objective_text().contains("(1/3)"), "part A picked up (1/3)")
	await _press(&"interact")
	t.check(st().bag.count("survey_part") == 1, "E again at part A: nothing more")
	# Across the chunk seam at z = -2.5 on the ridge floor.
	var seam_ok := true
	player.sim_move = Vector2(0, -1)
	var crossed := false
	for frame in 240:
		await t.physics_frame
		var p := player.global_position
		seam_ok = seam_ok and absf(p.y - 2.4) < 0.08
		if p.z < -3.0:
			crossed = true
			break
	player.sim_move = Vector2.ZERO
	t.check(crossed and seam_ok, "walked across the z = -2.5 seam on the ridge without dropping", str(player.global_position))
	await _go([Vector3(-17.5, 0, -3.2)])
	await _aim_e(_part_node("survey_part_b").global_position)
	t.check(st().bag.count("survey_part") == 2, "part B picked up (2/3)")
	# Station with only 2 parts.
	await _go([Vector3(-17.6, 0, -7.6)])
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	t.check(scene._prompt_text().contains("needs 3 survey parts (have 2)") and scene._prompt_text().contains("unlocks: return ramp"),
		"station prompt lists parts and unlocks before confirming", scene._prompt_text())
	await _press(&"interact")
	t.check(not st().survey.repaired and st().bag.count("survey_part") == 2 and scene.hud.toast_text().contains("have 2"), "repair refused with 2 parts")
	await _go([Vector3(-19.1, 0, -7.6)])
	await _aim_e(_part_node("survey_part_c").global_position)
	t.check(st().bag.count("survey_part") == 3 and scene._objective_text().contains("Repair the survey station"), "part C: 3/3, objective -> repair")
	# Save point 1: parts collected, before repair.
	var at := player.global_position
	await _reload()
	t.check(player.global_position.distance_to(at) < 0.3 and st().bag.count("survey_part") == 3 and st().survey.parts.size() == 3
		and not st().survey.repaired and scene._objective_text().contains("Repair the survey station"),
		"reload 1 (parts, before repair): spot, parts, objective kept", str(player.global_position))
	t.check(_part_node("survey_part_a") == null or not (_part_node("survey_part_a").get_node("Use") as Interactable).enabled,
		"reload 1: picked-up part points stay empty")


func _repair_station() -> void:
	await _go([Vector3(-17.6, 0, -7.6)])
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	await _press(&"interact")
	t.check(not st().survey.repaired and S()._confirm_left > 0.0 and scene._prompt_text().contains("CONFIRM"),
		"first E asks to confirm (nothing used yet)", scene._prompt_text())
	await _go([Vector3(-18.5, 0, -5.0)])
	t.check(S()._confirm_left == 0.0, "walking away cancels the confirmation")
	await _go([Vector3(-17.6, 0, -7.6)])
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	await _press(&"interact")
	await _press(&"interact")
	t.check(st().survey.repaired and st().bag.count("survey_part") == 0, "E, E: repaired with exactly 3 parts")
	var lamp := scene.get_node("Level/ForestRoute/SurveyNorth/Station/Visual/StatusLamp") as MeshInstance3D
	t.check((lamp.material_override as StandardMaterial3D).albedo_color.g > 0.9
		and (scene.get_node("Level/ForestRoute/SurveyNorth/Station/Sign") as Label3D).text.contains("ONLINE"), "station shows ONLINE")
	var barrier := scene.get_node("Level/ForestRoute/SurveyRamp/Barrier") as StaticBody3D
	t.check(not barrier.visible and (barrier.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the ramp barrier is gone")
	t.check(st().bag.count("survey_part") == 0 and st().survey.repaired and not st().survey.reward_claimed,
		"repaired; the reward is a separate step")


func _reward_full_bag_then_claim() -> void:
	# Arrive with a full bag (every slot taken, whatever the bag size) before the first reward press.
	st().bag.load_array([])
	var fill := [["ore_cyan", 4], ["ore_violet", 2], ["egg_shard", 1], ["fruit_forest", 1], ["water_clean", 1], ["alien_wood", 1], ["survey_part", 1], ["bio_filament", 1]]
	for i in st().bag.slots:
		st().bag.add(String(fill[i][0]), int(fill[i][1]))
	var full := st().bag.to_array()
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	t.check(scene._prompt_text().contains("Take reward"), "prompt offers the reward", scene._prompt_text())
	await _press(&"interact")
	t.check(not st().survey.reward_claimed and st().bag.to_array() == full and scene.hud.toast_text().contains("waits"),
		"bag full: reward waits, bag unchanged", scene.hud.toast_text())
	await _press(&"interact")
	t.check(not st().survey.reward_claimed and st().bag.to_array() == full and st().survey.repaired, "pressing again with a full bag: still waiting")
	t.check((scene.get_node("Level/ForestRoute/SurveyRamp/Barrier/CollisionShape3D") as CollisionShape3D).disabled,
		"ramp still open with the reward waiting")
	# Save point 2: repaired, reward not taken.
	await _reload()
	t.check(st().survey.repaired and not st().survey.reward_claimed
		and (scene.get_node("Level/ForestRoute/SurveyRamp/Barrier/CollisionShape3D") as CollisionShape3D).disabled
		and scene._objective_text().contains("Take the station reward"), "reload 2 (repaired, reward waiting): ramp open, objective", scene._objective_text())
	st().bag.load_array([{"item_id": "ore_cyan", "count": 1}])
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	await _press(&"interact")
	t.check(st().survey.reward_claimed and st().bag.count("battery") == 2 and st().bag.count("trail_ration") == 1, "came back: +2 cells, +1 ration")
	await _press(&"interact")
	t.check(st().bag.count("battery") == 2 and st().bag.count("trail_ration") == 1, "E again: reward once")
	t.check(scene._prompt_text().contains("return ramp open"), "station prompt: ramp open", scene._prompt_text())


func _down_the_ramp_and_home() -> void:
	t.check(await _go([Vector3(-18.2, 0, 2.0), Vector3(-17.0, 0, 2.0)]), "to the top of the return ramp")
	var min_y := 9.0
	var ok := true
	player.sim_move = Vector2(1, 0)
	for frame in 400:
		await t.physics_frame
		var p := player.global_position
		min_y = minf(min_y, p.y)
		if p.x > -8.9:
			break
	player.sim_move = Vector2.ZERO
	await _frames(4)
	var p2 := player.global_position
	t.check(p2.x > -9.2 and absf(p2.y) < 0.08 and player.is_on_floor() and st().survey.shortcut_used, "walked down the return ramp to the trail",
		str(p2))
	t.check(scene._objective_text().contains("Return to the ship"), "objective -> return to the ship", scene._objective_text())
	# Save point 3: after the shortcut.
	await _reload()
	t.check(st().survey.shortcut_used and player.global_position.distance_to(p2) < 0.6 and scene._objective_text().contains("Return to the ship"),
		"reload 3 (after the ramp): spot and objective kept", str(player.global_position))
	var ok2 := await _go([Vector3(-6.5, 0, 4.5), Vector3(0, 0, 10.2), Vector3(0, 0, 12.6), Vector3(0.3, 0.45, 14.2)], 1600)
	await _frames(4)
	t.check(ok2 and st().location == "ship" and st().survey.complete and scene._objective_text().find("Survey") == -1,
		"back aboard: survey complete", scene._objective_text())


func _unload_and_return_up_the_ramp() -> void:
	var old_north: WeakRef = weakref(S().resident.get("SurveyNorth"))
	t.check(await _go([Vector3(0, 0, 12.6), Vector3(0, 0, 10.2), Vector3(8, 0, 10.2)], 1600), "walked far east")
	await _frames(3)
	t.check(S().resident.is_empty() and (old_north.get_ref() == null), "all survey chunks freed", str(S().resident.keys()))
	t.check(await _go([Vector3(0, 0, 10.2), Vector3(-6.5, 0, 4.5), Vector3(-8.6, 0, 2.0)], 1600), "back to the ramp bottom")
	t.check(S().resident.has("SurveyRamp") and (scene.get_node("Level/ForestRoute/SurveyRamp/Barrier/CollisionShape3D") as CollisionShape3D).disabled,
		"ramp chunk rebuilt open")
	player.sim_move = Vector2(-1, 0)
	for frame in 400:
		await t.physics_frame
		if player.global_position.x < -17.0:
			break
	player.sim_move = Vector2.ZERO
	await _frames(3)
	t.check(absf(player.global_position.y - 2.4) < 0.08 and player.is_on_floor(), "walked up the rebuilt ramp onto the ridge", str(player.global_position))
	await _go([Vector3(-17.6, 0, -7.6)])
	player.sim_aim_point = _point("Level/ForestRoute/SurveyNorth/Station")
	await _frames(3)
	var parts_resident := 0
	for id in st().survey.part_ids():
		var n := _part_node(id)
		if n and (n.get_node("Use") as Interactable).enabled:
			parts_resident += 1
	t.check(parts_resident == 0 and (scene.get_node("Level/ForestRoute/SurveyNorth/Station/Sign") as Label3D).text.contains("ONLINE"),
		"rebuilt chunks: no part to pick again, station still ONLINE")
	var counts := {}
	for n in scene.get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it.kind.begins_with("survey_"):
			counts[it.target_id] = int(counts.get(it.target_id, 0)) + 1
	t.check(counts.get("survey_station", 0) == 1 and counts.values().max() == 1, "each survey interactable exists once", str(counts))


func _beacon_keeps_parts() -> void:
	# Fresh survey: two parts in the bag, then the explorer goes down on the ridge.
	var fresh := GameState1B.new(scene._db)
	fresh.checkpoint_position = Vector3(-18.2, 2.4, 3.6)
	fresh.location = "planet"
	scene.state = fresh
	scene._apply_world()
	await _frames(4)
	await _go([Vector3(-19.0, 0, 3.6)])
	await _aim_e(_part_node("survey_part_a").global_position)
	await _go([Vector3(-17.5, 0, -3.2)])
	await _aim_e(_part_node("survey_part_b").global_position)
	t.check(st().bag.count("survey_part") == 2, "two parts in the bag")
	player.take_hit(99)
	await _frames(120)
	t.check(st().beacon != null and st().bag.count("survey_part") == 0 and scene._objective_text().contains("Beacon"),
		"down on the ridge: parts in a Beacon; Beacon objective outranks the survey", scene._objective_text())
	var bp: Vector3 = st().beacon.position
	t.check(absf(bp.y - 2.4) < 0.1, "Beacon lies on the ridge floor", str(bp))
	await _place(bp + Vector3(0, 0.05, 0.9), bp)
	await _frames(3)
	await _press(&"interact")
	t.check(st().beacon == null and st().bag.count("survey_part") == 2 and scene._objective_text().contains("(2/3)"),
		"Beacon recovered: parts back, survey resumes", scene._objective_text())


func _unsafe_ramp_checkpoint() -> void:
	scene.save_game("manual")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SURVEY_SAVE))
	d.checkpoint_position = [-13.0, 1.05, 2.0]
	var f := FileAccess.open(SURVEY_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	scene.load_game()
	await _frames(4)
	var p := player.global_position
	var near := INF
	for m in scene.get_node("Level/ForestRoute/Survey/SafePoints").get_children():
		near = minf(near, (m as Node3D).global_position.distance_to(p))
	t.check(near < 0.3 and player.is_on_floor() and st().bag.count("survey_part") == 2, "checkpoint on the streamed ramp: nearest survey safe point, items kept",
		str(p))


func _presurvey_save() -> void:
	var text := FileAccess.get_file_as_string(PRESURVEY)
	var raw: Dictionary = JSON.parse_string(text)
	t.check(not raw.has("lookout_survey") and raw.has("forest_route") and raw.has("forest_camp"), "fixture: SaveV3 from the Lookout build (no survey block)")
	var f := FileAccess.open(SURVEY_SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	t.check(scene.load_game() == SaveService.Status.OK, "pre-survey save loads", scene.saver.last_error)
	await _frames(3)
	t.check(not st().survey.started and st().survey.parts.is_empty() and not st().survey.repaired, "survey area starts fresh")
	var same_bag := true
	for stack in raw.bag:
		same_bag = same_bag and st().bag.count(String(stack.item_id)) == int(stack.count)
	t.check(same_bag and st().bag.to_array().size() == raw.bag.size() and st().camp.powered and st().route.gathered.has("route_fruit_a")
		and st().p2.ember_following() and st().p2b.ember_gear() == "spore_rebreather" and st().pet_status == "working",
		"bag, camp, River Glade progress, Emberling + rebreather and Lumen kept")
	t.check(not (scene.get_node_or_null("Level/ForestRoute/SurveyRamp/Barrier/CollisionShape3D") as CollisionShape3D).disabled
		if scene.has_node("Level/ForestRoute/SurveyRamp/Barrier") else true, "ramp barrier back in place for a fresh survey")
