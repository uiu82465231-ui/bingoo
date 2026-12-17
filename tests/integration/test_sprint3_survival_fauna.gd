extends "res://tests/integration/test_forest_landing.gd"
## Sprint 3 Integration Suite: Living Survival Loop (Farming, Water, Cooking) & Expanded Hostile Wildlife.
##   1. Data + species registry: 5+ crops, 8+ cooking recipes, 6 alien species (valid items, sprites, biomes, grounded).
##   2. Farming lifecycle: plant -> water -> 3 growth stages -> harvest -> replant, rain auto-waters, whole-ms timers.
##   3. Water loop: gather Raw Water, boil it to Purified Water, raw vs purified hydration and the short sickness.
##   4. Cooking loop: inventory deduction, hunger / thirst / HP restoration, buffs, Dew & Rain Collector.
##   5. Hostile AI (FaunaBrainS3): aggro across the WorldWrap seam, telegraph, damage + knockback, leash / retreat,
##      neutral animals, packs, night; FaunaBodyS3 against a stub explorer (HP damage, spit bolts, kills + drops, modal freeze).
##   6. Biome spawning is deterministic, capped and grounded on the real Frontier (FaunaControllerS3).
##   7. SaveV3: farming_s3 / survival_s3 round trip, strict refusals, older saves without the blocks still load.
##   8. The real scene: Farm Plot interaction, cooking window, shore water, galley, save + reload.


## A minimal explorer for the body tests (the real PlayerController needs the whole scene).
class StubPlayer extends Node3D:
	var hp := 5
	var max_hp := 5
	var is_down := false
	var in_vehicle := false
	var remote_control := false
	var click_orders = null
	var hits: Array = []
	var pushes: Array = []

	func take_hit(amount: int, _from := Vector3.ZERO, _bio := false) -> void:
		hits.append(amount)
		hp = maxi(0, hp - amount)
		if hp == 0:
			is_down = true

	func apply_current(v: Vector3, _duration := 0.1) -> void:
		pushes.append(v)


class StubHost extends Node:
	var player: StubPlayer
	var state: GameState1B
	var hud = null
	var _db: ContentDB
	var saves := 0
	var frozen := false

	func _autosave(_reason: String) -> void:
		saves += 1

	func combat_paused() -> bool:
		return frozen


const SEAM_SAVE := "user://test_saves/s3_state.json"
const W := WorldWrap.WIDTH


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	_test_data_and_registry()
	_test_biome_spawning_plan()
	_test_farming_lifecycle()
	_test_water_loop()
	_test_cooking_loop()
	_test_collector()
	_test_brain_seam_and_rules()
	await _test_bodies_against_stub()
	_test_save_round_trip_and_compat()
	await _boot()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	state = scene.state
	state.frontier.ensure_seed()
	await _test_scene_farming()
	await _test_scene_cooking_and_water()
	await _test_scene_frontier_fauna()
	scene.queue_free()
	await t.process_frame
	SaveService.new(SAVE).delete_save()
	SaveService.new(SEAM_SAVE).delete_save()


# --- helpers -------------------------------------------------------------------------------------

func _gs() -> GameState1B:
	return GameState1B.new(ContentDB.load_default())


## A plot / collector / stove utility placed through the real 4S pipeline. Returns its uid ("" when refused).
func _place_util(gs: GameState1B, util_id: String, pos: Vector3) -> String:
	gs.locker.add("alien_wood", 6)
	gs.locker.add("bio_filament", 6)
	gs.locker.add("crystal_fragment", 6)
	gs.locker.add("basalt_core", 6)
	var r: Dictionary = gs.s4s.place_utility(util_id, pos, "surface", gs.bag, gs.locker)
	if not bool(r.ok):
		return ""
	return String(gs.s4s.placed_utilities[gs.s4s.placed_utilities.size() - 1].uid)


func _have(gs: GameState1B, iid: String) -> int:
	return gs.bag.count(iid) + gs.locker.count(iid)


func _roundtrip(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


# --- 1. data + registry ----------------------------------------------------------------------------------------

func _test_data_and_registry() -> void:
	var db := ContentDB.load_default()
	var sd := SurvivalS3Data.load_default()
	t.check(sd.errors.is_empty(), "S3 data: survival_s3.json parses", "; ".join(sd.errors))
	var errs := sd.validate(db)
	t.check(errs.is_empty(), "S3 data: every item / recipe / sprite reference resolves", "; ".join(errs))
	t.check(sd.crop_ids().size() >= 5, "S3 farming: at least 5 alien crops", str(sd.crop_ids()))
	var crops_ok := true
	for cid: String in sd.crop_ids():
		var c := sd.crop(cid)
		crops_ok = crops_ok and db.has_item(String(c.seed)) and db.has_item(String(c.produce)) and int(c.grow_ms) > 0 and int(c.water_hold_ms) > 0 \
			and sd.crop_for_seed(String(c.seed)) == cid
	t.check(crops_ok, "S3 farming: every crop has a registered seed + produce, whole-ms growth and water hold")
	t.check(sd.wild_seed_table().size() >= 4, "S3 farming: wild seeds come from foraging (fruit / filament / sap / pollen / spores)")
	t.check(sd.cooking_recipe_ids().size() >= 8, "S3 cooking: at least 8 recipes", str(sd.cooking_recipe_ids().size()))
	var cook_ok := true
	var cats_ok := true
	for rid: String in sd.cooking_recipe_ids():
		var rd := db.recipe(rid)
		cook_ok = cook_ok and not rd.is_empty() and String(rd.station_id) == "field_stove"
		cats_ok = cats_ok and ResourceRegistry.load_default().recipe_category(rid) == "cooking"
	t.check(cook_ok, "S3 cooking: recipes are registered for the Field Stove station")
	t.check(cats_ok, "S3 cooking: recipes sit in their own 'cooking' category (the ship crafting tab is unchanged)")
	for iid in ["water_raw", "water_clean", "alien_meat_raw", "alien_hide", "alien_venom_gland", "bio_core"]:
		t.check(db.has_item(iid), "S3 items: %s is registered" % iid)
	# species roster
	var reg := CreatureRegistry.load_default()
	t.check(reg.s3_species_ids().size() >= 6, "S3 fauna: 6+ alien species registered", str(reg.s3_species_ids()))
	t.check(reg.s3_hostile_ids().size() >= 5, "S3 fauna: at least 5 hostile species", str(reg.s3_hostile_ids()))
	t.check(reg.validate_s3(db).is_empty(), "S3 fauna: registry validates against the content DB", "; ".join(reg.validate_s3(db)))
	var biomes := {}
	var all_ok := true
	for sid: String in reg.s3_species_ids():
		var f := reg.s3_species(sid)
		var sp: Dictionary = f.sprite
		var tex = load(String(sp.path))
		all_ok = all_ok and tex is Texture2D and float(sp.pixel_size) > 0.0 and float(sp.ground_offset_m) >= 0.0 and int(f.hp) >= 1
		all_ok = all_ok and reg.is_known(sid) and not reg.has_species(sid)   # known, but never mixed into the 4L companion roster
		for b in f.biomes:
			biomes[String(b)] = true
	t.check(all_ok, "S3 fauna: zero missing sprite paths, positive scale / ground offset, kept out of the 4L companion roster")
	t.check(biomes.size() == 3, "S3 fauna: all three Frontier biomes host fauna", str(biomes.keys()))
	var kinds := {}
	for sid: String in reg.s3_species_ids():
		kinds[String(reg.s3_species(sid).attack.kind)] = true
	t.check(kinds.has("lunge") and kinds.has("spit") and kinds.has("charge") and kinds.has("melee"),
		"S3 fauna: lunge, ranged spit, telegraphed charge and melee behaviours exist", str(kinds.keys()))
	t.check(float(reg.s3_species("umbra_stalker").night.aggro_mult) > 1.0 and float(reg.s3_species("umbra_stalker").night.day_aggro_mult) < 1.0,
		"S3 fauna: Umbra Stalker is nocturnal")
	t.check(String(reg.s3_species("mossback_strider").temperament) == "neutral" and reg.s3_species("chitin_skitterer").pack is Dictionary,
		"S3 fauna: Mossback is neutral, Chitin Skitterer travels in packs")


func _test_biome_spawning_plan() -> void:
	var gs := _gs()
	var fs := gs.frontier
	fs.ensure_seed()
	var sd := SurvivalS3Data.load_default()
	var seen := {}
	var planned := 0
	var ok_pos := true
	var ok_biome := true
	var ok_group := true
	var det := true
	for cx in range(2, 26):
		for cz in range(2, 26):
			var spec := fs.generate_chunk_spec(cx, cz)
			var plan := FaunaS3.plan_chunk(spec, fs.world_seed, sd)
			if plan.is_empty():
				continue
			planned += 1
			var again := FaunaS3.plan_chunk(spec, fs.world_seed, sd)
			det = det and again.size() == plan.size() and String(again[0].id) == String(plan[0].id) and (again[0].pos as Vector3) == (plan[0].pos as Vector3)
			ok_group = ok_group and plan.size() <= 3
			for sp: Dictionary in plan:
				seen[String(sp.species)] = true
				var rect: Rect2 = spec.rect
				ok_pos = ok_pos and rect.has_point(Vector2(sp.pos.x, sp.pos.z)) and not FrontierState.overlaps_civ_clearing(rect)
				ok_biome = ok_biome and (sd.fauna(String(sp.species)).biomes as Array).has(String(spec.biome))
	t.check(planned > 40, "S3 spawning: a good share of Frontier chunks host fauna", "%d of 576 chunks" % planned)
	t.check(seen.size() == sd.fauna_ids().size(), "S3 spawning: every one of the species spawns somewhere", str(seen.keys()))
	t.check(det, "S3 spawning: the plan is a pure function of seed + chunk (deterministic)")
	t.check(ok_pos and ok_biome and ok_group, "S3 spawning: inside the chunk, never on a civ clearing, matches the species biomes, packs of 3 at most")
	var empty := FaunaS3.plan_chunk(fs.generate_chunk_spec(0, 0), fs.world_seed, sd)
	t.check(empty.is_empty(), "S3 spawning: the landing chunk stays safe")
	# the seam: chunks on the far side of the planet plan from their canonical coordinates
	var m := FrontierState.MAX_COORD
	var edge := FaunaS3.plan_chunk(fs.generate_chunk_spec(m, 5), fs.world_seed, sd)
	for sp: Dictionary in edge:
		t.check(WorldWrap.is_canonical(sp.pos), "S3 spawning: a seam-edge spawn is a canonical position")


# --- 2. farming ------------------------------------------------------------------------------------------------

func _test_farming_lifecycle() -> void:
	var gs := _gs()
	var farm: FarmingState = gs.farm
	var uid := _place_util(gs, "farm_plot", Vector3(4, 0, 6))
	t.check(uid != "" and farm.placed(uid).size() > 0, "S3 farm: a Farm Plot is a placed 4S utility", uid)
	t.check(not farm.plant(uid, "seed_glowroot", gs.bag).ok, "S3 farm: planting needs a seed in the bag (refusal changes nothing)")
	gs.bag.add("seed_glowroot", 1)
	var p: Dictionary = farm.plant(uid, "seed_glowroot", gs.bag)
	t.check(bool(p.ok) and gs.bag.count("seed_glowroot") == 0 and farm.has_crop(uid), "S3 farm: plant consumes the seed")
	t.check(not farm.plant(uid, "seed_glowroot", gs.bag).ok, "S3 farm: a planted plot cannot be planted twice")
	t.check(farm.stage(uid) == FarmingState.STAGE_SPROUT, "S3 farm: stage 1 = sprout")
	farm.tick_ms(100000, false)   # glowroot does not grow dry (dry_rate 0)
	t.check(int(farm.plots[uid].elapsed_ms) == 0 and not farm.is_watered(uid), "S3 farm: an unwatered crop does not grow")
	t.check(not farm.water(uid, gs.bag).ok, "S3 farm: watering needs Raw / Purified Water in the bag")
	gs.bag.add("water_raw", 1)
	var w: Dictionary = farm.water(uid, gs.bag)
	t.check(bool(w.ok) and gs.bag.count("water_raw") == 0 and farm.is_watered(uid), "S3 farm: watering consumes water and enables growth")
	farm.tick_ms(30000, false)
	t.check(farm.stage(uid) == FarmingState.STAGE_GROWING, "S3 farm: stage 2 = growing", farm.stage_name(uid))
	t.check(not farm.harvest(uid, gs.bag, gs.locker).ok, "S3 farm: an unripe crop cannot be harvested")
	farm.tick_ms(45000, false)
	t.check(farm.is_mature(uid) and farm.stage(uid) == FarmingState.STAGE_MATURE and farm.progress_pm(uid) == 1000, "S3 farm: stage 3 = mature")
	var before := _have(gs, "glowroot")
	var h: Dictionary = farm.harvest(uid, gs.bag, gs.locker)
	t.check(bool(h.ok) and _have(gs, "glowroot") == before + 2 and _have(gs, "seed_glowroot") == 1 and not farm.has_crop(uid),
		"S3 farm: harvest gives the produce + a seed back, the plot is free again")
	var replant: Dictionary = farm.plant(uid, "seed_glowroot", gs.bag)
	if not bool(replant.ok):   # the seed went to the ship locker when the bag was full
		gs.bag.add("seed_glowroot", 1)
		gs.locker.remove({"seed_glowroot": 1})
		replant = farm.plant(uid, "seed_glowroot", gs.bag)
	t.check(bool(replant.ok) and farm.has_crop(uid) and farm.stage(uid) == FarmingState.STAGE_SPROUT, "S3 farm: replant after harvest starts a new sprout")
	# rain waters every plot by itself
	farm.plots.clear()
	gs.bag.add("seed_dewberry", 1)
	farm.plant(uid, "seed_dewberry", gs.bag)
	farm.tick_ms(105000, true)
	t.check(farm.is_mature(uid), "S3 farm: rain auto-waters and grows the crop to maturity", farm.stage_name(uid))
	# a dry-tolerant crop still creeps along without water (sungrain 25 %)
	farm.plots.clear()
	gs.bag.add("seed_sungrain", 1)
	farm.plant(uid, "seed_sungrain", gs.bag)
	farm.tick_ms(40000, false)
	t.check(int(farm.plots[uid].elapsed_ms) == 10000, "S3 farm: dry growth uses the crop's permille rate in whole ms", str(farm.plots[uid].elapsed_ms))
	# overflow goes to the locker, never lost
	var gs2 := _gs()
	var u2 := _place_util(gs2, "farm_plot", Vector3(5, 0, 6))
	gs2.farm.plots[u2] = {"crop_id": "sungrain", "elapsed_ms": 90000, "water_ms": 0}
	for iid in ["ore_cyan", "ore_violet", "alien_wood", "crystal_fragment", "bio_filament"]:
		gs2.bag.add(iid, 1)   # a full bag: the harvest has to overflow into the locker
	var tot_before := _have(gs2, "sungrain") + _have(gs2, "seed_sungrain")
	var h2: Dictionary = gs2.farm.harvest(u2, gs2.bag, gs2.locker)
	t.check(bool(h2.ok) and _have(gs2, "sungrain") + _have(gs2, "seed_sungrain") == tot_before + 4, "S3 farm: harvest never loses items (bag, overflow to the locker)")
	# dismantle returns the growing seed (conservation)
	var gs3 := _gs()
	var u3 := _place_util(gs3, "farm_plot", Vector3(6, 0, 6))
	gs3.bag.add("seed_starleaf", 1)
	gs3.farm.plant(u3, "seed_starleaf", gs3.bag)
	var seed_back := gs3.farm.take_seed_back(u3)
	t.check(seed_back == "seed_starleaf" and not gs3.farm.has_crop(u3), "S3 farm: dismantling gives the growing seed back")
	var dis: Dictionary = gs3.s4s.dismantle_utility(u3, gs3.bag, gs3.locker)
	gs3.farm.prune()
	t.check(bool(dis.ok) and gs3.farm.plots.is_empty(), "S3 farm: dismantled plot state is pruned")
	# wild seeds are deterministic and only come from foraged plants
	var a := gs.farm.wild_seed_roll("node_a", "fruit_forest", 2)
	t.check(a == gs.farm.wild_seed_roll("node_a", "fruit_forest", 2), "S3 farm: wild seed roll is deterministic")
	t.check(gs.farm.wild_seed_roll("node_a", "ore_cyan", 2) == "", "S3 farm: ore never drops a seed")
	var found := 0
	for i in 60:
		if gs.farm.wild_seed_roll("node_%d" % i, "fruit_forest", 1) != "":
			found += 1
	t.check(found > 5 and found < 60, "S3 farm: foraging sometimes yields a wild seed", str(found))


# --- 3. water --------------------------------------------------------------------------------------------------

func _test_water_loop() -> void:
	var gs := _gs()
	var sv: SurvivalS3 = gs.surv3
	gs.route.thirst = 10.0
	var g: Dictionary = sv.gather(gs.bag, gs.locker)
	t.check(bool(g.ok) and gs.bag.count("water_raw") == 1 and sv.gathered == 1, "S3 water: gather one flask of Raw Water")
	t.check(not bool(sv.gather(gs.bag, gs.locker).ok), "S3 water: the gather cooldown stops a held key from flooding the bag")
	sv.tick_ms(1000)
	t.check(bool(sv.gather(gs.bag, gs.locker).ok) and gs.bag.count("water_raw") == 2, "S3 water: gathering works again after the cooldown")
	# raw water: partial hydration + a short sickness
	var r: Dictionary = gs.s4s.use_item("water_raw", gs.bag, gs.locker)
	t.check(bool(r.ok) and is_equal_approx(gs.route.thirst, 32.0) and sv.sick_ms > 0, "S3 water: Raw Water = partial hydration (+22) and short water sickness")
	t.check(sv.drain_mult() > 1.0, "S3 water: sickness makes hunger / thirst drain faster", str(sv.drain_mult()))
	sv.tick_ms(26000)
	t.check(sv.sick_ms == 0 and is_equal_approx(sv.drain_mult(), 1.0), "S3 water: the sickness is short and ends by itself (integer ms)")
	# boil it
	t.check(sv.cook("cook_purified_water", gs) == "" and gs.bag.count("water_raw") == 0 and _have(gs, "water_clean") == 1,
		"S3 water: boiling Raw Water at a stove makes Purified Water")
	t.check(sv.cook("cook_purified_water", gs) != "" and _have(gs, "water_clean") == 1, "S3 water: no Raw Water -> no Purified Water (nothing created)")
	gs.route.thirst = 10.0
	var pr: Dictionary = gs.s4s.use_item("water_clean", gs.bag, gs.locker)
	t.check(bool(pr.ok) and is_equal_approx(gs.route.thirst, 70.0) and sv.sick_ms == 0, "S3 water: Purified Water = full hydration (+60), no sickness")
	t.check(not bool(gs.s4s.use_item("water_clean", gs.bag, gs.locker).ok), "S3 water: using an item you no longer own is refused")
	# antitoxin cures the sickness
	sv.sick_ms = 20000
	gs.locker.add("antitoxin_draught", 1)
	var ur: Dictionary = gs.s4s.use_item("antitoxin_draught", gs.bag, gs.locker)
	t.check(bool(ur.ok) and sv.sick_ms == 0 and sv.has_buff("ward"), "S3 water: Antitoxin cures the sickness and grants Ward")


# --- 4. cooking ------------------------------------------------------------------------------------------------

func _test_cooking_loop() -> void:
	var gs := _gs()
	var sv: SurvivalS3 = gs.surv3
	gs.locker.add("alien_meat_raw", 3)
	gs.locker.add("glowroot", 4)
	gs.locker.add("water_clean", 3)
	gs.locker.add("emberpepper", 2)
	gs.locker.add("sungrain", 2)
	gs.locker.add("dewberry", 2)
	gs.locker.add("starleaf", 2)
	gs.route.hunger = 10.0
	gs.route.thirst = 10.0
	gs.hp = 2
	var rows := sv.cook_rows(gs)
	t.check(rows.size() >= 8, "S3 cooking: the cooking window lists 8+ recipes", str(rows.size()))
	var broth_before := [_have(gs, "alien_meat_raw"), _have(gs, "glowroot"), _have(gs, "water_clean")]
	t.check(sv.cook("cook_hearty_broth", gs) == "", "S3 cooking: Hearty Broth cooks")
	t.check(_have(gs, "alien_meat_raw") == broth_before[0] - 1 and _have(gs, "glowroot") == broth_before[1] - 1
		and _have(gs, "water_clean") == broth_before[2] - 1 and _have(gs, "hearty_broth") == 1, "S3 cooking: inputs are deducted exactly, one meal appears")
	var ur: Dictionary = gs.s4s.use_item("hearty_broth", gs.bag, gs.locker)
	t.check(bool(ur.ok) and gs.route.hunger > 40.0 and gs.route.thirst > 30.0 and gs.hp == 4 and gs.pending_heal == 2,
		"S3 cooking: a meal restores hunger, thirst and HP", "h=%.1f t=%.1f hp=%d" % [gs.route.hunger, gs.route.thirst, gs.hp])
	t.check(_have(gs, "hearty_broth") == 0, "S3 cooking: eating consumes the meal")
	# buffs
	t.check(sv.cook("cook_emberpepper_curry", gs) == "" and _have(gs, "emberpepper_curry") == 1, "S3 cooking: Emberpepper Curry cooks")
	var cu: Dictionary = gs.s4s.use_item("emberpepper_curry", gs.bag, gs.locker)
	t.check(bool(cu.ok) and sv.has_buff("hardened"), "S3 cooking: Emberpepper Curry grants Hardened")
	for rid in ["cook_grilled_skewer", "cook_glowroot_stew", "cook_dewberry_tonic", "cook_starleaf_tea", "cook_trail_ration"]:
		gs.locker.add("water_clean", 2)
		gs.locker.add("glowroot", 2)
		gs.locker.add("alien_meat_raw", 1)
		gs.locker.add("emberpepper", 1)
		gs.locker.add("sungrain", 1)
		gs.locker.add("dewberry", 2)
		gs.locker.add("starleaf", 1)
		var e := sv.cook(rid, gs)
		t.check(e == "", "S3 cooking: %s cooks" % rid, e)
	t.check(sv.cooked >= 6, "S3 cooking: cooked counter advances", str(sv.cooked))
	gs.locker.add("glowroot_stew", 1)
	var su: Dictionary = gs.s4s.use_item("glowroot_stew", gs.bag, gs.locker)
	t.check(bool(su.ok) and sv.has_buff("swift") and sv.speed_mult() > 1.05, "S3 cooking: Glowroot Stew grants Swift (+12% speed)")
	gs.locker.add("mossback_roast", 1)
	gs.s4s.use_item("mossback_roast", gs.bag, gs.locker)
	t.check(sv.has_buff("hardened") and sv.defense_cut() >= 0.19 and sv.defense_cut() <= 0.5, "S3 cooking: Mossback Roast grants Hardened (damage reduction)", str(sv.defense_cut()))
	sv.tick_ms(91000)
	t.check(not sv.has_buff("hardened") and not sv.has_buff("swift") and is_equal_approx(sv.speed_mult(), 1.0), "S3 cooking: buffs time out in whole ms")
	t.check(sv.cook("cook_not_a_recipe", gs) != "", "S3 cooking: unknown recipes are refused")
	# the galley / stove range rule
	var gs2 := _gs()
	var su2 := _place_util(gs2, "field_stove", Vector3(0, 0, 0))
	t.check(su2 != "" and not gs2.surv3.nearest_cooker(Vector3(1.5, 0, 0), "surface").is_empty(), "S3 cooking: a built Field Stove is a cooking place within 2.6 m")
	t.check(gs2.surv3.nearest_cooker(Vector3(5, 0, 0), "surface").is_empty(), "S3 cooking: out of range there is no stove")
	t.check(gs2.surv3.nearest_cooker(Vector3(1.5, 0, 0), "underground_l1").is_empty(), "S3 cooking: a stove on the surface does not cook underground")
	t.check(not gs2.s4s.base_utilities().filter(func(u): return String(u.id) == "field_stove").is_empty(), "S3 cooking: the Field Stove is a buildable base utility")


func _test_collector() -> void:
	var gs := _gs()
	var sv: SurvivalS3 = gs.surv3
	var uid := _place_util(gs, "rain_collector", Vector3(8, 0, 6))
	sv.tick_ms(1)
	t.check(uid != "" and sv.collectors.has(uid), "S3 water: a Dew & Rain Collector registers when built")
	sv.tick_ms(59999)
	t.check(sv.collector_stored(uid) == 1, "S3 water: it fills by itself on an integer-ms timer (1 per 60 s)", str(sv.collector_stored(uid)))
	sv.tick_ms(15000, true)
	t.check(sv.collector_stored(uid) == 2, "S3 water: rain fills it 4x faster", str(sv.collector_stored(uid)))
	sv.tick_ms(600000)
	t.check(sv.collector_stored(uid) == 4, "S3 water: capacity is 4")
	var c: Dictionary = sv.collect(uid, gs.bag)
	t.check(bool(c.ok) and gs.bag.count("water_raw") == 4 and sv.collector_stored(uid) == 0, "S3 water: collecting moves the water into the bag")
	t.check(not bool(sv.collect(uid, gs.bag).ok), "S3 water: an empty collector says so")
	var shore := sv.find_shore(Vector3(10.0, 0, 0), [Rect2(11.0, -6.0, 5.0, 10.0)], gs.frontier)
	t.check(shore.is_finite() and absf(shore.x - 11.0) < 0.01, "S3 water: the landing pond edge is a shore within reach", str(shore))
	t.check(not sv.find_shore(Vector3(0.0, 0, 0), [Rect2(11.0, -6.0, 5.0, 10.0)], gs.frontier).is_finite(), "S3 water: far from water there is no shore")


# --- 5. hostile AI ---------------------------------------------------------------------------------------------

func _fauna(sid: String) -> Dictionary:
	return SurvivalS3Data.load_default().fauna(sid)


## Runs `frames` physics steps of a brain against a fixed explorer. Returns {events, pos, states}.
func _sim(brain: FaunaBrainS3, pos: Vector3, target: Vector3, frames: int, night := false) -> Dictionary:
	var events: Array = []
	var states := {}
	var p := pos
	for i in frames:
		var r := brain.think(1.0 / 60.0, p, target, true, night)
		p += r.move
		for e in r.events:
			events.append(e)
		states[brain.state_name()] = true
	return {"events": events, "pos": p, "states": states}


func _kinds(events: Array) -> Array:
	return events.map(func(e): return String(e.kind))


func _test_brain_seam_and_rules() -> void:
	var hound := FaunaBrainS3.new(_fauna("razorback_hound"), Vector3(WorldWrap.MIN_X + 3.0, 0, 0))
	var start := Vector3(WorldWrap.MIN_X + 3.0, 0, 0)
	var target := Vector3(WorldWrap.MAX_X - 3.0, 0, 0)   # 6 m away across the seam, 2058 m the long way round
	hound.think(1.0 / 60.0, start, target, true, false)
	var second := hound.think(1.0 / 60.0, start, target, true, false)
	t.check(hound.state != FaunaBrainS3.S.IDLE and (second.move.x < 0.0 or hound.state == FaunaBrainS3.S.TELEGRAPH),
		"S3 hostile AI: aggro across the WorldWrap seam, the chase runs the short way (west)", "%s %s" % [hound.state_name(), str(second.move)])
	hound = FaunaBrainS3.new(_fauna("razorback_hound"), start)
	var sim := _sim(hound, start, target, 200)
	var kinds := _kinds(sim.events)
	t.check(kinds.has("telegraph") and kinds.has("strike") and kinds.has("hit"), "S3 hostile AI: telegraph, then lunge, then a hit across the seam", str(kinds))
	var hit_ev: Dictionary = {}
	for e in sim.events:
		if String(e.kind) == "hit":
			hit_ev = e
			break
	t.check(not hit_ev.is_empty() and int(hit_ev.damage) == 1 and float(hit_ev.knockback) > 0.0 and (hit_ev.dir as Vector3).x < 0.0,
		"S3 hostile AI: the hit carries real damage, knockback and the wrapped direction", str(hit_ev))
	t.check(kinds.find("telegraph") < kinds.find("hit"), "S3 hostile AI: the telegraph always comes before the hit")
	t.check(hound.cd >= 0.0 and sim.states.has("RECOVER") and hound.hits_landed >= 1, "S3 hostile AI: recovery + cooldown after a strike")
	# the explorer steps out of a lunge during the telegraph: no damage
	var dodge := FaunaBrainS3.new(_fauna("razorback_hound"), Vector3.ZERO)
	var d_ev: Array = []
	var dp := Vector3.ZERO
	var tgt := Vector3(4.0, 0, 0)
	for i in 240:
		if dodge.state == FaunaBrainS3.S.TELEGRAPH:
			tgt = Vector3(4.0, 0, 9.0)   # sidestepped away from the locked direction
		var r := dodge.think(1.0 / 60.0, dp, tgt, true, false)
		dp += r.move
		d_ev.append_array(r.events)
		if dodge.attacks_made > 0 and dodge.state == FaunaBrainS3.S.RECOVER:
			break
	t.check(_kinds(d_ev).has("telegraph") and _kinds(d_ev).has("strike") and not _kinds(d_ev).has("hit"),
		"S3 hostile AI: dodging the telegraphed lunge avoids the damage", str(_kinds(d_ev)))
	# leash + retreat
	var lash := FaunaBrainS3.new(_fauna("razorback_hound"), Vector3.ZERO)
	var l_pos := Vector3.ZERO
	var far := Vector3(30.0, 0, 0)
	for i in 600:
		var r := lash.think(1.0 / 60.0, l_pos, Vector3(8.0, 0, 0) if i < 60 else far, true, false)
		l_pos += r.move
	t.check(lash.state == FaunaBrainS3.S.IDLE or lash.state == FaunaBrainS3.S.RETREAT, "S3 hostile AI: leash — it gives up when the explorer is out of range", lash.state_name())
	t.check(WorldWrap.wrapped_distance_xz(l_pos, Vector3.ZERO) < float(_fauna("razorback_hound").leash_m) + 2.0, "S3 hostile AI: it never strays past its leash", str(l_pos))
	# the explorer is on another floor level: ignored
	var lvl := FaunaBrainS3.new(_fauna("razorback_hound"), Vector3.ZERO)
	lvl.think(0.016, Vector3.ZERO, Vector3(3.0, 8.0, 0), true, false)
	t.check(lvl.state == FaunaBrainS3.S.IDLE, "S3 hostile AI: it ignores an explorer on another level")
	# target not ok (down / driving): ignored
	var offb := FaunaBrainS3.new(_fauna("razorback_hound"), Vector3.ZERO)
	offb.think(0.016, Vector3.ZERO, Vector3(3.0, 0, 0), false, false)
	t.check(offb.state == FaunaBrainS3.S.IDLE, "S3 hostile AI: a downed or driving explorer is not attacked")
	# neutral
	var moss := FaunaBrainS3.new(_fauna("mossback_strider"), Vector3.ZERO)
	var ms := _sim(moss, Vector3.ZERO, Vector3(2.0, 0, 0), 120)
	t.check(moss.state == FaunaBrainS3.S.IDLE and not _kinds(ms.events).has("hit"), "S3 hostile AI: Mossback ignores the explorer until provoked")
	moss.provoke()
	var ms2 := _sim(moss, Vector3.ZERO, Vector3(2.0, 0, 0), 240)
	t.check(_kinds(ms2.events).has("hit"), "S3 hostile AI: a provoked Mossback fights back", str(_kinds(ms2.events)))
	# charger
	var chg := FaunaBrainS3.new(_fauna("carapace_charger"), Vector3.ZERO)
	var cs := _sim(chg, Vector3.ZERO, Vector3(6.0, 0, 0), 240)
	var ck := _kinds(cs.events)
	t.check(ck.has("telegraph") and ck.has("strike"), "S3 hostile AI: Carapace Charger telegraphs a charge, then charges", str(ck))
	var tele: Dictionary = {}
	for e in cs.events:
		if String(e.kind) == "telegraph":
			tele = e
			break
	t.check(float(tele.get("duration", 0.0)) >= 0.8 and String(tele.get("attack", "")) == "charge", "S3 hostile AI: the charge has a long, readable telegraph")
	# spitter
	var spt := FaunaBrainS3.new(_fauna("spore_spitter"), Vector3.ZERO)
	var ss := _sim(spt, Vector3.ZERO, Vector3(8.0, 0, 0), 240)
	var spits: Array = ss.events.filter(func(e): return String(e.kind) == "spit")
	t.check(spits.size() >= 1 and float(spits[0].speed) > 0.0 and (spits[0].dir as Vector3).x > 0.9, "S3 hostile AI: Spore Spitter shoots a bolt along the locked direction", str(_kinds(ss.events)))
	t.check(spt.hits_landed == 0, "S3 hostile AI: the spitter hurts through its bolt, not a melee hit")
	# night prowler
	var um := FaunaBrainS3.new(_fauna("umbra_stalker"), Vector3.ZERO)
	t.check(um.aggro_range(true) > um.aggro_range(false) * 3.0, "S3 hostile AI: Umbra Stalker senses far more at night", "%s vs %s" % [um.aggro_range(true), um.aggro_range(false)])
	t.check(um.damage(true) > um.damage(false), "S3 hostile AI: Umbra Stalker hits harder at night")
	var d_day := FaunaBrainS3.new(_fauna("umbra_stalker"), Vector3.ZERO)
	d_day.think(0.016, Vector3.ZERO, Vector3(8.0, 0, 0), true, false)
	var d_night := FaunaBrainS3.new(_fauna("umbra_stalker"), Vector3.ZERO)
	d_night.think(0.016, Vector3.ZERO, Vector3(8.0, 0, 0), true, true)
	t.check(d_day.state == FaunaBrainS3.S.IDLE and d_night.state == FaunaBrainS3.S.CHASE, "S3 hostile AI: the same explorer is noticed at night but not by day")
	# pack alert
	var pk := FaunaBrainS3.new(_fauna("chitin_skitterer"), Vector3.ZERO)
	var pk_far := Vector3(float(_fauna("chitin_skitterer").aggro_m) + 6.0, 0, 0)
	pk.think(0.016, Vector3.ZERO, pk_far, true, false)
	t.check(pk.state == FaunaBrainS3.S.IDLE, "S3 hostile AI: a pack mate far from the explorer sleeps")
	pk.alert()
	pk.think(0.016, Vector3.ZERO, pk_far, true, false)
	t.check(pk.state == FaunaBrainS3.S.CHASE, "S3 hostile AI: a pack alert wakes it from farther away")
	# sanity: every species' attack data has the keys the brain reads
	var sane := true
	for sid: String in SurvivalS3Data.load_default().fauna_ids():
		var f := _fauna(sid)
		sane = sane and float(f.attack.telegraph_s) > 0.1 and float(f.attack.cooldown_s) > 0.3 and int(f.attack.damage) >= 1 and float(f.leash_m) > float(f.aggro_m) \
			and int(f.attack.damage) <= 2 and float(f.chase_speed) >= float(f.speed)
	t.check(sane, "S3 hostile AI: telegraph, cooldown, 1-2 damage (player has 5 HP) and leash > aggro for every species")


func _stub_world() -> Dictionary:
	var host := StubHost.new()
	host.name = "S3StubHost"
	host.state = _gs()
	host._db = ContentDB.load_default()
	host.state.frontier.ensure_seed()
	host.state.location = "planet"   # the stub explorer stands on the planet (Sprint 4: fauna ignore an explorer aboard the ship)
	t.root.add_child(host)
	t.current_scene = host
	var world := Node3D.new()
	world.name = "World"
	host.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	cs.shape = box
	floor_body.add_child(cs)
	world.add_child(floor_body)
	floor_body.position = Vector3(0, -0.5, 0)
	var seam_floor := StaticBody3D.new()
	seam_floor.collision_layer = 1
	var cs2 := CollisionShape3D.new()
	cs2.shape = box
	seam_floor.add_child(cs2)
	world.add_child(seam_floor)
	seam_floor.position = Vector3(WorldWrap.MAX_X - 20.0, -0.5, 0)
	var pl := StubPlayer.new()
	pl.name = "Player"
	world.add_child(pl)
	host.player = pl
	return {"host": host, "world": world, "player": pl, "ctl": FaunaControllerS3.new(host, null)}


func _spawn(w: Dictionary, sid: String, at: Vector3, pack := "", idx := 0) -> FaunaBodyS3:
	var sp := {"id": "fs3_test_%s_%d" % [sid, idx], "species": sid, "pos": at, "pack": pack}
	return (w.ctl as FaunaControllerS3).spawn_body(w.world, sp, 120000)


func _test_bodies_against_stub() -> void:
	var w := _stub_world()
	var host: StubHost = w.host
	var pl: StubPlayer = w.player
	pl.global_position = Vector3.ZERO
	await t.physics_frames(2)
	# melee / lunge hound: HP damage + knockback + feedback
	var hound := _spawn(w, "razorback_hound", Vector3(6, 0, 0))
	await t.physics_frames(2)
	t.check(is_instance_valid(hound) and absf(hound.position.y) < 0.05 and hound.is_in_group("enemy") and hound.collision_layer == ShotResolver.LAYER_ENEMY,
		"S3 body: grounded on the floor, Layer-3 hurtbox, in the 'enemy' group", str(hound.position))
	var spr := hound.get_node_or_null("Sprite") as Sprite3D
	t.check(spr != null and spr.texture != null and spr.pixel_size > 0.0, "S3 body: the sprite loads (zero missing textures)")
	var frames := 0
	while pl.hits.is_empty() and frames < 360:
		await t.physics_frame
		frames += 1
	t.check(not pl.hits.is_empty() and pl.hp < 5 and int(pl.hits[0]) == 1, "S3 body: the hound deals real HP damage to the explorer", "frames=%d hits=%s" % [frames, str(pl.hits)])
	t.check(not pl.pushes.is_empty() and (pl.pushes[0] as Vector3).length() > 1.0, "S3 body: the hit pushes the explorer back (knockback)")
	t.check(not hound.last_telegraph.is_empty() or hound.brain.attacks_made > 0, "S3 body: it telegraphed before it struck")
	var hits_after_first := pl.hits.size()
	await t.physics_frames(30)
	t.check(pl.hits.size() <= hits_after_first + 1, "S3 body: attacks are rate-limited by the cooldown", "%d -> %d" % [hits_after_first, pl.hits.size()])
	# the explorer fights back and collects drops
	var kills_before: int = host.state.surv3.kills
	var guard := 0
	while hound.hp > 0 and guard < 20:
		hound.apply_shot(1)
		guard += 1
	t.check(hound.hp == 0 and not hound.visible and hound.collision_layer == 0, "S3 body: the explorer can kill it (6 hits), the hurtbox is gone")
	var meat := _have(host.state, "alien_meat_raw")
	t.check(meat >= 1, "S3 drops: Raw Alien Meat (guaranteed)", str(meat))
	t.check(host.state.surv3.kills == kills_before + 1, "S3 drops: the kill is counted once")
	t.check(host.state.res4j.is_creature_defeated(hound.stable_loot_id) and host.saves >= 1, "S3 drops: the kill is recorded (stays dead, no duplication) and autosaved")
	var hp_now := pl.hp
	await t.physics_frames(90)
	t.check(pl.hp == hp_now, "S3 body: a dead animal no longer attacks")
	hound.apply_shot(1)
	t.check(host.state.surv3.kills == kills_before + 1, "S3 drops: shooting the corpse again gives nothing")
	hound.queue_free()

	# modal freeze: nothing moves or attacks while a blocking modal is open
	pl.hp = 5
	pl.is_down = false
	pl.hits.clear()
	var frozen_hound := _spawn(w, "razorback_hound", Vector3(5, 0, 0), "", 1)
	await t.physics_frames(2)
	host.frozen = true
	var p0 := frozen_hound.position
	await t.physics_frames(150)
	t.check(frozen_hound.position == p0 and pl.hits.is_empty(), "S3 body: creatures freeze under a blocking modal (ModalFreeze)")
	host.frozen = false
	frozen_hound.queue_free()

	# spitter: a bolt flies and hurts
	pl.hits.clear()
	pl.hp = 5
	var spitter := _spawn(w, "spore_spitter", Vector3(8, 0, 0), "", 2)
	var bolt_seen := false
	frames = 0
	while pl.hits.is_empty() and frames < 420:
		await t.physics_frame
		frames += 1
		bolt_seen = bolt_seen or w.world.get_node_or_null("SpitBolt") != null
	t.check(bolt_seen and not pl.hits.is_empty(), "S3 body: Spore Spitter's bolt flies and damages the explorer", "frames=%d" % frames)
	spitter.queue_free()
	await t.physics_frames(2)

	# neutral Mossback: ignores, then fights back when shot; rich drops
	pl.hits.clear()
	pl.hp = 5
	var moss := _spawn(w, "mossback_strider", Vector3(3, 0, 0), "", 3)
	await t.physics_frames(120)
	t.check(pl.hits.is_empty() and moss.brain.state == FaunaBrainS3.S.IDLE, "S3 body: neutral Mossback leaves the explorer alone")
	moss.apply_shot(1)
	t.check(moss.hp == moss.max_hp - 1 and moss.combat_hostile, "S3 body: hitting it provokes it (and it now counts as hostile for weapon rules)")
	frames = 0
	while pl.hits.is_empty() and frames < 300:
		await t.physics_frame
		frames += 1
	t.check(not pl.hits.is_empty(), "S3 body: a provoked Mossback hits back", "frames=%d" % frames)
	var meat_b := _have(host.state, "alien_meat_raw")
	var hide_b := _have(host.state, "alien_hide")
	guard = 0
	while moss.hp > 0 and guard < 30:
		moss.apply_shot(1)
		guard += 1
	# Sprint 11 Calm Planet (changed assertion): one guaranteed item per kill, extras at most 25 % (was 2 meat + 2 hide).
	t.check(_have(host.state, "alien_meat_raw") >= meat_b + 1 and _have(host.state, "alien_hide") >= hide_b, "S3 drops: Mossback gives its guaranteed meat (Calm Planet: 1 + hide 25%)")
	moss.queue_free()

	# umbra stalker drops a Bioluminescent Core; pack skitterer drops chitin
	for i in 8:
		var umbra := _spawn(w, "umbra_stalker", Vector3(30, 0, 0), "", 40 + i)
		guard = 0
		while umbra.hp > 0 and guard < 20:
			umbra.apply_shot(1)
			guard += 1
		umbra.queue_free()
	t.check(_have(host.state, "bio_core") >= 1, "S3 drops: Umbra Stalker drops a Bioluminescent Core", str(_have(host.state, "bio_core")))
	for i in 12:
		var sp2 := _spawn(w, "spore_spitter", Vector3(40, 0, 0), "", 20 + i)
		guard = 0
		while sp2.hp > 0 and guard < 12:
			sp2.apply_shot(1)
			guard += 1
		sp2.queue_free()
	t.check(_have(host.state, "alien_venom_gland") >= 1, "S3 drops: Spore Spitters drop Venom Glands", str(_have(host.state, "alien_venom_gland")))
	var roll := FaunaS3.roll_drops(_fauna("carapace_charger"), 12345)
	var chitin := 0
	for it in roll.items:
		if String(it[0]) == "chitin_plate":
			chitin += int(it[1])
	t.check(chitin == 1 and FaunaS3.roll_drops(_fauna("carapace_charger"), 12345).items == roll.items, "S3 drops: Carapace Charger always drops 1 Chitin (Calm Planet, was 2); rolls are deterministic")

	# pack: a mate that noticed the explorer alerts the rest
	pl.hits.clear()
	pl.hp = 5
	pl.global_position = Vector3.ZERO
	var a := _spawn(w, "chitin_skitterer", Vector3(5, 0, 0), "fp3_t", 5)
	var b := _spawn(w, "chitin_skitterer", Vector3(5, 0, 4.0), "fp3_t", 6)
	await t.physics_frames(40)
	t.check(a.brain.state != FaunaBrainS3.S.IDLE and (b.brain.alert_left > 0.0 or b.brain.state != FaunaBrainS3.S.IDLE), "S3 body: a pack alerts its mates")
	a.queue_free()
	b.queue_free()

	# WorldWrap seam: the animal lives just past the east seam (canonical x = MIN_X + 3), the explorer stands 6 m away on the west side
	pl.hits.clear()
	pl.hp = 5
	pl.global_position = Vector3(WorldWrap.MAX_X - 3.0, 0, 0)
	var seam_hound := _spawn(w, "razorback_hound", Vector3(WorldWrap.MIN_X + 3.0, 0, 0), "", 7)
	var x0 := seam_hound.position.x
	await t.physics_frames(20)
	t.check(seam_hound.position.x < x0 - 0.2, "S3 seam: the animal runs toward the explorer across the seam, not the long way round", "%s -> %s" % [x0, seam_hound.position.x])
	frames = 0
	while pl.hits.is_empty() and frames < 360:
		await t.physics_frame
		frames += 1
	t.check(not pl.hits.is_empty(), "S3 seam: damage lands across the WorldWrap seam", "frames=%d" % frames)
	seam_hound.queue_free()

	host.queue_free()
	t.current_scene = null
	await t.process_frame


# --- 7. save ---------------------------------------------------------------------------------------------------

func _test_save_round_trip_and_compat() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	var svc := SaveService.new(SEAM_SAVE)
	var plain := svc.snapshot(gs)
	t.check(not plain.has("farming_s3") and not plain.has("survival_s3"), "S3 save: a default state writes no Sprint 3 blocks (older readers unaffected)")
	var uid := _place_util(gs, "farm_plot", Vector3(WorldWrap.MAX_X - 1.0, 0, 9))   # beside the east seam
	var cuid := _place_util(gs, "rain_collector", Vector3(7, 0, 7))
	gs.bag.add("seed_emberpepper", 1)
	gs.farm.plant(uid, "seed_emberpepper", gs.bag)
	gs.bag.add("water_raw", 1)
	gs.farm.water(uid, gs.bag)
	gs.farm.tick_ms(50000, false)
	gs.surv3.tick_ms(1)
	gs.surv3.tick_ms(130000)
	gs.surv3.sick_ms = 12000
	gs.surv3.buffs["swift"] = 33000
	gs.surv3.gathered = 3
	gs.surv3.cooked = 2
	gs.surv3.kills = 4
	gs.farm.harvests = 2
	gs.farm.wild_seeds = 1
	var snap := svc.snapshot(gs)
	t.check(snap.has("farming_s3") and snap.has("survival_s3") and int(snap.save_version) == SaveService.SAVE_VERSION, "S3 save: SaveV3 carries farming_s3 and survival_s3")
	var plot_row: Dictionary = snap.farming_s3.plots[0]
	t.check(WorldWrap.is_canonical(Vector3(plot_row.pos[0], plot_row.pos[1], plot_row.pos[2])), "S3 save: the plot position is canonical", str(plot_row.pos))
	var parsed := _roundtrip(snap)
	var gs2 := GameState1B.new(db)
	var errs := gs2.load_dict(parsed)
	t.check(errs.is_empty(), "S3 save: the state loads back", "; ".join(errs))
	t.check(gs2.farm.plots.has(uid) and String(gs2.farm.plots[uid].crop_id) == "emberpepper" and int(gs2.farm.plots[uid].elapsed_ms) == int(gs.farm.plots[uid].elapsed_ms)
		and int(gs2.farm.plots[uid].water_ms) == int(gs.farm.plots[uid].water_ms), "S3 save: crop, growth and water timers round-trip in whole ms")
	t.check(gs2.farm.stage(uid) == gs.farm.stage(uid) and gs2.farm.harvests == 2 and gs2.farm.wild_seeds == 1, "S3 save: stage and counters round-trip")
	t.check(gs2.surv3.collector_stored(cuid) == gs.surv3.collector_stored(cuid) and gs2.surv3.sick_ms == 12000 and int(gs2.surv3.buffs.get("swift", 0)) == 33000
		and gs2.surv3.gathered == 3 and gs2.surv3.cooked == 2 and gs2.surv3.kills == 4, "S3 save: collector water, sickness, buffs and counters round-trip")
	# a reload keeps simulating from where it stood
	gs2.farm.tick_ms(40000, false)
	t.check(gs2.farm.is_mature(uid) or gs2.farm.progress_pm(uid) > gs.farm.progress_pm(uid), "S3 save: growth resumes after a reload")
	# strict refusals leave the target untouched
	var bad := _roundtrip(snap)
	bad.farming_s3.plots[0].uid = "u4s_9999"
	var gs3 := GameState1B.new(db)
	t.check(not gs3.load_dict(bad).is_empty() and gs3.farm.plots.is_empty(), "S3 save: a plot that is not a placed Farm Plot is refused and nothing is applied")
	var bad2 := _roundtrip(snap)
	bad2.farming_s3.plots[0].elapsed_ms = 1.5
	t.check(not GameState1B.new(db).load_dict(bad2).is_empty(), "S3 save: fractional timers are refused (whole ms only)")
	var bad3 := _roundtrip(snap)
	bad3.survival_s3.sick_ms = -5
	t.check(not GameState1B.new(db).load_dict(bad3).is_empty(), "S3 save: negative sickness is refused")
	var bad4 := _roundtrip(snap)
	bad4.farming_s3.plots[0].crop_id = "moon_cheese"
	t.check(not GameState1B.new(db).load_dict(bad4).is_empty(), "S3 save: an unknown crop is refused")
	var bad5 := _roundtrip(snap)
	bad5.survival_s3.collectors[cuid].stored = 99
	t.check(not GameState1B.new(db).load_dict(bad5).is_empty(), "S3 save: an over-capacity collector is refused")
	# dismantling removes the S3 state, and an older SaveV3 without the blocks loads
	gs.s4s.dismantle_utility(uid, gs.bag, gs.locker)
	gs.farm.prune()
	t.check(not gs.farm.has_crop(uid) and (svc.snapshot(gs).get("farming_s3", {}).get("plots", []) as Array).is_empty(), "S3 save: a dismantled plot leaves no farming data")
	var legacy := _roundtrip(plain)
	var gs4 := GameState1B.new(db)
	t.check(gs4.load_dict(legacy).is_empty() and gs4.farm.is_default() and gs4.surv3.is_default(), "S3 save: an older SaveV3 without the Sprint 3 blocks loads with a clean slate")
	for path in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json", "res://tests/fixtures/saves/save_v3_from_2b.json"]:
		var tmp := "user://test_saves/s3_fixture.json"
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string(path))
		f.close()
		var s := GameState1B.new(db)
		var sv := SaveService.new(tmp)
		var st := sv.load_into(s)
		t.check(st == SaveService.Status.OK and s.farm.is_default() and s.surv3.is_default(), "S3 save: %s still loads (no Sprint 3 data)" % path.get_file(), sv.last_error)
		sv.delete_save()


# --- 8. the real scene -------------------------------------------------------------------------------------------

func _find_use(node: Node) -> Interactable:
	return node.get_node_or_null("Use") as Interactable


func _test_scene_farming() -> void:
	var fc: FarmingController = scene.farm_ctl
	t.check(fc != null and fc.panel != null, "S3 scene: the farming controller and cooking panel exist")
	var base := scene.spawn.global_position + Vector3(4.0, 0, 0)
	await _place(base + Vector3(-1.0, 0.1, 0.0), base)
	state.bag.take_all()   # a clean bag: the scene tests count exact stacks
	state.locker.add("alien_wood", 4)
	state.locker.add("bio_filament", 4)
	var r: Dictionary = state.s4s.place_utility("farm_plot", base, "surface", state.bag, state.locker)
	t.check(bool(r.ok), "S3 scene: a Farm Plot is built through the utility pipeline", String(r.get("reason", "")))
	var uid := String(state.s4s.placed_utilities[state.s4s.placed_utilities.size() - 1].uid)
	fc.sync_visuals()
	var vis: Node3D = fc.visuals.get(uid)
	t.check(vis != null and is_instance_valid(vis) and vis.global_position.distance_to(base) < 0.3, "S3 scene: the plot has a visual at its position")
	var it := _find_use(vis)
	t.check(it != null and it.kind == FarmingController.KIND_PLOT and it.target_id == uid, "S3 scene: the plot carries an [E] Interactable")
	t.check(fc.prompt_for(it).contains("no seeds"), "S3 scene: with no seed the prompt says so", fc.prompt_for(it))
	state.bag.add("seed_sungrain", 1)
	t.check(fc.prompt_for(it).contains("Plant"), "S3 scene: [E] Plant prompt", fc.prompt_for(it))
	t.check(fc.interact(it) and state.farm.has_crop(uid) and state.bag.count("seed_sungrain") == 0, "S3 scene: [E] plants the seed")
	fc.sync_visuals()
	var crop := vis.get_node("Crop") as Node3D
	t.check(crop.get_child_count() > 0, "S3 scene: stage 1 (sprout) is visible")
	var sprout_kids := crop.get_child_count()
	t.check(fc.prompt_for(it).contains("Water"), "S3 scene: a dry crop asks for water", fc.prompt_for(it))
	t.check(fc.interact(it) and not state.farm.is_watered(uid), "S3 scene: [E] without water changes nothing but says so")
	state.bag.add("water_raw", 1)
	fc.interact(it)
	t.check(state.farm.is_watered(uid) and state.bag.count("water_raw") == 0, "S3 scene: [E] waters the crop")
	state.farm.tick_ms(50000, false)
	fc.sync_visuals()
	t.check(state.farm.stage(uid) == FarmingState.STAGE_GROWING and crop.get_child_count() > sprout_kids, "S3 scene: stage 2 (growing) looks different")
	state.farm.tick_ms(60000, false)
	fc.sync_visuals()
	t.check(state.farm.is_mature(uid) and fc.prompt_for(it).contains("Harvest"), "S3 scene: stage 3 (mature) offers [E] Harvest", fc.prompt_for(it))
	var sun_before := state.bag.count("sungrain") + state.locker.count("sungrain")
	fc.interact(it)
	t.check(not state.farm.has_crop(uid) and state.bag.count("sungrain") + state.locker.count("sungrain") == sun_before + 3, "S3 scene: [E] harvests 3 Sungrain")
	t.check(state.bag.count("seed_sungrain") + state.locker.count("seed_sungrain") >= 1 and fc.prompt_for(it).contains("Plant"), "S3 scene: the seed came back, [E] replants")
	fc.interact(it)
	t.check(state.farm.has_crop(uid), "S3 scene: replanted")
	# save + reload keep the crop and its visual
	state.bag.add("water_raw", 1)
	fc.interact(it)
	state.farm.tick_ms(20000, false)
	var elapsed := int(state.farm.plots[uid].elapsed_ms)
	t.check(scene.save_game(), "S3 scene: saved with a growing crop")
	scene.load_game()
	await t.physics_frames(12)
	state = scene.state
	var reloaded_elapsed := int(state.farm.plots.get(uid, {}).get("elapsed_ms", -1))
	t.check(state.farm.has_crop(uid) and reloaded_elapsed >= elapsed and reloaded_elapsed <= elapsed + 500 and state.farm.is_watered(uid), "S3 scene: the crop survives save + reload", str(state.farm.plots))
	scene.farm_ctl.sync_visuals()
	t.check(scene.farm_ctl.visuals.has(uid), "S3 scene: the plot visual is rebuilt after the reload")
	# dismantle with [U] gives the seed + the full refund
	var wood_before := state.bag.count("alien_wood") + state.locker.count("alien_wood")
	var it2 := _find_use(scene.farm_ctl.visuals[uid])
	t.check(scene.farm_ctl.dismantle_target(it2), "S3 scene: [U] dismantles the plot")
	t.check(not state.farm.has_crop(uid) and state.bag.count("alien_wood") + state.locker.count("alien_wood") == wood_before + 1, "S3 scene: full refund and the crop state is gone")
	t.check(state.bag.count("seed_sungrain") + state.locker.count("seed_sungrain") >= 1, "S3 scene: the growing seed came back")


func _test_scene_cooking_and_water() -> void:
	var fc: FarmingController = scene.farm_ctl
	state = scene.state
	var base := scene.spawn.global_position + Vector3(4.0, 0, 0)
	state.bag.take_all()
	state.locker.add("basalt_core", 2)
	state.locker.add("alien_wood", 2)
	var r: Dictionary = state.s4s.place_utility("field_stove", base, "surface", state.bag, state.locker)
	t.check(bool(r.ok), "S3 scene: a Field Stove is built", String(r.get("reason", "")))
	var uid := String(state.s4s.placed_utilities[state.s4s.placed_utilities.size() - 1].uid)
	fc.sync_visuals()
	var it := _find_use(fc.visuals[uid])
	t.check(it != null and fc.prompt_for(it).contains("Cook"), "S3 scene: the stove prompts [E] Cook")
	# too far to cook
	await _place(base + Vector3(9.0, 0.1, 0.0), base)
	state.locker.add("water_raw", 1)
	t.check(not bool(fc.cook("cook_purified_water").ok), "S3 scene: cooking is refused away from a stove")
	await _place(base + Vector3(-1.2, 0.1, 0.0), base)
	fc.interact(it)
	t.check(fc.panel.is_open() and scene.modal_owners().has(&"cooking_panel"), "S3 scene: [E] opens the cooking window as a blocking modal")
	t.check(fc.panel.buttons.has("CookBtn_cook_purified_water") and fc.panel.buttons.size() >= 9, "S3 scene: the window lists the recipes", str(fc.panel.buttons.keys().size()))
	var res: Dictionary = fc.cook("cook_purified_water")
	t.check(bool(res.ok) and state.bag.count("water_clean") + state.locker.count("water_clean") >= 1 and state.bag.count("water_raw") + state.locker.count("water_raw") == 0,
		"S3 scene: cooking boils Raw Water into Purified Water", String(res.get("text", "")))
	fc.panel.close("test")
	t.check(not fc.panel.is_open() and not scene.modal_owners().has(&"cooking_panel"), "S3 scene: the window closes and releases the modal")
	# galley inside the ship
	fc._update_fixed()
	t.check(fc.galley_it != null and fc.galley_it.enabled and fc.prompt_for(fc.galley_it).contains("galley"), "S3 scene: the ship galley is a cooking place")
	await _place(fc.galley_node.global_position + Vector3(0.0, 0.05, -0.8), fc.galley_node.global_position)
	state.locker.add("water_raw", 1)
	t.check(bool(fc.cook("cook_purified_water").ok), "S3 scene: cooking works at the galley")
	# shore water at the landing pond
	await _place(Vector3(10.3, 0.1, -1.0), Vector3(12, 0, -1))
	fc._update_fixed()
	t.check(fc.water_node.enabled and fc.prompt_for(fc.water_node).contains("Raw Water"), "S3 scene: [E] Raw Water appears at the pond shore")
	state.bag.take_all()
	var raw_before := state.bag.count("water_raw") + state.locker.count("water_raw")
	state.surv3.gather_cd_ms = 0
	fc.interact(fc.water_node)
	t.check(state.bag.count("water_raw") + state.locker.count("water_raw") == raw_before + 1, "S3 scene: [E] at the shore collects Raw Water")
	await _place(scene.spawn.global_position, scene.spawn.global_position + Vector3(0, 0, -3))
	fc._update_fixed()
	t.check(not fc.water_node.enabled, "S3 scene: away from water the prompt is gone")
	# meal buffs reach the player node
	state.surv3.buffs["hardened"] = 5000
	state.surv3.buffs["swift"] = 5000
	await t.physics_frames(3)
	t.check(scene.player.damage_reduction >= 0.19 and scene.player.speed_scale > 1.05, "S3 scene: Hardened / Swift reach the explorer's damage reduction and speed",
		"%s %s" % [scene.player.damage_reduction, scene.player.speed_scale])
	state.surv3.buffs.clear()
	await t.physics_frames(3)
	t.check(is_equal_approx(scene.player.speed_scale, 1.0), "S3 scene: buffs end cleanly")


func _test_scene_frontier_fauna() -> void:
	var fs := state.frontier
	fs.ensure_seed()
	var sd := SurvivalS3Data.load_default()
	var target := Vector2i(-99, -99)
	var spec_pick: Dictionary = {}
	for cx in range(2, 12):
		for cz in range(2, 12):
			var spec := fs.generate_chunk_spec(cx, cz)
			if not FaunaS3.plan_chunk(spec, fs.world_seed, sd).is_empty() and not bool(spec.get("is_partial", false)):
				target = Vector2i(cx, cz)
				spec_pick = spec
				break
		if target.x != -99:
			break
	t.check(target.x != -99, "S3 frontier: found a chunk that hosts fauna")
	if target.x == -99:
		return
	var rect: Rect2 = spec_pick.rect
	await _place(Vector3(rect.get_center().x, 0.45, rect.get_center().y), Vector3.ZERO)
	await t.physics_frames(40)
	var fc: FaunaControllerS3 = scene.frontier_ctl.fauna_s3
	fc.rebalance(target)
	await t.physics_frames(4)
	var bodies := fc.bodies()
	t.check(bodies.size() >= 1 and bodies.size() <= int(sd.fauna_tune("max_total", 8)), "S3 frontier: fauna spawn in the loaded chunk under the cap", str(bodies.size()))
	var grounded := true
	var textured := true
	var in_chunk := true
	for b: FaunaBodyS3 in bodies:
		grounded = grounded and absf(b.global_position.y) < 0.12
		textured = textured and (b.get_node("Sprite") as Sprite3D).texture != null
		in_chunk = in_chunk and b.get_parent() is Node3D and (b.get_parent().get_parent() == scene.frontier_ctl.chunks_root)
	t.check(grounded and textured, "S3 frontier: spawned fauna stand on the floor and have their texture", str(fc.debug()))
	t.check(in_chunk, "S3 frontier: fauna are children of their chunk (they unload with it, no world-wrap shift needed)")
	var n0 := bodies.size()
	fc.rebalance(target)
	await t.physics_frames(2)
	t.check(fc.bodies().size() == n0, "S3 frontier: rebalancing again never duplicates animals")
	# a kill stays dead across a rebalance and a reload
	var victim: FaunaBodyS3 = bodies[0]
	var vid := victim.spawn_id
	var guard := 0
	while victim.hp > 0 and guard < 30:
		victim.apply_shot(1)
		guard += 1
	fc.rebalance(target)
	await t.physics_frames(2)
	var alive_ids: Array = []
	for b: FaunaBodyS3 in fc.bodies():
		if b.hp > 0:
			alive_ids.append(b.spawn_id)
	t.check(not alive_ids.has(vid) and state.res4j.is_creature_defeated("loot_fs3_" + vid), "S3 frontier: a killed animal is recorded and does not respawn on rebalance")
	t.check(scene.frontier_ctl.fauna_s3.debug().has("alive") and scene.debug_state().has("fauna_s3"), "S3 frontier: debug view exposes the fauna")
