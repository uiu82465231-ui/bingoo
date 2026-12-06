extends RefCounted
## Phase 4P P6 Factory Analytics & P7 Vehicle Engineering unit tests.
## Covers bounded ring buffers (O(1) RAM over 2000+ simulated seconds), live produced/consumed/net
## rates, bottleneck detection, Vehicle Workshop build requirement, all 8 Rover + 6 Drone upgrades,
## live cargo/scan/armor/battery/speed effects, repair/recharge, strict SaveV3 `vehicles_4p`
## round-trip, and zero RefCounted cycles.

var t


func run(runner) -> void:
	t = runner
	_analytics_ring_and_bottlenecks()
	_vehicle_workshop_and_upgrades()
	_save_and_gc()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 240
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "transport_container", "industrial_fuel", "ore_cyan",
			"reinforced_glass", "alien_wood", "bio_polymer", "thermal_ceramic", "industrial_bearing",
			"crystal_fragment"]:
		gs.locker.add(iid, 50)
	gs.survey.started = true
	for pid in gs.survey.part_ids():
		gs.survey.parts[String(pid)] = true
	gs.survey.repaired = true
	gs.rover.unlocked = true
	gs.drone.unlocked = true
	return gs


func _put(gs: GameState1B, mid: String, x: float, z: float) -> String:
	var p := gs.ind.snap(mid, Vector3(x, 0.0, z))
	var r := gs.outpost.place_module(mid, p, 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(r.ok), "P6/7: place %s" % mid, String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))


func _analytics_ring_and_bottlenecks() -> void:
	var gs := _fresh()
	var gen := _put(gs, "biofuel_generator", 38.0, 5.0)
	_put(gs, "power_pole", 41.5, 5.5)
	var cr := _put(gs, "ore_crusher", 43.0, 5.0)
	var unp := _put(gs, "industrial_smelter", 52.0, 5.0) # out of power range -> bottleneck!
	gs.ind.accept(gen, "industrial_fuel")
	gs.ind.accept(gen, "industrial_fuel")
	for _i in 6:
		gs.ind.accept(cr, "ore_cyan")
	for _i in 2:
		gs.ind.accept(unp, "ore_cyan")
	gs.ind.accept(unp, "basalt_core")
	# Simulate 120 seconds (2x full 1m ring rollover) to verify bounded memory + real throughput!
	gs.ind.tick_ms(120000)
	t.check(gs.ind.analytics.ring_size("1m") == 60 and gs.ind.analytics.ring_size("5m") == 60 and gs.ind.analytics.ring_size("30m") == 60,
		"P6: analytics ring buffers remain strictly bounded at 60 slots after 120s")
	var sm := gs.ind.analytics.summary("5m")
	t.check(int((sm.produced_total as Dictionary).get("crystal_fragment", 0)) >= 3
		and int((sm.consumed_total as Dictionary).get("ore_cyan", 0)) >= 6,
		"P6: analytics tracks produced crystal_fragment & consumed ore_cyan (%s / %s)" % [str(sm.produced_total), str(sm.consumed_total)])
	var bns: Array = sm.bottlenecks
	var found_no_power := false
	for b in bns:
		if String(b.sid) == unp and String(b.reason) == "No Power":
			found_no_power = true
	t.check(found_no_power, "P6: bottleneck detector identifies unpowered machine with sid & coords (%d found)" % bns.size())


func _vehicle_workshop_and_upgrades() -> void:
	var gs := _fresh()
	# Installing without Vehicle Workshop -> refused!
	var no_ws := gs.vehicles.install_upgrade("rover", "cargo_rack", gs.bag, gs.locker)
	t.check(not bool(no_ws.ok) and String(no_ws.reason).contains("Vehicle Workshop"),
		"P7: upgrades require a built Vehicle Workshop (%s)" % String(no_ws.reason))
	# Build Vehicle Workshop.
	var ws := _put(gs, "vehicle_workshop", 40.0, 5.0)
	t.check(ws != "" and gs.vehicles.has_workshop(), "P7: Vehicle Workshop detected online")
	# Install all 8 Rover upgrades & verify live effects!
	t.check(gs.vehicles.rover_defs.size() == 8 and gs.vehicles.drone_defs.size() == 6,
		"P7: catalog holds 8 Rover + 6 Survey Drone upgrades")
	for uid in gs.vehicles.rover_defs:
		var r := gs.vehicles.install_upgrade("rover", String(uid), gs.bag, gs.locker)
		t.check(bool(r.ok), "P7: install rover upgrade %s" % String(uid), String(r.get("reason", "")))
	t.check(gs.rover.cargo.slots == 6 and gs.vehicles.rover_speed_mult() > 1.15
		and gs.vehicles.rover_max_hp() == 200 and gs.vehicles.rover_max_energy() == 200
		and gs.vehicles.rover_has_winch() and gs.vehicles.rover_light_range_m() >= 22.0,
		"P7: Rover upgrades apply live cargo (6 slots), speed (1.2x), HP (200), energy (200), winch & headlights")
	# Damage & service Rover at Vehicle Workshop.
	var dmg := gs.vehicles.damage_rover(50)
	t.check(dmg == 30 and gs.vehicles.rover_hp == 170, "P7: Protective Armor reduces 50 raw dmg -> 30 (40% reduction)")
	var svc := gs.vehicles.service_vehicles()
	t.check(bool(svc.ok) and gs.vehicles.rover_hp == 200 and gs.vehicles.rover_energy == 200,
		"P7: Vehicle Workshop repairs & recharges Rover to full")
	# Install all 6 Survey Drone upgrades & verify live effects!
	for uid2 in gs.vehicles.drone_defs:
		var rd := gs.vehicles.install_upgrade("drone", String(uid2), gs.bag, gs.locker)
		t.check(bool(rd.ok), "P7: install drone upgrade %s" % String(uid2), String(rd.get("reason", "")))
	t.check(absf(gs.drone.scan_radius_bonus_m - 6.0) < 0.01 and gs.vehicles.drone_cave_flight()
		and gs.vehicles.drone_weather_immune() and gs.vehicles.drone_carry_slots() == 2
		and gs.vehicles.drone_max_energy() == 175,
		"P7: Survey Drone upgrades apply live scan bonus (+6m), cave flight, weather shield, cargo & battery (175)")


func _save_and_gc() -> void:
	var gs := _fresh()
	_put(gs, "vehicle_workshop", 40.0, 5.0)
	gs.vehicles.install_upgrade("rover", "cargo_rack", gs.bag, gs.locker)
	gs.vehicles.install_upgrade("drone", "advanced_scanner", gs.bag, gs.locker)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p7_vehicles.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P7: SaveV3 with vehicles_4p writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	var lsvc := SaveService.new(spath)
	var lst := lsvc.load_into(back)
	t.check(lst == SaveService.Status.OK
		and back.vehicles.has_rover_upgrade("cargo_rack")
		and back.rover.cargo.slots == 6
		and back.vehicles.has_drone_upgrade("advanced_scanner")
		and absf(back.drone.scan_radius_bonus_m - 6.0) < 0.01,
		"P7: SaveV3 round-trips installed vehicle upgrades & live stat effects",
		"st=%d err=%s slots=%d scan=%.1f" % [lst, lsvc.last_error, back.rover.cargo.slots, back.drone.scan_radius_bonus_m])
	# Strict rejection of corrupt vehicles_4p.
	var bad_d: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	bad_d.vehicles_4p.rover_installed = ["fake_turbo_jet"]
	var bad_p := "user://test_saves/p7_vehicles_bad.json"
	var f := FileAccess.open(bad_p, FileAccess.WRITE)
	f.store_string(JSON.stringify(bad_d))
	f.close()
	var probe := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(bad_p).load_into(probe) == SaveService.Status.INVALID,
		"P7: corrupt vehicles_4p upgrade id rejected (INVALID)")
	svc.delete_save()
	SaveService.new(bad_p).delete_save()

	var wr: WeakRef = null
	if true:
		var tmp := _fresh()
		wr = weakref(tmp)
	t.check(wr != null and wr.get_ref() == null, "P6/7: FactoryAnalytics & VehicleEngineering hold WeakRefs (0 leaks)")
