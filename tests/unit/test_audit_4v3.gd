extends RefCounted
## Phase 4V-III rule checks that close PARTIAL rows of GAMEPLAY-AUDIT-4V-II (no scene).
##   R. Base repair (row 33): a Repair Kit is consumed exactly once, heals 40 (capped at max), a full-HP wall and a missing
##      kit change nothing; dismantling refunds the whole cost, and a full bag overflows to the locker (nothing is lost).

var t


func run(runner) -> void:
	t = runner
	_repair()
	_dismantle_refund()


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
