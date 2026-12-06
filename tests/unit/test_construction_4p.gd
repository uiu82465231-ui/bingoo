extends RefCounted
## Phase 4P P1 Advanced Multi-Level Construction rules & SaveV3 tests.
## Covers all 12 construction modules, elevation levels 0..3 (2.5 m step),
## BFS structural support graph, beam/bridge lateral spans, dismantle dependency
## blocking, elevated machine/turret placement, hatch toggle, strict SaveV3
## round-trip, and zero RefCounted cycle verification.

var t


func run(runner) -> void:
	t = runner
	_catalog_and_levels()
	_support_and_dismantle()
	_elevated_buildings_and_hatch()
	_save_and_strict_validation()
	_gc_no_cycle()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 128
	for iid in ["ore_cyan", "ore_violet", "steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber", "advanced_composite", "aerospace_alloy", "battery", "copper_conductor", "electronic_circuit", "motor_unit"]:
		gs.locker.add(iid, 40)
	return gs


func _catalog_and_levels() -> void:
	var gs := _fresh()
	var count := 0
	for cid in ConstructionState.CONSTRUCTION_ORDER:
		if gs.outpost.has_module(cid) and OutpostState.is_construction_module(cid):
			count += 1
	t.check(count == 12, "P1: all 12 construction modules registered in OutpostState (%d)" % count)
	t.check(absf(ConstructionState.elevation_y("surface", 0) - 0.0) < 0.001
		and absf(ConstructionState.elevation_y("surface", 1) - 2.5) < 0.001
		and absf(ConstructionState.elevation_y("surface", 2) - 5.0) < 0.001
		and absf(ConstructionState.elevation_y("surface", 3) - 7.5) < 0.001,
		"P1: elevation levels 0..3 map to 0.0, 2.5, 5.0, 7.5 m")
	t.check(absf(ConstructionState.elevation_y("underground_l1", 1) - (-40.0 + 2.5)) < 0.001,
		"P1: elevation levels stay separate from underground layers (L-1 + Lv1 = -37.5 m)")


func _support_and_dismantle() -> void:
	var gs := _fresh()
	var op := gs.outpost
	# Placing elevated platform without foundation -> refused with Missing foundation.
	var no_f := op.validate_placement("const_platform", Vector3(39.0, 2.5, 5.0), 0.0, "", "surface", 1)
	t.check(not bool(no_f.ok) and String(no_f.reason).contains("Missing foundation"),
		"P1: elevated platform without foundation refused (%s)" % String(no_f.reason))
	# Foundation must be ground-only.
	var f_hi := op.validate_placement("const_foundation", Vector3(39.0, 2.5, 5.0), 0.0, "", "surface", 1)
	t.check(not bool(f_hi.ok), "P1: foundation refused above ground level")
	# Place Foundation (Lv0) -> Pillar (Lv0) -> Platform (Lv1) -> Pillar (Lv1) -> Platform (Lv2).
	var rf := op.place_module("const_foundation", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(rf.ok), "P1: Foundation Block placed at Lv0", String(rf.get("reason", "")))
	var rp0 := op.place_module("const_pillar", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(rp0.ok), "P1: Structural Pillar placed on Foundation at Lv0", String(rp0.get("reason", "")))
	var rplat1 := op.place_module("const_platform", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	t.check(bool(rplat1.ok) and int(op.structures[String(rplat1.id)].elevation) == 1,
		"P1: Elevated Platform placed on Pillar at Lv1 (y=2.5m)", String(rplat1.get("reason", "")))
	# Lateral support via Beam -> adjacent Platform at Lv1.
	var rbeam := op.place_module("const_beam", Vector3(41.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var rplat1b := op.place_module("const_platform", Vector3(43.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	t.check(bool(rbeam.ok) and bool(rplat1b.ok), "P1: Reinforced Beam extends support laterally to adjacent Lv1 platform")
	# Far unsupported platform at Lv1 inside valid frontier build zone -> refused.
	var rfar := op.validate_placement("const_platform", Vector3(52.0, 2.5, 5.0), 0.0, "", "surface", 1)
	t.check(not bool(rfar.ok) and (String(rfar.reason).contains("Unsupported") or String(rfar.reason).contains("Missing foundation")),
		"P1: distant Lv1 platform without nearby support refused (%s)" % String(rfar.reason))
	# Stack Pillar Lv1 -> Platform Lv2.
	var rp1 := op.place_module("const_pillar", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var rplat2 := op.place_module("const_platform", Vector3(39.0, 5.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 2)
	t.check(bool(rp1.ok) and bool(rplat2.ok), "P1: multi-level stack reaches Lv2 (y=5.0m)")
	# Dismantling the load-bearing Lv0 Pillar must be blocked while platforms above depend on it!
	var blk := op.dismantle(String(rp0.id), gs.bag, gs.locker)
	t.check(not bool(blk.ok) and String(blk.reason).contains("supports"),
		"P1: dismantling load-bearing pillar blocked (%s)" % String(blk.reason))
	# Dismantling top-down succeeds cleanly and refunds materials.
	t.check(bool(op.dismantle(String(rplat2.id), gs.bag, gs.locker).ok), "P1: Lv2 platform dismantles cleanly")
	t.check(bool(op.dismantle(String(rp1.id), gs.bag, gs.locker).ok), "P1: Lv1 pillar dismantles cleanly")
	t.check(bool(op.dismantle(String(rplat1b.id), gs.bag, gs.locker).ok), "P1: lateral Lv1 platform dismantles cleanly")
	t.check(bool(op.dismantle(String(rbeam.id), gs.bag, gs.locker).ok), "P1: Lv1 beam dismantles cleanly")
	t.check(bool(op.dismantle(String(rplat1.id), gs.bag, gs.locker).ok), "P1: Lv1 platform dismantles cleanly")
	t.check(bool(op.dismantle(String(rp0.id), gs.bag, gs.locker).ok), "P1: Lv0 pillar now dismantles cleanly once unloaded")


func _elevated_buildings_and_hatch() -> void:
	var gs := _fresh()
	var op := gs.outpost
	op.place_module("const_foundation", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	op.place_module("const_pillar", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rp := op.place_module("const_platform", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var rplat_over := op.place_module("const_platform", Vector3(41.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	# Place a defense turret ON TOP of Lv1 Platform AND a Field Storage UNDERNEATH the adjacent cantilevered Lv1 Platform!
	var rtur := op.place_module("defense_turret", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var rbox := op.place_module("field_storage", Vector3(41.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(rplat_over.ok) and bool(rtur.ok) and int(op.structures[String(rtur.id)].elevation) == 1,
		"P1: defense turret mounts on Lv1 Elevated Platform", String(rtur.get("reason", "")))
	t.check(bool(rbox.ok) and int(op.structures[String(rbox.id)].elevation) == 0,
		"P1: Lv0 Field Storage fits underneath Lv1 Elevated Platform without false 2D overlap", String(rbox.get("reason", "")))
	# Hatch toggle and walkable deck check.
	var rh := op.place_module("const_hatch", Vector3(43.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	t.check(bool(rh.ok), "P1: Platform Hatch placed adjacent to Lv1 platform", String(rh.get("reason", "")))
	var hsid := String(rh.id)
	gs.construction.sync_structures()
	t.check(not gs.construction.hatch_open(hsid) and gs.construction.has_walkable_deck_at(Vector3(43.0, 2.5, 5.0), "surface"),
		"P1: closed hatch is walkable at y=2.5m")
	gs.construction.toggle_hatch(hsid)
	t.check(gs.construction.hatch_open(hsid) and not gs.construction.has_walkable_deck_at(Vector3(43.0, 2.5, 5.0), "surface"),
		"P1: open hatch allows drop-through (not walkable)")
	t.check(gs.construction.has_walkable_deck_at(Vector3(39.0, 2.5, 5.0), "surface"),
		"P1: Lv1 platform checkpoint recognized as walkable deck")
	# Damage & repair durability.
	var pid := String(rp.id)
	var dealt := gs.construction.damage_structure(pid, 30)
	t.check(dealt == 30 and int(gs.construction.hp[pid]) == 70, "P1: construction durability takes damage cleanly")
	t.check(gs.construction.repair_structure(pid, 50) and int(gs.construction.hp[pid]) == 100, "P1: construction repair restores up to max HP")


func _save_and_strict_validation() -> void:
	var gs := _fresh()
	var op := gs.outpost
	op.place_module("const_foundation", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	op.place_module("const_pillar", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rp := op.place_module("const_platform", Vector3(39.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	var rh := op.place_module("const_hatch", Vector3(41.0, 2.5, 5.0), 0.0, gs.bag, gs.locker, "surface", 1)
	gs.construction.sync_structures()
	gs.construction.toggle_hatch(String(rh.id))
	gs.construction.damage_structure(String(rp.id), 25)

	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var spath := "user://test_saves/p1_construction.json"
	var svc := SaveService.new(spath)
	t.check(svc.save(gs), "P1: multi-level construction SaveV3 writes cleanly", svc.last_error)
	var back := GameState1B.new(ContentDB.load_default())
	var st := SaveService.new(spath).load_into(back)
	t.check(st == SaveService.Status.OK
		and int(back.outpost.structures[String(rp.id)].elevation) == 1
		and back.construction.hatch_open(String(rh.id))
		and int(back.construction.hp[String(rp.id)]) == 75,
		"P1: SaveV3 round-trips elevation, hatch state and construction HP")
	# Strict rejection of bad construction_4p / bad elevation.
	var bad_dict: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	bad_dict.construction_4p.hp["no_such_id"] = 50
	var bad_svc := SaveService.new("user://test_saves/p1_construction_bad.json")
	var fb := FileAccess.open("user://test_saves/p1_construction_bad.json", FileAccess.WRITE)
	fb.store_string(JSON.stringify(bad_dict))
	fb.close()
	var probe := GameState1B.new(ContentDB.load_default())
	t.check(bad_svc.load_into(probe) == SaveService.Status.INVALID, "P1: bad construction_4p id rejected (INVALID)")
	var bad_elev: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	bad_elev.outpost.structures[0]["elevation"] = 9
	var fb2 := FileAccess.open("user://test_saves/p1_construction_bad2.json", FileAccess.WRITE)
	fb2.store_string(JSON.stringify(bad_elev))
	fb2.close()
	t.check(SaveService.new("user://test_saves/p1_construction_bad2.json").load_into(probe) == SaveService.Status.INVALID,
		"P1: out-of-range outpost elevation rejected (INVALID)")
	svc.delete_save()
	bad_svc.delete_save()
	SaveService.new("user://test_saves/p1_construction_bad2.json").delete_save()


func _gc_no_cycle() -> void:
	var wr: WeakRef = null
	if true:
		var tmp := _fresh()
		tmp.outpost.place_module("const_foundation", Vector3(39.0, 0.0, 5.0), 0.0, tmp.bag, tmp.locker, "surface", 0)
		tmp.construction.sync_structures()
		wr = weakref(tmp)
	t.check(wr != null and wr.get_ref() == null, "P1: ConstructionState holds OutpostState weakly (GameState1B freed cleanly)")
