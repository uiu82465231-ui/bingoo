extends SceneTree
## Focused model checks. Unlike the Standard route, these tests arrange state directly.

var passed := 0
var failed := 0


func _initialize() -> void:
	var state := GameState1B.new(ContentDB.load_default())
	check(state.db.is_valid(), "content definitions are valid")
	test_farming(state)
	test_equipment(state)
	test_tank(state)
	test_relay_and_recovery(state)
	print("PASSED %d FAILED %d" % [passed, failed])
	quit(1 if failed else 0)


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s %s" % ["PASS" if ok else "FAIL", description])


func test_farming(st: GameState1B) -> void:
	st.habitat.enabled = true
	st.habitat.repaired = true
	st.habitat.planters_online = true
	st.habitat.energy_kj = 85.0
	var i := 0
	for seed in ["seed_glowroot", "seed_sungrain", "seed_dewberry"]:
		var uid: String = HabitatStateS14.FIXED_PLOTS.keys()[i]
		i += 1
		st.bag.add(seed, 1)
		st.bag.add("water_raw", 3)
		var planted := st.farm.plant(uid, seed, st.bag)
		check(planted.ok and st.farm.stage(uid) == FarmingState.STAGE_SPROUT, "%s plants a culture" % seed)
		check(st.farm.water(uid, st.bag).ok, "%s uses nutrient water" % seed)
		st.habitat.relay_on = false
		var before := st.farm.to_dict()
		st.farm.tick_ms(25000, true, 1500)
		check(st.farm.to_dict() == before, "%s freezes with the relay off even in rain" % seed)
		st.habitat.relay_on = true
		st.farm.tick_ms(42000)
		check(st.farm.stage(uid) == FarmingState.STAGE_GROWING, "%s resumes when powered" % seed)
		var snapshot := SaveService.new().export_json(st)
		var copy := GameState1B.new(st.db)
		check(SaveService.new().import_json(snapshot, copy) == SaveService.Status.OK and copy.farm.to_dict() == st.farm.to_dict(),
			"%s growing plot round trips" % seed)
		var new_bag := Inventory.new(st.db, 1)
		new_bag.add("ore_cyan", 1)
		# Dewberry requires feeding a second time because its first nutrient charge lasts 60 seconds.
		st.farm.tick_ms(90000)
		if not st.farm.is_mature(uid):
			st.farm.water(uid, st.bag)
			st.farm.tick_ms(90000)
		var harvest := st.farm.harvest(uid, new_bag, st.locker)
		check(harvest.ok and not harvest.to_locker.is_empty() and st.farm.stage(uid) == -1,
			"%s harvest handles a full bag through the locker" % seed)
		check(not st.farm.harvest(uid, new_bag, st.locker).ok, "harvest can't repeat")
		st.bag.take_all()


func test_equipment(st: GameState1B) -> void:
	st.habitat.energy_kj = 24.0
	var reserve := st.habitat.energy_kj
	st.bag.add("glowroot", 2)
	st.bag.add("ore_cyan", 1)
	check(st.craft("craft_oxygen_capsule") != "" and st.habitat.energy_kj == reserve and st.bag.count("glowroot") == 2,
		"habitat crafting is refused away from the fabricator")
	check(st.craft("craft_oxygen_capsule", HabitatControllerS14.FABRICATOR) == "" and st.habitat.energy_kj == reserve - 1.0,
		"successful crafting consumes energy exactly once")
	st.uw.oxygen = 18.0
	check(st.use_oxygen_capsule("oxygen_capsule").ok and st.uw.oxygen == 78.0, "capsule refills the canonical tank")
	check(not st.use_oxygen_capsule("oxygen_capsule").ok and st.uw.oxygen == 78.0, "capsule cannot be reused")
	st.flashlight_charge = 1.0
	st.flashlight_on = true
	st.tick(0.5, true)
	check(is_equal_approx(st.flashlight_charge, 1.0), "modal freezes suit power")
	st.tick(2.0)
	check(not st.flashlight_on and st.flashlight_charge == 0.0, "headlamp consumes canonically and switches off at zero")
	st.bag.add("battery", 1)
	check(st.use_battery() and st.flashlight_charge == 25.0 and not st.use_battery(), "battery boosts once and is consumed")


func test_tank(st: GameState1B) -> void:
	st.uw.oxygen = 20.0
	st.uw.enter_dive(Vector3(52, 0, -75))
	var pressure := st.tick(2.2)
	check(st.uw.oxygen == 20.0 and pressure.oxygen_dmg == 0 and pressure.pressure_dmg == 1,
		"diving leaves oxygen to the suit and retains pressure damage")
	st.habitat.step_air(st.uw, 2.2, 0.0, 1.0)
	check(is_equal_approx(st.uw.oxygen, 17.8), "one canonical tank drain")
	st.uw.surface()
	st.tick(3.0)
	check(is_equal_approx(st.uw.oxygen, 17.8), "surfacing alone grants no oxygen in space survival")
	st.uw.oxygen = 0.0
	st.die(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	check(not st.uw.diving and st.uw.oxygen == HabitatStateS14.EMERGENCY_O2, "Clone Bay recovery provides only the emergency reserve")

func test_relay_and_recovery(st: GameState1B) -> void:
	# Two Energy Crystal crops yield three cells. Feeding them back must lose energy even with free water.
	check(3.0 * HabitatStateS14.RELAY_CELL_KJ < 2.0 * 21.6 + 3.0, "battery-to-relay processing cannot create net energy")
	st.habitat.recovery_bound = true
	var snapshot := SaveService.new().snapshot(st)
	var loaded := GameState1B.new(st.db)
	check(SaveService.new().import_json(JSON.stringify(snapshot), loaded) == SaveService.Status.OK
		and loaded.habitat.recovery_bound, "habitat recovery binding persists")
	snapshot.habitat_s14.erase("recovery_bound")
	check(SaveService.new().import_json(JSON.stringify(snapshot), loaded) == SaveService.Status.OK
		and not loaded.habitat.recovery_bound, "older habitat blocks default to Clone Bay recovery")
