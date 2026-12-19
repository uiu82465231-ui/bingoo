extends RefCounted
## Phase 4W-02D: companion stamina recovers over real physics ticks.

var t


func run(runner) -> void:
	t = runner
	_stamina()
	_bio_resist()
	_rejected_load()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 200
	return gs


func _beast(gs: GameState1B, sid := "moss_shellback", active := true) -> String:
	var uid := gs.comp.create_instance(sid, "captured")
	var c := gs.comp.find(uid)
	c.hunger = 100
	c.health = gs.comp.max_health(c)
	if active:
		var why := gs.comp.set_active(uid, false)
		t.check(why == "", "4W-02D: %s is out" % sid, why)
	return uid


func _craft(gs: GameState1B, rid: String) -> void:
	var r: Dictionary = gs.guardian4r.recipe_def(rid)
	gs.guardian4r.attuned[String(r.guardian)] = true
	for iid in r.cost:
		gs.locker.add(String(iid), int(r.cost[iid]))
	var res: Dictionary = gs.guardian4r.craft_guardian_item(rid, gs.bag, gs.locker)
	t.check(bool(res.ok), "4W-02D: craft %s" % rid, String(res.get("reason", "")))


func _reload(gs: GameState1B, label: String) -> GameState1B:
	var snap = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/companion_completion_4w02d.json").snapshot(gs)))
	var g := GameState1B.new(ContentDB.load_default())
	var errs := g.load_dict(snap)
	t.check(errs.is_empty(), "4W-02D: %s reloads" % label, ", ".join(errs))
	return g


## `seconds` of the game's own tick at `hz` physics frames per second.
func _live(gs: GameState1B, seconds: float, hz: int) -> void:
	for i in int(round(seconds * hz)):
		gs.tick(1.0 / float(hz))


func _gain(hz: int, seconds: float, status := "", hunger := 100) -> int:
	var gs := _fresh()
	var uid := _beast(gs)
	var c := gs.comp.find(uid)
	if status != "":
		c.active_status = status
	c.hunger = hunger
	c.stamina = 10
	_live(gs, seconds, hz)
	return int(c.stamina) - 10


# --- D1: stamina recovery ------------------------------------------------------------------------

func _stamina() -> void:
	for hz in [30, 60, 120]:
		var got := _gain(hz, 10.0)
		t.check(got >= 39 and got <= 40, "4W-02D stamina: %d Hz, 10 s -> +40" % hz, "+%d" % got)
	for status: String in [CompanionState.STATUS_RESTING, CompanionState.STATUS_WORKER, CompanionState.STATUS_STORAGE]:
		var got := _gain(60, 10.0, status)
		t.check(got >= 39 and got <= 40, "4W-02D stamina: %s recovers at the same rate" % status, "+%d" % got)
	t.check(_gain(60, 10.0, CompanionState.STATUS_DOWNED) == 0, "4W-02D stamina: downed does not recover")
	var starving := _gain(60, 10.0, "", 0)
	t.check(starving >= 9 and starving <= 10, "4W-02D stamina: starving recovers at a quarter", "+%d" % starving)
	# Permanent death, riding and the cap.
	var gs := _fresh()
	var uid := _beast(gs, "shard_strider")
	var c := gs.comp.find(uid)
	c.stamina = 50
	gs.comp.ridden_uid = uid
	_live(gs, 10.0, 60)
	t.check(int(c.stamina) == 50, "4W-02D stamina: the ridden companion has no passive recovery", "got %d" % c.stamina)
	gs.comp.ridden_uid = ""
	c.permanent_death_status = true
	_live(gs, 5.0, 60)
	t.check(int(c.stamina) == 50, "4W-02D stamina: a dead companion does not recover")
	c.permanent_death_status = false
	_live(gs, 20.0, 60)
	t.check(int(c.stamina) == gs.comp.stamina_max(c) and gs.comp.stamina_max(c) == 100, "4W-02D stamina: stops at 100", "got %d" % c.stamina)
	# No fraction is banked while full.
	_live(gs, 0.2, 60)
	c.stamina = 50
	gs.comp.tick_ms(1)
	t.check(int(c.stamina) == 50, "4W-02D stamina: nothing banked at the cap", "got %d" % c.stamina)
	_craft(gs, "companion_bio_harness")
	t.check(int(c.stamina) == 50 and gs.comp.stamina_max(c) == 125, "4W-02D stamina: harness raises the cap only")
	_live(gs, 30.0, 60)
	t.check(int(c.stamina) == 125, "4W-02D stamina: fills to 125", "got %d" % c.stamina)
	# Reloading never adds stamina: continuous play against save/load every quarter second.
	var a := _fresh()
	var b := _fresh()
	var au := _beast(a)
	var bu := _beast(b)
	a.comp.find(au).stamina = 10
	b.comp.find(bu).stamina = 10
	for i in 20:
		_live(a, 0.25, 60)
		_live(b, 0.25, 60)
		b = _reload(b, "quarter %d" % i)
		t.check(int(b.comp.find(bu).stamina) <= int(a.comp.find(au).stamina), "4W-02D stamina: reload %d gives nothing extra" % i)
	var cont := int(a.comp.find(au).stamina)
	t.check(cont >= 29 and cont <= 30, "4W-02D stamina: 5 s continuous -> +20", "got %d" % cont)


# --- D2: Brood Carapace Armor, 35 % biological resistance ----------------------------------------

func _lost(p: PlayerController, hits: int, bio: bool) -> int:
	p.hp = 1000
	p._dmg_carry = 0.0
	for i in hits:
		p.take_hit(1, Vector3.ZERO, bio)
	return 1000 - p.hp


func _bio_resist() -> void:
	var gs := _fresh()
	t.check(gs.guardian4r.armor_bio_resist() == 0.0, "4W-02D bio: no armour, no resistance")
	_craft(gs, "brood_carapace_armor")
	t.check(is_equal_approx(gs.guardian4r.armor_bio_resist(), 0.35) and is_equal_approx(gs.guardian4r.armor_damage_reduction(), 0.22),
		"4W-02D bio: Brood armour gives 35 % bio resist beside its 22 % reduction")
	t.check(_reload(gs, "brood armour").guardian4r.armor_bio_resist() > 0.3, "4W-02D bio: survives a load")
	gs.guardian4r.active_armor = ""
	t.check(gs.guardian4r.armor_bio_resist() == 0.0, "4W-02D bio: gone when taken off")
	_craft(gs, "titan_guard_armor")
	gs.guardian4r.select_guardian_equipment("titan_guard_armor")
	t.check(gs.guardian4r.active_armor == "titan_guard_armor" and gs.guardian4r.armor_bio_resist() == 0.0,
		"4W-02D bio: other armour has none")
	var p := PlayerController.new()
	t.check(_lost(p, 100, true) == 100 and _lost(p, 100, false) == 100, "4W-02D bio: bare player takes full damage")
	p.bio_resist = 0.35
	t.check(_lost(p, 100, false) == 100, "4W-02D bio: ordinary damage is not resisted")
	t.check(_lost(p, 100, true) == 65, "4W-02D bio: 100 spore points -> 65", str(_lost(p, 100, true)))
	p.damage_reduction = 0.22
	t.check(_lost(p, 100, false) == 78, "4W-02D bio: armour alone still 78", str(_lost(p, 100, false)))
	var both := _lost(p, 1000, true)
	t.check(both >= 506 and both <= 507, "4W-02D bio: with armour each applies once (1000 -> 507)", str(both))
	t.check(_lost(p, 4, true) >= 1, "4W-02D bio: never immune")
	p.free()

	# The underground hazard says whether the point it deals is biological.
	var spore := _hazard(gs, "spore_gas")
	t.check(spore.size() == 2 and bool(spore.get("hazard_bio", false)), "4W-02D bio: L-2 spore gas damage is biological", str(spore))
	for kind: String in ["volcanic_gas", "thermal_heat"]:
		var ev := _hazard(gs, kind)
		t.check(not ev.is_empty() and not bool(ev.get("hazard_bio", false)), "4W-02D bio: %s is not biological" % kind, str(ev))


## One periodic hazard point taken standing in a `kind` zone: {zone layer, hazard_bio}.
func _hazard(gs: GameState1B, kind: String) -> Dictionary:
	for layer: String in ["underground_l1", "underground_l2", "underground_l3", "underground_l4", "underground_l5"]:
		gs.ug.current_layer = layer
		for hz: Dictionary in gs.ug.current_spec().get("hazard_zones", []):
			if String(hz.kind) != kind:
				continue
			var c: Vector2 = (hz.rect as Rect2).get_center()
			gs.ug.gas_exposure = 100.0
			gs.ug.heat_exposure = 100.0 if kind == "thermal_heat" else 0.0
			gs.ug.ug_oxygen = 100.0
			for i in 40:
				var ev := gs.ug.tick(0.1, Vector3(c.x, 0.0, c.y), false, false, false, false, gs.uw, false)
				if int(ev.hazard_dmg) > 0:
					return {"layer": layer, "hazard_bio": ev.get("hazard_bio", false)}
	return {}


# --- D6: a rejected file changes nothing -----------------------------------------------------------

func _rejected_load() -> void:
	var gs := _fresh()
	_craft(gs, "companion_bio_harness")
	_craft(gs, "brood_carapace_armor")
	_craft(gs, "advanced_energy_storage")
	var uid := _beast(gs)
	var c := gs.comp.find(uid)
	c.stamina = 77
	gs.sync_max_hp()
	var snapshot := func() -> Dictionary:
		return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/companion_completion_4w02d.json").snapshot(gs)))
	var good: Dictionary = snapshot.call()
	var before := JSON.stringify(good)
	var bad: Dictionary = good.duplicate(true)
	bad.guardians_4r.active_armor = ""
	bad.guardians_4r.crafted_tech.erase("companion_bio_harness")
	bad.companions_4l.roster[0].stamina = -5
	var errs := gs.load_dict(bad)
	t.check(not errs.is_empty(), "4W-02D save: an invalid companion block is rejected", ", ".join(errs))
	t.check(JSON.stringify(snapshot.call()) == before and gs.guardian4r.active_armor == "brood_carapace_armor"
		and int(gs.comp.find(uid).stamina) == 77 and gs.comp.stamina_max(gs.comp.find(uid)) == 125 and gs.max_hp == 8,
		"4W-02D save: nothing from the rejected file was applied")
