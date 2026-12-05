extends RefCounted
## Phase 4N Living Planet rules (no scene): one clock + seed, weather segments
## with forecast/active/ending, eco weather view + pollen gate, seasons, rain on
## open-air Grow Beds once per event, crystal mist (claimed once, full bag keeps
## the point), factory noise from Working machines, strict SaveV3 block, and
## determinism: same seed + same steps = same events, continuous = save + load.

var t


func run(runner) -> void:
	t = runner
	_fresh()
	_determinism()
	_save_equivalence()
	_spore_wind_phases()
	_seasons_and_guarantee()
	_rain_on_beds()
	_crystal_mist()
	_factory_noise()
	_strict_restore()
	_game_state_save()


func _steps(p: PlanetState, total_ms: int, pattern := [16, 17, 17, 33, 100]) -> void:
	var done := 0
	var i := 0
	while done < total_ms:
		var dt := mini(int(pattern[i % pattern.size()]), total_ms - done)
		p.tick_ms(dt)
		done += dt
		i += 1


func _fresh() -> void:
	var g := GameState1B.new()
	var p := g.planet
	t.check(p.world_seed == int(g.db.tune("planet.default_seed", -1)) and p.world_ms == 0 and p.seg_idx == 0, "fresh planet: default seed, clock 0")
	t.check(p.kind() == PlanetState.KIND_SPORE and p.phase() == PlanetState.PHASE_CALM, "the first event is a spore wind, after a calm", "%s %s" % [p.kind(), p.phase()])
	t.check(g.eco.external_weather and not g.eco.pollen_air, "eco weather follows the planet; no pollen in calm air")
	t.check(g.eco.weather_phase() == EcosystemState.WEATHER_CALM, "eco reads calm")
	var before := p.world_ms
	g.planet_id = Phase2BState.MOON
	g.tick(1.0)
	t.check(p.world_ms == before, "the planet clock pauses on the Spore moon", str(p.world_ms))
	g.planet_id = Phase2BState.HOME
	g.tick(0.5)
	t.check(p.world_ms == 500, "and runs on the home planet (whole ms)", str(p.world_ms))


func _determinism() -> void:
	var a := GameState1B.new().planet
	var b := GameState1B.new().planet
	_steps(a, 40 * 60000)
	_steps(b, 40 * 60000, [33, 7, 250, 16])
	t.check(a.world_ms == b.world_ms and a.seg_idx == b.seg_idx and a.seg_start_ms == b.seg_start_ms, "same seed: same segment after 40 min whatever the frame steps", "%d/%d" % [a.seg_idx, b.seg_idx])
	t.check(JSON.stringify(a.events_log) == JSON.stringify(b.events_log), "same seed: same event sequence")
	var kinds := {}
	for e in a.events_log:
		kinds[String(e.kind)] = true
	t.check(kinds.has("rain") and kinds.has("spore_wind"), "40 min holds both rain and spore wind", str(kinds.keys()))
	var c := PlanetState.new(GameState1B.new().db)
	c.reset(777)
	_steps(c, 40 * 60000)
	t.check(JSON.stringify(c.events_log) != JSON.stringify(a.events_log), "another seed gives another sequence")


func _save_equivalence() -> void:
	var ga := GameState1B.new()
	var gb := GameState1B.new()
	_steps(ga.planet, 25 * 60000)
	_steps(gb.planet, 11 * 60000 + 123)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gb.planet.to_dict()))
	var gc := GameState1B.new()
	t.check(gc.planet.restore(saved), "planet block restores")
	_steps(gc.planet, 25 * 60000 - (11 * 60000 + 123))
	t.check(JSON.stringify(gc.planet.to_dict()) == JSON.stringify(ga.planet.to_dict()), "continuous run == save + load + run",
		"%s vs %s" % [JSON.stringify(gc.planet.to_dict()), JSON.stringify(ga.planet.to_dict())])
	t.check(gc.eco.weather_ms == ga.eco.weather_ms and gc.eco.pollen_air == ga.eco.pollen_air, "and the wetland view matches")
	# Mid-storm: the event keeps its place and length.
	var gs := GameState1B.new()
	gs.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 5000)
	var left := gs.planet.phase_left_ms()
	var idx := gs.planet.seg_idx
	var gr := GameState1B.new()
	gr.planet.restore(JSON.parse_string(JSON.stringify(gs.planet.to_dict())))
	t.check(gr.planet.is_raining() and gr.planet.seg_idx == idx and gr.planet.phase_left_ms() == left, "a reload mid-rain neither restarts nor ends the storm", "%d %d" % [gr.planet.phase_left_ms(), left])


func _spore_wind_phases() -> void:
	var g := GameState1B.new()
	var p := g.planet
	t.check(p.qa_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_FORECAST, 0), "seek a spore wind forecast")
	var w0 := g.eco.wind_strength()
	_steps(p, int(p.seg.forecast_ms) - 200)
	t.check(p.phase() == PlanetState.PHASE_FORECAST and g.eco.weather_phase() == EcosystemState.WEATHER_CALM and g.eco.wind_strength() > w0 + 0.2,
		"forecast: still calm, the reeds lean harder", "%.2f -> %.2f" % [w0, g.eco.wind_strength()])
	t.check(not g.eco.pollen_air, "no pollen during the forecast")
	_steps(p, 400)
	t.check(p.phase() == PlanetState.PHASE_ACTIVE and g.eco.weather_phase() == EcosystemState.WEATHER_BREEZE and g.eco.pollen_air, "active: spore breeze, pollen in the air")
	var last := g.eco.weather_ms
	_steps(p, 3000)
	t.check(g.eco.weather_ms > last, "the wetland clock still advances", "%d -> %d" % [last, g.eco.weather_ms])
	_steps(p, int(p.seg.active_ms))
	t.check(p.phase() == PlanetState.PHASE_ENDING and g.eco.pollen_air, "ending: the wind eases, pollen still drifts")
	_steps(p, int(p.seg.ending_ms))
	t.check(p.current_weather() == PlanetState.KIND_CALM and not g.eco.pollen_air and g.eco.weather_phase() == EcosystemState.WEATHER_CALM, "then calm again")
	# 4E QA writes weather_ms directly: the old phase mapping still holds.
	g.eco.weather_ms = 16000
	t.check(g.eco.weather_phase() == EcosystemState.WEATHER_BREEZE, "eco weather_ms mapping unchanged (16000 = breeze)")


func _seasons_and_guarantee() -> void:
	var p := GameState1B.new().planet
	t.check(p.season() == "spore" and p.grow_rate_pm() == 1000, "the first season is spore")
	_steps(p, p.season_ms(), [5000])
	t.check(p.season() == "wet" and p.grow_rate_pm() == int(p.db.tune("planet.wet_grow_rate_pm", 0)), "then the wet season (beds grow faster)", p.season())
	var prev := p.seg
	var wet_spores := 0
	var wet_rain := 0
	var wet_n := 0
	var spore_rain := 0
	var spore_n := 0
	var any_gap := 0
	var since := 0
	for i in 120:
		var s := p._make_segment(int(prev.idx) + 1, int(prev.start_ms) + int(prev.total_ms))
		if String(s.season) == "wet":
			wet_n += 1
			wet_spores += 1 if String(s.kind) == "spore_wind" else 0
			wet_rain += 1 if String(s.kind) == "rain" else 0
		else:
			spore_n += 1
			spore_rain += 1 if String(s.kind) == "rain" else 0
		since = 0 if String(s.kind) == "spore_wind" else since + 1
		any_gap = maxi(any_gap, since)
		prev = s
	t.check(wet_spores > 0 and float(wet_rain) / maxf(1.0, wet_n) > float(spore_rain) / maxf(1.0, spore_n),
		"wet season: rain more often than in the spore season, spore winds still come", "wet %d rain %d spore of %d · spore season %d rain of %d" % [wet_rain, wet_spores, wet_n, spore_rain, spore_n])
	t.check(any_gap < 3, "never more than two segments without a spore wind", str(any_gap))


func _bed(g: GameState1B, x: float, z: float, layer := "surface") -> String:
	g.locker.add("ore_cyan", 5)
	g.locker.add("ore_violet", 5)
	var y := CaveGenerator.layer_y(layer) if layer != "surface" else 0.0
	var r := g.outpost.place_module("grow_bed", Vector3(x, y, z), 0.0, g.bag, g.locker, layer)
	t.check(bool(r.ok), "place grow bed (%s)" % layer, String(r.get("reason", "")))
	return String(r.get("id", ""))


func _rain_on_beds() -> void:
	var g := GameState1B.new()
	var sid := _bed(g, 40.0, 4.0)
	var dry := _bed(g, 44.0, 4.0)
	g.bag.add("wetland_pollen", 3)
	t.check(bool(g.outpost.plant_grow_bed(sid, g.bag, g.locker).ok), "plant pollen in the bed")
	var s: Dictionary = g.outpost.structures[sid]
	var empty: Dictionary = g.outpost.structures[dry]
	t.check(int(s.grow_stage) == 1 and s.watered == false, "seeded and dry")
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_FORECAST, 0)
	_steps(g.planet, 1000)
	t.check(s.watered == false, "no water from a forecast")
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 0)
	var ev := g.planet.seg_idx
	g.tick(0.05)
	t.check(s.watered == true and int(s.grow_stage) == 2 and int(g.planet.rained_beds.get(sid, -1)) == ev, "rain waters the seeded open-air bed once", str(g.planet.rained_beds))
	t.check(int(empty.grow_stage) == 0 and empty.watered == false, "an empty bed is left alone")
	# Harvest + replant during the same rain: not watered twice by one event.
	s.grow_stage = 4
	s.produce_pending = 2
	g.outpost.harvest_grow_bed(sid, g.bag)
	g.outpost.plant_grow_bed(sid, g.bag, g.locker)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(g.planet.to_dict()))
	var outsaved: Dictionary = JSON.parse_string(JSON.stringify(g.outpost.to_dict()))
	g.tick(0.5)
	t.check(s.watered == false and int(s.grow_stage) == 1, "the same rain does not water the replanted bed again")
	# Reload mid-rain: the guard survives.
	var g2 := GameState1B.new()
	g2.outpost.load_dict(outsaved)
	t.check(g2.planet.restore(saved) and g2.planet.is_raining(), "reload mid-rain")
	g2._wire_planet()
	g2.tick(0.5)
	var s2: Dictionary = g2.outpost.structures[sid]
	t.check(s2.watered == false, "a reload does not count the same rain twice")
	# The next rain event waters it.
	g2.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_CALM, 0, 400)
	var first_idx := g2.planet.seg_idx
	g2.planet._apply_views()
	if first_idx == int(saved.seg_idx):
		_steps(g2.planet, int(g2.planet.seg.total_ms))
		g2.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 0)
	else:
		g2.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 0)
	g2.tick(0.05)
	t.check(s2.watered == true and g2.planet.seg_idx != int(saved.seg_idx), "the next rain waters it", "%d vs %d" % [g2.planet.seg_idx, int(saved.seg_idx)])
	# Underground beds follow their layer's rules (condenser / bag water), never rain.
	var g3 := GameState1B.new()
	g3.outpost.structures["ug1"] = g3.outpost._make_structure("ug1", "grow_bed", Vector3(5, CaveGenerator.layer_y("underground_l1"), 5), 0.0, "underground_l1")
	var u: Dictionary = g3.outpost.structures["ug1"]
	u.grow_stage = 1
	g3.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 0)
	g3.tick(0.1)
	t.check(u.watered == false, "rain does not reach an underground bed")
	# Wet season: watered beds grow faster.
	var g4 := GameState1B.new()
	g4.outpost.structures["b1"] = g4.outpost._make_structure("b1", "grow_bed", Vector3(40, 0, 6), 0.0)
	var b: Dictionary = g4.outpost.structures["b1"]
	b.grow_stage = 2
	b.watered = true
	g4.outpost.tick_ms(8000, true)
	var spore_ms := int(b.grow_ms)
	b.grow_ms = 0
	g4.planet.tick_ms(g4.planet.season_ms())
	g4.outpost.tick_ms(8000, true)
	t.check(spore_ms == 8000 and int(b.grow_ms) == 10000, "wet season grows 25% faster", "%d / %d" % [spore_ms, int(b.grow_ms)])


func _crystal_mist() -> void:
	var g := GameState1B.new()
	var p := g.planet
	t.check(p.qa_seek(PlanetState.KIND_MIST, PlanetState.PHASE_FORECAST, 0, 400), "a crystal mist exists in the seeded schedule", str(p.seg_idx))
	t.check(not p.mist_active() and p.mist_site() != Vector3.INF, "forecast: site known, nothing to take yet")
	p.qa_seek(PlanetState.KIND_MIST, PlanetState.PHASE_ACTIVE, 1000)
	t.check(p.mist_active(), "active: the discovery point is open")
	g.bag.slots = 1
	g.bag.add("ore_violet", 1)
	var r := p.claim_mist(g.bag)
	t.check(not bool(r.ok) and p.mist_active() and g.bag.count("crystal_fragment") == 0, "full bag: nothing taken, the point stays", String(r.get("reason", "")))
	g.bag.stacks.clear()
	r = p.claim_mist(g.bag)
	var want := int(p.mist_rewards().get("crystal_fragment", 0))
	t.check(bool(r.ok) and g.bag.count("crystal_fragment") == want and not p.mist_active(), "claim: rewards land once", str(r))
	r = p.claim_mist(g.bag)
	t.check(not bool(r.ok) and g.bag.count("crystal_fragment") == want, "no second reward from one event")
	var g2 := GameState1B.new()
	g2.planet.restore(JSON.parse_string(JSON.stringify(p.to_dict())))
	t.check(not g2.planet.mist_active() and g2.planet.kind() == PlanetState.KIND_MIST, "reload after the reward: still claimed")
	_steps(p, p.phase_left_ms() + int(p.seg.ending_ms) + 10)
	t.check(p.kind() != PlanetState.KIND_MIST or p.seg_idx != g2.planet.seg_idx, "the event ends with its segment")


func _factory_noise() -> void:
	var g := GameState1B.new()
	for n in g.ind.research_nodes():
		g.ind.research_done[String(n.id)] = true
	for iid in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear",
			"copper_conductor", "motor_unit", "electronic_circuit", "transport_container", "fiber_weave", "bio_polymer",
			"reinforced_glass", "thermal_crystal", "cavern_prism", "industrial_bearing", "ore_cyan", "ore_violet"]:
		g.locker.add(iid, 200)
	var put := func(mid: String, x: float, z: float) -> String:
		var pp := g.ind.snap(mid, Vector3(x, 0, z))
		var r := g.outpost.place_module(mid, pp, 0.0, g.bag, g.locker, "surface")
		g.ind.refresh()
		return String(r.get("id", ""))
	var sm: String = put.call("industrial_smelter", 40, 4)
	g.bag.slots = 0
	g.bag.add("ore_cyan", 8)
	g.bag.add("basalt_core", 4)
	g.ind.deposit_from(sm, g.bag)
	g.ind.tick_ms(500)
	g.planet.refresh_noise()
	t.check(g.ind.machine_status(sm) == "No Power" and g.planet.noisy_cells.is_empty(), "control: on but unpowered = quiet", g.ind.machine_status(sm))
	var gen: String = put.call("biofuel_generator", 43, 4)
	t.check(sm != "" and gen != "", "smelter and generator placed")
	g.locker.add("bio_fuel_cell", 5)
	g.ind.accept(gen, "bio_fuel_cell")
	g.ind.accept(gen, "bio_fuel_cell")
	for i in 20:
		g.ind.tick_ms(500)
		if g.ind.machine_status(sm) == "Working":
			break
	g.planet.tick_ms(1000)
	t.check(g.ind.machine_status(sm) in ["Working", "Low Power"] and not g.planet.noisy_cells.is_empty(), "a working machine makes noise", g.ind.machine_status(sm))
	t.check(g.planet.noise_source_near(Vector3(42, 0, 7)) != Vector3.INF and g.planet.noise_source_near(Vector3(70, 0, 30)) == Vector3.INF, "near = noisy, far = quiet")
	g.ind.ent[sm].enabled = false
	g.ind.tick_ms(300)
	g.planet.tick_ms(1000)
	t.check(g.ind.machine_status(sm) == "Disabled" and g.planet.noise_source_near(Vector3(42, 0, 7)) == Vector3.INF, "turned off: the noise stops at the next refresh", g.ind.machine_status(sm))


func _strict_restore() -> void:
	var p := GameState1B.new().planet
	_steps(p, 200000)
	var good: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var cases := {
		"fractional world_ms": func(d): d.world_ms = float(d.world_ms) + 0.5,
		"unknown key": func(d): d["storm"] = 1,
		"missing key": func(d): d.erase("hints"),
		"segment after clock": func(d): d.seg_start_ms = int(d.world_ms) + 1,
		"clock past its segment": func(d): d.world_ms = int(d.world_ms) + 99999999,
		"unknown hint": func(d): d.hints = ["boo"],
		"rain mark from the future": func(d): d.rained_beds = {"s1": int(d.seg_idx) + 1},
		"negative seed": func(d): d.seed = -3,
		"bad version": func(d): d.version = 2,
	}
	for name in cases:
		var d: Dictionary = good.duplicate(true)
		cases[name].call(d)
		var q := GameState1B.new().planet
		var before := JSON.stringify(q.to_dict())
		t.check(not q.restore(d) and JSON.stringify(q.to_dict()) == before, "rejects %s (state untouched)" % name)
	var q2 := GameState1B.new().planet
	t.check(q2.restore(good) and q2.world_ms == p.world_ms, "accepts the good block")


func _game_state_save() -> void:
	var path := "user://test_saves/planet_4n_unit.json"
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var g := GameState1B.new()
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 7000)
	var svc := SaveService.new(path)
	t.check(svc.save(g), "SaveV3 with planet_4n writes", svc.last_error)
	var raw := JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	t.check(raw.has("planet_4n") and int(raw.planet_4n.world_ms) == g.planet.world_ms, "the block is in the save")
	var g2 := GameState1B.new()
	t.check(svc.load_into(g2) == SaveService.Status.OK and g2.planet.world_ms == g.planet.world_ms and g2.planet.is_raining(), "loads back mid-rain", svc.last_error)
	# Older save without the block: fresh clock, the rest intact.
	raw.erase("planet_4n")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var g3 := GameState1B.new()
	t.check(svc.load_into(g3) == SaveService.Status.OK and g3.planet.world_ms == 0, "a pre-4N SaveV3 loads with a fresh clock", svc.last_error)
	# Corrupt new block: the load is refused, nothing half-applied.
	raw["planet_4n"] = {"version": 1, "seed": 1, "world_ms": 1.5}
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var g4 := GameState1B.new()
	g4.bag.add("battery", 1)
	t.check(svc.load_into(g4) != SaveService.Status.OK and g4.bag.count("battery") == 1, "a corrupt planet_4n block is rejected whole")
	DirAccess.remove_absolute(path)
