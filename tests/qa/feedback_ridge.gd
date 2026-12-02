extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1

func run() -> void:
	InputSetup.ensure_actions()
	for key in [KEY_SHIFT, KEY_META, KEY_S, KEY_PRINT]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		check(not event.is_action("dash"), "capture key %d cannot dash" % key)
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	check(space.is_action("dash"), "Space dashes")
	var scene: ForestLanding = load("res://scenes/world/forest_landing.tscn").instantiate()
	scene.autosave = false
	scene.load_save_on_start = false
	scene.save_path = "user://test_saves/feedback.json"
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	var player := scene.player
	player.use_sim_input = true
	var ore: OreNode
	for candidate in get_nodes_in_group("ore_nodes"):
		if candidate.target_id == "cyan_landing_a":
			ore = candidate
	var charges := int(scene.state.ore_charges[ore.target_id])
	scene.state.bag.add("ore_violet", 99)
	check(scene.state.bag.space_for("ore_cyan") == 0, "three bag slots filled")
	scene.start_mining(ore)
	check(scene.mining == null and int(scene.state.ore_charges[ore.target_id]) == charges, "full bag refuses swing and preserves deposit")
	scene.state.deposit()
	player.global_position = ore.global_position
	scene.start_mining(ore)
	scene._tick_mining(0.30)
	check(scene.state.bag.count("ore_cyan") == 1 and int(scene.state.ore_charges[ore.target_id]) == charges - 1, "after unloading, one strike adds one cyan and consumes one charge")
	scene._end_mining()
	player.global_position = Vector3(32, 0.1, -8)
	for i in 20:
		await physics_frame
	player.sim_move = Vector2.UP
	for i in 110:
		await physics_frame
	player.sim_move = Vector2.ZERO
	check(player.is_on_floor() and player.global_position.z < -14, "walk from hollow into Crescent Ridge")
	check(scene.rover_ctl.safe_point_for(player.global_position) != null, "new ridge checkpoint has a safe floor")
	player.sim_move = Vector2.DOWN
	for i in 110:
		await physics_frame
	check(player.is_on_floor() and player.global_position.z > -11, "walk back across former boundary")
	quit(failures)
