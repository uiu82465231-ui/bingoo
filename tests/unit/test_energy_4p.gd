extends RefCounted
## Phase 4P P4 Advanced Energy Network unit tests.
## Covers Solar Collector wired weakly to PlanetState light & weather + energy_solar research,
## Crystal Resonance Generator (60 kW), Small/Industrial/High-Cap Battery Banks,
## Emergency Backup Unit (discharges only when standard supply+batteries fall short),
## Power Distributor (14 m), Priority Controller (30% reserve), Power Switch dynamic
## network split/rejoin, exact integer energy conservation, and SaveV3 round-trip.

var t


func run(runner) -> void:
	t = runner
	_planet_solar_and_weather()
	_crystal_gen_and_batteries()
	_power_switch_split_and_save()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 240
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "crystal_processor", "thermal_ceramic",
			"fuel_catalyst", "cavern_prism", "crystal_fragment", "ore_cyan", "reinforced_glass", "alien_wood"]:
		gs.locker.add(iid, 50)
	return gs


func _put(gs: GameState1B, mid: String, x: float, z: float) -> String:
	var p := gs.ind.snap(mid, Vector3(x, 0.0, z))
	var r := gs.outpost.place_module(mid, p, 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(r.ok), "P4: place %s at (%.1f, %.1f)" % [mid, x, z], String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))


func _planet_solar_and_weather() -> void:
	var gs := _fresh()
	var sol := _put(gs, "solar_collector", 39.0, 5.0)
	var bat := _put(gs, "small_battery_bank", 41.5, 5.5)
	# At dawn (world_ms = 10000, clear calm), PlanetState light is 750 + energy_solar (+25% = 15 kW full -> 11.25 kW).
	gs.planet.world_ms = 10000
	gs.planet.seg = {"kind": PlanetState.KIND_CALM, "phase": PlanetState.PHASE_CALM}
	var dawn_lv := gs.ind.light_level("surface")
	gs.ind.tick_ms(1000)
	var dawn_j := int(gs.ind.ent[bat].charge_j)
	# Switch to active rain during dawn -> 60% attenuation!
	gs.planet.seg = {"kind": PlanetState.KIND_RAIN, "phase": PlanetState.PHASE_ACTIVE}
	var rain_lv := gs.ind.light_level("surface")
	gs.ind.tick_ms(1000)
	var rain_j := int(gs.ind.ent[bat].charge_j) - dawn_j
	# Switch to deep night (world_ms = 350000) -> 250 base.
	gs.planet.world_ms = 350000
	gs.planet.seg = {"kind": PlanetState.KIND_CALM, "phase": PlanetState.PHASE_CALM}
	var night_lv := gs.ind.light_level("surface")
	gs.ind.tick_ms(1000)
	var night_j := int(gs.ind.ent[bat].charge_j) - dawn_j - rain_j
	t.check(dawn_lv == 750 and rain_lv == 450 and night_lv == 250,
		"P4: PlanetState modulates solar light across dawn (750) > rain (450) > night (250) [got %d/%d/%d]" % [dawn_lv, rain_lv, night_lv])
	t.check(dawn_j > rain_j and rain_j > night_j and sol != "",
		"P4: Solar Collector output tracks Planet Clock + weather (%d J > %d J > %d J)" % [dawn_j, rain_j, night_j])
	t.check(int(gs.ind.stats.gen_j) + int(gs.ind.stats.discharged_j) == int(gs.ind.stats.used_j) + int(gs.ind.stats.charged_j),
		"P4: solar network integer energy conservation exact")


func _crystal_gen_and_batteries() -> void:
	var gs := _fresh()
	var gen := _put(gs, "crystal_resonance_gen", 39.0, 5.0)
	var dist := _put(gs, "power_distributor", 43.5, 5.5)
	var std_b := _put(gs, "industrial_battery_bank", 46.0, 5.0)
	var emg_b := _put(gs, "emergency_backup_unit", 49.0, 5.0)
	var cell := _put(gs, "high_cap_energy_cell", 46.0, 8.0)
	var sm := _put(gs, "industrial_smelter", 52.0, 5.0)
	t.check(dist != "" and cell != "", "P4: Power Distributor bridges 14m across factory wing")
	t.check(gs.ind.network_of(gen) == gs.ind.network_of(sm) and gs.ind.network_of(sm) >= 0,
		"P4: Power Distributor links Crystal Resonance Gen to distant Smelter in one network")
	# Fuel Crystal Resonance Gen with Cavern Prism -> charges batteries at high rate (60 kW).
	gs.ind.accept(gen, "cavern_prism")
	gs.ind.tick_ms(2000)
	t.check(int(gs.ind.ent[std_b].charge_j) > 0 and int(gs.ind.ent[emg_b].charge_j) > 0,
		"P4: Crystal Resonance Gen charges Industrial Battery Bank & Emergency Backup Unit")
	# Cut generator; set controlled battery levels: std_b = 50 kJ, emg_b = 100 kJ, cell = 0.
	gs.ind.ent[gen].on = false
	gs.ind.ent[std_b].charge_j = 50000
	gs.ind.ent[emg_b].charge_j = 100000
	gs.ind.ent[cell].charge_j = 0
	for _i in 4:
		gs.ind.accept(sm, "ore_cyan")
	for _i in 2:
		gs.ind.accept(sm, "basalt_core")
	# Run smelter (10 kW) for 2 s = 20 kJ -> MUST draw only from std_b, leaving emg_b untouched!
	gs.ind.tick_ms(2000)
	t.check(int(gs.ind.ent[std_b].charge_j) == 30000 and int(gs.ind.ent[emg_b].charge_j) == 100000,
		"P4: Emergency Backup Unit stays untouched while standard battery covers demand (std=%d emg=%d)" % [int(gs.ind.ent[std_b].charge_j), int(gs.ind.ent[emg_b].charge_j)])
	# Run 4 more seconds (40 kJ): std_b drains remaining 30 kJ -> Emergency Backup kicks in for 10 kJ!
	gs.ind.tick_ms(4000)
	t.check(int(gs.ind.ent[std_b].charge_j) == 0 and int(gs.ind.ent[emg_b].charge_j) == 90000,
		"P4: Emergency Backup Unit automatically kicks in during shortage (std=%d emg=%d)" % [int(gs.ind.ent[std_b].charge_j), int(gs.ind.ent[emg_b].charge_j)])
	t.check(int(gs.ind.stats.gen_j) + int(gs.ind.stats.discharged_j) == int(gs.ind.stats.used_j) + int(gs.ind.stats.charged_j),
		"P4: exact integer energy conservation across standard + emergency batteries")


func _power_switch_split_and_save() -> void:
	var gs := _fresh()
	# Gen at x=38, Power Switch at x=43.5 (link_m=6.0), Pole at x=49.5 (link_m=5.0), Smelter at x=52.
	# Without Power Switch closed, Gen (link 3.5m) cannot reach Pole (distance 11.5m).
	var gen := _put(gs, "biofuel_generator", 38.0, 5.0)
	var sw := _put(gs, "power_switch", 43.5, 5.5)
	var pole := _put(gs, "power_pole", 49.5, 5.5)
	var sm := _put(gs, "industrial_smelter", 52.0, 5.0)
	var pctrl := _put(gs, "priority_controller", 40.5, 5.5)
	t.check(int(gs.ind.ent[pctrl].reserve_pct) == 30, "P4: Priority Controller defaults to 30% essential reserve")
	t.check(gs.ind.network_of(gen) == gs.ind.network_of(sm) and gs.ind.network_of(sm) >= 0,
		"P4: closed Power Switch bridges two sides into one network")
	# Open the breaker -> networks dynamically split!
	t.check(not gs.ind.toggle_power_switch(sw), "P4: Power Switch toggles to OPEN")
	t.check(gs.ind.network_of(gen) != gs.ind.network_of(sm) and pole != "",
		"P4: open Power Switch isolates Smelter side from Generator side")
	# SaveV3 round-trip preserves OPEN breaker state!
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p4_energy.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P4: SaveV3 with Power Switch & Priority Controller writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(spath).load_into(back) == SaveService.Status.OK
		and not bool(back.ind.ent[sw].closed)
		and back.ind.network_of(gen) != back.ind.network_of(sm),
		"P4: SaveV3 preserves open Power Switch isolation across reload")
	# Close breaker after reload -> networks rejoin!
	t.check(back.ind.toggle_power_switch(sw) and back.ind.network_of(gen) == back.ind.network_of(sm),
		"P4: closing Power Switch rejoins both networks cleanly")
	svc.delete_save()
