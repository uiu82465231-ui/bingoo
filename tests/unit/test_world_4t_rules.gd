extends RefCounted
## Phase 4T rules (no scene): Frontier features, discoveries, shortcuts, waypoints, SaveV3 block.
##   QA-A world generation: determinism per seed, all 8 variants across seeds, legacy chunk content
##   unchanged and never inside a feature, required resources on 10 seeds;
##   QA-C discoveries: 12 types, conditions, partial pickup (bag full), no duplication, no Guardian
##   Cores; shortcuts; waypoints (limits, guidance, styles); exploration_4t validation; legacy
##   migration (features over an existing base are suppressed); no RefCounted cycle.

const SEEDS := [40291, 4242, 777, 12345, 1, 99, 2024, 31337, 8080, 555]
const REQUIRED := ["ore_cyan", "ore_violet", "alien_wood", "lumina_sap", "crystal_fragment", "basalt_core", "bio_filament"]

var t


func run(runner) -> void:
	t = runner
	_determinism()
	_variety()
	_legacy_untouched()
	_seed_resources()
	_discovery_types()
	_claims()
	_shortcuts()
	_waypoints()
	_save_block()
	_migration()
	_caves()
	_aquatic()
	_weakref()


func _gs(seed_v := 40291) -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.frontier.ensure_seed(seed_v)
	return gs


func _features(gs: GameState1B, x0 := -2, x1 := 9, z0 := -5, z1 := 6) -> Array:
	var out: Array = []
	for cx in range(x0, x1):
		for cz in range(z0, z1):
			var f := gs.exp4t.feature_at(cx, cz)
			if not f.is_empty():
				out.append(f)
	return out


func _sig(fs: Array) -> String:
	return ",".join(fs.map(func(f): return "%s:%s:%s" % [f.id, f.variant, str(f.rect)]))


func _determinism() -> void:
	var a := _sig(_features(_gs(40291)))
	var b := _sig(_features(_gs(40291)))
	var c := _sig(_features(_gs(4242)))
	t.check(a != "" and a == b, "QA-A same seed -> identical features (ids, variants, rects)")
	t.check(a != c, "QA-A another seed -> different features")


func _variety() -> void:
	var seen := {}
	var per_seed: Array = []
	for s in SEEDS:
		var fs := _features(_gs(s))
		per_seed.append(fs.size())
		for f in fs:
			seen[String(f.variant)] = true
	t.check(seen.size() == FrontierFeatures.VARIANTS.size(), "QA-A all 8 terrain variants appear across 10 seeds (%s)" % str(seen.keys()))
	t.check(per_seed.all(func(n): return n >= 10), "QA-A every seed has >= 10 features in the 11x11 chunk window (%s)" % str(per_seed))


func _legacy_untouched() -> void:
	# The legacy spec is not changed by 4T, and no legacy node / harvest / wildlife / landmark lies in a footprint.
	var gs := _gs(40291)
	var bad := 0
	var checked := 0
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			if not FrontierState.has_frontier_floor(cx, cz):
				continue
			var spec := gs.frontier.generate_chunk_spec(cx, cz)
			var f := FrontierFeatures.feature_for(spec, 40291)
			if f.is_empty():
				continue
			checked += 1
			var r: Rect2 = f.rect
			for n in spec.nodes + spec.harvest_nodes:
				if r.has_point(Vector2(n.position.x, n.position.z)):
					bad += 1
			for w in spec.wildlife:
				if r.has_point(Vector2(w.home.x, w.home.z)) or r.has_point(Vector2(w.anchor.x, w.anchor.z)):
					bad += 1
			for p in spec.props:
				if String(p.kind) in FrontierFeatures.LANDMARK_PROPS and r.has_point(Vector2(p.position.x, p.position.z)):
					bad += 1
			if r.has_point(Vector2(FrontierState.CAVE_ENTRANCE_POS.x, FrontierState.CAVE_ENTRANCE_POS.z)):
				bad += 1
			if FrontierState.overlaps_civ_clearing(r):
				bad += 1
	t.check(checked > 10 and bad == 0, "QA-A %d feature footprints clear of legacy nodes, wildlife, landmarks, cave, settlements (%d clashes)" % [checked, bad])
	var spec0 := gs.frontier.generate_chunk_spec(1, 0)
	t.check(String(spec0.nodes[0].id).begins_with("fn_1_0_") and FrontierState.GENERATOR_VERSION == 1, "QA-A legacy generator v1 and node ids unchanged")


## Every seed: required resources reachable within the first ring of chunks (legacy + feature nodes).
func _seed_resources() -> void:
	var fails: Array = []
	for s in SEEDS:
		var gs := _gs(s)
		var have := {}
		for cx in range(0, 5):
			for cz in range(-3, 4):
				if not FrontierState.has_frontier_floor(cx, cz):
					continue
				var spec := gs.frontier.generate_chunk_spec(cx, cz)
				for n in spec.nodes + spec.harvest_nodes:
					have[String(n.item_id)] = true
				var f := gs.exp4t.feature_at(cx, cz)
				for n in f.get("nodes", []):
					have[String(n.item_id)] = true
		for r in REQUIRED:
			if not have.has(r):
				fails.append("%d:%s" % [s, r])
	t.check(fails.is_empty(), "QA-A 10 seeds: required resources within 4 chunks of the gate", str(fails))


func _discovery_types() -> void:
	var gs := _gs(4242)
	var types := {}
	var bad_items: Array = []
	var cores := 0
	for s in SEEDS:
		var g2 := _gs(s)
		for f in _features(g2):
			for d in f.discoveries:
				types[String(d.type)] = true
				for iid in d.reward:
					if gs.db.item(String(iid)).is_empty():
						bad_items.append(String(iid))
					if String(iid).contains("core") and String(iid) != "basalt_core":
						cores += 1
	for id in ExplorationState4T.WORLD_DISCOVERIES:
		types[String(ExplorationState4T.WORLD_DISCOVERIES[id].type)] = true
	t.check(types.size() == FrontierFeatures.DISCOVERY_TYPES.size(), "QA-C all 12 discovery types are placed in the world (%d)" % types.size(), str(types.keys()))
	t.check(bad_items.is_empty() and cores == 0, "QA-C rewards use real items and never a Guardian Core", str(bad_items))
	var ids := {}
	var dup := 0
	for f in _features(gs):
		for d in f.discoveries:
			if ids.has(d.id):
				dup += 1
			ids[d.id] = true
	t.check(dup == 0 and ids.size() > 10, "QA-C discovery ids are unique (%d)" % ids.size())


func _first_disc(gs: GameState1B, cond := "") -> Dictionary:
	for f in _features(gs):
		for d in f.discoveries:
			if String(d.cond) == cond and not (d.reward as Dictionary).is_empty():
				return d
	return {}


func _claims() -> void:
	var gs := _gs(40291)
	var d := _first_disc(gs)
	var id := String(d.id)
	var before := gs.bag.to_array().duplicate(true)
	var r := gs.exp4t.claim(id)
	t.check(bool(r.ok) and bool(r.complete) and gs.exp4t.is_claimed(id), "QA-C claim %s: %s" % [id, str(r.granted)])
	var r2 := gs.exp4t.claim(id)
	t.check(not bool(r2.ok), "QA-C second claim refused (no duplication)")
	# Bag full: partial pickup, the rest stays pending, then completes once.
	var gs2 := _gs(4242)
	var d2 := {}
	for f in _features(gs2):
		for dd in f.discoveries:
			if String(dd.cond) == "" and (dd.reward as Dictionary).size() >= 2:
				d2 = dd
				break
		if not d2.is_empty():
			break
	var fill := ["ore_cyan", "ore_violet", "basalt_core", "alien_wood", "root_fiber"]
	for i in gs2.bag.slots:
		gs2.bag.add(String(fill[i % fill.size()]), 999)
	var r3 := gs2.exp4t.claim(String(d2.id))
	var pend := gs2.exp4t.pending.has(String(d2.id))
	t.check(bool(r3.ok) and not bool(r3.complete) and pend and not gs2.exp4t.is_claimed(String(d2.id)), "QA-C bag full: partial pickup, the rest stays pending (%s)" % str(r3.left))
	var reloaded := GameState1B.new(ContentDB.load_default())
	var errs := reloaded.load_dict(SaveService.new("user://test_saves/x4t.json").snapshot(gs2))
	t.check(errs.is_empty() and reloaded.exp4t.pending.has(String(d2.id)), "QA-C pending reward survives save + reload", str(errs))
	var total := {}
	for k in r3.granted:
		total[k] = int(r3.granted[k])
	gs2.bag.stacks.clear()
	var r4 := gs2.exp4t.claim(String(d2.id))
	for k in r4.granted:
		total[k] = int(total.get(k, 0)) + int(r4.granted[k])
	t.check(bool(r4.complete) and JSON.stringify(total) == JSON.stringify(d2.reward), "QA-C after emptying the bag the rest is collected: total = reward exactly (%s)" % str(total))
	# Conditions.
	var gs3 := _gs(4242)
	var lit := _first_disc(gs3, "flashlight")
	if not lit.is_empty():
		gs3.flashlight_on = false
		var rb := gs3.exp4t.claim(String(lit.id))
		gs3.flashlight_on = true
		var rc := gs3.exp4t.claim(String(lit.id))
		t.check(not bool(rb.ok) and bool(rc.ok), "QA-C inscription needs the flashlight on")
	var rain := _first_disc(gs3, "rain")
	if not rain.is_empty():
		gs3.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 1000)
		var calm_ok: bool = gs3.planet.is_raining() or gs3.planet.spore_wind_blowing()
		var rd := gs3.exp4t.claim(String(rain.id))
		gs3.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000)
		var re := gs3.exp4t.claim(String(rain.id))
		t.check(not calm_ok and not bool(rd.ok) and bool(re.ok), "QA-C weather bloom opens only in rain")
	var dive_r := gs3.exp4t.claim("wd_reef_vent")
	gs3.uw.diving = true
	var dive_ok := gs3.exp4t.claim("wd_reef_vent")
	t.check(not bool(dive_r.ok) and bool(dive_ok.ok), "QA-E underwater discovery needs diving")
	var trace := gs3.exp4t.claim("wd_root_trace")
	t.check(bool(trace.ok) and (trace.granted as Dictionary).is_empty() and String(trace.info).contains("Vespara"), "QA-C Guardian trace gives a clue, no items")


func _shortcuts() -> void:
	var gs := _gs(40291)
	gs.res4j.owned_tools.erase("cutting_tool")
	var r := gs.exp4t.open_shortcut("sc_9_9_0", "cutting")
	gs.res4j.grant_tool("cutting_tool")
	var r2 := gs.exp4t.open_shortcut("sc_9_9_0", "cutting")
	var r3 := gs.exp4t.open_shortcut("sc_9_9_0", "cutting")
	t.check(not bool(r.ok) and bool(r2.ok) and not bool(r3.ok) and gs.exp4t.is_open("sc_9_9_0"), "QA-B cut root needs a Cutting Tool; opens once")
	gs.bag.add("alien_wood", 1)
	var rr := gs.exp4t.open_shortcut("sc_8_8_0", "repair")
	gs.bag.add("alien_wood", 1)
	var rr2 := gs.exp4t.open_shortcut("sc_8_8_0", "repair")
	t.check(not bool(rr.ok) and bool(rr2.ok) and gs.bag.count("alien_wood") == 0, "QA-B bridge repair takes exactly 2 Alien wood")


func _waypoints() -> void:
	var gs := _gs()
	var e := gs.exp4t
	var a := e.add_waypoint("Camp", Vector3(40.0, 0.0, 10.0))
	var b := e.add_waypoint("", Vector3(60.0, 0.0, -20.0), "surface", "cave", "amber")
	t.check(bool(a.ok) and bool(b.ok) and e.active_waypoint == String(a.id) and String(e.waypoint(String(b.id)).name).begins_with("Waypoint"), "QA-G add waypoints (first is active, default name)")
	var g := e.active_guidance(Vector3(40.0, 0.0, 20.0))
	t.check(absf(float(g.distance) - 10.0) < 0.01 and absf(float(g.bearing) - 0.0) < 0.01, "QA-G distance 10 m, bearing 0 (north) to the active waypoint")
	e.set_active(String(b.id))
	var g2 := e.active_guidance(Vector3(60.0, 0.0, -10.0))
	t.check(absf(float(g2.bearing) - 0.0) < 0.01 and e.edit_waypoint(String(b.id), "Cave", "flag", "mint") and String(e.waypoint(String(b.id)).name) == "Cave", "QA-G set active, rename, restyle")
	var bad := [e.add_waypoint("x", Vector3(INF, 0, 0)), e.add_waypoint("x", Vector3(0, 0, 0), "moon"), e.add_waypoint("x", Vector3(0, 0, 0), "surface", "skull")]
	t.check(bad.all(func(r): return not bool(r.ok)), "QA-G invalid position / layer / icon refused")
	for i in 30:
		e.add_waypoint("w%d" % i, Vector3(i, 0, 0))
	t.check(e.waypoints.size() == ExplorationState4T.MAX_WAYPOINTS, "QA-G waypoint limit %d" % ExplorationState4T.MAX_WAYPOINTS)
	t.check(e.remove_waypoint(String(b.id)) and e.active_waypoint != String(b.id), "QA-G remove the active waypoint: another becomes active")


func _save_block() -> void:
	var gs := _gs()
	gs.exp4t.add_waypoint("A", Vector3(1, 2, 3))
	gs.exp4t.claim("wd_root_trace")
	gs.exp4t.open_shortcut("sc_1_1_0", "")
	var body := SaveService.new("user://test_saves/x4t.json").snapshot(gs)
	var back := GameState1B.new(ContentDB.load_default())
	var errs := back.load_dict(JSON.parse_string(JSON.stringify(body)))
	t.check(errs.is_empty() and JSON.stringify(back.exp4t.to_dict()) == JSON.stringify(gs.exp4t.to_dict()), "QA-I exploration_4t round-trips exactly", str(errs))
	var cases := [
		["duplicate claimed id", func(d): d.exploration_4t.claimed = ["wd_root_trace", "wd_root_trace"]],
		["bad claimed prefix", func(d): d.exploration_4t.claimed = ["guardian_core_x"]],
		["waypoint coordinate", func(d): d.exploration_4t.waypoints[0].x = 99999],
		["waypoint layer", func(d): d.exploration_4t.waypoints[0].layer = "moon"],
		["duplicate waypoint id", func(d): d.exploration_4t.waypoints.append(d.exploration_4t.waypoints[0].duplicate())],
		["active waypoint unknown", func(d): d.exploration_4t.active_waypoint = "wp_77"],
		["feature version ahead", func(d): d.exploration_4t.feature_version = 9],
		["pending and claimed", func(d): d.exploration_4t.pending = {"wd_root_trace": {"battery": 1}}],
		["negative pending", func(d): d.exploration_4t.pending = {"wd_reef_vent": {"battery": -1}}],
		["unknown key", func(d): d.exploration_4t.cheat = true],
	]
	for c in cases:
		var d: Dictionary = JSON.parse_string(JSON.stringify(body))
		(c[1] as Callable).call(d)
		var run := GameState1B.new(ContentDB.load_default())
		run.market.add_credits(5)
		var before := JSON.stringify(SaveService.new("user://test_saves/x4t.json").snapshot(run))
		var e2 := run.load_dict(d)
		var after := JSON.stringify(SaveService.new("user://test_saves/x4t.json").snapshot(run))
		t.check(not e2.is_empty() and before == after, "QA-I invalid exploration_4t (%s) rejected, state untouched" % String(c[0]))


func _migration() -> void:
	# A legacy (pre-4T) save with a structure where a feature would go: the feature stays off.
	var gs := _gs(40291)
	var target := {}
	for f in _features(gs):
		if String(f.variant) in ["elevated_plateau", "crystal_ridge", "root_corridor", "rocky_ravine"]:
			target = f
			break
	var op := gs.outpost
	var sid := "s%d" % op.next_id
	op.next_id += 1
	var c: Vector2 = (target.rect as Rect2).get_center()
	var mod_id: String = "storage_crate" if op.has_module("storage_crate") else String(op.defs.modules.keys()[0])
	op.structures[sid] = op._make_structure(sid, mod_id, Vector3(c.x, 0.0, c.y), 0.0)
	var body := SaveService.new("user://test_saves/x4t.json").snapshot(gs)
	body.erase("exploration_4t")
	var back := GameState1B.new(ContentDB.load_default())
	var errs := back.load_dict(body)
	t.check(errs.is_empty() and back.exp4t.suppressed.has(String(target.id)) and back.exp4t.feature_at(int(target.cx), int(target.cz)).is_empty(),
		"QA-I legacy save: the %s over an old base is suppressed for good" % String(target.variant), str(errs))
	var body2 := SaveService.new("user://test_saves/x4t.json").snapshot(back)
	var back2 := GameState1B.new(ContentDB.load_default())
	back2.load_dict(body2)
	t.check(back2.exp4t.suppressed.has(String(target.id)), "QA-I suppression is saved (the feature never reappears)")
	# New placements: Build Mode keeps clear of discovered features.
	var gs3 := _gs(40291)
	gs3.frontier.mark_discovered(int(target.cx), int(target.cz))
	var v := gs3.outpost.validate_placement("storage_crate" if gs3.outpost.has_module("storage_crate") else "power_unit", Vector3(c.x, 0.0, c.y), 0.0)
	t.check(not bool(v.ok), "QA-A Build Mode refuses a building on a terrain feature (%s)" % String(v.get("reason", "")))


func _weakref() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	var w: WeakRef = weakref(gs)
	var e := gs.exp4t
	gs = null
	t.check(w.get_ref() == null and e.feature_at(0, 0).is_empty(), "QA-I ExplorationState4T holds its GameState1B weakly (no cycle)")


## QA-D caves: 10 seeds x 5 layers connect entrance -> exit / next layer / boss / every room; no
## resource or 4T cave discovery is buried in rock; the cave templates the brief names exist.
func _caves() -> void:
	var bad: Array = []
	var buried: Array = []
	var kinds := {}
	for s in SEEDS:
		for lid in CaveGenerator.LAYER_IDS:
			var spec := CaveGenerator.generate_layer(int(s), String(lid))
			var v := CaveGenerator.verify_connectivity(spec)
			if not bool(v.ok):
				bad.append("%d:%s %s" % [s, lid, str(v)])
			for r in spec.get("resources", []):
				var p: Vector3 = r.get("pos", r.get("position", Vector3.INF))
				if p.is_finite() and not CaveGenerator.point_in_walkable(spec, Vector2(p.x, p.z)):
					buried.append("%d:%s:%s" % [s, lid, str(r.get("id", ""))])
			for room in spec.rooms:
				kinds[String(room.kind)] = true
			var gs := _gs(int(s))
			gs.ug.world_seed = int(s)
			for cid in ExplorationState4T.CAVE_DISCOVERIES:
				if String(ExplorationState4T.CAVE_DISCOVERIES[cid].layer) != String(lid):
					continue
				var d := gs.exp4t.discovery_def(String(cid))
				if d.is_empty() or not CaveGenerator.point_in_walkable(spec, Vector2(d.position.x, d.position.z)):
					buried.append("%d:%s" % [s, cid])
	t.check(bad.is_empty(), "QA-D 10 seeds x 5 layers: entrance reaches exit, next layer, boss and every room", str(bad.slice(0, 3)))
	t.check(buried.is_empty(), "QA-D no cave resource or 4T cave discovery is buried in rock", str(buried.slice(0, 4)))
	t.check(kinds.size() >= 9, "QA-D room templates in use: %s" % str(kinds.keys()))


## QA-E aquatic: the underwater discoveries sit inside the reef / caverns / abyss water volume and
## need a dive; surface ones are on land.
func _aquatic() -> void:
	var water := Rect2(44.0, -82.0, 20.0, 53.0)
	var ok := true
	for id in ExplorationState4T.WORLD_DISCOVERIES:
		var w: Dictionary = ExplorationState4T.WORLD_DISCOVERIES[id]
		var p: Array = w.position
		var inside := water.has_point(Vector2(float(p[0]), float(p[2])))
		if String(w.layer) == "underwater" and (not inside or String(w.get("cond", "")) != "dive"):
			ok = false
	t.check(ok, "QA-E underwater discoveries lie in the water zones and need a dive")

