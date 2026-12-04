extends RefCounted
## Phase 4L-II rules without scenes: branching evolution (Moss Shellback tree),
## traits and caps, generations, habitat modules (feeding station, rest pad,
## creature habitat, breeding habitat, advanced incubator, medical station),
## creature labor (Miner -> Field Storage -> Transporter -> Alloy Furnace ->
## Field Storage) with its statuses, saddles/mount checks, the medkit, and
## the strict optional SaveV3 "companions_4l2" block.

var t


func run(runner) -> void:
	t = runner
	_data()
	_branching()
	_traits_and_generation()
	_habitat_modules()
	_labor_loop()
	_labor_statuses()
	_feeding_and_rest()
	_medical()
	_mounts()
	_save_block()


func _st() -> GameState1B:
	return GameState1B.new()


func _snap(s: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))


func _build(s: GameState1B, mid: String, pos: Vector3, layer := "surface") -> String:
	var sid := "op_%d" % s.outpost.next_id
	s.outpost.next_id += 1
	s.outpost.structures[sid] = s.outpost._make_structure(sid, mid, pos, 0.0, layer)
	s.compx.apply_module_effects()
	return sid


func _make(s: GameState1B, sid: String, level := 1, bond := 10) -> String:
	var uid := s.comp.create_instance(sid, "captured")
	var c := s.comp.find(uid)
	c.level = level
	c.bond = bond
	c.health = s.comp.max_health(c)
	return uid


## Advance the whole game state in 1 s steps (outpost, roster and jobs).
func _run(s: GameState1B, seconds: int) -> void:
	for i in seconds:
		s.tick(1.0)


func _data() -> void:
	var db := ContentDB.load_default()
	var reg := CreatureRegistry.load_default()
	t.check(reg.validate(db).is_empty(), "4L-II registry valid", ", ".join(reg.validate(db)))
	t.check(db.is_valid(), "content valid with 4L-II items", ", ".join(db.errors))
	var with_tree := 0
	for sid in reg.species_ids():
		var tree = reg.species(sid).get("evolution_tree")
		if tree is Dictionary:
			with_tree += 1
			for b in CompanionState.BRANCHES:
				t.check((tree.get(b, []) as Array).size() == 2, "%s has two %s tiers" % [sid, b])
	t.check(with_tree >= 6, "at least 6 species with a branching tree (%d)" % with_tree)
	for iid in ["creature_feed_pellet", "creature_medkit", "riding_saddle", "aquatic_saddle", "spore_filter_collar",
			"oxygen_support_module", "cave_navigation_light"]:
		t.check(db.has_item(iid) and not db.recipe("craft_" + iid).is_empty(), "item and recipe %s" % iid)
	var op := OutpostState.new(db)
	for mid in OutpostState.HABITAT_ORDER:
		t.check(op.has_module(mid) and not op.module_cost(mid).is_empty(), "habitat module %s defined with a cost" % mid)
	t.check(OutpostState.build_order(false).has("creature_habitat") and OutpostState.build_order(true).has("creature_habitat"),
		"habitats are in the surface and underground Build Mode lists")
	t.check(not OutpostState.UG_MODULE_ORDER.has("creature_habitat"), "habitats are not underground-only modules")
	t.check((reg.data.get("base_jobs", {}) as Dictionary).size() >= 9, "9 base jobs")


func _branching() -> void:
	var s := _st()
	var c := s.comp
	var uid := _make(s, "moss_shellback", 8, 40)
	var me := c.find(uid)
	var base_atk := c.attack(me)
	var base_work := c.work_efficiency(me)
	var ev := c.evolution_status(uid)
	t.check(bool(ev.branching) and bool(ev.choose) and (ev.options as Array).size() == 3, "Moss Shellback offers 3 branches")
	var names := PackedStringArray()
	for o in ev.options:
		names.append(String(o.to_name))
	t.check(names.has("Armored Shellback") and names.has("Terra Shellback") and names.has("Aquatic Shellback"), "branch forms", ", ".join(names))
	t.check(c.evolve(uid, s.bag, true) != "", "no branch picked -> refused")
	t.check(c.evolve(uid, s.bag, false, "worker") != "", "away from the station -> refused")
	var err := c.evolve(uid, s.bag, true, "worker")
	t.check(err.begins_with("Need") and int(me.evolution_stage) == 0 and String(me.evolution_branch) == "", "missing materials: nothing changes", err)
	s.bag.slots = 12
	s.bag.add("basalt_core", 3)
	s.bag.add("shed_shell", 3)
	me.level = 7
	err = c.evolve(uid, s.bag, true, "worker")
	t.check(err != "" and s.bag.count("basalt_core") == 3, "level too low: refused, materials kept", err)
	me.level = 8
	t.check(c.evolve(uid, s.bag, true, "worker") == "", "Terra Shellback evolves")
	me = c.find(uid)
	t.check(String(me.unique_creature_id) == uid and String(me.evolution_branch) == "worker" and int(me.evolution_stage) == 1, "same instance, worker tier 1")
	t.check(s.bag.count("basalt_core") == 0 and s.bag.count("shed_shell") == 3, "only the chosen branch cost is taken")
	t.check(c.form_name(me) == "Terra Shellback", "form name Terra Shellback")
	t.check(c.jobs_of(me).has("miner") and c.jobs_of(me).has("transporter"), "Terra can mine and transport")
	t.check(String(c.mount_of(me).get("type", "")) == "ground", "Terra is a ground mount")
	t.check(c.work_efficiency(me) > base_work, "worker branch raises work (%.2f -> %.2f)" % [base_work, c.work_efficiency(me)])
	t.check(c.evolve(uid, s.bag, true, "combat") != "", "branch is locked once chosen")
	# Tier 2 needs a Creature Habitat.
	me.level = 16
	me.bond = 60
	s.bag.add("refined_alloy", 2)
	s.bag.add("dense_mineral_core", 1)
	var ev2 := c.evolution_status(uid)
	t.check(not bool(ev2.ready) and ", ".join(PackedStringArray(ev2.options[0].reasons)).contains("Creature Habitat"), "Titan needs a Creature Habitat")
	t.check(c.evolve(uid, s.bag, true) != "" and s.bag.count("refined_alloy") == 2, "refused without habitat, cost kept")
	_build(s, "creature_habitat", Vector3(0, 0, 4))
	t.check(c.evolve(uid, s.bag, true) == "", "Titan Excavator evolves with the habitat built")
	t.check(c.form_name(me) == "Titan Excavator" and c.jobs_of(me).has("processor_assistant"), "Titan Excavator adds Processor Assistant")
	t.check(bool(c.evolution_status(uid).get("final", false)), "Titan is a final form")
	t.check((me.history as Array).size() >= 3, "history records capture and both evolutions")
	# Combat branch keeps no mount, gains its own perks; stats differ by branch.
	var a := _make(s, "moss_shellback", 8, 40)
	s.bag.add("shed_shell", 0)
	t.check(c.evolve(a, s.bag, true, "combat") == "", "Armored Shellback evolves")
	var ar := c.find(a)
	t.check(c.mount_of(ar).is_empty() and c.perks_of(ar).has("taunt"), "Armored: no mount, taunt perk")
	t.check(c.defense(ar) > c.defense(c.find(uid)) or c.attack(ar) > base_atk, "combat branch raises defense/attack")
	# Persist through a save.
	var d := _snap(s)
	var s2 := _st()
	var le := s2.load_dict(d)
	t.check(le.is_empty(), "branching save loads", ", ".join(le))
	t.check(s2.comp.form_name(s2.comp.find(uid)) == "Titan Excavator" and s2.comp.form_name(s2.comp.find(a)) == "Armored Shellback", "forms survive save/reload")


func _traits_and_generation() -> void:
	var s := _st()
	var c := s.comp
	var uid := _make(s, "hollow_grazer")
	var me := c.find(uid)
	me.traits = ["industrious", "efficient", "strong_worker"] if c.reg.trait_ids().has("strong_worker") else ["industrious", "efficient"]
	t.check(absf(c._trait_sum(me, "work")) <= float(c.reg.tune("max_trait_bonus", 0.35)) + 0.0001, "trait sum capped")
	me.traits = ["adaptable"]
	t.check(c._trait_sum(me, "hunger_rate") < 0.0, "adaptable lowers hunger rate")
	# Nature trait is reload-stable (from the id, not the RNG).
	var rng_before := c.rng_state
	var w := c.create_instance("moss_shellback", "captured")
	t.check(c.rng_state == rng_before, "nature trait does not consume the seeded RNG")
	# Generations.
	var p1 := _make(s, "moss_shellback")
	var p2 := _make(s, "moss_shellback")
	var kid := c.create_instance("moss_shellback", "hatched", [], [p1, p2])
	t.check(int(c.find(kid).generation) == 1 and (c.find(kid).parentage as Array) == [p1, p2], "first bred generation = 1 with parent ids")
	var kid2 := c.create_instance("moss_shellback", "hatched", [], [kid, p1])
	t.check(int(c.find(kid2).generation) == 2, "generation = max(parent) + 1")
	t.check(int(c.find(w).generation) == 0, "wild-born generation 0")


func _habitat_modules() -> void:
	var s := _st()
	var c := s.comp
	var cx := s.compx
	c.roster_modules = 3
	t.check(c.incubator.slots.size() == 2 and not c.has_module("aquatic"), "2 incubator slots, no aquatic module by default")
	var adv := _build(s, "advanced_incubator", Vector3(2, 0, 4))
	t.check(c.incubator.slots.size() == 4 and c.has_module("aquatic") and c.has_module("thermal"), "Advanced Incubator: 4 slots + aquatic/thermal")
	c.incubator.slots[3] = c._new_egg("glowfin", "test")
	s.outpost.structures.erase(adv)
	cx.apply_module_effects()
	t.check(c.incubator.slots.size() == 4 and c.incubator.slots[3] != null, "removing it never throws an egg away")
	c.incubator.slots[3] = null
	cx.apply_module_effects()
	t.check(c.incubator.slots.size() == 2, "empty extra slots go away with the module")
	# Breeding habitat (outpost module) replaces the kit.
	var a := _make(s, "moss_shellback", 6)
	var b := _make(s, "moss_shellback", 6)
	s.bag.slots = 10
	s.bag.add("lumina_sap", 10)
	var chk := c.breeding_check(a, b, s.bag, true)
	t.check(not bool(chk.ok) and ", ".join(PackedStringArray(chk.reasons)).contains("Breeding Habitat"), "no breeding without a habitat")
	_build(s, "breeding_habitat", Vector3(-2, 0, 4))
	chk = c.breeding_check(a, b, s.bag, true)
	t.check(bool(chk.ok), "Breeding Habitat module enables breeding", ", ".join(PackedStringArray(chk.reasons)))
	t.check(c.start_breeding(a, b, s.bag, true) == "", "breeding starts")
	var egg_species := String(c.breeding.species_id)
	_run(s, int(c.reg.tune("breeding_s", 120)) + 1)
	t.check(c.eggs.size() == 1 and String(c.eggs[0].species_id) == egg_species, "egg laid with the species fixed at the start")
	var egg: Dictionary = c.eggs[0]
	t.check((egg.parentage as Array) == [a, b] and egg.has("variant"), "egg keeps parents and a fixed variant")
	# Habitat assignment and capacity.
	var hab := _build(s, "creature_habitat", Vector3(0, 0, 8))
	var ids: Array = []
	for i in 5:
		ids.append(_make(s, "hollow_grazer"))
	for i in 4:
		t.check(cx.assign_habitat(ids[i], hab) == "", "assign %d to habitat" % i)
	t.check(cx.assign_habitat(ids[4], hab).begins_with("Habitat full"), "5th creature refused (capacity 4)")
	t.check(String(c.find(ids[0]).assigned_habitat) == hab, "creature remembers its habitat")
	t.check(cx.habitat_kind(hab) == "forest", "surface habitat is forest")
	var cond := _build(s, "water_condenser", Vector3(4, 0, 8))
	t.check(cx.habitat_kind(hab) == "forest+aquatic", "a condenser nearby makes it aquatic too")
	s.outpost.structures.erase(cond)
	s.outpost.structures.erase(hab)
	cx.sync_structures()
	t.check(String(c.find(ids[0]).assigned_habitat) == "ship" and not cx.habitats.has(hab), "dismantled habitat sends creatures back to the ship")


func _labor_setup(s: GameState1B) -> Dictionary:
	s.bag.slots = 12
	var hab := _build(s, "creature_habitat", Vector3(0, 0, 4))
	var box := _build(s, "field_storage", Vector3(3, 0, 4))
	var furnace := _build(s, "alloy_furnace", Vector3(-3, 0, 4))
	var pwr := _build(s, "power_unit", Vector3(-3, 0, 6.5))
	s.outpost.structures[pwr].power_ms = 900000
	var feeder := _build(s, "feeding_station", Vector3(0, 0, 7))
	return {"hab": hab, "box": box, "furnace": furnace, "pwr": pwr, "feeder": feeder}


func _evolved(s: GameState1B, branch: String) -> String:
	var uid := _make(s, "moss_shellback", 8, 40)
	var me := s.comp.find(uid)
	me.evolution_branch = branch
	me.evolution_stage = 1
	return uid


func _labor_loop() -> void:
	var s := _st()
	var c := s.comp
	var cx := s.compx
	var L := _labor_setup(s)
	var miner := _evolved(s, "worker")     # Terra Shellback
	var hauler := _make(s, "moss_shellback")
	t.check(cx.assign_job(miner, "miner").contains("Habitat"), "a job needs a habitat first")
	t.check(cx.assign_habitat(miner, L.hab) == "" and cx.assign_habitat(hauler, L.hab) == "", "both housed")
	t.check(cx.assign_job(hauler, "miner") != "", "base Moss Shellback cannot mine")
	c.set_active(hauler, false)
	t.check(cx.assign_job(hauler, "transporter").contains("Recall"), "an active companion cannot work")
	c.recall(hauler)
	t.check(cx.assign_job(miner, "miner") == "" and cx.assign_job(hauler, "transporter") == "", "Miner + Transporter assigned")
	t.check(String(c.find(miner).active_status) == CompanionState.STATUS_WORKER and String(c.find(miner).job) == "miner", "miner is a BASE WORKER")
	var box: Inventory = s.outpost.structures[L.box].storage
	var food: Inventory = cx._rec(L.feeder).food
	food.add("lumina_sap", 20)
	var ore_seen := 0
	var basalt_seen := 0
	var fed := false
	var alloy := 0
	for i in 900:
		s.tick(1.0)
		ore_seen = maxi(ore_seen, box.count("ore_cyan"))
		basalt_seen = maxi(basalt_seen, box.count("basalt_core"))
		fed = fed or int(s.outpost.structures[L.furnace].input_batches) > 0
		alloy = box.count("refined_alloy")
		if alloy >= 1:
			break
	t.check(ore_seen >= 1 and basalt_seen >= 1 or fed, "miner fills Field Storage with ore and basalt")
	t.check(fed, "transporter loads the Alloy Furnace from storage")
	t.check(alloy >= 1, "transporter brings Refined Alloy back to Field Storage (%d)" % alloy)
	t.check(int(c.find(miner).experience) > 0 or int(c.find(miner).level) > 8, "work cycles give XP")
	t.check(int(c.find(miner).hunger) > 0, "feeding station keeps the miner fed")
	# Recall ends the job; goods never vanish.
	var before := box.total()
	c.recall(miner)
	s.tick(1.0)
	t.check(not cx.jobs.has(miner) and String(c.find(miner).job) == "", "recall ends the job")
	t.check(box.total() >= before, "nothing removed from storage by the recall")


func _labor_statuses() -> void:
	# Storage full: the yield stays carried, never lost.
	var s := _st()
	var cx := s.compx
	var L := _labor_setup(s)
	var box: Inventory = s.outpost.structures[L.box].storage
	for iid in ["ore_violet", "battery", "fruit_forest", "alien_wood", "water_clean", "fiber_weave"]:
		box.add(iid, s.db.max_stack(iid))
	var miner := _evolved(s, "worker")
	cx.assign_habitat(miner, L.hab)
	cx.assign_job(miner, "miner")
	_run(s, 45)
	t.check(cx.job_state(miner) == "Storage Full", "full storage -> Storage Full (%s)" % cx.job_state(miner))
	# Different layer: no target.
	var s2 := _st()
	var hab2 := _build(s2, "creature_habitat", Vector3(0, 0, 4), "underground_l1")
	_build(s2, "field_storage", Vector3(3, 0, 4))
	var m2 := _evolved(s2, "worker")
	s2.compx.assign_habitat(m2, hab2)
	s2.compx.assign_job(m2, "miner")
	t.check(s2.compx.job_state(m2) == "No Accessible Target", "storage on another layer is out of reach")
	# Waiting for materials: transporter with an empty storage.
	var s3 := _st()
	var L3 := _labor_setup(s3)
	var h3 := _make(s3, "moss_shellback")
	s3.compx.assign_habitat(h3, L3.hab)
	s3.compx.assign_job(h3, "transporter")
	_run(s3, 25)
	t.check(s3.compx.job_state(h3) == "Waiting for Materials", "transporter waits for materials (%s)" % s3.compx.job_state(h3))
	# Hungry with no food.
	var s4 := _st()
	var L4 := _labor_setup(s4)
	var m4 := _evolved(s4, "worker")
	s4.compx.assign_habitat(m4, L4.hab)
	s4.compx.assign_job(m4, "miner")
	s4.comp.find(m4).hunger = 0
	_run(s4, 2)
	t.check(s4.compx.job_state(m4) == "Hungry", "no food -> Hungry")
	# Power offline: processor assistant on an unpowered furnace.
	var s5 := _st()
	var L5 := _labor_setup(s5)
	s5.outpost.structures[L5.pwr].power_ms = 0
	s5.outpost.structures[L5.furnace].input_batches = 1
	var tit := _evolved(s5, "worker")
	s5.comp.find(tit).evolution_stage = 2
	s5.compx.assign_habitat(tit, L5.hab)
	t.check(s5.compx.assign_job(tit, "processor_assistant") == "", "Titan takes Processor Assistant")
	_run(s5, 2)
	t.check(s5.compx.job_state(tit) == "Power Offline", "unpowered machine -> Power Offline (%s)" % s5.compx.job_state(tit))
	# Resting when out of stamina.
	var s6 := _st()
	var L6 := _labor_setup(s6)
	var m6 := _evolved(s6, "worker")
	s6.compx.assign_habitat(m6, L6.hab)
	s6.compx.assign_job(m6, "miner")
	s6.comp.find(m6).stamina = 0
	s6.compx.jobs[m6].progress_ms = 39000
	s6.compx.tick_ms(1000)
	t.check(s6.compx.job_state(m6) == "Resting", "no stamina -> Resting")


func _feeding_and_rest() -> void:
	var s := _st()
	var cx := s.compx
	var feeder := _build(s, "feeding_station", Vector3(0, 0, 4))
	s.bag.slots = 8
	s.bag.add("lumina_sap", 6)
	s.bag.add("ore_violet", 3)
	var r := cx.stock_food(feeder, s.bag)
	t.check(bool(r.ok) and int(r.moved) == 6 and s.bag.count("ore_violet") == 3, "only food goes into the Feeding Station")
	var hab := _build(s, "creature_habitat", Vector3(3, 0, 4))
	_build(s, "companion_rest_pad", Vector3(3, 0, 7))
	var uid := _make(s, "moss_shellback")
	cx.assign_habitat(uid, hab)
	var me := s.comp.find(uid)
	me.hunger = 10
	me.stamina = 0
	var bond := int(me.bond)
	_run(s, 61)
	t.check(int(me.hunger) > 10, "resting creature eats from the feeder (%d)" % int(me.hunger))
	t.check(int(me.bond) > bond, "comfortable habitat raises bond")
	t.check(int(me.stamina) >= s.comp.stamina_max(me) - 1, "rest pad speeds stamina recovery")


func _medical() -> void:
	var s := _st()
	var c := s.comp
	var cx := s.compx
	var uid := _make(s, "moss_shellback")
	var me := c.find(uid)
	c.set_active(uid, false)
	c.damage(uid, 9999)
	t.check(String(me.active_status) == CompanionState.STATUS_DOWNED, "downed")
	t.check(cx.use_medkit(uid, s.bag) != "", "no medkit in bag -> refused")
	s.bag.slots = 6
	s.bag.add("creature_medkit", 1)
	t.check(cx.use_medkit(uid, s.bag) == "" and s.bag.count("creature_medkit") == 0, "medkit revives")
	t.check(int(me.health) >= int(s.comp.max_health(me) * 0.7), "medkit revives to ~75 %% HP")
	c.set_active(uid, false)
	c.damage(uid, 9999)
	_build(s, "creature_medical_station", Vector3(0, 0, 4))
	t.check(not bool(cx.treat_all(s.bag).ok), "treatment needs Lumina sap")
	s.bag.add("lumina_sap", 1)
	var tr := cx.treat_all(s.bag)
	t.check(bool(tr.ok) and int(tr.revived) == 1 and int(me.health) == c.max_health(me), "medical station revives and heals")
	# Hardcore death is permanent; nothing revives it.
	c.set_active(uid, false)
	c.damage(uid, 9999)
	c.tick_ms(int(c.reg.tune("downed_recover_s", 45)) * 1000 + 10, {"hardcore": true})
	t.check(bool(me.permanent_death_status), "Hardcore: downed too long -> deceased")
	s.bag.add("creature_medkit", 1)
	s.bag.add("lumina_sap", 1)
	t.check(cx.use_medkit(uid, s.bag) != "" and int(cx.treat_all(s.bag).revived) == 0, "the deceased cannot be revived")


func _mounts() -> void:
	var s := _st()
	var c := s.comp
	var cx := s.compx
	s.bag.slots = 8
	var base := _make(s, "moss_shellback")
	t.check(not bool(cx.mount_check(base).ok), "base form cannot be ridden")
	var terra := _evolved(s, "worker")
	t.check(String(cx.mount_check(terra).reason).contains("Riding Saddle"), "needs a saddle")
	s.bag.add("aquatic_saddle", 1)
	t.check(cx.equip_saddle(terra, "aquatic_saddle", s.bag) != "", "wrong saddle refused")
	s.bag.add("riding_saddle", 1)
	t.check(cx.equip_saddle(terra, "riding_saddle", s.bag) == "" and s.bag.count("riding_saddle") == 0, "riding saddle fitted")
	var mc := cx.mount_check(terra, {"region": "surface"})
	t.check(bool(mc.ok) and String(mc.type) == "ground" and float(mc.speed) > 4.0, "Terra Shellback rideable on the surface")
	t.check(not bool(cx.mount_check(terra, {"underwater": true}).ok), "ground mount cannot dive")
	c.find(terra).stamina = 0
	t.check(not bool(cx.mount_check(terra).ok), "too tired to ride")
	var aqua := _evolved(s, "exploration")
	t.check(cx.equip_saddle(aqua, "aquatic_saddle", s.bag) == "", "aquatic saddle fits Aquatic Shellback")
	t.check(not bool(cx.mount_check(aqua, {"underwater": true}).ok), "Aquatic Shellback swims but cannot dive")
	c.find(aqua).evolution_stage = 2
	t.check(bool(cx.mount_check(aqua, {"underwater": true}).ok), "Tideback can dive")
	t.check(cx.unequip_saddle(aqua, s.bag) == "" and s.bag.count("aquatic_saddle") == 1, "saddle back to the bag")


func _save_block() -> void:
	var s := _st()
	var L := _labor_setup(s)
	var miner := _evolved(s, "worker")
	s.compx.assign_habitat(miner, L.hab)
	s.compx.assign_job(miner, "miner")
	s.compx._rec(L.feeder).food.add("lumina_sap", 5)
	_run(s, 50)
	var d := _snap(s)
	t.check(d.has("companions_4l2"), "SaveV3 writes companions_4l2")
	var s2 := _st()
	var errs := s2.load_dict(d)
	t.check(errs.is_empty(), "4L-II save loads", ", ".join(errs))
	t.check(s2.compx.jobs.has(miner) and String(s2.compx.jobs[miner].job) == "miner", "job restored")
	t.check(s2.compx._rec(L.feeder).food.count("lumina_sap") == s.compx._rec(L.feeder).food.count("lumina_sap"), "feeder food restored")
	t.check(String(s2.comp.find(miner).assigned_habitat) == L.hab, "habitat assignment restored")
	t.check(s2.comp.form_name(s2.comp.find(miner)) == "Terra Shellback", "branch form restored")
	# A 4L save (no 4L-II block, no optional fields) still loads.
	var old := d.duplicate(true)
	old.erase("companions_4l2")
	for c in old.companions_4l.roster:
		for k in CompanionState.OPT_INSTANCE_DEFAULTS:
			c.erase(k)
		c.assigned_habitat = "ship"
		if String(c.active_status) == "worker":
			c.active_status = "resting"
	var s3 := _st()
	errs = s3.load_dict(old)
	t.check(errs.is_empty(), "4L save without the 4L-II block loads", ", ".join(errs))
	t.check(s3.compx.jobs.is_empty() and String(s3.comp.find(miner).evolution_branch) == "", "old save: no jobs, no branch")
	# Strict: a bad block is rejected as a whole.
	for bad in [{"version": 1, "habitats": {}, "jobs": {miner: {"job": "miner"}}, "research_points": 0},
			{"version": 1, "habitats": {"op_999": {"food": [], "assigned": []}}, "jobs": {}, "research_points": 0},
			{"version": 1, "habitats": {}, "jobs": {}, "research_points": 0.5},
			{"version": 1, "habitats": {}, "jobs": {}, "research_points": 0, "extra": 1}]:
		var dd := d.duplicate(true)
		dd.companions_4l2 = bad
		var s4 := _st()
		var e4 := s4.load_dict(dd)
		t.check(not e4.is_empty(), "bad companions_4l2 rejected: %s" % JSON.stringify(bad).left(60))
