extends SceneTree
## Writes the Phase 4M SaveV3 fixture from the current build's rules (no scene):
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4m.gd -- tests/fixtures/saves/save_v3_4m_web.json
## A mid-game factory south of the landing: Logistics I/II, Power I, Industrial
## Production II and Robotics I researched; a crusher line (storage -> inserter
## -> belts -> Ore Crusher -> belt -> storage) on a pole with a fuelled Bio-Fuel
## Generator and a battery; a Research Station (with Bio-Tech I materials)
## on a charged Power Unit; a Cargo Drone Station with a Light Cargo Drone
## routed output storage -> a second storage. 12 Cyan Ore and 2 fuel cells
## in the bag. Used by the Web 4M playthrough and the QA saves section.

const ORIGIN := Vector3(7, 0, 20)
const PARTS := [
	["industrial_storage", 0.0, 0.0],
	["inserter_basic", 1.5, 0.5],
	["conveyor_basic", 2.5, 0.5],
	["conveyor_basic", 3.5, 0.5],
	["conveyor_basic", 4.5, 0.5],
	["ore_crusher", 6.0, 0.0],
	["conveyor_basic", 7.5, 0.5],
	["industrial_storage", 9.0, 0.0],
	["power_pole", 5.5, 2.5],
	["biofuel_generator", 6.0, 4.0],
	["industrial_battery", 8.5, 3.5],
	["research_station", 1.0, 5.0],
	["power_unit", 1.0, 7.2],
	["cargo_drone_station", 12.0, 4.0],
	["industrial_storage", 13.0, 0.0],
]
const RESEARCHED := ["logistics_1", "power_1", "logistics_2", "industry_2", "robotics_1"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture_4m.json"
	var s := GameState1B.new()
	s.location = "planet"
	s.checkpoint_position = Vector3(6.0, 0.0, 9.4)
	for n in RESEARCHED:
		s.ind.research_done[n] = true
	s.locker.slots = 0
	var op := s.outpost
	var I := s.ind
	var ids := {}
	for e in PARTS:
		var mid := String(e[0])
		var pos := ORIGIN + Vector3(float(e[1]), 0, float(e[2]))
		if I.is_industrial(mid):
			pos = I.snap(mid, pos)
		for k in op.module_def(mid).get("cost", {}):
			s.locker.add(String(k), int(op.module_def(mid).cost[k]))
		for n in s.comp.reg.nests():
			var np = n.get("position")
			if np is Array and Vector2(pos.x - float(np[0]), pos.z - float(np[2])).length() < 1.8:
				push_error("fixture: %s on top of nest %s" % [mid, String(n.nest_id)])
				quit(1)
				return
		var r := op.place_module(mid, pos, 0.0, s.bag, s.locker, "surface")
		if not bool(r.ok):
			push_error("fixture: %s at %s: %s" % [mid, pos, r.reason])
			quit(1)
			return
		ids["%s@%s" % [mid, str(e[1])]] = String(r.id)
	s.locker.stacks.clear()
	I.refresh()
	# The factory stands on Seeded Frontier ground south of the landing's SouthEdge fence (z 18.5..19). The save marks the
	# Frontier chunks under it as discovered, so the real Frontier floor loads and the explorer can legitimately stand
	# on the factory side. Spawn 1.6 m west of the input storage's centre, inside its 2.4 m interact range with a clear
	# line of sight. (4W-05A: [E] no longer reaches through the fence, so the old spawn north of the fence cannot work.)
	s.frontier.ensure_seed()
	for ck in [Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(-2, 0)]:
		s.frontier.mark_discovered(ck.x, ck.y)
	s.checkpoint_position = (op.structures[ids["industrial_storage@0.0"]].position as Vector3) + Vector3(-1.6, 0.0, 0.0)
	op.structures[ids["power_unit@1.0"]].power_ms = 900000
	var gen := String(ids["biofuel_generator@6.0"])
	for i in 4:
		I.accept(gen, "bio_fuel_cell")
	var rs := String(ids["research_station@1.0"])
	var bio := I.research_node("bio_tech_1")
	for k in bio.cost:
		(I.ent[rs].inv as Inventory).add(String(k), int(bio.cost[k]))
	var stn := String(ids["cargo_drone_station@12.0"])
	var tmp := Inventory.new(s.db, 0)
	tmp.add("light_cargo_drone", 1)
	var err := I.air.register(stn, tmp)
	var did := String(I.air.drones.keys()[0]) if err == "" else ""
	var err2 := I.air.set_route(did, String(ids["industrial_storage@9.0"]), String(ids["industrial_storage@13.0"]), "crystal_fragment") if did != "" else "no drone"
	if err != "" or err2 != "":
		push_error("fixture: drone %s / %s" % [err, err2])
		quit(1)
		return
	s.bag.stacks.clear()
	s.bag.add("ore_cyan", 12)
	s.bag.add("bio_fuel_cell", 2)
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(body, "\t"))
	f.close()
	var probe := GameState1B.new()
	var perr := probe.load_dict(JSON.parse_string(FileAccess.get_file_as_string(out)))
	print("fixture 4m written: %s (%d buildings, reload errors: %s)" % [out, I.ent.size(), str(perr)])
	quit(0 if perr.is_empty() else 1)
