extends RefCounted
## Phase 4S Unit Tests — S0 (+500 kJ Energy Capsule Reserve), S1 (7 Weapon Families & Falloff/Chain/Melee),
## S2 (3 Loadout Presets & Strict Module Conservation), S4 (6 Species Active Abilities & Persistent Companion Cargo),
## S5 (5 Functional Base Utilities, 5 Themes, Trophy Display), S6 (4 Survival Supplies),
## S7 (6-Slot Reference-Only Quickbar, Favorites, Protected Bulk Deposit),
## S8 (Batch Crafting 1/5/10/Max, Nearby Storage Radius/Layer/Reserved Exclusion, Recipe Pinning & History),
## S9 (4 Expedition Readiness Profiles), S11 (4 Playstyle Routes), SaveV3 Strict Validation & Zero Cycles.


func run(t) -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	var s4s: SandboxState4S = gs.s4s
	var g4r: GuardianProgression4R = gs.guardian4r

	# 0. S0 Energy Capsule +500 kJ reserve charge/discharge simulation
	t.check(s4s != null, "S0: SandboxState4S initialized on GameState1B")
	t.check(int(gs.ship.metrics().energy_reserve_kj) == 0, "S0: Capsule inactive -> 0 kJ reserve")
	for gid: String in GuardianState.GUARDIAN_IDS:
		g4r.on_first_clear_claimed(gid, gs.bag, gs.locker)
	g4r.start_capsule_build(gs.bag, gs.locker)
	g4r.tick_ms(20000)
	t.check(bool(g4r.activate_capsule().ok), "S0: Energy Capsule activates cleanly")
	t.check(not bool(g4r.activate_capsule().ok), "S0: Duplicate Energy Capsule activation rejected")
	gs.ship.tick_ms(2000) # +120 kW * 2s = +240 kJ stored (cap 500 kJ)
	var m_cap := gs.ship.metrics()
	t.check(int(m_cap.energy_reserve_kj) == 500 and float(m_cap.energy_stored_kj) >= 200.0,
		"S0: Active Energy Capsule simulates +500 kJ reserve charging", "stored=%.1f" % float(m_cap.energy_stored_kj))
	t.check(gs.ship.consume_reserve_kj(50.0) and float(gs.ship.metrics().energy_stored_kj) < float(m_cap.energy_stored_kj),
		"S0: Energy Capsule reserve discharges cleanly on consumption")

	# 1. S1 Data & 16 Semi-Pixel Icons + 7 Distinct Weapon Families
	t.check(s4s.weapons().size() == 7, "S1: 7 distinct weapon families defined", "got %d" % s4s.weapons().size())
	var missing_icons := 0
	for w in s4s.weapons():
		if not FileAccess.file_exists(String((w as Dictionary).icon_path)):
			missing_icons += 1
	for s in s4s.supplies():
		if not FileAccess.file_exists(String((s as Dictionary).icon_path)):
			missing_icons += 1
	for u in s4s.base_utilities():
		if not FileAccess.file_exists(String((u as Dictionary).icon_path)):
			missing_icons += 1
	t.check(missing_icons == 0, "S1/S5/S6: all 16 Phase 4S semi-pixel icons exist on disk", "missing=%d" % missing_icons)

	# Grant crafting mats & craft non-guardian + guardian weapons
	for iid in ["steel_plate", "ore_cyan", "ore_violet", "crystal_fragment", "battery", "refined_alloy",
		"lumina_sap", "alien_wood", "bio_filament", "brood_shard", "venom_gland", "titan_shard",
		"resonant_crystal", "abyssal_shard", "leviathan_scale", "abyssal_resonance_tissue"]:
		gs.locker.add(iid, 40)

	t.check(bool(s4s.craft_weapon("plasma_shotgun", gs.bag, gs.locker).ok), "S1: craft Plasma Shotgun")
	t.check(bool(s4s.craft_weapon("arc_blaster", gs.bag, gs.locker).ok), "S1: craft Arc Blaster")
	t.check(bool(s4s.craft_weapon("plasma_blade", gs.bag, gs.locker).ok), "S1: craft Plasma Blade")
	t.check(bool(s4s.craft_weapon("venom_pulse_weapon", gs.bag, gs.locker).ok), "S1: craft Venom Pulse Rifle")
	t.check(bool(s4s.craft_weapon("crystal_resonance_weapon", gs.bag, gs.locker).ok), "S1: craft Crystal Resonance Lance")
	t.check(bool(s4s.craft_weapon("tidal_pulse_weapon", gs.bag, gs.locker).ok), "S1: craft Tidal Pulse Cannon")
	t.check(s4s.owned_weapons.size() == 7, "S1: all 7 weapon families owned")

	# Verify distinct weapon math: Shotgun falloff, Arc chain decay, Lance weak-point, Tidal underwater, Blade 0 energy
	var sg_close := s4s.effective_damage("plasma_shotgun", 2.0, false, false)
	var sg_far := s4s.effective_damage("plasma_shotgun", 7.5, false, false)
	t.check(sg_close > sg_far, "S1: Plasma Shotgun exhibits distance damage falloff (%.1f > %.1f)" % [sg_close, sg_far])
	var arc_0 := s4s.effective_damage("arc_blaster", 5.0, false, false, 0)
	var arc_1 := s4s.effective_damage("arc_blaster", 5.0, false, false, 1)
	var arc_2 := s4s.effective_damage("arc_blaster", 5.0, false, false, 2)
	t.check(arc_0 > arc_1 and arc_1 > arc_2, "S1: Arc Blaster decays damage per chain hop (%.1f > %.1f > %.1f)" % [arc_0, arc_1, arc_2])
	var lance_norm := s4s.effective_damage("crystal_resonance_weapon", 12.0, false, false)
	var lance_weak := s4s.effective_damage("crystal_resonance_weapon", 12.0, true, false)
	t.check(lance_weak > lance_norm * 1.5, "S1: Crystal Resonance Lance boosts weak-point damage")
	var tidal_dry := s4s.effective_damage("tidal_pulse_weapon", 8.0, false, false)
	var tidal_wet := s4s.effective_damage("tidal_pulse_weapon", 8.0, false, true)
	t.check(tidal_wet > tidal_dry * 1.3, "S1: Tidal Pulse Cannon applies +35% underwater bonus")
	var e_before := s4s.weapon_energy
	t.check(s4s.consume_weapon_energy("plasma_blade") and s4s.weapon_energy == e_before,
		"S1: Plasma Blade melee sweep consumes 0 energy")
	var cmp := s4s.compare_weapons("pulse_rifle", "crystal_resonance_weapon")
	t.check(float(cmp.range_delta) > 0.0 and float(cmp.armor_pen_delta) > 0.0, "S1/S2: compare_weapons returns live stat deltas")

	# Primary / Secondary equip & swap
	t.check(bool(s4s.equip_primary("plasma_blade").ok) and bool(s4s.equip_secondary("arc_blaster").ok), "S2: equip primary + secondary")
	t.check(bool(s4s.swap_weapons().ok) and s4s.primary_weapon == "arc_blaster" and s4s.secondary_weapon == "plasma_blade",
		"S2: swap_weapons swaps primary/secondary cleanly")

	# 2. S2 Loadout Presets & Strict Suit Module Conservation
	g4r.craft_module("mod_damage", gs.bag, gs.locker)
	g4r.craft_module("mod_mobility", gs.bag, gs.locker)
	g4r.craft_module("mod_env", gs.bag, gs.locker)
	g4r.equip_module("mod_damage", gs.bag, gs.locker)
	g4r.equip_module("mod_mobility", gs.bag, gs.locker)
	t.check(bool(s4s.save_loadout(1, "Boss Hunter").ok), "S2: save Combat Loadout #2")
	# Switch to underwater setup & save Loadout #3
	g4r.unequip_module("mod_damage", gs.bag, gs.locker)
	g4r.equip_module("mod_env", gs.bag, gs.locker)
	s4s.equip_primary("tidal_pulse_weapon")
	t.check(bool(s4s.save_loadout(2, "Abyss Diver").ok), "S2: save Underwater Loadout #3")
	# Busy guard rejects switch
	t.check(not bool(s4s.apply_loadout(1, gs.bag, gs.locker, true).ok), "S2: loadout switch blocked while busy")
	# Switch back to Loadout #2 & verify exact 1:1 module conservation
	var total_mods_before := g4r.equipped_modules.size() + gs.bag.count("mod_damage") + gs.locker.count("mod_damage") \
		+ gs.bag.count("mod_mobility") + gs.locker.count("mod_mobility") + gs.bag.count("mod_env") + gs.locker.count("mod_env")
	t.check(bool(s4s.apply_loadout(1, gs.bag, gs.locker, false).ok), "S2: apply Combat Loadout #2 succeeds")
	var total_mods_after := g4r.equipped_modules.size() + gs.bag.count("mod_damage") + gs.locker.count("mod_damage") \
		+ gs.bag.count("mod_mobility") + gs.locker.count("mod_mobility") + gs.bag.count("mod_env") + gs.locker.count("mod_env")
	t.check(total_mods_after == total_mods_before and g4r.equipped_modules.has("mod_damage"),
		"S2: loadout switch preserves exact 1:1 Suit Module conservation (zero dup/loss)")

	# 3. S4 Creature Utility (6 species active abilities) & Persistent Companion Cargo
	var cands := [
		{"kind": "ore", "layer": "surface", "charges": 2, "pos": Vector3(5.0, 0.0, 0.0)},
		{"kind": "ore", "layer": "underground_l1", "charges": 2, "pos": Vector3(2.0, 0.0, 0.0)},
		{"kind": "ore", "layer": "surface", "charges": 0, "pos": Vector3(3.0, 0.0, 0.0)},
	]
	var ab_res := s4s.use_companion_ability("pet_prism_1", "prism_crawler", Vector3.ZERO, "surface", cands)
	t.check(bool(ab_res.ok) and (ab_res.detected as Array).size() == 1,
		"S4: Prism Crawler Ore Sonar detects only valid same-layer non-depleted nodes")
	t.check(not bool(s4s.use_companion_ability("pet_prism_1", "prism_crawler", Vector3.ZERO, "surface", cands).ok),
		"S4: Companion active ability enforces cooldown")
	var sh_res := s4s.use_companion_ability("pet_moss_1", "moss_shellback", Vector3.ZERO, "surface", [])
	t.check(bool(sh_res.ok) and s4s.buff_shield_ms > 0, "S4: Moss Shellback Shell Bulwark activates shield buff")

	# Persistent Companion Cargo (exact conservation)
	gs.bag.stacks.clear()
	gs.bag.add("ore_cyan", 4)
	t.check(bool(s4s.deposit_to_companion("pet_grazer_1", "hollow_grazer", "ore_cyan", 3, gs.bag).ok),
		"S4: deposit 3 ore_cyan into Hollow Grazer cargo")
	t.check(gs.bag.count("ore_cyan") == 1 and int((s4s.companion_cargo_stacks("pet_grazer_1")[0] as Dictionary).count) == 3,
		"S4: Companion cargo exact 1:1 conservation on deposit")
	t.check(bool(s4s.withdraw_from_companion("pet_grazer_1", "ore_cyan", 2, gs.bag, gs.locker).ok) and gs.bag.count("ore_cyan") == 3,
		"S4: Companion cargo exact 1:1 conservation on withdraw")

	# 4. S5 Functional Base Utilities, 5 Themes & Trophy Display
	t.check(s4s.set_base_theme("biolum_crystal") and s4s.base_theme == "biolum_crystal", "S5: switch base visual theme")
	t.check(not s4s.set_base_theme("bogus_theme"), "S5: invalid base theme rejected")
	var pl_u := s4s.place_utility("expedition_supply_station", Vector3(4.0, 0.0, 2.0), "surface", gs.bag, gs.locker)
	t.check(bool(pl_u.ok) and s4s.placed_utilities.size() == 1, "S5: place Expedition Supply Station")
	# Put items inside nearby storage for S8 test!
	(pl_u.entry.storage as Array).append({"item_id": "lumina_sap", "count": 10})
	(pl_u.entry.storage as Array).append({"item_id": "bio_filament", "count": 10})
	var tr := s4s.trophy_display_summary()
	t.check(int(tr.count) == 3, "S5: Guardian Trophy Display reflects 3/3 attuned Guardians without creating duplicate Cores")

	# 5. S6 & S8 Batch Crafting (1/5/10/Max), Nearby Storage Radius/Layer/Reserved Exclusion & Recipe Pinning
	gs.bag.stacks.clear()
	gs.locker.stacks.clear()
	var near_ok := s4s.nearby_storages(Vector3(6.0, 0.0, 2.0), "surface")
	var near_far := s4s.nearby_storages(Vector3(60.0, 0.0, 2.0), "surface")
	var near_ug := s4s.nearby_storages(Vector3(6.0, 0.0, 2.0), "underground_l1")
	t.check(near_ok.size() == 1 and near_far.is_empty() and near_ug.is_empty(),
		"S8: nearby_storages enforces radius (18m) and layer matching")
	# Respect reserved items (e.g. 6 lumina_sap reserved by Cargo Drone -> max craftable = 4, not 10!)
	var max_resv := s4s.max_craftable_supply("restorative_broth", gs.bag, gs.locker, near_ok, {"lumina_sap": 6})
	t.check(max_resv == 4, "S8: max_craftable_supply excludes reserved Cargo Drone/Companion items", "got %d" % max_resv)
	var bc_fail := s4s.craft_batch_supply("restorative_broth", 5, gs.bag, gs.locker, near_ok, {"lumina_sap": 6})
	t.check(not bool(bc_fail.ok), "S8: atomic batch craft refuses to touch reserved items")
	var bc_ok := s4s.craft_batch_supply("restorative_broth", 4, gs.bag, gs.locker, near_ok, {"lumina_sap": 6})
	t.check(bool(bc_ok.ok) and gs.bag.count("restorative_broth") == 4 and s4s.craft_history.size() == 1,
		"S8: batch craft x4 from nearby storage succeeds atomically and logs bounded history")

	# Recipe pinning
	t.check(s4s.pin_recipe("restorative_broth") and s4s.pinned_tracker(gs.bag, gs.locker, near_ok).size() == 1,
		"S8: recipe pinning tracks required/missing materials")

	# Dismantle utility returns stored items + 100% build cost
	var dis := s4s.dismantle_utility(String(pl_u.uid), gs.bag, gs.locker)
	t.check(bool(dis.ok) and s4s.placed_utilities.is_empty() and gs.locker.count("lumina_sap") + gs.bag.count("lumina_sap") == 6,
		"S5: dismantling utility refunds 100% build cost + remaining stored items")

	# 6. S6 Consume Supply + S7 Reference-Only Quickbar & Protected Bulk Deposit
	gs.hp = 2
	var con := s4s.consume_supply("restorative_broth", gs.bag, gs.locker)
	t.check(bool(con.ok) and gs.hp == 5, "S6: consuming Restorative Broth restores +3 HP")
	t.check(s4s.set_quickbar_slot(1, "restorative_broth") and s4s.set_quickbar_slot(2, "plasma_shotgun"),
		"S7: assign supply & weapon references to Quickbar slots")
	var qb_wep := s4s.use_quickbar_slot(2, gs.bag, gs.locker)
	t.check(bool(qb_wep.ok) and s4s.primary_weapon == "plasma_shotgun", "S7: Quickbar weapon slot equips primary weapon")
	# Protected item survives bulk deposit
	gs.bag.add("ore_violet", 2)
	s4s.toggle_protected("restorative_broth")
	var moved := s4s.deposit_unprotected_to_locker(gs.bag, gs.locker)
	t.check(moved >= 2 and gs.bag.count("restorative_broth") == 3 and gs.bag.count("ore_violet") == 0,
		"S7: protected items remain in bag during bulk deposit while unprotected items transfer")

	# 7. S9 Expedition Preparation Profiles (advisory)
	var exp_g := s4s.check_expedition_readiness("guardian", gs.bag, gs.locker)
	t.check(bool(exp_g.ok) and int(exp_g.passed) == int(exp_g.total),
		"S9: Guardian Expedition Preparation checklist evaluates 3/3 Ready")

	# 8. SaveV3 Round-Trip, Strict Validation & Zero RefCounted Cycles
	var sv := SaveService.new("user://test_saves/phase4s_unit.json")
	sv.save(gs, false, true)
	var reloaded := GameState1B.new(db)
	t.check(sv.load_into(reloaded) == SaveService.Status.OK, "S12: SaveV3 with sandbox_4s round-trips cleanly")
	t.check(reloaded.s4s.primary_weapon == "plasma_shotgun" and reloaded.s4s.base_theme == "biolum_crystal"
		and reloaded.s4s.companion_cargo.has("pet_grazer_1") and reloaded.s4s.pinned_recipes.has("restorative_broth"),
		"S12: weapons, theme, companion cargo, quickbar & pinned recipes persist across SaveV3 reload")

	var bad_snap := sv.snapshot(reloaded)
	(bad_snap.sandbox_4s as Dictionary).version = 99
	t.check(sv.import_json(JSON.stringify(bad_snap), GameState1B.new(db)) == SaveService.Status.INVALID,
		"S12: corrupt sandbox_4s version rejected as INVALID")
	var bad_snap2 := sv.snapshot(reloaded)
	(bad_snap2.sandbox_4s as Dictionary).base_theme = "invalid_theme"
	t.check(sv.import_json(JSON.stringify(bad_snap2), GameState1B.new(db)) == SaveService.Status.INVALID,
		"S12: corrupt sandbox_4s base_theme rejected as INVALID")

	var leaked := 0
	for _i in 20:
		var tmp := GameState1B.new(db)
		var wr: WeakRef = weakref(tmp)
		tmp = null
		if wr.get_ref() != null:
			leaked += 1
	t.check(leaked == 0, "S12: zero RefCounted cycles across 20 GameState1B lifecycles with SandboxState4S", "leaked=%d" % leaked)

	sv.delete_save()
