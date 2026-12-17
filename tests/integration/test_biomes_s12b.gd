extends "res://tests/integration/test_forest_landing.gd"
## Sprint 12B Integration Suite: Shallow Sea & Islands + 3D impact craters + biome palettes.
##   1. Sea chunks: only Shallow Sea macro chunks off the road / starter valley / partial floors / civ clearings; wide water,
##      1..2 dry islands inside the chunk, every node / prop / harvest node / scatter piece on dry island land, sandbars join
##      the islands and link symmetrically across edges, beaches on every coast edge, no water cracks across chunk or
##      world seams.
##   2. Craters: 1..2 per full off-road Crater Plains chunk in 3 sizes, inside the chunk (size-guarded Rect2), clear of
##      clearings, legacy content never on a rim band, scatter / 4T features / waystone keep off, walkable rim slopes.
##   3. Shared meshes / materials / shapes (cached), every S12B mesh under the occluder height, no lights, no scripts.
##   4. The real Frontier: sea chunk swims / walks / wades, crater rim walked over, no OmniLight3D / _process / occlusion
##      rescan added, Build Mode refuses sea water and craters, the starter road stays dry.

const S12B_SAVE := "user://test_saves/biomes_s12b.json"
const SCAN := 24   # chunk scan half-size for the rule checks (49 x 49 chunks around the gate)

var fs: FrontierState
var seed_val := 0
var sea_chunks: Array[Vector2i] = []
var crater_chunks: Array[Vector2i] = []


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(S12B_SAVE).delete_save()
	fs = FrontierState.new()
	fs.ensure_seed(0)
	seed_val = fs.world_seed
	_scan()
	_test_sea_classification()
	_test_sea_layouts()
	_test_sea_seams()
	_test_craters()
	_test_shared_meshes()
	await _boot()
	scene.autosave = false
	scene.save_path = S12B_SAVE
	scene.saver = SaveService.new(S12B_SAVE)
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	await _test_scene_sea()
	await _test_scene_crater()
	_test_build_mode()
	await _test_starter_road()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S12B_SAVE).delete_save()


func _scan() -> void:
	for cx in range(-SCAN, SCAN + 1):
		for cz in range(-SCAN, SCAN + 1):
			if SeaIslandsS12.is_sea_chunk(cx, cz, seed_val):
				sea_chunks.append(Vector2i(cx, cz))
			elif BiomeMapS12.chunk_biome(cx, cz, seed_val) == BiomeMapS12.CRATER and not FrontierState.is_reserved(cx, cz) and cz != 0:
				crater_chunks.append(Vector2i(cx, cz))


func _v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- 1. sea classification ----------------------------------------------------------------------------------------------

func _test_sea_classification() -> void:
	t.check(sea_chunks.size() >= 40, "S12B sea: the scan finds Shallow Sea chunks (%d)" % sea_chunks.size())
	var bad := []
	for c in sea_chunks:
		if BiomeMapS12.chunk_biome(c.x, c.y, seed_val) != BiomeMapS12.SEA:
			bad.append("%s not Shallow Sea" % str(c))
		if BiomeMapS12.in_legacy_valley(c.x, c.y) or FrontierState.is_reserved(c.x, c.y) or (c.y == 0 and c.x >= 0):
			bad.append("%s protected" % str(c))
		if FrontierState.overlaps_civ_clearing(FrontierState.chunk_rect(c.x, c.y).grow(SeaIslandsS12.SEA_CIV_MARGIN_M)):
			bad.append("%s next to a clearing" % str(c))
	t.check(bad.is_empty(), "S12B sea: only Shallow Sea chunks off the valley, road, partial floors and clearings", str(bad.slice(0, 5)))
	var dry := true
	for cx in range(-1, 3):
		for cz in range(-2, 3):
			dry = dry and not SeaIslandsS12.is_sea_chunk(cx, cz, seed_val) and not bool(fs.generate_chunk_spec(cx, cz).get("sea", true))
	for cx in range(0, 65):
		dry = dry and not SeaIslandsS12.is_sea_chunk(cx, 0, seed_val)
	t.check(dry, "S12B sea: the starter valley (incl. chunk 1,0) and every main-road chunk keep their pre-S12B ground")
	var wet10 := fs.generate_chunk_spec(1, 0)
	t.check((wet10.water_rect as Rect2).size.x > 0.0 and not bool(wet10.sea), "S12B sea: chunk (1,0) keeps its wetland pond")


# --- 2. sea layouts ----------------------------------------------------------------------------------------------------

func _test_sea_layouts() -> void:
	var bad := []
	var water_frac_min := 1.0
	var two := 0
	var linked := 0
	var edges := 0
	var content := 0
	var scattered := 0
	var fauna_sea := 0
	var sd3 := SurvivalS3Data.load_default()
	for c in sea_chunks:
		var spec := fs.generate_chunk_spec(c.x, c.y)
		var lay: Dictionary = spec.sea_layout
		var rect: Rect2 = spec.rect
		var islands: Array = lay.islands
		if not bool(spec.sea) or (spec.water_rect as Rect2).size.x > 0.0:
			bad.append("%s spec not sea / has a pond" % str(c))
		if islands.size() < 1 or islands.size() > 2:
			bad.append("%s has %d islands" % [str(c), islands.size()])
		if islands.size() == 2:
			two += 1
			var joined := false
			for b in lay.bars:
				joined = joined or ((b.a == islands[0].c and b.b == islands[1].c) or (b.a == islands[1].c and b.b == islands[0].c))
			if not joined:
				bad.append("%s islands not joined by a sandbar" % str(c))
		for isl in islands:
			for k in 36:
				var a := TAU * float(k) / 36.0
				var e: Vector2 = (isl.c as Vector2) + Vector2(cos(a), sin(a)) * float(isl.r) * SeaIslandsS12.island_edge(a, int(isl.v)) * 1.14
				if not rect.has_point(e):
					bad.append("%s island skirt leaves the chunk" % str(c))
					break
			if SeaIslandsS12.water_at(isl.c, seed_val):
				bad.append("%s island centre is water" % str(c))
		# wide water: sample a 0.5 m grid
		var wet := 0
		var n := 0
		for i in 32:
			for j in 32:
				var p := rect.position + Vector2(0.25 + 0.5 * float(i), 0.25 + 0.5 * float(j))
				n += 1
				if fs.water_at(Vector3(p.x, 0.0, p.y)):
					wet += 1
		water_frac_min = minf(water_frac_min, float(wet) / float(n))
		# every piece of content stands on dry island land, clear of the crags
		for grp in ["nodes", "harvest_nodes", "props"]:
			for it in spec[grp]:
				var p := _v2(it.position)
				content += 1
				if not SeaIslandsS12.on_island(p, lay, 0.5) or SeaIslandsS12.on_crag(p, lay, 0.5) or fs.water_at(it.position):
					bad.append("%s %s %s off the islands" % [str(c), grp, str(p)])
		for sc in DestructibleWorldS5.scatter(spec, seed_val):
			scattered += 1
			var sp := _v2(sc.position)
			if not SeaIslandsS12.on_island(sp, lay, 0.3) or fs.water_at(sc.position):
				bad.append("%s scatter %s in the water" % [str(c), str(sp)])
		for w in spec.wildlife:
			if String(w.species) != "wetland_moth":
				bad.append("%s walking wildlife %s" % [str(c), String(w.species)])
		var f3 := FaunaS3.plan_chunk(spec, seed_val, sd3)
		if f3.size() > 1:
			bad.append("%s S3 pack in the sea" % str(c))
		for sp in f3:
			fauna_sea += 1
			if not SeaIslandsS12.on_island(_v2(sp.pos), lay, 1.0):
				bad.append("%s S3 animal off its island" % str(c))
		var feat := FrontierFeatures.feature_for(spec, seed_val)
		if not feat.is_empty():
			var fr: Rect2 = feat.rect
			for q in [fr.position, fr.end, Vector2(fr.end.x, fr.position.y), Vector2(fr.position.x, fr.end.y)]:
				if not SeaIslandsS12.on_island(q, lay):
					bad.append("%s 4T feature off its island" % str(c))
					break
		# coast beaches: a strip along every edge that faces land is dry
		var coast: Array = lay.coast
		var side_pts := [
			func(tt: float) -> Vector2: return Vector2(rect.position.x + 0.5, rect.position.y + tt),
			func(tt: float) -> Vector2: return Vector2(rect.end.x - 0.5, rect.position.y + tt),
			func(tt: float) -> Vector2: return Vector2(rect.position.x + tt, rect.position.y + 0.5),
			func(tt: float) -> Vector2: return Vector2(rect.position.x + tt, rect.end.y - 0.5)]
		for e in 4:
			edges += 1
			if not bool(coast[e]):
				continue
			for k in 17:
				var bp: Vector2 = (side_pts[e] as Callable).call(0.5 + float(k) * 0.9375)
				if SeaIslandsS12.water_at(bp, seed_val):
					bad.append("%s coast edge %d has water at the shore" % [str(c), e])
					break
		for b in lay.bars:
			if not islands.any(func(isl: Dictionary) -> bool: return isl.c == b.a):
				bad.append("%s sandbar does not start on an island" % str(c))
			for k in 11:
				var bp: Vector2 = (b.a as Vector2).lerp(b.b, float(k) / 10.0)
				if SeaIslandsS12.water_at(bp, seed_val):
					bad.append("%s sandbar has a gap" % str(c))
					break
			if (b.b as Vector2) != (islands[1].c if islands.size() == 2 else Vector2.INF) and b.a != b.b:
				linked += 1
	t.check(bad.is_empty(), "S12B sea: islands, sandbars, beaches and all content checked on %d sea chunks" % sea_chunks.size(), str(bad.slice(0, 6)))
	t.check(water_frac_min >= 0.4, "S12B sea: every sea chunk is mostly open water (min %.0f%%)" % (water_frac_min * 100.0))
	t.check(two > 0 and two < sea_chunks.size(), "S12B sea: both 1-island and 2-island chunks occur (%d of %d with two)" % [two, sea_chunks.size()])
	t.check(linked > edges / 8, "S12B sea: sandbars link islands to chunk edges (multi-chunk chains: %d links over %d edges)" % [linked, edges])
	t.check(fauna_sea > 0, "S12B sea: a lone S3 animal may live on a big island, never a pack, never in the water (%d)" % fauna_sea)
	t.check(content > sea_chunks.size() * 3 and scattered > 0, "S12B sea: the islands carry nodes / props (%d) and S5 scatter (%d)" % [content, scattered])


func _test_sea_seams() -> void:
	# A sandbar link is decided once per edge: both chunks agree and end at the same edge midpoint.
	var bad := []
	var pairs := 0
	for c in sea_chunks:
		var lay := SeaIslandsS12.layout(c.x, c.y, seed_val)
		var rect: Rect2 = lay.rect
		var east := Vector2i(c.x + 1, c.y)
		if not SeaIslandsS12.is_sea_chunk(east.x, east.y, seed_val):
			continue
		pairs += 1
		var lay_e := SeaIslandsS12.layout(east.x, east.y, seed_val)
		var mid := Vector2(rect.end.x, rect.get_center().y)
		var here := (lay.bars as Array).any(func(b: Dictionary) -> bool: return (b.b as Vector2).is_equal_approx(mid))
		var there := (lay_e.bars as Array).any(func(b: Dictionary) -> bool: return (b.b as Vector2).is_equal_approx(mid))
		if here != there:
			bad.append("%s|%s link mismatch" % [str(c), str(east)])
		# away from a link the water is continuous across the edge (no dry / wet step)
		for k in 33:
			var z := rect.position.y + 0.25 + float(k) * 0.484
			if here and absf(z - mid.y) < 2.6:
				continue
			var w0 := fs.water_at(Vector3(rect.end.x - 0.05, 0.0, z))
			var w1 := fs.water_at(Vector3(rect.end.x + 0.05, 0.0, z))
			if w0 != w1:
				bad.append("%s|%s water step at z %.2f" % [str(c), str(east), z])
				break
	t.check(pairs > 5 and bad.is_empty(), "S12B sea: neighbouring sea chunks join without water cracks (%d pairs)" % pairs, str(bad.slice(0, 5)))
	# Across the world seam (chunk +64 -> -64) the layout uses the wrapped neighbour.
	var seam_bad := []
	var seam_pairs := 0
	for cz in range(-64, 65):
		if not (SeaIslandsS12.is_sea_chunk(64, cz, seed_val) and SeaIslandsS12.is_sea_chunk(-64, cz, seed_val)):
			continue
		seam_pairs += 1
		var la := SeaIslandsS12.layout(64, cz, seed_val)
		var lb := SeaIslandsS12.layout(-64, cz, seed_val)
		if bool(la.coast[1]) or bool(lb.coast[0]):
			seam_bad.append("cz %d: a coast at the seam between two sea chunks" % cz)
		var ra: Rect2 = la.rect
		var rb: Rect2 = lb.rect
		var mid_a := Vector2(ra.end.x, ra.get_center().y)
		var mid_b := Vector2(rb.position.x, rb.get_center().y)
		var ha := (la.bars as Array).any(func(b: Dictionary) -> bool: return (b.b as Vector2).is_equal_approx(mid_a))
		var hb := (lb.bars as Array).any(func(b: Dictionary) -> bool: return (b.b as Vector2).is_equal_approx(mid_b))
		if ha != hb:
			seam_bad.append("cz %d: link mismatch" % cz)
		var w0 := SeaIslandsS12.water_at(Vector2(ra.end.x - 0.05, ra.position.y + 0.3), seed_val)
		var w1 := SeaIslandsS12.water_at(Vector2(rb.position.x + 0.05, rb.position.y + 0.3), seed_val)
		if w0 != w1:
			seam_bad.append("cz %d: water step" % cz)
	t.check(seam_bad.is_empty(), "S12B sea: the world seam (chunk 64 | -64) joins sea chunks cleanly (%d sea pairs)" % seam_pairs, str(seam_bad.slice(0, 4)))
	t.check(is_equal_approx(BiomeMeshS12.SEA_Y, 0.04) and BiomeMeshS12.sea_plane().size == Vector2(FrontierState.CHUNK_SIZE, FrontierState.CHUNK_SIZE),
		"S12B sea: one sheet height and full-chunk sheets (no height cracks)")


# --- 3. craters --------------------------------------------------------------------------------------------------------

func _test_craters() -> void:
	var bad := []
	var total := 0
	var sizes := {}
	var shards := {}
	var with_feature := 0
	for c in crater_chunks:
		var spec := fs.generate_chunk_spec(c.x, c.y)
		var rect: Rect2 = spec.rect
		var craters: Array = spec.craters
		if bool(spec.is_partial) or bool(spec.has_road):
			if not craters.is_empty():
				bad.append("%s crater on a road / partial chunk" % str(c))
			continue
		if craters.size() < 1 or craters.size() > 2:
			bad.append("%s has %d craters" % [str(c), craters.size()])
		for cr in craters:
			total += 1
			var d := CratersS12.size_def(int(cr.size))
			sizes[String(d.id)] = int(sizes.get(String(d.id), 0)) + 1
			shards[String(cr.shard)] = true
			var inner := rect.grow(-float(d.outer))
			if not (inner.size.x > 0.0 and inner.size.y > 0.0 and inner.has_point(cr.c)):
				bad.append("%s crater %s leaves the chunk" % [str(c), cr.id])
			var o := float(d.outer)
			if FrontierState.overlaps_civ_clearing(Rect2(cr.c - Vector2(o, o), Vector2(o, o) * 2.0)):
				bad.append("%s crater in a clearing" % str(c))
		for grp in ["nodes", "harvest_nodes", "props"]:
			for it in spec[grp]:
				if CratersS12.on_rim(_v2(it.position), spec, 0.3):
					bad.append("%s %s on a crater rim" % [str(c), grp])
		for sc in DestructibleWorldS5.scatter(spec, seed_val):
			if CratersS12.in_crater(_v2(sc.position), spec):
				bad.append("%s scatter %s inside a crater" % [str(c), str(sc.kind)])
		var feat := FrontierFeatures.feature_for(spec, seed_val)
		if not feat.is_empty():
			with_feature += 1
			var fr: Rect2 = feat.rect
			for cr in craters:
				var near := Vector2(clampf(cr.c.x, fr.position.x, fr.end.x), clampf(cr.c.y, fr.position.y, fr.end.y))
				if near.distance_to(cr.c) < CratersS12.outer_r(cr):
					bad.append("%s 4T feature over a crater" % str(c))
	t.check(total >= crater_chunks.size() / 2 and bad.is_empty(), "S12B craters: %d craters in %d Crater Plains chunks, inside their chunks, off clearings, content off the rims" % [total, crater_chunks.size()], str(bad.slice(0, 6)))
	t.check(sizes.size() == 3, "S12B craters: small, medium and large craters all occur", str(sizes))
	t.check(shards.has("crystal") and shards.has("basalt") and shards.has(""), "S12B craters: central crystal / basalt shards are occasional", str(shards.keys()))
	for i in 3:
		t.check(CratersS12.max_slope_deg(i) < CratersS12.MAX_SLOPE_DEG, "S12B craters: %s rim slopes are walkable (%.1f deg)" % [String(CratersS12.size_def(i).id), CratersS12.max_slope_deg(i)])
	# Starter-block plains (3..4, -1 / +1) carry craters; the road chunks (3,0) / (4,0) never do.
	t.check(not (fs.generate_chunk_spec(3, -1).craters as Array).is_empty() and (fs.generate_chunk_spec(3, 0).craters as Array).is_empty()
		and (fs.generate_chunk_spec(4, 0).craters as Array).is_empty(), "S12B craters: the first plains east of the valley have craters, the road none")
	# Size-guarded rectangles: a chunk too small for any crater plans none (no negative Rect2).
	t.check(CratersS12.plan(3, -1, seed_val, Rect2(0.0, 0.0, 3.0, 3.0), false, false, []).is_empty(), "S12B craters: an over-shrunk rect plans nothing (size-guarded)")
	var site := JournalS10.waystone_site(fs)
	if not site.is_empty():
		var ws := fs.generate_chunk_spec(int(site.cx), int(site.cz))
		t.check(not CratersS12.in_crater(_v2(site.pos), ws) and not fs.water_at(site.pos), "S12B: the Antipodal Waystone stands on dry ground, off any crater")


# --- 4. shared meshes -------------------------------------------------------------------------------------------------

func _test_shared_meshes() -> void:
	var meshes: Array[Mesh] = []
	for v in SeaIslandsS12.VARIANTS:
		meshes.append(BiomeMeshS12.island_mesh(v))
	for v in 3:
		meshes.append(BiomeMeshS12.crag_mesh(v))
		meshes.append(BiomeMeshS12.crater_mesh(v))
	meshes.append_array([BiomeMeshS12.bar_mesh(), BiomeMeshS12.pad_mesh(), BiomeMeshS12.beach_mesh(), BiomeMeshS12.corner_mesh(),
		BiomeMeshS12.shard_mesh("crystal"), BiomeMeshS12.shard_mesh("basalt")])
	BiomeMeshS12.crater_shape(1)
	var before := BiomeMeshS12.builds
	var same := BiomeMeshS12.island_mesh(0) == meshes[0] and BiomeMeshS12.crater_mesh(2) == BiomeMeshS12.crater_mesh(2) \
		and BiomeMeshS12.shard_mesh("crystal") == BiomeMeshS12.shard_mesh("crystal") and BiomeMeshS12.crater_shape(1) == BiomeMeshS12.crater_shape(1)
	t.check(same and BiomeMeshS12.builds == before, "S12B meshes: built once per variant and shared (cache hit, %d builds)" % before)
	var mats_ok := true
	var tall := []
	for m in meshes:
		for si in m.get_surface_count():
			var mat := m.surface_get_material(si)
			mats_ok = mats_ok and (mat == WorldMeshBuilderS5.body_material() or mat == WorldMeshBuilderS5.glow_material())
		if m.get_aabb().size.y >= OcclusionFadeController.MIN_OCCLUDER_HEIGHT:
			tall.append("%.2f" % m.get_aabb().size.y)
	t.check(mats_ok, "S12B meshes: islands / crags / bars / beaches / craters / shards use the two shared S5 materials")
	t.check(tall.is_empty(), "S12B meshes: every piece stays under the occluder height (never an occlusion rescan)", str(tall))
	t.check(BiomeMeshS12.sea_material() == BiomeMeshS12.sea_material() and BiomeMeshS12.sea_material().shader != null,
		"S12B meshes: one shared sea material (48 m periodic pattern, no per-image copy)")
	var shp := BiomeMeshS12.crater_shape(2)
	var steep := 0.0
	var faces := shp.get_faces()
	for i in range(0, faces.size(), 3):
		var nrm := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		if nrm.length() < 1e-6:
			continue
		steep = maxf(steep, rad_to_deg(acos(absf(nrm.normalized().y))))
	t.check(shp.backface_collision and steep < 35.0, "S12B meshes: the large crater collider is double sided and walkable (steepest %.1f deg)" % steep)


# --- 5. scene ----------------------------------------------------------------------------------------------------------

func _go(pos: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(pos)
	await t.physics_frames(2)
	player.reset_to(pos)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


func _s12_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for ch in root.get_children():
		var nm := String(ch.name)
		if nm == "SeaS12" or nm.begins_with("CraterS12_"):
			out.append(ch)
			out.append_array(ch.find_children("*", "", true, false))
	return out


func _test_scene_sea() -> void:
	# the nearest sea chunk with one big island
	var pick := Vector2i(9999, 0)
	for c in sea_chunks:
		if absi(c.x) + absi(c.y) < absi(pick.x) + absi(pick.y):
			pick = c
	var lay := SeaIslandsS12.layout(pick.x, pick.y, seed_val)
	var isl: Dictionary = lay.islands[0]
	var ic: Vector2 = isl.c
	var occ := scene.occlusion_ctl
	occ.refresh_candidates()
	await _go(Vector3(ic.x, 0.0, ic.y))
	var k := FrontierState.chunk_key(pick.x, pick.y)
	var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
	t.check(not rec.is_empty(), "S12B scene: sea chunk %s is resident" % k)
	if rec.is_empty():
		return
	var root: Node3D = rec.root
	var sea := root.get_node_or_null("SeaS12")
	t.check(sea != null and sea.get_node_or_null("WaterSea") != null and sea.get_node_or_null("TopIsland_0") != null,
		"S12B scene: the chunk shows the sea sheet and its islands")
	t.check(root.get_node_or_null("CurvedPond") == null and root.get_node_or_null("PondGlow") == null, "S12B scene: no pond and no pond light in a sea chunk")
	var lights := 0
	var scripted := 0
	var processing := 0
	var shared := true
	var unskipped := 0
	for rk in scene.frontier_ctl.resident:
		var rr: Dictionary = scene.frontier_ctl.resident[rk]
		for n in _s12_nodes(rr.root):
			if n is Light3D:
				lights += 1
			if n.get_script() != null:
				scripted += 1
			if n.is_processing() or n.is_physics_processing():
				processing += 1
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if not occ._skip_mesh(mi):
					unskipped += 1
				if String(mi.name) == "WaterSea" and mi.material_override != BiomeMeshS12.sea_material():
					shared = false
	t.check(lights == 0 and scripted == 0 and processing == 0, "S12B scene: S12B nodes add no light, no script, no _process (%d / %d / %d)" % [lights, scripted, processing])
	t.check(unskipped == 0 and shared, "S12B scene: every S12B mesh is skipped by the occlusion scan and the sea shares one material (%d)" % unskipped)
	occ.refresh_candidates()
	var probe := Node3D.new()
	root.add_child(probe)
	BiomeMeshS12.build_sea(probe, lay)
	t.check(not occ._dirty, "S12B scene: building a sea chunk schedules no occlusion rescan")
	probe.queue_free()
	await t.physics_frames(2)
	t.check(player.traverse == "walk" and not fs.water_at(player.global_position), "S12B scene: the explorer walks on the island")
	# swim in the open sea next to the island
	var wet := Vector3.INF
	for a in 16:
		var ang := TAU * float(a) / 16.0
		var q := ic + Vector2(cos(ang), sin(ang)) * (float(isl.r) * SeaIslandsS12.island_edge(ang, int(isl.v)) + 1.4)
		if SeaIslandsS12.water_at(q, seed_val) and (lay.rect as Rect2).grow(-0.5).has_point(q):
			wet = Vector3(q.x, 0.0, q.y)
			break
	t.check(wet != Vector3.INF, "S12B scene: open water beside the island")
	if wet != Vector3.INF:
		player.reset_to(wet)
		await t.physics_frames(4)
		t.check(player.traverse == "swim", "S12B scene: the explorer swims in the Shallow Sea (%s)" % player.traverse)
		# swim back to the island: never soft-locked
		var dir := (Vector3(ic.x, 0.0, ic.y) - wet).normalized()
		player.sim_move = Vector2(dir.x, dir.z)
		var back := false
		for i in 240:
			await t.physics_frame
			if player.traverse == "walk":
				back = true
				break
		player.sim_move = Vector2.ZERO
		t.check(back, "S12B scene: swimming back reaches dry land")
	for b in lay.bars:
		var mid := (b.a as Vector2).lerp(b.b, 0.75)
		player.reset_to(Vector3(mid.x, 0.0, mid.y))
		await t.physics_frames(4)
		t.check(player.traverse == "walk", "S12B scene: a sandbar is wadeable (walk, not swim)")
		break
	player.reset_to(Vector3(ic.x, 0.0, ic.y))
	await t.physics_frames(4)


func _test_scene_crater() -> void:
	var pick := Vector2i(3, -1)
	var spec := fs.generate_chunk_spec(pick.x, pick.y)
	var craters: Array = spec.craters
	t.check(not craters.is_empty(), "S12B scene: chunk (3,-1) has a crater")
	if craters.is_empty():
		return
	var cr: Dictionary = craters[0]
	var d := CratersS12.size_def(int(cr.size))
	var cc: Vector2 = cr.c
	# start outside the foot on the side with room, walk across the rim to the middle
	var start := Vector2.INF
	for a in 8:
		var ang := TAU * float(a) / 8.0
		var q := cc + Vector2(cos(ang), sin(ang)) * (float(d.outer) + 0.8)
		if (spec.rect as Rect2).grow(-0.4).has_point(q) and not CratersS12.in_crater(q, spec) and not _blocked(q, spec):
			start = q
			break
	await _go(Vector3(cc.x, 0.0, cc.y) + Vector3(float(d.outer) + 0.8, 0.0, 0.0) if start == Vector2.INF else Vector3(start.x, 0.0, start.y))
	var k := FrontierState.chunk_key(pick.x, pick.y)
	var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
	var body: Node = (rec.root as Node3D).get_node_or_null("CraterS12_%s" % String(cr.id)) if not rec.is_empty() else null
	t.check(body is StaticBody3D and (body as StaticBody3D).collision_layer == 1 and body.get_node_or_null("Rim") != null,
		"S12B scene: the crater is a Layer-1 body with its shared rim collider")
	if start == Vector2.INF:
		return
	var dir := (cc - start).normalized()
	player.sim_move = dir
	var max_y := 0.0
	var reached := false
	for i in 300:
		await t.physics_frame
		max_y = maxf(max_y, player.global_position.y)
		if Vector2(player.global_position.x, player.global_position.z).distance_to(cc) < float(d.floor) * 0.7:
			reached = true
			break
	player.sim_move = Vector2.ZERO
	t.check(reached and max_y > float(d.rim_h) * 0.5, "S12B scene: the explorer walks over the rim (peak y %.2f) down onto the crater floor" % max_y)


func _blocked(q: Vector2, spec: Dictionary) -> bool:
	for grp in ["nodes", "harvest_nodes", "props"]:
		for it in spec[grp]:
			if q.distance_to(_v2(it.position)) < 1.6:
				return true
	return false


func _test_build_mode() -> void:
	var op: OutpostState = scene.state.outpost
	var sea := sea_chunks[0]
	var lay := SeaIslandsS12.layout(sea.x, sea.y, seed_val)
	var wet := Vector3.INF
	var rect: Rect2 = lay.rect
	for i in 16:
		for j in 16:
			var q := rect.position + Vector2(0.5 + float(i), 0.5 + float(j))
			var ok := true
			for dx in [-1.2, 0.0, 1.2]:
				for dz in [-1.2, 0.0, 1.2]:
					ok = ok and SeaIslandsS12.water_at(q + Vector2(dx, dz), seed_val)
			if ok:
				wet = Vector3(q.x, 0.0, q.y)
				break
		if wet != Vector3.INF:
			break
	if wet != Vector3.INF:
		var v := op.validate_placement("field_storage", wet, 0.0)
		t.check(not bool(v.ok) and String(v.reason).to_lower().contains("water"), "S12B build: the Shallow Sea refuses a structure (%s)" % String(v.reason))
	var spec := fs.generate_chunk_spec(3, -1)
	if not (spec.craters as Array).is_empty():
		var cr: Dictionary = spec.craters[0]
		var d := CratersS12.size_def(int(cr.size))
		var rim := Vector3(cr.c.x + float(d.crest), 0.0, cr.c.y)
		var v2 := op.validate_placement("field_storage", rim, 0.0)
		t.check(not bool(v2.ok) and String(v2.reason).contains("crater"), "S12B build: a crater rim refuses a structure (%s)" % String(v2.reason))


func _test_starter_road() -> void:
	var wet := []
	for cx in range(0, 13):
		var r := FrontierState.chunk_rect(cx, 0)
		for k in 16:
			var p := Vector3(r.position.x + 0.5 + float(k), 0.0, 5.0)
			if scene.state.frontier.water_at(p):
				wet.append(p)
	t.check(wet.is_empty(), "S12B: the main road east of the gate stays dry ground", str(wet.slice(0, 3)))
	await _go(Vector3(58.0, 0.0, 5.0))
	t.check(player.traverse == "walk" and scene.frontier_ctl.resident.has("1,0") and (scene.frontier_ctl.resident["1,0"].root as Node3D).get_node_or_null("SeaS12") == null,
		"S12B: the starter wetland chunk (1,0) keeps its pond and the road is walkable")
