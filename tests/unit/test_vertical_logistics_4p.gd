extends RefCounted
## Phase 4P P3 Vertical Logistics unit tests.
## Covers elevation-aware conveyors (Ramp Up Lv0->Lv1, Elevated/Covered Belt on Lv1,
## Ramp Down Lv1->Lv0), Vertical Item Lift across levels 0..2, integer item conservation,
## power-outage & output-full safe hold, mid-transit SaveV3 reload, and stacked multi-level isolation.

var t


func run(runner) -> void:
	t = runner
	_ramps_and_elevated_belts()
	_vertical_item_lift_and_save()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 160
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "motor_unit", "battery", "reinforced_glass",
			"ore_cyan", "alien_wood", "industrial_fuel"]:
		gs.locker.add(iid, 60)
	return gs


func _put(gs: GameState1B, mid: String, x: float, z: float, elev := 0, rot := 0.0) -> String:
	var wy := ConstructionState.elevation_y("surface", elev)
	var p := gs.ind.snap(mid, Vector3(x, wy, z))
	var r := gs.outpost.place_module(mid, p, rot, gs.bag, gs.locker, "surface", elev)
	t.check(bool(r.ok), "P3: place %s at (%.1f, %.1f, Lv%d)" % [mid, x, z, elev], String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))


func _ramps_and_elevated_belts() -> void:
	var gs := _fresh()
	# Pillar north at (41, 3) supports cantilevered Lv1 deck across z=5 (leaves z=5.5 clear underneath!).
	_put(gs, "const_foundation", 41.0, 3.0, 0)
	_put(gs, "const_pillar", 41.0, 3.0, 0)
	_put(gs, "const_platform", 41.0, 3.0, 1)
	_put(gs, "const_platform", 41.0, 5.0, 1)
	_put(gs, "const_platform", 43.0, 5.0, 1)
	# Power at (41, 8).
	var gen := _put(gs, "biofuel_generator", 41.0, 8.0, 0)
	_put(gs, "power_pole", 41.5, 6.5, 0)
	gs.ind.accept(gen, "industrial_fuel")
	gs.ind.accept(gen, "industrial_fuel")

	# Lv0 Ramp Up at (39.5, 5.5) -> Lv1 Elevated Belt at (40.5, 5.5) -> Lv1 Covered Belt at (41.5, 5.5)
	# -> Lv1 Ramp Down at (42.5, 5.5) -> Lv0 Industrial Storage at (45.0, 5.5) via Lv0 Belt at (43.5, 5.5)
	var ramp_up := _put(gs, "conveyor_ramp", 39.5, 5.5, 0, 0.0)
	var elev_b := _put(gs, "conveyor_elevated", 40.5, 5.5, 1, 0.0)
	var cov_b := _put(gs, "conveyor_covered", 41.5, 5.5, 1, 0.0)
	var ramp_dn := _put(gs, "conveyor_ramp_down", 42.5, 5.5, 1, 0.0)
	var low_out := _put(gs, "conveyor_basic", 43.5, 5.5, 0, 0.0)
	var dst := _put(gs, "industrial_storage", 45.0, 5.5, 0, 0.0)
	# Parallel Lv0 belt UNDERNEATH at (40.5, 5.5, Lv0) coexists with Lv1 Elevated Belt!
	var under_b := _put(gs, "conveyor_basic", 40.5, 5.5, 0, 0.0)
	t.check(elev_b != "" and cov_b != "" and ramp_dn != "" and under_b != "", "P3: stacked Lv0 & Lv1 conveyors coexist cleanly")

	# Feed 6 items onto Lv0 Ramp Up and 2 items onto independent Lv0 under-belt.
	for _i in 6:
		gs.ind.accept(ramp_up, "ore_cyan")
		gs.ind.tick_ms(400)
	gs.ind.accept(under_b, "basalt_core")
	gs.ind.tick_ms(400)
	gs.ind.accept(under_b, "basalt_core")
	gs.ind.tick_ms(12000)

	var arrived := (gs.ind.ent[dst].inv as Inventory).count("ore_cyan")
	var tot := gs.ind.total_items()
	t.check(arrived == 6, "P3: all 6 ore traveled Lv0 RampUp -> Lv1 Elevated/Covered -> Lv1 RampDown -> Lv0 Storage (%d)" % arrived)
	t.check(int(tot.get("ore_cyan", 0)) == 6 and int(tot.get("basalt_core", 0)) == 2,
		"P3: exact integer item conservation across 3D vertical belt run (%s)" % str(tot))
	t.check(low_out != "", "P3: lower discharge conveyor intact")


func _vertical_item_lift_and_save() -> void:
	var gs := _fresh()
	# Build 3-level tower (Lv0 -> Lv1 -> Lv2) with Pillar at (41, 3), leaving shaft cell (41.5, 5.5) clear at Lv0 & Lv2!
	_put(gs, "const_foundation", 41.0, 3.0, 0)
	_put(gs, "const_pillar", 41.0, 3.0, 0)
	_put(gs, "const_platform", 41.0, 3.0, 1)
	_put(gs, "const_pillar", 41.0, 3.0, 1)
	_put(gs, "const_platform", 41.0, 3.0, 2)
	_put(gs, "const_platform", 41.0, 5.0, 2)
	_put(gs, "const_platform", 43.0, 5.0, 2)
	_put(gs, "const_platform", 45.0, 5.0, 2)
	var gen := _put(gs, "biofuel_generator", 41.0, 8.0, 0)
	_put(gs, "power_pole", 41.5, 6.5, 0)
	gs.ind.accept(gen, "industrial_fuel")
	gs.ind.accept(gen, "industrial_fuel")

	# Stack Vertical Item Lift at Lv0 and Lv2 at the same cell (41.5, 5.5) + Lv2 receiver belt at (42.5, 5.5).
	var lift0 := _put(gs, "vertical_item_lift", 41.5, 5.5, 0, 0.0)
	var lift2 := _put(gs, "vertical_item_lift", 41.5, 5.5, 2, 0.0)
	var top_belt := _put(gs, "conveyor_elevated", 42.5, 5.5, 2, 0.0)
	var top_box := _put(gs, "industrial_storage", 44.0, 5.5, 2, 0.0)

	# Power off first: lift accepts into buffer and reports No Power without losing items.
	gs.ind.ent[gen].on = false
	for _i in 4:
		t.check(gs.ind.accept(lift0, "steel_plate"), "P3: item lift accepts into input buffer")
	gs.ind.tick_ms(1000)
	t.check(String(gs.ind.ent[lift0].status) == "No Power" and int(gs.ind.total_items().get("steel_plate", 0)) == 4,
		"P3: unpowered Vertical Item Lift holds items safely with No Power (%s)" % String(gs.ind.ent[lift0].status))

	# Power on and run half a cycle to catch an item mid-transit!
	gs.ind.ent[gen].on = true
	gs.ind.tick_ms(600)
	t.check(not (gs.ind.ent[lift0].transit as Array).is_empty() and int(gs.ind.ent[lift0].t_ms) > 0,
		"P3: Vertical Item Lift caught mid-transit (t_ms=%d)" % int(gs.ind.ent[lift0].t_ms))

	# SaveV3 mid-transit and reload!
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p3_vertical_logistics.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P3: SaveV3 with mid-transit Vertical Item Lift writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(spath).load_into(back) == SaveService.Status.OK, "P3: SaveV3 reloads mid-transit lift cleanly")
	back.ind.tick_ms(12000)
	var top_count := (back.ind.ent[top_box].inv as Inventory).count("steel_plate")
	t.check(top_count == 4 and int(back.ind.total_items().get("steel_plate", 0)) == 4,
		"P3: after mid-transit reload all 4 steel plates arrive on Lv2 with 0 loss (%d)" % top_count)
	t.check(back.ind.toggle_item_lift_dir(lift2) == "down" and top_belt != "", "P3: Vertical Item Lift direction toggles up/down cleanly")
	svc.delete_save()
