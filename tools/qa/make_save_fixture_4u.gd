extends SceneTree
## Writes the Phase 4U Web fixture (tests/fixtures/saves/save_v3_4u_start.json) from the current
## build's rules (no scene):
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4u.gd -- tests/fixtures/saves/save_v3_4u_start.json
## A new game in the ship (spawn, location "ship"), Rescue Lumen claimed, Cargo Expansion (5-slot bag), Frontier seed 40291 fixed
## (so the moss clearing at (58-63, 15-17) and the wetland pond at (57, 8) exist), a long calm daytime
## stretch. Phase 4U adds: two Exploration Beacons already built (A by the landing (6, 0, 17), B in the
## Frontier road (52, 0, 5)) but NOT activated (QA-K activates them with real E), and the L-1 Soft Sediment wall
## recorded as excavated (so the Mistfall Grotto walk fits in one Web run; excavation itself is covered headless).

const START := Vector3(0.0, 0.45, 15.3)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture_4u.json"
	var s := GameState1B.new()
	s.location = "ship"
	s.checkpoint_position = START
	s.frontier.ensure_seed(40291)
	# Cargo Expansion (5-slot bag), as in the 4O loop fixture: with 3 slots the cave seam reward does
	# not fit after the clearing cache and stays pending (partial pickup is covered headless).
	s.outpost.apply_cargo_expansion(s.bag)
	var prog: Array = []
	for o in s.quests.def("main_01_rescue_lumen").objectives:
		prog.append(int(o.get("count", 1)))
	s.quests.records["main_01_rescue_lumen"] = {"status": QuestState.CLAIMED, "progress": prog, "done": 1, "cooldown_ms": 0}
	for pos in [Vector3(6.0, 0.0, 17.0), Vector3(52.0, 0.0, 5.0)]:
		s.locker.add("ore_violet", 1)
		s.locker.add("crystal_fragment", 1)
		var r: Dictionary = s.s4s.place_utility("exploration_beacon", pos, "surface", s.bag, s.locker)
		if not bool(r.ok):
			push_error("fixture 4u: beacon not placed: %s" % str(r))
			quit(1)
			return
	s.ug.ensure_seed(40291)
	s.ug.destroyed_walls["w_l1_east_sed"] = true
	var p := s.planet
	var day := p.day_ms()
	var seg: Dictionary = p.seg
	var ok := false
	for i in 2000:
		var start := int(seg.start_ms)
		var f := float(posmod(start, day)) / float(day)
		if int(seg.calm_ms) >= 90000 and f > 0.12 and f < 0.4:
			p.seg = seg
			p.seg_idx = int(seg.idx)
			p.seg_start_ms = start
			p.world_ms = start
			p._apply_views()
			ok = true
			break
		seg = p._make_segment(int(seg.idx) + 1, int(seg.start_ms) + int(seg.total_ms))
	if not ok:
		push_error("fixture 4u: no calm daytime")
		quit(1)
		return
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var fh := FileAccess.open(out, FileAccess.WRITE)
	fh.store_string(JSON.stringify(body, "\t"))
	fh.close()
	var probe := GameState1B.new()
	var errs := probe.load_dict(JSON.parse_string(FileAccess.get_file_as_string(out)))
	print("fixture 4u written: %s, reload errors: %s" % [out, str(errs)])
	quit(0 if errs.is_empty() else 1)
