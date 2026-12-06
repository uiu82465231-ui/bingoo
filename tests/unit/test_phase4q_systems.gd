extends RefCounted
## Phase 4Q Core Systems, UX, Difficulty, Inventory QOL, Story, Settings,
## Save Export/Import & Phase 4P Gap-Closure Unit Suite.

var t


func run(runner) -> void:
	t = runner
	_opening_tips_and_discoveries()
	_difficulty_and_inventory_qol()
	_raid_construction_damage_and_repair()
	_energy_and_analytics_30m_gap_closure()
	_story_7_chapters_and_planet_completion()
	_settings_and_save_export_import()
	_weakref_zero_cycles()


func _opening_tips_and_discoveries() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	var eq := gs.exp4q
	t.check(eq != null and not eq.opening_done and eq.opening_step == 0, "Q1: fresh game starts at Opening Step 0")
	gs.set_location("planet")
	eq.tick(1.0)
	t.check(eq.opening_step >= 3, "Q1: stepping outside ship advances Opening Sequence (%d)" % eq.opening_step)
	eq.skip_opening()
	t.check(eq.opening_done and eq.opening_skipped and eq.current_opening_prompt().is_empty(), "Q1: skip_opening finishes cleanly")

	# Contextual tips: fires once, obeys cooldown, never repeats after completion.
	var t1 := eq.trigger_tip("build_mode")
	t.check(t1.contains("Build Mode"), "Q1: contextual tip 'build_mode' fires on first trigger")
	var t2 := eq.trigger_tip("first_ore")
	t.check(t2 == "", "Q1: tip cooldown blocks immediate back-to-back spam")
	eq.tick(13.0)
	var t3 := eq.trigger_tip("build_mode")
	t.check(t3 == "", "Q1: completed tip never triggers again after cooldown")
	var t4 := eq.trigger_tip("first_ore")
	t.check(t4.contains("Bag"), "Q1: new tip fires cleanly after cooldown expires")

	# Exploration discoveries: deterministic reward + duplicate prevention.
	var d1 := eq.claim_discovery("cache_glade_supply")
	t.check(bool(d1.ok) and gs.bag.count("trail_ration") + gs.locker.count("trail_ration") >= 2, "Q2: exploration discovery grants reward cleanly")
	var d2 := eq.claim_discovery("cache_glade_supply")
	t.check(not bool(d2.ok), "Q2: claiming same discovery twice is blocked")


func _difficulty_and_inventory_qol() -> void:
	# Difficulty profiles: Explorer (0.5x), Standard (1.0x), Hardcore (1.5x)
	var g_exp := GameState1B.new(ContentDB.load_default())
	g_exp.p2.difficulty = "explorer"
	var g_std := GameState1B.new(ContentDB.load_default())
	g_std.p2.difficulty = "standard"
	var g_hc := GameState1B.new(ContentDB.load_default())
	g_hc.p2.difficulty = "hardcore"
	for g in [g_exp, g_std, g_hc]:
		g.set_location("planet")
		g.route.started = true
	for _i in 60:
		g_exp.tick(1.0)
		g_std.tick(1.0)
		g_hc.tick(1.0)
	t.check(g_exp.route.hunger > g_std.route.hunger and g_std.route.hunger > g_hc.route.hunger,
		"Q3: Explorer < Standard < Hardcore survival drain verified (%.1f > %.1f > %.1f)" % [g_exp.route.hunger, g_std.route.hunger, g_hc.route.hunger])

	# Inventory QOL: split, merge, sort, transfer, deposit_all (exact integer conservation)
	var db := ContentDB.load_default()
	var bag := Inventory.new(db, 6)
	var locker := Inventory.new(db, 0)
	bag.add("ore_violet", 2)
	bag.add("ore_cyan", 2)
	var before_tot := bag.total()
	t.check(bag.split_stack(0) and bag.stacks.size() == 3 and bag.total() == before_tot, "Q3: split_stack conserves exact item count")
	bag.merge_stacks()
	t.check(bag.stacks.size() == 2 and bag.total() == before_tot, "Q3: merge_stacks consolidates stacks with zero loss")
	bag.sort_stacks()
	t.check(String(bag.stacks[0].item_id) == "ore_cyan" and String(bag.stacks[1].item_id) == "ore_violet", "Q3: sort_stacks orders deterministically")
	var moved := bag.deposit_all_to(locker)
	t.check(moved == before_tot and bag.is_empty() and locker.total() == before_tot, "Q3: deposit_all_to moves all items with exact conservation")


func _raid_construction_damage_and_repair() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 64
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "electronic_circuit", "copper_conductor", "battery", "ore_cyan", "ore_violet", "treated_timber", "reinforced_glass"]:
		gs.locker.add(iid, 40)
	var op := gs.outpost
	op.place_module("power_unit", Vector3(39.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	for sid in op.structures:
		if String(op.structures[sid].module_id) == "power_unit":
			op.structures[sid].power_ms = 600000
	op.place_module("const_foundation", Vector3(41.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rw := op.place_module("const_pillar", Vector3(41.0, 0.0, 5.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rs := op.place_module("defense_repair_station", Vector3(41.0, 0.0, 8.0), 0.0, gs.bag, gs.locker, "surface", 0)
	gs.construction.sync_structures()
	gs.defense.sync_structures()
	t.check(bool(rw.ok) and bool(rs.ok), "Q4/4P-Gap: Pillar & Repair Station placed (%s / %s)" % [String(rw.get("reason", "")), String(rs.get("reason", ""))])
	if bool(rw.ok):
		var wsid := String(rw.id)
		var max_hp := int(gs.construction.hp[wsid])
		var dealt := gs.defense.damage_construction(wsid, 30)
		t.check(dealt == 30 and int(gs.construction.hp[wsid]) == max_hp - 30, "Q4/4P-Gap: Raid damages Phase 4P construction cleanly")
		gs.defense.tick_ms(5000, gs)
		t.check(int(gs.construction.hp[wsid]) > max_hp - 30, "Q4/4P-Gap: Powered Repair Station auto-repairs damaged Phase 4P construction (%d -> %d)" % [max_hp - 30, int(gs.construction.hp[wsid])])


func _energy_and_analytics_30m_gap_closure() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 128
	for iid in ["steel_plate", "refined_alloy", "mechanical_gear", "electronic_circuit", "copper_conductor", "battery", "energy_capacitor", "crystal_fragment", "bio_fuel", "alien_wood", "ore_cyan", "crystal_energy_core", "precision_circuit", "aerospace_alloy", "crystal_processor", "thermal_ceramic", "compressed_biomass", "lumina_sap"]:
		gs.locker.add(iid, 20)
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	var rb := gs.outpost.place_module("biofuel_generator", Vector3(38.0, 0.0, 12.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rbat := gs.outpost.place_module("industrial_battery_bank", Vector3(40.0, 0.0, 12.0), 0.0, gs.bag, gs.locker, "surface", 0)
	var rc := gs.outpost.place_module("crystal_resonance_gen", Vector3(42.0, 0.0, 12.0), 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(rb.ok) and bool(rc.ok) and bool(rbat.ok), "Q6/4P-Gap: Bio-Fuel, Battery Bank & Crystal Resonance Generators placed (%s / %s)" % [String(rb.get("reason", "")), String(rc.get("reason", ""))])
	gs.ind.refresh()
	if bool(rb.ok):
		gs.ind.accept(String(rb.id), "bio_fuel_cell")
	gs.ind.tick_ms(1000)
	if bool(rb.ok):
		t.check(int(gs.ind.ent[String(rb.id)].out_w) > 0, "Q6/4P-Gap: Bio-Fuel Generator burns fuel and outputs power (%d W)" % int(gs.ind.ent[String(rb.id)].out_w))
		gs.ind.ent[String(rb.id)].on = false
	if bool(rc.ok):
		gs.ind.accept(String(rc.id), "cavern_prism")
		gs.ind.tick_ms(1000)
		t.check(int(gs.ind.ent[String(rc.id)].out_w) >= 30000 and int(gs.ind.ent[String(rbat.id)].charge_j) > 0,
			"Q6/4P-Gap: Geothermal/Crystal Resonance Generator outputs high-tier power (%d W, bat=%d J)" % [int(gs.ind.ent[String(rc.id)].out_w), int(gs.ind.ent[String(rbat.id)].charge_j)])

	# 30-minute FactoryAnalytics ring rollover (65 x 30s = 32.5 min) stays O(1) @ 60 slots
	var an: FactoryAnalytics = gs.ind.analytics
	for _i in 65:
		an.record_produced({"steel_plate": 2})
		an.sample(30000)
	var rep30: Dictionary = an.summary("30m")
	var prod30: Dictionary = rep30.get("produced_per_min", {})
	var sp_rate := float(prod30.get("steel_plate", 0.0))
	t.check((an._rings["30m"] as Array).size() == FactoryAnalytics.RING_SIZE and sp_rate > 0.0,
		"Q6/4P-Gap: 30-minute Analytics ring buffer rolls over cleanly in O(1) memory (rate=%.2f/m)" % sp_rate)


func _story_7_chapters_and_planet_completion() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.pet_status = GameState1B.STATUS_FOLLOWING
	gs.civ.settlements["verdari_grove"] = true
	for i in 5:
		gs.res4j.codex_discovered["item_%d" % i] = true
	gs.ug.explored_rooms["l1_start"] = true
	gs.guardians.cores.append("vespara_core")
	gs.guardians.cores.append("kryolith_core")
	gs.guardians.cores.append("neravoss_core")
	gs.ug.aethron_defeated = true
	var sum0: Dictionary = gs.exp4q.completion_summary()
	t.check(int(sum0.chapters_done) == 6, "Q7: 7-Chapter story grants automatic retroactive credit for Chapters 1-6 (%d/7)" % int(sum0.chapters_done))
	# Complete spaceship rooms/components + fuel + readiness -> Chapter 7 & Planet Complete!
	for rid in gs.ship.room_defs:
		gs.ship.rooms_built[String(rid)] = true
	for cid in gs.ship.comp_defs:
		gs.ship.components_built[String(cid)] = true
	gs.ship.fuel_units = 100
	gs.ship.rev += 1
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.guardians.cores.append("aethron_core")
	gs.guardians.nav_core_activated = true
	var sum1: Dictionary = gs.exp4q.completion_summary()
	t.check(int(sum1.chapters_done) == 7 and bool(sum1.planet_complete) and bool(sum1.phase5_ready),
		"Q8: Full Story + 9/9 Ship Readiness marks Verdant Moon Planet Complete & Phase 5 Ready (ch=%d ship=%d/%d)" % [int(sum1.chapters_done), int(sum1.ship_passed), int(sum1.ship_total)])


func _settings_and_save_export_import() -> void:
	var sp := "user://test_saves/settings_4q.json"
	var s1 := SettingsState.new(sp)
	s1.master_vol = 60
	s1.reduced_flash = true
	s1.ui_scale = 1.15
	t.check(s1.save(), "Q9: SettingsState saves cleanly")
	var s2 := SettingsState.new(sp)
	t.check(s2.load_saved() and s2.master_vol == 60 and s2.reduced_flash and is_equal_approx(s2.ui_scale, 1.15),
		"Q9: SettingsState reloads exact values")

	# SaveV3 Export/Import + ExperienceState round-trip
	var gs := GameState1B.new(ContentDB.load_default())
	gs.exp4q.player_name = "Nova"
	gs.exp4q.world_name = "Starhaven"
	gs.exp4q.world_seed = 9090
	gs.exp4q.trigger_tip("build_mode")
	gs.exp4q.claim_discovery("cache_glade_supply")
	var svc := SaveService.new("user://test_saves/export_4q.json")
	var exported := svc.export_json(gs)
	var imported := GameState1B.new(ContentDB.load_default())
	var st := svc.import_json(exported, imported)
	t.check(st == SaveService.Status.OK and imported.exp4q.player_name == "Nova"
		and imported.exp4q.world_seed == 9090 and imported.exp4q.discoveries.has("cache_glade_supply"),
		"Q9/S14: SaveService export_json -> import_json round-trips experience_4q cleanly")
	var bad_st := svc.import_json("{not valid json", imported)
	t.check(bad_st == SaveService.Status.CORRUPT and imported.exp4q.player_name == "Nova",
		"Q9/S14: corrupt imported JSON rejected cleanly without mutating live state")


func _weakref_zero_cycles() -> void:
	var wr := _make_disposable()
	t.check(wr.get_ref() == null, "Q12: GameState1B with ExperienceState & Defense->Construction WeakRef frees with 0 leaks")


func _make_disposable() -> WeakRef:
	var gs := GameState1B.new(ContentDB.load_default())
	return weakref(gs)
