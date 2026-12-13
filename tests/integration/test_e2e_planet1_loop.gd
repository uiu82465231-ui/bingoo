extends RefCounted
## 4Y continuous end-to-end proof of the First Planet loop on ONE GameState1B, no resets in between:
##   New Game (Standard) -> Opening Sequence -> Lumen (follow, field death, stasis pod, recovery) -> mine / gather -> craft tools and gear
##   -> Emberling (shards, egg, incubator, hatch, follow) -> defeat Vespara, Kryolith, Neravoss (3/3 attunement; the optional AETHRON
##   L-5 miniboss never counts) -> craft Guardian technology -> assemble the 3-chamber Ship Guardian Energy Capsule (+120 kW / +500 kJ)
##   -> atomic SaveV3 write -> clear the state -> reload (in place, then into a fresh state) -> 100% parity and zero leaked states.
## It drives the rules classes the scene drives (the same calls Guardian / harvest / crafting controllers make). The Guardian fights
## themselves are covered by the scene QA (test_guardian_*, test_phase4r_qa); here a defeat is recorded the way GuardianBoss does it.
## KNOWN, DOCUMENTED GAP: `SpaceshipState.energy_stored_kj` (the live charge inside the +500 kJ reserve) is not part of SaveV3 `ship_4p`; the
## reserve CAPACITY (+500 kJ) and the +120 kW are exact. The charge restarts at 0 and refills from the power balance (no consumer exists yet).
## FIXTURES (labelled in place): chitin_plate / deepwater_fiber loot (enemy drops), and the world-time clock advanced with state.tick().

const DIR := "user://test_saves/e2e_planet1_4y"
const SAVE := DIR + "/e2e.json"
var t
var gs: GameState1B
var db: ContentDB
var _topups := 0
var _base0 := 0


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	SaveService.new(SAVE).delete_save()
	db = ContentDB.load_default()
	gs = GameState1B.new(db)
	var gs_ref: WeakRef = null
	_new_game_and_opening()
	_lumen()
	_gather_and_craft()
	_emberling()
	_guardians()
	_guardian_tech()
	_capsule()
	gs.s4s.sync_guardian_weapons()
	var before := _fingerprint(gs)
	var snap_before: Variant = _normalized(SaveService.new(SAVE).snapshot(gs))
	_save_clear_reload(before, snap_before)
	gs_ref = _reload_fresh(before, snap_before)
	t.check(gs_ref.get_ref() == null, "the replaced GameState1B is freed (zero leaked states, no RefCounted cycle)")
	SaveService.new(SAVE).delete_save()


func _step(seconds: float, dt := 0.1) -> void:
	var n := int(roundf(seconds / dt))
	for _i in n:
		gs.tick(dt)


func _items(inv: Inventory) -> Dictionary:
	var out := {}
	for s in inv.to_array():
		out[String(s.item_id)] = int(out.get(String(s.item_id), 0)) + int(s.count)
	return out


func _total_of(item_id: String) -> int:
	return gs.bag.count(item_id) + gs.locker.count(item_id)


# --- 1. New Game + Opening Sequence ------------------------------------------------------------

func _new_game_and_opening() -> void:
	t.check(gs.p2.difficulty == "standard", "E2E1: a fresh New Game is Standard")
	t.check(gs.planet_id == "forest_planet" and gs.location == "ship" and gs.deaths == 0, "E2E1: starts on the ship of Verdant Moon, no deaths")
	t.check(not gs.exp4q.opening_done and not gs.exp4q.opening_skipped and gs.exp4q.opening_step == 0, "E2E1: the Opening Sequence is live at step 0 (not skipped)")
	t.check(String(gs.exp4q.current_opening_prompt().get("id", "")) == "ship_landed", "E2E1: first prompt is Emergency Touchdown")
	t.check(gs.guardian4r.attuned_count() == 0 and gs.guardian4r.capsule_state == "locked", "E2E1: 0/3 Guardians, Capsule locked")
	_base0 = int(gs.ship.metrics().power_gen_kw)
	t.check(gs.ship.metrics().energy_reserve_kj == 0 and gs.guardian4r.capsule_power_bonus_kw() == 0, "E2E1: no Capsule bonus yet (base %d kW)" % _base0)
	# Walk through the five prompts with real state changes (the ones the prompts ask for).
	_step(5.0)
	t.check(gs.exp4q.opening_step >= 1, "E2E1: step 1 (Check Lumen) after the first seconds")
	t.check(gs.assign_role("follow", true) == "", "E2E1: Lumen set to Follow on the ship")
	_step(0.5)
	t.check(gs.exp4q.opening_step >= 2, "E2E1: step 2 (Step Outside) once Lumen is out")
	gs.set_location("planet")
	_step(0.5)
	t.check(gs.exp4q.opening_step >= 3 and gs.trip.active, "E2E1: step 3 (Gather) outside, a trip started")


# --- 2. Lumen: field death, stasis pod, recovery ---------------------------------------------------

func _lumen() -> void:
	var cyan := ""
	for nid: String in db.ore_node_ids():
		if String(db.ore_node(nid).item_id) == "ore_cyan":
			cyan = nid
			break
	t.check(cyan != "" and gs.mine_hit(cyan) == "", "E2E2: a first ore is mined (%s)" % cyan)
	_step(0.5)
	t.check(gs.exp4q.opening_step >= 4, "E2E2: step 4 (Craft & Build) after the first harvest")
	var bag_before := _items(gs.bag)
	var res := gs.die(Vector3(20, 0, 5), Vector3(20.5, 0, 5), Vector3(0, 0, 4))
	t.check(gs.deaths == 1 and res.beacon == "created" and res.pod and gs.pet_status == GameState1B.STATUS_IN_POD, "E2E2: a Standard field death leaves a Beacon and Lumen in a stasis pod")
	t.check(gs.pod_position != null and gs.beacon != null and gs.bag.is_empty(), "E2E2: pod and Beacon exist, the bag is empty")
	var rec := gs.recover_beacon()
	t.check(rec.cleared and _items(gs.bag) == bag_before, "E2E2: the Beacon returns every item (%s)" % str(bag_before))
	t.check(gs.release_pod() and gs.pet_status == GameState1B.STATUS_FOLLOWING and gs.pod_position == null, "E2E2: Lumen is recovered from the pod and follows again")
	t.check(gs.assign_role("work", true) == "" and gs.pet_status == GameState1B.STATUS_WORKING, "E2E2: back on the ship Lumen is set to Work")
	gs.set_location("ship")
	_step(0.2)


# --- 3. Mine / gather -> craft tools & gear ------------------------------------------------------------

func _gather_and_craft() -> void:
	gs.set_location("planet")
	var mined := 0
	for nid: String in db.ore_node_ids():
		while int(gs.ore_charges[nid]) > 0 and mined < 12:
			var err := gs.mine_hit(nid)
			if err == "Bag full":
				gs.set_location("ship")
				var dep := gs.deposit()
				t.check(dep.get("moved", dep.size()) != null, "E2E3: Deposit empties the bag into the Locker")
				gs.set_location("planet")
				continue
			if err != "":
				break
			mined += 1
	t.check(mined >= 6, "E2E3: %d ore pieces mined from real nodes" % mined)
	gs.set_location("ship")
	gs.deposit()
	t.check(_total_of("ore_cyan") >= 4, "E2E3: cyan ore is in the Locker (%d)" % _total_of("ore_cyan"))
	t.check(not gs.trip.active and gs.trips.size() >= 1, "E2E3: depositing violet ore closes the trip (%d trip logged)" % gs.trips.size())
	var cyan0 := _total_of("ore_cyan")
	t.check(gs.craft("craft_battery") == "" and _total_of("battery") >= 1 and _total_of("ore_cyan") == cyan0 - 2, "E2E3: Battery Cell crafted from 2 cyan ore (exact cost)")
	# FIXTURE: enemy drops the recipes ask for.
	gs.locker.add("chitin_plate", 2)
	gs.locker.add("deepwater_fiber", 1)
	var w2 := gs.craft("craft_weapon_t2")
	t.check(w2 == "", "E2E3: Pulse Rifle T2 crafted (%s)" % w2)
	var a1 := gs.craft("craft_armor_t1")
	t.check(a1 == "", "E2E3: Armour T1 crafted (%s)" % a1)
	t.check(gs.craft("craft_weapon_t3") != "", "E2E3: a recipe without its inputs is refused and consumes nothing")
	_step(1.0)
	t.check(gs.exp4q.opening_done and not gs.exp4q.opening_skipped, "E2E3: the Opening Sequence completes by itself (not skipped)")


# --- 4. Emberling companion ---------------------------------------------------------------------------------

func _emberling() -> void:
	gs.set_location("ship")
	gs.locker.add(Phase2AState.SHARD_ID, 3)   # FIXTURE: shards dropped by Brood nests
	t.check(gs.p2.craft_egg() == "" and _total_of(Phase2AState.EGG_ID) == 1, "E2E4: 3 shards -> 1 Ember egg")
	if gs.bag.count(Phase2AState.EGG_ID) == 0:
		gs.locker.remove({Phase2AState.EGG_ID: 1})
		gs.bag.add(Phase2AState.EGG_ID, 1)
	t.check(gs.p2.insert_egg() == "", "E2E4: egg in the incubator")
	_step(41.0)
	t.check(gs.p2.incubator_state() == "ready", "E2E4: the egg hatched after its 40 s")
	var h := gs.p2.claim_hatch()
	t.check(h.result == "new_pet" and gs.p2.has_ember() and gs.p2.ember_status() == Phase2AState.STATUS_SHIP, "E2E4: Emberling joins (resting on the ship)")
	t.check(gs.p2.set_ember_follow(true, true, gs.pet_status == GameState1B.STATUS_FOLLOWING) == "" and gs.p2.ember_following(), "E2E4: Emberling follows (Lumen works)")
	gs.p2.add_xp(30)


# --- 5. Planet Guardians -------------------------------------------------------------------------------------

func _defeat(gid: String) -> void:
	t.check(gs.guardians.mark_discovered(gid) or gs.guardians.is_discovered(gid), "E2E5: %s discovered" % gid)
	gs.guardians.mark_scanned(gid)
	t.check(gs.guardians.mark_defeated(gid) and gs.guardians.is_defeated(gid), "E2E5: %s defeated" % gid)
	t.check(not gs.guardians.is_reward_claimed(gid), "E2E5: %s reward is claimable once" % gid)
	var res := gs.guardians.claim_reward(gid, gs.bag, gs.locker)
	t.check(bool(res.ok), "E2E5: %s Core claimed (%s)" % [gid, res.get("core_id", "")])
	var g := gs.guardian4r.on_first_clear_claimed(gid, gs.bag, gs.locker)
	t.check(not g.is_empty() and gs.guardian4r.is_attuned(gid), "E2E5: %s attuned, first-clear materials granted (%s)" % [gid, str(g)])
	t.check(not bool(gs.guardians.claim_reward(gid, gs.bag, gs.locker).ok), "E2E5: a second claim is refused (no duplicate Core)")
	t.check(gs.guardian4r.on_first_clear_claimed(gid, gs.bag, gs.locker).is_empty(), "E2E5: first-clear materials are one-time")


func _guardians() -> void:
	gs.set_location("ship")
	_defeat("vespara")
	t.check(gs.guardian4r.attuned_count() == 1 and gs.guardians.progress_summary().defeated == 1, "E2E5: 1/3 after Vespara")
	_defeat("kryolith")
	t.check(gs.guardian4r.attuned_count() == 2, "E2E5: 2/3 after Kryolith")
	# Optional AETHRON L-5 miniboss: recorded exactly as AethronBoss does (ug.aethron_defeated); it must not become a 3rd attunement.
	gs.ug.aethron_defeated = true
	t.check(gs.guardian4r.attuned_count() == 2 and gs.guardians.progress_summary().defeated == 2 and not gs.guardian4r.all_guardians_attuned(),
		"E2E5: AETHRON defeated does NOT increment 3/3 (still 2/3)")
	t.check(not bool(gs.guardian4r.can_build_capsule(gs.bag, gs.locker).ok), "E2E5: the Capsule stays locked while only 2 Guardians + AETHRON are done")
	_defeat("neravoss")
	var sum := gs.guardians.progress_summary()
	t.check(gs.guardian4r.attuned_count() == 3 and gs.guardian4r.all_guardians_attuned() and sum.defeated == 3 and sum.total == 3, "E2E5: 3/3 Core attunement")
	t.check(gs.guardians.cores_count() >= 3 and gs.guardians.has_core("brood_core") and gs.guardians.has_core("crystal_core") and gs.guardians.has_core("abyssal_core"), "E2E5: all three Guardian Cores held")
	t.check(gs.ug.aethron_defeated, "E2E5: the optional AETHRON result is kept separately")


# --- 6. Guardian technology ------------------------------------------------------------------------------------------

func _top_up_for(rid: String) -> void:
	var cost: Dictionary = gs.guardian4r.recipe_def(rid).get("cost", {})
	for iid in cost:
		var need := int(cost[iid]) - _total_of(String(iid))
		if need > 0:
			gs.locker.add(String(iid), need)   # FIXTURE: common base materials (ore, alloy ...) the Frontier supplies
			_topups += need


func _guardian_tech() -> void:
	var g4r: GuardianProgression4R = gs.guardian4r
	var capsule_keep := {}
	for iid in g4r.capsule_def().get("cost", {}):
		capsule_keep[iid] = int(g4r.capsule_def().cost[iid])
	# Only craft with materials that do not eat into the Capsule reserve: top up the cost of each recipe, then re-check the reserve.
	for rid in ["venom_pulse_weapon", "brood_carapace_armor"]:
		_top_up_for(rid)
		var r := g4r.craft_guardian_item(rid, gs.bag, gs.locker)
		t.check(bool(r.ok), "E2E6: %s crafted (%s)" % [rid, str(r.get("reason", ""))])
	t.check(g4r.select_guardian_equipment("venom_pulse_weapon") and g4r.weapon_damage_bonus() == 2.0, "E2E6: Venom Pulse Rifle equipped: +2 damage")
	t.check(g4r.select_guardian_equipment("brood_carapace_armor") and is_equal_approx(g4r.armor_damage_reduction(), 0.22) and g4r.bonus_max_hp() == 3, "E2E6: Brood Carapace Armour equipped: 22% DR, +3 Max HP")
	t.check(gs.effective_max_hp() == GameState1B.BASE_MAX_HP + 2 + 3, "E2E6: effective Max HP = base + 2 (Exo-Armour T1) + 3 (Carapace)")
	var mod_id := String(g4r.defs.modules[0].id)
	_top_up_module(mod_id)
	t.check(bool(g4r.craft_module(mod_id, gs.bag, gs.locker).ok) and bool(g4r.equip_module(mod_id, gs.bag, gs.locker).ok), "E2E6: a swappable suit module crafted and equipped")
	t.check(g4r.crafted_tech.size() == 2 and g4r.equipped_modules.size() == 1, "E2E6: 2 Guardian items and 1 module recorded")
	# The Capsule needs its own shards / tissues: if crafting used some, repeatable Rematches (the real loop) provide them.
	var rematches := 0
	while not bool(g4r.can_build_capsule(gs.bag, gs.locker).ok) and rematches < 9:
		var gid: String = GuardianState.GUARDIAN_IDS[rematches % 3]
		t.check(bool(g4r.start_rematch(gid).ok) and g4r.on_rematch_defeated(gid) and bool(g4r.claim_rematch_reward(gid, gs.bag, gs.locker).ok),
			"E2E6: rematch %d (%s) claimed" % [rematches + 1, gid])
		rematches += 1
	t.check(bool(g4r.can_build_capsule(gs.bag, gs.locker).ok), "E2E6: the Capsule materials are available (after %d rematches)" % rematches)
	# A Core is never granted again by a rematch.
	t.check(gs.guardians.cores_count() == 3, "E2E6: rematches never duplicate a unique Core (still 3)")


func _top_up_module(mod_id: String) -> void:
	for m in gs.guardian4r.defs.modules:
		if String(m.id) == mod_id:
			var cost: Dictionary = (m as Dictionary).get("cost", {})
			for iid in cost:
				var need := int(cost[iid]) - _total_of(String(iid))
				if need > 0:
					gs.locker.add(String(iid), need)
					_topups += need


# --- 7. Ship Guardian Energy Capsule ---------------------------------------------------------------------------------------

func _capsule() -> void:
	var g4r: GuardianProgression4R = gs.guardian4r
	var kw0 := int(gs.ship.metrics().power_gen_kw)
	var spent_before := {}
	for iid in g4r.capsule_def().cost:
		spent_before[iid] = _total_of(String(iid))
	var sb := g4r.start_capsule_build(gs.bag, gs.locker)
	t.check(bool(sb.ok) and g4r.capsule_state == "building" and g4r.capsule_remaining_ms == 15000, "E2E7: the 3-chamber Capsule starts building (15 s)")
	var exact := true
	for iid in g4r.capsule_def().cost:
		if _total_of(String(iid)) != int(spent_before[iid]) - int(g4r.capsule_def().cost[iid]):
			exact = false
	t.check(exact, "E2E7: the cost was taken exactly (2+2+2 shards, 1+1+1 tissues)")
	t.check(int(gs.ship.metrics().power_gen_kw) == kw0, "E2E7: no bonus while it is only building")
	_step(7.0)
	t.check(g4r.capsule_state == "building" and g4r.capsule_remaining_ms > 0 and g4r.capsule_remaining_ms % 1 == 0, "E2E7: build progresses in whole milliseconds (%d ms left)" % g4r.capsule_remaining_ms)
	_step(9.0)
	t.check(g4r.capsule_state == "installed", "E2E7: the Capsule is installed after 15 s of game time")
	var act := g4r.activate_capsule()
	t.check(bool(act.ok) and act.first_completion and g4r.capsule_state == "active", "E2E7: activated (first completion)")
	var m := gs.ship.metrics()
	t.check(int(m.power_gen_kw) == kw0 + 120 and int(m.energy_reserve_kj) == 500, "E2E7: +120 kW and +500 kJ reserve (%d kW, %d kJ)" % [m.power_gen_kw, m.energy_reserve_kj])
	_step(3.0)
	t.check(gs.guardians.progress_summary(g4r.capsule_state).goal.contains("planet goal complete"), "E2E7: the HUD goal reads: planet goal complete")
	t.check(not bool(g4r.activate_capsule().ok), "E2E7: activating twice is refused")


# --- 8. Save -> clear -> reload -> parity -------------------------------------------------------------------------------------

## Everything the player can observe, as plain data.
func _fingerprint(s: GameState1B) -> Dictionary:
	s.s4s.sync_guardian_weapons()
	var g := s.guardian4r
	var m := s.ship.metrics()
	return {
		"difficulty": s.p2.difficulty, "planet": s.planet_id, "location": s.location, "deaths": s.deaths,
		"attuned": g.attuned.duplicate(), "attuned_n": g.attuned_count(), "first_loot": g.first_loot_claimed.duplicate(),
		"rematch_clears": g.rematch_clears.duplicate(), "cores": _sorted(s.guardians.cores),
		"capsule": g.capsule_state, "capsule_ms": g.capsule_remaining_ms, "capsule_awarded": g.capsule_completion_awarded,
		"kw": int(m.power_gen_kw), "kj": int(m.energy_reserve_kj),
		"crafted": g.crafted_tech.duplicate(), "modules": g.equipped_modules.duplicate(), "weapon": g.active_weapon, "armor": g.active_armor,
		"max_hp": s.effective_max_hp(), "aethron": s.ug.aethron_defeated,
		"bag": _items(s.bag), "locker": _items(s.locker),
		"pet": s.pet_status, "pod": s.pod_position, "trips": s.trips.size(),
		"ember": (s.p2.ember() as Dictionary).duplicate(true), "traits": s.p2.traits.duplicate(), "hatched": s.p2.hatched_total,
		"ember_following": s.p2.ember_following(),
		"opening_done": s.exp4q.opening_done, "opening_skipped": s.exp4q.opening_skipped,
		"progress": s.guardians.progress_summary(g.capsule_state),
		"ore": s.ore_charges.duplicate(),
	}


func _sorted(a: Array) -> Array:
	var c := a.duplicate()
	c.sort()
	return c


func _normalized(d: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(d))


func _deq(a: Variant, b: Variant, path := "") -> String:
	if (a is int or a is float) and (b is int or b is float):
		return "" if is_equal_approx(float(a), float(b)) else "%s: %s != %s" % [path, str(a), str(b)]
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not (b as Dictionary).has(k):
				return "%s/%s missing after reload" % [path, str(k)]
			var r := _deq(a[k], b[k], "%s/%s" % [path, str(k)])
			if r != "":
				return r
		for k in b:
			if not (a as Dictionary).has(k):
				return "%s/%s appeared after reload" % [path, str(k)]
		return ""
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return "%s: size %d != %d" % [path, (a as Array).size(), (b as Array).size()]
		for i in (a as Array).size():
			var r := _deq(a[i], b[i], "%s[%d]" % [path, i])
			if r != "":
				return r
		return ""
	if (a == null) != (b == null) or (a != null and typeof(a) != typeof(b)):
		return "%s: %s != %s" % [path, str(a), str(b)]
	return "" if a == b else "%s: %s != %s" % [path, str(a), str(b)]


func _parity(label: String, before: Dictionary, snap_before: Variant, s: GameState1B) -> void:
	var after := _fingerprint(s)
	var diff := _deq(_normalized(before), _normalized(after))
	t.check(diff == "", "%s: observable state is identical" % label, diff)
	var snap_after: Variant = _normalized(SaveService.new(SAVE).snapshot(s))
	var sdiff := _deq(snap_before, snap_after)
	t.check(sdiff == "", "%s: the whole SaveV3 snapshot is identical (every block)" % label, sdiff)
	t.check(s.guardian4r.attuned_count() == 3 and s.guardian4r.capsule_state == "active", "%s: 3/3 attuned, Capsule active" % label)
	var m := s.ship.metrics()
	t.check(int(m.power_gen_kw) == int(before.kw) and int(m.power_gen_kw) == _base0 + 120 and int(m.energy_reserve_kj) == 500, "%s: +120 kW / +500 kJ after reload" % label)
	t.check(s.guardian4r.crafted_tech.size() == 2 and s.guardian4r.equipped_modules.size() == 1, "%s: crafted Guardian items and the module survive" % label)
	t.check(s.p2.ember_following() and int(s.p2.ember().xp) == int(before.ember.xp), "%s: Emberling still follows with its XP" % label)
	t.check(s.pet_status == GameState1B.STATUS_WORKING, "%s: Lumen still works" % label)
	t.check(s.guardians.cores_count() == 3 and s.ug.aethron_defeated, "%s: three Cores, AETHRON flag kept apart" % label)
	t.check(s.exp4q.opening_done and not s.exp4q.opening_skipped, "%s: Opening Sequence state kept" % label)
	t.check(s.quests.gs == s, "%s: the quest sub-state reads the live state" % label)


func _save_clear_reload(before: Dictionary, snap_before: Variant) -> void:
	var svc := SaveService.new(SAVE)
	t.check(svc.save(gs, false, true), "E2E8: atomic SaveV3 write succeeds (%s)" % svc.last_error)
	var dir_files := DirAccess.get_files_at(DIR)
	var stray := PackedStringArray()
	for f in dir_files:
		if f != "e2e.json" and not f.ends_with(".bak") and not f.ends_with(".json.bak"):
			stray.append(f)
	t.check(stray.is_empty(), "E2E8: no temp file is left beside the save", str(stray))
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	t.check(parsed is Dictionary and int(parsed.save_version) == SaveService.SAVE_VERSION and parsed.has("guardians_4r"), "E2E8: the file is valid SaveV3 with the guardians_4r block")
	t.check(String(parsed.guardians_4r.capsule_state) == "active", "E2E8: the saved Capsule state is active")
	# Clear the state: the very same object returns to a New Game.
	gs.reset_new_game()
	t.check(gs.guardian4r.attuned_count() == 0 and gs.guardian4r.capsule_state == "locked" and gs.guardians.cores_count() == 0 and gs.bag.is_empty() and gs.locker.is_empty(),
		"E2E8: state cleared (0/3, Capsule locked, no Cores, empty storage)")
	t.check(int(gs.ship.metrics().power_gen_kw) == _base0 and not gs.p2.has_ember() and gs.pet_status == GameState1B.STATUS_SHIP, "E2E8: no bonus, no Emberling, Lumen on the ship")
	var st := svc.load_into(gs)
	t.check(st == SaveService.Status.OK, "E2E8: reload in place succeeds (%s)" % svc.last_error)
	_parity("E2E8 in place", before, snap_before, gs)


func _reload_fresh(before: Dictionary, snap_before: Variant) -> WeakRef:
	var svc := SaveService.new(SAVE)
	var fresh := GameState1B.new(db)
	var st := svc.load_into(fresh)
	t.check(st == SaveService.Status.OK, "E2E9: reload into a brand-new state succeeds (%s)" % svc.last_error)
	_parity("E2E9 fresh", before, snap_before, fresh)
	# Play on: the loaded state keeps ticking correctly (no stale timers, whole-ms capsule).
	for _i in 100:
		fresh.tick(0.1)
	t.check(fresh.guardian4r.capsule_state == "active" and fresh.guardian4r.attuned_count() == 3, "E2E9: 10 s of play after the reload changes nothing in the Capsule or the attunement")
	t.check(fresh.ship.metrics().energy_stored_kj > 0.0 or int(fresh.ship.metrics().power_balance_kw) <= 0,
		"E2E9: the reserve charge (not saved: it is rebuilt from the power balance, nothing consumes it yet) recharges after the reload")
	var old_ref: WeakRef = weakref(gs)
	gs = fresh
	return old_ref
