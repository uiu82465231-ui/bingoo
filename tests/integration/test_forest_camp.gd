extends "res://tests/integration/test_phase2b_scene.gd"

func use_station(station: String, action := &"interact") -> void:
	var point := _point("Level/ForestCamp/%s/Use" % station)
	await _place(point + Vector3(0, 0, -1.15), point)
	t.check(scene.interact_target != null and scene.interact_target.target_id == "camp_" + station.to_lower(),
		"player targets forest camp " + station)
	await _press(action)

func run(runner) -> void:
	t = runner
	_test_atomicity_and_migration()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = "user://test_saves/forest_camp.json"
	scene.saver = SaveService.new(scene.save_path)
	scene.saver.delete_save()
	var closed_nav_key := player.click_orders._nav_key()
	var start := st().bag.count("battery")
	st().bag.add("ore_cyan", 3)
	await use_station("Generator")
	await _press(&"interact")
	t.check(st().camp.standing() == "FRIENDLY" and st().bag.count("ore_cyan") == 1, "repair consumes real ore once")
	t.check(scene._prompt_text() == "FRIENDLY camp · Generator running", "generator prompt follows the repair", scene._prompt_text())
	t.check(player.click_orders._nav_key() != closed_nav_key, "click navigation selects a new map for the open camp gate")
	await _place(Vector3(14,0,8.5), Vector3(14,0,6))
	t.check(await _walk([Vector3(14,0,5.8)], 100), "walk through powered shortcut")
	await use_station("Trader")
	await _press(&"interact")
	t.check(st().bag.count("battery") == start + 2, "repair reward grants two real cells once")
	await use_station("Trader", &"craft")
	await _press(&"craft")
	t.check(st().bag.count("ore_cyan") == 0 and st().bag.count("battery") == start + 3, "trade spends one ore and rejects unpaid repeat")
	await _at_cockpit()
	await _press(&"interact")
	await _press(&"interact")
	t.check(st().planet_id == Phase2BState.MOON and not scene.get_node("Level/ForestCamp").can_process(), "forest camp disabled on moon")
	await _reload()
	t.check(st().camp.claimed and st().bag.count("battery") == start + 3, "SaveV3 on moon keeps paid reward and cells")
	await _at_cockpit()
	await _press(&"interact")
	await _press(&"interact")
	t.check(st().planet_id == Phase2BState.HOME and scene.get_node("Level/ForestCamp/Gate/Solid").disabled, "return to powered forest gate")
	await use_station("Trader")
	t.check(st().bag.count("battery") == start + 3, "return trip cannot renew reward")
	await use_station("Cache")
	await _press(&"interact")
	t.check(scene._prompt_text() == "HOSTILE camp · Cache empty", "cache prompt follows the raid", scene._prompt_text())
	t.check(scene.save_game("manual"), "save raided camp to disk")
	scene.queue_free()
	await t.process_frame
	scene = (load(SCENE) as PackedScene).instantiate()
	scene.save_path = "user://test_saves/forest_camp.json"
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	t.root.add_child(scene)
	t.current_scene = scene
	await t.physics_frames(5)
	player = scene.player
	player.use_sim_input = true
	player.use_sim_aim = true
	t.check(scene.load_status == SaveService.Status.OK and st().camp.looted, "fresh game scene reads raided camp at boot")
	await use_station("Cache")
	await use_station("Trader")
	t.check(st().camp.standing() == "HOSTILE" and st().bag.count("battery") == start + 6, "loot survives reload, no second raid or reward")
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _test_atomicity_and_migration() -> void:
	var state := GameState1B.new()
	var bag := Inventory.new(state.db, 1)
	bag.add("ore_cyan", 4)
	state.camp.act("camp_generator", bag)
	state.camp.act("camp_trader", bag)
	state.camp.act("camp_cache", bag)
	state.camp.act("camp_trade", bag)
	t.check(bag.count("ore_cyan") == 2 and bag.total() == 2 and not state.camp.claimed and not state.camp.looted,
		"full bag keeps payment, reward eligibility and unlooted cache")
	bag.remove({"ore_cyan": 1})
	state.camp.act("camp_trade", bag)
	t.check(bag.total() == 1 and bag.count("battery") == 1, "trade can use the slot freed by payment")
	var legacy := SaveService.new().snapshot(state)
	legacy.erase("forest_camp")
	t.check(state.load_dict(legacy).is_empty() and state.camp.standing() == "NEUTRAL", "existing SaveV3 starts with neutral forest camp")
	legacy.forest_camp = {"claimed": true, "powered": false, "looted": false}
	t.check(not state.load_dict(legacy).is_empty() and not state.camp.claimed, "invalid paid reward without power rejected atomically")
	var hostile := ForestCamp.new()
	var hb := Inventory.new(state.db, 3)
	hb.add("ore_cyan", 3)
	hostile.act("camp_generator", hb)
	hostile.act("camp_cache", hb)
	t.check(hostile.act("camp_trader", hb).contains("hostile: no repairs") and hostile.act("camp_trade", hb).contains("hostile: no repairs")
		and hostile.act("camp_cache", hb).begins_with("Cache empty") and hb.count("ore_cyan") == 1 and hb.count("battery") == 3,
		"hostile camp: trader refusals name the reason; cache says empty; nothing paid")
