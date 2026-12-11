extends RefCounted
## Phase 4R Unit Tests — 12 Guardian Materials, 15 Real-Effect Guardian Recipes,
## 6 Swappable Suit Modules (exact conservation), First-Clear vs Rematch (incl. Bag-Full Overflow),
## Ship Guardian Energy Capsule (+120 kW, cancel refund, mid-build save/reload),
## Raid Frequency Modes, Exploration Clues, Legacy Migration, Strict SaveV3 Validation & Zero Cycles.


func run(t) -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	var g4r: GuardianProgression4R = gs.guardian4r

	# 1. Data & Art Assets verification
	t.check(g4r != null, "guardian4r initialized on GameState1B")
	var mats: Array = g4r.defs.get("materials", []) as Array
	var mods: Array = g4r.defs.get("modules", []) as Array
	var recs: Array = g4r.guardian_recipes()
	var cl_defs: Dictionary = g4r.defs.get("guardian_clues", {}) as Dictionary
	t.check(mats.size() == 12, "12 Guardian materials defined", "got %d" % mats.size())
	t.check(mods.size() == 6, "6 swappable suit modules defined", "got %d" % mods.size())
	t.check(recs.size() == 15, "15 real-effect Guardian recipes defined", "got %d" % recs.size())
	t.check(cl_defs.size() == 3, "3 Guardian exploration clues defined", "got %d" % cl_defs.size())

	var missing_assets := 0
	for m in mats:
		var mid := String((m as Dictionary).id)
		if db.item(mid).is_empty():
			missing_assets += 1
		if not FileAccess.file_exists(String((m as Dictionary).icon_path)):
			missing_assets += 1
	for mod in mods:
		if not FileAccess.file_exists(String((mod as Dictionary).icon_path)):
			missing_assets += 1
	if not FileAccess.file_exists("res://assets/sprites/guardians_4r/item_guardian_energy_capsule.png"):
		missing_assets += 1
	t.check(missing_assets == 0, "all 19 semi-pixel 4R icons & item definitions exist", "missing=%d" % missing_assets)

	# 2. First-Clear vs Rematch & Bag-Full Locker Overflow
	var pre_rem := g4r.can_start_rematch("vespara")
	t.check(not bool(pre_rem.ok), "rematch locked before first-clear attunement")
	var fc := g4r.on_first_clear_claimed("vespara", gs.bag, gs.locker)
	t.check(not fc.is_empty() and g4r.is_attuned("vespara"), "first-clear sets permanent attunement for vespara")
	t.check(gs.bag.count("brood_shard") == 3, "first-clear awards 3 Brood Shards", "got %d" % gs.bag.count("brood_shard"))

	# Start & cancel rematch
	var sr := g4r.start_rematch("vespara")
	t.check(bool(sr.ok) and g4r.rematch_active.has("vespara"), "rematch starts cleanly")
	g4r.cancel_rematch("vespara")
	t.check(not g4r.rematch_active.has("vespara"), "rematch cancel cleans state")

	# Complete rematch & verify no unique Core double-drop
	var cores_before := gs.bag.count("brood_core") + gs.locker.count("brood_core")
	t.check(bool(g4r.start_rematch("vespara").ok), "rematch restarts cleanly after cancel")
	t.check(g4r.on_rematch_defeated("vespara"), "rematch defeat recorded")
	t.check(g4r.rematch_pending.has("vespara"), "rematch defeat creates claimable reward")
	var cr := g4r.claim_rematch_reward("vespara", gs.bag, gs.locker)
	t.check(bool(cr.ok), "rematch reward claims cleanly")
	t.check(int(g4r.rematch_clears.get("vespara", 0)) == 1, "rematch clear counter increments")
	var cores_after := gs.bag.count("brood_core") + gs.locker.count("brood_core")
	t.check(cores_after == cores_before, "rematch NEVER double-drops unique Guardian Core")

	# Bag-full overflow test during rematch reward claim
	gs.bag.stacks.clear()
	for _i in gs.bag.slots:
		gs.bag.stacks.append({"item_id": "scrap", "count": 99})
	var locker_shards_before := gs.locker.count("brood_shard")
	g4r.start_rematch("vespara")
	g4r.on_rematch_defeated("vespara")
	var cr_full := g4r.claim_rematch_reward("vespara", gs.bag, gs.locker)
	t.check(bool(cr_full.ok), "bag-full rematch reward claims cleanly")
	t.check(gs.locker.count("brood_shard") == locker_shards_before + 2,
		"locker received exact overflow Brood Shards (+2)", "got %d" % (gs.locker.count("brood_shard") - locker_shards_before))
	gs.bag.stacks.clear()

	# 3. 15 Real-Effect Guardian Recipes & Before/After Comparison
	g4r.on_first_clear_claimed("kryolith", gs.bag, gs.locker)
	g4r.on_first_clear_claimed("neravoss", gs.bag, gs.locker)
	t.check(g4r.attuned_count() == 3, "all 3 Planet Guardians attuned")

	# Rejection check when lacking materials (deducts 0)
	gs.bag.stacks.clear()
	gs.locker.stacks.clear()
	var fail_craft := g4r.craft_guardian_item("venom_pulse_weapon", gs.bag, gs.locker)
	t.check(not bool(fail_craft.ok), "crafting without materials rejected cleanly")

	# Grant materials and forge all 15 recipes
	for m in mats:
		gs.locker.add(String((m as Dictionary).id), 40)
	for base_id: String in ["ore_cyan", "ore_violet", "crystal_fragment", "battery", "alien_wood",
		"lumina_sap", "steel_plate", "refined_alloy", "bio_filament"]:
		if not db.item(base_id).is_empty():
			gs.locker.add(base_id, 40)

	var cmp := g4r.equipment_comparison("venom_pulse_weapon")
	t.check(float(cmp.new_weapon_bonus) == 2.0 and float(cmp.current_weapon_bonus) == 0.0,
		"equipment_comparison shows clear before/after weapon bonus")

	var forged_all := 0
	for rec in recs:
		var rid := String((rec as Dictionary).id)
		var r := g4r.craft_guardian_item(rid, gs.bag, gs.locker)
		if bool(r.ok):
			forged_all += 1
	t.check(forged_all == 15, "all 15 real-effect Guardian items crafted cleanly", "forged=%d" % forged_all)

	# Verify distinct live stat effects when swapping crafted Guardian equipment
	t.check(g4r.select_guardian_equipment("venom_pulse_weapon"), "select Venom Pulse Rifle")
	t.check(g4r.weapon_damage_bonus() == 2.0 and g4r.weapon_dot_dps() == 8.0, "Venom Pulse Rifle shows +2 dmg over the Pulse Rifle & +8/s DoT (4W-05B)")
	t.check(g4r.select_guardian_equipment("crystal_resonance_weapon"), "select Crystal Resonance Lance")
	t.check(g4r.weapon_damage_bonus() == 24.0 and g4r.weak_point_bonus() == 0.25, "Crystal Resonance Lance adds +24 dmg & +25% weak-point")
	t.check(g4r.select_guardian_equipment("tidal_pulse_weapon"), "select Tidal Pulse Cannon")
	t.check(g4r.weapon_damage_bonus() == 1.0 and g4r.underwater_damage_bonus() == 0.35, "Tidal Pulse Cannon shows +1 dmg & adds +35% underwater bonus (4W-05B)")

	t.check(g4r.select_guardian_equipment("brood_carapace_armor"), "select Brood Carapace Armor")
	t.near(g4r.armor_damage_reduction(), 0.22, 0.001, "Brood Carapace Armor gives 22% DR")
	t.check(g4r.bonus_max_hp() == 3, "Brood Carapace Armor adds +3 Max HP")
	t.check(g4r.select_guardian_equipment("titan_guard_armor"), "select Titan Guard Armor")
	t.near(g4r.armor_damage_reduction(), 0.32, 0.001, "Titan Guard Armor gives 32% DR")
	t.check(g4r.bonus_max_hp() == 5, "Titan Guard Armor adds +5 Max HP")
	t.check(g4r.select_guardian_equipment("abyssal_pressure_suit"), "select Abyssal Pressure Suit")
	t.check(g4r.pressure_immune() and g4r.oxygen_drain_mult() <= 0.50 and g4r.swim_speed_mult() >= 1.25,
		"Abyssal Pressure Suit + Rebreather gives pressure immunity, 0.5x O2 drain, +25% swim")

	# Verify UnderwaterState applies Abyssal Pressure Suit + Rebreather bonuses
	gs.uw.diving = true
	gs.uw.depth_m = 36.0 # deep over-pressure without suit
	gs.uw.oxygen = 100.0
	var uw_ev := gs.uw.tick(2.5, true, false, g4r.oxygen_drain_mult(), g4r.pressure_immune())
	t.check(int(uw_ev.pressure_dmg) == 0, "Abyssal Pressure Suit prevents deep-pressure damage")
	t.check(gs.uw.oxygen > 98.0, "Abyssal Rebreather cuts O2 drain in half", "o2=%.2f" % gs.uw.oxygen)
	gs.uw.diving = false

	t.near(g4r.harvest_speed_mult(), 1.35, 0.001, "Bio Harvester Upgrade gives 1.35x flora harvest speed")
	t.check(g4r.bio_yield_bonus() == 1, "Bio Harvester Upgrade gives +1 bio yield")
	t.near(g4r.mining_speed_mult(), 1.50, 0.001, "Resonance Mining Drill gives 1.50x mining speed")
	t.check(g4r.companion_aquatic_safe(), "Abyssal Companion Suit enables aquatic companion safety")
	t.near(g4r.companion_damage_mult(), 1.30, 0.001, "Companion Bio Harness gives +30% companion damage")
	t.check(g4r.bio_power_bonus_pct() == 25 and g4r.crystal_power_bonus_pct() == 25
		and g4r.battery_cap_bonus_pct() == 25 and g4r.machine_speed_bonus_pct() == 15,
		"all 4 Guardian industry/power upgrades apply passive bonuses")

	# 4. Swappable Suit Modules (6 modules, MAX 2 slots, exact conservation)
	var mod_crafted := 0
	for mod in mods:
		if bool(g4r.craft_module(String((mod as Dictionary).id), gs.bag, gs.locker).ok):
			mod_crafted += 1
	t.check(mod_crafted == 6, "all 6 swappable suit modules crafted", "got %d" % mod_crafted)
	t.check(bool(g4r.equip_module("mod_damage", gs.bag, gs.locker).ok), "equip module #1 (mod_damage)")
	t.check(bool(g4r.equip_module("mod_mobility", gs.bag, gs.locker).ok), "equip module #2 (mod_mobility)")
	t.check(not bool(g4r.equip_module("mod_mining", gs.bag, gs.locker).ok), "3rd module equip rejected (MAX_MODULE_SLOTS=2)")
	t.near(g4r.move_speed_mult(), 1.14, 0.001, "Thruster Mobility Module increases move speed +14%")
	t.check(gs.bag.count("mod_mobility") + gs.locker.count("mod_mobility") == 0, "equipping module removes it from storage (exact conservation)")
	t.check(bool(g4r.unequip_module("mod_mobility", gs.bag, gs.locker).ok), "unequip module frees slot")
	t.check(gs.bag.count("mod_mobility") + gs.locker.count("mod_mobility") == 1, "unequip returns exact 1 module to storage (no dupe/loss)")
	t.check(bool(g4r.equip_module("mod_mining", gs.bag, gs.locker).ok), "equipping new module into freed slot works")

	# 5. Ship Guardian Energy Capsule (+120 kW, Cancel Refund, Mid-Build Save/Reload)
	var before_cancel_shards := gs.bag.count("brood_shard") + gs.locker.count("brood_shard")
	var sb := g4r.start_capsule_build(gs.bag, gs.locker)
	t.check(bool(sb.ok) and g4r.capsule_state == "building", "Ship Guardian Energy Capsule build starts")
	var cb := g4r.cancel_capsule_build(gs.bag, gs.locker)
	t.check(bool(cb.ok) and g4r.capsule_state == "locked", "Ship Guardian Energy Capsule build cancels cleanly")
	var after_cancel_shards := gs.bag.count("brood_shard") + gs.locker.count("brood_shard")
	t.check(after_cancel_shards == before_cancel_shards, "cancel refunds 100% of capsule ingredients")

	# Start again, save mid-build, reload, finish & activate
	t.check(bool(g4r.start_capsule_build(gs.bag, gs.locker).ok), "restart capsule build")
	g4r.tick_ms(4000)
	var mid_ms := g4r.capsule_remaining_ms
	var sv := SaveService.new("user://test_saves/phase4r_unit.json")
	sv.save(gs, false, true)
	var reloaded := GameState1B.new(db)
	var lst := sv.load_into(reloaded)
	t.check(lst == SaveService.Status.OK, "SaveV3 with guardians_4r round-trips cleanly")
	t.check(reloaded.guardian4r.capsule_state == "building" and reloaded.guardian4r.capsule_remaining_ms == mid_ms,
		"mid-build capsule progress survives save/reload")
	t.check(reloaded.guardian4r.crafted_tech.size() == 15, "all 15 crafted Guardian items survive save/reload")
	t.check(reloaded.guardian4r.equipped_modules.size() == 2, "2 equipped suit modules survive save/reload")

	var base_ship_kw := int(reloaded.ship.metrics().power_gen_kw)
	t.check(reloaded.guardian4r.tick_ms(20000), "capsule build completes on tick_ms")
	t.check(reloaded.guardian4r.capsule_state == "installed", "capsule transitions to installed state")
	t.check(bool(reloaded.guardian4r.activate_capsule().ok) and reloaded.guardian4r.capsule_state == "active",
		"capsule activates cleanly")
	var post_ship_kw := int(reloaded.ship.metrics().power_gen_kw)
	t.check(post_ship_kw == base_ship_kw + 120, "active Guardian Energy Capsule adds exact +120 kW to Ship power",
		"before=%d after=%d" % [base_ship_kw, post_ship_kw])

	# 6. Player Freedom — Raid Frequency Modes & Peaceful Sandbox
	t.check(reloaded.guardian4r.set_raid_mode("peaceful"), "raid_mode=peaceful accepted")
	t.check(not reloaded.guardian4r.set_raid_mode("bogus_mode"), "invalid raid_mode rejected")
	reloaded.defense.cooldown_ms = 0
	reloaded.defense.tick_ms(5000, reloaded)
	t.check(reloaded.defense.phase() == "IDLE", "peaceful raid mode never triggers forced raids")
	reloaded.guardian4r.set_raid_mode("relaxed")
	t.near(reloaded.guardian4r.raid_interval_mult(), 2.0, 0.01, "relaxed raid mode uses 2.0x interval")
	reloaded.guardian4r.set_raid_mode("high")
	t.near(reloaded.guardian4r.raid_interval_mult(), 0.6, 0.01, "high raid mode uses 0.6x interval")

	# Exploration Clues
	var clue_res := reloaded.guardian4r.discover_clue("clue_vespara_web")
	t.check(bool(clue_res.ok) and bool(reloaded.guardian4r.clues.get("clue_vespara_web", false)),
		"Guardian exploration clue discovery tracked & marks guardian discovered")

	# 7. Legacy Migration (Save without guardians_4r auto-attunes existing cores)
	var leg := GameState1B.new(db)
	leg.guardians.mark_defeated("vespara")
	leg.guardians.claim_reward("vespara", leg.bag, leg.locker)
	leg.guardians.mark_defeated("kryolith")
	var leg_snap := sv.snapshot(leg)
	leg_snap.erase("guardians_4r")
	var leg_out := GameState1B.new(db)
	var leg_st := sv.import_json(JSON.stringify(leg_snap), leg_out)
	t.check(leg_st == SaveService.Status.OK, "legacy save without guardians_4r loads OK")
	t.check(leg_out.guardian4r.attuned_count() == 2 and leg_out.guardian4r.is_attuned("vespara")
		and leg_out.guardian4r.is_attuned("kryolith") and not leg_out.guardian4r.is_attuned("neravoss"),
		"legacy save automatically syncs permanent Guardian attunement without double-drop")

	# 8. Strict SaveV3 Validation (reject corrupt guardians_4r)
	var bad_snap := sv.snapshot(reloaded)
	(bad_snap.guardians_4r as Dictionary).version = 999
	t.check(sv.import_json(JSON.stringify(bad_snap), GameState1B.new(db)) == SaveService.Status.INVALID,
		"corrupt guardians_4r version rejected as INVALID")
	var bad_snap2 := sv.snapshot(reloaded)
	(bad_snap2.guardians_4r as Dictionary).equipped_modules = ["mod_damage", "mod_mobility", "mod_mining"]
	t.check(sv.import_json(JSON.stringify(bad_snap2), GameState1B.new(db)) == SaveService.Status.INVALID,
		"corrupt >2 equipped modules rejected as INVALID")

	# 9. Zero RefCounted cycles check (WeakRef GC check)
	var leaked := 0
	for _i in 20:
		var tmp := GameState1B.new(db)
		var wr: WeakRef = weakref(tmp)
		tmp = null
		if wr.get_ref() != null:
			leaked += 1
	t.check(leaked == 0, "zero RefCounted cycles across 20 GameState1B lifecycles", "leaked=%d" % leaked)

	sv.delete_save()
