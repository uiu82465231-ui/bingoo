extends SceneTree
## Writes the Phase 4N SaveV3 start fixture from the current build's rules (no scene):
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4n.gd -- tests/fixtures/saves/save_v3_4n_web.json
## The explorer stands on the quarry floor west of the Frontier Gate (34.5, 0, 5)
## (static ground: a save on the streamed Frontier floor would be sent back to
## the ship on load), with Lumen following, 1 Clean water in the bag and an
## empty Grow Bed on the Frontier floor just past the gate (the field base;
## the quarry floor itself is not buildable). The planet clock (seed
## 4242) is in the first spore wind's forecast with 12 s left, so the reeds
## already lean when the save loads. All 4 marsh pods are dormant. Used by the
## Web 4N playthrough (walk north across the seam to the marsh, wait for a pod,
## lock on and harvest, back to the bed, plant, water, K, reload).

const START := Vector3(34.5, 0.0, 5.0)
const BED := Vector3(38.6, 0.0, 7.4)


## Extra modes (2nd arg) for the screenshot set (tools/qa/capture_4n_screens.mjs):
##   marsh       — explorer on the marsh west bank (46.2, 0, -21.8), 35 s before the first spore wind
##   factory_on  — loop start + a fed Industrial Smelter on a fuelled Bio-Fuel Generator beside the
##                 Moss Shellback home (43.2, 0, 9.2) in Frontier chunk 0,0
##   factory_off — the same factory without fuel (on but unpowered: the quiet control)
##   growbed     — loop start with 1 pollen in the bag, 10 s before the first alien rain
const SMELTER := Vector3(44.6, 0.0, 11.0)
const GENERATOR := Vector3(47.6, 0.0, 11.0)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture_4n.json"
	var mode := String(args[1]) if args.size() > 1 else "loop"
	var s := GameState1B.new()
	s.location = "planet"
	s.checkpoint_position = START
	s.pet_status = GameState1B.STATUS_FOLLOWING
	s.locker.slots = 0
	var op := s.outpost
	for k in op.module_def("grow_bed").get("cost", {}):
		s.locker.add(String(k), int(op.module_def("grow_bed").cost[k]))
	var r := op.place_module("grow_bed", BED, 0.0, s.bag, s.locker, "surface")
	if not bool(r.ok):
		push_error("fixture: grow bed at %s: %s" % [BED, r.reason])
		quit(1)
		return
	s.locker.stacks.clear()
	s.bag.stacks.clear()
	s.bag.add("water_clean", 1)
	# Planet: first segment (spore wind), 12 s before its active phase.
	var p := s.planet
	var seg := p._make_segment(0, 0)
	var at := int(seg.calm_ms) + int(seg.forecast_ms) - 12000
	if mode == "marsh":
		s.checkpoint_position = Vector3(46.2, 0.0, -21.8)
		at = int(seg.calm_ms) - 15000
	if mode.begins_with("factory"):
		for n in s.ind.research_nodes():
			s.ind.research_done[String(n.id)] = true
		for mid in ["industrial_smelter", "biofuel_generator"]:
			for k in op.module_def(mid).get("cost", {}):
				s.locker.add(String(k), int(op.module_def(mid).cost[k]))
		var sm := op.place_module("industrial_smelter", s.ind.snap("industrial_smelter", SMELTER), 0.0, s.bag, s.locker, "surface")
		var ge := op.place_module("biofuel_generator", s.ind.snap("biofuel_generator", GENERATOR), 0.0, s.bag, s.locker, "surface")
		if not bool(sm.ok) or not bool(ge.ok):
			push_error("fixture: factory %s / %s" % [sm.get("reason", ""), ge.get("reason", "")])
			quit(1)
			return
		s.locker.stacks.clear()
		s.ind.refresh()
		var e: Dictionary = s.ind.ent[String(sm.id)]
		e.inb["ore_cyan"] = 40
		e.inb["basalt_core"] = 20
		if mode == "factory_on":
			for i in 8:
				s.ind.accept(String(ge.id), "bio_fuel_cell")
		at = int(seg.calm_ms) - 30000   # calm: only the machine moves the animals
	var ok := p.restore({"version": 1, "seed": p.world_seed, "world_ms": at, "seg_idx": 0, "seg_start_ms": 0,
		"rained_beds": {}, "mist_claimed": [], "hints": []})
	if not ok or (mode == "loop" and p.phase() != PlanetState.PHASE_FORECAST):
		push_error("fixture: planet start state")
		quit(1)
		return
	if mode == "growbed":
		s.bag.add("wetland_pollen", 1)
		p.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_FORECAST, int(p.cfg("rain", {}).get("forecast_ms", 20000)) - 10000)
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(body, "\t"))
	f.close()
	var probe := GameState1B.new()
	var perr := probe.load_dict(JSON.parse_string(FileAccess.get_file_as_string(out)))
	print("fixture 4n written: %s (bed %s, planet %s %s, reload errors: %s)" % [out, String(r.id), p.kind(), p.phase(), str(perr)])
	quit(0 if perr.is_empty() else 1)
