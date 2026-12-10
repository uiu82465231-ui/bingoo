extends RefCounted
## Phase 4W-04 rule checks (no scene): the atomic use of supplies / consumables, Medpatch data, the player-node HP contract.
## These run the real `SandboxState4S.use_item` / `use_quickbar_slot` on a real `GameState1B`; no formula is copied here.

var t


func run(runner) -> void:
	t = runner
	_medpatch_rules()
	_transaction_rules()
	_player_node_contract()
	_save_round_trip()
	_survival_matrix()
	_lamp_efficiency()
	_save_matrix()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 8
	return gs


func _civ_item(iid: String) -> Dictionary:
	for e in (CivDB.load_default().data.get("items", []) as Array):
		if String((e as Dictionary).get("id", "")) == iid:
			return e
	return {}


func _medpatch_rules() -> void:
	var gs := _fresh()
	var s4s := gs.s4s
	var def := s4s.consumable_def("medpatch")
	t.check(not def.is_empty() and int(def.effects.heal_hp) == 2, "4W-04: Medpatch is data-driven (sandbox_4s.json consumables, heal_hp 2)")
	var broth := s4s.supply_def("restorative_broth")
	t.check(int(broth.effects.heal_hp) == 3 and int(def.effects.heal_hp) < int(broth.effects.heal_hp),
		"4W-04: Medpatch (2) stays below Broth (3 + food + water): neither item makes the other obsolete; Broth value unchanged")
	t.check(String(def.desc).contains("+2 HP") and String(_civ_item("medpatch").get("desc", "")).contains("+2 HP"),
		"4W-04: both Medpatch descriptions state the implemented +2 HP")
	t.check(not String(_civ_item("medpatch").get("desc", "")).contains("Not usable yet"), "4W-04: the 'not usable yet' text is gone")
	gs.bag.add("medpatch", 3)
	gs.hp = 2
	var r := s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.bag.count("medpatch") == 2 and gs.hp == 4 and gs.pending_heal == 2, "4W-04: use: one consumed, HP projected 2 -> 4, 2 queued for the player node")
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.hp == 5 and int(r.applied.hp) == 1, "4W-04: second use heals only the missing 1 HP (Max 5)")
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("medpatch") == 1, "4W-04: at full HP the third use is refused and keeps the item")
	gs.hp = 0
	gs.pending_heal = 0
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("medpatch") == 1 and gs.hp == 0 and gs.pending_heal == 0, "4W-04: down (HP 0): refused, item kept, nothing queued, HP stays 0")
	var empty := _fresh()
	empty.hp = 2
	r = empty.s4s.use_item("medpatch", empty.bag, empty.locker)
	t.check(not bool(r.ok) and String(r.reason).contains("None remaining"), "4W-04: none owned: refused")
	# the item can be taken from the ship locker like every supply
	var lk := _fresh()
	lk.locker.add("medpatch", 1)
	lk.hp = 1
	r = lk.s4s.use_item("medpatch", lk.bag, lk.locker)
	t.check(bool(r.ok) and lk.locker.count("medpatch") == 0 and lk.hp == 3, "4W-04: Medpatch is used from the ship locker when the bag has none")
	# Quickbar path (the Esc menu button)
	var q := _fresh()
	q.bag.add("medpatch", 1)
	q.hp = 1
	q.s4s.set_quickbar_slot(0, "medpatch")
	r = q.s4s.use_quickbar_slot(0, q.bag, q.locker)
	t.check(bool(r.ok) and q.bag.count("medpatch") == 0 and q.hp == 3, "4W-04: Quickbar slot reaches the same use")


func _transaction_rules() -> void:
	var gs := _fresh()
	var s4s := gs.s4s
	gs.bag.add("restorative_broth", 6)
	gs.route.hunger = 100.0
	gs.route.thirst = 100.0
	gs.hp = gs.max_hp
	var r := s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("restorative_broth") == 6, "4W-04: Broth with HP, food and water full: refused, kept")
	gs.route.hunger = 60.0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.bag.count("restorative_broth") == 5 and absf(gs.route.hunger - 85.0) < 0.001 and gs.pending_heal == 0 and not r.applied.has("hp"),
		"4W-04: Broth at full HP but hungry: Food applied, no HP, no queue")
	gs.hp = 2
	gs.route.hunger = 90.0
	gs.route.thirst = 95.0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.hp == 5 and gs.route.hunger == 100.0 and gs.route.thirst == 100.0 and gs.pending_heal == 3,
		"4W-04: Broth caps Food and Water at 100 and HP at Max (+3, value unchanged)")
	gs.hp = 0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("restorative_broth") == 4, "4W-04: Broth while down: refused, kept")
	# effects without a runtime consumer are not a reason to consume
	var md := _fresh()
	md.bag.add("mineral_drink", 1)
	md.route.thirst = 100.0
	r = md.s4s.use_item("mineral_drink", md.bag, md.locker)
	t.check(not bool(r.ok) and md.bag.count("mineral_drink") == 1, "4W-04: Mineral Drink with Water full: refused (stamina_boost_s has no consumer, so it is not counted)")
	md.route.thirst = 20.0
	r = md.s4s.use_item("mineral_drink", md.bag, md.locker)
	t.check(bool(r.ok) and absf(md.route.thirst - 60.0) < 0.001, "4W-04: Mineral Drink at Water 20: +40")
	var cp := _fresh()
	cp.bag.add("companion_feed_pack", 1)
	r = cp.s4s.use_item("companion_feed_pack", cp.bag, cp.locker)
	t.check(not bool(r.ok) and cp.bag.count("companion_feed_pack") == 1, "4W-04: Companion Nutrient Pack with no active companion: refused, kept")
	var unknown := _fresh().s4s.use_item("nonsense", null, null)
	t.check(not bool(unknown.ok), "4W-04: unknown item refused")


func _player_node_contract() -> void:
	# PlayerController: heal() ignores a downed explorer, teleport_to keeps HP and the downed flag, reset_to restores both.
	var p := PlayerController.new()
	p.max_hp = 5
	p.hp = 3
	p.is_down = false
	p.heal(10)
	t.check(p.hp == 5, "4W-04: heal caps at Max HP")
	p.hp = 0
	p.is_down = true
	p.heal(3)
	t.check(p.hp == 0, "4W-04: heal on a downed explorer does nothing")
	p.free()


func _save_round_trip() -> void:
	var gs := _fresh()
	gs.bag.add("medpatch", 2)
	gs.hp = 2
	gs.s4s.use_item("medpatch", gs.bag, gs.locker)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/survival_4w04_unit.json").snapshot(gs)))
	var back := GameState1B.new(ContentDB.load_default())
	var errs := back.load_dict(snap)
	t.check(errs.is_empty() and back.hp == 4 and back.bag.count("medpatch") == 1,
		"4W-04: a snapshot after the use loads back with HP 4 and one patch fewer (the queued +2 is already inside HP, never added twice)")
	t.check(gs.pending_heal == 2 and back.pending_heal == 0, "4W-04: the queue is runtime only and is not saved")
	# a malformed snapshot is refused and the running state is untouched
	var keep_hp := back.hp
	var bad: Dictionary = snap.duplicate(true)
	bad.player.hp = 99
	var bad_errs := back.load_dict(bad)
	t.check(not bad_errs.is_empty() and back.hp == keep_hp and back.bag.count("medpatch") == 1, "4W-04: a rejected save changes neither HP nor the bag")
	var down: Dictionary = snap.duplicate(true)
	down.player.hp = 0
	t.check(not back.load_dict(down).is_empty(), "4W-04: HP 0 is not a loadable state (why a save while down is refused by the scene)")


# --- S2: survival meters across difficulty x frame rate x duration -------------------------------------------------

func _survival_matrix() -> void:
	var rates := {"explorer": 0.5, "standard": 1.0, "hardcore": 1.5}
	var gs := _fresh()
	gs.tick(60.0)
	t.check(gs.route.hunger == 80.0 and not gs.route.started, "4W-04: state.tick alone never activates the needs (the scene calls begin_survival: loading and rules tests stay inert)")
	gs.begin_survival()
	t.check(gs.route.started, "4W-04: begin_survival activates")
	var worst := 0.0
	for diff in rates:
		for secs in [10, 60, 300]:
			var per_hz := {}
			for hz in [30, 60, 120]:
				var g := _fresh()
				g.p2.difficulty = diff
				g.begin_survival()
				g.route.hunger = 100.0
				g.route.thirst = 100.0
				var n: int = int(secs) * int(hz)
				for _i in n:
					g.tick(1.0 / float(hz))
				per_hz[hz] = Vector2(g.route.hunger, g.route.thirst)
				var want_h := maxf(0.0, 100.0 - 0.2 * float(rates[diff]) * float(secs))
				var want_t := maxf(0.0, 100.0 - 0.35 * float(rates[diff]) * float(secs))
				worst = maxf(worst, absf(g.route.hunger - want_h) + absf(g.route.thirst - want_t))
				t.check(absf(g.route.hunger - want_h) < 0.01 and absf(g.route.thirst - want_t) < 0.01,
					"4W-04: %s %ds @%dHz: food %.3f (want %.3f) water %.3f (want %.3f)" % [diff, secs, hz, g.route.hunger, want_h, g.route.thirst, want_t])
			t.check((per_hz[30] as Vector2).distance_to(per_hz[120]) < 0.001 and (per_hz[60] as Vector2).distance_to(per_hz[120]) < 0.001,
				"4W-04: %s %ds: 30 / 60 / 120 Hz give the same meters" % [diff, secs])
	t.check(worst < 0.05, "4W-04: largest deviation from rate x time over the whole matrix %.5f" % worst)
	# either meter at zero: independent, clamped, a 20 % walk-speed penalty only, no HP loss, no starvation
	var z := _fresh()
	z.begin_survival()
	z.p2.difficulty = "hardcore"
	z.route.hunger = 50.0
	z.route.thirst = 1.0
	var hp0 := z.hp
	for _i in 60 * 30:
		z.tick(1.0 / 60.0)
	t.check(z.route.thirst == 0.0 and z.route.hunger > 0.0 and z.route.hunger < 50.0, "4W-04: thirst at zero stays at zero while food keeps falling on its own")
	t.check(absf(z.route.speed_factor() - 0.8) < 0.0001 and z.hp == hp0, "4W-04: an empty meter slows walking to x0.8 and costs no HP (no starvation death in this phase)")
	z.route.hunger = 100.0
	z.route.thirst = 100.0
	z.hp = hp0
	z.route.started = true
	t.check(z.route.speed_factor() == 1.0, "4W-04: refilling both removes the slowdown")


func _lamp_efficiency() -> void:
	var base := _fresh()
	var modded := _fresh()
	modded.guardian4r.equipped_modules.append("mod_efficiency")
	t.check(absf(base.lamp_drain_per_s() - 1.0) < 1e-6 and absf(modded.lamp_drain_per_s() - 0.75) < 1e-6,
		"4W-04: Flux Efficiency Module: lamp drain 1.0 -> 0.75 per second (the module's own energy_save 0.25)")
	t.check(absf(modded.lamp_seconds_left() - modded.flashlight_charge / 0.75) < 1e-6, "4W-04: seconds left follow the real drain")
	var res := {}
	for hz in [30, 60, 120]:
		for who in ["base", "mod"]:
			var g := _fresh()
			if who == "mod":
				g.guardian4r.equipped_modules.append("mod_efficiency")
			g.flashlight_on = true
			g.flashlight_charge = 40.0
			for _i in 10 * int(hz):
				g.tick(1.0 / float(hz))
			res["%s_%d" % [who, hz]] = 40.0 - g.flashlight_charge
	t.check(absf(res.base_30 - 10.0) < 0.001 and absf(res.base_60 - 10.0) < 0.001 and absf(res.base_120 - 10.0) < 0.001, "4W-04: without the module 10 s of light cost 10.000 at 30 / 60 / 120 Hz")
	t.check(absf(res.mod_30 - 7.5) < 0.001 and absf(res.mod_60 - 7.5) < 0.001 and absf(res.mod_120 - 7.5) < 0.001, "4W-04: with the module 10 s of light cost 7.500 at 30 / 60 / 120 Hz (-25 %)")
	# fractional accumulation: 1000 ticks of 7 ms drain exactly 7 s x 0.75
	var f := _fresh()
	f.guardian4r.equipped_modules.append("mod_efficiency")
	f.flashlight_on = true
	f.flashlight_charge = 40.0
	for _i in 1000:
		f.tick(0.007)
	t.check(absf((40.0 - f.flashlight_charge) - 7.0 * 0.75) < 0.0005, "4W-04: fractional steps add up (%.5f of 5.25)" % (40.0 - f.flashlight_charge))
	# depletion to zero, no cell: lamp off, "emptied" reported once, charge never negative
	var e := _fresh()
	e.guardian4r.equipped_modules.append("mod_efficiency")
	e.flashlight_on = true
	e.flashlight_charge = 3.0
	var emptied := 0
	for _i in 600:
		var ev := e.tick(1.0 / 60.0)
		if bool(ev.flashlight_empty):
			emptied += 1
	t.check(e.flashlight_charge == 0.0 and not e.flashlight_on and emptied == 1, "4W-04: depletion: 3.0 charge lasts 4 s with the module, then off, reported once")
	# a carried cell swaps in at zero; capacity and cell value are unchanged
	var c := _fresh()
	c.guardian4r.equipped_modules.append("mod_efficiency")
	c.bag.add("battery", 1)
	c.flashlight_on = true
	c.flashlight_charge = 0.01
	var ev2 := c.tick(0.1)
	t.check(bool(ev2.auto_cell) and c.flashlight_charge > 24.0 and c.flashlight_charge <= c.flashlight_capacity(), "4W-04: a cell still adds 25 charge; capacity %.0f unchanged" % c.flashlight_capacity())
	# the Enhanced Explorer Lamp (4K gear) keeps its x0.5 and the two multiply
	var both := _fresh()
	both.ug.grant_gear("enhanced_explorer_lamp")
	t.check(absf(both.lamp_drain_per_s() - 0.5) < 1e-6, "4W-04: Enhanced Explorer Lamp alone: 0.5")
	both.guardian4r.equipped_modules.append("mod_efficiency")
	t.check(absf(both.lamp_drain_per_s() - 0.375) < 1e-6, "4W-04: lamp gear x module: 0.5 x 0.75 = 0.375 (each applied once)")
	# the module does not change oxygen twice nor the thorn damage
	t.check(absf(modded.guardian4r.oxygen_drain_mult() - 0.75) < 1e-6, "4W-04: oxygen drain keeps its existing -25 % (unchanged, applied once)")
	t.check(int(modded.db.tune("thorns.damage", 1)) == int(base.db.tune("thorns.damage", 1)), "4W-04: thorn balance untouched")


# --- S3: save integrity of the combined survival state (isolated in-memory snapshots, no owner saves) --------------------

func _roundtrip(gs: GameState1B) -> GameState1B:
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/survival_4w04_unit.json").snapshot(gs)))
	var back := GameState1B.new(ContentDB.load_default())
	back.bag.slots = gs.bag.slots
	var errs := back.load_dict(snap)
	t.check(errs.is_empty(), "4W-04 save: round trip loads (%s)" % ", ".join(errs))
	return back


func _save_matrix() -> void:
	# 1 fresh game
	var fresh := _fresh()
	var b := _roundtrip(fresh)
	t.check(b.hp == 5 and b.route.hunger == 80.0 and not b.route.started and b.flashlight_charge == 12.0, "4W-04 save 1: fresh game round-trips")
	# 3 / 4 partial HP, low hunger and thirst, empty lamp, module, used healing item in one state
	var g := _fresh()
	g.begin_survival()
	g.hp = 2
	g.route.hunger = 7.5
	g.route.thirst = 3.25
	g.flashlight_charge = 0.0
	g.guardian4r.equipped_modules.append("mod_efficiency")
	g.bag.add("medpatch", 3)
	g.s4s.use_item("medpatch", g.bag, g.locker)
	b = _roundtrip(g)
	t.check(b.hp == 4 and b.bag.count("medpatch") == 2, "4W-04 save 4/11: partial HP and the used Medpatch (HP 4, 2 left)")
	t.check(absf(b.route.hunger - 7.5) < 0.01 and absf(b.route.thirst - 3.25) < 0.01 and b.route.started, "4W-04 save 7/8: low hunger / thirst and the activation flag")
	t.check(b.flashlight_charge == 0.0 and b.guardian4r.equipped_modules == ["mod_efficiency"], "4W-04 save 9/10: empty lamp and the equipped Efficiency Module (equipped once)")
	t.check(b.pending_heal == 0, "4W-04 save 12: pending healing is never saved; its HP is already inside the saved HP")
	# 5 / 6 Max HP changes
	var h := _fresh()
	h.guardian4r.crafted_tech["titan_guard_armor"] = true
	h.guardian4r.select_guardian_equipment("titan_guard_armor")
	h.sync_max_hp()
	h.hp = 6
	b = _roundtrip(h)
	t.check(b.effective_max_hp() == 10 and b.max_hp == 10 and b.hp == 6, "4W-04 save 5: raised Max HP (10), HP 6 not filled")
	h.guardian4r.active_armor = ""
	h.sync_max_hp()
	t.check(h.hp == 5 and h.max_hp == 5, "4W-04 save 6: lowered Max HP clamps HP to 5")
	b = _roundtrip(h)
	t.check(b.hp == 5 and b.max_hp == 5, "4W-04 save 6: and round-trips")
	# battery capacity upgrade is untouched
	t.check(b.flashlight_capacity() == 40.0, "4W-04 save: lamp capacity unchanged (40)")
	# 17 downed: HP 0 is not loadable; the scene refuses the save, the rules refuse the file
	var d := _fresh()
	d.hp = 0
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/survival_4w04_unit.json").snapshot(d)))
	t.check(not _fresh().load_dict(snap).is_empty(), "4W-04 save 17: an HP 0 file is rejected on load (so it is never written, see QA)")
	# 18 malformed: rejected without touching the running state
	var run := _fresh()
	run.hp = 3
	run.bag.add("medpatch", 1)
	run.route.hunger = 33.0
	var good: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/survival_4w04_unit.json").snapshot(_fresh())))
	var cases := {}
	var m1: Dictionary = good.duplicate(true); m1.player.hp = -1; cases["hp -1"] = m1
	var m2: Dictionary = good.duplicate(true); m2.player.flashlight_charge_s = 9999.0; cases["lamp over capacity"] = m2
	var m3: Dictionary = good.duplicate(true); m3.forest_route.hunger = 250.0; cases["hunger 250"] = m3
	var m4: Dictionary = good.duplicate(true); m4.forest_route.started = "yes"; cases["started not bool"] = m4
	var m5: Dictionary = good.duplicate(true); m5.guardians_4r.equipped_modules = ["mod_efficiency", "mod_efficiency", "mod_damage"]; cases["three modules"] = m5
	for k in cases:
		var errs := run.load_dict(cases[k])
		t.check(not errs.is_empty() and run.hp == 3 and run.bag.count("medpatch") == 1 and run.route.hunger == 33.0, "4W-04 save 18: malformed (%s) rejected, running state untouched" % k)
	# 2 legacy saves still load (SaveV1 / V2 / V3 fixtures) and activation stays a runtime matter
	for fx in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_from_2b.json", "save_v3_from_4l.json", "save_v3_4u_start.json"]:
		var txt := FileAccess.get_file_as_string("res://tests/fixtures/saves/" + fx)
		var data: Variant = JSON.parse_string(txt)
		var lg := _fresh()
		var errs2 := lg.load_dict(data) if data is Dictionary else PackedStringArray(["not json"])
		t.check(errs2.is_empty() and lg.hp >= 1, "4W-04 save 2: legacy fixture %s loads (HP %d)" % [fx, lg.hp])
