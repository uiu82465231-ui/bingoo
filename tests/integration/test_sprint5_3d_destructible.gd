extends "res://tests/integration/test_forest_landing.gd"
## Sprint 5 Integration Suite: Full 3D Stylized World Models, Richer Density & Everything Choppable / Minable.
##   1. WorldMeshBuilderS5: every tree variant (trunk + canopy), rock, boulder, outcrop, ore, crystal, bush, stump, rubble,
##      mushroom ring, hill ridge and stone arch is a non-empty cached ArrayMesh, grounded (AABB bottom in -0.4..0, never floating).
##   2. DestructiblePropS5 nodes: 3D MeshInstance3D parts + a Layer-1 PropSolid, no Sprite3D.
##   3. DestructibleWorldS5 rules: hit progression, drops into the bag (overflow to the locker), stump, clear stump, integer-ms
##      regrowth, strict SaveV3 block validation, older saves without the block.
##   4. Density scatter: deterministic, more scenery per chunk, trail / pond / cave / gate / clearings clear; SafeSpawn untouched.
##   5. The real Frontier: chunks show 3D models (no tree / rock billboards), chop a tree (E swing + hits), mine a rock,
##      collider removed, drops in the bag, persisted across save + reload.
##   6. OcclusionFadeController fades a 3D canopy / trunk in front of the explorer and keeps the collider solid.

const S5_SAVE := "user://test_saves/sprint5_destructible.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(S5_SAVE).delete_save()
	_test_meshes()
	_test_prop_nodes()
	_test_rules()
	_test_save_block()
	_test_scatter()
	_test_narrow_partial_rects()
	await _boot()
	scene.autosave = false
	scene.save_path = S5_SAVE
	scene.saver = SaveService.new(S5_SAVE)
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	await _test_frontier_models()
	await _test_chop_and_mine_persist()
	await _test_occlusion_fade()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S5_SAVE).delete_save()


# --- 1. meshes --------------------------------------------------------------------------------------------------------

func _mesh_ok(m: Mesh, label: String, min_top := 0.2, grounded := true) -> void:
	t.check(m != null and m.get_surface_count() >= 1, "S5 mesh %s: has surfaces" % label)
	if m == null or m.get_surface_count() < 1:
		return
	var verts := 0
	for i in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(i)
		verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var ab := m.get_aabb()
	t.check(verts >= 12, "S5 mesh %s: non-empty (%d vertices)" % [label, verts])
	if grounded:
		t.check(ab.position.y <= 0.0 and ab.position.y >= -0.4, "S5 mesh %s: grounded, base sunk into the terrain (bottom %.3f)" % [label, ab.position.y])
	t.check(ab.end.y >= min_top, "S5 mesh %s: real 3D height (top %.2f m)" % [label, ab.end.y])


func _test_meshes() -> void:
	for v: String in WorldMeshBuilderS5.TREE_VARIANTS:
		var parts := WorldMeshBuilderS5.tree_parts(v)
		_mesh_ok(parts.trunk, v + " trunk", 1.0)
		_mesh_ok(parts.canopy, v + " canopy", 1.8, false)   # the canopy sits on the trunk; the trunk is the grounded part
		t.check((parts.canopy as ArrayMesh).get_aabb().position.y < (parts.trunk as ArrayMesh).get_aabb().end.y + 0.05,
			"S5 mesh %s: the canopy rests on the trunk (no gap)" % v)
		t.check((parts.canopy as ArrayMesh).get_surface_count() == 2, "S5 mesh %s: canopy has a glow-tip surface" % v)
		var canopy_ab := (parts.canopy as ArrayMesh).get_aabb()
		t.check(canopy_ab.size.y >= 1.05, "S5 mesh %s: canopy is tall enough to be an occluder (%.2f m)" % [v, canopy_ab.size.y])
	for id: String in WorldMeshBuilderS5.MESH_IDS:
		_mesh_ok(WorldMeshBuilderS5.mesh(id), id, 0.05 if id == "rubble" else 0.15)
	var before := WorldMeshBuilderS5.builds
	var again := WorldMeshBuilderS5.mesh("boulder")
	var parts2 := WorldMeshBuilderS5.tree_parts("tree_root")
	t.check(WorldMeshBuilderS5.builds == before and again == WorldMeshBuilderS5.mesh("boulder") and parts2.trunk == WorldMeshBuilderS5.tree_parts("tree_root").trunk,
		"S5 mesh: meshes are cached and shared per variant (no rebuild per instance)")
	var mat := (WorldMeshBuilderS5.mesh("rock") as ArrayMesh).surface_get_material(0) as StandardMaterial3D
	t.check(mat != null and mat.vertex_color_use_as_albedo and mat == WorldMeshBuilderS5.body_material(), "S5 mesh: one shared vertex-colour body material")
	t.check(WorldMeshBuilderS5.mesh("hill_ridge").get_aabb().end.y > 2.2 and WorldMeshBuilderS5.mesh("arch_stone").get_aabb().end.y > 2.8,
		"S5 mesh: terraced hill ridge and stone arch are tall 3D scenery")
	t.check(WorldMeshBuilderS5.convex_shape("hill_ridge") is ConvexPolygonShape3D, "S5 mesh: the hill ridge has a convex Layer-1 collision shape")


# --- 2. prop nodes ----------------------------------------------------------------------------------------------------

func _test_prop_nodes() -> void:
	var tree := DestructiblePropS5.new()
	tree.setup_prop(DestructibleWorldS5.make_key(3, -2, 101), "tree_root", 0.7, 1.0)
	t.check(tree.find_children("*", "Sprite3D", true, false).is_empty(), "S5 prop: a tree has no flat sprite")
	t.check(tree.trunk_mi != null and tree.canopy_mi != null and tree.trunk_mi.mesh != null and tree.canopy_mi.mesh != null, "S5 prop: tree = 3D Trunk + Canopy meshes")
	t.check(tree.body != null and tree.body.collision_layer == 1 and not tree.col.disabled, "S5 prop: the trunk is a Layer-1 solid")
	t.check(tree.kind == DestructiblePropS5.KIND and tree.prop_class == "tree" and tree.action_verb() == "Chop", "S5 prop: chop verb and kind")
	tree.show_state(true, true)
	t.check(not tree.model.visible and tree.stump_mi != null and tree.stump_mi.visible and tree.body.collision_layer == 0 and tree.col.disabled,
		"S5 prop: a felled tree hides its model, shows a stump and drops its collider")
	t.check(tree.enabled and tree.prompt == "Clear stump", "S5 prop: the stump can be cleared with E")
	tree.show_state(true, false)
	t.check(not tree.enabled and not tree.stump_mi.visible, "S5 prop: a cleared stump leaves nothing to use")
	tree.show_state(false, false)
	t.check(tree.model.visible and tree.body.collision_layer == 1 and tree.enabled, "S5 prop: a regrown tree is solid again")
	tree.free()
	var rock := DestructiblePropS5.new()
	rock.setup_prop(DestructibleWorldS5.make_key(0, 0, 2), "rock_outcrop", 0.0, 1.0)
	t.check(rock.canopy_mi == null and rock.trunk_mi != null and String(rock.trunk_mi.name) == "Rock" and rock.action_verb() == "Mine", "S5 prop: a rock is one 3D Rock mesh")
	rock.show_state(true, false)
	t.check(rock.stump_mi != null and String(rock.stump_mi.name) == "Rubble" and rock.body.collision_layer == 0, "S5 prop: a mined rock crumbles to walk-through rubble")
	rock.free()
	var walk := DestructiblePropS5.new()
	walk.setup_prop(DestructibleWorldS5.make_key(0, 0, 3), "rock", 0.0, 1.0, false)
	t.check(walk.body != null and walk.body.collision_layer == 0, "S5 prop: a prop on the trail corridor stays walk-through")
	walk.free()
	for dk: String in DestructibleWorldS5.DECOR_KINDS:
		var d := DestructiblePropS5.build_decor(dk, 0.3, 1.0)
		var meshes := d.find_children("*", "MeshInstance3D", true, false)
		t.check(meshes.size() == 1 and (meshes[0] as MeshInstance3D).mesh != null, "S5 decor %s: one 3D mesh" % dk)
		var solids := d.find_children("*", "StaticBody3D", true, false)
		t.check((dk == "mushroom_ring") == solids.is_empty(), "S5 decor %s: solid only for hills / arches (%d bodies)" % [dk, solids.size()])
		d.free()


# --- 3. rules ---------------------------------------------------------------------------------------------------------

func _test_rules() -> void:
	var db := ContentDB.load_default()
	var bag := Inventory.new(db, 8)
	var locker := Inventory.new(db, 0)
	var d5 := DestructibleWorldS5.new()
	var key := DestructibleWorldS5.make_key(-64, 64, 0)   # a seam-edge chunk: keys are canonical chunk coordinates
	t.check(bool(DestructibleWorldS5.parse_key(key)[0]) and not bool(DestructibleWorldS5.parse_key("1:2")[0]) and not bool(DestructibleWorldS5.parse_key("1:2:-3")[0])
		and not bool(DestructibleWorldS5.parse_key("a:b:c")[0]), "S5 rules: prop keys are cx:cz:idx")
	var need := DestructibleWorldS5.hits_needed("tree_root")
	t.check(need >= 3 and need <= 4 and DestructibleWorldS5.hits_needed("rock") >= 3 and DestructibleWorldS5.hits_needed("rock_outcrop") <= 5,
		"S5 rules: trees take 3-4 hits, rocks 3-5")
	for i in need - 1:
		var r := d5.hit(key, "tree_root", bag, locker)
		t.check(bool(r.ok) and not bool(r.broke) and int(r.hits) == i + 1, "S5 rules: swing %d/%d lands without felling" % [i + 1, need])
	t.check(bag.count("alien_wood") == 0, "S5 rules: no drop before the last hit")
	var last := d5.hit(key, "tree_root", bag, locker)
	t.check(bool(last.ok) and bool(last.broke) and bag.count("alien_wood") >= 2 and bag.count("bio_filament") >= 1, "S5 rules: the last hit fells the tree and pays wood + fibre", str(last.gave))
	t.check(d5.is_cleared(key) and d5.has_stump(key) and d5.fells == 1 and String(last.seed_src) != "", "S5 rules: a felled tree leaves a stump (and can drop a wild seed)")
	t.check(not bool(d5.hit(key, "tree_root", bag, locker).ok), "S5 rules: a felled tree cannot be felled again")
	var wood := bag.count("alien_wood")
	t.check(bool(d5.clear_stump(key, bag, locker).ok) and not d5.has_stump(key) and d5.is_cleared(key) and bag.count("alien_wood") == wood + 1,
		"S5 rules: clearing the stump gives one Alien Wood and keeps the spot cleared")
	var regrow := d5.regrow_left_ms(key)
	d5.tick_ms(regrow - 1)
	t.check(d5.is_cleared(key), "S5 rules: still cleared 1 ms before regrowth")
	d5.tick_ms(1)
	t.check(not d5.is_cleared(key) and d5.hits_done(key) == 0, "S5 rules: the tree regrows on its integer-ms timer")
	# full bag: overflow goes to the ship locker, never lost
	var full := Inventory.new(db, 1)
	full.add("spore_dust", 1)
	var rk := DestructibleWorldS5.make_key(1, 0, 100)
	var rr := {}
	for i in DestructibleWorldS5.hits_needed("boulder"):
		rr = d5.hit(rk, "boulder", full, locker)
	t.check(bool(rr.broke) and int((rr.to_locker as Dictionary).get("basalt_core", 0)) >= 2 and locker.count("basalt_core") >= 2,
		"S5 rules: with a full bag the drops go to the ship locker", str(rr))
	t.check(not d5.has_stump(rk) and d5.is_cleared(rk), "S5 rules: a mined boulder leaves no stump")
	var h1 := DestructibleWorldS5.bonus_roll("0:0:1", 3)
	t.check(h1 == DestructibleWorldS5.bonus_roll("0:0:1", 3) and h1 >= 0 and h1 < 1000, "S5 rules: the bonus roll is deterministic")
	t.check(not bool(DestructibleWorldS5.can_hit("moon_cheese", null).ok), "S5 rules: unknown kinds are not harvestable")
	# tool gate through HarvestState
	var gs := GameState1B.new(db)
	t.check(bool(DestructibleWorldS5.can_hit("tree_root", gs.res4j).ok) and bool(DestructibleWorldS5.can_hit("ore_violet", gs.res4j).ok),
		"S5 rules: the starter tools chop and mine every S5 kind (tier 1)")


# --- 3b. SaveV3 block -------------------------------------------------------------------------------------------------

func _roundtrip(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d)) as Dictionary


func _test_save_block() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	var svc := SaveService.new(S5_SAVE)
	var plain := svc.snapshot(gs)
	t.check(not plain.has("destructible_s5"), "S5 save: a fresh world writes no destructible_s5 block")
	var k1 := DestructibleWorldS5.make_key(0, 1, 4)
	var k2 := DestructibleWorldS5.make_key(-3, 2, 103)
	for i in DestructibleWorldS5.hits_needed("tree_giant"):
		gs.dest5.hit(k1, "tree_giant", gs.bag, gs.locker)
	for i in DestructibleWorldS5.hits_needed("ore_cyan"):
		gs.dest5.hit(k2, "ore_cyan", gs.bag, gs.locker)
	gs.dest5.tick_ms(1234)
	var snap := svc.snapshot(gs)
	t.check(snap.has("destructible_s5") and int(snap.save_version) == 3, "S5 save: SaveV3 carries destructible_s5")
	var parsed := _roundtrip(snap)
	var gs2 := GameState1B.new(db)
	var errs := gs2.load_dict(parsed)
	t.check(errs.is_empty(), "S5 save: the block loads back", "; ".join(errs))
	t.check(gs2.dest5.is_cleared(k1) and gs2.dest5.has_stump(k1) and gs2.dest5.is_cleared(k2) and not gs2.dest5.has_stump(k2)
		and gs2.dest5.regrow_left_ms(k1) == gs.dest5.regrow_left_ms(k1) and gs2.dest5.fells == 2, "S5 save: cleared props, stump and whole-ms timers round-trip")
	# strict refusals, nothing applied
	var cases := [
		["fractional timer", func(d: Dictionary) -> void: d.destructible_s5.cleared[k1].regrow_ms = 10.5],
		["negative timer", func(d: Dictionary) -> void: d.destructible_s5.cleared[k1].regrow_ms = -1],
		["over-long timer", func(d: Dictionary) -> void: d.destructible_s5.cleared[k1].regrow_ms = 99999999],
		["unknown kind", func(d: Dictionary) -> void: d.destructible_s5.cleared[k1].kind = "moon_cheese"],
		["bad key", func(d: Dictionary) -> void: d.destructible_s5.cleared["x:y"] = {"kind": "rock", "regrow_ms": 5, "stump": false}],
		["stump on a rock", func(d: Dictionary) -> void: d.destructible_s5.cleared[k2].stump = true],
		["unknown field", func(d: Dictionary) -> void: d.destructible_s5["hits"] = {}],
		["bad version", func(d: Dictionary) -> void: d.destructible_s5.version = 2],
	]
	for c in cases:
		var bad := _roundtrip(snap)
		(c[1] as Callable).call(bad)
		var gs3 := GameState1B.new(db)
		t.check(not gs3.load_dict(bad).is_empty() and gs3.dest5.is_default(), "S5 save: %s is refused and nothing is applied" % String(c[0]))
	var legacy := _roundtrip(plain)
	var gs4 := GameState1B.new(db)
	t.check(gs4.load_dict(legacy).is_empty() and gs4.dest5.is_default(), "S5 save: an older SaveV3 without destructible_s5 loads (nothing cleared)")
	var v2 := FileAccess.get_file_as_string("res://tests/fixtures/saves/save_v2_from_2a.json")
	if v2 != "":
		var v2d: Variant = JSON.parse_string(v2)
		if v2d is Dictionary:
			var gs5 := GameState1B.new(db)
			t.check(gs5.load_dict(v2d).is_empty() and gs5.dest5.is_default(), "S5 save: the 2A SaveV2 fixture still loads")


# --- 4. scatter -------------------------------------------------------------------------------------------------------

## Regression: Rect2.grow(-d) on a floor strip narrower than 2 d gave a negative-size Rect2 and an engine ERROR in has_point.
func _test_narrow_partial_rects() -> void:
	var chunk := Rect2(-704.0, 288.0, 16.0, 16.0)
	for kind in ["cave_hill", "hill_ridge"]:
		var cr: float = float(DestructibleWorldS5.CLEARANCE[kind])
		var d: float = cr * 0.6 + 0.9
		var narrow_w := Rect2(-704.0, 288.0, 4.0, 16.0)     # width 4 < 2 d
		var narrow_h := Rect2(-704.0, 288.0, 16.0, 5.0)     # height 5 < 2 d
		var wide := Rect2(-704.0, 288.0, 16.0, 16.0)
		var p := Vector2(-696.0, 296.0)
		for strip: Rect2 in [narrow_w, narrow_h]:
			var spec := {"rect": chunk, "is_partial": true, "floor_rects": [strip]}
			t.check(not DestructibleWorldS5._spot_ok(spec, p, cr, [], []), "S5 narrow strip %s rejects %s" % [str(strip.size), kind])
			var sc := DestructibleWorldS5.scatter({"cx": -44, "cz": 18, "rect": chunk, "biome": "forest", "is_partial": true, "floor_rects": [strip], "props": []}, 12345)
			for it: Dictionary in sc:
				t.check(not (String(it.get("kind", "")) == kind), "S5 narrow strip scatter places no %s" % kind)
		t.check(wide.size.x > 2.0 * d, "S5 wide strip is wide enough for %s" % kind)
		var spec_ok := {"rect": chunk, "is_partial": true, "floor_rects": [wide]}
		t.check(DestructibleWorldS5._spot_ok(spec_ok, p, cr, [], []), "S5 wide strip accepts %s" % kind)
		# the chunk rect itself too narrow
		var tiny := {"rect": Rect2(-704.0, 288.0, 1.0, 16.0)}
		t.check(not DestructibleWorldS5._spot_ok(tiny, p, cr, [], []), "S5 over-shrunk chunk rect rejects %s" % kind)


func _test_scatter() -> void:
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var total_legacy := 0
	var total_new := 0
	var kinds := {}
	var bad := PackedStringArray()
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, -2), Vector2i(-5, 7), Vector2i(10, 10), Vector2i(-40, 22), Vector2i(64, -64)]:
		if not FrontierState.has_frontier_floor(c.x, c.y):
			continue
		var spec := fs.generate_chunk_spec(c.x, c.y)
		var a := DestructibleWorldS5.scatter(spec, fs.world_seed)
		var b := DestructibleWorldS5.scatter(spec, fs.world_seed)
		t.check(JSON.stringify(a) == JSON.stringify(b), "S5 scatter %s: deterministic" % str(c))
		total_legacy += (spec.props as Array).size()
		total_new += a.size()
		var idxs := {}
		var rect: Rect2 = spec.rect
		for sc: Dictionary in a:
			kinds[String(sc.kind)] = true
			var p: Vector3 = sc.position
			if idxs.has(int(sc.idx)) or int(sc.idx) < DestructibleWorldS5.SCATTER_BASE_IDX:
				bad.append("%s dup idx %d" % [str(c), int(sc.idx)])
			idxs[int(sc.idx)] = true
			if not rect.has_point(Vector2(p.x, p.z)):
				bad.append("%s outside chunk" % str(c))
			if bool(spec.has_road) and p.z > 1.4 and p.z < 8.6:
				bad.append("%s on the trail at %s" % [str(c), str(p)])
			var wr: Rect2 = spec.water_rect
			if wr.size.x > 0.0 and FrontierState.pond_radial(Vector2(p.x, p.z), wr) <= 1.25:
				bad.append("%s in the pond" % str(c))
			if FrontierState.in_civ_clearing(p):
				bad.append("%s in a clearing" % str(c))
			for pr in spec.props:
				if Vector2(p.x, p.z).distance_to(Vector2((pr.position as Vector3).x, (pr.position as Vector3).z)) < 1.0:
					bad.append("%s on top of a prop" % str(c))
	t.check(bad.is_empty(), "S5 scatter: trails, ponds, clearings and existing props stay clear", ", ".join(bad))
	t.check(total_new * 2 >= total_legacy, "S5 scatter: density grows by at least half on top of the legacy scenery (legacy %d + new %d)" % [total_legacy, total_new])
	for k in ["tree_root", "tree_wetland", "tree_crystal", "bush", "boulder"]:
		t.check(kinds.has(k), "S5 scatter: the bands spawn %s" % k)
	# avoid shapes (explorer structures) are respected
	var spec0 := fs.generate_chunk_spec(1, 0)
	var open_spots := DestructibleWorldS5.scatter(spec0, fs.world_seed)
	if not open_spots.is_empty():
		var p0: Vector3 = open_spots[0].position
		var guarded := DestructibleWorldS5.scatter(spec0, fs.world_seed, [{"x": p0.x, "z": p0.z, "r": 2.0}])
		var hit := false
		for sc: Dictionary in guarded:
			if Vector2((sc.position as Vector3).x, (sc.position as Vector3).z).distance_to(Vector2(p0.x, p0.z)) < 2.0:
				hit = true
		t.check(not hit, "S5 scatter: nothing grows on an explorer structure")
	# SafeSpawn: the landing clearing is outside the Frontier, so no S5 prop can land on a spawn point
	for sd in [1, 777, 40291, 123456]:
		var sp := SafeSpawn.pick_safe_spawn(sd)
		t.check(not FrontierState.is_in_frontier(sp), "S5 scatter: SafeSpawn %d stays in the landing clearing (%s), clear of Frontier scenery" % [sd, str(sp)])


# --- 5. the real Frontier ---------------------------------------------------------------------------------------------

func _resident_props(keys: Array) -> Array[DestructiblePropS5]:
	var out: Array[DestructiblePropS5] = []
	for k in keys:
		var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
		for key in rec.get("s5_props", {}):
			var dp: DestructiblePropS5 = rec.s5_props[key]
			if is_instance_valid(dp):
				out.append(dp)
	return out


## Stand on the trail in chunk (1, 0): the 3x3 stream window keeps chunks (0, 0), (1, 0) and (2, 0) resident.
func _stand_mid() -> void:
	player.reset_to(Vector3(58.0, 0.0, 5.0))
	scene.camera_rig.snap_to_target()
	scene.frontier_ctl.ensure_floor_for(Vector3(58.0, 0.0, 5.0))
	await t.physics_frames(6)


func _test_frontier_models() -> void:
	await _stand_mid()
	var billboards := 0
	var models := 0
	var decor := 0
	var floating := 0
	for k in ["0,0", "1,0", "2,0"]:
		var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
		t.check(not rec.is_empty(), "S5 frontier: chunk %s is resident" % k)
		if rec.is_empty():
			continue
		for ch in (rec.root as Node3D).get_children():
			if ch is Sprite3D and (ch as Sprite3D).texture != null:
				var fn := (ch as Sprite3D).texture.resource_path.get_file()
				if fn.begins_with("tree_") or fn.begins_with("rock_basalt") or fn.begins_with("crystal_spire"):
					billboards += 1
			if ch is DestructiblePropS5:
				models += 1
				var dp := ch as DestructiblePropS5
				if absf(dp.global_position.y) > 0.02 or dp.find_children("*", "Sprite3D", true, false).size() > 0:
					floating += 1
			if String(ch.name).begins_with("DecorS5_"):
				decor += 1
				if absf((ch as Node3D).global_position.y) > 0.02:
					floating += 1
	t.check(billboards == 0, "S5 frontier: no flat tree / rock / spire billboards left on the chunks (%d)" % billboards)
	t.check(models >= 15, "S5 frontier: the first three chunks carry dense 3D choppable models (%d)" % models)
	t.check(floating == 0, "S5 frontier: every 3D model / scenery piece stands on the ground (%d off)" % floating)
	var dbg: Dictionary = scene.frontier_ctl.s5_debug()
	# s5_debug covers every resident chunk (the whole 3x3 stream window), so its scenery count is compared with all of them
	var resident_decor := 0
	for k in scene.frontier_ctl.resident:
		var rrec: Dictionary = scene.frontier_ctl.resident[k]
		if is_instance_valid(rrec.root):
			for ch in (rrec.root as Node3D).get_children():
				if String(ch.name).begins_with("DecorS5_"):
					resident_decor += 1
	t.check(int(dbg.resident_props) >= models and int(dbg.decor) == resident_decor and resident_decor >= decor,
		"S5 frontier: diagnostics count the resident props and scenery", "%s (window decor %d, first three chunks %d)" % [str(dbg), resident_decor, decor])
	var hn_models := 0
	for n in scene.get_tree().get_nodes_in_group("harvest_nodes"):
		var hn := n as HarvestNode
		if hn != null and hn.node_type in ["tree", "rock", "vein"] and hn.is_visible_in_tree():
			if hn._model != null and not hn._sprite.visible:
				hn_models += 1
	t.check(hn_models >= 3, "S5 frontier: 4J tree / rock / vein harvest nodes render as 3D models too (%d)" % hn_models)


func _place_beside(dp: DestructiblePropS5) -> bool:
	var base := dp.global_position
	for dir in [Vector3(1.6, 0, 0), Vector3(-1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, -1.6), Vector3(1.2, 0, 1.2), Vector3(-1.2, 0, -1.2)]:
		var at: Vector3 = base + dir
		if scene.state.frontier.water_at(WorldWrap.wrap_pos(at)):
			continue
		player.reset_to(at)
		scene.camera_rig.snap_to_target()
		await t.physics_frames(3)
		player.sim_aim_point = dp.aim_center()
		if dp.can_use_from(player.global_position, player.aim_dir):
			return true
	return false


func _pick(cls: String) -> DestructiblePropS5:
	for dp in _resident_props(["0,0", "1,0", "2,0"]):
		if dp.prop_class == cls and dp.solid and not dp.felled and dp.is_visible_in_tree():
			return dp
	return null


func _test_chop_and_mine_persist() -> void:
	await _stand_mid()
	var tree := _pick("tree")
	t.check(tree != null, "S5 chop: found a 3D tree on the Frontier")
	if tree == null:
		return
	var tkey := tree.target_id
	var need := DestructibleWorldS5.hits_needed(tree.s5_kind)
	var wood0 := scene.state.bag.count("alien_wood") + scene.state.locker.count("alien_wood")
	var reach: bool = await _place_beside(tree)
	t.check(reach, "S5 chop: the explorer can stand beside the tree and use it")
	if reach:
		t.check(scene.harvest_ctl.prop_prompt(tree).contains("Chop"), "S5 chop: the prompt offers to chop", scene.harvest_ctl.prop_prompt(tree))
		t.check(scene.harvest_ctl.start_chop(tree), "S5 chop: [E] starts a swing")
		await t.physics_frames(70)
		t.check(scene.state.dest5.hits_done(tkey) == 1 and not scene.harvest_ctl.is_harvesting(), "S5 chop: one swing = one hit (%d/%d)" % [scene.state.dest5.hits_done(tkey), need])
	while not scene.state.dest5.is_cleared(tkey):
		var r: Dictionary = scene.harvest_ctl.apply_prop_hit(tree)
		if not bool(r.get("ok", false)):
			break
	await t.physics_frames(30)
	var wood1 := scene.state.bag.count("alien_wood") + scene.state.locker.count("alien_wood")
	t.check(scene.state.dest5.is_cleared(tkey) and wood1 >= wood0 + 1, "S5 chop: the tree falls and its wood lands in the inventory (%d -> %d)" % [wood0, wood1])
	t.check(tree.body.collision_layer == 0 and tree.col.disabled and not tree.model.visible and tree.stump_mi != null and tree.stump_mi.visible,
		"S5 chop: the Layer-1 trunk collider is gone and a 3D stump remains")
	# mine a rock
	var rock := _pick("rock")
	if rock == null:
		rock = _pick("ore")
	t.check(rock != null, "S5 mine: found a 3D rock / ore outcrop on the Frontier")
	var rkey := ""
	if rock != null:
		rkey = rock.target_id
		var basalt0 := scene.state.bag.count("basalt_core") + scene.state.locker.count("basalt_core")
		var n := 0
		while not scene.state.dest5.is_cleared(rkey) and n < 8:
			var r2: Dictionary = scene.harvest_ctl.apply_prop_hit(rock)
			n += 1
			if not bool(r2.get("ok", false)):
				break
		t.check(scene.state.dest5.is_cleared(rkey) and n == DestructibleWorldS5.hits_needed(rock.s5_kind), "S5 mine: the rock breaks on its %d-th hit" % n)
		t.check(rock.body.collision_layer == 0 and scene.state.bag.count("basalt_core") + scene.state.locker.count("basalt_core") > basalt0 or rock.prop_class == "ore",
			"S5 mine: collider removed and stone drops paid")
	# persistence: save, reload, rebuild the chunks
	await _stand_mid()
	t.check(scene.save_game("s5_test"), "S5 save: the game saves with cleared props")
	var st := scene.load_game()
	t.check(st == SaveService.Status.OK, "S5 save: the save reloads")
	await t.physics_frames(4)
	player = scene.player
	await _stand_mid()
	var again: DestructiblePropS5 = null
	var again_rock: DestructiblePropS5 = null
	for dp in _resident_props(["0,0", "1,0", "2,0"]):
		if dp.target_id == tkey:
			again = dp
		if dp.target_id == rkey:
			again_rock = dp
	t.check(scene.state.dest5.is_cleared(tkey) and again != null and again.felled and not again.model.visible and again.body.collision_layer == 0,
		"S5 save: the felled tree is still felled after reload (stump, no collider)")
	t.check(rkey == "" or (again_rock != null and again_rock.felled), "S5 save: the mined rock stays mined after reload")
	# regrowth on gameplay time brings it back
	scene.state.dest5.tick_ms(scene.state.dest5.regrow_left_ms(tkey))
	await t.physics_frames(3)
	t.check(again != null and not again.felled and again.model.visible and again.body.collision_layer == 1, "S5 regrow: the tree regrows, solid again")


# --- 6. occlusion fade ------------------------------------------------------------------------------------------------

func _test_occlusion_fade() -> void:
	var ctl: OcclusionFadeController = scene.occlusion_ctl
	t.check(ctl != null, "S5 fade: OcclusionFadeController present")
	if ctl == null:
		return
	var cam := scene.camera_rig.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spot := Vector3(1.5, 0.0, 9.2)
	var tree := DestructiblePropS5.new()
	tree.setup_prop(DestructibleWorldS5.make_key(9, 9, 199), "tree_giant", 0.0, 1.0)
	tree.position = spot
	scene.get_node("Level/Decor").add_child(tree)
	ctl.refresh_candidates()
	player.reset_to(spot + fwd * 1.5)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(2)
	for _i in 24:
		ctl.force_step(0.025)
	var a_canopy := ctl.current_alpha_for(tree.canopy_mi)
	var a_trunk := ctl.current_alpha_for(tree.trunk_mi)
	t.check(a_canopy <= 0.4 or a_trunk <= 0.4, "S5 fade: the 3D tree in front of the explorer fades (canopy %.2f, trunk %.2f)" % [a_canopy, a_trunk])
	t.check(tree.body.collision_layer == 1 and not tree.col.disabled, "S5 fade: the faded tree keeps its Layer-1 trunk")
	player.reset_to(spot + Vector3(5.0, 0.0, 0.0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(2)
	for _i in 40:
		ctl.force_step(0.025)
	t.check(ctl.current_alpha_for(tree.canopy_mi) > 0.98 and tree.canopy_mi.material_override == null, "S5 fade: stepping clear restores the canopy (alpha %.2f)" % ctl.current_alpha_for(tree.canopy_mi))
	tree.queue_free()
	await t.process_frame
	ctl.refresh_candidates()
