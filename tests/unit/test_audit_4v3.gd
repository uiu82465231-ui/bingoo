extends RefCounted
## Phase 4V-III rule checks that close PARTIAL rows of GAMEPLAY-AUDIT-4V-II (no scene).
##   R. Base repair (row 33): a Repair Kit is consumed exactly once, heals 40 (capped at max), a full-HP wall and a missing
##      kit change nothing; dismantling refunds the whole cost, and a full bag overflows to the locker (nothing is lost).

var t


func run(runner) -> void:
	t = runner
	_repair()
	_dismantle_refund()
	_modules()
	_save_with_bonus_hp()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 5
	return gs


func _place(gs: GameState1B, mid: String, pos: Vector3) -> String:
	var sid := "s%d" % gs.outpost.next_id
	gs.outpost.next_id += 1
	gs.outpost.structures[sid] = gs.outpost._make_structure(sid, mid, pos, 0.0)
	gs.defense.sync_structures()
	return sid


func _repair() -> void:
	var gs := _fresh()
	var sid := _place(gs, "defense_wall", Vector3(10, 0, 10))
	var mh := gs.defense.max_hp(sid)
	t.check(mh == 60 and int(gs.defense.hp[sid]) == 60, "4V-III R: a new Barricade Wall has 60 / 60 HP")
	var r0 := gs.defense.repair_with_kit(sid, gs.bag)
	t.check(not bool(r0.ok) and gs.bag.count("repair_kit") == 0, "4V-III R: full HP -> refused (%s)" % String(r0.get("reason", "")))
	gs.defense.damage_structure(sid, 45)
	var hp1 := int(gs.defense.hp[sid])
	var r1 := gs.defense.repair_with_kit(sid, gs.bag)
	t.check(not bool(r1.ok) and int(gs.defense.hp[sid]) == hp1, "4V-III R: damaged but no Repair Kit -> nothing changes (hp %d)" % hp1)
	gs.bag.add("repair_kit", 2)
	var r2 := gs.defense.repair_with_kit(sid, gs.bag)
	t.check(bool(r2.ok) and int(gs.defense.hp[sid]) == mini(60, hp1 + 40) and gs.bag.count("repair_kit") == 1,
		"4V-III R: one kit heals +40 (hp %d -> %d) and is consumed exactly once (kits 2 -> 1)" % [hp1, int(gs.defense.hp[sid])])
	# hp is 55 / 60: the second kit is legitimately used, HP is capped at max (not 95) and one kit is consumed.
	var r3 := gs.defense.repair_with_kit(sid, gs.bag)
	t.check(bool(r3.ok) and int(gs.defense.hp[sid]) == mh and gs.bag.count("repair_kit") == 0,
		"4V-III R: the second kit tops up to max HP only (%d / %d) and is consumed once (kits 1 -> 0)" % [int(gs.defense.hp[sid]), mh])
	gs.bag.add("repair_kit", 1)
	var r4 := gs.defense.repair_with_kit(sid, gs.bag)
	t.check(not bool(r4.ok) and gs.bag.count("repair_kit") == 1, "4V-III R: at full HP a kit is refused and kept")
	var r5 := gs.defense.repair_with_kit("no_such", gs.bag)
	t.check(not bool(r5.ok) and gs.bag.count("repair_kit") == 1, "4V-III R: unknown structure -> refused, kit kept")


func _dismantle_refund() -> void:
	var gs := _fresh()
	var sid := _place(gs, "defense_wall", Vector3(10, 0, 10))
	var cost: Dictionary = gs.outpost.module_cost("defense_wall")
	var before := {}
	for k in cost:
		before[k] = gs.bag.count(String(k)) + gs.locker.count(String(k))
	var r := gs.outpost.dismantle(sid, gs.bag, gs.locker)
	var ok_all := bool(r.ok)
	for k in cost:
		ok_all = ok_all and gs.bag.count(String(k)) + gs.locker.count(String(k)) == int(before[k]) + int(cost[k])
	t.check(ok_all and not gs.outpost.structures.has(sid), "4V-III R: dismantle refunds the whole cost %s and removes the structure" % str(cost))
	# Full bag: every stack slot is taken by something else, the refund must overflow to the locker.
	var gs2 := _fresh()
	var sid2 := _place(gs2, "defense_wall", Vector3(10, 0, 10))
	for iid in ["ore_violet", "battery", "mining_tool", "flashlight", "water_clean"]:
		gs2.bag.add(iid, 1)
	var free_before := gs2.bag.space_for("alien_wood")
	var lock_before := gs2.locker.count("alien_wood") + gs2.locker.count("ore_cyan")
	var bag_before := gs2.bag.count("alien_wood") + gs2.bag.count("ore_cyan")
	var r2 := gs2.outpost.dismantle(sid2, gs2.bag, gs2.locker)
	var total_after := gs2.bag.count("alien_wood") + gs2.bag.count("ore_cyan") + gs2.locker.count("alien_wood") + gs2.locker.count("ore_cyan")
	t.check(bool(r2.ok) and total_after == lock_before + bag_before + 4,
		"4V-III R: with a full bag the refund is kept in full (bag room for wood was %d, 4 items refunded, total now %d)" % [free_before, total_after])


## Row 20 (suit modules): the value each module promises, through the functions the scene reads. In-scene proof exists for
## Mobility and Kinetic Shield (test_audit_4v3_qa); the other four are read by ShotResolver-side code (damage), HarvestController (mining),
## and GameState1B.tick through UnderwaterState.tick (oxygen).
func _modules() -> void:
	var gs := _fresh()
	var g: GuardianProgression4R = gs.guardian4r
	t.check(is_equal_approx(g.weapon_damage_mult(), 1.0) and is_equal_approx(g.mining_speed_mult(), 1.0) and is_equal_approx(g.oxygen_drain_mult(), 1.0), "4V-III M: no module = all multipliers 1.0")
	gs.bag.add("mod_damage", 1)
	g.equip_module("mod_damage", gs.bag, gs.locker)
	t.check(is_equal_approx(g.weapon_damage_mult(), 1.18), "4V-III M: Overclocked Damage Module -> weapon damage x1.18 (%.2f)" % g.weapon_damage_mult())
	g.unequip_module("mod_damage", gs.bag, gs.locker)
	t.check(is_equal_approx(g.weapon_damage_mult(), 1.0) and gs.bag.count("mod_damage") == 1, "4V-III M: unequipping removes the bonus and returns the item once")
	gs.bag.add("mod_mining", 1)
	g.equip_module("mod_mining", gs.bag, gs.locker)
	t.check(is_equal_approx(g.mining_speed_mult(), 1.3) and is_equal_approx(g.harvest_speed_mult(), 1.3), "4V-III M: Harmonic Mining Module -> mining and harvest x1.30")
	g.unequip_module("mod_mining", gs.bag, gs.locker)
	gs.bag.add("mod_env", 1)
	g.equip_module("mod_env", gs.bag, gs.locker)
	t.check(is_equal_approx(g.oxygen_drain_mult(), 0.85), "4V-III M: Bio-Environment Module -> oxygen drain x0.85 (%.2f)" % g.oxygen_drain_mult())
	g.unequip_module("mod_env", gs.bag, gs.locker)
	gs.bag.add("mod_efficiency", 1)
	g.equip_module("mod_efficiency", gs.bag, gs.locker)
	t.check(is_equal_approx(g.oxygen_drain_mult(), 0.75), "4V-III M: Flux Efficiency Module -> oxygen drain x0.75 (%.2f)" % g.oxygen_drain_mult())
	t.check(not bool(g.equip_module("mod_efficiency", gs.bag, gs.locker).ok), "4V-III M: the same module cannot be equipped twice")


## 4W-00B: a save whose max HP is above the base 5 (Guardian armour / 4G armour tier raise it) must load again. Before the fix
## `load_dict` compared the file's max_hp with a fresh state's 5, so the second save after wearing such armour was rejected as
## "inconsistent player state" and locked the file.
func _save_with_bonus_hp() -> void:
	var gs := _fresh()
	# 4W-02A: a file's max HP must match its equipment, so the fixture wears the Titan armour (max 10) instead of just writing 10.
	gs.guardian4r.crafted_tech["titan_guard_armor"] = true
	gs.guardian4r.select_guardian_equipment("titan_guard_armor")
	gs.max_hp = 10
	gs.hp = 7
	var svc := SaveService.new("user://test_saves/audit_4v3_maxhp.json")
	var d: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	var back := _fresh()
	var errs := back.load_dict(d)
	t.check(errs.is_empty() and back.max_hp == 10 and back.hp == 7, "a save with max HP 10 (armour bonus) loads: max %d, hp %d" % [back.max_hp, back.hp], str(errs))
	for bad in [0, 4, 65]:
		var d2: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
		d2.player.max_hp = bad
		d2.player.hp = mini(3, bad)
		t.check(not _fresh().load_dict(d2).is_empty(), "a save with max HP %d is still rejected" % bad)
	var d3: Dictionary = JSON.parse_string(JSON.stringify(svc.snapshot(gs)))
	d3.player.hp = 11
	t.check(not _fresh().load_dict(d3).is_empty(), "HP above max HP is still rejected")
