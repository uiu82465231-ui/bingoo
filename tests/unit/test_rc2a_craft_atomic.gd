extends RefCounted
## RC2-A BUG-07B regression suite: Atomic crafting transactions and rollback.
## Verifies exact item & energy totals before and after every operation:
##   - Successful craft (Habitat Fabricator + standard)
##   - Missing inputs
##   - Full inventory + bounded locker (zero input or energy loss)
##   - Partial output capacity on multi-output recipe (count=2, only 1 slot space left -> full rollback!)
##   - Insufficient energy (< 1.0 kJ) and unpowered habitat
##   - Repeated button press (second call with insufficient inputs is atomic no-op)
##   - Multi-output recipe success (craft_capture_capsule_basic -> +2 outputs, single deduction)
##   - Batch crafting (SandboxState4S.craft_batch_supply success & full-storage rollback)
##   - Failed station requirement (Habitat Fabricator recipe invoked without station_id)
##   - Upgrade precondition (already owned / missing materials -> weapon_tier unchanged)
##   - Save/reload following failed craft preserves exact pre-failure totals.

const SAVE_PATH := "user://test_saves/rc2a_craft_atomic.json"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	var db := ContentDB.load_default()
	var saver := SaveService.new(SAVE_PATH)
	saver.delete_save()

	# 1. Successful Habitat Fabricator craft: inputs -1x, output +1x, energy -1.0 kJ once
	var gs := GameState1B.new(db)
	gs.habitat.enabled = true
	gs.habitat.repaired = true
	gs.habitat.energy_kj = 20.0
	gs.bag.add("glowroot", 2)
	gs.bag.add("ore_cyan", 1)
	var err_ok := gs.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_ok == "" and gs.bag.count("oxygen_capsule") == 1 and gs.bag.count("glowroot") == 0
		and gs.bag.count("ore_cyan") == 0 and is_equal_approx(gs.habitat.energy_kj, 19.0),
		"RC2-A 07B: successful craft deducts inputs once, grants output once, draws 1.0 kJ once",
		"err=%s o2=%d glow=%d cyan=%d kj=%.2f" % [err_ok, gs.bag.count("oxygen_capsule"), gs.bag.count("glowroot"), gs.bag.count("ore_cyan"), gs.habitat.energy_kj])

	# 2. Repeated button press with no inputs left -> atomic no-op (no negative counts, no energy drain, no free output)
	var err_rep := gs.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_rep != "" and gs.bag.count("oxygen_capsule") == 1 and is_equal_approx(gs.habitat.energy_kj, 19.0),
		"RC2-A 07B: repeated button press after depletion changes nothing", "err=%s" % err_rep)

	# 3. Missing inputs -> exact partial inputs and energy preserved
	gs.bag.add("glowroot", 1)
	var err_miss := gs.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_miss != "" and gs.bag.count("glowroot") == 1 and gs.bag.count("oxygen_capsule") == 1
		and is_equal_approx(gs.habitat.energy_kj, 19.0),
		"RC2-A 07B: missing inputs preserves partial materials and energy")

	# 4. Failed station requirement (wrong / empty station_id)
	gs.bag.add("glowroot", 1)
	gs.bag.add("ore_cyan", 1)
	var err_st := gs.craft("craft_oxygen_capsule", "")
	t.check(err_st != "" and gs.bag.count("glowroot") == 2 and gs.bag.count("ore_cyan") == 1
		and gs.bag.count("oxygen_capsule") == 1 and is_equal_approx(gs.habitat.energy_kj, 19.0),
		"RC2-A 07B: failed station requirement preserves inputs and energy")

	# 5. Insufficient energy (< 1.0 kJ) and unpowered relay
	gs.habitat.energy_kj = 0.5
	var err_e := gs.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_e != "" and gs.bag.count("glowroot") == 2 and gs.bag.count("ore_cyan") == 1
		and is_equal_approx(gs.habitat.energy_kj, 0.5),
		"RC2-A 07B: insufficient energy (<1.0 kJ) preserves inputs and remaining energy")
	gs.habitat.energy_kj = 10.0
	gs.habitat.relay_on = false
	var err_off := gs.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_off != "" and gs.bag.count("glowroot") == 2 and is_equal_approx(gs.habitat.energy_kj, 10.0),
		"RC2-A 07B: relay offline preserves inputs and energy")
	gs.habitat.relay_on = true

	# 6. Full inventory + bounded full locker: craft MUST reject cleanly with ZERO input or energy loss!
	var full := GameState1B.new(db)
	full.habitat.enabled = true
	full.habitat.repaired = true
	full.habitat.energy_kj = 15.0
	full.bag.slots = 2
	full.locker.slots = 1
	full.bag.add("glowroot", 4)
	full.bag.add("ore_cyan", 4)
	full.locker.add("ore_violet", 2)
	var err_full := full.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_full != "" and full.bag.count("glowroot") == 4 and full.bag.count("ore_cyan") == 4
		and full.bag.count("oxygen_capsule") == 0 and full.locker.count("oxygen_capsule") == 0
		and full.locker.count("ore_violet") == 2 and is_equal_approx(full.habitat.energy_kj, 15.0),
		"RC2-A 07B: full bag + full bounded locker rolls back completely (zero input/energy loss)",
		"err=%s glow=%d cyan=%d o2=%d kj=%.2f" % [err_full, full.bag.count("glowroot"), full.bag.count("ore_cyan"), full.bag.count("oxygen_capsule"), full.habitat.energy_kj])

	# 7. Freed-slot craft succeeds when removing an exact input stack frees room for the output!
	var freed := GameState1B.new(db)
	freed.habitat.enabled = true
	freed.habitat.repaired = true
	freed.habitat.energy_kj = 12.0
	freed.bag.slots = 2
	freed.locker.slots = 1
	freed.bag.add("glowroot", 2)
	freed.bag.add("ore_cyan", 1)
	freed.locker.add("ore_violet", 2)
	var err_freed := freed.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR)
	t.check(err_freed == "" and freed.bag.count("oxygen_capsule") == 1 and freed.bag.count("glowroot") == 0
		and freed.bag.count("ore_cyan") == 0 and is_equal_approx(freed.habitat.energy_kj, 11.0),
		"RC2-A 07B: craft succeeds when consuming inputs frees a bag slot for output", "err=%s" % err_freed)

	# 8. Multi-output recipe (craft_capture_capsule_basic -> output count 2):
	#    (a) Partial output capacity (only 1 space left across bag+locker for a 2-output recipe) -> FULL rejection!
	var cap_max := db.max_stack("capture_capsule_basic")
	var part := GameState1B.new(db)
	part.bag.slots = 3
	part.locker.slots = 1
	part.bag.add("bio_filament", 3)
	part.bag.add("ore_cyan", 3)
	part.bag.add("capture_capsule_basic", cap_max - 1)   # Exactly 1 space left in bag!
	part.locker.add("ore_violet", 1)                     # Locker full (0 space left)
	var err_part := part.craft("craft_capture_capsule_basic")
	t.check(err_part != "" and part.bag.count("bio_filament") == 3 and part.bag.count("ore_cyan") == 3
		and part.bag.count("capture_capsule_basic") == cap_max - 1 and part.locker.count("capture_capsule_basic") == 0,
		"RC2-A 07B: partial output capacity (1/2) on multi-output recipe rejects atomically with 0 loss",
		"err=%s fil=%d cyan=%d cap=%d" % [err_part, part.bag.count("bio_filament"), part.bag.count("ore_cyan"), part.bag.count("capture_capsule_basic")])
	#    (b) Sufficient space (2 spaces left) -> succeeds cleanly with +2 outputs and exact single deduction!
	part.bag.remove({"capture_capsule_basic": 1})        # Now 2 spaces left
	var err_multi := part.craft("craft_capture_capsule_basic")
	t.check(err_multi == "" and part.bag.count("bio_filament") == 2 and part.bag.count("ore_cyan") == 2
		and part.bag.count("capture_capsule_basic") == cap_max,
		"RC2-A 07B: multi-output recipe grants full count (2) and deducts inputs once", "err=%s" % err_multi)

	# 9. Upgrade precondition & non-mutation on failed craft (craft_weapon_t2)
	var up := GameState1B.new(db)
	var w2 := db.recipe("craft_weapon_t2")
	t.check(not w2.is_empty(), "RC2-A 07B: craft_weapon_t2 recipe exists")
	if not w2.is_empty():
		var err_up_miss := up.craft("craft_weapon_t2")
		t.check(err_up_miss != "" and up.guardians.weapon_tier == 1,
			"RC2-A 07B: failed weapon upgrade leaves weapon_tier unchanged")
		for st in w2.inputs:
			up.bag.add(String(st.item_id), int(st.count) * 2)
		var err_up_ok := up.craft("craft_weapon_t2")
		t.check(err_up_ok == "" and up.guardians.weapon_tier == 2,
			"RC2-A 07B: valid weapon upgrade succeeds once")
		var bag_after_up := JSON.stringify(up.bag.to_array())
		var err_up_dup := up.craft("craft_weapon_t2")
		t.check(err_up_dup != "" and up.guardians.weapon_tier == 2 and JSON.stringify(up.bag.to_array()) == bag_after_up,
			"RC2-A 07B: repeated upgrade craft rejects without deducting materials")

	# 10. Batch crafting (SandboxState4S.craft_batch_supply): full storage rejects atomically; valid batch succeeds
	var sb_gs := GameState1B.new(db)
	var supplies := sb_gs.s4s.supplies()
	t.check(not supplies.is_empty(), "RC2-A 07B: batch crafting supplies available")
	if not supplies.is_empty():
		var sup: Dictionary = supplies[0]
		var sid := String(sup.id)
		var scost: Dictionary = sup.cost
		var b_bag := Inventory.new(db, 1)
		var b_lock := Inventory.new(db, 0)
		b_bag.add("ore_violet", 1)
		for k in scost:
			b_lock.add(String(k), int(scost[k]) * 3)
		b_lock.slots = b_lock.stacks.size()  # Bounded full locker with zero spare slots
		var lock_before := JSON.stringify(b_lock.to_array())
		var bres_fail := sb_gs.s4s.craft_batch_supply(sid, 2, b_bag, b_lock)
		t.check(not bool(bres_fail.ok) and JSON.stringify(b_lock.to_array()) == lock_before and b_bag.count(sid) == 0 and b_lock.count(sid) == 0,
			"RC2-A 07B: batch crafting with full storage rejects atomically without consuming materials", str(bres_fail))
		b_lock.slots = 0  # Allow output placement
		var bres_ok := sb_gs.s4s.craft_batch_supply(sid, 2, b_bag, b_lock)
		var expected_left_ok := true
		for k in scost:
			if b_lock.count(String(k)) != int(scost[k]):
				expected_left_ok = false
		t.check(bool(bres_ok.ok) and expected_left_ok and (b_bag.count(sid) + b_lock.count(sid)) == 2,
			"RC2-A 07B: batch crafting qty=2 deducts 2x cost and grants exactly 2 outputs", str(bres_ok))

	# 11. Save/reload after failed craft preserves exact item totals and energy totals
	t.check(saver.save(full), "RC2-A 07B: save following failed craft succeeds")
	var reloaded := GameState1B.new(db)
	t.check(saver.load_into(reloaded) == SaveService.Status.OK
		and reloaded.bag.count("glowroot") == 4 and reloaded.bag.count("ore_cyan") == 4
		and reloaded.bag.count("oxygen_capsule") == 0 and reloaded.locker.count("oxygen_capsule") == 0
		and reloaded.locker.count("ore_violet") == 2 and is_equal_approx(reloaded.habitat.energy_kj, 15.0),
		"RC2-A 07B: save/reload following failed craft preserves exact item and energy totals")

	saver.delete_save()
