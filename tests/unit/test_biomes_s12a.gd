extends RefCounted
## Sprint 12A macro biomes (BiomeMapS12 + the Crater Plains rules), no scene:
##   1. four biomes, large contiguous regions (neighbour agreement, mean region size), Crater Plains ~30-35 % of the planet;
##   2. exactly periodic across the WorldWrap X / Z seams (field and chunk biomes);
##   3. protected starter chunks (0,0) / (1,0) / (2,0), the starter valley unchanged, Crater Plains just east of it;
##   4. Crater Plains chunks: no trees / bushes / cave hills in the S5 scatter, 1..2 rocks, no S3 fauna, no ambient wildlife, no
##      megafauna home, only registered items in nodes / harvest nodes;
##   5. saves: a SaveV3 written today and the legacy fixtures load cleanly; names / colours for the map, minimap and HUD.

var t


func run(runner) -> void:
	t = runner
	_test_regions()
	_test_seams()
	_test_starter()
	_test_crater_rules()
	_test_saves_and_labels()


func _test_regions() -> void:
	for sd in [FrontierState.DEFAULT_SEED, 7, 123456]:
		var cnt := {}
		var same := 0
		var pairs := 0
		var grid := {}
		for cz in range(WorldWrap.MIN_CHUNK, WorldWrap.MAX_CHUNK + 1):
			for cx in range(WorldWrap.MIN_CHUNK, WorldWrap.MAX_CHUNK + 1):
				var b := BiomeMapS12.chunk_biome(cx, cz, sd)
				grid[Vector2i(cx, cz)] = b
				cnt[b] = int(cnt.get(b, 0)) + 1
		for k: Vector2i in grid:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n := WorldWrap.wrap_chunk(k.x + d.x, k.y + d.y)
				pairs += 1
				same += 1 if grid[n] == grid[k] else 0
		var total := float(grid.size())
		var share := float(cnt.get(BiomeMapS12.CRATER, 0)) / total
		t.check(cnt.size() == 4, "S12A biomes: all four biomes appear (seed %d)" % sd, str(cnt))
		t.check(share >= 0.27 and share <= 0.40, "S12A biomes: Crater Plains cover ~1/3 of the planet (seed %d: %.1f%%)" % [sd, share * 100.0])
		for id: String in BiomeMapS12.IDS:
			t.check(float(cnt.get(id, 0)) / total >= 0.12, "S12A biomes: %s covers a real share (seed %d)" % [id, sd])
		var coh := float(same) / float(pairs)
		t.check(coh > 0.8, "S12A biomes: macro-coherent (%.0f%% of neighbouring chunks agree; a 1-chunk speckle would be ~30%%)" % (coh * 100.0))
		# mean connected region size (flood fill on the torus)
		var seen := {}
		var regions := 0
		var biggest := 0
		for k: Vector2i in grid:
			if seen.has(k):
				continue
			regions += 1
			var size := 0
			var stack: Array[Vector2i] = [k]
			seen[k] = true
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				size += 1
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n2 := WorldWrap.wrap_chunk(c.x + d.x, c.y + d.y)
					if not seen.has(n2) and grid[n2] == grid[k]:
						seen[n2] = true
						stack.append(n2)
			biggest = maxi(biggest, size)
		var mean := total / float(regions)
		t.check(mean >= 36.0 and biggest >= 200, "S12A biomes: regions are large (mean %.0f chunks ~ %.0f m across, biggest %d chunks)" % [mean, sqrt(mean) * 16.0, biggest])


func _test_seams() -> void:
	var sd := FrontierState.DEFAULT_SEED
	var bad := 0
	for i in 200:
		var z := WorldWrap.MIN_Z + float(i) * (WorldWrap.HEIGHT / 200.0)
		var x := WorldWrap.MIN_X + float(i) * (WorldWrap.WIDTH / 200.0)
		# the field itself is periodic: a point and its image one period away agree
		if BiomeMapS12.macro_biome_at(WorldWrap.MIN_X + 0.3, z, sd) != BiomeMapS12.macro_biome_at(WorldWrap.MAX_X + 0.3, z, sd):
			bad += 1
		if BiomeMapS12.macro_biome_at(x, WorldWrap.MIN_Z + 0.3, sd) != BiomeMapS12.macro_biome_at(x, WorldWrap.MAX_Z + 0.3, sd):
			bad += 1
	t.check(bad == 0, "S12A seams: the macro field is exactly periodic over X and Z (%d mismatches)" % bad)
	# no hard seam: across the X / Z seam, neighbouring chunks agree as often as anywhere else
	var agree := 0
	var n := 0
	for c in range(WorldWrap.MIN_CHUNK, WorldWrap.MAX_CHUNK + 1):
		n += 2
		agree += 1 if BiomeMapS12.chunk_biome(WorldWrap.MAX_CHUNK, c, sd) == BiomeMapS12.chunk_biome(WorldWrap.MIN_CHUNK, c, sd) else 0
		agree += 1 if BiomeMapS12.chunk_biome(c, WorldWrap.MAX_CHUNK, sd) == BiomeMapS12.chunk_biome(c, WorldWrap.MIN_CHUNK, sd) else 0
	t.check(float(agree) / float(n) > 0.75, "S12A seams: chunks facing each other across the seam share their region (%d / %d)" % [agree, n])
	t.check(BiomeMapS12.chunk_biome(WorldWrap.MAX_CHUNK + 1, 5, sd) == BiomeMapS12.chunk_biome(WorldWrap.MIN_CHUNK, 5, sd)
		and BiomeMapS12.chunk_biome(3, WorldWrap.MIN_CHUNK - 1, sd) == BiomeMapS12.chunk_biome(3, WorldWrap.MAX_CHUNK, sd),
		"S12A seams: chunk indices past the seam wrap to the same biome")
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var r := FrontierState.chunk_rect(WorldWrap.MAX_CHUNK, 9).get_center()
	t.check(fs.biome_at(r.x, r.y) == fs.biome_at(r.x - WorldWrap.WIDTH, r.y), "S12A seams: FrontierState.biome_at agrees with its image one period west")


func _test_starter() -> void:
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	t.check(String(fs.generate_chunk_spec(0, 0).biome) == "giant_root_forest" and String(fs.generate_chunk_spec(1, 0).biome) == "biolum_wetlands"
		and String(fs.generate_chunk_spec(2, 0).biome) == "crystal_highlands", "S12A starter: (0,0) Glow Forest, (1,0) Shallow Sea, (2,0) Crystal Highlands")
	var same := true
	for cx in range(BiomeMapS12.LEGACY_CX.x, BiomeMapS12.LEGACY_CX.y + 1):
		for cz in range(BiomeMapS12.LEGACY_CZ.x, BiomeMapS12.LEGACY_CZ.y + 1):
			if cz == 0 and cx >= 0 and cx <= 2:
				continue
			var mid := FrontierState.chunk_rect(cx, cz).get_center()
			same = same and fs.biome_at(mid.x, mid.y) == fs.legacy_biome_at(mid.x, mid.y)
	t.check(same, "S12A starter: the protected starter valley (cx -1..2, cz -2..2) keeps its pre-Sprint 12 biomes (4I / 4T / 4U / Web QA routes)")
	t.check(String(fs.generate_chunk_spec(1, 1).biome) == fs.legacy_biome_at(60.0, 21.0), "S12A starter: the 4T moss-clearing chunk (1,1) is unchanged")
	var crater_near := 0
	for cx in range(3, 5):
		for cz in range(-1, 2):
			crater_near += 1 if String(fs.generate_chunk_spec(cx, cz).biome) == BiomeMapS12.CRATER else 0
	t.check(crater_near == 6, "S12A starter: Crater Plains begin right east of the highlands chunk (cx 3..4, cz -1..1)")
	var spec3 := fs.generate_chunk_spec(3, 0)
	t.check(bool(spec3.has_road), "S12A starter: the Frontier road runs on into the Crater Plains")
	var road_ok := true
	for nd in spec3.nodes + spec3.harvest_nodes:
		var z := (nd.position as Vector3).z
		road_ok = road_ok and not (z > 2.8 and z < 7.2)
	t.check(road_ok, "S12A starter: nothing is placed on the road band (z 2.8..7.2) in the plains")


func _crater_chunks(fs: FrontierState, want: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cx in range(3, 40):
		for cz in range(-20, 21):
			if out.size() >= want:
				return out
			if FrontierState.has_frontier_floor(cx, cz) and not FrontierState.is_reserved(cx, cz) and fs.biome_at(FrontierState.chunk_rect(cx, cz).get_center().x, FrontierState.chunk_rect(cx, cz).get_center().y) == BiomeMapS12.CRATER:
				out.append(Vector2i(cx, cz))
	return out


func _test_crater_rules() -> void:
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var db := ContentDB.load_default()
	var sd := SurvivalS3Data.load_default()
	var chunks := _crater_chunks(fs, 60)
	t.check(chunks.size() == 60, "S12A crater: found 60 Crater Plains chunks to audit")
	var trees := 0
	var bushes := 0
	var caves := 0
	var max_rocks := 0
	var fauna := 0
	var wild := 0
	var bad_items := PackedStringArray()
	var props_max := 0
	for c in chunks:
		var spec := fs.generate_chunk_spec(c.x, c.y)
		var rocks := 0
		for sc in DestructibleWorldS5.scatter(spec, fs.world_seed):
			var k := String(sc.kind)
			match DestructibleWorldS5.prop_class(k):
				"tree":
					trees += 1
				"bush":
					bushes += 1
				"rock":
					rocks += 1
			if k == "cave_hill":
				caves += 1
		max_rocks = maxi(max_rocks, rocks)
		fauna += FaunaS3.plan_chunk(spec, fs.world_seed, sd).size()
		wild += (spec.wildlife as Array).size()
		var rock_props := 0
		for pr in spec.props:
			if String(pr.kind) != "trail_lamp":
				rock_props += 1
		props_max = maxi(props_max, rock_props)
		for nd in (spec.nodes as Array) + (spec.harvest_nodes as Array):
			if not db.has_item(String(nd.item_id)):
				bad_items.append(String(nd.item_id))
		if (spec.water_rect as Rect2).size.x > 0.0:
			bad_items.append("pond@%d,%d" % [c.x, c.y])
	t.check(trees == 0 and bushes == 0 and caves == 0, "S12A crater: no trees, bushes or cave hills in the scatter (%d / %d / %d)" % [trees, bushes, caves])
	t.check(max_rocks >= 1 and max_rocks <= 2, "S12A crater: 1..2 rocks per chunk at most (%d)" % max_rocks)
	t.check(props_max <= 2, "S12A crater: 1..2 legacy props per chunk besides road lamps (%d)" % props_max)
	t.check(fauna == 0 and wild == 0, "S12A crater: no S3 fauna and no ambient wildlife (%d / %d)" % [fauna, wild])
	t.check(bad_items.is_empty(), "S12A crater: nodes use registered items only, no ponds", ", ".join(bad_items))
	var items := {}
	for c in chunks:
		var spec2 := fs.generate_chunk_spec(c.x, c.y)
		for nd in (spec2.nodes as Array) + (spec2.harvest_nodes as Array):
			items[String(nd.item_id)] = true
	t.check(items.has("ore_cyan") and items.has("basalt_core") and items.has("crystal_fragment") and items.size() == 3,
		"S12A crater: sparse cyan ore, basalt and crystal nodes only", str(items.keys()))
	for sid in MegafaunaS7.ids():
		t.check(MegafaunaS7.home_biome(sid) != BiomeMapS12.CRATER, "S12A crater: %s has no home in the Crater Plains" % sid)
	var mega := 0
	for c in chunks:
		for sid in MegafaunaS7.ids():
			mega += 0 if MegafaunaS7.territory(fs, sid, c.x, c.y).is_empty() else 1
	t.check(mega == 0, "S12A crater: no megafauna territory in a Crater Plains chunk")
	var feats := 0
	var plateau := 0
	for c in chunks:
		var f := FrontierFeatures.feature_for(fs.generate_chunk_spec(c.x, c.y), fs.world_seed)
		if not f.is_empty():
			feats += 1
			plateau += 1 if String(f.variant) == "elevated_plateau" else 0
	t.check(feats <= chunks.size() / 2 and plateau == 0, "S12A crater: few 4T features (%d of %d chunks), none with a tree (no plateau)" % [feats, chunks.size()])
	t.check(FrontierFeatures.BIOME_VARIANTS.has(BiomeMapS12.CRATER) and MusicDirector4V.ambience_for({"biome": BiomeMapS12.CRATER}) != "",
		"S12A crater: 4T features and the ambience know the new biome")


func _test_saves_and_labels() -> void:
	for id: String in BiomeMapS12.IDS:
		t.check(BiomeMapS12.display_name(id) != "" and BiomeMapS12.color_of(id).a > 0.0, "S12A labels: %s has a name and a colour" % id)
	t.check(BiomeMapS12.display_name("crater_plains") == "Crater Plains" and BiomeMapS12.display_name("giant_root_forest") == "Glow Forest"
		and BiomeMapS12.display_name("biolum_wetlands") == "Shallow Sea & Islands" and BiomeMapS12.display_name("crystal_highlands") == "Crystal Highlands",
		"S12A labels: display names (internal ids kept)")
	var cols := {}
	for id: String in BiomeMapS12.IDS:
		cols[BiomeMapS12.color_of(id).to_html()] = true
	t.check(cols.size() == 4, "S12A labels: four distinct map colours")
	var path := "user://test_saves/s12a_save.json"
	var svc := SaveService.new(path)
	svc.delete_save()
	var gs := GameState1B.new(ContentDB.load_default())
	gs.frontier.ensure_seed()
	gs.frontier.mark_discovered(4, 0)
	t.check(svc.save(gs, false, false), "S12A saves: a SaveV3 is written")
	var gs2 := GameState1B.new(ContentDB.load_default())
	t.check(svc.load_into(gs2) == SaveService.Status.OK and gs2.frontier.discovered.has("4,0"), "S12A saves: it loads back (no new block, nothing refused)")
	for fx in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json"]:
		svc.delete_save()
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string(fx))
		f.close()
		var gl := GameState1B.new(ContentDB.load_default())
		t.check(svc.load_into(gl) == SaveService.Status.OK, "S12A saves: legacy fixture %s loads with 0 errors" % fx.get_file())
	svc.delete_save()
