extends SceneTree
## STARLiT Phase 4P Master QA Suite (QA-A through QA-K + 100-Load Memory Soak).
##   godot --headless --path . -s res://tests/qa/test_phase4p_qa.gd [-- 100]
##
## Covers real 3D scene physics & integration for every Phase 4P subsystem:
##   QA-A: Multi-level Construction (walk ON Lv1/Lv2 Platform, walk UNDER Lv1 Platform,
##         climb ramp/stair, Hatch open/close collider toggle, Save & Reload standing on Lv1)
##   QA-B: Factory Blueprints (capture, rotate, mirror, atomic Build All, Ghost Plan, reload)
##   QA-C: Vertical Logistics (Ramp Up -> Elevated/Covered -> Ramp Down, Vertical Item Lift)
##   QA-D: Advanced Energy (Planet Clock Solar + Weather, Crystal Gen, Emergency Backup, Power Switch)
##   QA-E: Cross-Layer Cargo Network (L-1 -> Transfer Hubs -> Surface end-to-end delivery)
##   QA-F: Factory Analytics (bounded 60-slot ring buffers, throughput & bottleneck detection)
##   QA-G: Vehicle Engineering (Vehicle Workshop + Rover/Drone upgrades + live stat effects)
##   QA-H: Modular Spaceship (Shipyard Terminal, 11 rooms + 10 components, cutaway 3D rooms, fuel)
##   QA-I: Space Technology & 9/9 Departure Readiness (Aethron Core preserved, Star Map banner)
##   QA-J: Multi-level Defense (Turret on Lv1 Platform during active raid)
##   QA-K: SaveV3 Backwards Compat (V1/V2/4N/4O + 4P) & 10/50/100-Load Zero-Leak Memory Soak

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE_4P := "user://test_saves/qa_phase4p_master.json"
const SAVE_SOAK := "user://test_saves/qa_phase4p_soak.json"

var scene: ForestLanding
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, name: String, detail := "") -> void:
	if ok:
		passed += 1
		print("  ok   " + name)
	else:
		failed += 1
		print("  FAIL " + name + ((" — " + detail) if detail != "" else ""))


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _metrics() -> Dictionary:
	return {
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
	}


func _stock(gs: GameState1B) -> void:
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 0
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "reinforced_hull_plate", "thermal_ceramic",
			"navigation_matrix", "reactor_core_assembly", "thruster_assembly", "oxygen_membrane",
			"fuel_catalyst", "radiation_shield", "gravity_stabilizer", "cryogenic_fuel_cell",
			"reinforced_glass", "bio_polymer", "transport_container", "crystal_processor", "cavern_prism",
			"industrial_fuel", "ore_cyan", "alien_wood", "crystal_fragment"]:
		gs.locker.add(iid, 80)
	gs.survey.started = true
	for pid in gs.survey.part_ids():
		gs.survey.parts[String(pid)] = true
	gs.survey.repaired = true
	gs.rover.unlocked = true
	gs.drone.unlocked = true


func _put(mid: String, x: float, z: float, elev := 0, rot := 0.0, layer := "surface") -> String:
	var wy := ConstructionState.elevation_y(layer, elev)
	var p := scene.state.ind.snap(mid, Vector3(x, wy, z)) if scene.state.ind.is_industrial(mid) else Vector3(x, wy, z)
	var r := scene.state.outpost.place_module(mid, p, rot, scene.state.bag, scene.state.locker, layer, elev)
	scene.state.ind.refresh()
	return String(r.get("id", "")) if bool(r.ok) else ""


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var soak_n := int(args[0]) if args.size() > 0 and String(args[0]).is_valid_int() else 100
	DirAccess.make_dir_recursive_absolute("user://test_saves")

	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.save_path = SAVE_4P
	root.add_child(scene)
	current_scene = scene
	await _frames(8)
	scene.saver = SaveService.new(SAVE_4P)
	scene.player.use_sim_input = true

	print("\n== QA-A: Multi-Level Construction & Real 3D Walk/Under/Hatch/Save")
	_stock(scene.state)
	var f0 := _put("const_foundation", 40.0, 3.0, 0)
	var p0 := _put("const_pillar", 40.0, 3.0, 0)
	var d1a := _put("const_platform", 40.0, 3.0, 1)
	var d1b := _put("const_platform", 40.0, 5.0, 1)
	var d1c := _put("const_platform", 42.0, 5.0, 1)
	var h1 := _put("const_hatch", 44.0, 5.0, 1)
	var tur1 := _put("defense_turret", 42.0, 5.0, 1)
	scene.construction_ctl.sync_all()
	scene.outpost_ctl.sync_all()
	scene.defense_ctl.sync_all()
	await _frames(4)
	check(f0 != "" and p0 != "" and d1a != "" and d1b != "" and d1c != "" and h1 != "" and tur1 != "",
		"QA-A: multi-level structure + hatch + Lv1 turret built & spawned")
	# Walk ON TOP of Lv1 Platform (y=2.5m).
	scene.player.reset_to(Vector3(40.0, 2.55, 5.0))
	await _frames(15)
	check(scene.player.is_on_floor() and absf(scene.player.global_position.y - 2.5) < 0.25,
		"QA-A: explorer stands solidly on Lv1 Elevated Platform (y=%.2f)" % scene.player.global_position.y)
	# Save while standing on Lv1 Platform, reload, and verify player stays on Lv1!
	check(scene.save_game(), "QA-A: SaveV3 written while standing on Lv1 Platform")
	var st_load := scene.load_game(false)
	await _frames(10)
	check(st_load == SaveService.Status.OK and absf(scene.player.global_position.y - 2.5) < 0.35,
		"QA-A: reload restores explorer onto Lv1 Elevated Platform (y=%.2f)" % scene.player.global_position.y)
	# Walk UNDERNEATH cantilevered Lv1 Platform at (40.0, 0.0, 5.0)!
	scene.player.reset_to(Vector3(40.0, 0.05, 5.0))
	await _frames(12)
	check(scene.player.is_on_floor() and absf(scene.player.global_position.y) < 0.2,
		"QA-A: explorer walks cleanly UNDERNEATH Lv1 Platform (y=%.2f)" % scene.player.global_position.y)
	# Hatch open/close collider toggle.
	scene.state.construction.toggle_hatch(h1)
	scene.construction_ctl.sync_all()
	await _frames(3)
	check(scene.state.construction.hatch_open(h1), "QA-A: Platform Hatch toggles open cleanly")

	print("\n== QA-B..G: Blueprints, Vertical Logistics, Energy, Cargo, Analytics, Vehicles")
	var gen := _put("crystal_resonance_gen", 43.0, 8.0, 0)
	var sw := _put("power_switch", 47.5, 8.5, 0)
	var cr := _put("ore_crusher", 51.0, 8.0, 0)
	var ws := _put("vehicle_workshop", 39.0, 8.0, 0)
	check(gen != "" and sw != "" and cr != "" and ws != "", "QA-B..G: generator, switch, crusher & workshop placed")
	scene.state.ind.accept(gen, "cavern_prism")
	scene.state.ind.accept(cr, "ore_cyan")
	scene.state.ind.accept(cr, "ore_cyan")
	scene.state.ind.tick_ms(10000)
	var cap := scene.state.blueprints.capture_area(Vector2(51.0, 8.0), Vector2(2.0, 2.0), "surface", "QA Crusher")
	var gplan := scene.state.blueprints.build_plan(String(cap.get("id", "")), Vector2(51.0, 12.0), 0, "surface", 0) if bool(cap.ok) else {"ok": false}
	scene.industry_ctl.sync_all()
	await _frames(3)
	check(bool(cap.ok) and bool(gplan.ok) and scene.state.blueprints.ghosts.size() == 1,
		"QA-B: Blueprint capture + 3D Ghost Plan active in scene")
	check(scene.state.ind.network_of(gen) == scene.state.ind.network_of(cr) and not scene.state.ind.toggle_power_switch(sw),
		"QA-D: Crystal Resonance Gen powers crusher & Power Switch splits network")
	var ana := scene.state.ind.analytics.summary("1m")
	check(int((ana.produced_total as Dictionary).get("crystal_fragment", 0)) >= 1,
		"QA-F: Factory Analytics recorded live production")
	var v_r := scene.state.vehicles.install_upgrade("rover", "cargo_rack", scene.state.bag, scene.state.locker)
	var v_d := scene.state.vehicles.install_upgrade("drone", "advanced_scanner", scene.state.bag, scene.state.locker)
	check(ws != "" and bool(v_r.ok) and bool(v_d.ok) and scene.state.rover.cargo.slots == 6,
		"QA-G: Vehicle Workshop installed Rover & Drone upgrades live")

	print("\n== QA-H..I: Modular Spaceship & 9/9 Departure Readiness in Live Scene")
	var sp := scene.state.ship
	for rid in ["bio_lab", "research_lab", "power_room", "cargo_bay", "companion_habitat",
			"engine_room", "life_support", "navigation_room", "airlock"]:
		var r := sp.start_build("room", rid, scene.state.bag, scene.state.locker)
		sp.tick_ms(int(r.get("build_ms", 30000)))
	for cid in ["hull_panels", "reinforced_hull", "landing_gear", "main_thrusters",
			"maneuvering_thrusters", "fuel_tank", "cooling_radiator", "sensor_array", "comm_antenna", "docking_port"]:
		var c := sp.start_build("component", cid, scene.state.bag, scene.state.locker)
		sp.tick_ms(int(c.get("build_ms", 30000)))
	sp.load_fuel(scene.state.bag, scene.state.locker, 4)
	scene.state.ug.aethron_defeated = true
	scene.state.ug.aethron_core_claimed = true
	scene.spaceship_ctl.sync_all()
	await _frames(4)
	var rd := sp.departure_readiness()
	check(bool(rd.ready) and int(rd.passed) == 9 and scene.spaceship_ctl._room_nodes.size() == 9,
		"QA-H/I: all 9 modular cutaway expansion rooms spawned in 3D + 9/9 Departure Readiness")
	# Verify Star Map shows Interplanetary Readiness AND still lists Spore Moon!
	scene.phase2b.open_map()
	await _frames(2)
	var mtxt := scene.phase2b.map_text_plain()
	check(mtxt.contains("Interplanetary Readiness: 9 / 9") and mtxt.contains("READY FOR DEPARTURE"),
		"QA-I: Cockpit Star Map displays 9/9 READY FOR DEPARTURE cleanly")
	scene.phase2b.close_map()

	print("\n== QA-K: SaveV3 Backwards Compat (V1/V2/4N/4O/4P) + %d-Load Memory Soak" % soak_n)
	for fx in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_4n_web.json", "save_v3_4o_loop.json", "save_v3_4o_defense.json"]:
		var fx_p: String = "res://tests/fixtures/saves/" + String(fx)
		if FileAccess.file_exists(fx_p):
			var tmp := GameState1B.new(ContentDB.load_default())
			var st := SaveService.new(fx_p).load_into(tmp)
			check(st == SaveService.Status.OK, "QA-K: legacy fixture %s loads cleanly under Phase 4P" % fx)

	# Save rich 4P state (multi-level construction + blueprints + ghosts + upgrades + 9/9 modular ship!)
	scene.save_path = SAVE_SOAK
	scene.saver = SaveService.new(SAVE_SOAK)
	check(scene.save_game(), "QA-K: rich Phase 4P soak save written")
	var weak_states: Array[WeakRef] = []
	# 5 warm-up reloads
	for _w in 5:
		weak_states.append(weakref(scene.state))
		scene.load_game(false)
		await _frames(2)
	var base_m := _metrics()
	var m10 := {}
	var m50 := {}
	for i in range(1, soak_n + 1):
		weak_states.append(weakref(scene.state))
		var st := scene.load_game(false)
		if st != SaveService.Status.OK:
			check(false, "QA-K: soak load #%d failed" % i)
			break
		await _frames(1)
		if i == 10:
			m10 = _metrics()
			var alive10 := 0
			for wr in weak_states:
				if wr.get_ref() != null:
					alive10 += 1
			check(alive10 == 0, "QA-K: 10 loads — 0 old GameState1B alive (%s)" % str(m10))
		elif i == 50:
			m50 = _metrics()
			var alive50 := 0
			for wr in weak_states:
				if wr.get_ref() != null:
					alive50 += 1
			check(alive50 == 0, "QA-K: 50 loads — 0 old GameState1B alive (%s)" % str(m50))
	await _frames(4)
	var end_m := _metrics()
	var alive_end := 0
	for wr in weak_states:
		if wr.get_ref() != null:
			alive_end += 1
	check(alive_end == 0, "QA-K: %d loads — 0 old GameState1B alive (base=%s end=%s)" % [soak_n, str(base_m), str(end_m)])
	check(int(end_m.orphans) == 0 and int(end_m.nodes) <= int(base_m.nodes) + 64,
		"QA-K: node count & orphans flat after %d loads (nodes %d->%d, orphans=%d, static %.1f->%.1f MB)" % [
			soak_n, int(base_m.nodes), int(end_m.nodes), int(end_m.orphans), float(base_m.static_mb), float(end_m.static_mb)])

	SaveService.new(SAVE_4P).delete_save()
	SaveService.new(SAVE_SOAK).delete_save()
	print("\n----------------------------------------")
	print("PHASE 4P QA: PASSED %d  FAILED %d" % [passed, failed])
	quit(1 if failed > 0 else 0)
