extends SceneTree
## Writes the Phase 4O SaveV3 Web fixtures from the current build's rules (no scene):
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4o.gd -- tests/fixtures/saves/save_v3_4o_loop.json loop
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4o.gd -- tests/fixtures/saves/save_v3_4o_defense.json defense
## loop    — the start of the civilization loop: explorer on the quarry floor west of the Frontier
##           Gate (34.5, 0, 5) (static ground), Rescue Lumen claimed, 40 Star Credits, Cargo Expansion (5-slot bag), 3 Alien wood
##           (the 4th is cut on the way, from the tree at (39.7, 0, 8.8)), Frontier seed 40291,
##           a long calm morning (Elder Thal at work, nobody sheltering).
## defense — late game: main steps 1-10 claimed, The Ashen Threat accepted, Ashen standing
##           Neutral (so the post-Archive raid rule stays quiet), every settlement found; on the landing a charged Power Unit, in the
##           locker the materials for one Pulse Turret, 2 ammo packs in the bag. Building the
##           turret starts the raid (DefenseState.raid_due).
## Both are used by tests/web/web_playthrough_4o.mjs (QA-J); every action there is a key or a click.

const START := Vector3(34.5, 0.0, 5.0)
const BASE := Vector3(5.0, 0.0, 8.0)


func _claim(s: GameState1B, qid: String) -> void:
	var prog: Array = []
	for o in s.quests.def(qid).objectives:
		prog.append(int(o.get("count", 1)))
	s.quests.records[qid] = {"status": QuestState.CLAIMED, "progress": prog, "done": 1, "cooldown_ms": 0}


## A day fraction inside a calm stretch with at least `room_ms` of calm left.
func _calm_morning(p: PlanetState, frac: float, room_ms: int) -> bool:
	# Daytime start inside the longest calm stretch found: a "calm" kind segment counts whole,
	# any other kind only for its calm lead-in. room_ms is the minimum calm time we need left.
	var day := p.day_ms()
	var s: Dictionary = p.seg
	for i in 2000:
		var calm_len := int(s.total_ms) if String(s.kind) == PlanetState.KIND_CALM else int(s.calm_ms)
		var start := int(s.start_ms)
		var f := float(posmod(start, day)) / float(day)
		if calm_len >= room_ms and f >= frac - 0.12 and f <= frac + 0.12:
			p.seg = s
			p.seg_idx = int(s.idx)
			p.seg_start_ms = start
			p.world_ms = start
			p._apply_views()
			return true
		s = p._make_segment(int(s.idx) + 1, start + int(s.total_ms))
	return false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture_4o.json"
	var mode := String(args[1]) if args.size() > 1 else "loop"
	var s := GameState1B.new()
	s.location = "planet"
	s.pet_status = GameState1B.STATUS_FOLLOWING
	s.frontier.ensure_seed(40291)
	s.bag.stacks.clear()
	s.locker.stacks.clear()
	_claim(s, "main_01_rescue_lumen")
	var note := ""
	if mode == "loop":
		s.checkpoint_position = START
		# By the Frontier the explorer has the outpost Cargo Expansion (5-slot bag); with 3 slots the
		# bought ration + the defender's loot leave no room for the chest (the game refuses, as it should).
		s.outpost.apply_cargo_expansion(s.bag)
		s.bag.add("alien_wood", 3)
		if not _calm_morning(s.planet, 0.22, 90000):
			push_error("fixture: no calm morning")
			quit(1)
			return
		note = "loop"
	else:
		s.checkpoint_position = BASE
		for qid in s.quests.ids_in("main"):
			if int(s.quests.def(qid).get("step", 99)) <= 10:
				_claim(s, String(qid))
		s.quests.records["main_11_ashen_threat"] = {"status": QuestState.ACCEPTED, "progress": [0, 0], "done": 0, "cooldown_ms": 0}
		for sid in s.civ.cdb.settlements():
			s.civ.discover(String(sid))
		s.civ.add_rep("ashen", 0 - s.civ.reputation("ashen"))   # Neutral: only the turret (Ashen Threat) schedules the raid
		s.market.add_credits(260)
		var op := s.outpost
		var pu_at := Vector3.INF
		for ring in 12:
			for k in 16:
				var c := BASE + Vector3(2.4, 0, 0) + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (0.8 * ring)
				if pu_at == Vector3.INF and bool(op.validate_placement("power_unit", c, 0.0).ok):
					pu_at = c
		for k in op.module_def("power_unit").get("cost", {}):
			s.locker.add(String(k), int(op.module_def("power_unit").cost[k]))
		var r := op.place_module("power_unit", pu_at, 0.0, s.bag, s.locker, "surface")
		if not bool(r.ok):
			push_error("fixture: power unit at %s: %s" % [pu_at, r.get("reason", "")])
			quit(1)
			return
		op.structures[String(r.id)].power_ms = 170000
		s.locker.stacks.clear()
		for k in op.module_def("defense_turret").get("cost", {}):
			s.locker.add(String(k), int(op.module_def("defense_turret").cost[k]))
		s.bag.add("turret_ammo", 2)
		if not _calm_morning(s.planet, 0.30, 90000):
			push_error("fixture: no calm morning")
			quit(1)
			return
		note = "defense (power unit %s at %s)" % [String(r.id), str(pu_at)]
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(body, "\t"))
	f.close()
	var probe := GameState1B.new()
	var perr := probe.load_dict(JSON.parse_string(FileAccess.get_file_as_string(out)))
	print("fixture 4o written: %s %s, reload errors: %s" % [out, note, str(perr)])
	quit(0 if perr.is_empty() else 1)
