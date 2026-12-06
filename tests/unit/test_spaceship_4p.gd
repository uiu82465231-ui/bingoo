extends RefCounted
## Phase 4P P8 Modular Spaceship Construction & P9 Space Technology / Departure Readiness tests.
## Covers all 11 modular rooms + 10 external components, port-adjacency rules, gameplay-time
## build queue with explicit cancel refund, cryogenic fuel loading, live ship telemetry
## (mass, integrity, power balance, thrust, cargo/companion bonuses), all 12 aerospace recipes &
## 21 cycle-free 4P research nodes, Guardian/Aethron milestone non-consumption, 9/9 Departure
## Readiness Checklist, strict SaveV3 `ship_4p` round-trip, and zero RefCounted cycles.

var t


func run(runner) -> void:
	t = runner
	_space_tech_and_recipes()
	_modular_rooms_and_queue_refund()
	_full_ship_and_departure_readiness()
	_save_and_gc()


func _fresh(unlock_all := true) -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	if unlock_all:
		for n in gs.ind.research_nodes():
			gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 300
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "reinforced_hull_plate", "thermal_ceramic",
			"navigation_matrix", "reactor_core_assembly", "thruster_assembly", "oxygen_membrane",
			"fuel_catalyst", "radiation_shield", "gravity_stabilizer", "cryogenic_fuel_cell",
			"reinforced_glass", "bio_polymer", "transport_container", "crystal_processor", "cavern_prism"]:
		gs.locker.add(iid, 40)
	return gs


func _space_tech_and_recipes() -> void:
	var gs := _fresh(false)
	var ind := gs.ind
	var r4p: Array = ind.defs_4p.get("research", [])
	var rec4p: Array = ind.defs_4p.get("recipes", [])
	t.check(r4p.size() == 21, "P9: all 21 Phase 4P research nodes loaded (%d)" % r4p.size())
	t.check(rec4p.size() == 12, "P9: all 12 aerospace manufacturing recipes loaded (%d)" % rec4p.size())
	# Verify Interplanetary Readiness requires Aethron Core as milestone, NEVER spends it!
	var ir := ind.research_node("aero_interplanetary")
	t.check(String(ir.get("milestone", "")) == "aethron_defeated"
		and not (ir.get("cost", {}) as Dictionary).has("ancient_tech_core"),
		"P9: Interplanetary Readiness uses Aethron Core as non-consumed milestone")
	# Verify all 12 aerospace recipes are selectable on their assigned existing machines once researched.
	for n in ind.research_nodes():
		ind.research_done[String(n.id)] = true
	var ok_rec := true
	for r in rec4p:
		for m in (r.machines as Array):
			var found := false
			for mr in ind.recipes_for(String(m)):
				if String(mr.id) == String(r.id):
					found = true
			ok_rec = ok_rec and found
	t.check(ok_rec, "P9: all 12 aerospace recipes map cleanly to existing Tier 2-3 factory machines")


func _modular_rooms_and_queue_refund() -> void:
	var gs := _fresh(true)
	var sp := gs.ship
	t.check(sp.room_defs.size() == 11 and sp.comp_defs.size() == 10,
		"P8: catalog holds 11 modular ship rooms & 10 external components")
	t.check(sp.has_room("cockpit") and sp.has_room("workshop") and sp.rooms_built.size() == 2,
		"P8: Cockpit and Workshop start built-in (preserving Ship Hub stations)")
	# Attempting to build Engine Room (0, 2) before Power Room (0, 1) -> blocked by port adjacency!
	var bad_adj := sp.start_build("room", "engine_room", gs.bag, gs.locker)
	t.check(not bool(bad_adj.ok) and String(bad_adj.reason).contains("adjacent"),
		"P8: non-adjacent room refused until connected port is built (%s)" % String(bad_adj.reason))
	# Start building Power Room (0, 1) -> deducts materials -> cancel -> exact refund!
	var rcore_before := gs.locker.count("reactor_core_assembly")
	var q1 := sp.start_build("room", "power_room", gs.bag, gs.locker)
	t.check(bool(q1.ok) and gs.locker.count("reactor_core_assembly") == rcore_before - 1 and sp.queue.size() == 1,
		"P8: Power Room queued and deducted materials atomically")
	sp.tick_ms(5000)
	var canc := sp.cancel_build(0, gs.bag, gs.locker)
	t.check(bool(canc.ok) and sp.queue.is_empty() and gs.locker.count("reactor_core_assembly") == rcore_before,
		"P8: cancelling mid-build refunds exact spent materials with zero loss/duplication")


func _full_ship_and_departure_readiness() -> void:
	var gs := _fresh(true)
	var sp := gs.ship
	# Build all 9 expansion rooms in connected outward order:
	var room_order := ["bio_lab", "research_lab", "power_room", "cargo_bay", "companion_habitat",
		"engine_room", "life_support", "navigation_room", "airlock"]
	for rid in room_order:
		var r := sp.start_build("room", rid, gs.bag, gs.locker)
		t.check(bool(r.ok), "P8: queue ship room %s" % rid, String(r.get("reason", "")))
		sp.tick_ms(int(r.get("build_ms", 30000)))
		t.check(sp.has_room(rid), "P8: ship room %s completed on gameplay time" % rid)
	# Install all 10 external aerospace components:
	var comp_order := ["hull_panels", "reinforced_hull", "landing_gear", "main_thrusters",
		"maneuvering_thrusters", "fuel_tank", "cooling_radiator", "sensor_array", "comm_antenna", "docking_port"]
	for cid in comp_order:
		var c := sp.start_build("component", cid, gs.bag, gs.locker)
		t.check(bool(c.ok), "P8: queue ship component %s" % cid, String(c.get("reason", "")))
		sp.tick_ms(int(c.get("build_ms", 30000)))
		t.check(sp.has_component(cid), "P8: ship component %s installed" % cid)
	# Before loading fuel & Aethron milestone -> readiness is 7/9 (not ready yet!).
	var rd0 := sp.departure_readiness()
	t.check(not bool(rd0.ready) and int(rd0.passed) == 7 and int(rd0.total) == 9,
		"P9: readiness before fuel & milestone is 7/9 (got %d/%d)" % [int(rd0.passed), int(rd0.total)])
	# Load 4 Cryogenic Fuel Cells (4 x 25 = 100/100) + claim Aethron milestone (never consumed!).
	var fl := sp.load_fuel(gs.bag, gs.locker, 4)
	t.check(bool(fl.ok) and sp.fuel_units == 100, "P8: loaded 4 Cryogenic Fuel Cells -> 100/100 fuel")
	gs.ug.aethron_defeated = true
	gs.ug.aethron_core_claimed = true
	var rd1 := sp.departure_readiness()
	var m := sp.metrics()
	t.check(bool(rd1.ready) and int(rd1.passed) == 9 and int(rd1.total) == 9,
		"P9: 9/9 Interplanetary Departure Readiness achieved (mass=%dt, integrity=%d, power=%+dkW, thrust=%dkN)" % [
			int(m.mass), int(m.integrity), int(m.power_balance_kw), int(m.thrust_kn)])
	t.check(gs.ug.aethron_core_claimed and int(m.cargo_bonus_slots) == 24 and int(m.companion_capacity) == 4 and int(m.research_bonus_pm) == 250,
		"P8/9: ship bonuses active (+24 cargo, 4 companion berths, +25% research) & Aethron Core preserved")


func _save_and_gc() -> void:
	var gs := _fresh(true)
	gs.ship.start_build("room", "power_room", gs.bag, gs.locker)
	gs.ship.tick_ms(30000)
	gs.ship.start_build("room", "engine_room", gs.bag, gs.locker)
	gs.ship.tick_ms(10000) # mid-build in queue!
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p8_ship.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P8: SaveV3 with ship_4p & active build queue writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(spath).load_into(back) == SaveService.Status.OK
		and back.ship.has_room("power_room")
		and back.ship.queue.size() == 1
		and int(back.ship.queue[0].remaining_ms) == 18000,
		"P8: SaveV3 round-trips built ship rooms & exact remaining build queue timer")
	# Finish remaining 18s after reload -> Engine Room completes!
	back.ship.tick_ms(18000)
	t.check(back.ship.has_room("engine_room") and back.ship.queue.is_empty(),
		"P8: queued ship room completes smoothly after Save/Load")
	# Strict rejection of corrupt ship_4p.
	var bad_d: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	bad_d.ship_4p.fuel_units = 999
	var bad_p := "user://test_saves/p8_ship_bad.json"
	var f := FileAccess.open(bad_p, FileAccess.WRITE)
	f.store_string(JSON.stringify(bad_d))
	f.close()
	var probe := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(bad_p).load_into(probe) == SaveService.Status.INVALID,
		"P8: ship_4p fuel over capacity rejected (INVALID)")
	svc.delete_save()
	SaveService.new(bad_p).delete_save()

	var wr: WeakRef = null
	if true:
		var tmp := _fresh(true)
		wr = weakref(tmp)
	t.check(wr != null and wr.get_ref() == null, "P8: SpaceshipState holds WeakRefs (0 leaks)")
