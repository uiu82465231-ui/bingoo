extends RefCounted
## Capsule charge persistence: SpaceshipState.energy_stored_kj (the live charge inside the +500 kJ Guardian Energy Capsule reserve) survives
## SaveV3. Capacity (+500 kJ), output (+120 kW) and activation come from the validated Guardian block and are checked SEPARATELY from the
## stored charge. Legacy saves (no field) keep the established default (0 kJ). Invalid values are refused, never clamped silently.
## Every state here is built through the real rules path: 3 Guardian defeats -> first-clear materials -> Capsule build (15 s) -> activate -> tick.

const DIR := "user://test_saves/capsule_charge"
const SAVE := DIR + "/charge.json"
const EPS := 0.000001
var t
var db: ContentDB


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	db = ContentDB.load_default()
	_baseline_and_reproduction()
	_empty_partial_full()
	_activation_separate_from_charge()
	_repeated_save_reload()
	_conservation_after_reload()
	_legacy_defaults()
	_invalid_values()
	_default_ship_still_saved()
	_not_active_has_no_capacity()
	SaveService.new(SAVE).delete_save()


# --- fixtures ---------------------------------------------------------------------------------------------------------------------------

func _active_state() -> GameState1B:
	var gs := GameState1B.new(db)
	gs.set_location("ship")
	for gid in ["vespara", "kryolith", "neravoss"]:
		gs.guardians.mark_discovered(gid)
		gs.guardians.mark_scanned(gid)
		gs.guardians.mark_defeated(gid)
		gs.guardians.claim_reward(gid, gs.bag, gs.locker)
		gs.guardian4r.on_first_clear_claimed(gid, gs.bag, gs.locker)
	var sb := gs.guardian4r.start_capsule_build(gs.bag, gs.locker)
	t.check(bool(sb.ok), "fixture: the Capsule build starts (%s)" % str(sb.get("reason", "")))
	for _i in 160:
		gs.tick(0.1)
	var act := gs.guardian4r.activate_capsule()
	t.check(bool(act.ok) and gs.guardian4r.capsule_state == "active", "fixture: Capsule activated")
	return gs


func _charged(seconds: float) -> GameState1B:
	var gs := _active_state()
	var n := int(roundf(seconds / 0.1))
	for _i in n:
		gs.tick(0.1)
	return gs


func _probe(gs: GameState1B) -> Dictionary:
	var m := gs.ship.metrics()
	return {
		"state": gs.guardian4r.capsule_state,
		"kw": int(m.power_gen_kw),
		"cap": int(m.energy_reserve_kj),
		"stored": float(gs.ship.energy_stored_kj),
		"balance": int(m.power_balance_kw),
	}


func _roundtrip_fresh(gs: GameState1B) -> GameState1B:
	var svc := SaveService.new(SAVE)
	var ok := svc.save(gs, false, true)
	t.check(ok, "save writes (%s)" % svc.last_error)
	var fresh := GameState1B.new(db)
	var st := svc.load_into(fresh)
	t.check(st == SaveService.Status.OK, "load into a brand-new state (%s)" % svc.last_error)
	return fresh


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= EPS


func _file() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d as Dictionary if d is Dictionary else {}


func _write_file(d: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


# --- 1. baseline + the reported reset ----------------------------------------------------------------------------------------------------

func _baseline_and_reproduction() -> void:
	var gs := _charged(4.0)
	var b := _probe(gs)
	t.check(b.state == "active" and b.cap == 500 and b.stored > 0.0 and b.stored < 500.0,
		"REPRO: a legitimately activated Capsule holds a PARTIAL charge before saving (state=%s cap=%d kJ stored=%.3f kJ balance=%d kW)" % [b.state, b.cap, b.stored, b.balance])
	var fresh := _roundtrip_fresh(gs)
	var a := _probe(fresh)
	t.check(a.state == "active" and a.kw == b.kw and a.cap == b.cap,
		"REPRO: activation, +120 kW class output and +500 kJ capacity are back right after load (kw %d, cap %d)" % [a.kw, a.cap])
	t.check(_near(a.stored, b.stored),
		"REPRO: the stored charge is back right after load, before any simulation (before %.6f kJ, after %.6f kJ)" % [b.stored, a.stored])
	t.check(int(fresh.guardian4r.capsule_energy_reserve_kj()) == 500 and int(fresh.guardian4r.capsule_power_bonus_kw()) == 120,
		"REPRO: the Guardian block restores +120 kW / +500 kJ")


# --- 2. empty / partial / full -----------------------------------------------------------------------------------------------------------

func _empty_partial_full() -> void:
	var gs := _active_state()
	gs.ship.energy_stored_kj = 0.0
	var f0 := _roundtrip_fresh(gs)
	t.check(f0.ship.energy_stored_kj == 0.0 and f0.guardian4r.capsule_state == "active", "empty charge: 0 kJ stays 0 kJ, Capsule still active")
	t.check(not (_file().get("ship_4p", {}) as Dictionary).has("energy_stored_kj"), "empty charge: nothing extra is written (the block stays as before)")

	gs.ship.energy_stored_kj = 123.456
	var f1 := _roundtrip_fresh(gs)
	t.check(_near(f1.ship.energy_stored_kj, 123.456), "partial charge: 123.456 kJ restored (%.6f)" % f1.ship.energy_stored_kj)

	gs.ship.energy_stored_kj = 500.0
	var f2 := _roundtrip_fresh(gs)
	t.check(f2.ship.energy_stored_kj == 500.0 and int(f2.ship.metrics().energy_reserve_kj) == 500, "full charge: 500 of 500 kJ restored")

	# A tiny non-zero charge is not rounded away and the in-place load also restores it.
	gs.ship.energy_stored_kj = 0.25
	var svc := SaveService.new(SAVE)
	svc.save(gs, false, true)
	var other := _active_state()
	other.ship.energy_stored_kj = 400.0
	var st := svc.load_into(other)
	t.check(st == SaveService.Status.OK and _near(other.ship.energy_stored_kj, 0.25), "in-place load replaces a different live charge (400 -> %.3f)" % other.ship.energy_stored_kj)


# --- 3. activation / output / capacity are not the charge ------------------------------------------------------------------------------

func _activation_separate_from_charge() -> void:
	var gs := _active_state()
	var base_kw := int(gs.ship.metrics().power_gen_kw) - 120
	for charge in [0.0, 1.0, 250.0, 500.0]:
		gs.ship.energy_stored_kj = charge
		var f := _roundtrip_fresh(gs)
		var m := f.ship.metrics()
		t.check(f.guardian4r.capsule_state == "active" and int(m.power_gen_kw) == base_kw + 120 and int(m.energy_reserve_kj) == 500 and _near(f.ship.energy_stored_kj, charge),
			"charge %.0f kJ: active, +120 kW (%d kW total) and +500 kJ capacity are independent of it" % [charge, m.power_gen_kw])
	# Same activation facts with the charge removed from the file: the Guardian block alone provides them.
	gs.ship.energy_stored_kj = 200.0
	SaveService.new(SAVE).save(gs, false, true)
	var d := _file()
	if d.has("ship_4p"):
		(d.ship_4p as Dictionary).erase("energy_stored_kj")
	_write_file(d)
	var f2 := GameState1B.new(db)
	var st := SaveService.new(SAVE).load_into(f2)
	var m2 := f2.ship.metrics()
	t.check(st == SaveService.Status.OK and f2.guardian4r.capsule_state == "active" and int(m2.power_gen_kw) == base_kw + 120 and int(m2.energy_reserve_kj) == 500 and f2.ship.energy_stored_kj == 0.0,
		"without the field: Capsule active, +120 kW, +500 kJ capacity, charge defaults to 0 kJ")


# --- 4. repeated save / reload --------------------------------------------------------------------------------------------------------

func _repeated_save_reload() -> void:
	var gs := _charged(3.0)
	var first := float(gs.ship.energy_stored_kj)
	var cur := gs
	var stable := true
	var prev_text := ""
	for i in 6:
		cur = _roundtrip_fresh(cur)
		if not _near(cur.ship.energy_stored_kj, first):
			stable = false
		var text := JSON.stringify((_file().get("ship_4p", {}) as Dictionary))
		if i > 0 and text != prev_text:
			stable = false
		prev_text = text
	t.check(stable, "6 save/reload cycles: the charge stays %.6f kJ and the ship_4p block is byte-identical every time" % first)
	# In-place cycles on one object.
	var svc := SaveService.new(SAVE)
	var ok := true
	for _i in 4:
		svc.save(cur, false, true)
		cur.reset_new_game()
		if svc.load_into(cur) != SaveService.Status.OK or not _near(cur.ship.energy_stored_kj, first):
			ok = false
	t.check(ok, "4 save / reset_new_game / load-in-place cycles keep the charge")


# --- 5. energy conservation ---------------------------------------------------------------------------------------------------------------

func _conservation_after_reload() -> void:
	var a := _charged(2.0)
	var fresh := _roundtrip_fresh(a)
	for _i in 30:
		a.tick(0.1)
		fresh.tick(0.1)
	t.check(_near(a.ship.energy_stored_kj, fresh.ship.energy_stored_kj),
		"3 s after a reload the charge equals the uninterrupted twin (%.6f vs %.6f kJ): no energy created or lost by saving" % [a.ship.energy_stored_kj, fresh.ship.energy_stored_kj])
	var cap := float(fresh.ship.metrics().energy_reserve_kj)
	for _i in 60000 / 100:
		fresh.tick(0.1)
	t.check(fresh.ship.energy_stored_kj <= cap + EPS and fresh.ship.energy_stored_kj >= 0.0, "long play after a reload never exceeds the 500 kJ capacity (%.3f)" % fresh.ship.energy_stored_kj)
	# consume_reserve_kj conserves: stored - amount, refusal leaves it untouched, survives a reload.
	fresh.ship.energy_stored_kj = 300.0
	var took := fresh.ship.consume_reserve_kj(120.0)
	t.check(took and _near(fresh.ship.energy_stored_kj, 180.0), "consuming 120 kJ leaves exactly 180 kJ")
	var again := _roundtrip_fresh(fresh)
	t.check(_near(again.ship.energy_stored_kj, 180.0), "the 180 kJ left after consuming survive a reload")
	var refused := not again.ship.consume_reserve_kj(500.0) and _near(again.ship.energy_stored_kj, 180.0)
	t.check(refused, "consuming more than is stored is refused and changes nothing")


# --- 6. legacy saves -------------------------------------------------------------------------------------------------------------------------

func _legacy_defaults() -> void:
	# (a) ship_4p block without the field (every save written before this change): write a charged state, then strip the field like an old build.
	var gs := _charged(3.0)
	SaveService.new(SAVE).save(gs, false, true)
	var d := _file()
	if d.has("ship_4p"):
		(d.ship_4p as Dictionary).erase("energy_stored_kj")
	_write_file(d)
	var f := GameState1B.new(db)
	var st := SaveService.new(SAVE).load_into(f)
	t.check(st == SaveService.Status.OK and f.ship.energy_stored_kj == 0.0 and f.guardian4r.capsule_state == "active",
		"legacy: a save without the charge field loads with 0 kJ (established default), Capsule still active")
	# (a2) no ship_4p block at all with an active Capsule (a default ship written by an old build).
	d = _file()
	d.erase("ship_4p")
	_write_file(d)
	var f2 := GameState1B.new(db)
	var stb := SaveService.new(SAVE).load_into(f2)
	t.check(stb == SaveService.Status.OK and f2.ship.energy_stored_kj == 0.0 and int(f2.ship.metrics().energy_reserve_kj) == 500,
		"legacy: no ship_4p block at all -> 0 kJ charge, 500 kJ capacity from the Guardian block")
	# (b) the committed SaveV1 / SaveV2 fixtures have no ship block at all.
	for fx in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json"]:
		var user_copy := DIR + "/legacy_fx.json"
		var fh := FileAccess.open(user_copy, FileAccess.WRITE)
		fh.store_string(FileAccess.get_file_as_string(fx))
		fh.close()
		var s2 := GameState1B.new(db)
		var st2 := SaveService.new(user_copy).load_into(s2)
		t.check(st2 == SaveService.Status.OK and s2.ship.energy_stored_kj == 0.0, "legacy %s loads with 0 kJ" % fx.get_file())
		SaveService.new(user_copy).delete_save()


# --- 7. invalid values ---------------------------------------------------------------------------------------------------------------------

func _invalid_values() -> void:
	var gs := _active_state()
	gs.ship.energy_stored_kj = 100.0
	var good_block := gs.ship.to_dict()
	t.check(_near(float(good_block.get("energy_stored_kj", -1.0)), 100.0), "to_dict writes the charge when it is above 0")
	var bad := {
		"negative": -1.0, "over capacity": 500.5, "huge": 1.0e12, "string": "300", "null": null, "array": [1], "bool": true,
		"NaN": NAN, "infinity": INF, "negative infinity": -INF,
	}
	for name in bad:
		var s := GameState1B.new(db)
		var g := _active_state()
		g.ship.energy_stored_kj = 100.0
		var block := g.ship.to_dict()
		block["energy_stored_kj"] = bad[name]
		var before_charge := 77.0
		s.ship.energy_stored_kj = before_charge
		var err := s.ship.load_dict(block)
		t.check(err.contains("energy_stored_kj"), "invalid charge (%s) is refused with a ship_4p error (%s)" % [name, err])
	# Whole-file level: a bad charge makes the load fail and leaves the live state untouched (no partial restore).
	var svc := SaveService.new(SAVE)
	svc.save(gs, false, true)
	var d := _file()
	t.check(d.has("ship_4p"), "the charged ship block is in the file")
	if not d.has("ship_4p"):
		return
	(d.ship_4p as Dictionary)["energy_stored_kj"] = -5.0
	_write_file(d)
	var live := _active_state()
	live.ship.energy_stored_kj = 42.0
	var st := svc.load_into(live)
	t.check(st != SaveService.Status.OK and _near(live.ship.energy_stored_kj, 42.0) and live.guardian4r.capsule_state == "active",
		"a file with a negative charge is refused as a whole and the live state is untouched (status %s)" % SaveService.status_name(st))
	# Charge above the capacity derived from the loaded Guardian block.
	d = _file()
	(d.ship_4p as Dictionary)["energy_stored_kj"] = 501.0
	_write_file(d)
	var st2 := svc.load_into(live)
	t.check(st2 != SaveService.Status.OK and _near(live.ship.energy_stored_kj, 42.0), "a charge above the 500 kJ capacity is refused (not clamped)")


# --- 8. a ship with nothing built still saves its charge -----------------------------------------------------------------------------------

func _default_ship_still_saved() -> void:
	var gs := _active_state()
	gs.ship.rooms_built.clear()
	gs.ship.components_built.clear()
	gs.ship.queue.clear()
	gs.ship.fuel_units = 0
	gs.ship.reset()
	gs.ship.energy_stored_kj = 222.5
	t.check(not gs.ship.is_default(), "a default ship with a charged reserve is NOT considered default (the block must be written)")
	var f := _roundtrip_fresh(gs)
	t.check(_near(f.ship.energy_stored_kj, 222.5), "a default-built ship with an active Capsule keeps its 222.5 kJ charge")
	gs.ship.energy_stored_kj = 0.0
	t.check(gs.ship.is_default(), "with the charge at 0 the default ship is default again (no extra block, old saves byte-compatible)")


# --- 9. no capacity without an active Capsule ----------------------------------------------------------------------------------------------

func _not_active_has_no_capacity() -> void:
	var s := GameState1B.new(db)
	var err := s.ship.load_dict({"version": 1, "rooms": ["cockpit", "workshop"], "components": [], "queue": [], "fuel_units": 0, "energy_stored_kj": 10.0})
	t.check(err.contains("energy_stored_kj"), "a charge in a save whose Capsule is not active (capacity 0) is refused (%s)" % err)
	var err0 := s.ship.load_dict({"version": 1, "rooms": ["cockpit", "workshop"], "components": [], "queue": [], "fuel_units": 0, "energy_stored_kj": 0})
	t.check(err0 == "" and s.ship.energy_stored_kj == 0.0, "an explicit 0 charge with no Capsule is fine")
