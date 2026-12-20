extends "res://tests/integration/test_forest_landing.gd"
## Sprint 8 Integration Suite: Megafauna Symbiosis & Living L-1.
##   1. SymbiosisS8 pure logic: canopy harvest + integer-ms regrowth, bait placement / cap / spoiling / wrapped search, monolith
##      breach, tremor + shard rate limits and per-shaft cap; SaveV3 "symbiosis_s8" round trip, strict validation, legacy saves.
##   2. Monolith placement: deterministic, Crystal Highlands only, never on the trail band, partial chunks, the landing core, the
##      Frontier Gate, Beacon A / B, settlement doorsteps or cave entrances; over-shrunk rects never touch Rect2.has_point.
##   3. MegafaunaBrainS7: Behemoth lure roar -> charge -> eats the bait, across the WorldWrap seam; a monolith on the path stops the
##      charge (monolith_hit); the explorer in reach still wins over bait; the Titan is never lured.
##   4. Scene: Shift+R bait (marker without occlusion rescans), a lured Behemoth shatters a Sealed Basalt Monolith (drops, hidden
##      shaft to L-1, SaveV3), E hint on an intact monolith, L-1 tremors (rumble, Screen Shake setting, bounded shard drops on valid
##      L-1 floor), Canopy Titan climb frame (pillar climb + mantle), canopy harvest with ground [E] non-interference, seam-safe ride.

const S8_SAVE := "user://test_saves/sprint8_symbiosis.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_test_canopy_logic()
	_test_bait_logic()
	_test_breach_and_tremor_logic()
	_test_save_block()
	_test_monolith_placement()
	_test_brain_lure()
	await _boot()
	scene.autosave = false
	scene.save_path = S8_SAVE
	scene.saver = SaveService.new(S8_SAVE)
	scene.saver.delete_save()
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	scene.state.set_location("planet")
	await _test_scene_bait()
	await _test_scene_monolith_and_l1()
	await _test_scene_titan()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S8_SAVE).delete_save()


func _db() -> ContentDB:
	return ContentDB.load_default()


func _inv(slots := 12) -> Inventory:
	return Inventory.new(_db(), slots)


# --- 1. pure logic ----------------------------------------------------------------------------------------------------------

func _test_canopy_logic() -> void:
	var s := SymbiosisS8.new()
	t.check(s.is_default(), "S8 logic: a fresh state is default (no save block written)")
	for e in SymbiosisS8.CANOPY_ITEMS + SymbiosisS8.BREACH_ITEMS + SymbiosisS8.SHARD_ITEMS:
		t.check(_db().has_item(String(e[0])), "S8 logic: reward item %s is a known item" % String(e[0]))
	for iid in SymbiosisS8.BAIT_ITEMS:
		t.check(_db().has_item(String(iid)), "S8 logic: bait meal %s is a known (cooked) item" % String(iid))
	var bag := _inv()
	var locker := _inv(40)
	var k := SymbiosisS8.canopy_key("loot_mf7_canopy_titan_3_2", 0)
	var r := s.harvest_canopy(k, bag, locker)
	t.check(bool(r.ok) and bag.count("lumina_sap") == 2 and bag.count("spore_dust") == 2 and bag.count("bio_filament") == 1,
		"S8 canopy: E pays 2 Lumina Sap, 2 Spore Dust, 1 Bio Filament into the bag")
	t.check(not s.canopy_ready(k) and s.canopy_left_ms(k) == SymbiosisS8.CANOPY_REGROW_MS and not bool(s.harvest_canopy(k, bag, locker).ok),
		"S8 canopy: the cluster regrows for %d ms (a second E pays nothing)" % SymbiosisS8.CANOPY_REGROW_MS)
	s.tick_ms(SymbiosisS8.CANOPY_REGROW_MS - 1)
	t.check(not s.canopy_ready(k) and s.canopy_left_ms(k) == 1, "S8 canopy: integer-ms regrowth (1 ms left)")
	s.tick_ms(1)
	t.check(s.canopy_ready(k), "S8 canopy: ripe again exactly at the regrowth time")
	var full := _inv(1)
	full.add("basalt_core", 999)
	var r2 := s.harvest_canopy(SymbiosisS8.canopy_key("x", 1), full, locker)
	t.check(bool(r2.ok) and (r2.to_locker as Array).size() == 3 and locker.count("lumina_sap") == 2, "S8 canopy: a full bag overflows to the ship locker (nothing lost)")


func _test_bait_logic() -> void:
	var s := SymbiosisS8.new()
	var bag := _inv()
	var r0 := s.place_bait(bag, Vector3(60, 0, -40))
	t.check(not bool(r0.ok) and s.baits.is_empty(), "S8 bait: refused without a cooked meal")
	bag.add("water_clean", 3)
	t.check(SymbiosisS8.bait_item_in(bag) == "", "S8 bait: drinks are not bait")
	bag.add("grilled_skewer", 2)
	bag.add("mossback_roast", 1)
	var r1 := s.place_bait(bag, Vector3(60, 0, -40))
	t.check(bool(r1.ok) and String(r1.item) == "mossback_roast" and bag.count("mossback_roast") == 0, "S8 bait: the first meal of the bait list is used up")
	var r2 := s.place_bait(bag, Vector3(64, 0, -40))
	var r3 := s.place_bait(bag, Vector3(68, 0, -40))
	t.check(bool(r2.ok) and not bool(r3.ok) and s.baits.size() == SymbiosisS8.MAX_BAITS and bag.count("grilled_skewer") == 1,
		"S8 bait: at most %d baits out (the third keeps its meal)" % SymbiosisS8.MAX_BAITS)
	s.tick_ms(SymbiosisS8.BAIT_MS - 1)
	t.check(s.baits.size() == 2 and int(s.baits[0].left_ms) == 1, "S8 bait: integer-ms spoil timer")
	s.tick_ms(1)
	t.check(s.baits.is_empty(), "S8 bait: spoiled baits disappear")
	# wrapped search across the east / west seam
	var s2 := SymbiosisS8.new()
	bag.add("hearty_broth", 1)
	s2.place_bait(bag, Vector3(WorldWrap.MIN_X + 4.0, 0, 100.0))
	var near := s2.nearest_bait(Vector3(WorldWrap.MAX_X - 6.0, 0, 100.0), 30.0)
	t.check(not near.is_empty(), "S8 bait: found 10 m away across the WorldWrap seam (wrapped distance)")
	t.check(s2.nearest_bait(Vector3(0, 0, 100.0), 30.0).is_empty(), "S8 bait: out of lure range is ignored")
	t.check(s2.consume_bait(int(near.id)) and s2.baits.is_empty(), "S8 bait: a lured giant eats it")


func _test_breach_and_tremor_logic() -> void:
	var s := SymbiosisS8.new()
	var bag := _inv()
	var key := SymbiosisS8.monolith_key(9, 5)
	var r := s.breach(key, bag, null)
	t.check(bool(r.ok) and s.is_breached(key) and bag.count("crystal_fragment") == 4 and bag.count("basalt_core") == 3 and bag.count("ore_violet") == 1,
		"S8 monolith: a breach pays 4 Crystal Fragment, 3 Basalt Core, 1 Violet Ore")
	t.check(not bool(s.breach(key, bag, null).ok) and bag.count("crystal_fragment") == 4, "S8 monolith: breaching twice pays nothing")
	var giants := [{"sid": "basalt_behemoth", "loot_id": "l", "pos": Vector3.ZERO, "dist": 5.0}]
	var shaft := "sh"
	t.check(not bool(s.tremor_check([], shaft).rumble), "S8 tremor: nothing overhead, no rumble")
	var a := s.tremor_check(giants, shaft)
	t.check(bool(a.rumble) and int(a.shards) == SymbiosisS8.SHARDS_PER_TREMOR, "S8 tremor: a giant overhead rumbles and shakes %d shards loose" % SymbiosisS8.SHARDS_PER_TREMOR)
	s.note_shards(shaft, int(a.shards))
	t.check(not bool(s.tremor_check(giants, shaft).rumble) and s.tremor_cd_ms == SymbiosisS8.TREMOR_CD_MS, "S8 tremor: rumble cooldown (integer ms)")
	s.tick_ms(SymbiosisS8.TREMOR_CD_MS)
	var b := s.tremor_check(giants, shaft)
	t.check(bool(b.rumble) and int(b.shards) == 0, "S8 tremor: shard drops are rate-limited (%d ms)" % SymbiosisS8.SHARD_CD_MS)
	var total := int(a.shards)
	for i in 10:
		s.tick_ms(SymbiosisS8.SHARD_CD_MS)
		var c := s.tremor_check(giants, shaft)
		s.note_shards(shaft, int(c.shards))
		total += int(c.shards)
	t.check(total == SymbiosisS8.MAX_SHARDS_PER_SHAFT and s.shards_left(shaft) == 0, "S8 tremor: at most %d shards per shaft (%d)" % [SymbiosisS8.MAX_SHARDS_PER_SHAFT, total])
	s.tick_ms(SymbiosisS8.SHARD_CD_MS)
	t.check(int(s.tremor_check(giants, "other_shaft").shards) > 0, "S8 tremor: another shaft has its own budget")
	# overhead giants: from a real Behemoth territory (wrapped, defeated giants skipped)
	var fs := FrontierState.new(_db())
	fs.ensure_seed()
	var terr := _find_territory(fs, "basalt_behemoth")
	t.check(not terr.is_empty(), "S8 tremor: found a Behemoth territory")
	if terr.is_empty():
		return
	var gp := SymbiosisS8.idle_pos(terr, 5000)
	var over := SymbiosisS8.overhead_giants(fs, gp + Vector3(6, 0, 0), 5000)
	t.check(over.size() >= 1 and String(over[0].sid) == "basalt_behemoth" and float(over[0].dist) < 7.0, "S8 tremor: the Behemoth walking right above the shaft is overhead")
	var over_seam := SymbiosisS8.overhead_giants(fs, gp + Vector3(6.0 + WorldWrap.WIDTH, 0, 0), 5000)
	t.check(over_seam.size() == over.size(), "S8 tremor: measured with wrapped distances (a lattice copy of the shaft is the same shaft)")
	t.check(SymbiosisS8.overhead_giants(fs, gp + Vector3(SymbiosisS8.TREMOR_RANGE_M + 40.0, 0, 0), 5000).filter(func(g): return String(g.sid) == "basalt_behemoth").is_empty(),
		"S8 tremor: a giant beyond %d m is not overhead" % int(SymbiosisS8.TREMOR_RANGE_M))
	var dead := SymbiosisS8.overhead_giants(fs, gp, 5000, func(l: String) -> bool: return l == String(terr.loot_id))
	t.check(dead.filter(func(g): return String(g.loot_id) == String(terr.loot_id)).is_empty(), "S8 tremor: a defeated giant does not tremble the ceiling")


func _find_territory(fs: FrontierState, sid: String) -> Dictionary:
	for r in range(0, 14):
		for cx in range(-r, r + 1):
			for cz in range(-r, r + 1):
				if maxi(absi(cx), absi(cz)) != r:
					continue
				var tr := MegafaunaS7.territory(fs, sid, cx, cz)
				if not tr.is_empty():
					return tr
	return {}


func _test_save_block() -> void:
	var s := SymbiosisS8.new()
	var bag := _inv()
	bag.add("grilled_skewer", 1)
	s.harvest_canopy(SymbiosisS8.canopy_key("loot_mf7_canopy_titan_1_2", 1), bag, null)
	s.breach(SymbiosisS8.monolith_key(-4, 3), bag, null)
	s.place_bait(bag, Vector3(120.5, 0, -33.25))
	s.tremor_check([{"sid": "basalt_behemoth", "loot_id": "l", "pos": Vector3.ZERO, "dist": 1.0}], "c1")
	s.note_shards("c1", 2)
	s.tick_ms(1234)
	var d := s.to_dict()
	var json: Variant = JSON.parse_string(JSON.stringify(d))
	t.check(SymbiosisS8.validate_dict(json) == "", "S8 save: the block survives JSON and validates (%s)" % SymbiosisS8.validate_dict(json))
	var s2 := SymbiosisS8.new()
	s2.load_dict(json)
	t.check(JSON.stringify(s2.to_dict()) == JSON.stringify(d), "S8 save: exact round trip (timers, breaches, baits, shard budget, stats)")
	t.check(s2.baits.size() == 1 and int(s2.baits[0].left_ms) == SymbiosisS8.BAIT_MS - 1234 and s2.is_breached("-4:3:m8"), "S8 save: integer-ms timers and breaches restored")
	var bad_cases := {
		"unknown field": func(x: Dictionary) -> void: x["extra"] = 1,
		"fractional canopy timer": func(x: Dictionary) -> void: x.canopy[x.canopy.keys()[0]] = 10.5,
		"bait item that is not a cooked meal": func(x: Dictionary) -> void: x.baits[0].item = "water_clean",
		"bait outside the world": func(x: Dictionary) -> void: x.baits[0].pos = [99999.0, 0.0],
		"bad monolith key": func(x: Dictionary) -> void: x.breached = ["nope"],
		"shard count over the cap": func(x: Dictionary) -> void: x.shards["c1"] = SymbiosisS8.MAX_SHARDS_PER_SHAFT + 1,
		"negative cooldown": func(x: Dictionary) -> void: x.shard_cd_ms = -1,
		"bait id above bait_seq": func(x: Dictionary) -> void: x.baits[0].id = 99,
		"fewer breaches than breached": func(x: Dictionary) -> void: x.stats.breaches = 0,
	}
	for label in bad_cases:
		var bad: Dictionary = JSON.parse_string(JSON.stringify(d))
		(bad_cases[label] as Callable).call(bad)
		t.check(SymbiosisS8.validate_dict(bad) != "", "S8 save: strict validation refuses %s" % label)
	# through SaveService / GameState: written only when not default, legacy saves load with empty defaults
	var path := "user://test_saves/s8_block.json"
	var svc := SaveService.new(path)
	svc.delete_save()
	var gs := GameState1B.new(_db())
	t.check(not svc.snapshot(gs).has("symbiosis_s8"), "S8 save: a fresh game writes no symbiosis_s8 block (legacy-identical save)")
	gs.symb8.breach("2:5:m8", gs.bag, gs.locker)
	gs.symb8.harvest_canopy("loot_mf7_canopy_titan_0_3#0", gs.bag, gs.locker)
	t.check(svc.snapshot(gs).has("symbiosis_s8") and svc.save(gs, false, false), "S8 save: the block is written once something happened")
	var gs2 := GameState1B.new(_db())
	t.check(svc.load_into(gs2) == SaveService.Status.OK and gs2.symb8.is_breached("2:5:m8") and not gs2.symb8.canopy_ready("loot_mf7_canopy_titan_0_3#0"),
		"S8 save: SaveV3 load restores breached monoliths and canopy timers")
	# a save written without the block (as every pre-Sprint 8 build did) loads with empty defaults
	var legacy_gs := GameState1B.new(_db())
	legacy_gs.symb8 = null
	svc.delete_save()
	var wrote := svc.save(legacy_gs, false, true)
	var raw: Dictionary = svc.read().get("data", {})
	var gs3 := GameState1B.new(_db())
	gs3.symb8.breach("1:1:m8", gs3.bag, gs3.locker)
	t.check(wrote and not raw.has("symbiosis_s8") and svc.load_into(gs3) == SaveService.Status.OK and gs3.symb8 != null and gs3.symb8.is_default(),
		"S8 save: an older save without the block loads with empty defaults")
	svc.delete_save()


func _test_monolith_placement() -> void:
	var fs := FrontierState.new(_db())
	fs.ensure_seed()
	var found: Array = []
	var bad := PackedStringArray()
	var protect := {"Beacon A": Vector2(6, 17), "Beacon B": Vector2(52, 5), "Frontier Gate": Vector2(36, 5), "landing": Vector2(0, 9),
		"cave entrance": Vector2(46, -0.5)}
	for sid in CivDB.load_default().settlements():
		var e: Array = CivDB.load_default().settlement(String(sid)).entrance
		protect["%s doorstep" % String(sid)] = Vector2(float(e[0]), float(e[1]))
	for cx in range(-10, 11):
		for cz in range(-10, 11):
			if not FrontierState.has_frontier_floor(cx, cz):
				continue
			var spec := fs.generate_chunk_spec(cx, cz)
			var m := SymbiosisS8.monolith_for(spec, fs.world_seed)
			var m2 := SymbiosisS8.monolith_for(spec, fs.world_seed)
			if JSON.stringify(m) != JSON.stringify(m2):
				bad.append("%d,%d not deterministic" % [cx, cz])
			if m.is_empty():
				continue
			found.append(m)
			var p: Vector3 = m.pos
			var p2 := Vector2(p.x, p.z)
			if String(spec.biome) != SymbiosisS8.MONOLITH_BIOME or bool(spec.is_partial) or bool(spec.has_road) or cz == 0:
				bad.append("%s in a forbidden chunk" % m.key)
			if not (spec.rect as Rect2).has_point(p2) or (p.z > 1.4 and p.z < 8.6):
				bad.append("%s outside its chunk / on the trail band" % m.key)
			for label in protect:
				if WorldWrap.wrapped_delta_xz(p2, protect[label]).length() < SymbiosisS8.MONOLITH_CORE_CLEAR_M:
					bad.append("%s within 20 m of %s" % [m.key, label])
			if FrontierState.in_civ_clearing(p):
				bad.append("%s in a clearing" % m.key)
			var wr: Rect2 = spec.water_rect
			if wr.size.x > 0.0 and FrontierState.pond_radial(p2, wr) <= 1.6:
				bad.append("%s in a pond" % m.key)
			for pr in spec.props:
				if p2.distance_to(Vector2((pr.position as Vector3).x, (pr.position as Vector3).z)) < SymbiosisS8.MONOLITH_CLEAR_R:
					bad.append("%s on a legacy prop" % m.key)
			# the chunk's scatter, with the monolith as a keep-out, never grows into it
			for sc in DestructibleWorldS5.scatter(spec, fs.world_seed, [SymbiosisS8.avoid_shape(m)]):
				if p2.distance_to(Vector2((sc.position as Vector3).x, (sc.position as Vector3).z)) < SymbiosisS8.MONOLITH_CLEAR_R:
					bad.append("%s overlapped by scatter %s" % [m.key, String(sc.kind)])
	t.check(found.size() >= 5, "S8 monolith: Sealed Basalt Monoliths exist in the Frontier (%d in 21x21 chunks)" % found.size())
	t.check(bad.is_empty(), "S8 monolith: never on the trail, gate, beacons, doorsteps, clearings, ponds, props or the core; scatter keeps clear", ", ".join(bad))
	# guarded Rect2: an over-shrunk chunk rect is refused without touching has_point on a negative size
	var tiny := {"cx": 9, "cz": 5, "biome": "crystal_highlands", "is_partial": false, "has_road": false, "rect": Rect2(180.0, 77.0, 4.0, 4.0)}
	t.check(SymbiosisS8.monolith_for(tiny, fs.world_seed).is_empty(), "S8 monolith: an over-shrunk rect is refused (Rect2.grow guard)")


func _test_brain_lure() -> void:
	var home := Vector3(500.0, 0, 300.0)
	var b := MegafaunaBrainS7.new("basalt_behemoth", home)
	t.check(b.can_be_lured() and not MegafaunaBrainS7.new("canopy_titan", home).can_be_lured(), "S8 brain: the Behemoth can be lured, the Titan cannot")
	var bait_pos := home + Vector3(14.0, 0, 0)
	b.bait = {"id": 7, "pos": bait_pos}
	var r := b.think(100, home, home + Vector3(200, 0, 0), true)
	var kinds: Array = (r.events as Array).map(func(e): return String(e.kind))
	t.check(b.state == MegafaunaBrainS7.S.LURED and kinds.has("telegraph") and String(r.events[0].attack) == "lure", "S8 brain: bait in range: a telegraphed lure roar")
	var pos := home
	var got := {}
	for i in 120:
		var rr := b.think(100, pos, home + Vector3(200, 0, 0), true)
		pos += rr.move
		for e in rr.events:
			if String(e.kind) in ["charge_start", "bait_reached"]:
				got[String(e.kind)] = e
		if got.has("bait_reached"):
			break
	t.check(got.has("charge_start") and got.has("bait_reached") and int(got.bait_reached.id) == 7, "S8 brain: it charges and eats the bait")
	t.check(WorldWrap.wrapped_distance_xz(pos, bait_pos) <= 1.5, "S8 brain: it ends at the bait (%.2f m)" % WorldWrap.wrapped_distance_xz(pos, bait_pos))
	# across the seam: home just west of the east edge, bait just past it on the west edge
	var h2 := Vector3(WorldWrap.MAX_X - 6.0, 0, 300.0)
	var b2 := MegafaunaBrainS7.new("basalt_behemoth", h2)
	b2.bait = {"id": 1, "pos": Vector3(WorldWrap.MIN_X + 6.0, 0, 300.0)}
	var p2 := h2
	var eaten := false
	var first_dx := 0.0
	for i in 120:
		var r2 := b2.think(100, p2, h2 + Vector3(-300, 0, 0), true)
		if first_dx == 0.0 and (r2.move as Vector3).x != 0.0:
			first_dx = (r2.move as Vector3).x
		p2 = WorldWrap.wrap_pos(p2 + r2.move)
		for e in r2.events:
			eaten = eaten or String(e.kind) == "bait_reached"
		if eaten:
			break
	t.check(eaten and first_dx > 0.0 and p2.x < WorldWrap.MIN_X + 10.0, "S8 brain: the lure charge crosses the WorldWrap seam the short way (ends x %.1f)" % p2.x)
	# a monolith on the charge path stops it
	var b3 := MegafaunaBrainS7.new("basalt_behemoth", home)
	b3.bait = {"id": 2, "pos": home + Vector3(20.0, 0, 0)}
	b3.obstacles = [{"key": "31:18:m8", "pos": home + Vector3(9.0, 0, 0.6)}]
	var p3 := home
	var hit := {}
	for i in 120:
		var r3 := b3.think(100, p3, home + Vector3(-300, 0, 0), true)
		p3 += r3.move
		for e in r3.events:
			if String(e.kind) == "monolith_hit":
				hit = e
		if not hit.is_empty():
			break
	t.check(String(hit.get("key", "")) == "31:18:m8" and b3.state == MegafaunaBrainS7.S.RECOVER and p3.distance_to(home + Vector3(9, 0, 0.6)) <= 2.7,
		"S8 brain: a Sealed Basalt Monolith on the path stops the charge (monolith_hit)")
	# the explorer within aggro still wins over the bait
	var b4 := MegafaunaBrainS7.new("basalt_behemoth", home)
	b4.bait = {"id": 3, "pos": home + Vector3(10.0, 0, 0)}
	b4.think(100, home, home + Vector3(-6.0, 0, 0), true)
	t.check(b4.state == MegafaunaBrainS7.S.CHASE, "S8 brain: an explorer within aggro range is chased first")
	# bait gone mid-roar: the lure ends cleanly
	var b5 := MegafaunaBrainS7.new("basalt_behemoth", home)
	b5.bait = {"id": 4, "pos": home + Vector3(10.0, 0, 0)}
	b5.think(100, home, home + Vector3(300, 0, 0), true)
	b5.bait = {}
	var r5 := b5.think(100, home, home + Vector3(300, 0, 0), true)
	t.check(b5.state == MegafaunaBrainS7.S.IDLE and (r5.events as Array).map(func(e): return String(e.kind)).has("lure_lost"), "S8 brain: a vanished bait ends the lure")


# --- 4. scene -------------------------------------------------------------------------------------------------------------

func _stand(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


func _test_scene_bait() -> void:
	var sc: SymbiosisControllerS8 = scene.symb_ctl
	t.check(sc != null and scene.state.symb8 != null, "S8 scene: the symbiosis controller is attached")
	await _stand(Vector3(-26.0, 0.0, 26.0))
	state.bag.add("grilled_skewer", 3)
	var occ: OcclusionFadeController = scene.occlusion_ctl
	occ.refresh_candidates()
	var rations := state.bag.count(ForestRoute.RATION)
	await _press(&"bait")
	t.check(state.symb8.baits.size() == 1 and state.bag.count("grilled_skewer") == 2 and state.bag.count(ForestRoute.RATION) == rations,
		"S8 scene: Shift+R (bait action) drops a cooked meal as bait, not a ration")
	t.check(sc.bait_nodes.size() == 1 and (sc.bait_nodes.values()[0] as Node3D).get_node("Ring") != null, "S8 scene: the bait has a visible ground marker")
	t.check(not occ._dirty, "S8 scene: dropping bait does not trigger an occlusion rescan")
	var lights := 0
	for n in (sc.bait_nodes.values()[0] as Node).find_children("*", "Light3D", true, false):
		lights += 1
	t.check(lights == 0, "S8 scene: the bait marker has no dynamic light")
	await _press(&"bait")
	await _press(&"bait")
	t.check(state.symb8.baits.size() == SymbiosisS8.MAX_BAITS and state.bag.count("grilled_skewer") == 1, "S8 scene: the bait cap holds in the scene")
	state.symb8.tick_ms(SymbiosisS8.BAIT_MS)
	await t.physics_frames(3)
	t.check(sc.bait_nodes.is_empty(), "S8 scene: spoiled bait markers are removed")


func _first_monolith() -> Dictionary:
	var fs: FrontierState = state.frontier
	var best := {}
	for cx in range(-10, 11):
		for cz in range(-10, 11):
			if not FrontierState.has_frontier_floor(cx, cz):
				continue
			var m := SymbiosisS8.monolith_for(fs.generate_chunk_spec(cx, cz), fs.world_seed)
			if not m.is_empty() and (best.is_empty() or Vector2((m.pos as Vector3).x, (m.pos as Vector3).z).length() < Vector2((best.pos as Vector3).x, (best.pos as Vector3).z).length()):
				best = m
	return best


func _test_scene_monolith_and_l1() -> void:
	var sc: SymbiosisControllerS8 = scene.symb_ctl
	var mc: MegafaunaControllerS7 = scene.frontier_ctl.megafauna_s7
	var m := _first_monolith()
	t.check(not m.is_empty(), "S8 scene: found a Sealed Basalt Monolith")
	if m.is_empty():
		return
	var mp: Vector3 = m.pos
	await _stand(mp + Vector3(0.0, 0.0, 4.5))
	var rec := sc._monolith_rec(String(m.key))
	t.check(not rec.is_empty() and is_instance_valid(rec.node) and (rec.node as Node).get_node_or_null("Solid") is StaticBody3D,
		"S8 scene: the monolith stands in its resident chunk as a solid rock")
	var use := (rec.node as Node).get_node_or_null("Use") as Interactable
	t.check(use != null and sc.prompt_for(use).contains("too hard"), "S8 scene: its prompt says it is too hard for hand tools")
	sc.interact(use)
	t.check(sc.last_hint.contains("Basalt Behemoth") and scene.hud.toast_text().contains("too hard"), "S8 scene: E (a tool swing) gives the massive-impact hint and breaks nothing")
	t.check(not state.symb8.is_breached(String(m.key)), "S8 scene: hand tools never breach it")
	# lure a Behemoth through it
	var beh := MegafaunaBodyS7.new()
	beh.setup(scene, "basalt_behemoth", {"cx": int(m.cx), "cz": int(m.cz), "home": mp + Vector3(-11.0, 0, 0), "loot_id": "loot_test_s8_beh"})
	mc.add_child(beh)
	beh.set_physics_process(false)
	state.bag.add("hearty_broth", 1)
	var bait := state.symb8.place_bait(state.bag, mp + Vector3(7.0, 0, 0))
	t.check(bool(bait.ok), "S8 scene: bait placed beyond the monolith")
	var crystal0 := state.bag.count("crystal_fragment") + state.locker.count("crystal_fragment")
	var lured := false
	for i in 200:
		beh.step_ms(50)
		for e in beh.last_events:
			lured = lured or (String(e.kind) == "telegraph" and String(e.get("attack", "")) == "lure")
		if state.symb8.is_breached(String(m.key)):
			break
	t.check(lured and state.symb8.lures >= 1, "S8 scene: the Behemoth smells the bait and roars (telegraph)")
	t.check(state.symb8.is_breached(String(m.key)) and sc.shatters == 1, "S8 scene: its charge shatters the Sealed Basalt Monolith")
	t.check(state.bag.count("crystal_fragment") + state.locker.count("crystal_fragment") >= crystal0 + 4, "S8 scene: the breach pays bonus crystal / basalt drops")
	var shaft_it := (rec.node as Node).get_node_or_null("EnterShaft") as Interactable
	t.check(shaft_it != null and shaft_it.kind == DigControllerS6.KIND_CAVE and (rec.node as Node).get_node_or_null("Solid") == null,
		"S8 scene: the rubble opens a hidden shaft (E point to L-1), no solid rock left")
	beh.queue_free()
	# persisted
	t.check(scene.saver.save(state, false, true), "S8 scene: save after the breach")
	var gs2 := GameState1B.new(_db())
	t.check(scene.saver.load_into(gs2) == SaveService.Status.OK and gs2.symb8.is_breached(String(m.key)), "S8 scene: the breach is persisted in SaveV3 symbiosis_s8")
	# down the hidden shaft to L-1
	await _stand(mp + Vector3(0.0, 0.0, 2.6))
	t.check(scene.dig_ctl.interact(shaft_it) and String(state.ug.current_layer) == "underground_l1", "S8 scene: E at the hidden shaft climbs down to L-1")
	await t.physics_frames(10)
	t.check(sc.in_l1() and WorldWrap.wrapped_distance_xz(state.cave.return_pos, mp + Vector3(0, 0, 2.2)) < 0.5, "S8 scene: the way back leads to the breached monolith")
	await _test_l1_tremors()


func _test_l1_tremors() -> void:
	var sc: SymbiosisControllerS8 = scene.symb_ctl
	var mc: MegafaunaControllerS7 = scene.frontier_ctl.megafauna_s7
	var terr := _find_territory(state.frontier, "basalt_behemoth")
	t.check(not terr.is_empty(), "S8 L-1: a Behemoth territory for the overhead test")
	if terr.is_empty():
		return
	# nothing overhead first
	state.cave.return_pos = Vector3(0.0, 0.0, 9.0)
	state.symb8.tremor_cd_ms = 0
	var quiet := sc.tremor_poll()
	t.check(not bool(quiet.rumble), "S8 L-1: no giant above the shaft, no rumble")
	# a Behemoth walking above the shaft
	state.cave.return_pos = SymbiosisS8.idle_pos(terr, int(state.game_time_ms)) + Vector3(4.0, 0, 0)
	var settings: SettingsState = scene.menu_ui.settings
	settings.screen_shake = false
	mc.shake = 0.0
	var cam: Camera3D = scene.camera_rig.camera
	await t.physics_frames(3)
	var h0 := cam.h_offset
	var v0 := cam.v_offset
	state.symb8.tremor_cd_ms = 0
	state.symb8.shard_cd_ms = 0
	state.symb8.shards.clear()   # (the automatic 4x/s poll may already have rumbled on arrival: measure this tremor alone)
	sc._clear_shards()
	var spawned0 := sc.shards_spawned
	var r := sc.tremor_poll()
	t.check(bool(r.rumble) and mc.shake > 0.0, "S8 L-1: a giant overhead rumbles (ceiling shake requested)")
	var moved := 0.0
	for i in 10:
		await t.physics_frame
		moved = maxf(moved, absf(cam.h_offset - h0) + absf(cam.v_offset - v0))
	t.check(moved < 0.0001, "S8 L-1: with Settings -> Screen Shake off the camera does not shake (%.4f)" % moved)
	settings.screen_shake = true
	mc.add_shake(0.08)
	moved = 0.0
	for i in 10:
		await t.physics_frame
		moved = maxf(moved, absf(cam.h_offset - h0) + absf(cam.v_offset - v0))
	t.check(moved > 0.001, "S8 L-1: with Screen Shake on the ceiling shake moves the camera (%.3f)" % moved)
	# shards: placed on valid L-1 floor near the explorer, clear of ladders / exits, bounded
	var shards := sc.shard_nodes.filter(func(x): return is_instance_valid(x))
	var placed := sc.shards_spawned - spawned0
	t.check(int(r.shards) == SymbiosisS8.SHARDS_PER_TREMOR and placed >= 1 and placed <= SymbiosisS8.SHARDS_PER_TREMOR,
		"S8 L-1: the tremor shakes 1-2 Fallen Crystal Shards loose (%d placed)" % placed)
	var bad := PackedStringArray()
	var pp := player.global_position
	for s in shards:
		var sp: Vector3 = (s as Interactable).global_position
		if absf(sp.y - pp.y) > 0.5 or Vector2(sp.x - pp.x, sp.z - pp.z).length() > 4.0:
			bad.append("off the floor near the explorer %s" % str(sp))
		for o in scene.get_tree().get_nodes_in_group("interactables"):
			var oi := o as Interactable
			if oi != null and oi != s and not (oi.kind == SymbiosisS8.SHARD_KIND) and absf(oi.global_position.y - sp.y) < 3.0 \
					and Vector2(oi.global_position.x - sp.x, oi.global_position.z - sp.z).length() < SymbiosisControllerS8.SHARD_CLEAR_M - 0.01:
				bad.append("next to %s" % oi.kind)
	t.check(bad.is_empty(), "S8 L-1: shards land on open floor, never on ladders / exits / shafts", ", ".join(bad))
	var shaft := SymbiosisS8.shaft_key(sc.tremor_anchor())
	for i in 12:
		state.symb8.tremor_cd_ms = 0
		state.symb8.shard_cd_ms = 0
		sc.tremor_poll()
		await t.physics_frame
	t.check(state.symb8.shards_left(shaft) >= 0 and sc.shards_spawned - spawned0 <= SymbiosisS8.MAX_SHARDS_PER_SHAFT,
		"S8 L-1: shard drops stay capped per shaft (%d spawned for this shaft)" % (sc.shards_spawned - spawned0))
	t.check(sc.shard_nodes.filter(func(x): return is_instance_valid(x)).size() <= SymbiosisControllerS8.MAX_SHARD_NODES, "S8 L-1: never more than %d shard nodes at once" % SymbiosisControllerS8.MAX_SHARD_NODES)
	var live := sc.shard_nodes.filter(func(x): return is_instance_valid(x))
	if not live.is_empty():
		var c0 := state.bag.count("crystal_fragment") + state.locker.count("crystal_fragment")
		sc.interact(live[0])
		t.check(state.bag.count("crystal_fragment") + state.locker.count("crystal_fragment") == c0 + 1, "S8 L-1: E picks up a Fallen Crystal Shard (+1 Crystal Fragment)")
	# back up: shards are left behind (not saved), the surface is untouched
	scene.dig_ctl.ascend()
	await t.physics_frames(6)
	t.check(not sc.in_l1() and sc.shard_nodes.is_empty(), "S8 L-1: leaving L-1 clears the loose shards")


func _test_scene_titan() -> void:
	var mc: MegafaunaControllerS7 = scene.frontier_ctl.megafauna_s7
	var spot := Vector3(-26.0, 0.0, 30.0)   # open landing ground (the 4V-III 6 m ring)
	await _stand(spot + Vector3(0.0, 0.0, 6.0))
	var ti := MegafaunaBodyS7.new()
	ti.setup(scene, "canopy_titan", {"cx": 0, "cz": 0, "home": spot, "loot_id": "loot_test_s8_titan"})
	mc.add_child(ti)
	ti.set_physics_process(false)
	ti.rotation.y = 0.0
	ti._place(player.global_position, 0.0)
	await t.physics_frames(3)
	t.check(ti.frame != null and ti.frame.collision_layer == 1 and ti.frame.is_in_group("climbable") and ti.collision_layer & ShotResolver.LAYER_WORLD == 0,
		"S8 titan: a climbable Layer-1 frame (legs + back deck) while the body itself keeps no world layer")
	t.check(ti.canopy_points.size() == SymbiosisS8.CANOPY_CLUSTERS, "S8 titan: %d glowing canopy clusters on its back" % SymbiosisS8.CANOPY_CLUSTERS)
	# walking underneath is free (no trap): straight through between the pillars
	player.reset_to(ti.global_position + Vector3(0.0, 0.1, 5.0))
	await t.physics_frames(4)
	player.sim_move = Vector2(0, -1)
	await t.physics_frames(150)
	player.sim_move = Vector2.ZERO
	t.check(player.global_position.z < ti.global_position.z - 3.5, "S8 titan: the explorer walks right under the Titan between its legs (z %.2f)" % player.global_position.z)
	# ground [E] non-interference: under a canopy cluster, it is never the target
	var c0 := ti.canopy_points[0]
	player.reset_to(Vector3(c0.global_position.x, 0.1, c0.global_position.z))
	await t.physics_frames(4)
	scene._update_interaction()
	t.check(scene.interact_target == null or scene.interact_target.kind != SymbiosisS8.CANOPY_KIND, "S8 titan: from the ground the canopy never takes [E]")
	# climb the front pillar (Shift + W), mantle onto the deck
	var pillar: Vector3 = ti.global_transform * ((MegafaunaBodyS7.PILLARS[0] as Vector3) + Vector3(0.0, 0.0, MegafaunaBodyS7.PILLAR_SIZE.z * 0.5 + 0.55))
	player.reset_to(Vector3(pillar.x, 0.1, pillar.z))
	player.climb6.stamina = ClimbRulesS6.STAMINA_MAX
	await t.physics_frames(4)
	player.sim_move = Vector2(0, -1)
	player.sim_climb_hold = true
	var grabbed := false
	var mantled := false
	for i in 420:
		await t.physics_frame
		grabbed = grabbed or player.traverse == PlayerController.FREE_CLIMB
		if player.climb6.mantles > 0:
			mantled = true
			break
	player.sim_move = Vector2.ZERO
	player.sim_climb_hold = false
	await t.physics_frames(6)
	t.check(grabbed, "S8 titan: Shift + walking into a Titan leg grabs it (S6 climbing)")
	t.check(mantled and ti.player_on_deck(player), "S8 titan: climbing to the top mantles onto the moss deck (y %.2f)" % player.global_position.y)
	# canopy harvest from the deck
	player.reset_to(c0.global_position + Vector3(0.6, 0.1, 0.0))
	await t.physics_frames(6)
	scene._update_interaction()
	t.check(scene.interact_target == c0 and scene._prompt_text().contains("Harvest the glowing canopy"), "S8 titan: on the deck the canopy cluster is the [E] target")
	var sap0 := state.bag.count("lumina_sap") + state.locker.count("lumina_sap")
	await _press(&"interact")
	t.check(state.bag.count("lumina_sap") + state.locker.count("lumina_sap") == sap0 + 2 and not state.symb8.canopy_ready(c0.target_id), "S8 titan: E harvests rare canopy rewards and starts the regrowth timer")
	t.check(not c0.enabled and not (c0.get_node("Cap") as Node3D).visible, "S8 titan: a harvested cluster is hidden until it regrows")
	ti.queue_free()
	await t.physics_frames(2)
	await _test_titan_seam_ride()


## Riding: the Titan walks east across the WorldWrap seam with the explorer on its back.
func _test_titan_seam_ride() -> void:
	var mc: MegafaunaControllerS7 = scene.frontier_ctl.megafauna_s7
	var z0 := 160.0
	var start := Vector3(WorldWrap.MAX_X - 3.0, 0.0, z0)
	await _stand(start + Vector3(0.0, 0.0, 8.0))
	var ti := MegafaunaBodyS7.new()
	ti.setup(scene, "canopy_titan", {"cx": 0, "cz": 0, "home": Vector3(WorldWrap.MIN_X + 40.0, 0.0, z0), "loot_id": "loot_test_s8_ride"})
	ti.canon_pos = start
	mc.add_child(ti)
	ti.set_physics_process(false)
	ti.rotation.y = PI * 0.5
	ti.brain.state = MegafaunaBrainS7.S.RETREAT
	ti._place(player.global_position, 0.0)
	player.reset_to(ti.global_position + Vector3(0.0, MegafaunaBodyS7.DECK_TOP + 0.2, 0.0))
	await t.physics_frames(12)
	t.check(ti.player_on_deck(player), "S8 ride: the explorer stands on the Titan's back")
	var wraps0: int = scene.wrap_ctl.wraps
	var min_y := player.global_position.y
	var max_jump := 0.0
	var max_cam := 0.0
	var prev_rel := scene.camera_rig.global_position - player.global_position
	var prev_off := WorldWrap.wrapped_delta(player.global_position, ti.global_position)
	var max_off_change := 0.0
	var rode_frames := 0
	for i in 160:
		var w0: int = scene.wrap_ctl.wraps
		var p0 := player.global_position
		ti.step_ms(60)
		await t.physics_frame
		var shift := scene.wrap_ctl.last_shift if scene.wrap_ctl.wraps != w0 else Vector3.ZERO
		var step := (player.global_position - shift) - p0
		max_jump = maxf(max_jump, Vector2(step.x, step.z).length())
		min_y = minf(min_y, player.global_position.y)
		var rel := scene.camera_rig.global_position - player.global_position
		max_cam = maxf(max_cam, (rel - prev_rel).length())
		prev_rel = rel
		var off := WorldWrap.wrapped_delta(player.global_position, ti.global_position)
		max_off_change = maxf(max_off_change, Vector2(off.x - prev_off.x, off.z - prev_off.z).length())
		prev_off = off
		if ti.riding:
			rode_frames += 1
	t.check(scene.wrap_ctl.wraps > wraps0 and ti.canon_pos.x < WorldWrap.MIN_X + 20.0, "S8 ride: the Titan carried the explorer across the WorldWrap seam (Titan x %.1f, wraps %d)" % [ti.canon_pos.x, scene.wrap_ctl.wraps - wraps0])
	t.check(rode_frames >= 150 and ti.player_on_deck(player) and ti.carried_m > 2.0, "S8 ride: still on the deck after %d ridden frames (carried %.2f m)" % [rode_frames, ti.carried_m])
	t.check(min_y > MegafaunaBodyS7.DECK_TOP - 0.3, "S8 ride: never falls through the deck (min y %.2f)" % min_y)
	t.check(max_jump < 0.5 and max_off_change < 0.3, "S8 ride: no snap at the seam (max step %.3f m, rider-to-Titan drift %.3f m)" % [max_jump, max_off_change])
	t.check(max_cam < 0.6, "S8 ride: no camera whip (camera-to-explorer offset changes %.3f m per frame)" % max_cam)
	# jump off cleanly
	player.request_dash()
	player.sim_move = Vector2(0, 1)
	await t.physics_frames(90)
	player.sim_move = Vector2.ZERO
	await t.physics_frames(30)
	t.check(not ti.player_on_deck(player) and player.global_position.y < 1.0, "S8 ride: dashing off the edge lands back on the ground (y %.2f)" % player.global_position.y)
	ti.queue_free()
	await t.physics_frames(2)
