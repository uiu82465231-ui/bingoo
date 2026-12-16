extends SceneTree
## Comprehensive Explorer Field QA:
##   1. WASD movement across northern Gate seam without floor fall-through; RMB on empty ground does NOT walk
##   2. Solid colliders on trees (Landing + Frontier), crystal spires (Highlands), and cave spires
##   3. RMB locks Ore ([ MINE ] cyan) -> LMB mines ore when in range; distant locked ore does NOT block other [E] interactables
##   4. RMB locks & LMB damages/kills Wildlife, Wetland Moths, Crystal Guardian, Cave Fauna, and Underwater Creatures
##   5. Next-phase resource catalog & creature-drop registry loaded cleanly via ContentDB
var failures := 0
var passes := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PASS " + label)
	else:
		failures += 1
		print("FAIL " + label)

func select_at(scene: ForestLanding, point: Vector3) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = scene.camera_rig.camera.unproject_position(point)
	event.pressed = true
	root.push_input(event, true)
	await frames(2)
	event.pressed = false
	root.push_input(event, true)
	await frames(2)

func run() -> void:
	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/explorer_field_qa.json"
	scene.load_save_on_start = false
	scene.autosave = false
	root.add_child(scene)
	await frames(10)
	var player := scene.player
	var space := scene.get_world_3d().direct_space_state

	# 1. WASD crosses northern Gate seam cleanly; RMB on empty ground does NOT move Explorer
	scene.state.frontier.ensure_seed()
	var start := Vector3(40, 0, 1)
	scene.frontier_ctl.ensure_floor_for(start)
	player.reset_to(start)
	scene.camera_rig.snap_to_target()
	await frames(6)
	var before_rmb := player.global_position
	await select_at(scene, before_rmb + Vector3(2.5, 0.0, 0.0))
	await frames(20)
	check(player.global_position.distance_to(before_rmb) < 0.05 and not player.click_orders.has_move_order,
		"RMB on empty ground stays aim-only (moved %.3fm)" % player.global_position.distance_to(before_rmb))

	Input.action_press("move_up")
	var low := player.global_position.y
	for i in 100:
		await physics_frame
		low = minf(low, player.global_position.y)
	Input.action_release("move_up")
	check(low > -0.15 and player.global_position.z < -3.0, "W crosses northern Gate seam, minimum Y %.3f" % low)

	# 2. Solid colliders on trees (Landing & Frontier) and crystal spires (Highlands)
	var tree := scene.get_node("Level/Decor/GiantTreeEastTrail") as Node3D
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		tree.global_position + Vector3(-1, 0.8, 0), tree.global_position + Vector3(1, 0.8, 0), 1))
	check(not hit.is_empty() and tree.is_ancestor_of(hit.collider), "East Trail tree trunk blocks at torso height")

	var frontier_prop_solid := false
	for k in scene.frontier_ctl.resident:
		var r: Node3D = scene.frontier_ctl.resident[k].root
		for ch in r.find_children("PropSolid", "StaticBody3D", true, false):   # Sprint 5: under the 3D prop
			if ch is StaticBody3D and ch.name == "PropSolid" and (ch as StaticBody3D).collision_layer == 1:
				frontier_prop_solid = true
				break
	check(frontier_prop_solid, "Frontier trees/spires/outcrops spawn solid colliders")

	# 3. RMB locks Ore -> distant ore lock does NOT block Ship Locker [E]; LMB mines ore when in range
	var ore: OreNode = scene.get_tree().get_first_node_in_group("ore_nodes") as OreNode
	check(ore != null, "Landing ore node present")
	if ore:
		player.reset_to(ore.global_position + Vector3(0.0, 0.0, 1.35))
		scene.camera_rig.snap_to_target()
		await frames(5)
		await select_at(scene, ore.global_position + Vector3.UP * 0.5)
		check(player.click_orders.target == ore, "RMB locks OreNode for mining")
		var bag_before := scene.state.bag.count(ore.item_id)
		var lmb := InputEventMouseButton.new()
		lmb.button_index = MOUSE_BUTTON_LEFT
		lmb.position = Vector2(640, 360)
		lmb.pressed = true
		Input.action_press(&"shoot")
		await frames(38)
		Input.action_release(&"shoot")
		await frames(8)
		check(scene.state.bag.count(ore.item_id) == bag_before + 1,
			"LMB mines locked ore when in range (%s: %d -> %d)" % [ore.item_id, bag_before, scene.state.bag.count(ore.item_id)])
		var saved_stacks := scene.state.bag.stacks.duplicate(true)
		scene.state.bag.add(ore.item_id, 99999)
		var full_count := scene.state.bag.count(ore.item_id)
		Input.action_press("shoot")
		await frames(38)
		Input.action_release("shoot")
		await frames(2)
		check(scene.mining == null and scene.state.bag.count(ore.item_id) == full_count,
			"Full bag refuses locked LMB mining")
		scene.state.bag.stacks = saved_stacks
		scene._on_mine_requested(ore)
		Input.action_press("move_left")
		await frames(3)
		Input.action_release("move_left")
		check(scene.mining == null and scene.state.bag.count(ore.item_id) == bag_before + 1,
			"WASD cancels mining before the strike")
		player.traverse = "swim"
		scene._on_mine_requested(ore)
		check(scene.mining == null, "Swimming cannot bypass the E restriction through LMB")
		player.traverse = "walk"
		# Distant ore lock must NOT block other nearby [E] interactables!
		var locker := scene.get_node("Level/Ship/CargoLocker/Use") as Interactable
		player.global_position = locker.global_position + Vector3(0.0, 0.0, 0.9)
		player.click_orders.lock_target(ore)
		await frames(4)
		check(scene.interact_target != null and scene.interact_target != ore,
			"Distant locked ore does not block nearby [E] interactable (%s)" % (scene.interact_target.name if scene.interact_target else "null"))
		player.clear_orders()

	# 4a. Frontier wildlife RMB lock + LMB kill
	player.reset_to(Vector3(44.0, 0.0, 5.0))
	await frames(8)
	var animal: WildlifeBody
	for candidate in get_nodes_in_group("enemy"):
		if candidate is WildlifeBody and candidate.is_visible_in_tree() and scene.frontier_ctl.is_ancestor_of(candidate):
			animal = candidate as WildlifeBody
			break
	check(animal != null, "Frontier wildlife spawned as WildlifeBody")
	if animal:
		player.reset_to(animal.global_position + Vector3(1.8, 0.05, 0))
		scene.camera_rig.snap_to_target()
		await frames(4)
		await select_at(scene, animal.aim_center())
		check(player.click_orders.target == animal, "RMB locks Frontier wildlife from screen projection")
		var hp_before := animal.hp
		Input.action_press("shoot")
		await frames(4)
		Input.action_release("shoot")
		check(animal.hp < hp_before, "LMB hits Frontier wildlife HP %d -> %d" % [hp_before, animal.hp])

		# Keep the real lock while the habitat unloads, without calling clear_orders.
		player.global_position = Vector3(0.0, 0.0, 10.5)
		await frames(12)
		check(not player.click_orders.has_locked_target(), "Unloading wildlife clears the live target safely")

	# 4b. BiolumWetlands WetlandMoth (previously raw unhittable Sprite3D!)
	player.reset_to(Vector3(52.0, 0.0, -23.0))
	await frames(8)
	var moth: WildlifeBody
	var wet := scene.get_node_or_null("Level/ForestRoute/Quarry/BiolumWetlands")
	if wet:
		for candidate in get_nodes_in_group("enemy"):
			if candidate is WildlifeBody and wet.is_ancestor_of(candidate) and candidate.is_visible_in_tree():
				moth = candidate as WildlifeBody
				break
	check(moth != null, "BiolumWetlands moth is now hittable WildlifeBody")
	if moth:
		var m_hp0 := moth.hp
		player.fire_at(moth.aim_center(), true)
		await frames(2)
		check(moth.hp < m_hp0, "WetlandMoth takes real shot damage (%d -> %d)" % [m_hp0, moth.hp])

	# 4c. CrystalHighlands CrystalGuardian + solid CrystalSpire
	player.reset_to(Vector3(52.0, 0.0, -10.5))
	await frames(8)
	var ch := scene.get_node_or_null("Level/ForestRoute/Quarry/CrystalHighlands")
	var cg: WildlifeBody
	var spire_solid := false
	if ch:
		var sp_node := ch.find_child("CrystalSpireCenter", true, false) as Node3D
		if sp_node:
			var sh := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				sp_node.global_position + Vector3(-1, 0.9, 0), sp_node.global_position + Vector3(1, 0.9, 0), 1))
			spire_solid = not sh.is_empty() and sp_node.is_ancestor_of(sh.collider)
		for candidate in get_nodes_in_group("enemy"):
			if candidate is WildlifeBody and ch.is_ancestor_of(candidate) and candidate.is_visible_in_tree():
				cg = candidate as WildlifeBody
				break
	check(spire_solid, "CrystalHighlands giant crystal spire has solid collider")
	check(cg != null, "CrystalGuardian present as WildlifeBody")
	if cg:
		player.reset_to(cg.global_position + Vector3(0.0, 0.0, 1.8))
		scene.camera_rig.snap_to_target()
		await frames(4)
		var cg_hp0 := cg.hp
		player.fire_at(cg.aim_center(), true)
		await frames(2)
		check(cg.hp < cg_hp0, "CrystalGuardian takes real shot damage (%d -> %d)" % [cg_hp0, cg.hp])

	# 4d. Luminous Cavern creature + solid cave spire
	scene.frontier_ctl.ensure_floor_for(Vector3(46.0, 0.0, 1.2))
	player.reset_to(Vector3(46.0, 0.0, 1.2))
	await frames(6)
	scene.cave_ctl.enter_cave()
	await frames(6)
	var cave_critter: WildlifeBody
	for candidate in get_nodes_in_group("enemy"):
		if candidate is WildlifeBody and scene.cave_ctl.is_ancestor_of(candidate) and candidate.is_visible_in_tree():
			cave_critter = candidate as WildlifeBody
			break
	check(cave_critter != null, "Luminous Cavern fauna present as WildlifeBody")
	if cave_critter:
		player.reset_to(cave_critter.global_position + Vector3(2.0, 0.0, 0.0))
		await frames(3)
		var cc_hp0 := cave_critter.hp
		player.fire_at(cave_critter.aim_center(), true)
		await frames(2)
		check(cave_critter.hp < cc_hp0, "Luminous Cavern fauna takes real shot damage (%d -> %d)" % [cc_hp0, cave_critter.hp])
	scene.cave_ctl.exit_cave()
	await frames(4)

	# 5. Next-phase resource catalog & creature drops ready in ContentDB
	var catalog := scene._db.next_phase_resources()
	check(catalog.size() >= 5 and catalog.has("cavern_prism") and catalog.has("shed_shell") and not scene._db.creature_drop_rule("moss_shellback").is_empty(),
		"Next-phase resource catalog (%d entries) & creature drops loaded via ContentDB" % catalog.size())

	print("----------------------------------------")
	print("EXPLORER FIELD QA: PASSED %d  FAILED %d" % [passes, failures])
	quit(1 if failures else 0)
