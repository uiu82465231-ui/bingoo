extends SceneTree
## Production Standard loop. Every movement leg uses PlayerController input.
## Resources enter the bag only through the live ore, shore, farm and crafting interactions.

const SAVE := "user://test_saves/s14_standard.json"
const LANDING := "res://scenes/world/forest_landing.tscn"

var game: ForestLanding
var player: PlayerController
var passed := 0
var failed := 0
var capture_saves := OS.get_cmdline_user_args().has("--capture-saves")


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s %s" % ["PASS" if ok else "FAIL", description])


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _press(action: StringName) -> void:
	game.sim_press(action)
	await _frames(3)


func _walk(to: Vector3, tolerance := 0.3, limit := 520) -> bool:
	player.sim_move = Vector2.ZERO
	await _frames(2)
	for i in limit:
		var delta := to - player.global_position
		if Vector2(delta.x, delta.z).length() <= tolerance:
			player.sim_move = Vector2.ZERO
			await _frames(4)
			return true
		player.sim_move = Vector2(delta.x, delta.z).normalized()
		await physics_frame
	player.sim_move = Vector2.ZERO
	var hits := PackedStringArray()
	for i in player.get_slide_collision_count():
		var collider = player.get_slide_collision(i).get_collider()
		if collider is Node:
			hits.append(String(collider.get_path()))
	print("  walk stalled at %s toward %s (%s)" % [player.global_position, to, ",".join(hits)])
	return false


func _use(target: Interactable) -> bool:
	if not await _walk(target.global_position, 0.9 if target is OreNode else 0.38, 300):
		return false
	player.sim_aim_point = target.global_position
	await _frames(5)
	if game.interact_target != target:
		print("  wanted %s, selected %s at %s" % [target.target_id, game.interact_target.target_id if game.interact_target else "", player.global_position])
		return false
	await _press(&"interact")
	return true


func _capture(label: String) -> void:
	if not capture_saves:
		return
	var path := "user://test_saves/s14_evidence"
	DirAccess.make_dir_recursive_absolute(path)
	var snapshot := game.saver.snapshot(game.state)
	snapshot.checkpoint_position = GameState1B.vec_to_array(player.global_position)
	var file := FileAccess.open("%s/%s.json" % [path, label], FileAccess.WRITE)
	file.store_string(JSON.stringify(snapshot))


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	game = (load(LANDING) as PackedScene).instantiate()
	game.save_path = SAVE
	game.survival_rules = "space"
	game.load_save_on_start = false
	root.add_child(game)
	current_scene = game
	await _frames(5)
	game.new_game()
	player = game.player
	player.use_sim_input = true
	player.use_sim_aim = true
	await _frames(8)
	_test_save_rules()
	_test_hazard_positions()
	_capture("01-launch")
	if not await _standard_loop():
		_check(false, "complete Standard survival route")
	game.queue_free()
	await process_frame
	await process_frame
	SaveService.new(SAVE).delete_save()
	print("PASSED %d FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_save_rules() -> void:
	var save := SaveService.new(SAVE)
	var legacy := GameState1B.new(game.state.db)
	var old_text := FileAccess.get_file_as_string("res://tests/fixtures/saves/save_v3_from_2b.json")
	_check(save.import_json(old_text, legacy) == SaveService.Status.OK and not legacy.habitat.enabled,
		"legacy SaveV3 loads with its original rules")
	var raw := save.snapshot(game.state)
	raw.habitat_s14.energy_kj = -1.0
	_check(save.import_json(JSON.stringify(raw), legacy) == SaveService.Status.INVALID, "invalid habitat energy rejected")
	raw.save_version = 999
	_check(save.import_json(JSON.stringify(raw), legacy) == SaveService.Status.UNSUPPORTED_VERSION, "unsupported save version rejected")
	_check(save.import_json("{broken", legacy) != SaveService.Status.OK, "corrupted save rejected")
	var suit := HabitatStateS14.new()
	var dive := UnderwaterState.new(game.state.db)
	dive.oxygen = 80.0
	for i in 180:
		suit.step_air(dive, 1.0, 0.0, HabitatStateS14.EVA_DRAIN)
	_check(dive.oxygen == 0.0 and suit.step_air(dive, 3.0, 0.0, 1.0), "tank depletes and suffocation pulses")
	suit.step_air(dive, 8.0, HabitatStateS14.REFILL_PER_S, 0.0)
	_check(dive.oxygen == dive.max_oxygen(), "refill is capped at suit capacity")


func _test_hazard_positions() -> void:
	var targets := {}
	for z in range(80, 800, 32):
		for x in range(80, 800, 32):
			var biome := game.state.frontier.biome_at(x, z)
			if not targets.has(biome):
				targets[biome] = Vector3(x, 0.0, z)
	var protection := {
		BiomeMapS12.CRATER: "rad_lining", BiomeMapS12.FOREST: "spore_filter",
		BiomeMapS12.SEA: "pressure_seal", BiomeMapS12.HIGHLANDS: "thermal_sheet",
	}
	for biome: String in protection:
		if not targets.has(biome):
			_check(false, "surface biome %s found" % biome)
			continue
		var p: Vector3 = targets[biome]
		var diving := biome == BiomeMapS12.SEA
		var exposure := game.habitat_ctl.exposure_at(p, true, diving, false)
		var wrapped := game.habitat_ctl.exposure_at(p + Vector3(WorldWrap.WIDTH, 0.0, -WorldWrap.HEIGHT), true, diving, false)
		_check(exposure.warning != "" and exposure == wrapped, "%s warns at the same wrapped location" % biome)
		game.state.tools.append(protection[biome])
		_check(game.habitat_ctl.exposure_at(p, true, diving, false).warning == "", "%s gear mitigates its hazard" % biome)
		game.state.tools.erase(protection[biome])
		_check(game.habitat_ctl.exposure_at(p, false, diving, false).warning == "", "%s stops at shelter" % biome)


func _standard_loop() -> bool:
	_check(game.state.habitat.enabled and game.state.p2.difficulty == "standard" and game.state.bag.is_empty(),
		"new Standard game starts without resource grants")
	_check(game.state.exp4q.current_opening_prompt().title == "Emergency Touchdown", "new Standard game shows the EVA opening")
	if not await _walk(Vector3(0.0, 0.0, 9.6)):
		return false
	for id in ["cyan_landing_a", "cyan_landing_b"]:
		var ore: OreNode
		for node in get_nodes_in_group("ore_nodes"):
			if node is OreNode and node.target_id == id:
				ore = node
				break
		if ore == null or not await _use(ore):
			return false
		await _frames(175)
		await _press(&"interact")
		await _frames(175)
	_check(game.state.bag.count("ore_cyan") == 4, "mined starter cyan ore through E and the normal mining timer")
	if game.state.bag.count("ore_cyan") != 4:
		return false
	var h := game.habitat_ctl
	var center := HomeControllerS11.CENTER
	var door := (HomeControllerS11.DOOR_TOWARD - center).normalized()
	var outside := center + door * 2.0
	if not await _walk(Vector3(5.1, 0, 10.8)) or not await _walk(Vector3(8.9, 0, 11.6)) or not await _walk(Vector3(12.4, 0, 11.9)) \
		or not await _walk(Vector3(12.4, 0, 8.15)) or not await _walk(Vector3(14.7, 0, 8.15)) or not await _walk(outside) or not await _walk(center):
		return false
	_check(game.home_ctl.player_inside and not game.home_ctl.upper.visible, "walk into the dome through the airlock and see the cutaway")
	if not await _use(h.points[HabitatControllerS14.GENERATOR]):
		return false
	_check(game.state.habitat.repaired, "repair consumes the mined ore and starts life support")
	_capture("02-habitat")
	print("METRIC repair_seconds=%.2f" % (game.state.game_time_ms / 1000.0))
	await _press(&"craft")
	_check(game.state.bag.count("water_raw") == 1, "produce Raw Water from the powered condenser")
	if not await _use(h.points[HabitatControllerS14.CHARGER]):
		return false
	await _frames(65)
	_check(game.state.uw.oxygen >= game.state.uw.max_oxygen() - 1.0 and game.state.flashlight_charge > 12.0,
		"powered air and suit charging work inside the dome")
	if not await _use(h.points[HabitatControllerS14.FABRICATOR]):
		return false
	_check(game.phase4j_ui.active_tab == "habitat_fabricator", "E opens the powered Fabricator")
	game.phase4j_ui.commission_hydroponics()
	var reserve := game.state.habitat.energy_kj
	var ore_before := game.state.bag.count("ore_cyan")
	_check(game.phase4j_ui.craft_habitat_recipe("craft_oxygen_capsule") != "" and game.state.habitat.energy_kj == reserve
		and game.state.bag.count("ore_cyan") == ore_before, "failed fabrication preserves energy and materials")
	_check(game.phase4j_ui.craft_habitat_recipe("craft_algae_culture") == "", "fabricate an O2 Algae Culture")
	game.phase4j_ui.close()
	if not await _walk(center) or not await _walk(outside):
		return false
	_check(not game.home_ctl.player_inside and game.home_ctl.upper.visible, "exit the airlock and restore the roof")
	if not await _walk(Vector3(14.7, 0, 8.15)) or not await _walk(Vector3(12.4, 0, 8.15)) \
		or not await _walk(Vector3(12.4, 0, 11.8)):
		return false
	var plot: Node3D = game.farm_ctl.visuals.get("habitat_plot_a")
	if plot == null or not await _use(plot.get_node("Use")):
		return false
	_check(game.state.farm.stage("habitat_plot_a") == FarmingState.STAGE_SPROUT, "culture has a visible initial stage")
	await _press(&"interact")
	print("METRIC planting_seconds=%.2f" % (game.state.game_time_ms / 1000.0))
	_check(game.state.farm.is_watered("habitat_plot_a"), "feeding consumes Raw Water")
	var o2 := game.state.uw.oxygen
	var progress := game.state.farm.progress_pm("habitat_plot_a")
	await _press(&"toggle_inventory")
	await _frames(120)
	_check(game.state.uw.oxygen == o2 or absf(game.state.uw.oxygen - o2) < 0.05, "EVA time freezes in Inventory")
	_check(game.state.farm.progress_pm("habitat_plot_a") <= progress + 1, "growth freezes in Inventory")
	await _press(&"star_map_close")
	if game.phase4j_ui.is_open():
		game.phase4j_ui.close()
	await _frames(2)
	await _frames(2100)
	_check(game.state.farm.stage("habitat_plot_a") == FarmingState.STAGE_GROWING, "powered simulation reaches visibly growing stage")
	await _frames(2700)
	_check(game.state.farm.is_mature("habitat_plot_a"), "powered simulation reaches harvest-ready stage")
	_capture("03-hydroponics")
	if not await _use(plot.get_node("Use")):
		return false
	print("METRIC harvest_seconds=%.2f" % (game.state.game_time_ms / 1000.0))
	_check(game.state.bag.count("glowroot") + game.state.locker.count("glowroot") == 2
		and game.state.farm.harvests == 1, "harvest gives two O2 Algae in the standard inventory")
	await _press(&"interact")
	_check(game.state.farm.harvests == 1, "repeated use does not repeat the harvest")
	if not await _walk(Vector3(12.4, 0, 11.8)) or not await _walk(Vector3(12.4, 0, 8.15)) or not await _walk(Vector3(14.7, 0, 8.15)) \
		or not await _walk(outside) or not await _walk(center) or not await _use(h.points[HabitatControllerS14.FABRICATOR]):
		return false
	_check(game.phase4j_ui.craft_habitat_recipe("craft_oxygen_capsule") == "", "process O2 Algae into an Oxygen Capsule")
	game.phase4j_ui.close()
	if not await _walk(center) or not await _walk(outside) or not await _walk(Vector3(14.0, 0, 8.4)):
		return false
	await _frames(130)
	var before := game.state.uw.oxygen
	await _press(&"use_o2_canister")
	_check(game.state.uw.oxygen > before and game.state.bag.count("oxygen_capsule") == 0, "take the capsule on a real EVA")
	if not await _walk(outside) or not await _walk(center):
		return false
	_check(game.save_game("s14_qa"), "save inside the Habitat")
	var power := game.state.flashlight_charge
	var count := game.state.farm.harvests
	_check(game.load_game() == SaveService.Status.OK and game.load_game() == SaveService.Status.OK, "repeated SaveV3 reload succeeds")
	await _frames(8)
	_check(game.home_ctl.player_inside and not game.home_ctl.upper.visible, "reload inside the dome restores the cutaway")
	_check(game.state.farm.harvests == count and game.state.bag.count("oxygen_capsule") == 0
		and absf(game.state.flashlight_charge - power) < 0.02, "reload preserves harvest, consumable and battery state")
	if not await _use(h.points[HabitatControllerS14.CONSOLE]):
		return false
	_check(game.phase4j_ui.active_tab == "habitat_ship_console" and game.state.habitat.installed.is_empty()
		and (game.phase4j_ui._body_host.get_node_or_null("RepairProgress") as Label).text == "Installed 0/3",
		"ship console opens with all three parts missing")
	_check(game.state.exp4q.opening_done and game.state.habitat.console_seen,
		"the survival opening completes after the actual console interaction")
	_capture("04-console")
	await _press(&"star_map_close")
	_check(not game.phase4j_ui.is_open(), "Esc closes the station panel")
	if not await _walk(center):
		return false
	var before_z := player.global_position.z
	player.sim_move = Vector2(0.0, 1.0)
	await _frames(65)
	player.sim_move = Vector2.ZERO
	_check(player.global_position.z > before_z + 0.3 and game.home_ctl.player_inside
		and player.global_position.z < center.z + HomeControllerS11.R_IN, "solid habitat wall stops movement while the roof is cut away")
	print("METRIC scene_nodes=%d objects=%d" % [root.get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_COUNT)])
	return true
