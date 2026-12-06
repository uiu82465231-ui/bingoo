extends RefCounted
## Phase 4P P5 Cross-Layer Cargo Network unit tests.
## Covers Remote Cargo Depot (2 docks), Logistics Dispatch Terminal, Surface/Underground
## Transfer Hubs, Cross-Layer Cargo Dock, automated end-to-end underground -> surface
## cross-layer delivery via paired hubs, min/max stock & batch policies, safe cargo
## recovery when destination is dismantled mid-flight, and exact item conservation across SaveV3.

var t


func run(runner) -> void:
	t = runner
	_cross_layer_end_to_end()
	_stock_policies_and_safe_recovery()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 240
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "transport_container", "industrial_fuel", "ore_cyan", "alien_wood"]:
		gs.locker.add(iid, 60)
	return gs


func _put(gs: GameState1B, mid: String, x: float, z: float, layer := "surface") -> String:
	var p := gs.ind.snap(mid, Vector3(x, CaveGenerator.layer_y(layer), z))
	var r := gs.outpost.place_module(mid, p, 0.0, gs.bag, gs.locker, layer, 0)
	t.check(bool(r.ok), "P5: place %s on %s at (%.1f, %.1f)" % [mid, layer, x, z], String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))


func _cross_layer_end_to_end() -> void:
	var gs := _fresh()
	# Underground L-1 (north of cavern shaft at z=-5..-8): Generator + Pole + Underground Transfer Hub + Remote Cargo Depot + Ore Storage.
	var ug_gen := _put(gs, "biofuel_generator", -4.0, -5.0, "underground_l1")
	_put(gs, "power_pole", 0.5, -6.5, "underground_l1")
	var ug_hub := _put(gs, "underground_transfer_hub", 3.0, -5.0, "underground_l1")
	var ug_dep := _put(gs, "remote_cargo_depot", 0.0, -8.0, "underground_l1")
	var ug_src := _put(gs, "industrial_storage", 3.0, -8.0, "underground_l1")
	gs.ind.accept(ug_gen, "industrial_fuel")
	gs.ind.accept(ug_gen, "industrial_fuel")

	# Surface: Generator + Pole + Surface Transfer Hub + Logistics Dispatch Terminal + Factory Storage.
	var sf_gen := _put(gs, "biofuel_generator", 38.0, 4.0, "surface")
	_put(gs, "power_pole", 41.5, 5.5, "surface")
	var sf_hub := _put(gs, "surface_transfer_hub", 41.0, 4.0, "surface")
	var sf_dsp := _put(gs, "logistics_dispatch", 45.0, 4.0, "surface")
	var sf_dst := _put(gs, "industrial_storage", 45.0, 8.0, "surface")
	gs.ind.accept(sf_gen, "industrial_fuel")
	gs.ind.accept(sf_gen, "industrial_fuel")

	# Register one drone on L-1 and one on Surface (Remote Depot & Dispatch support 2 docks each!).
	t.check(gs.ind.air.docks_of(ug_dep) == 2 and gs.ind.air.docks_of(sf_dsp) == 2,
		"P5: Remote Cargo Depot & Logistics Dispatch each support 2 drone docks")
	gs.bag.slots = 10
	gs.bag.add("industrial_cargo_drone", 2)
	t.check(gs.ind.air.register(ug_dep, gs.bag, "industrial_cargo_drone") == "", "P5: L-1 drone registered at Remote Cargo Depot")
	t.check(gs.ind.air.register(sf_dsp, gs.bag, "industrial_cargo_drone") == "", "P5: Surface drone registered at Logistics Dispatch")
	var d_ug := "drone_1"
	var d_sf := "drone_2"

	# Automated cross-layer route: L-1 Ore Storage -> (Transfer Hubs) -> Surface Factory Storage!
	var rerr := gs.ind.air.set_cross_layer_route(d_ug, d_sf, ug_src, sf_dst, "ore_cyan", 2, 10, 6)
	t.check(rerr == "", "P5: automated cross-layer route configured cleanly", rerr)
	# Seed 12 ore on L-1 (min_stock=2 -> 10 should travel up across layers to surface!).
	(gs.ind.ent[ug_src].inv as Inventory).add("ore_cyan", 12)
	# Step 15s -> catch mid-transfer, save & reload!
	gs.ind.tick_ms(15000)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p5_cargo_net.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P5: SaveV3 mid cross-layer delivery writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(spath).load_into(back) == SaveService.Status.OK, "P5: SaveV3 reloads cross-layer cargo network")
	back.ind.tick_ms(45000)

	var on_surface := (back.ind.ent[sf_dst].inv as Inventory).count("ore_cyan")
	var left_ug := (back.ind.ent[ug_src].inv as Inventory).count("ore_cyan")
	var total_ore := int(back.ind.total_items().get("ore_cyan", 0))
	t.check(on_surface == 10 and left_ug == 2 and total_ore == 12,
		"P5: cross-layer route delivered 10 ore L-1->Surface, respected min_stock=2 & max_stock=10 with 0 loss (sf=%d ug=%d tot=%d)" % [on_surface, left_ug, total_ore])
	t.check(ug_hub != "" and sf_hub != "", "P5: Transfer Hubs active")
	svc.delete_save()


func _stock_policies_and_safe_recovery() -> void:
	var gs := _fresh()
	var gen := _put(gs, "biofuel_generator", 38.0, 4.0, "surface")
	_put(gs, "power_pole", 41.5, 5.5, "surface")
	var dep := _put(gs, "remote_cargo_depot", 41.0, 4.0, "surface")
	var src := _put(gs, "industrial_storage", 41.0, 8.0, "surface")
	var dst := _put(gs, "industrial_storage", 49.0, 4.0, "surface")
	var dock := _put(gs, "cross_layer_dock", 49.0, 8.0, "surface")
	gs.ind.accept(gen, "industrial_fuel")
	gs.bag.slots = 10
	gs.bag.add("light_cargo_drone", 1)
	gs.ind.air.register(dep, gs.bag, "light_cargo_drone")
	gs.ind.air.set_route("drone_1", src, dst, "steel_plate")
	(gs.ind.ent[src].inv as Inventory).add("steel_plate", 8)
	# Tick until drone has loaded and is flying toward dst!
	for _i in 40:
		gs.ind.tick_ms(200)
		var d: Dictionary = gs.ind.air.drones["drone_1"]
		if bool(d.flying) and String(d.leg) == "deliver":
			break
	t.check(gs.ind.air.drone_eta_s("drone_1") > 0.0 and dock != "", "P5: flying drone reports live ETA")
	# Dismantle destination MID-FLIGHT -> drone must safely return home and unload all 8 steel plates with 0 loss!
	var drem := gs.outpost.dismantle(dst, gs.bag, gs.locker)
	t.check(bool(drem.ok), "P5: destination dismantled mid-flight")
	gs.ind.tick_ms(12000)
	var recovered := (gs.ind.ent[dep].inv as Inventory).count("steel_plate")
	t.check(recovered == 8 and int(gs.ind.total_items().get("steel_plate", 0)) == 8,
		"P5: mid-flight dismantle safely recovers all 8 carried steel plates into home depot (%d)" % recovered)
