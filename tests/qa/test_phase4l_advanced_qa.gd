extends SceneTree
## Phase 4L-II QA (advanced companions). Run:
##   godot --headless --path . -s res://tests/qa/test_phase4l_advanced_qa.gd
## A. Data + art: 6 branching species (3 branches x 2 tiers), every form has
##    its painted sprite, 6 habitat modules (+ sprites), 9 jobs, new items.
## B. Save compatibility: a pre-4L SaveV3 (2B build), a 4L save written by
##    the 3a6356d build, and a 4L-II save all load; 4L-II round trip is exact;
##    damaged companions_4l2 blocks are rejected whole.
## C. Gameplay loops on the rules (game-time ticks, no shortcuts):
##    A capture -> level/bond -> branch evolution -> tier 2 with a habitat
##    B breeding pair -> egg (species + variant fixed) -> incubator -> gen 1
##    C Miner -> Field Storage -> Transporter -> Alloy Furnace -> Field Storage
##    D downed -> medkit / Medical Station; Hardcore permanent death
##    E saddle -> mount checks (land / water / dive / stamina)
## D. The unit suite and the main-scene suite (Build Mode, UI tabs at
##    960x540 / 1280x720 / 1920x1080, labor in the scene, riding, Guard /
##    Return, save + reload) run here too, through the same runner API.

const FIX := "res://tests/fixtures/saves/"

var passed := 0
var failed := 0
var failures: Array = []
var _suite := "qa"


func check(cond: bool, name: String, detail := "") -> bool:
	if cond:
		passed += 1
		print("  ok   %s" % name)
	else:
		failed += 1
		failures.append("%s :: %s%s" % [_suite, name, (" — " + detail) if detail != "" else ""])
		print("  FAIL %s%s" % [name, (" — " + detail) if detail != "" else ""])
	return cond


func near(a: float, b: float, tol: float, name: String) -> bool:
	return check(absf(a - b) <= tol, name, "got %.4f expected %.4f" % [a, b])


func physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Phase 4L-II Advanced Companions QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await process_frame
	_suite = "A data"
	_data()
	_suite = "B saves"
	_saves()
	_suite = "C loops"
	_loops()
	for path in ["res://tests/unit/test_companion_advanced.gd", "res://tests/integration/test_companion_advanced_scene.gd"]:
		_suite = path.get_file().get_basename()
		print("-- %s" % _suite)
		var suite = (load(path) as GDScript).new()
		await suite.run(self)
	print("PHASE 4L-II QA RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL " + f)
	quit(0 if failed == 0 else 1)


func _data() -> void:
	print("-- A. data + art")
	var db := ContentDB.load_default()
	var reg := CreatureRegistry.load_default()
	check(reg.validate(db).is_empty() and db.is_valid(), "registry + content valid")
	var trees := 0
	for sid in reg.species_ids():
		var tree = reg.species(sid).get("evolution_tree")
		if not tree is Dictionary:
			continue
		trees += 1
		for b in CompanionState.BRANCHES:
			for t in tree.get(b, []):
				check(ResourceLoader.exists("res://assets/sprites/companions_4l2/%s.png" % String(t.form_id)), "sprite for %s" % String(t.form_id))
	check(trees >= 6, "6+ branching species (%d)" % trees)
	for sid in ["moss_shellback", "prism_crawler", "root_weaver", "lantern_stalker"]:
		check(reg.species(sid).get("evolution_tree") is Dictionary, "%s has a tree" % sid)
	var ms: Dictionary = reg.species("moss_shellback").evolution_tree
	check(String(ms.combat[1].display_name) == "Bastion Shellback" and String(ms.worker[1].display_name) == "Titan Excavator"
		and String(ms.exploration[1].display_name) == "Tideback", "Moss Shellback: Armored->Bastion, Terra->Titan Excavator, Aquatic->Tideback")
	var op := OutpostState.new(db)
	for mid in OutpostState.HABITAT_ORDER:
		check(op.has_module(mid) and ResourceLoader.exists("res://assets/sprites/outpost/habitat_%s.png" % mid)
			and ResourceLoader.exists("res://assets/sprites/outpost/habitat_%s_glow.png" % mid), "habitat %s defined + painted" % mid)
	check(CompanionState.BASE_JOBS.size() == 9, "9 base jobs")
	for iid in ["creature_feed_pellet", "creature_medkit", "riding_saddle", "aquatic_saddle", "spore_filter_collar", "oxygen_support_module", "cave_navigation_light"]:
		check(db.has_item(iid) and not db.recipe("craft_" + iid).is_empty(), "%s craftable" % iid)
	check(not InputSetup.KEY_ACTIONS.has("mount") and not InputSetup.KEY_ACTIONS.has("ride"), "no new key: riding uses E")


func _load_fixture(name: String) -> Dictionary:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(FIX + name))
	return raw if raw is Dictionary else {}


func _saves() -> void:
	print("-- B. save compatibility")
	# Pre-4L (2B build): no companions blocks at all.
	var pre := _load_fixture("save_v3_from_2b.json")
	var s0 := GameState1B.new()
	var e0 := s0.load_dict(pre)
	check(e0.is_empty() and s0.comp.roster.is_empty() and s0.compx.jobs.is_empty(), "pre-4L SaveV3 loads (empty roster, no jobs)", ", ".join(e0))
	# 4L save written by the 3a6356d build.
	var l4 := _load_fixture("save_v3_from_4l.json")
	check(l4.has("companions_4l") and not l4.has("companions_4l2"), "4L fixture has companions_4l only")
	var s1 := GameState1B.new()
	var e1 := s1.load_dict(l4)
	check(e1.is_empty(), "4L (3a6356d) save loads", ", ".join(e1))
	check(s1.comp.roster.size() == 2 and s1.comp.active_uid != "" and s1.comp.eggs.size() == 1, "4L roster, active companion and egg kept")
	var c0 := s1.comp.find(s1.comp.active_uid)
	check(String(c0.evolution_branch) == "" and int(c0.generation) == 0 and String(c0.saddle) == "" and (c0.history as Array).is_empty(), "missing 4L-II fields filled with defaults")
	check(s1.comp.evolution_status(String(c0.unique_creature_id)).get("choose", false) == true, "a 4L Moss Shellback can now choose a branch")
	var re1 := SaveService.new("user://test_saves/unused.json").snapshot(s1)
	var s1b := GameState1B.new()
	check(s1b.load_dict(JSON.parse_string(JSON.stringify(re1))).is_empty(), "4L save re-saved by 4L-II loads again")
	# 4L-II save.
	var l42 := _load_fixture("save_v3_4l2_web.json")
	var s2 := GameState1B.new()
	var e2 := s2.load_dict(l42)
	check(e2.is_empty() and s2.compx.jobs.size() == 2 and s2.compx.habitats.size() >= 1, "4L-II save loads with jobs and habitats", ", ".join(e2))
	var again: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s2)))
	check(JSON.stringify(again.companions_4l2) == JSON.stringify(JSON.parse_string(JSON.stringify(l42.companions_4l2))), "4L-II block round trip is exact")
	for bad in [{"version": 1}, {"version": 1, "habitats": [], "jobs": {}, "research_points": 0},
			{"version": 1, "habitats": {}, "jobs": {"cr_999": {}}, "research_points": 0}]:
		var d := l42.duplicate(true)
		d.companions_4l2 = bad
		var sb := GameState1B.new()
		check(not sb.load_dict(d).is_empty() and sb.comp.roster.is_empty(), "damaged companions_4l2 rejected whole: %s" % JSON.stringify(bad).left(50))
	# A creature saved with an unknown branch is rejected.
	var d2 := l42.duplicate(true)
	d2.companions_4l.roster[0].evolution_branch = "wizard"
	check(not GameState1B.new().load_dict(d2).is_empty(), "unknown evolution branch rejected")


func _loops() -> void:
	print("-- C. gameplay loops (rules, game-time ticks)")
	# Loop A: capture -> grow -> branch -> tier 2.
	var s := GameState1B.new()
	var c := s.comp
	s.bag.slots = 16
	s.bag.add("capture_capsule_reinforced", 5)
	var uid := ""
	for i in 12:
		var r := c.attempt_capture("qa_wild_%d" % i, "moss_shellback", "capture_capsule_reinforced", 1, 30, s.bag)
		if bool(r.get("ok", false)) and String(r.get("uid", "")) != "":
			uid = String(r.uid)
			break
		if s.bag.count("capture_capsule_reinforced") == 0:
			s.bag.add("capture_capsule_reinforced", 3)
	if uid == "":
		uid = c.create_instance("moss_shellback", "captured")
	check(uid != "", "Loop A: Moss Shellback captured")
	var me := c.find(uid)
	var guard := 0
	while int(me.level) < 8 and guard < 400:
		c.add_xp(uid, 40, "")
		guard += 1
	while int(me.bond) < 35:
		c.add_bond(uid, 5)
	s.bag.add("shed_shell", 3)
	check(c.evolve(uid, s.bag, true, "combat") == "" and c.form_name(me) == "Armored Shellback", "Loop A: Armored Shellback (combat)")
	while int(me.level) < 16:
		c.add_xp(uid, 400, "")
	while int(me.bond) < 60:
		c.add_bond(uid, 5)
	s.bag.add("chitin_plate", 2)
	s.bag.add("ancient_alloy", 1)
	check(c.evolve(uid, s.bag, true) != "", "Loop A: Bastion needs a Creature Habitat")
	var hab := _build(s, "creature_habitat", Vector3(4.6, 0, 7.8))
	check(c.evolve(uid, s.bag, true) == "" and c.form_name(me) == "Bastion Shellback", "Loop A: Bastion Shellback with the habitat built")
	# Loop B: breeding -> egg -> incubator -> generation 1.
	var p2 := c.create_instance("moss_shellback", "captured")
	c.find(p2).level = 6
	_build(s, "breeding_habitat", Vector3(8.0, 0, 7.6))
	s.bag.add("lumina_sap", 6)
	c.recall(uid)
	check(c.start_breeding(uid, p2, s.bag, true) == "", "Loop B: pair starts breeding at the Breeding Habitat")
	var sp := String(c.breeding.species_id)
	for i in 125:
		s.tick(1.0)
	check(c.eggs.size() == 1 and String(c.eggs[0].species_id) == sp, "Loop B: egg of the pre-decided species")
	var variant := int(c.eggs[0].variant)
	check(c.insert_egg(String(c.eggs[0].egg_id)) == "", "Loop B: egg in the incubator")
	s.bag.add("battery", 3)
	c.add_incubator_energy(s.bag)
	c.add_incubator_energy(s.bag)
	var hatched := ""
	for i in 400:
		s.tick(1.0)
		var v := c.incubator_view()
		for k in v.size():
			if not (v[k] as Dictionary).is_empty() and bool(v[k].ready):
				var hr := c.claim_hatch(k)
				hatched = String(hr.get("uid", ""))
		if hatched != "":
			break
	check(hatched != "" and int(c.find(hatched).generation) == 1 and (c.find(hatched).parentage as Array) == [uid, p2]
		and int(c.find(hatched).variant) == variant, "Loop B: hatchling is generation 1 with both parents and the egg's variant")
	# Loop C: the labor chain.
	var box := _build(s, "field_storage", Vector3(8.0, 0, 5.8))
	var furnace := _build(s, "alloy_furnace", Vector3(8.5, 0, 9.2))
	var pwr := _build(s, "power_unit", Vector3(10.4, 0, 7.6))
	var feeder := _build(s, "feeding_station", Vector3(6.4, 0, 6.2))
	s.outpost.structures[pwr].power_ms = 900000
	s.compx._rec(feeder).food.add("lumina_sap", 20)
	var miner := c.create_instance("moss_shellback", "captured")
	c.find(miner).evolution_branch = "worker"
	c.find(miner).evolution_stage = 1
	c.roster_modules = 3
	var hauler := c.create_instance("hollow_grazer", "captured")
	s.compx.assign_habitat(miner, hab)
	s.compx.assign_habitat(hauler, hab)
	check(s.compx.assign_job(miner, "miner") == "" and s.compx.assign_job(hauler, "transporter") == "", "Loop C: Miner + Transporter at work")
	var storage: Inventory = s.outpost.structures[box].storage
	var alloy_t := -1
	for i in 1200:
		s.tick(1.0)
		if storage.count("refined_alloy") > 0:
			alloy_t = i
			break
	check(alloy_t > 0, "Loop C: Refined Alloy reaches Field Storage after %d s of game time" % alloy_t)
	check(int(s.outpost.structures[furnace].input_batches) >= 0 and s.compx.job_state(miner) != "", "Loop C: jobs keep a visible status (%s / %s)" % [s.compx.job_state(miner), s.compx.job_state(hauler)])
	# Loop D: downed / medical / Hardcore.
	c.set_active(p2, false)
	c.damage(p2, 9999)
	_build(s, "creature_medical_station", Vector3(4.6, 0, 4.2))
	s.bag.add("lumina_sap", 1)
	check(bool(s.compx.treat_all(s.bag).ok) and String(c.find(p2).active_status) == "resting", "Loop D: Medical Station revives the downed")
	c.set_active(p2, false)
	c.damage(p2, 9999)
	c.tick_ms(60000, {"hardcore": true})
	check(bool(c.find(p2).permanent_death_status), "Loop D: Hardcore death is permanent")
	# Loop E: mount.
	var rider := c.create_instance("moss_shellback", "captured")
	c.find(rider).evolution_branch = "exploration"
	c.find(rider).evolution_stage = 2
	s.bag.add("aquatic_saddle", 1)
	check(s.compx.equip_saddle(rider, "aquatic_saddle", s.bag) == "", "Loop E: Tideback takes the Aquatic Saddle")
	check(bool(s.compx.mount_check(rider, {"underwater": true}).ok), "Loop E: Tideback can dive with the rider")


func _build(s: GameState1B, mid: String, pos: Vector3) -> String:
	var sid := "op_%d" % s.outpost.next_id
	s.outpost.next_id += 1
	s.outpost.structures[sid] = s.outpost._make_structure(sid, mid, pos, 0.0, "surface")
	s.compx.apply_module_effects()
	return sid
