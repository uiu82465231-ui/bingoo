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


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture_4n.json"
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
	var ok := p.restore({"version": 1, "seed": p.world_seed, "world_ms": at, "seg_idx": 0, "seg_start_ms": 0,
		"rained_beds": {}, "mist_claimed": [], "hints": []})
	if not ok or p.phase() != PlanetState.PHASE_FORECAST:
		push_error("fixture: planet start state")
		quit(1)
		return
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(body, "\t"))
	f.close()
	var probe := GameState1B.new()
	var perr := probe.load_dict(JSON.parse_string(FileAccess.get_file_as_string(out)))
	print("fixture 4n written: %s (bed %s, planet %s %s, reload errors: %s)" % [out, String(r.id), p.kind(), p.phase(), str(perr)])
	quit(0 if perr.is_empty() else 1)
