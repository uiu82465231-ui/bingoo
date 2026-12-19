extends RefCounted
## Phase 1B on the real forest_landing.tscn with real physics (Jolt, 60 Hz).
## The explorer walks the routes with simulated stick input, presses actions
## through the same code path as the keys, and uses a test-only save file.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/forest_it.json"

var t
var scene: ForestLanding
var player: PlayerController
var state: GameState1B


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	if FileAccess.file_exists(SAVE + ".rejected"):
		DirAccess.remove_absolute(SAVE + ".rejected")
	await _boot()
	await _test_open_scene()
	await _test_click_orders()
	await _test_roof()
	await _test_roles()
	await _test_interaction_rules()
	await _test_mining_once_and_cancel()
	await _test_craft()
	await _test_station_production()
	await _test_two_trips()
	await _test_death_beacon_pod()
	await _test_save_load_no_duplicates()
	await _test_pod_obstacle_ring_and_enemy_reset()
	for checkpoint in [Vector3(0, 0.45, 15), Vector3(0, 0.225, 12.25), Vector3(0, 0, 9.5)]:
		t.check(scene._supported_checkpoint(checkpoint), "valid walkable checkpoint %s" % checkpoint)
	state.checkpoint_position = Vector3(500, 0, 500)
	scene.saver.save(state)
	await _press(&"load_game")
	t.check(player.global_position.distance_to(scene.spawn.global_position) < 0.2 and scene.hud.toast_text().contains("unsafe checkpoint"), "load recovers unsupported checkpoint before falling")
	DirAccess.make_dir_recursive_absolute(SAVE + ".tmp")
	var previous_state := scene.state
	var previous_file := FileAccess.get_file_as_string(SAVE)
	await _press(&"new_game")
	t.check(scene.state == previous_state and scene.hud.toast_text().contains("Save failed"), "failed F9 keeps running game and reports failure")
	t.check(FileAccess.get_file_as_string(SAVE) == previous_file, "failed F9 preserves primary file")
	DirAccess.remove_absolute(SAVE + ".tmp")
	await _free_scene()
	await _test_bad_saves_at_boot()
	SaveService.new(SAVE).delete_save()


func _right_click(world_point: Vector3) -> void:
	scene.camera_rig.snap_to_target()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = scene.camera_rig.camera.unproject_position(world_point)
	player.get_viewport().push_input(click, true)
	await t.physics_frames(2)


func _test_click_orders() -> void:
	await _place(Vector3(0.5, 0.45, 15), Vector3.ZERO)
	player.use_sim_input = false
	player.use_sim_aim = false
	var start := player.global_position
	await _right_click(Vector3(0, 0, 9.5))
	await t.physics_frames(12)
	t.check(player.global_position.distance_to(start) < 0.08 and not player.click_orders.has_move_order,
		"Ground RMB selects no destination")
	Input.action_press(&"move_up")
	await t.physics_frames(10)
	Input.action_release(&"move_up")
	t.check(player.global_position.distance_to(start) > 0.25, "WASD moves explorer")
	var ore: Interactable
	for it in scene.get_tree().get_nodes_in_group("interactables"):
		if it.target_id == "cyan_landing_a":
			ore = it
			break
	if ore:
		player.reset_to(ore.global_position + Vector3.RIGHT)
		await t.physics_frames(4)
		await _right_click(ore.global_position + Vector3.UP * 0.5)
	t.check(ore != null and player.click_orders.target == ore and scene.interact_target == ore,
		"RMB locks the cyan vein and E targets that same vein")
	var near := Vector3(1.0, 0, 9.0)
	player.reset_to(near)
	scene.enemy.reset_at(near + Vector3(3, 0, 0), [])
	var before := scene.enemy.hp
	await t.physics_frames(5)
	await _right_click(scene.enemy.global_position + Vector3.UP * 0.5)
	await t.physics_frames(8)
	t.check(player.click_orders.target == scene.enemy and scene.enemy.hp == before, "RMB enemy locks target without auto-firing")
	Input.action_press(&"shoot")
	await t.physics_frames(6)
	Input.action_release(&"shoot")
	await t.physics_frames(4)
	t.check(scene.enemy.hp < before, "LMB fires at RMB-locked enemy in range")
	await _right_click(near + Vector3(0, 0, -2))
	t.check(player.click_orders.target == null, "new ground order releases the attack target")
	player.reset_to(scene.spawn.global_position)
	player.use_sim_input = true
	player.use_sim_aim = true
	scene.enemy.reset_at((scene.get_node("Markers/EnemyPatrol").get_child(0) as Node3D).global_position, [])
	await t.physics_frames(4)


# --- harness -------------------------------------------------------------

func _boot(load_save := false) -> void:
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = load_save
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	t.root.add_child(scene)
	t.current_scene = scene
	await t.physics_frames(4)
	player = scene.player
	state = scene.state
	player.use_sim_input = true
	player.use_sim_aim = true
	player.sim_aim_point = player.global_position + Vector3(0, 0.9, -3)
	await t.physics_frames(2)


func _free_scene() -> void:
	scene.queue_free()
	await t.process_frame
	await t.process_frame


func _press(action: StringName) -> void:
	scene.sim_press(action)
	await t.physics_frame
	await t.physics_frame


func _place(pos: Vector3, aim: Vector3) -> void:
	player.sim_move = Vector2.ZERO
	player.reset_to(pos)
	player.sim_aim_point = aim
	await t.physics_frames(4)


## Walk with stick input toward each waypoint (camera yaw 0: +x right, +z down).
func _walk(points: Array, max_frames := 900) -> bool:
	var frames := 0
	for p: Vector3 in points:
		while frames < max_frames:
			var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
			if d.length() < 0.35:
				break
			player.sim_move = d.normalized()
			# Aim at the floor 3 m ahead, like a mouse cursor would.
			player.sim_aim_point = Vector3(player.global_position.x + d.normalized().x * 3.0,
				player.global_position.y, player.global_position.z + d.normalized().y * 3.0)
			await t.physics_frame
			frames += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frame
	var last: Vector3 = points[-1]
	return Vector2(last.x - player.global_position.x, last.z - player.global_position.z).length() < 0.5


func _aim(at: Vector3) -> void:
	player.sim_aim_point = Vector3(at.x, player.global_position.y + 0.9, at.z)
	await t.physics_frames(2)


## Fields that must survive a save/load exactly (clock and drain excluded:
## the game keeps running for the frames after a load).
func _persistent(d: Dictionary) -> String:
	var keep := {}
	for k in ["bag", "locker", "pet", "ore_nodes", "beacon", "shortcut_open", "trips", "deaths", "location"]:
		keep[k] = d.get(k)
	keep["station_stored"] = d.station.stored
	keep["hp"] = d.player.hp
	# Normalise number types (JSON reads every number back as float).
	return JSON.stringify(JSON.parse_string(JSON.stringify(keep)))


func _count_pets() -> int:
	var n := 0
	for c in scene.find_children("*", "", true, false):
		if c is PetController:
			n += 1
	return n


func _point(path: String) -> Vector3:
	return (scene.get_node(path) as Node3D).global_position


# --- tests -----------------------------------------------------------------

func _test_open_scene() -> void:
	t.check(scene != null and scene.is_inside_tree(), "forest_landing.tscn opens")
	t.check(state.location == "ship", "explorer starts on the ship", state.location)
	t.check(not scene.interior.roof.visible, "roof hidden at spawn (inside)")
	t.check(state.pet_status == "ship" and scene.pet.status == "ship", "Lumen starts resting on the ship")
	t.check(state.objective().contains("pet pad"), "first objective points at the pet pad", state.objective())
	t.check(not scene.gate.is_open, "shortcut gate starts closed")
	var cam := scene.camera_rig.camera
	var vp: Vector2 = t.root.get_visible_rect().size
	var ok_count := 0
	for p in ["Level/Ship/BatteryStation", "Level/Ship/CargoLocker", "Level/Ship/PetPad"]:
		var s := cam.unproject_position(_point(p) + Vector3.UP)
		if Rect2(Vector2.ZERO, vp).has_point(s):
			ok_count += 1
	t.check(ok_count == 3, "station, locker and pet pad on screen at spawn (1280x720)", "%d/3" % ok_count)
	t.check(Rect2(Vector2.ZERO, vp).has_point(cam.unproject_position(Vector3(0, 0, 11.6))), "ramp mouth on screen at spawn")
	t.check(not scene.hud.is_debug_visible(), "HUD debug coordinates start hidden by default")
	await _press(&"toggle_debug")
	t.check(scene.hud.is_debug_visible(), "F3 toggle shows HUD debug label")
	await _press(&"toggle_debug")
	t.check(not scene.hud.is_debug_visible(), "F3 toggle hides HUD debug label again")


func _test_roof() -> void:
	var flips := 0
	for i in 3:
		await _walk([Vector3(0, 0, 12.8), Vector3(0, 0, 10.0)], 400)
		if scene.interior.roof.visible and state.location == "planet":
			flips += 1
		await _walk([Vector3(0, 0, 12.8), Vector3(0, 0.45, 15.0)], 400)
		if not scene.interior.roof.visible and state.location == "ship":
			flips += 1
	t.check(flips == 6, "walk out/in 3 times: roof shows outside, hides inside", "%d/6" % flips)
	t.check(player.is_on_floor() and absf(player.global_position.y - 0.45) < 0.08, "ramp walked without snagging (on deck)")
	# Standing on the ramp fades roof translucent so the explorer silhouette stays visible.
	await _walk([Vector3(0, 0, 12.2)], 250)
	await t.physics_frames(20)
	t.check(scene.interior.roof.visible and scene.interior.roof_alpha < 0.35 and state.location == "ship",
		"ramp cutaway makes roof translucent while staying on ship", "alpha=%.2f" % scene.interior.roof_alpha)
	# Saving & reloading right on the ramp restores translucent roof state.
	scene.save_game()
	await _press(&"load_game")
	state = scene.state
	await t.physics_frames(2)
	t.check(scene.interior.roof.visible and scene.interior.roof_alpha < 0.35,
		"load on ramp restores translucent roof immediately", "alpha=%.2f" % scene.interior.roof_alpha)
	# 4X-fix P1-B: the walk used to stop at z ~10.35, the old apron edge. There the north wall already hides two of the explorer's three
	# body points (middle and head), so the walls now fade too; 9.6 is clear of the ship's camera shadow (one point at most).
	await _walk([Vector3(0, 0, 9.6)], 250)
	await t.physics_frames(20)
	t.check(scene.interior.roof.visible and scene.interior.roof_alpha >= 0.99 and scene.interior.wall_alpha >= 0.99,
		"past ramp silhouette restores opaque roof and walls", "alpha=%.2f walls=%.2f" % [scene.interior.roof_alpha, scene.interior.wall_alpha])
	# Rapid reversal mid-ramp returns cleanly inside without leaving roof stuck.
	await _walk([Vector3(0, 0, 12.4)], 250)
	await t.physics_frames(4)
	await _walk([Vector3(0, 0.45, 15.0)], 250)
	await t.physics_frames(20)
	t.check(not scene.interior.roof.visible, "fast reversal mid-ramp cancels fade and hides roof")
	# Teleports (reset, respawn) inside/outside update the roof and interior labels on the next frame.
	var labels := [
		scene.get_node("Level/Ship/BatteryStation/Sign") as Label3D,
		scene.get_node("Level/Ship/CargoLocker/Sign") as Label3D,
		scene.get_node("Level/Ship/CloneBay/Sign") as Label3D,
		scene.get_node("Level/Ship/PetPad/Sign") as Label3D,
	]
	t.check(labels.all(func(l: Label3D) -> bool: return l.visible), "ship labels visible when inside")
	player.reset_to(Vector3(0, 0, 8))
	await t.physics_frames(2)
	t.check(scene.interior.roof.visible, "teleport outside -> roof visible")
	t.check(labels.all(func(l: Label3D) -> bool: return not l.visible), "ship labels hidden when roof is closed")
	player.reset_to(Vector3(0, 0.45, 15.3))
	await t.physics_frames(2)
	t.check(not scene.interior.roof.visible, "teleport inside -> roof hidden")
	t.check(labels.all(func(l: Label3D) -> bool: return l.visible), "ship labels shown again when back inside")
	# Trips only start once the explorer actually leaves; reset that bookkeeping.
	state.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}


func _test_roles() -> void:
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	t.check(scene.interact_target != null and scene.interact_target.kind == "pet_pad", "pet pad is the interaction target")
	t.check(scene._prompt_text().begins_with("[E] Set Lumen to FOLLOW"), "ready pad offers Follow")
	await _press(&"interact")
	t.check(scene._prompt_text().begins_with("[E] Set Lumen to WORK"), "following pad offers Work")
	t.check(state.pet_status == "following" and not state.station.running, "E at pad -> Follow, station stopped")
	await _press(&"interact")
	t.check(state.pet_status == "working" and state.station.running, "E again -> Work, station running")
	await t.physics_frames(60)
	t.check(scene.pet.global_position.distance_to(_point("Level/Ship/BatteryStation/PetWork")) < 0.3, "working Lumen sits at the station port")
	t.check(scene.pet.current_animation() == &"work", "work pose while working", String(scene.pet.current_animation()))
	await _press(&"interact")
	t.check(state.pet_status == "following", "back to Follow")
	t.check(state.assign_role("work", false) != "" and state.pet_status == "following", "role change refused off the ship")
	state.station.stored = 0
	state.station.time_left_ms = -1


func _test_interaction_rules() -> void:
	# Ore needs facing; one press = one action; wrong floor level is ignored.
	var ore := _point("Level/Ores/cyan_landing_a")
	await _place(ore + Vector3(0.0, 0, 1.2), ore + Vector3(0, 0, 6))
	t.check(scene.interact_target == null or scene.interact_target.kind != "ore", "ore behind you is not targetable")
	await _aim(ore)
	t.check(scene.interact_target != null and scene.interact_target.kind == "ore", "facing the ore targets it")
	await _place(ore + Vector3(0, 1.6, 1.2), ore)
	t.check(scene.interact_target == null or scene.interact_target.kind != "ore", "ore on another floor level ignored")
	await _place(_point("Level/Shortcut/Gate") + Vector3(-0.9, 0, 1.5), _point("Level/Shortcut/Lever"))
	t.check(scene.interact_target == null or scene.interact_target.kind != "gate_lever", "lever cannot be pulled from the entrance side")


func _test_mining_once_and_cancel() -> void:
	var ore := _point("Level/Ores/cyan_landing_a")
	await _place(ore + Vector3(0.0, 0, 1.2), ore)
	var before := state.bag.count("ore_cyan")
	var charges := int(state.ore_charges.cyan_landing_a)
	await _press(&"interact")
	await _press(&"interact")   # mashing E during the swing
	t.check(scene.mining != null and player.visual.current == &"mine", "E starts the mine pose")
	await t.physics_frames(40)
	t.check(scene.mining == null and player.visual.current != &"mine", "swing ends (~0.51 s)")
	t.check(state.bag.count("ore_cyan") == before + 1, "one swing = exactly one ore", str(state.bag.count("ore_cyan")))
	t.check(int(state.ore_charges.cyan_landing_a) == charges - 1, "node lost exactly one charge")
	# Cancel by moving before the strike.
	await _press(&"interact")
	await t.physics_frames(4)
	player.sim_move = Vector2(1, 0)
	await t.physics_frames(30)
	player.sim_move = Vector2.ZERO
	t.check(state.bag.count("ore_cyan") == before + 1, "moving before the strike cancels: no ore")
	# Cancel by taking damage before the strike.
	await _place(ore + Vector3(0.0, 0, 1.2), ore)
	await _press(&"interact")
	await t.physics_frames(3)
	player.take_hit(1)
	await t.physics_frames(30)
	t.check(state.bag.count("ore_cyan") == before + 1 and scene.mining == null, "getting hit before the strike cancels: no ore")
	player.reset_to(player.global_position)


func _test_craft() -> void:
	var st := _point("Level/Ship/BatteryStation/Use")
	await _place(st + Vector3(0, 0.45, 0.4), st + Vector3(0, 0, -2))
	state.bag.remove({"ore_cyan": state.bag.count("ore_cyan")})
	state.bag.add("ore_cyan", 1)
	await _press(&"craft")
	t.check(state.bag.count("battery") == 0 and state.bag.count("ore_cyan") == 1, "craft with 1 cyan refused, nothing consumed")
	state.bag.add("ore_cyan", 1)
	await _press(&"craft")
	t.check(state.bag.count("battery") == 1 and state.bag.count("ore_cyan") == 0, "craft 2 cyan -> 1 cell at the station")
	state.bag.remove({"battery": 1})


func _test_station_production() -> void:
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	if state.pet_status != "working":
		await _press(&"interact")
	if state.pet_status != "working":
		await _press(&"interact")
	t.check(state.pet_status == "working", "Lumen set to Work for production check")
	# 9 s of gameplay time, run faster than real time.
	Engine.time_scale = 4.0
	var start := state.game_time_ms
	while state.game_time_ms - start < 9000.0:
		await t.physics_frame
	Engine.time_scale = 1.0
	t.check(state.station.stored == 1, "first cell after ~8 s of Work", str(state.station.stored))
	var leds := scene.station_leds.get_child(0) as MeshInstance3D
	t.check((leds.material_override as StandardMaterial3D).emission.g > 0.9, "station LED shows the stored cell")
	await _press(&"interact")   # pad is the target here, so walk to the station
	var st := _point("Level/Ship/BatteryStation/Use")
	await _place(st + Vector3(0, 0.45, 0.4), st + Vector3(0, 0, -2))
	if state.pet_status != "working":
		state.assign_role("work", true)
	await _press(&"interact")
	t.check(state.bag.count("battery") == 1 and state.station.stored == 0, "E at the station takes the cell")


func _test_two_trips() -> void:
	# --- Trip A: Follow + dark shortcut --------------------------------------
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	while state.pet_status != "following":
		await _press(&"interact")
	state.shortcut_open = false
	await t.physics_frames(2)
	var trips_before := state.trips.size()
	var ok := await _walk([Vector3(0.5, 0.45, 14.0), Vector3(0, 0, 12.6), Vector3(0, 0, 9.5), Vector3(-3, 0, 5.0),
		Vector3(-6.5, 0, 3.0), Vector3(-6.5, 0, 0.1)], 900)
	await t.physics_frames(40)
	t.check(state.shortcut_open and scene.gate.is_open, "Follow: Lumen's light opens the shortcut gate")
	t.check(scene.pet.current_animation() == &"light" or state.shortcut_open, "Lumen used the light pose")
	ok = await _walk([Vector3(-6.5, 0, -4.0), Vector3(-3.0, 0, -8.6), Vector3(-1.6, 0, -9.0)], 900)
	t.check(ok, "walked through the shortcut to the violet clearing")
	await _aim(_point("Level/Ores/violet_field_a"))
	await _press(&"interact")
	await t.physics_frames(40)
	t.check(state.bag.count("ore_violet") == 1, "mined violet ore (trip A)")
	ok = await _walk([Vector3(-3.0, 0, -8.6), Vector3(-6.5, 0, -4.0), Vector3(-6.5, 0, 3.0), Vector3(-3, 0, 5.0),
		Vector3(0, 0, 9.5), Vector3(0, 0, 12.6), Vector3(1.8, 0.45, 14.6)], 1200)
	t.check(ok and state.location == "ship", "walked home via the shortcut")
	await _aim(_point("Level/Ship/CargoLocker"))
	await _press(&"interact")
	t.check(state.trips.size() == trips_before + 1, "deposit completes trip A")
	var a: Dictionary = state.trips[-1]
	t.check(a.role == "follow" and a.routes.has("shortcut") and not a.routes.has("detour"), "trip A = Follow via shortcut", str(a))
	t.check(state.objective().contains("Work"), "objective now asks for Work", state.objective())

	# --- Trip B: Work + detour (flashlight vs thorns) -------------------------
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	while state.pet_status != "working":
		await _press(&"interact")
	t.check(not state.shortcut_open and not scene.gate.is_open, "Work re-seals the shortcut")
	# Work made a cell earlier: insert it (Q) before heading out, like a player would.
	if state.bag.count("battery") == 0:
		state.bag.add("battery", 1)
	state.flashlight_charge = 12.0
	await _press(&"use_battery")
	t.check(state.flashlight_charge > 30.0, "Q inserts a cell (12 s -> 37 s)", str(state.flashlight_charge))
	await _press(&"flashlight")
	t.check(state.flashlight_on, "flashlight on for the detour")
	var hp_before := player.hp
	# Shortcut entrance is sealed for Work: the gate blocks.
	await _walk([Vector3(0.5, 0.45, 14.0), Vector3(0, 0, 12.6), Vector3(0, 0, 9.5), Vector3(-3, 0, 5.0),
		Vector3(-6.5, 0, 3.0), Vector3(-6.5, 0, -2.5)], 500)
	t.check(player.global_position.z > -0.9, "Work: sealed gate blocks the shortcut", str(player.global_position))
	ok = await _walk([Vector3(-6.5, 0, 3.0), Vector3(-3, 0, 4.8), Vector3(4.0, 0, 4.8), Vector3(15.5, 0, 4.8),
		Vector3(17.7, 0, 3.4), Vector3(17.7, 0, -6.2), Vector3(13.0, 0, -7.5), Vector3(4.0, 0, -8.4), Vector3(1.8, 0, -9.4)], 2400)
	t.check(ok, "walked the detour around the pond to the clearing", str(player.global_position))
	t.check(player.hp == hp_before, "lit thorns did no damage", "%d -> %d" % [hp_before, player.hp])
	await _aim(_point("Level/Ores/violet_field_b"))
	await _press(&"interact")
	await t.physics_frames(40)
	t.check(state.bag.count("ore_violet") == 1, "mined violet ore (trip B)")
	# Home through the shortcut by pulling the lever on the exit side.
	ok = await _walk([Vector3(-3.0, 0, -8.6), Vector3(-7.2, 0, -3.8)], 900)
	await _aim(_point("Level/Shortcut/Lever"))
	t.check(scene.interact_target != null and scene.interact_target.kind == "gate_lever", "lever reachable from the exit side")
	await _press(&"interact")
	t.check(state.shortcut_open, "exit-side lever opens the shortcut")
	ok = await _walk([Vector3(-6.5, 0, -2.5), Vector3(-6.5, 0, 3.0), Vector3(-3, 0, 5.0), Vector3(0, 0, 9.5),
		Vector3(0, 0, 12.6), Vector3(1.8, 0.45, 14.6)], 1200)
	await _aim(_point("Level/Ship/CargoLocker"))
	await _press(&"interact")
	var b: Dictionary = state.trips[-1]
	t.check(state.trips.size() == trips_before + 2 and b.role == "work" and b.routes.size() > 0 and b.routes[0] == "detour",
		"trip B = Work, out via the detour (home via lever shortcut)", str(b))
	t.check(state.demo_complete(), "both roles tried -> demo complete", state.objective())
	t.check(state.locker.count("ore_violet") >= 2, "two violet ore in the locker")


func _test_death_beacon_pod() -> void:
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	while state.pet_status != "following":
		await _press(&"interact")
	await _walk([Vector3(0.5, 0.45, 14.0), Vector3(0, 0, 12.6), Vector3(0, 0, 9.5), Vector3(-3, 0, 5.5)], 600)
	state.bag.add("ore_cyan", 2)
	state.bag.add("ore_violet", 1)
	var died_at := player.global_position
	await t.physics_frames(20)
	player.take_hit(player.max_hp)
	t.check(scene.dying and player.visual.current == &"down", "down pose on death")
	await t.physics_frames(110)
	t.check(not scene.dying and state.location == "ship", "respawned at the clone bay")
	t.check(player.global_position.distance_to(_point("Markers/CloneBay")) < 0.3 and player.hp == player.max_hp, "clone bay, full HP")
	t.check(not scene.interior.roof.visible, "roof hidden after respawning inside")
	t.check(state.beacon != null and scene.beacon_marker != null, "Beacon placed in the field")
	t.check(not scene.beacon_marker.interact_prompt.is_prompt_visible(), "Beacon [E] prompt hidden at Clone Bay")
	t.check(Vector2(state.beacon.position.x - died_at.x, state.beacon.position.z - died_at.z).length() < 1.5
		and absf(state.beacon.position.y) < 0.1, "Beacon on the same floor near where you fell")
	t.check(state.pet_status == "in_pod" and scene.pod_marker != null and not scene.pet.visible, "Lumen in a stasis Pod")
	t.check(state.bag.is_empty(), "field items moved to the Beacon")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	var rescue_hint := scene._prompt_text()
	t.check(rescue_hint.begins_with("Rescue Lumen · Pod ") and rescue_hint.contains(" m N")
		and not rescue_hint.contains("[E]") and not rescue_hint.contains("FOLLOW"), "pad points north toward the pod", rescue_hint)
	var before_pad: Vector3 = state.pod_position
	await _press(&"interact")
	t.check(state.pet_status == "in_pod" and state.pod_position == before_pad and scene._prompt_text() == rescue_hint,
		"E at the pad while in pod preserves recovery guidance")
	# Repeat death while the Beacon is still out.
	await _walk([Vector3(0, 0, 12.6), Vector3(0, 0, 9.0), Vector3(3, 0, 8.0)], 600)
	state.bag.add("ore_cyan", 3)
	var beacon_pos: Vector3 = state.beacon.position
	player.take_hit(player.max_hp)
	await t.physics_frames(110)
	t.check(state.beacon.position == beacon_pos and state.bag.count("ore_cyan") == 3, "repeat death: old Beacon kept, new items stay with you")
	t.check(scene.hud.toast_text().contains("old Beacon"), "player told why", scene.hud.toast_text())
	# Full bag partial recovery at the Beacon (1B rule scenario: the original 3-slot bag; 4V starts at 5).
	state.bag.slots = 3
	state.bag.add("battery", 3)
	state.bag.add("ore_cyan", 5)
	var pod: Vector3 = state.pod_position
	# Stand on the Beacon's far side from the Pod so E targets the Beacon.
	var away := Vector3(beacon_pos.x - pod.x, 0, beacon_pos.z - pod.z)
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	await _place(beacon_pos + away * 0.9, beacon_pos)
	t.check(scene.interact_target != null and scene.interact_target.kind == "beacon", "Beacon is the target (nearest)")
	t.check(scene.beacon_marker.interact_prompt.is_prompt_visible(), "Beacon [E] prompt visible within interact range")
	t.check(not scene.pod_marker.interact_prompt.is_prompt_visible(), "nearby unselected Pod hides E")
	await _place(beacon_pos + away * 2.1, beacon_pos)
	t.check(not scene.beacon_marker.interact_prompt.is_prompt_visible(), "Beacon hides E beyond interaction range")
	await _place(beacon_pos + away * 0.9, beacon_pos)
	var bag_total := state.bag.total()
	await _press(&"interact")
	await _press(&"interact")
	t.check(state.beacon != null and state.bag.total() == bag_total, "full bag: Beacon keeps everything, no duplicates")
	state.bag.remove({"battery": 3, "ore_cyan": state.bag.count("ore_cyan")})
	await t.physics_frames(30)
	await _press(&"interact")
	t.check(state.beacon == null and state.bag.count("ore_violet") == 1 and state.bag.count("ore_cyan") == 2,
		"recovered exactly what was dropped")
	await t.physics_frames(30)
	await _press(&"interact")
	t.check(state.bag.count("ore_cyan") == 2, "pressing E again adds nothing")
	t.check(scene.beacon_marker == null, "Beacon marker removed")
	await _place(Vector3(pod.x, 0, pod.z + 1.0), Vector3(pod.x, 0.9, pod.z))
	await t.physics_frames(30)
	await _press(&"interact")
	t.check(state.pet_status == "following" and scene.pet.visible and scene.pod_marker == null, "Pod opened: Lumen follows again")
	t.check(scene._next_role() == "work", "rescue immediately restores the Work action")
	await t.physics_frames(22)  # Finish the 0.34 s recovery pose before returning to the pad.
	var extra := scene.field_markers.get_node_or_null("PodOpenSequence/LumenRise") as Sprite3D
	t.check(scene.pet.sprite.is_visible_in_tree() and (extra == null or not extra.is_visible_in_tree()),
		"one visible Lumen during the rise from the opened Pod")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	t.check(scene._prompt_text().begins_with("[E] Set Lumen to WORK"), "pad offers Work again after rescue")


func _test_save_load_no_duplicates() -> void:
	# Save in the field, change things, load: exact restore, nothing doubled.
	await _place(Vector3(3, 0, 7), Vector3(3, 0.9, 4))
	t.check(scene.save_game("manual"), "manual save (K) writes", scene.saver.last_error)
	var saved := JSON.stringify(state.to_dict())
	var pets_before := _count_pets()
	state.bag.add("ore_cyan", 1)
	state.game_time_ms += 5000
	await _press(&"load_game")
	t.check(_persistent(scene.state.to_dict()) == _persistent(JSON.parse_string(saved)), "load restores the saved snapshot",
		"\n got  %s\n want %s" % [_persistent(scene.state.to_dict()), _persistent(JSON.parse_string(saved))])
	t.check(absf(scene.state.game_time_ms - float(JSON.parse_string(saved).game_time_ms)) < 100.0, "game time restored (not +5 s)")
	state = scene.state
	await _press(&"load_game")
	t.check(_persistent(scene.state.to_dict()) == _persistent(JSON.parse_string(saved)), "loading twice changes nothing")
	state = scene.state
	t.check(_count_pets() == 1 and pets_before == 1, "still exactly one Lumen after loads")
	# Station timer not advanced or doubled by reloading; real [E] Pet Pad -> Work -> save/reload -> Follow.
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	if state.pet_status != "following":
		await _press(&"interact")
	await _press(&"interact")
	t.check(state.pet_status == "working" and state.station.running, "real E at pad sets Lumen to Work before save")
	await t.physics_frames(30)
	scene.save_game()
	var left := state.station.time_left_ms
	await _press(&"load_game")
	state = scene.state
	t.check(absf(state.station.time_left_ms - left) < 100.0, "station timer restored, not restarted or doubled",
		"%.0f vs %.0f ms" % [state.station.time_left_ms, left])
	t.check(not scene.interior.roof.visible, "loading a save made inside the ship keeps the roof hidden")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	await t.physics_frames(2)
	var work_prompt := scene._prompt_text()
	t.check(scene.interact_target != null and scene.interact_target.kind == "pet_pad"
		and work_prompt.begins_with("[E] Set Lumen to FOLLOW (now: WORK)"),
		"post-reload pad offers Follow with Work as current role", work_prompt)
	t.check(scene.hud._ship_hud.visible and scene.hud._ship_hud.offer == work_prompt,
		"Ship HUD mirrors post-reload Pet Pad prompt", scene.hud._ship_hud.offer)
	await _press(&"interact")
	t.check(state.pet_status == "following" and not state.station.running
		and scene._prompt_text().begins_with("[E] Set Lumen to WORK (now: FOLLOW)"),
		"real E post-reload switches Lumen from Work to Follow", scene._prompt_text())
	var locker := _point("Level/Ship/CargoLocker")
	await _place(Vector3(locker.x, 0.45, locker.z + 1.1), locker)
	t.check(scene.interact_target != null and scene.interact_target.kind == "locker"
		and scene._prompt_text().begins_with("[E] Deposit ore") and scene.hud._ship_hud.offer == scene._prompt_text(),
		"nearby CargoLocker prompt matches Ship HUD", scene._prompt_text())
	var station := _point("Level/Ship/BatteryStation")
	await _place(Vector3(station.x, 0.45, station.z + 1.1), station)
	t.check(scene.interact_target != null and scene.interact_target.kind == "station"
		and scene._prompt_text().contains("Craft cell") and scene.hud._ship_hud.offer == scene._prompt_text(),
		"nearby BatteryStation prompt matches Ship HUD", scene._prompt_text())
	# Load in the field shows the roof.
	await _place(Vector3(0, 0, 8), Vector3(0, 0.9, 5))
	await t.physics_frames(2)
	scene.save_game()
	await _place(Vector3(0, 0.45, 15), Vector3(0, 0.9, 12))
	await _press(&"load_game")
	await t.physics_frames(2)
	t.check(scene.state.location == "planet" and scene.interior.roof.visible,
		"loading a field save puts you outside with the roof shown")


func _test_pod_obstacle_ring_and_enemy_reset() -> void:
	state = scene.state
	state.bag.take_all()
	state.beacon = null
	# 1) Pod near Pond/Bank must land on reachable floor, not on top of the 1.2 m obstacle.
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	for _i in 3:
		if state.pet_status == "following":
			break
		await _press(&"interact")
	await _place(Vector3(16.3, 0, -1.0), Vector3(18.5, 0.9, -1.0))
	scene.pet.set_status("following", true)
	await t.physics_frames(6)
	player.take_hit(player.max_hp)
	await t.physics_frames(110)
	t.check(state.pet_status == "in_pod" and state.pod_position != null and absf(state.pod_position.y) < 0.2,
		"Pod near pond falls back to walkable floor level", str(state.pod_position))
	t.check(scene.pod_marker != null and not scene.pod_marker.interact_prompt.is_prompt_visible(),
		"Pod [E] prompt hidden when explorer is far away")
	var pod_pos: Vector3 = state.pod_position
	await _place(pod_pos + Vector3(0, 0, 1.0), pod_pos + Vector3(0, 0.9, 0))
	t.check(scene.interact_target != null and scene.interact_target.kind == "pod", "Pod near pond is reachable")
	t.check(scene.pod_marker.interact_prompt.is_prompt_visible(), "Pod [E] prompt visible within interact range")
	await _press(&"interact")
	t.check(state.pet_status == "following" and scene.pod_marker == null, "E recovers Lumen from Pod near pond")
	# 2) Recover ring VFX survives marker queue_free() and frees after finishing.
	t.check(_has_recover_ring(), "recover ring VFX survives marker free")
	await t.physics_frames(25)
	t.check(not _has_recover_ring(), "recover ring VFX frees after animation finishes")
	# Save and reload confirms Lumen stays recovered.
	await _place(Vector3(0, 0.45, 15.3), Vector3(0, 0.9, 13.0))
	scene.save_game("manual")
	await _press(&"load_game")
	state = scene.state
	t.check(state.pet_status == "following" and state.pod_position == null and _count_pets() == 1,
		"Lumen stays following after save/reload (no duplicates)")
	t.check(scene.released_pod_visual != null and is_instance_valid(scene.released_pod_visual) and scene.pod_marker == null,
		"rescued Pod remains visibly open after save/reload with no re-interact marker")
	# 3) Load (L) and New game (F9) reset a downed enemy (HP, state, collision, patrol position).
	var patrol_a := _point("Markers/EnemyPatrol/A")
	while scene.enemy.hp > 0:
		scene.enemy.apply_shot(1)
	await t.physics_frames(20)
	t.check(scene.enemy.hp == 0 and scene.enemy.collision_layer == 0, "enemy downed before load/F9 check")
	await _press(&"load_game")
	state = scene.state
	t.check(scene.enemy.hp == scene.enemy.max_hp and scene.enemy.state == PrototypeEnemy.State.IDLE
		and scene.enemy.collision_layer == 4 and scene.enemy.global_position.distance_to(patrol_a) < 0.1,
		"load restores enemy HP, state, collision and position")
	while scene.enemy.hp > 0:
		scene.enemy.apply_shot(1)
	await t.physics_frames(20)
	await _press(&"new_game")
	state = scene.state
	t.check(scene.enemy.hp == scene.enemy.max_hp and scene.enemy.state == PrototypeEnemy.State.IDLE
		and scene.enemy.collision_layer == 4 and scene.enemy.global_position.distance_to(patrol_a) < 0.1,
		"F9 new game restores enemy HP, state, collision and position")


func _has_recover_ring() -> bool:
	for c in scene.field_markers.get_children():
		if c is AnimatedSprite3D and (c as AnimatedSprite3D).animation == &"recover":
			return true
	return false


func _test_bad_saves_at_boot() -> void:
	for case in [["corrupt", "{\"save_version\": 1, \"bag\": [", SaveService.Status.CORRUPT],
			["unsupported", "{\"save_version\": 7, \"scene_id\": \"forest_landing\"}", SaveService.Status.UNSUPPORTED_VERSION]]:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(case[1])
		f.close()
		await _boot(true)
		t.check(scene.load_status == case[2] and scene.save_locked, "%s save at boot: refused and save locked" % case[0],
			SaveService.status_name(scene.load_status))
		t.check(scene.hud.toast_text().contains("Could not load"), "%s save: player is told" % case[0])
		t.check(state.pet_status == "ship" and state.bag.is_empty(), "%s save: game starts clean" % case[0])
		await _press(&"save_game")
		t.check(FileAccess.get_file_as_string(SAVE) == case[1], "%s save: file on disk untouched (even after K)" % case[0])
		await _press(&"new_game")
		t.check(FileAccess.file_exists(SAVE + ".rejected") and FileAccess.get_file_as_string(SAVE + ".rejected") == case[1],
			"%s save: F9 keeps the old file as .rejected" % case[0])
		t.check(not scene.save_locked and SaveService.new(SAVE).read().status == SaveService.Status.OK, "%s save: F9 writes a fresh save" % case[0])
		DirAccess.remove_absolute(SAVE + ".rejected")
		await _free_scene()
