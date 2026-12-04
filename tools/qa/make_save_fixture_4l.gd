extends SceneTree
## Writes a SaveV3 fixture from the CURRENT build's rules (no scene).
##   godot --headless --path . -s res://tools/qa/make_save_fixture_4l.gd -- <out.json> [4l|4l2]
## "4l"  : roster, active companion, an egg, incubator (works on the 4L build 3a6356d).
## "4l2" : adds habitats, a feeding station, jobs, a saddled Terra Shellback
##         (needs the 4L-II build). Used by tests and the Web 4L-II playthrough.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://test_saves/fixture.json"
	var mode := String(args[1]) if args.size() > 1 else "4l"
	var s := GameState1B.new()
	s.location = "planet"
	s.checkpoint_position = Vector3(6.0, 0.0, 9.4)
	s.bag.add("lumina_sap", 4)
	var c := s.comp
	var a := c.create_instance("moss_shellback", "captured")
	c.find(a).level = 9
	c.find(a).bond = 40
	var b := c.create_instance("hollow_grazer", "tamed")
	c.find(b).level = 7
	c.eggs.append(c._new_egg("moss_shellback", "nest"))
	c.discover("prism_crawler", "scanned")
	c.set_active(a, false)
	if mode == "4l2":
		var op := s.outpost
		var built := {}
		for pair in [["creature_habitat", Vector3(4.0, 0, 8.2)], ["field_storage", Vector3(8.5, 0, 7.6)], ["feeding_station", Vector3(2.6, 0, 5.6)],
				["alloy_furnace", Vector3(8.5, 0, 9.2)], ["power_unit", Vector3(10.4, 0, 7.6)], ["companion_rest_pad", Vector3(4.6, 0, 4.2)]]:
			var mid := String(pair[0])
			var pos: Vector3 = pair[1]
			var v := op.validate_placement(mid, pos, 0.0)
			for n in s.comp.reg.nests():
				var np = n.get("position")
				if np is Array and Vector2(pos.x - float(np[0]), pos.z - float(np[2])).length() < 1.8:
					v = {"ok": false, "reason": "on top of nest %s" % String(n.nest_id)}
			if not bool(v.ok):
				push_error("fixture: %s at %s: %s" % [mid, pos, v.reason])
				quit(1)
				return
			var sid := "op_%d" % op.next_id
			op.next_id += 1
			op.structures[sid] = op._make_structure(sid, mid, pos, 0.0, "surface")
			built[mid] = sid
		op.structures[built.power_unit].power_ms = 900000
		var me := c.find(a)
		me.evolution_branch = "worker"
		me.evolution_stage = 1
		me.saddle = "riding_saddle"
		var m2 := c.create_instance("moss_shellback", "captured")
		c.find(m2).evolution_branch = "worker"
		c.find(m2).evolution_stage = 1
		c.find(m2).level = 10
		s.compx.apply_module_effects()
		s.compx.assign_habitat(m2, built.creature_habitat)
		s.compx.assign_habitat(b, built.creature_habitat)
		s.compx.assign_job(m2, "miner")
		s.compx.assign_job(b, "transporter")
		s.compx._rec(built.feeding_station).food.add("lumina_sap", 10)
	var body := SaveService.new("user://test_saves/unused.json").snapshot(s)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(body, "\t"))
	f.close()
	print("fixture %s written: %s" % [mode, out])
	quit(0)
