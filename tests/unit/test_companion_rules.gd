extends RefCounted
## Phase 4L companion rules without scenes: registry, discovery, capture,
## taming, roster/active/work, XP and levels, evolution, nests/eggs/incubator,
## breeding (saved randomness), environmental gear, needs/downed/death and the
## strict SaveV3 "companions_4l" block.

var t


func run(runner) -> void:
	t = runner
	_registry()
	_discovery()
	_capture()
	_taming()
	_roster_and_roles()
	_levels()
	_evolution()
	_eggs_and_incubator()
	_breeding()
	_gear()
	_needs_and_death()
	_one_follower()
	_save_block()


func _st() -> GameState1B:
	return GameState1B.new()


func _snap(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _registry() -> void:
	var db := ContentDB.load_default()
	var reg := CreatureRegistry.load_default()
	var errs := reg.validate(db)
	t.check(errs.is_empty(), "creature registry valid against content", ", ".join(errs))
	t.check(db.is_valid(), "content still valid with the 4L items and recipes", ", ".join(db.errors))
	var full := reg.full_loop_species()
	t.check(full.size() >= 12, "at least 12 species with the full loop (%d)" % full.size(), str(full))
	# Species ids are the ids the game spawns.
	for sid in ["glow_pet", "ember_beetle", "wetland_moth", "moss_shellback", "shard_strider", "crystal_guardian", "cavern_moth",
			"cave_stalker", "glowfin", "shellback", "lantern_stalker", "abyss_manta", "prism_crawler", "root_weaver", "spore_mite",
			"hollow_grazer", "cave_glowfin", "pale_shellback", "blind_stalker", "subterranean_jelly", "magma_shellback",
			"obsidian_crawler", "crystal_burrower", "defense_drone"]:
		t.check(reg.has_species(sid), "registry has %s" % sid)
	t.check(not bool(reg.species("crystal_guardian").capturable) and bool(reg.species("crystal_guardian").guardian), "guardian is never capturable")
	t.check(bool(reg.species("glow_pet").legacy_controller) and bool(reg.species("ember_beetle").legacy_controller), "Lumen and Emberling stay on their own controllers")
	for rid in ["craft_capture_capsule_basic", "craft_capture_capsule_reinforced", "craft_bio_capture_device", "craft_aquatic_capture_module",
			"craft_companion_thermal_suit", "craft_breeding_habitat_kit"]:
		t.check(not db.recipe(rid).is_empty(), "recipe %s exists" % rid)


func _discovery() -> void:
	var s := _st()
	var c := s.comp
	t.check(c.discovery_of("hollow_grazer") == "unknown" and not bool(c.scan_card("hollow_grazer").known), "unknown species shows as Unknown")
	t.check(c.discover("hollow_grazer", "observed") and c.scan_card("hollow_grazer").name == "Hollow Grazer"
		and not c.scan_card("hollow_grazer").has("roles"), "observed: name and temperament only")
	t.check(c.discover("hollow_grazer", "scanned") and c.scan_card("hollow_grazer").has("roles") and bool(c.scan_card("hollow_grazer").tameable),
		"scanned: roles, habitat, capture/tame status")
	t.check(not c.discover("hollow_grazer", "observed") and c.discovery_of("hollow_grazer") == "scanned", "discovery never goes back")
	t.check(not c.discover("nope", "scanned"), "unknown species id refused")


func _capture() -> void:
	var s := _st()
	var c := s.comp
	s.bag.add("capture_capsule_basic", 3)
	var est := c.capture_chance("prism_crawler", "capture_capsule_basic", 4, 4, "w1")
	var low := c.capture_chance("prism_crawler", "capture_capsule_basic", 1, 4, "w1")
	t.check(bool(est.ok) and float(low.chance) > float(est.chance), "weakened creature is easier (%.2f -> %.2f)" % [est.chance, low.chance])
	t.check(not bool(c.capture_chance("crystal_guardian", "capture_capsule_basic", 3, 30, "g").ok), "guardian refused")
	t.check(not bool(c.capture_chance("abyss_manta", "aquatic_capture_module", 3, 14, "m").ok), "observe-only species refused")
	t.check(not bool(c.capture_chance("glowfin", "capture_capsule_basic", 1, 3, "f").ok), "aquatic needs the aquatic module")
	t.check(not bool(c.attempt_capture("w0", "prism_crawler", "capture_capsule_basic", 0, 4, s.bag).ok) and s.bag.count("capture_capsule_basic") == 3,
		"dead creature: refused, device kept")
	# Deterministic: same rng state gives the same outcome.
	var seed := c.rng_state
	var r1 := c.attempt_capture("w1", "prism_crawler", "capture_capsule_basic", 1, 4, s.bag)
	t.check(bool(r1.ok) and s.bag.count("capture_capsule_basic") == 2, "attempt uses one capsule")
	c.rng_state = seed
	var s2 := _st()
	s2.comp.rng_state = seed
	s2.bag.add("capture_capsule_basic", 1)
	var r2 := s2.comp.attempt_capture("w1", "prism_crawler", "capture_capsule_basic", 1, 4, s2.bag)
	t.check(bool(r1.captured) == bool(r2.captured), "same saved rng: same capture outcome (no reload re-roll)")
	# Force a success and a failure.
	var tries := 0
	while not c.captured_wild.has("w2") and tries < 20:
		s.bag.add("capture_capsule_basic", 1)
		var r := c.attempt_capture("w2", "hollow_grazer", "capture_capsule_basic", 1, 10, s.bag)
		if not bool(r.captured):
			t.check(c.roster.filter(func(x): return x.species_id == "hollow_grazer").is_empty() and int(c.wary.get("w2", 0)) > 0,
				"failed capture: no instance, creature wary") if tries == 0 else null
		tries += 1
	var n_before := c.roster.size()
	t.check(c.captured_wild.has("w2"), "captured within a few capsules")
	s.bag.add("capture_capsule_basic", 1)
	var again := c.attempt_capture("w2", "hollow_grazer", "capture_capsule_basic", 1, 10, s.bag)
	t.check(not bool(again.ok) and c.roster.size() == n_before, "the same wild creature is never captured twice")
	var inst := c.find(String(c.captured_wild.w2))
	t.check(inst.species_id == "hollow_grazer" and c.discovery_of("hollow_grazer") == "captured", "instance created; species CAPTURED")
	# Full roster.
	var f := _st()
	for i in f.comp.capacity():
		f.comp.create_instance("spore_mite", "test")
	f.bag.add("capture_capsule_basic", 1)
	var full := f.comp.attempt_capture("wf", "spore_mite", "capture_capsule_basic", 1, 3, f.bag)
	t.check(not bool(full.ok) and f.bag.count("capture_capsule_basic") == 1 and full.reason.contains("roster full"), "roster full: refused, capsule kept")


func _taming() -> void:
	var s := _st()
	var c := s.comp
	s.bag.add("lumina_sap", 6)
	var r := c.feed_wild("g1", "hollow_grazer", "lumina_sap", s.bag)
	t.check(bool(r.ok) and int(r.trust) == 10 and not bool(r.tamed), "preferred food builds trust")
	t.check(not bool(c.feed_wild("s1", "obsidian_crawler", "lumina_sap", s.bag).ok), "hostile species will not take food")
	var tamed := false
	for i in 5:
		var rr := c.feed_wild("g1", "hollow_grazer", "lumina_sap", s.bag)
		if bool(rr.tamed):
			tamed = true
			break
	t.check(tamed and c.captured_wild.has("g1") and c.find(String(c.captured_wild.g1)).source == "tamed", "trust threshold: tamed into the roster")


func _roster_and_roles() -> void:
	var s := _st()
	var c := s.comp
	var a := c.create_instance("hollow_grazer", "test")
	var b := c.create_instance("hollow_grazer", "test")
	t.check(a != b and c.find(a).species_id == c.find(b).species_id, "two of one species are separate instances")
	t.check(c.rename(a, "Biscuit") == "" and c.find(a).nickname == "Biscuit" and c.rename(a, "<b>x</b>") != "", "rename (safe characters only)")
	t.check(c.set_active(a, false) == "" and c.active_uid == a and c.find(a).active_status == "active", "set active")
	t.check(c.set_active(b, false) == "" and c.active_uid == b and c.find(a).active_status == "resting", "switching active: only one active")
	t.check(c.assign_role(b, "farming") == "" and c.active_uid == "" and c.find(b).active_status == "worker", "a worker is not also active")
	t.check(c.assign_role(a, "mining") != "", "role must suit the species")
	t.check(c.recall(b) == "" and c.find(b).active_status == "resting" and c.find(b).assigned_role == "", "recall to base")
	t.check(c.to_storage(a) == "" and c.find(a).active_status == "storage", "store")
	var m := _st()
	m.bag.add("companion_habitat_module", 1)
	var cap := m.comp.capacity()
	t.check(m.comp.add_roster_module(m.bag) == "" and m.comp.capacity() == cap + 2, "habitat module adds roster space")


func _levels() -> void:
	var s := _st()
	var c := s.comp
	var u := c.create_instance("root_weaver", "test")
	var hp1 := c.max_health(c.find(u))
	t.check(c.xp_to_next(1) < c.xp_to_next(10), "XP curve rises")
	t.check(c.add_xp(u, c.xp_to_next(1), "kill:a") == 1 and int(c.find(u).level) == 2, "level up")
	t.check(c.add_xp(u, 500, "kill:a") == -1 and int(c.find(u).level) == 2, "same source key gives XP once")
	t.check(c.max_health(c.find(u)) > hp1, "stats grow with level")
	c.add_xp(u, 999999, "")
	t.check(int(c.find(u).level) == 30, "level cap 30")
	# Work XP only for finished cycles.
	var w := c.create_instance("spore_mite", "test")
	c.assign_role(w, "farming")
	var ev := c.tick_ms(60000, {})
	t.check((ev.work as Array).is_empty() and int(c.find(w).level) == 1, "no XP for an unfinished work cycle")
	ev = c.tick_ms(70000, {})
	var got := c.deliver_work(ev.work, s.locker)
	t.check(got.size() == 1 and s.locker.count("fruit_forest") == 1 and int(c.find(w).experience) > 0, "a finished work cycle delivers to the locker and gives XP")


func _evolution() -> void:
	var s := _st()
	var c := s.comp
	# Linear (Phase 4L) evolution path. Hollow Grazer gained a branching tree in
	# Phase 4L-II, so this test uses Crystal Burrower, which keeps the linear
	# 3-stage path; the branching rules are in test_companion_advanced.gd.
	var u := c.create_instance("crystal_burrower", "test")
	c.rename(u, "Moss")
	var st := c.evolution_status(u)
	t.check(bool(st.available) and not bool(st.ready) and String(st.to_name) == "Deepcore Burrower", "evolution shows target and missing requirements")
	c.find(u).level = 10
	c.find(u).bond = 45
	c.discover("crystal_burrower", "scanned")
	t.check(c.evolve(u, s.bag, true).begins_with("Need"), "missing cost: nothing changes")
	t.check(int(c.find(u).evolution_stage) == 0, "still base form")
	s.bag.add("deep_cavern_prism", 2)
	t.check(c.evolve(u, s.bag, false) != "", "must be at the chamber")
	t.check(c.evolve(u, s.bag, true) == "" and int(c.find(u).evolution_stage) == 1 and s.bag.count("deep_cavern_prism") == 0, "evolved: cost taken once")
	t.check(c.find(u).unique_creature_id == u and c.find(u).nickname == "Moss" and int(c.find(u).bond) == 45, "same id, name and bond after evolving")
	t.check(c.evolve(u, s.bag, true) != "" and int(c.find(u).evolution_stage) == 1, "pressing again does not evolve twice")
	c.find(u).level = 20
	c.find(u).bond = 75
	c.discover("crystal_burrower", "bonded")
	s.bag.add("void_alloy", 1)
	t.check(c.evolve(u, s.bag, true).contains("Time in"), "final form needs time in its home region")
	c.find(u).exposure_ms["underground_l4"] = 90000
	t.check(c.evolve(u, s.bag, true) == "" and int(c.find(u).evolution_stage) == 2 and c.discovery_of("crystal_burrower") == "evolved", "final form")
	t.check(not bool(c.evolution_status(u).available), "no stage past final")


func _eggs_and_incubator() -> void:
	var s := _st()
	var c := s.comp
	var r := c.take_nest_egg("nest_root_a")
	t.check(bool(r.ok) and c.eggs.size() == 1 and c.nest_eggs("nest_root_a") == 1, "nest egg taken; nest keeps count")
	c.take_nest_egg("nest_root_a")
	t.check(not bool(c.take_nest_egg("nest_root_a").ok), "empty nest gives nothing")
	c.tick_ms(300000, {})
	t.check(c.nest_eggs("nest_root_a") >= 1, "nest regrows")
	var aq := c.take_nest_egg("nest_aquatic_a")
	t.check(c.insert_egg(String(aq.egg.egg_id)).contains("Aquatic"), "aquatic egg needs the aquatic module")
	var e1 := String(c.eggs[0].egg_id)
	t.check(c.insert_egg(e1) == "", "egg in the incubator")
	c.tick_ms(60000, {})
	t.check(int(c.incubator.slots[0].progress_ms) == 0, "no energy: incubation paused")
	s.bag.add("battery", 1)
	t.check(c.add_incubator_energy(s.bag) == "", "a cell powers the incubator")
	c.tick_ms(30000, {})
	t.check(int(c.incubator.slots[0].progress_ms) == 30000, "incubating with energy")
	var snap := _snap(s)
	var s2 := _st()
	t.check(s2.load_dict(snap).is_empty() and int(s2.comp.incubator.slots[0].progress_ms) == 30000, "reload mid-incubation keeps progress")
	c.tick_ms(120000, {})
	for i in c.capacity():
		c.create_instance("spore_mite", "test")
	var full := c.claim_hatch(0)
	t.check(not bool(full.ok) and c.incubator.slots[0] != null, "roster full: the hatchling waits in the incubator")
	c.roster.pop_back()
	var ok := c.claim_hatch(0)
	t.check(bool(ok.ok) and c.incubator.slots[0] == null and c.find(String(ok.uid)).source == "hatched", "hatched into the roster")
	t.check(not bool(c.claim_hatch(0).ok), "no second claim")


func _breeding() -> void:
	var s := _st()
	var c := s.comp
	var a := c.create_instance("hollow_grazer", "test", ["strong"])
	var b := c.create_instance("hollow_grazer", "test", ["swift"])
	var m := c.create_instance("magma_shellback", "test")
	t.check(not bool(c.breeding_check(a, m, s.bag, true).ok), "incompatible species refused")
	t.check(not bool(c.breeding_check(a, b, s.bag, true).ok), "needs habitat, maturity and food")
	c.has_breeding_habitat = true
	c.find(a).level = 6
	c.find(b).level = 6
	t.check(c.breeding_check(a, b, s.bag, true).reasons.size() == 1, "only food missing")
	s.bag.add("lumina_sap", 2)
	t.check(c.start_breeding(a, b, s.bag, true) == "" and c.find(a).active_status == "breeding", "breeding started; food used")
	t.check(c.set_active(a, false) != "" and c.assign_role(b, "farming") != "", "breeding creatures cannot go out or work")
	var snap := _snap(s)
	var s2 := _st()
	s2.load_dict(snap)
	var ev1 := c.tick_ms(130000, {})
	var ev2 := s2.comp.tick_ms(130000, {})
	t.check(String(ev1.egg_laid) != "" and c.eggs.size() == 1, "one egg laid")
	t.check(JSON.stringify(c.eggs[0].traits) == JSON.stringify(s2.comp.eggs[0].traits) and c.eggs[0].species_id == s2.comp.eggs[0].species_id,
		"reloading mid-breeding gives the same egg (saved randomness)")
	t.check(c.eggs[0].parentage == [a, b] and c.eggs[0].traits.size() <= 3, "egg has parentage, trait cap")
	c.tick_ms(130000, {})
	t.check(c.eggs.size() == 1 and c.find(a).active_status == "resting", "no second egg; parents back")
	s.bag.add("lumina_sap", 2)
	c.start_breeding(a, b, s.bag, true)
	t.check(c.cancel_breeding() == "" and c.breeding.is_empty() and c.eggs.size() == 1, "removing the pair early: no egg")


func _gear() -> void:
	var s := _st()
	var c := s.comp
	var g := c.create_instance("hollow_grazer", "test")
	var chk := c.env_check(g, "underground_l4")
	t.check(not bool(chk.ok) and (chk.missing as Array).has("companion_thermal_suit"), "L-4 heat: names the thermal suit")
	t.check(c.set_active(g, false, "underground_l4").contains("Thermal"), "cannot go out in L-4 without it")
	s.bag.add("companion_thermal_suit", 1)
	t.check(c.equip_gear(g, "companion_thermal_suit", s.bag) == "" and bool(c.env_check(g, "underground_l4").ok), "suit fitted: L-4 fine")
	t.check(not bool(c.env_check(g, "underwater").ok), "underwater still needs the aquatic harness")
	t.check(bool(c.env_check(c.create_instance("magma_shellback", "t"), "underground_l4").ok), "a magma shellback needs no suit in L-4")
	t.check(c.unequip_gear(g, s.bag) == "" and s.bag.count("companion_thermal_suit") == 1, "gear comes back to the bag")
	t.check(not bool(c.env_check(g, "spore_moon").ok), "spore moon haze needs a rebreather")


func _needs_and_death() -> void:
	var s := _st()
	var c := s.comp
	var u := c.create_instance("prism_crawler", "test")
	c.set_active(u, false)
	c.tick_ms(600000, {"region": "surface"})
	t.check(int(c.find(u).hunger) < 80, "active companions get hungry (%d)" % int(c.find(u).hunger))
	s.bag.add("ore_cyan", 1)
	var before := int(c.find(u).bond)
	t.check(bool(c.feed_companion(u, "ore_cyan", s.bag).preferred) and int(c.find(u).bond) > before, "preferred food raises bond")
	c.damage(u, 999)
	t.check(c.find(u).active_status == "downed" and c.active_uid == "", "0 HP: downed, no longer active")
	var ev := c.tick_ms(46000, {"hardcore": false})
	t.check((ev.recovered as Array).has(u) and int(c.find(u).health) >= 1, "Standard: recovers at the base")
	c.set_active(u, false)
	c.damage(u, 999)
	t.check(c.revive(u) == "" and c.find(u).active_status == "resting", "revive on the spot")
	c.set_active(u, false)
	c.damage(u, 999)
	ev = c.tick_ms(46000, {"hardcore": true})
	t.check((ev.downed_lost as Array).has(u) and bool(c.find(u).permanent_death_status) and c.set_active(u, false) != "",
		"Hardcore: not recovered in time -> permanent death")


func _one_follower() -> void:
	var s := _st()
	var u := s.comp.create_instance("spore_mite", "test")
	s.pet_status = GameState1B.STATUS_FOLLOWING
	t.check(s.comp.set_active(u, s.legacy_following()) != "", "Lumen following: no 4L companion")
	s.pet_status = GameState1B.STATUS_SHIP
	t.check(s.comp.set_active(u, s.legacy_following()) == "", "Lumen on the ship: 4L companion out")
	t.check(s.assign_role("follow", true) != "" and s.pet_status != GameState1B.STATUS_FOLLOWING, "4L companion out: Lumen cannot follow")


func _save_block() -> void:
	var s := _st()
	var c := s.comp
	var a := c.create_instance("hollow_grazer", "test", ["calm"])
	c.set_active(a, false)
	c.discover("hollow_grazer", "scanned")
	c.take_nest_egg("nest_wetland_a")
	var snap := _snap(s)
	t.check(snap.has("companions_4l") and snap.companions_4l.roster.size() == 1, "snapshot carries companions_4l")
	var b := _st()
	t.check(b.load_dict(snap).is_empty() and b.comp.active_uid == a and b.comp.find(a).traits == ["calm"] and b.comp.eggs.size() == 1,
		"round trip")
	t.check(b.comp.create_instance("spore_mite", "t") != a, "ids are not reused after a reload")
	var legacy := snap.duplicate(true)
	legacy.erase("companions_4l")
	var l := _st()
	t.check(l.load_dict(legacy).is_empty() and l.comp.roster.is_empty(), "save without the block: empty roster")
	var cases := {
		"unknown field": func(d): d.companions_4l.extra = 1,
		"duplicate id": func(d): d.companions_4l.roster.append(d.companions_4l.roster[0].duplicate(true)),
		"unknown species": func(d): d.companions_4l.roster[0].species_id = "dragon",
		"two active": func(d): var x = d.companions_4l.roster[0].duplicate(true); x.unique_creature_id = "cr_99"; d.companions_4l.next_uid = 100; d.companions_4l.roster.append(x),
		"active id mismatch": func(d): d.companions_4l.active_uid = "cr_7",
		"level 31": func(d): d.companions_4l.roster[0].level = 31,
		"bond 120": func(d): d.companions_4l.roster[0].bond = 120,
		"unknown trait": func(d): d.companions_4l.roster[0].traits = ["laser_eyes"],
		"dead flag vs status": func(d): d.companions_4l.roster[0].permanent_death_status = true,
		"next_uid reused": func(d): d.companions_4l.next_uid = 1,
		"fractional timer": func(d): d.companions_4l.eggs[0].progress_ms = 10.5,
		"bad stage": func(d): d.companions_4l.roster[0].evolution_stage = 5,
		"with Lumen following": func(d): d.pet.status = "following",
		"SaveV2 with the block": func(d): d.save_version = 2,
	}
	for label in cases:
		var d := snap.duplicate(true)
		cases[label].call(d)
		var x := _st()
		var before := JSON.stringify(x.comp.to_dict())
		t.check(not x.load_dict(d).is_empty() and JSON.stringify(x.comp.to_dict()) == before, "rejected: %s" % label)
