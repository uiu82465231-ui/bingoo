extends "res://tests/integration/test_forest_landing.gd"
## Sprint 6 Integration Suite: Ground Digging -> Mine Shafts -> L-1, Freeform Cliff Climbing, 3D Cave Mouths, Landing 3D Trees.
##   1. DigWorldS6 rules: pit -> deeper pit -> 3rd dig opens a shaft, buried finds, canonical cells across the WorldWrap seam,
##      block reasons, strict SaveV3 "dig_s6" block, older saves.
##   2. ClimbRulesS6: wall / floor normals, climbable heights, stamina drain / regen, idle let-go, start refusals.
##   3. Scene digging: G / dig action, pit meshes, the 3D mine shaft, E down to L-1, the return ladder back to the exact shaft,
##      save + reload (also while underground).
##   4. Scene climbing: Shift + walk into a climbable cliff, climb up with stamina drain, ledge mantle onto the top (no clipping),
##      let go / stamina out / modal detach, non-climbable walls refused, Phase 3 start_climb unchanged.
##   5. 3D cave mouth (Luminous Cavern + Frontier cave hills) and the landing's 3D trees / rocks (grounded, fade with the prop).

const S6_SAVE := "user://test_saves/sprint6_dig_climb.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(S6_SAVE).delete_save()
	_test_dig_rules()
	_test_dig_save_block()
	_test_climb_rules()
	_test_meshes()
	_test_cave_hill_scatter()
	await _boot()
	scene.autosave = false
	scene.save_path = S6_SAVE
	scene.saver = SaveService.new(S6_SAVE)
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	await _test_landing_3d()
	await _test_scene_digging()
	await _test_scene_climbing()
	await _test_cave_mouth()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S6_SAVE).delete_save()


# --- 1. digging rules -------------------------------------------------------------------------------------------------

func _test_dig_rules() -> void:
	var db := ContentDB.load_default()
	var bag := Inventory.new(db, 8)
	var locker := Inventory.new(db, 0)
	var d := DigWorldS6.new()
	var x := 3.2
	var z := 4.1
	var key := DigWorldS6.cell_key(x, z)
	var got := 0
	for i in 2:
		var r := d.dig(x + 0.1 * float(i), z, bag, locker)
		t.check(bool(r.ok) and int(r.depth) == i + 1 and not bool(r.opened) and String(r.key) == key, "S6 dig: dig %d deepens the same pit (depth %d)" % [i + 1, int(r.depth)])
		var expect := DigWorldS6.loot_for(DigWorldS6.loot_roll(key, i + 1, i + 1))
		t.check(String(r.item) == expect, "S6 dig: the buried find is the deterministic roll (%s)" % expect)
		got += (r.gave as Dictionary).size() + (r.to_locker as Dictionary).size()
	var third := d.dig(x, z, bag, locker)
	t.check(bool(third.ok) and bool(third.opened) and d.is_open(key) and d.open_keys().size() == 1 and d.open_keys()[0] == key, "S6 dig: the 3rd dig breaches into a mine shaft")
	t.check(not bool(d.dig(x, z, bag, locker).ok), "S6 dig: an open shaft is not dug again")
	var pos := d.pit_pos(key)
	t.check(WorldWrap.rect().has_point(Vector2(pos.x, pos.z)) and DigWorldS6.cell_key(pos.x, pos.z) == key, "S6 dig: the pit sits at its canonical cell centre", str(pos))
	for e in DigWorldS6.LOOT:
		var iid := String((e as Array)[0])
		t.check(iid == "" or db.item(iid).size() > 0, "S6 dig: buried find %s is a real item" % iid)
	# seam: the cell of a point and of its copy one world away are the same, and centres stay canonical
	var west := DigWorldS6.cell_key(WorldWrap.MIN_X + 0.2, 0.0)
	t.check(west == DigWorldS6.cell_key(WorldWrap.MIN_X + 0.2 + WorldWrap.WIDTH, 0.0) and west == DigWorldS6.cell_key(WorldWrap.MAX_X + 0.2, 0.0),
		"S6 dig: cells wrap with the world (same key on both sides of the seam)")
	var c := DigWorldS6.cell_center(WorldWrap.MAX_X - 0.1, WorldWrap.MAX_Z - 0.1)
	t.check(WorldWrap.rect().has_point(c) and DigWorldS6.cell_key(c.x, c.y) == DigWorldS6.cell_key(WorldWrap.MAX_X - 0.1, WorldWrap.MAX_Z - 0.1), "S6 dig: edge cell centres are canonical", str(c))
	# descent memory
	t.check(d.go_down(key) and d.return_key == key, "S6 dig: going down remembers the shaft")
	var up := d.come_up()
	t.check(up.is_equal_approx(pos) and d.return_key == "", "S6 dig: coming up returns to the shaft position")
	t.check(not d.go_down("1:1"), "S6 dig: an unopened cell has no way down")
	# block reasons
	var base := {"home": true}
	t.check(DigWorldS6.block_reason(base) == "", "S6 dig: soft ground on the home planet is diggable")
	for k in ["underground", "ship", "vehicle", "swimming", "water", "busy", "structure", "no_floor"]:
		var ctx := base.duplicate()
		ctx[k] = true
		t.check(DigWorldS6.block_reason(ctx) != "", "S6 dig: refused when %s" % k)
	t.check(DigWorldS6.block_reason({"home": false}) != "", "S6 dig: refused off the home planet")
	t.check(DigWorldS6.block_reason({"home": true, "x": 0.0, "z": 15.0}) != "", "S6 dig: refused on the ship hull / deck")


func _roundtrip(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d)) as Dictionary


func _test_dig_save_block() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	var svc := SaveService.new(S6_SAVE)
	t.check(not svc.snapshot(gs).has("dig_s6"), "S6 save: a fresh world writes no dig_s6 block")
	var seam_x := WorldWrap.MIN_X + 0.3
	for i in 3:
		gs.dig6.dig(seam_x, 2.0, gs.bag, gs.locker)
	gs.dig6.dig(10.0, -6.0, gs.bag, gs.locker)
	var open_key := DigWorldS6.cell_key(seam_x, 2.0)
	gs.dig6.go_down(open_key)
	var snap := svc.snapshot(gs)
	t.check(snap.has("dig_s6") and int(snap.save_version) == 3, "S6 save: SaveV3 carries dig_s6")
	var gs2 := GameState1B.new(db)
	var errs := gs2.load_dict(_roundtrip(snap))
	t.check(errs.is_empty(), "S6 save: the block loads back", "; ".join(errs))
	t.check(gs2.dig6.is_open(open_key) and gs2.dig6.depth_at(DigWorldS6.cell_key(10.0, -6.0)) == 1 and gs2.dig6.return_key == open_key
		and gs2.dig6.pit_pos(open_key).is_equal_approx(gs.dig6.pit_pos(open_key)) and gs2.dig6.digs == 4, "S6 save: pits, the seam shaft, its position and the way back round-trip")
	var row0: Dictionary = snap.dig_s6.pits[0]
	t.check(row0.has("key") and row0.has("pos") and row0.has("depth") and row0.has("opened"), "S6 save: rows carry key, canonical pos, depth and opened")
	var cases := [
		["fractional depth", func(d: Dictionary) -> void: d.dig_s6.pits[0].depth = 1.5],
		["depth 4", func(d: Dictionary) -> void: d.dig_s6.pits[0].depth = 4],
		["opened flag mismatch", func(d: Dictionary) -> void: d.dig_s6.pits[0].opened = not bool(d.dig_s6.pits[0].opened)],
		["moved pit", func(d: Dictionary) -> void: d.dig_s6.pits[0].pos = [0.0, 0.0]],
		["outside the world", func(d: Dictionary) -> void: d.dig_s6.pits[0].pos = [5000.0, 0.0]],
		["return to an unopened pit", func(d: Dictionary) -> void: d.dig_s6.return_key = "1:1"],
		["unknown field", func(d: Dictionary) -> void: d.dig_s6["extra"] = 1],
		["bad version", func(d: Dictionary) -> void: d.dig_s6.version = 9],
	]
	for c in cases:
		var bad := _roundtrip(snap)
		(c[1] as Callable).call(bad)
		var gs3 := GameState1B.new(db)
		t.check(not gs3.load_dict(bad).is_empty() and gs3.dig6.is_default(), "S6 save: %s is refused and nothing is applied" % String(c[0]))
	var legacy := svc.snapshot(GameState1B.new(db))
	var gs4 := GameState1B.new(db)
	t.check(gs4.load_dict(_roundtrip(legacy)).is_empty() and gs4.dig6.is_default(), "S6 save: an older SaveV3 without dig_s6 loads")


# --- 2. climbing rules ------------------------------------------------------------------------------------------------

func _test_climb_rules() -> void:
	t.check(ClimbRulesS6.is_wall_normal(Vector3(0, 0, 1)) and not ClimbRulesS6.is_wall_normal(Vector3(0, 1, 0)) and not ClimbRulesS6.is_wall_normal(Vector3(0, 0.6, 0.8)),
		"S6 climb: only steep faces (|normal.y| < 0.55) are walls")
	t.check(ClimbRulesS6.is_climbable(Vector3(1, 0, 0), true, 3.0) and not ClimbRulesS6.is_climbable(Vector3(1, 0, 0), false, 3.0)
		and not ClimbRulesS6.is_climbable(Vector3(1, 0, 0), true, 0.5) and not ClimbRulesS6.is_climbable(Vector3(1, 0, 0), true, 12.0),
		"S6 climb: climbable scenery with a reachable top only")
	var c := ClimbRulesS6.new()
	t.check(bool(c.can_start({}).ok), "S6 climb: fresh stamina may start")
	for k in ["modal", "down", "locked", "vehicle", "remote", "swimming"]:
		t.check(not bool(c.can_start({k: true}).ok), "S6 climb: no start while %s" % k)
	var s0 := c.stamina
	t.check(c.step(1000, true, true) and c.stamina == s0 - ClimbRulesS6.DRAIN_MOVE_PER_S, "S6 climb: climbing drains stamina per ms")
	var s1 := c.stamina
	c.step(1000, false, true)
	t.check(c.stamina == s1 - ClimbRulesS6.DRAIN_HOLD_PER_S, "S6 climb: hanging still drains less")
	t.check(not c.step(ClimbRulesS6.IDLE_LET_GO_MS, false, false), "S6 climb: no input and no climb key: let go")
	c.stamina = 500
	t.check(not c.step(100, true, true) and c.stamina == 0, "S6 climb: stamina out: let go")
	t.check(not bool(c.can_start({}).ok), "S6 climb: too tired to grab again")
	c.rest(1000)
	t.check(c.stamina == ClimbRulesS6.REGEN_PER_S and bool(c.can_start({}).ok), "S6 climb: stamina regenerates on the ground")
	c.rest(100000)
	t.check(c.stamina == ClimbRulesS6.STAMINA_MAX and c.stamina_pct() == 100, "S6 climb: regen caps at full")


func _test_meshes() -> void:
	for id: String in WorldMeshBuilderS5.S6_MESH_IDS:
		var m := WorldMeshBuilderS5.mesh(id)
		var verts := 0
		for i in m.get_surface_count():
			verts += (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var ab := m.get_aabb()
		t.check(verts >= 12 and ab.position.y <= 0.0 and ab.position.y >= -0.4, "S6 mesh %s: non-empty and grounded (bottom %.2f)" % [id, ab.position.y])
	t.check(WorldMeshBuilderS5.mesh("cave_mouth").get_aabb().end.y > 3.0 and WorldMeshBuilderS5.mesh("cave_mouth").get_surface_count() == 2,
		"S6 mesh: the cave mouth is a tall 3D landmark with glowing moss and lanterns")
	t.check(WorldMeshBuilderS5.mesh("cave_hill") == WorldMeshBuilderS5.mesh("cave_mouth"), "S6 mesh: Frontier cave hills share the cave-mouth mesh")


func _test_cave_hill_scatter() -> void:
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var hills := 0
	for cx in range(-6, 7):
		for cz in range(-6, 7):
			if not FrontierState.has_frontier_floor(cx, cz):
				continue
			for sc: Dictionary in DestructibleWorldS5.scatter(fs.generate_chunk_spec(cx, cz), fs.world_seed):
				if String(sc.kind) == "cave_hill":
					hills += 1
	t.check(hills >= 3, "S6 caves: the Frontier carries natural 3D cave hills (%d in 13x13 chunks)" % hills)
	var d := DestructiblePropS5.build_decor("cave_hill", 0.0, 1.0)
	var it := d.get_node_or_null("EnterCave") as Interactable
	t.check(it != null and it.kind == DigControllerS6.KIND_CAVE and d.find_children("*", "StaticBody3D", true, false).size() == 1,
		"S6 caves: a cave hill has a solid climbable rock body and an E point at its mouth")
	t.check((d.get_node("CaveHillSolid") as StaticBody3D).is_in_group("climbable"), "S6 caves: cave hills are climbable")
	d.free()


# --- 3. scene: digging ------------------------------------------------------------------------------------------------

func _find_dig_spot() -> Vector3:
	for c in [Vector3(-1.0, 0.0, 5.0), Vector3(0.0, 0.0, 3.0), Vector3(2.0, 0.0, 3.5), Vector3(-2.0, 0.0, 2.5), Vector3(6.0, 0.0, 4.0), Vector3(-6.5, 0.0, 10.5)]:
		player.reset_to(c)
		player.sim_aim_point = c + Vector3(0.0, 0.9, -3.0)
		scene.camera_rig.snap_to_target()
		await t.physics_frames(4)
		var why := DigWorldS6.block_reason(scene.dig_ctl.block_context(scene.dig_ctl.dig_point()))
		if why == "":
			return c
	return Vector3.INF


func _test_scene_digging() -> void:
	var dc: DigControllerS6 = scene.dig_ctl
	t.check(dc != null, "S6 scene: DigControllerS6 attached")
	var spot := await _find_dig_spot()
	t.check(spot.is_finite(), "S6 scene: found soft open ground to dig in the landing")
	if not spot.is_finite():
		return
	var at := dc.dig_point()
	var key := DigWorldS6.cell_key(at.x, at.z)
	t.check(not scene.state.drone.unlocked and dc.wants_g_dig(func(a: StringName) -> bool: return a == &"drone", false),
		"S6 scene: G digs while the survey drone is not set up")
	await _press(&"dig")
	await t.physics_frames(2)
	t.check(scene.state.dig6.depth_at(key) == 1, "S6 scene: the dig key carves a pit")
	var pit: Node3D = dc.pit_nodes.get(key)
	t.check(pit != null and pit.get_node_or_null("DigPit") is MeshInstance3D and absf(pit.global_position.y) < 0.05, "S6 scene: a 3D dirt pit mesh sits on the ground")
	await _press(&"dig")
	await t.physics_frames(2)
	t.check(scene.state.dig6.depth_at(key) == 2, "S6 scene: the 2nd dig deepens it")
	await _press(&"dig")
	await t.physics_frames(2)
	t.check(scene.state.dig6.is_open(key), "S6 scene: the 3rd dig opens a mine shaft")
	pit = dc.pit_nodes.get(key)
	var shaft_it: Interactable = pit.get_node_or_null("Use") as Interactable if pit != null else null
	t.check(pit != null and pit.get_node_or_null("MineShaft") is MeshInstance3D and shaft_it != null and shaft_it.kind == DigControllerS6.KIND_SHAFT,
		"S6 scene: a 3D wooden mine shaft with an E point replaces the pit")
	var shaft_pos := scene.state.dig6.pit_pos(key)
	# E at the shaft: down to L-1
	player.reset_to(shaft_pos + Vector3(0.0, 0.0, 1.0))
	await t.physics_frames(4)
	t.check(shaft_it != null and shaft_it.can_use_from(player.global_position, player.aim_dir), "S6 scene: the shaft is usable from beside it")
	scene.interact_target = shaft_it
	scene.interact()
	await t.physics_frames(6)
	t.check(scene.state.ug.current_layer == DigWorldS6.RETURN_LAYER and scene.state.dig6.return_key == key, "S6 scene: E at the shaft descends into the real underground L-1")
	t.check(dc.return_node != null and dc.return_it != null, "S6 scene: a return ladder stands in L-1")
	if dc.return_it != null:
		player.reset_to(dc.return_node.global_position + Vector3(0.0, 0.0, 1.0))
		await t.physics_frames(4)
		t.check(dc.return_it.can_use_from(player.global_position, player.aim_dir), "S6 scene: the return ladder is reachable on the L-1 floor")
	# save while underground, reload, the ladder is still there
	t.check(scene.save_game("s6"), "S6 save: saving underground after a shaft descent")
	t.check(scene.load_game() == SaveService.Status.OK, "S6 save: reload")
	await t.physics_frames(6)
	player = scene.player
	t.check(scene.state.dig6.return_key == key and dc.return_node != null, "S6 save: after reload the return ladder still leads to the same shaft")
	t.check(dc.ascend(), "S6 scene: E on the ladder climbs back up")
	await t.physics_frames(6)
	var back := player.global_position
	t.check(not scene.state.ug.is_underground() and Vector2(back.x - shaft_pos.x, back.z - shaft_pos.z).length() < 1.6,
		"S6 scene: back on the surface right beside the exact shaft (%s vs %s)" % [str(back), str(shaft_pos)])
	t.check(scene.state.dig6.return_key == "" and dc.return_node == null, "S6 scene: the ladder memory is cleared after the climb")
	await t.physics_frames(2)
	t.check(dc.pit_nodes.has(key), "S6 scene: the shaft is drawn again on the surface")
	# persistence on the surface
	t.check(scene.save_game("s6b") and scene.load_game() == SaveService.Status.OK, "S6 save: save + reload on the surface")
	await t.physics_frames(4)
	t.check(scene.state.dig6.is_open(key) and dc.pit_nodes.has(key), "S6 save: the opened shaft survives save / reload")
	# refusals in the scene
	player.reset_to(Vector3(0.0, 0.45, 15.3))
	await t.physics_frames(4)
	t.check(DigWorldS6.block_reason(dc.block_context(dc.dig_point())) != "", "S6 scene: no digging on the ship")


# --- 4. scene: climbing -----------------------------------------------------------------------------------------------

func _make_cliff(at: Vector3, h: float, climbable := true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "TestCliff"
	b.collision_layer = 1
	b.position = at
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4.0, h, 3.0)
	cs.shape = bx
	cs.position = Vector3(0.0, h * 0.5, 0.0)
	b.add_child(cs)
	if climbable:
		b.add_to_group("climbable")
	scene.get_node("Level/Decor").add_child(b)
	return b


func _test_scene_climbing() -> void:
	var spot := Vector3(-1.0, 0.0, 4.0)
	var cliff := _make_cliff(spot + Vector3(0.0, 0.0, -2.2), 2.6)
	await t.physics_frames(2)
	player.reset_to(spot)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(4)
	var stamina0: int = player.climb6.stamina
	# walking into it without the climb key only bumps
	player.sim_move = Vector2(0, -1)
	await t.physics_frames(40)
	t.check(player.traverse == "walk", "S6 climb: walking into a cliff without Shift does not climb")
	player.sim_climb_hold = true
	await t.physics_frames(6)
	t.check(player.traverse == PlayerController.FREE_CLIMB, "S6 climb: Shift + walking into a climbable cliff grabs it")
	var y0 := player.global_position.y
	await t.physics_frames(40)
	t.check(player.global_position.y > y0 + 0.5 or player.climb6.mantles > 0, "S6 climb: W climbs up the face (y %.2f -> %.2f)" % [y0, player.global_position.y])
	t.check(player.climb6.stamina < stamina0, "S6 climb: stamina drains while climbing")
	var mantled := false
	for i in 120:
		await t.physics_frame
		if player.climb6.mantles > 0:
			mantled = true
			break
	await t.physics_frames(4)
	t.check(mantled and player.traverse == "walk" and player.global_position.y > 2.4, "S6 climb: the top edge mantles onto the ledge (y %.2f)" % player.global_position.y)
	var top_y := cliff.global_position.y + 2.6
	t.check(player.global_position.y >= top_y - 0.1 and player.is_on_floor(), "S6 climb: standing on top, not inside the rock")
	player.sim_move = Vector2.ZERO
	player.sim_climb_hold = false
	# let go with Space: falls back down with gravity
	player.reset_to(spot)
	await t.physics_frames(4)
	player.climb6.stamina = ClimbRulesS6.STAMINA_MAX
	player.sim_move = Vector2(0, -1)
	player.sim_climb_hold = true
	await t.physics_frames(8)
	t.check(player.traverse == PlayerController.FREE_CLIMB, "S6 climb: grab again")
	player.request_dash()
	await t.physics_frames(2)
	t.check(player.traverse == "walk", "S6 climb: Space lets go")
	player.sim_move = Vector2.ZERO
	await t.physics_frames(40)
	t.check(player.is_on_floor() and player.global_position.y < 0.3 and player.global_position.z > cliff.global_position.z + 1.5 - 0.6,
		"S6 climb: after letting go gravity brings the explorer down outside the rock")
	# stamina out
	player.sim_move = Vector2(0, -1)
	await t.physics_frames(8)
	if player.traverse == PlayerController.FREE_CLIMB:
		player.climb6.stamina = 1
		player.sim_move = Vector2.ZERO
		await t.physics_frames(3)
		t.check(player.traverse == "walk", "S6 climb: stamina out detaches")
	# a modal detaches at once
	player.climb6.stamina = ClimbRulesS6.STAMINA_MAX
	player.reset_to(spot)
	await t.physics_frames(4)
	player.sim_move = Vector2(0, -1)
	await t.physics_frames(8)
	var grabbed := player.traverse == PlayerController.FREE_CLIMB
	player.ui_modal_open = true
	await t.physics_frames(2)
	t.check(grabbed and player.traverse == "walk", "S6 climb: a UI modal ends the climb at once")
	player.ui_modal_open = false
	player.sim_move = Vector2.ZERO
	player.sim_climb_hold = false
	cliff.queue_free()
	# a wall that is not climbable scenery is refused
	var house := _make_cliff(spot + Vector3(0.0, 0.0, -2.2), 2.6, false)
	await t.physics_frames(2)
	player.reset_to(spot)
	await t.physics_frames(4)
	player.sim_move = Vector2(0, -1)
	player.sim_climb_hold = true
	await t.physics_frames(30)
	t.check(player.traverse == "walk", "S6 climb: buildings / walls outside the climbable groups are not climbed")
	player.sim_move = Vector2.ZERO
	player.sim_climb_hold = false
	house.queue_free()
	await t.physics_frames(2)
	# Phase 3 fixed-path climbs are unchanged
	player.reset_to(spot)
	await t.physics_frames(3)
	var ok: bool = player.start_climb([spot, spot + Vector3(0, 1.0, -0.5), spot + Vector3(0, 1.0, -1.0)])
	t.check(ok and player.traverse == "climb" and player.is_climbing() and not player.is_free_climbing(), "S6 climb: Phase 3 start_climb(points) still works")
	await t.physics_frames(120)
	t.check(player.traverse == "walk", "S6 climb: the fixed climb ends back on foot")
	var tagged := 0
	for n in scene.get_tree().get_nodes_in_group("climbable"):
		if String(n.name) in ForestLanding.CLIMBABLE_LANDING_BODIES:
			tagged += 1
	t.check(tagged >= 1, "S6 climb: the landing's cliffs / ridges / rock walls are climbable (%d)" % tagged)


# --- 5. cave mouth + landing 3D ---------------------------------------------------------------------------------------

func _test_cave_mouth() -> void:
	var cc: CaveController = scene.cave_ctl
	cc._ensure_mouth_built()
	var mr: Node3D = cc.mouth_root
	t.check(mr != null, "S6 cave: the Luminous Cavern mouth exists")
	if mr == null:
		return
	var m3 := mr.get_node_or_null("Mouth3D") as MeshInstance3D
	t.check(m3 != null and m3.mesh != null, "S6 cave: the mouth is a 3D stone arch cut into a hill")
	var sprites := 0
	for ch in mr.get_children():
		if ch is Sprite3D and (ch as Sprite3D).visible:
			sprites += 1
	t.check(sprites == 0, "S6 cave: no flat billboard rocks left at the mouth (%d)" % sprites)
	var enter := mr.get_node_or_null("EnterCave") as Interactable
	t.check(enter != null and enter.enabled and enter.kind == "cave_enter", "S6 cave: the EnterCave point is unchanged")
	var pillars := mr.get_node_or_null("MouthPillars")
	var solid := 0
	if pillars != null:
		for pb in pillars.get_children():
			if pb is StaticBody3D and (pb as StaticBody3D).collision_layer == 1 and (pb as Node).is_in_group("climbable"):
				solid += 1
	t.check(solid == 2, "S6 cave: both stone jambs stay Layer-1 solid and climbable")
	var hill := mr.get_node_or_null("MouthHill") as StaticBody3D
	if hill != null:
		var trapped := 0
		for c in [Vector2i(0, 0), Vector2i(0, -1)]:
			var spec: Dictionary = scene.state.frontier.generate_chunk_spec(c.x, c.y)
			for group in ["nodes", "harvest_nodes"]:
				for n in spec.get(group, []):
					var np: Vector3 = n.position
					for cs in hill.get_children():
						var shape := (cs as CollisionShape3D).shape as BoxShape3D
						var ctr := (cs as CollisionShape3D).global_position
						var hs := shape.size * 0.5 + Vector3(0.4, 0, 0.4)
						if absf(np.x - ctr.x) < hs.x and absf(np.z - ctr.z) < hs.z:
							trapped += 1
		t.check(trapped == 0, "S6 cave: the rock hill never walls in a Frontier node (%d)" % trapped)


func _test_landing_3d() -> void:
	var trees := 0
	var rocks := 0
	var bad := PackedStringArray()
	var first: ForestProp = null
	for p in scene.get_node("Level/Decor").find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		var fn: String = (fp.custom_texture.resource_path.get_file() if fp.custom_texture else fp.asset_key.get_file()).to_lower()
		var v := ForestProp.model_variant_for(fn)
		if v == "" or not fp.upright:
			continue
		if fp.model3d == null:
			bad.append("%s no model" % fp.name)
			continue
		if v.begins_with("tree_"):
			trees += 1
			if first == null and fp.occlude_fade:
				first = fp
		else:
			rocks += 1
		if fp.sprite.visible:
			bad.append("%s sprite visible" % fp.name)
		for mi in fp.model3d.get_children():
			var m := mi as MeshInstance3D
			if m == null or m.mesh == null:
				continue
			if String(m.name) == "Canopy":
				continue
			var ab := m.global_transform * m.get_aabb()
			if ab.position.y > fp.global_position.y + 0.02:
				bad.append("%s floats (%.2f)" % [fp.name, ab.position.y - fp.global_position.y])
	t.check(trees >= 30, "S6 landing: the clearing's trees are 3D models (%d)" % trees)
	t.check(rocks >= 1, "S6 landing: the basalt rocks are 3D models (%d)" % rocks)
	t.check(bad.is_empty(), "S6 landing: every converted prop hides its billboard and stands on the ground", ", ".join(bad))
	if first == null:
		return
	# the 3D model follows the prop's own occlusion fade
	var cam := scene.camera_rig.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	player.reset_to(first.global_position + fwd * 1.3)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(2)
	for i in 20:
		first._process(0.05)
	var canopy := first.model3d.get_node_or_null("Canopy") as MeshInstance3D
	t.check(first.model_alpha() < 0.5 and canopy != null and canopy.material_override != null, "S6 landing: standing behind a 3D tree fades it (alpha %.2f)" % first.model_alpha())
	t.check(first.sprite.modulate.a < 0.5, "S6 landing: the hidden sprite keeps the fade contract the tests rely on")
	player.reset_to(first.global_position + Vector3(4.5, 0, 0))
	await t.physics_frames(2)
	for i in 30:
		first._process(0.05)
	t.check(first.model_alpha() > 0.99 and canopy.material_override == null, "S6 landing: stepping away restores the tree")
