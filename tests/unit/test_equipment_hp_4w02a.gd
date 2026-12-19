extends RefCounted
## Phase 4W-02A rule checks (no scene): the one Max HP calculation, its lifecycle rules and the save normalisation policy.
##   effective_max_hp = 5 + 4G armour tier x2 + 4R armour bonus (only crafted armour recipes count).
##   Raising never heals; lowering clamps; HP 0 stays 0; a saved max_hp is range-checked (5..64) and then re-derived from the
##   equipment in the same file (policy in docs/HANDOFF-4W-02A.md). Legacy saves load; malformed ones are still rejected.

var t


func run(runner) -> void:
	t = runner
	_calculation()
	_lifecycle()
	_save_normalisation()
	_legacy_fixtures()
	_craft_keeps_4r_bonus()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 5
	return gs


func _wear(gs: GameState1B, rid: String) -> void:
	if rid == "":
		gs.guardian4r.active_armor = ""
		return
	gs.guardian4r.crafted_tech[rid] = true
	gs.guardian4r.select_guardian_equipment(rid)


func _snap(gs: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/equipment_hp_4w02a.json").snapshot(gs)))


func _calculation() -> void:
	var gs := _fresh()
	t.check(gs.effective_max_hp() == 5, "4W-02A: no armour -> 5")
	var want := {"brood_carapace_armor": 8, "titan_guard_armor": 10, "abyssal_pressure_suit": 9}
	for rid in want:
		_wear(gs, rid)
		t.check(gs.effective_max_hp() == int(want[rid]), "4W-02A: %s -> %d (got %d)" % [rid, int(want[rid]), gs.effective_max_hp()])
	# the two armour systems add (existing design: 4G tier plates + 4R Guardian armour); asking twice never stacks
	gs.guardians.armor_tier = 2
	_wear(gs, "titan_guard_armor")
	t.check(gs.effective_max_hp() == 5 + 4 + 5 and gs.effective_max_hp() == gs.effective_max_hp(), "4W-02A: 4G tier 2 (+4) with Titan (+5) -> 14, same answer every time")
	# armour that is selected but never crafted gives nothing
	var g2 := _fresh()
	g2.guardian4r.active_armor = "titan_guard_armor"
	g2.guardian4r.crafted_tech.erase("titan_guard_armor")
	t.check(g2.guardian4r.active_armor == "titan_guard_armor", "fixture: an armour id selected without crafting")
	var d := _snap(g2)
	var back := _fresh()
	t.check(back.load_dict(d).is_empty() and back.guardian4r.active_armor == "" and back.max_hp == 5, "4W-02A: a file naming armour that was never crafted loads with the slot empty, max 5")
	var weapon_slot := _fresh()
	weapon_slot.guardian4r.crafted_tech["venom_pulse_weapon"] = true
	weapon_slot.guardian4r.active_armor = "venom_pulse_weapon"
	var b2 := _fresh()
	t.check(b2.load_dict(_snap(weapon_slot)).is_empty() and b2.guardian4r.active_armor == "" and b2.guardian4r.crafted_tech.get("venom_pulse_weapon", false), "4W-02A: a weapon id in the armour slot is dropped from the slot, the crafted item is kept")


func _lifecycle() -> void:
	var gs := _fresh()
	gs.hp = 3
	_wear(gs, "titan_guard_armor")
	t.check(gs.sync_max_hp() and gs.max_hp == 10 and gs.hp == 3, "4W-02A: equip raises max to 10, HP stays 3 (no free healing)")
	t.check(not gs.sync_max_hp(), "4W-02A: a second sync changes nothing")
	gs.hp = 9
	_wear(gs, "")
	t.check(gs.sync_max_hp() and gs.max_hp == 5 and gs.hp == 5, "4W-02A: unequip at 9/10 -> 5/5 (HP clamped)")
	gs.hp = 2
	for _i in 20:
		_wear(gs, "titan_guard_armor")
		gs.sync_max_hp()
		_wear(gs, "")
		gs.sync_max_hp()
	t.check(gs.hp == 2 and gs.max_hp == 5, "4W-02A: twenty equip / unequip rounds at 2 HP: still 2 HP")
	gs.hp = 0   # downed
	_wear(gs, "titan_guard_armor")
	gs.sync_max_hp()
	t.check(gs.hp == 0 and gs.max_hp == 10, "4W-02A: equipping while downed (HP 0) does not revive")
	_wear(gs, "")
	gs.sync_max_hp()
	t.check(gs.hp == 0, "4W-02A: unequipping while downed does not revive")
	# respawn: die() uses the equipment value, then restores to it
	_wear(gs, "abyssal_pressure_suit")
	gs.max_hp = 5   # a stale maximum
	gs.hp = 1
	gs.die(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	t.check(gs.max_hp == 9 and gs.hp == 9, "4W-02A: respawn with a stale maximum restores to the equipment value 9/9 (%d/%d)" % [gs.hp, gs.max_hp])
	# to_dict never writes a stale maximum
	var g3 := _fresh()
	_wear(g3, "titan_guard_armor")
	g3.hp = 4
	var out := g3.to_dict()
	t.check(int(out.player.max_hp) == 10 and int(out.player.hp) == 4, "4W-02A: a save in the frame of an equipment change writes 4/10")


func _save_normalisation() -> void:
	# consistent file, twice
	var gs := _fresh()
	_wear(gs, "titan_guard_armor")
	gs.sync_max_hp()
	gs.hp = 7
	var a := _fresh()
	t.check(a.load_dict(_snap(gs)).is_empty() and a.max_hp == 10 and a.hp == 7 and a.max_hp_normalized_from == 0, "4W-02A: consistent file loads untouched (7/10)")
	var b := _fresh()
	t.check(b.load_dict(_snap(a)).is_empty() and b.max_hp == 10 and b.hp == 7, "4W-02A: and again after a second save (7/10)")
	# stale low maximum: armour in the file but max_hp 5 (written before the sync existed) -> raised, HP untouched
	var low := _snap(gs)
	low.player.max_hp = 5
	low.player.hp = 4
	var l := _fresh()
	t.check(l.load_dict(low).is_empty() and l.max_hp == 10 and l.hp == 4 and l.max_hp_normalized_from == 5, "4W-02A: saved max 5 with Titan armour -> 10, HP stays 4 (no free healing), diagnostic records 5")
	# inconsistent high maximum: no armour in the file but max_hp 20 -> lowered, HP clamped
	var plain := _fresh()
	var high := _snap(plain)
	high.player.max_hp = 20
	high.player.hp = 17
	var h := _fresh()
	t.check(h.load_dict(high).is_empty() and h.max_hp == 5 and h.hp == 5 and h.max_hp_normalized_from == 20, "4W-02A: saved max 20 without armour -> 5, HP 17 clamped to 5")
	high.player.max_hp = 64
	high.player.hp = 64
	var h2 := _fresh()
	t.check(h2.load_dict(high).is_empty() and h2.max_hp == 5 and h2.hp == 5, "4W-02A: saved 64/64 without armour -> 5/5 (the old range check alone would have kept 64)")
	# armour max 10 in the file, saved max 9 (the wrong armour's number): corrected to the equipped armour
	var wrong := _snap(gs)
	wrong.player.max_hp = 9
	wrong.player.hp = 9
	var w := _fresh()
	t.check(w.load_dict(wrong).is_empty() and w.max_hp == 10 and w.hp == 9, "4W-02A: saved max 9 with Titan armour -> 10, HP 9 kept")
	# items are never deleted by the normalisation
	t.check(h.bag.to_array().size() == plain.bag.to_array().size() and w.guardian4r.crafted_tech.get("titan_guard_armor", false), "4W-02A: normalisation keeps the bag and the crafted items")
	# malformed data is still rejected
	for bad in [0, 4, 65]:
		var d2 := _snap(gs)
		d2.player.max_hp = bad
		d2.player.hp = mini(3, bad)
		t.check(not _fresh().load_dict(d2).is_empty(), "4W-02A: max HP %d is still rejected" % bad)
	var d3 := _snap(gs)
	d3.player.hp = 11
	t.check(not _fresh().load_dict(d3).is_empty(), "4W-02A: HP above the saved maximum is still rejected")
	var d4 := _snap(gs)
	d4.player.max_hp = "ten"
	t.check(not _fresh().load_dict(d4).is_empty(), "4W-02A: a non-numeric max HP is still rejected")


func _legacy_fixtures() -> void:
	for f in ["save_v1_from_1b.json", "save_v2_from_2a.json"]:
		var fa := FileAccess.open("res://tests/fixtures/saves/" + f, FileAccess.READ)
		var d = JSON.parse_string(fa.get_as_text())
		var gs := _fresh()
		var errs := gs.load_dict(d)
		t.check(errs.is_empty() and gs.max_hp == 5 and gs.hp <= gs.max_hp and gs.max_hp_normalized_from == 0, "4W-02A: legacy fixture %s loads: max 5, nothing normalised (%s)" % [f, str(errs)])


## Before 4W-02A the craft rule rebuilt Max HP as 5 + 4G tier and dropped the 4R armour bonus.
func _craft_keeps_4r_bonus() -> void:
	var gs := _fresh()
	_wear(gs, "titan_guard_armor")
	gs.sync_max_hp()
	gs.hp = 4
	gs.bag.add("chitin_plate", 1)
	gs.bag.add("deepwater_fiber", 1)
	var err := gs.craft("craft_armor_t1")
	t.check(err == "" and gs.guardians.armor_tier == 1, "fixture: the 4G Reinforced Armour recipe is crafted (%s)" % err)
	t.check(gs.max_hp == 5 + 2 + 5, "4W-02A: crafting a 4G plate while wearing Titan armour keeps the 4R bonus: 12 (got %d)" % gs.max_hp)
	t.check(gs.hp == 6, "4W-02A: the craft's own +2 heal (existing rule) is all the HP it gives: 4 -> 6 (got %d)" % gs.hp)
