extends SceneTree
## STARLiT Phase 4H Automated QA — Outpost Building, Survival Production & Ship Cargo Expansion.
## Run: godot --headless --path . -s res://tests/qa/test_phase4h_qa.gd

const SAVE_PATH := "user://test_saves/phase4h_qa_save.json"

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		print("  FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	print("=== STARLiT Phase 4H Outpost & Ship Upgrades QA ===")
	InputSetup.ensure_actions()
	_check(InputMap.has_action("build_mode") and InputMap.has_action("build_rotate") and InputMap.has_action("cycle_recipe") and InputMap.has_action("dismantle"),
		"InputMap registers Phase 4H actions (B, Z, Tab, U)")

	# --- Part 1: Pure-Rules Unit Tests ---
	var db := ContentDB.load_default()
	var st := GameState1B.new(db)

	# 1A. Rotated OBB edge-case: center outside Ship ramp keepout (-3.4..3.4, -3.6..2.4),
	#     but rotated 45 deg corner juts into z <= 2.4!
	var edge_pos := Vector3(0.0, 0.0, 2.85)  # center is 0.45m outside z=2.4, half-diag of 1.5x1.1 @ 45deg is ~0.92m > 0.45m
	var v_edge := st.outpost.validate_placement("grow_bed", edge_pos, 45.0)
	_check(not v_edge.ok and String(v_edge.reason).to_lower().contains("ship"),
		"Rotated OBB rejects placement whose center is outside keep-out but corner juts into ship ramp (%s)" % v_edge.reason)

	# 1B. Failed placement keeps materials untouched
	st.bag.add("ore_cyan", 2)
	st.bag.add("ore_violet", 1)
	var bad_place := st.outpost.place_module("field_storage", Vector3(8.0, 0.0, 3.0), 0.0, st.bag, st.locker)
	_check(not bad_place.ok and st.bag.count("ore_cyan") == 2 and st.bag.count("ore_violet") == 1,
		"Failed placement on pond water keeps materials untouched (%s)" % bad_place.reason)

	# 1C. Multi-source deduction (Bag + Locker) deducts once atomically
	st.bag.remove({"ore_cyan": 1})
	st.locker.add("ore_cyan", 1)
	var good_place := st.outpost.place_module("field_storage", Vector3(4.5, 0.0, 3.8), 45.0, st.bag, st.locker)
	_check(good_place.ok and st.bag.count("ore_cyan") == 0 and st.locker.count("ore_cyan") == 0 and st.bag.count("ore_violet") == 0,
		"Multi-source placement deducts atomically from Bag + Locker once (%s)" % String(good_place.get("id", "")))
	var box_id := String(good_place.id)

	# 1D. Partial stack transfer (Storage near full & Bag near full)
	var box: Inventory = st.outpost.structures[box_id].storage
	for _i in range(5):
		box.add("ore_spore", 4)   # fills 5 of 6 slots
	box.add("ore_cyan", 3)        # 6th slot has 3/4 cyan (only 1 space left!)
	st.bag.add("ore_cyan", 3)
	var dep := st.outpost.deposit_to_storage(box_id, st.bag)
	_check(dep.moved == 1 and st.bag.count("ore_cyan") == 2 and box.count("ore_cyan") == 4,
		"Partial deposit moves only what fits (moved=%d, bag_left=%d)" % [dep.moved, st.bag.count("ore_cyan")])
	# Withdraw partial when bag only has room for 1 more cyan in existing stack + 2 empty slots
	var wdr := st.outpost.withdraw_from_storage(box_id, st.bag)
	_check(wdr.moved > 0 and wdr.remaining_in_storage > 0 and st.bag.stacks.size() == st.bag.slots,
		"Partial withdraw fills bag to capacity and leaves remainder in Field Storage")

	# 1E. Power sharing between 2 Water Condensers on 1 Power Unit (2x drain + fair mid-cycle depletion)
	var st2 := GameState1B.new(db)
	st2.locker.add("ore_cyan", 20)
	st2.locker.add("ore_violet", 20)
	st2.locker.add("battery", 5)
	var pu_id := String(st2.outpost.place_module("power_unit", Vector3(3.2, 0.0, 4.0), 0.0, st2.bag, st2.locker).id)
	var c1_id := String(st2.outpost.place_module("water_condenser", Vector3(4.8, 0.0, 4.0), 0.0, st2.bag, st2.locker).id)
	var c2_id := String(st2.outpost.place_module("water_condenser", Vector3(3.2, 0.0, 5.8), 0.0, st2.bag, st2.locker).id)
	st2.outpost.insert_battery(pu_id, st2.bag, st2.locker)   # 60,000 ms
	_check(st2.outpost.connected_machines(pu_id).size() == 2, "Power Unit links both Water Condensers within 7.5m")
	st2.outpost.tick_ms(20000, true)   # 20s x 2 machines = 40,000 ms drained; both produce +1 water
	_check(int(st2.outpost.structures[c1_id].water_units) == 1 and int(st2.outpost.structures[c2_id].water_units) == 1 and int(st2.outpost.structures[pu_id].power_ms) == 20000,
		"Two condensers share Power Unit (both water=1, power_ms=20000)")
	st2.outpost.tick_ms(20000, true)   # only 20,000 ms left -> each gets 10,000 ms fair slice, power hits 0
	_check(int(st2.outpost.structures[pu_id].power_ms) == 0 and int(st2.outpost.structures[c1_id].progress_ms) == 10000 and int(st2.outpost.structures[c2_id].progress_ms) == 10000,
		"Mid-cycle power depletion splits remaining 20s fairly (10s each) and pauses")

	# 1F. Off-chunk 60s parity (standing by machine vs exploring away)
	var sim_near := GameState1B.new(db)
	var sim_far := GameState1B.new(db)
	for sim in [sim_near, sim_far]:
		sim.locker.add("ore_cyan", 10)
		sim.locker.add("ore_violet", 10)
		sim.locker.add("battery", 3)
		sim.locker.add("wetland_pollen", 2)
		var pid := String(sim.outpost.place_module("power_unit", Vector3(3.2, 0.0, 4.0), 0.0, sim.bag, sim.locker).id)
		var cid := String(sim.outpost.place_module("water_condenser", Vector3(4.8, 0.0, 4.0), 0.0, sim.bag, sim.locker).id)
		var gid := String(sim.outpost.place_module("grow_bed", Vector3(3.2, 0.0, 5.8), 0.0, sim.bag, sim.locker).id)
		sim.outpost.insert_battery(pid, sim.bag, sim.locker)
		sim.outpost.plant_grow_bed(gid, sim.bag, sim.locker)
		sim.bag.add("water_clean", 1)
		sim.outpost.water_grow_bed(gid, sim.bag)
	# Tick 60s in 1s chunks for near vs 600ms chunks for far
	for _i in range(60):
		sim_near.tick(1.0)
	for _i in range(100):
		sim_far.tick(0.6)
	_check(sim_near.outpost.to_dict() == sim_far.outpost.to_dict(),
		"60s standing by outpost equals 60s exploring off-chunk (water=3, grow=Ready x2)")

	# 1G. Spore moon pauses outpost simulation
	var before_moon := sim_near.outpost.to_dict()
	sim_near.planet_id = "spore_moon"
	sim_near.tick(30.0)
	_check(sim_near.outpost.to_dict() == before_moon, "Outpost timers pause while away on Spore moon")

	# 1H. Dismantle blocked when items/water/produce present, succeeds & refunds when empty
	var block_dismantle := st.outpost.dismantle(box_id, st.bag, st.locker)
	_check(not block_dismantle.ok, "Dismantle blocked on non-empty Field Storage (%s)" % block_dismantle.reason)
	box.stacks.clear()
	var ok_dismantle := st.outpost.dismantle(box_id, st.bag, st.locker)
	_check(ok_dismantle.ok and not st.outpost.structures.has(box_id), "Dismantle succeeds when empty and refunds materials")

	# 1I. Strict SaveV3 validation rejects fractional ms & unknown modules
	var bad_save := sim_near.outpost.to_dict()
	bad_save.structures[0]["power_ms"] = 123.5
	_check(not OutpostState.new(db).load_dict(bad_save).is_empty(), "SaveV3 loader rejects fractional power_ms")

	# --- Part 2: F5 Scene End-to-End Integration (First Deliverable + Full Loop) ---
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	# Create a pre-4H (4G) save WITHOUT an "outpost" block, with 3/3 Guardian Cores & Nav Core active
	var pre4h := GameState1B.new(db)
	pre4h.guardians.mark_defeated("vespara")
	pre4h.guardians.cores = ["brood_core", "crystal_core", "abyssal_core"]
	pre4h.guardians.nav_core_activated = true
	pre4h.guardians.unlocked_planets = ["cinder_spire"]
	pre4h.uw.equipment["basic_rebreather"] = true
	pre4h.locker.add("ore_cyan", 10)
	pre4h.locker.add("ore_violet", 10)
	pre4h.locker.add("battery", 3)
	pre4h.locker.add("wetland_pollen", 2)
	var pre_svc := SaveService.new(SAVE_PATH)
	var snap := pre_svc.snapshot(pre4h)
	snap.erase("outpost")   # simulate pre-4H 4G save!
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()

	var packed := load("res://scenes/world/forest_landing.tscn") as PackedScene
	var scene := packed.instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	root.add_child(scene)
	await _wait_frames(12)

	_check(scene.state.guardians.cores_count() == 3 and scene.state.guardians.nav_core_activated and scene.state.uw.has_gear("basic_rebreather"),
		"Pre-4H SaveV3 loads cleanly preserving 4G Guardian Cores, Nav Core & 4F diving gear")

	# First Deliverable: Step outside ship -> Build Mode [B] -> place Field Storage -> deposit -> press K -> reload!
	scene.player.global_position = Vector3(3.2, 0.0, 3.8)
	await _wait_frames(4)
	scene.outpost_ctl.toggle_build_mode()
	_check(scene.outpost_ctl.build_mode and scene.player.build_mode_active, "Build mode [B] activates and suppresses shoot/click-move")
	scene.outpost_ctl.set_ghost_for_test("field_storage", Vector3(4.6, 0.0, 3.8), 90.0)
	var placed := scene.outpost_ctl.confirm_placement()
	_check(placed.ok and scene.state.outpost.structures.size() == 1, "Placed Field Storage outside ship in F5 (%s)" % String(placed.get("id", "")))
	scene.outpost_ctl.exit_build_mode()

	# Deposit items into Field Storage
	scene.state.bag.add("ore_cyan", 2)
	scene.state.bag.add("ore_violet", 1)
	var placed_id := String(placed.id)
	var it_box: Interactable = scene.outpost_ctl._nodes[placed_id].root.get_node("Use")
	scene.outpost_ctl.interact(it_box)
	_check((scene.state.outpost.structures[placed_id].storage as Inventory).total() == 3 and scene.state.bag.is_empty(),
		"Deposited 3 items into Field Storage in F5")

	# Craft Ship Cargo Expansion via explicit Locker Recipe Selector ([Tab] + [C])
	scene.player.global_position = Vector3(-0.6, 0.0, -0.6)
	await _wait_frames(4)
	var found_exp := false
	for _i in range(10):
		if String(scene.outpost_ctl.selected_locker_recipe().get("id", "")) == "craft_cargo_expansion":
			found_exp = true
			break
		scene.outpost_ctl.cycle_locker_recipe()
	_check(found_exp, "Cargo Locker [Tab] selector finds Ship Cargo Expansion explicitly")
	scene.outpost_ctl.craft_selected_at_locker()
	_check(scene.state.outpost.cargo_level == 1 and scene.state.bag.slots == 8,
		"Ship Cargo Expansion upgraded Explorer Bag 5 -> 8 slots (4V starter bag)")

	# Fill 4 bag slots to verify the expanded bag (8 slots since 4V) persists through K-save & reload!
	scene.state.bag.add("ore_cyan", 1)
	scene.state.bag.add("ore_violet", 1)
	scene.state.bag.add("battery", 1)
	scene.state.bag.add("wetland_pollen", 1)
	_check(scene.state.bag.stacks.size() == 4, "Expanded 8-slot bag holds 4 distinct item stacks")

	# Press K (save), free scene, reload from disk
	_check(scene.save_game(), "SaveV3 with Outpost + Cargo Expansion succeeded")
	scene.queue_free()
	await _wait_frames(4)

	var scene2 := packed.instantiate() as ForestLanding
	scene2.save_path = SAVE_PATH
	root.add_child(scene2)
	await _wait_frames(12)

	var restored_ok := scene2.state.outpost.structures.has(placed_id)
	var restored_box: Dictionary = scene2.state.outpost.structures.get(placed_id, {})
	_check(restored_ok and restored_box.position.distance_to(Vector3(4.6, 0.0, 3.8)) < 0.05 and int(restored_box.rotation_deg) == 90 and (restored_box.storage as Inventory).total() == 3,
		"Reload restored Field Storage at exact pos/rot (90°) with all 3 items intact")
	_check(scene2.state.outpost.cargo_level == 1 and scene2.state.bag.slots == 8 and scene2.state.bag.stacks.size() == 4,
		"Reload preserved Ship Cargo Expansion (8 slots, 4V) and all 4 bag stacks")
	_check(scene2.state.guardians.cores_count() == 3 and scene2.state.guardians.nav_core_activated,
		"Reload still preserves Phase 4G Guardian Cores & Nav Core")

	# Full 4-module Outpost loop: Power -> Water Condenser -> Grow Bed -> Harvest -> Ration
	scene2.player.global_position = Vector3(3.2, 0.0, 5.2)
	scene2.outpost_ctl.toggle_build_mode()
	# Phase 4M: wildlife nests are protected (1.0 m keep-out). The condenser used to stand at (5.0, 5.8),
	# its edge 0.55 m from the Crystal nest at (6.2, 6.4); power unit and condenser moved 0.8 / 1.0 m west.
	scene2.outpost_ctl.set_ghost_for_test("power_unit", Vector3(2.6, 0.0, 5.8), 0.0)
	var pu_res := scene2.outpost_ctl.confirm_placement()
	scene2.outpost_ctl.set_ghost_for_test("water_condenser", Vector3(4.0, 0.0, 5.8), 0.0)
	var wc_res := scene2.outpost_ctl.confirm_placement()
	scene2.outpost_ctl.set_ghost_for_test("grow_bed", Vector3(4.6, 0.0, 7.6), 0.0)
	var gb_res := scene2.outpost_ctl.confirm_placement()
	scene2.outpost_ctl.exit_build_mode()
	_check(pu_res.ok and wc_res.ok and gb_res.ok and scene2.state.outpost.structures.size() == 4,
		"All 4 outpost modules placed cleanly in Ship Landing Yard")

	# Power + Condense + Plant + Water from Condenser + Grow + Harvest
	scene2.outpost_ctl.interact(scene2.outpost_ctl._nodes[pu_res.id].root.get_node("Use"))
	scene2.state.outpost.tick_ms(22000, true)   # +1 water condensed
	_check(int(scene2.state.outpost.structures[wc_res.id].water_units) == 1, "Water Condenser produced 1 Clean water")
	scene2.outpost_ctl.interact(scene2.outpost_ctl._nodes[gb_res.id].root.get_node("Use"))  # plant pollen
	scene2.outpost_ctl.interact(scene2.outpost_ctl._nodes[gb_res.id].root.get_node("Use"))  # water directly from nearby Condenser!
	_check(scene2.state.outpost.structures[gb_res.id].watered == true and int(scene2.state.outpost.structures[wc_res.id].water_units) == 0,
		"Grow Bed watered directly from nearby Water Condenser")
	scene2.state.outpost.tick_ms(32000, true)   # crop matures to stage 4 (Ready x2)
	scene2.outpost_ctl.interact(scene2.outpost_ctl._nodes[gb_res.id].root.get_node("Use"))  # harvest!
	_check(scene2.state.bag.count("fruit_forest") == 2, "Harvested 2 Forest fruit from Grow Bed")

	# Cleanup
	scene2.queue_free()
	await _wait_frames(3)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
