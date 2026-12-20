extends SceneTree
## QA verification for Dash focus/modifiers, real-input Ore Mining, HUD viewports,
## and Crescent Ridge chunk unload/reload + save/reload.

const SAVE := "user://test_saves/overhaul_qa.json"
var failures := 0
var passed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("  ok   ", label)
	else:
		failures += 1
		print("  FAIL ", label)

func _key_ev(code: Key, ctrl := false, alt := false, meta := false, shift := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	ev.alt_pressed = alt
	ev.meta_pressed = meta
	ev.shift_pressed = shift
	return ev

func _run() -> void:
	InputSetup.ensure_actions()
	SaveService.new(SAVE).delete_save()

	# 1. Dash key & modifier / screenshot / focus checks
	check(PlayerController.dash_event_allowed(_key_ev(KEY_SPACE)), "Space alone is allowed to dash")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_SHIFT)), "Shift alone does not dash")
	check(InputMap.event_is_action(_key_ev(KEY_SHIFT), &"handbrake"), "Shift is Rover handbrake")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_S, false, false, true, true)), "Win+Shift+S cannot dash")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_SHIFT, false, true, false, true)), "Alt+Shift cannot dash")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_PRINT)), "Print Screen cannot dash")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_SPACE, false, true, false, false)), "Alt+Space blocked from dashing")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_SPACE, false, false, true, false)), "Meta+Space blocked from dashing")
	check(not PlayerController.dash_event_allowed(_key_ev(KEY_SPACE, true, false, false, false)), "Ctrl+Space blocked from dashing")

	var scene: ForestLanding = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate()
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 12:
		await physics_frame

	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true

	# Focus-out drops buffered dash so returning to window never dashes unexpectedly.
	p.dash._cooldown_left = 0.05
	p.dash.request(Vector3.RIGHT)
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	for i in 10:
		await physics_frame
	check(not p.dash.is_active(), "focus-out cancels buffered dash on return")

	# 2. Ore mining end-to-end via interact [E] (not direct mine_hit())
	var ore: OreNode = null
	for c in get_nodes_in_group("ore_nodes"):
		if c.target_id == "cyan_landing_a":
			ore = c
	check(ore != null, "cyan_landing_a ore node found")
	var start_charges := int(scene.state.ore_charges[ore.target_id])
	# Stand near ore facing AWAY -> not targetable
	p.reset_to(ore.global_position + Vector3(1.2, 0.05, 0.0))
	p.sim_aim_point = ore.global_position + Vector3(4.0, 0.0, 0.0)
	for i in 6:
		await physics_frame
	check(scene.interact_target != ore, "facing away from ore does not target it")

	# Face toward ore -> prompt appears -> press E -> wait for strike
	p.sim_aim_point = ore.global_position
	for i in 6:
		await physics_frame
	check(scene.interact_target == ore and scene.hud.prompt_text().contains("Mine"), "facing ore shows Mine prompt")
	scene.sim_press(&"interact")
	for i in 35:
		await physics_frame
	check(scene.state.bag.count("ore_cyan") == 1 and int(scene.state.ore_charges[ore.target_id]) == start_charges - 1,
		"E strike adds 1 cyan ore to Bag and decrements deposit by 1")
	# 4V-06 made the bag row one cell per stack (icon or initials chip + "xN" label), so the old
	# "row has >= 2 children" test no longer measured anything. Same meaning: the row shows the ore
	# the player just mined with its icon and its count.
	var bag_cell_ok := false
	for cell in scene.hud._bag_row.get_children():
		if cell.is_queued_for_deletion() or not (cell is HBoxContainer):
			continue
		var has_count := false
		for part in cell.get_children():
			if part is Label and (part as Label).text == "x1":
				has_count = true
		if has_count and cell.get_child_count() >= 2:
			bag_cell_ok = true
	check(bag_cell_ok, "HUD Bag row updated with item icon & count")

	# Cancel before strike by moving away
	var charges_before_cancel := int(scene.state.ore_charges[ore.target_id])
	scene.sim_press(&"interact")
	for i in 4:
		await physics_frame
	p.sim_move = Vector2.RIGHT
	for i in 10:
		await physics_frame
	p.sim_move = Vector2.ZERO
	for i in 10:
		await physics_frame
	check(int(scene.state.ore_charges[ore.target_id]) == charges_before_cancel, "moving before strike cancels mining without losing charge")

	# Stacking on same slot when mining second time
	p.reset_to(ore.global_position + Vector3(1.2, 0.05, 0.0))
	p.sim_aim_point = ore.global_position
	for i in 6:
		await physics_frame
	scene.sim_press(&"interact")
	for i in 35:
		await physics_frame
	check(scene.state.bag.count("ore_cyan") == 2 and scene.state.bag.stacks.size() == 1, "second cyan stacks cleanly in same Bag slot")

	# Save K and reload -> verify Bag count & remaining ore deposit charges
	scene.save_game("manual")
	scene.load_game()
	for i in 8:
		await physics_frame
	check(scene.state.bag.count("ore_cyan") == 2 and int(scene.state.ore_charges[ore.target_id]) == start_charges - 2,
		"K save & reload preserves Bag ore count and remaining deposit charges")

	# Full bag blocks mining before starting swing; deposit & re-mine works on another node
	var ore_b: OreNode = null
	for c in get_nodes_in_group("ore_nodes"):
		if c.target_id == "cyan_landing_b":
			ore_b = c
	scene.state.bag.add("ore_violet", 99)
	scene.state.bag.add("battery", 99)
	scene.state.bag.add("ore_cyan", 99)
	var b_charges := int(scene.state.ore_charges[ore_b.target_id])
	p.reset_to(ore_b.global_position + Vector3(-1.2, 0.05, 0.0))
	p.sim_aim_point = ore_b.global_position
	for i in 6:
		await physics_frame
	scene.sim_press(&"interact")
	for i in 10:
		await physics_frame
	check(scene.mining == null and int(scene.state.ore_charges[ore_b.target_id]) == b_charges and scene.hud.toast_text().contains("Bag full"),
		"full Bag alerts before swing and preserves deposit")
	scene.state.deposit()
	for i in 4:
		await physics_frame
	scene.sim_press(&"interact")
	for i in 35:
		await physics_frame
	check(scene.state.bag.count("ore_cyan") == 1 and int(scene.state.ore_charges[ore_b.target_id]) == b_charges - 1,
		"after depositing, mining resumes and adds 1 cyan ore")

	# 3. HUD viewports + F3 toggle + Bag full + Beacon & Pod active
	scene.state.beacon = {"id": "b1", "planet_id": "forest_planet", "position": Vector3(2, 0, 8), "loot": [{"item_id": "ore_cyan", "count": 1}]}
	scene.state.pet_status = GameState1B.STATUS_IN_POD
	scene.state.pod_position = Vector3(4, 0, 8)
	for sz in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(800, 600)]:
		root.size = sz
		for i in 4:
			await process_frame
		var root_ctrl := scene.hud.get_node("Root") as Control
		var vr := root_ctrl.get_global_rect()
		var help := scene.hud.get_node("Root/Help") as Control
		var p2b := scene.hud.get_node("Root/Phase2BLine") as Control
		var hr := help.get_global_rect()
		var pr := p2b.get_global_rect()
		check(hr.position.x >= vr.position.x - 1 and hr.end.x <= vr.end.x + 1 and hr.end.y <= vr.end.y + 1, "HUD Help inside viewport %s" % sz)
		check(pr.end.y <= hr.position.y + 2, "HUD Phase2BLine clear above Help at %s" % sz)
	scene.sim_press(&"toggle_debug")
	for i in 4:
		await physics_frame
	check(scene.hud.is_debug_visible(), "F3 shows debug info")
	scene.sim_press(&"toggle_debug")
	for i in 4:
		await physics_frame
	check(not scene.hud.is_debug_visible(), "F3 hides debug info while HUD stays readable")

	# 4. Crescent Ridge chunk unload/reload & save/reload
	scene.state.beacon = null
	scene.state.pet_status = GameState1B.STATUS_SHIP
	scene.state.pod_position = null
	p.reset_to(Vector3(32.0, 0.1, -15.0))
	for i in 30:
		await physics_frame
	check(p.is_on_floor() and scene.rover_ctl.resident.has("QuarryHollow"), "Crescent Ridge loads with supported floor")
	scene.save_game("manual")
	# Move far away to unload QuarryHollow
	p.reset_to(Vector3(0.0, 0.5, 15.0))
	for i in 30:
		await physics_frame
	check(not scene.rover_ctl.resident.has("QuarryHollow"), "QuarryHollow unloads cleanly when far away")
	# Reload save on Crescent Ridge
	scene.load_game()
	for i in 30:
		await physics_frame
	check(p.is_on_floor() and p.global_position.z < -13.5 and scene.rover_ctl.resident.has("QuarryHollow"),
		"reload onto Crescent Ridge restores chunk & supported floor cleanly")

	SaveService.new(SAVE).delete_save()
	scene.free()
	print("----------------------------------------")
	print("OVERHAUL QA PASSED %d  FAILED %d" % [passed, failures])
	quit(failures)
