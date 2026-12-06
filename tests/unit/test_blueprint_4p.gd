extends RefCounted
## Phase 4P P2 Factory Blueprint System & Ghost Plans unit tests.
## Covers area capture (multi-level + recipe/filter/priority without copying items/fuel/progress),
## rotate 90 deg, mirror X, rename, duplicate, delete, atomic Build All (refusal leaves
## materials & structures untouched), Ghost Build Plan (non-functional, saveable, completable),
## strict SaveV3 round-trip, and zero RefCounted cycles.

var t


func run(runner) -> void:
	t = runner
	_capture_and_no_duplication()
	_transform_and_atomic_build()
	_ghost_plan_and_save()
	_gc_no_cycle()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 160
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "motor_unit", "battery", "ore_cyan", "alien_wood"]:
		gs.locker.add(iid, 60)
	return gs


func _capture_and_no_duplication() -> void:
	var gs := _fresh()
	var op := gs.outpost
	# Build a mini-factory with items & recipe loaded into the machine + storage filter + priority!
	var rs := op.place_module("ore_crusher", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rb := op.place_module("industrial_storage", Vector3(42.0, 0.0, 5.0), 90.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(rs.ok) and bool(rb.ok), "P2: source factory placed cleanly", "%s | %s" % [str(rs.get("reason", "")), str(rb.get("reason", ""))])
	gs.ind.refresh()
	var sm_id := String(rs.id)
	var st_id := String(rb.id)
	var rec_id := String(gs.ind.recipes_for("ore_crusher")[0].id)
	gs.ind.set_recipe(sm_id, rec_id)
	gs.ind.accept(sm_id, "ore_cyan")
	gs.ind.accept(sm_id, "ore_cyan")
	gs.ind.ent[sm_id].progress_ms = 3500
	gs.ind.ent[st_id].filter = ["refined_alloy"]
	gs.ind.ent[st_id].priority = 8
	(gs.ind.ent[st_id].inv as Inventory).add("refined_alloy", 5)

	var cap := gs.blueprints.capture_area(Vector2(40.5, 5.0), Vector2(4.0, 4.0), "surface", "Crusher Cell")
	t.check(bool(cap.ok) and int(cap.count) == 2, "P2: area capture saved 2 buildings (%s)" % str(cap))
	var bid := String(cap.id)
	# Build All at a clear offset (48, 5): must copy recipe/filter/priority, ZERO items or progress!
	var before_items := gs.ind.total_items()
	var bres := gs.blueprints.build_all(bid, Vector2(48.0, 5.0), 0, "surface", 0, gs.bag, gs.locker)
	t.check(bool(bres.ok) and int(bres.count) == 2, "P2: atomic Build All stamps Crusher Cell cleanly", String(bres.get("reason", "")))
	var after_items := gs.ind.total_items()
	t.check(before_items == after_items, "P2: blueprint NEVER duplicates stored items or hopper inputs")
	var new_sm := ""
	var new_st := ""
	for sid in bres.built:
		var m := String(op.structures[String(sid)].module_id)
		if m == "ore_crusher":
			new_sm = String(sid)
		elif m == "industrial_storage":
			new_st = String(sid)
	t.check(new_sm != "" and String(gs.ind.ent[new_sm].recipe) == rec_id and int(gs.ind.ent[new_sm].progress_ms) == 0,
		"P2: built machine preserves recipe with zero progress")
	t.check(new_st != "" and (gs.ind.ent[new_st].filter as Array) == ["refined_alloy"] and int(gs.ind.ent[new_st].priority) == 8,
		"P2: built storage preserves filter and priority with empty inventory")


func _transform_and_atomic_build() -> void:
	var gs := _fresh()
	var op := gs.outpost
	# Multi-level assembly: Foundation + Pillar (Lv0) + Platform (Lv1) + Conveyor (Lv1).
	op.place_module("const_foundation", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	op.place_module("const_pillar", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	op.place_module("const_platform", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	op.place_module("conveyor_basic", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var cap := gs.blueprints.capture_area(Vector2(39.0, 5.0), Vector2(2.0, 2.0), "surface", "Elevated Belt Tower")
	t.check(bool(cap.ok) and int(cap.count) == 4, "P2: multi-level blueprint captures Lv0 + Lv1 stack")
	var bid := String(cap.id)
	# Rename, duplicate, rotate 90, mirror X.
	t.check(gs.blueprints.rename_bp(bid, "Tower Alpha"), "P2: blueprint rename works")
	var dup := gs.blueprints.duplicate_bp(bid)
	t.check(bool(dup.ok) and gs.blueprints.blueprints.size() == 2, "P2: blueprint duplicate works")
	t.check(gs.blueprints.rotate_90(bid), "P2: blueprint rotate 90 deg works")
	t.check(gs.blueprints.mirror_x(bid), "P2: blueprint mirror X works")
	# Multi-level stamp succeeds at (45, 5) — validates Foundation -> Pillar -> Platform -> Belt sequentially!
	var ok_ml := gs.blueprints.build_all(bid, Vector2(45.0, 5.0), 0, "surface", 0, gs.bag, gs.locker)
	t.check(bool(ok_ml.ok) and int(ok_ml.count) == 4, "P2: multi-level blueprint builds cleanly in ascending elevation order", String(ok_ml.get("reason", "")))
	# Atomic failure when blocked (overlapping existing at (39, 5)): ZERO structures added, ZERO items consumed!
	var structs_before := op.structures.size()
	var steel_before := gs.locker.count("steel_plate") + gs.bag.count("steel_plate")
	var bad_ov := gs.blueprints.build_all(bid, Vector2(39.0, 5.0), 0, "surface", 0, gs.bag, gs.locker)
	t.check(not bool(bad_ov.ok) and op.structures.size() == structs_before
		and (gs.locker.count("steel_plate") + gs.bag.count("steel_plate")) == steel_before,
		"P2: blocked Build All is 100% atomic (zero buildings placed, zero materials spent)")
	# Atomic failure when missing materials: empty inventories.
	var empty_bag := Inventory.new(gs.db, 8)
	var empty_loc := Inventory.new(gs.db, 8)
	var bad_mat := gs.blueprints.build_all(bid, Vector2(51.0, 5.0), 0, "surface", 0, empty_bag, empty_loc)
	t.check(not bool(bad_mat.ok) and String(bad_mat.reason).begins_with("Need ") and op.structures.size() == structs_before,
		"P2: Build All with missing materials fails atomically (%s)" % String(bad_mat.reason))
	t.check(gs.blueprints.delete_bp(String(dup.id)) and gs.blueprints.blueprints.size() == 1, "P2: blueprint delete works")


func _ghost_plan_and_save() -> void:
	var gs := _fresh()
	var op := gs.outpost
	op.place_module("ore_crusher", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var cap := gs.blueprints.capture_area(Vector2(39.0, 5.0), Vector2(2.0, 2.0), "surface", "Crusher Ghost")
	var bid := String(cap.id)
	# Place Ghost Plan at (45, 5): does NOT create real structure or spend materials!
	var structs_before := op.structures.size()
	var gp := gs.blueprints.build_plan(bid, Vector2(45.0, 5.0), 0, "surface", 0)
	t.check(bool(gp.ok) and int(gp.count) == 1 and op.structures.size() == structs_before and gs.blueprints.ghosts.size() == 1,
		"P2: Ghost Build Plan creates non-functional hologram without adding real structure")
	# SaveV3 round-trip preserves blueprints and ghost plans.
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p2_blueprints.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P2: SaveV3 with blueprints_4p writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(spath).load_into(back) == SaveService.Status.OK
		and back.blueprints.blueprints.size() == 1
		and back.blueprints.ghosts.size() == 1,
		"P2: SaveV3 round-trips blueprints and ghost plans")
	# Complete ghost after reload builds the real crusher and removes the ghost.
	var gid := String(back.blueprints.ghosts.keys()[0])
	var cg := back.blueprints.complete_ghost(gid, back.bag, back.locker)
	t.check(bool(cg.ok) and back.blueprints.ghosts.is_empty() and back.outpost.structures.has(String(cg.id)),
		"P2: completing ghost converts plan to real structure", String(cg.get("reason", "")))
	# Strict SaveV3 validation rejects corrupt blueprints_4p.
	var bad_d: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	bad_d.blueprints_4p.blueprints[0].entries[0].module_id = "not_a_real_module"
	var bad_p := "user://test_saves/p2_blueprints_bad.json"
	var f := FileAccess.open(bad_p, FileAccess.WRITE)
	f.store_string(JSON.stringify(bad_d))
	f.close()
	var probe := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(bad_p).load_into(probe) == SaveService.Status.INVALID,
		"P2: corrupt blueprints_4p module_id rejected (INVALID)")
	svc.delete_save()
	SaveService.new(bad_p).delete_save()


func _gc_no_cycle() -> void:
	var wr: WeakRef = null
	if true:
		var tmp := _fresh()
		tmp.outpost.place_module("ore_crusher", Vector3(39.0, 0.0, 5.0), 0.0, tmp.bag, tmp.locker, "surface", 0)
		tmp.blueprints.capture_area(Vector2(39.0, 5.0), Vector2(2.0, 2.0), "surface", "Leak Test")
		wr = weakref(tmp)
	t.check(wr != null and wr.get_ref() == null, "P2: BlueprintState holds OutpostState/IndustryState weakly (0 leaks)")
