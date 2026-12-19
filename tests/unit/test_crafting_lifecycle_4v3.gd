extends RefCounted
## Phase 4V-III V3-05: the full crafting lifecycle on representative paths (GameState API + a real SaveService round trip):
## acquire material -> craft -> equip / activate -> observe the effect -> save -> reload -> still there, exactly once.
##   A starter craft (Battery)            B equipment upgrade (Weapon T2)       C environmental protection (Basic Rebreather)
##   D Guardian armour + swap             E Guardian weapon                     F item conservation on every path
## Capsule build (cancel refund, mid-build save / reload) is covered by test_phase4r_qa; Guardian Cores by test_phase4r_guardians.

const SAVE := "user://test_saves/crafting_lifecycle_4v3.json"
var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	_starter()
	_weapon_upgrade()
	_rebreather()
	_guardian_armour()
	_guardian_weapon()
	SaveService.new(SAVE).delete_save()


func _gs() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 5
	return gs


func _total(gs: GameState1B, id: String) -> int:
	return gs.bag.count(id) + gs.locker.count(id)


func _round_trip(gs: GameState1B) -> GameState1B:
	var svc := SaveService.new(SAVE)
	svc.delete_save()
	var saved := svc.save(gs)
	var gs2 := _gs()
	var st := svc.load_into(gs2)
	t.check(saved and st == SaveService.Status.OK, "4V-III C: a real SaveService round trip works (save %s, load status %d)" % [str(saved), int(st)])
	return gs2


func _starter() -> void:
	var gs := _gs()
	gs.bag.add("ore_cyan", 1)
	var e1 := gs.craft("craft_battery")
	t.check(e1 != "" and _total(gs, "ore_cyan") == 1 and _total(gs, "battery") == 0, "4V-III C: Battery with 1 ore is refused (%s); nothing consumed, nothing made" % e1)
	gs.bag.add("ore_cyan", 1)
	var e2 := gs.craft("craft_battery")
	t.check(e2 == "" and _total(gs, "ore_cyan") == 0 and _total(gs, "battery") == 1, "4V-III C: 2 ore -> 1 Battery, both ore consumed exactly once")
	var e3 := gs.craft("craft_battery")
	t.check(e3 != "" and _total(gs, "battery") == 1, "4V-III C: crafting again without ore makes nothing (%s)" % e3)
	var gs2 := _round_trip(gs)
	t.check(_total(gs2, "battery") == 1 and _total(gs2, "ore_cyan") == 0, "4V-III C: after reload the Battery is there once and no ore came back")


func _weapon_upgrade() -> void:
	var gs := _gs()
	var d1 := gs.guardians.guardian_shot_damage(false)
	var e0 := gs.craft("craft_weapon_t2")
	t.check(e0 != "" and gs.guardians.weapon_tier == 1, "4V-III C: Weapon T2 without materials is refused (%s), tier stays 1" % e0)
	gs.locker.add("ore_cyan", 2)
	gs.locker.add("chitin_plate", 1)
	var e1 := gs.craft("craft_weapon_t2")
	var d2 := gs.guardians.guardian_shot_damage(false)
	t.check(e1 == "" and gs.guardians.weapon_tier == 2 and _total(gs, "ore_cyan") == 0 and _total(gs, "chitin_plate") == 0 and d2 > d1,
		"4V-III C: Weapon T2 spends 2 ore + 1 Chitin plate once; shot damage %.0f -> %.0f" % [d1, d2])
	gs.locker.add("ore_cyan", 2)
	gs.locker.add("chitin_plate", 1)
	var e2 := gs.craft("craft_weapon_t2")
	t.check(e2 != "" and _total(gs, "ore_cyan") == 2 and _total(gs, "chitin_plate") == 1 and gs.guardians.weapon_tier == 2, "4V-III C: a second Weapon T2 is refused (%s) and the materials are kept" % e2)
	var gs2 := _round_trip(gs)
	t.check(gs2.guardians.weapon_tier == 2 and is_equal_approx(gs2.guardians.guardian_shot_damage(false), d2), "4V-III C: after reload the tier and the damage (%.0f) are the same" % gs2.guardians.guardian_shot_damage(false))


func _rebreather() -> void:
	var gs := _gs()
	var o2a := gs.uw.max_oxygen()
	gs.locker.add("ore_cyan", 2)
	gs.locker.add("wetland_pollen", 1)
	var e1 := gs.craft("craft_basic_rebreather")
	t.check(e1 == "" and gs.uw.has_gear("basic_rebreather") and gs.uw.max_oxygen() == o2a + 50.0 and _total(gs, "ore_cyan") == 0 and _total(gs, "wetland_pollen") == 0,
		"4V-III C: Basic Rebreather spends 2 ore + 1 pollen once; max oxygen %.0f -> %.0f" % [o2a, gs.uw.max_oxygen()])
	gs.locker.add("ore_cyan", 2)
	gs.locker.add("wetland_pollen", 1)
	var e2 := gs.craft("craft_basic_rebreather")
	t.check(e2 != "" and _total(gs, "ore_cyan") == 2 and gs.uw.max_oxygen() == o2a + 50.0, "4V-III C: a second Rebreather is refused (%s); the bonus is not doubled" % e2)
	var gs2 := _round_trip(gs)
	t.check(gs2.uw.has_gear("basic_rebreather") and gs2.uw.max_oxygen() == o2a + 50.0, "4V-III C: after reload the rebreather and its +50 oxygen persist once")


func _guardian_armour() -> void:
	var gs := _gs()
	var g: GuardianProgression4R = gs.guardian4r
	var e0 := g.craft_guardian_item("brood_carapace_armor", gs.bag, gs.locker)
	t.check(not bool(e0.ok), "4V-III C: Brood Carapace Armor before defeating Vespara is refused (%s)" % String(e0.get("reason", "")))
	gs.guardians.mark_defeated("vespara")
	g.on_first_clear_claimed("vespara", gs.bag, gs.locker)
	var cost: Dictionary = g._recipe_by_id["brood_carapace_armor"].cost
	var have := {}
	for k in cost:
		have[k] = _total(gs, String(k))
	var short := {}
	for k in cost:
		short[k] = int(cost[k]) - 1 if int(cost[k]) > 1 else 0
	var e1 := g.craft_guardian_item("brood_carapace_armor", gs.bag, gs.locker)
	var spent_ok := bool(e1.ok)
	for k in cost:
		spent_ok = spent_ok and _total(gs, String(k)) == int(have[k]) - int(cost[k])
	t.check(spent_ok and g.active_armor == "brood_carapace_armor" and is_equal_approx(g.armor_damage_reduction(), 0.22) and g.bonus_max_hp() == 3,
		"4V-III C: Brood Carapace Armor spends exactly %s, becomes active: -22 %% damage, +3 max HP" % str(cost))
	var e2 := g.craft_guardian_item("brood_carapace_armor", gs.bag, gs.locker)
	t.check(not bool(e2.ok), "4V-III C: crafting it twice is refused (%s)" % String(e2.get("reason", "")))
	# swap: another armour replaces the bonuses instead of stacking
	g.crafted_tech["titan_guard_armor"] = true
	g.select_guardian_equipment("titan_guard_armor")
	t.check(is_equal_approx(g.armor_damage_reduction(), 0.32) and g.bonus_max_hp() == 5, "4V-III C: swapping to Titan armour replaces the bonus (-32 %, +5 HP), it does not add to the old one")
	g.select_guardian_equipment("brood_carapace_armor")
	var gs2 := _round_trip(gs)
	var g2: GuardianProgression4R = gs2.guardian4r
	t.check(bool(g2.crafted_tech.get("brood_carapace_armor", false)) and g2.active_armor == "brood_carapace_armor" and is_equal_approx(g2.armor_damage_reduction(), 0.22),
		"4V-III C: after reload the armour is crafted, active and gives -22 %% once (active %s)" % g2.active_armor)


func _guardian_weapon() -> void:
	var gs := _gs()
	var g: GuardianProgression4R = gs.guardian4r
	gs.guardians.mark_defeated("vespara")
	g.on_first_clear_claimed("vespara", gs.bag, gs.locker)
	var bonus0 := g.weapon_damage_bonus()
	var r := g.craft_guardian_item("venom_pulse_weapon", gs.bag, gs.locker)
	t.check(bool(r.ok) and g.active_weapon == "venom_pulse_weapon" and g.weapon_damage_bonus() > bonus0 and g.weapon_dot_dps() > 0.0,
		"4V-III C: Venom Pulse Weapon is crafted and active: damage bonus +%.0f, venom %.0f / s" % [g.weapon_damage_bonus(), g.weapon_dot_dps()])
	var gs2 := _round_trip(gs)
	t.check(gs2.guardian4r.active_weapon == "venom_pulse_weapon" and is_equal_approx(gs2.guardian4r.weapon_damage_bonus(), g.weapon_damage_bonus()), "4V-III C: after reload the weapon and its bonus are unchanged")
