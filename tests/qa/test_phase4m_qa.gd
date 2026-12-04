extends SceneTree
## Phase 4M QA (industrial automation, logistics, energy, research). Run:
##   godot --headless --path . -s res://tests/qa/test_phase4m_qa.gd
## A. Data + art: 15 industrial resources (content + codex + icon), 10 machines
##    in tiers 1-3, every recipe/research/building reference resolves, the
##    research graph has no cycle.
## B. Machines: every machine has a recipe, every recipe has a machine; a
##    tier-3 recipe runs only after its research.
## C. Logistics: 5 conveyors, 4 inserters, 6 flow parts, storage types with
##    filter / reserve / max / priority; a sorter line sorts by item.
## D. Power: 5 generators, cables/poles/relays/junction, battery, controller;
##    an outage drains the battery then reports No Power; energy conserved.
## E. Creature labor: roles map to real 4L-II jobs; 3 creatures produce together.
## F. Cargo drones: 3 tiers, station / pad / platform / depot; a delivery
##    between two storages, saved mid-flight and continued identically.
## G. Cargo lift: moves items surface -> L-1 only with power.
## H. Research: the Ancient Technology node needs Aethron's core and never
##    consumes it.
## I. Build Mode + J. Industry UI + scene loops: the main-scene suite
##    (categories, search, research through the window, a crusher line,
##    3 resolutions, no click-through, save + reload).
## K. Saves: every older fixture loads with an empty factory; a 4M save round
##    trip is exact; damaged industry_4m blocks are rejected whole.
## L. Stress: small + medium factories, 1 min of game time: conservation,
##    energy, determinism and save-resume.
## M. Regression: the 4M unit suite and the nest-protection suites run here too.

const FIX := "res://tests/fixtures/saves/"
const L := preload("res://tools/qa/industry_layouts_4m.gd")
const SPEC_ITEMS := ["copper_conductor", "steel_plate", "mechanical_gear", "electronic_circuit", "reinforced_glass", "motor_unit",
	"industrial_bearing", "bio_polymer", "energy_capacitor", "crystal_processor", "advanced_composite", "drone_component",
	"ancient_tech_module", "transport_container", "industrial_fuel"]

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
	print("=== Phase 4M Industrial Automation QA ===")
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	root.size = Vector2i(1280, 720)
	await process_frame
	for sec in [["A data", _a_data], ["B machines", _b_machines], ["C logistics", _c_logistics], ["D power", _d_power],
			["E labor", _e_labor], ["F drones", _f_drones], ["G lift", _g_lift], ["H research", _h_research],
			["K saves", _k_saves], ["L stress", _l_stress]]:
		_suite = String(sec[0])
		print("-- %s" % _suite)
		(sec[1] as Callable).call()
	for path in ["res://tests/integration/test_industry_scene.gd", "res://tests/unit/test_industry_rules.gd",
			"res://tests/unit/test_outpost_protect.gd"]:
		_suite = ("I/J " if path.contains("scene") else "M ") + path.get_file().get_basename()
		print("-- %s" % _suite)
		var suite = (load(path) as GDScript).new()
		await suite.run(self)
	print("PHASE 4M QA RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL " + f)
	quit(0 if failed == 0 else 1)


func _new() -> GameState1B:
	var g := GameState1B.new()
	L.unlock_all(g)
	g.locker.slots = 0
	for iid in ["refined_alloy", "basalt_core", "alien_wood", "battery", "steel_plate", "mechanical_gear", "copper_conductor", "motor_unit",
			"electronic_circuit", "transport_container", "reinforced_glass", "industrial_bearing", "drone_component", "energy_capacitor",
			"advanced_composite", "crystal_processor", "fiber_weave", "bio_polymer", "treated_timber", "ore_cyan", "ore_violet", "thermal_crystal"]:
		g.locker.add(iid, 300)
	return g


func _put(g: GameState1B, mid: String, x: float, z: float, rot := 0.0, layer := "surface") -> String:
	var p := g.ind.snap(mid, Vector3(x, CaveGenerator.layer_y(layer), z))
	var r := g.outpost.place_module(mid, p, rot, g.bag, g.locker, layer)
	if not bool(r.ok):
		check(false, "place %s at (%.1f, %.1f)" % [mid, x, z], String(r.reason))
		return ""
	g.ind.refresh()
	return String(r.id)


func _defs() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/industry_4m.json"))


func _a_data() -> void:
	var d := _defs()
	var db := ContentDB.load_default()
	var missing := PackedStringArray()
	for iid in SPEC_ITEMS:
		if not db.has_item(iid) or not FileAccess.file_exists("res://assets/sprites/industry_4m/icon_%s.png" % iid):
			missing.append(iid)
	check(missing.is_empty(), "15 industrial resources exist with painted icons", ", ".join(missing))
	var nocodex := PackedStringArray()
	for iid in SPEC_ITEMS:
		if db.registry == null or not db.registry.has_resource(iid):
			nocodex.append(iid)
	check(nocodex.is_empty(), "industrial resources are in the Resource Codex registry", ", ".join(nocodex))
	var tiers := {}
	var machines := 0
	for bid in d.buildings:
		var b: Dictionary = d.buildings[bid]
		if String(b.kind) == "machine":
			machines += 1
			tiers[int(b.tier)] = int(tiers.get(int(b.tier), 0)) + 1
	check(machines >= 10 and tiers.has(1) and tiers.has(2) and tiers.has(3), "%d machines across tiers %s" % [machines, str(tiers.keys())])
	var bad := PackedStringArray()
	var research_ids := {}
	for n in d.research:
		research_ids[String(n.id)] = n
	for r in d.recipes:
		for m in r.machines:
			if not d.buildings.has(String(m)):
				bad.append("recipe %s machine %s" % [r.id, m])
		for k in (r.inputs as Dictionary).keys() + (r.outputs as Dictionary).keys():
			if not db.has_item(String(k)):
				bad.append("recipe %s item %s" % [r.id, k])
		if String(r.research) != "" and not research_ids.has(String(r.research)):
			bad.append("recipe %s research %s" % [r.id, r.research])
	for bid in d.buildings:
		var rr := String(d.buildings[bid].get("research", ""))
		if rr != "" and not research_ids.has(rr):
			bad.append("building %s research %s" % [bid, rr])
		for k in d.buildings[bid].get("cost", {}):
			if not db.has_item(String(k)):
				bad.append("building %s cost %s" % [bid, k])
	for nid in research_ids:
		for dep in research_ids[nid].deps:
			if not research_ids.has(String(dep)):
				bad.append("research %s dep %s" % [nid, dep])
		for k in research_ids[nid].cost:
			if not db.has_item(String(k)):
				bad.append("research %s cost %s" % [nid, k])
	check(bad.is_empty(), "every recipe, cost and research reference resolves", ", ".join(bad))
	# No cycle in the research graph (depth-first, white/grey/black).
	var colour := {}
	var cyc := [false]
	var visit := func(self_ref: Callable, n: String) -> void:
		colour[n] = 1
		for dep in research_ids[n].deps:
			var c := int(colour.get(String(dep), 0))
			if c == 1:
				cyc[0] = true
			elif c == 0:
				self_ref.call(self_ref, String(dep))
		colour[n] = 2
	for nid in research_ids:
		if int(colour.get(nid, 0)) == 0:
			visit.call(visit, String(nid))
	check(not cyc[0], "research graph has no cycle (%d nodes)" % research_ids.size())
	var anc: Dictionary = research_ids.get("ancient_tech", {})
	check(not anc.is_empty() and String(anc.milestone) == "aethron_defeated" and not (anc.cost as Dictionary).has("ancient_tech_core"), "Ancient Technology is a milestone; its cost never includes the core")


func _b_machines() -> void:
	var d := _defs()
	var with_recipe := {}
	for r in d.recipes:
		for m in r.machines:
			with_recipe[String(m)] = true
	var none := PackedStringArray()
	for bid in d.buildings:
		if String(d.buildings[bid].kind) == "machine" and not with_recipe.has(bid):
			none.append(bid)
	check(none.is_empty(), "every machine has at least one recipe", ", ".join(none))
	var g := _new()
	g.ind.research_done.erase("industry_3")
	g.ind.research_done.erase("ancient_tech")
	var v := g.outpost.validate_placement("advanced_assembler", g.ind.snap("advanced_assembler", Vector3(40, 0, 4)), 0.0)
	check(not bool(v.ok) and String(v.reason).contains("Research"), "tier-3 Advanced Assembler is refused before its research", String(v.reason))
	L.unlock_all(g)
	var asm := _put(g, "advanced_assembler", 40, 4)
	check(asm != "" and g.ind.kind_of(asm) == "machine", "tier-3 machine placed after its research")
	var recs: Array = g.ind.recipes_for("advanced_assembler")
	check(not recs.is_empty(), "advanced assembler has recipes (%d)" % recs.size())
	g.ind.tick_ms(200)
	check(g.ind.machine_status(asm) in ["No Power", "Waiting for Input"], "an unfed, unpowered machine says why it waits", g.ind.machine_status(asm))


func _c_logistics() -> void:
	var d := _defs()
	var by := {}
	for bid in d.buildings:
		var k := String(d.buildings[bid].kind)
		by[k] = int(by.get(k, 0)) + 1
	check(int(by.get("conveyor", 0)) + int(by.get("conveyor_link", 0)) == 5, "5 conveyor types (incl. ramp and underground link)", str(by))
	check(int(by.get("inserter", 0)) == 4 and int(by.get("flow", 0)) == 6, "4 inserters and 6 flow parts (splitter, merger, sorter, priority, overflow, gate)")
	check(int(by.get("storage", 0)) >= 5, "%d storage types" % int(by.get("storage", 0)))
	# A powered sorter line: mixed ore on a belt, violet goes left into one storage, the rest forward into another.
	var g := _new()
	var I := g.ind
	var gen := _put(g, "biofuel_generator", 38, 11)
	g.locker.add("bio_fuel_cell", 20)
	for i in 6:
		I.accept(gen, "bio_fuel_cell")
	_put(g, "power_pole", 42.5, 9.5)
	var b1 := _put(g, "conveyor_basic", 41.5, 6.5)
	var srt := _put(g, "item_sorter", 42.5, 6.5)
	var lb := _put(g, "conveyor_basic", 42.5, 5.5, 270.0)
	var fb := _put(g, "conveyor_basic", 43.5, 6.5)
	var s_left := _put(g, "industrial_storage", 43, 4)
	var s_fwd := _put(g, "logistics_container", 44.5, 6.5)
	check(srt != "" and lb != "" and fb != "" and s_left != "" and s_fwd != "", "sorter line built")
	I.ent[srt].filter = "ore_violet"
	for it in ["ore_violet", "ore_cyan", "ore_violet", "basalt_core", "ore_cyan"]:
		(I.ent[b1].items as Array).append([it, 0])
		I.tick_ms(500)
	I.tick_ms(20000)
	var li: Inventory = I.ent[s_left].inv
	var fi: Inventory = I.ent[s_fwd].inv
	check(li.count("ore_violet") == 2 and li.total() == 2 and fi.total() == 3 and fi.count("ore_violet") == 0,
		"sorter sends violet left (2) and the rest forward (3)", str([li.to_array(), fi.to_array()]))
	# Storage rules: filter, max and reserve.
	var box := _put(g, "industrial_storage", 48, 8)
	I.ent[box].filter = ["ore_cyan"]
	check(I.can_accept(box, "ore_cyan") and not I.can_accept(box, "ore_violet"), "storage filter accepts only its items")
	I.ent[box].max = {"ore_cyan": 3}
	for i in 5:
		I.accept(box, "ore_cyan")
	check((I.ent[box].inv as Inventory).count("ore_cyan") == 3, "storage max caps an item at 3")
	I.ent[box].reserve = {"ore_cyan": 3}
	check(I.peek_take(box) == "", "reserved stock is not handed to inserters")


func _d_power() -> void:
	var d := _defs()
	var gens := 0
	var nodes := 0
	for bid in d.buildings:
		match String(d.buildings[bid].kind):
			"generator":
				gens += 1
			"power_node":
				nodes += 1
	check(gens == 5 and nodes == 4 and d.buildings.has("industrial_battery") and d.buildings.has("power_controller"), "5 generators, cable/pole/relay/junction, battery and controller")
	# Outage: generator runs dry -> battery carries the crusher -> then No Power.
	var g := _new()
	var I := g.ind
	var gen := _put(g, "biofuel_generator", 38, 4)
	var bat := _put(g, "industrial_battery", 40.5, 4.5)
	var cr := _put(g, "ore_crusher", 44, 4)
	_put(g, "power_pole", 42.5, 6.5)
	g.locker.add("bio_fuel_cell", 5)
	I.accept(gen, "bio_fuel_cell")
	var feed := func(secs: int) -> void:
		for i in secs:
			I.accept(cr, "ore_cyan")
			I.accept(cr, "ore_cyan")
			I.ent[cr].outb = {}
			I.tick_ms(1000)
	feed.call(20)
	check(I.satisfaction(cr) == 1000, "fuel powers the crusher")
	(I.ent[gen].fuel as Inventory).stacks.clear()
	I.ent[gen].burn_j = 0
	I.ent[bat].charge_j = 60000
	feed.call(5)
	check(int(I.ent[bat].charge_j) < 60000 and int(I.stats.discharged_j) > 0, "out of fuel: the battery takes over")
	feed.call(20)
	check(int(I.ent[bat].charge_j) == 0 and I.machine_status(cr) == "No Power", "battery empty: the crusher shows No Power", I.machine_status(cr))
	check(int(I.stats.gen_j) + int(I.stats.discharged_j) == int(I.stats.used_j) + int(I.stats.charged_j), "energy conserved through the outage (no phantom energy)")


func _e_labor() -> void:
	var cdata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/creatures_4l.json"))
	var jobs := {}
	for j in cdata.get("base_jobs", {}):
		jobs[String(j)] = true
	var bad := PackedStringArray()
	for role in IndustryLabor.ROLES:
		if not jobs.has(String(IndustryLabor.ROLES[role])):
			bad.append(role)
	check(bad.is_empty(), "factory roles map to existing 4L-II jobs (%s)" % ", ".join(PackedStringArray(IndustryLabor.ROLES.values())), ", ".join(bad))
	check(IndustryLabor.STATES.has("Downed") and IndustryLabor.STATES.has("Resting") and IndustryLabor.STATES.has("Storage Full"), "worker states cover downed, fatigue and full storage")
	# The three-creature loop itself runs in the unit suite (section M) with conservation.


func _f_drones() -> void:
	var d := _defs()
	var st: Dictionary = d.tuning.drone_stats
	check(st.size() == 3 and d.buildings.has("cargo_drone_station") and d.buildings.has("drone_charging_pad") and d.buildings.has("logistics_landing_platform") and d.buildings.has("cargo_drone_depot"),
		"3 drone tiers, station, charging pad, landing platform and depot")
	var g := _new()
	var I := g.ind
	var stn := _put(g, "cargo_drone_station", 40, 4)
	var a := _put(g, "industrial_storage", 40, 12)
	var b := _put(g, "industrial_storage", 60, 4)
	var gen := _put(g, "biofuel_generator", 43, 4)
	g.locker.add("bio_fuel_cell", 10)
	for i in 4:
		I.accept(gen, "bio_fuel_cell")
	(I.ent[a].inv as Inventory).add("steel_plate", 20)
	g.bag.slots = 0
	g.bag.add("light_cargo_drone", 1)
	var rerr := I.air.register(stn, g.bag)
	check(rerr == "" and I.air.drones.size() == 1 and g.bag.count("light_cargo_drone") == 0, "E at the station registers the drone from the bag", rerr)
	var id := String(I.air.drones.keys()[0]) if not I.air.drones.is_empty() else ""
	check(I.air.set_route(id, a, b, "steel_plate") == "", "route set: storage A -> storage B (steel)")
	var flying := false
	for i in 200:
		I.tick_ms(100)
		if bool(I.air.drones[id].flying) and int(I.air.drones[id].cargo.get("steel_plate", 0)) > 0:
			flying = true
			break
	check(flying, "drone is in the air with cargo")
	var path := "user://test_saves/qa4m_drone.json"
	var sv := SaveService.new(path)
	check(sv.save(g), "saved while the drone flies")
	var g2 := GameState1B.new()
	check(sv.load_into(g2) == SaveService.Status.OK, "flying save loads", sv.last_error)
	for i in 600:
		I.tick_ms(100)
		g2.ind.tick_ms(100)
	check(JSON.stringify(g2.ind.to_dict()) == JSON.stringify(I.to_dict()), "loaded flight continues exactly like the original")
	check((I.ent[b].inv as Inventory).count("steel_plate") > 0, "steel delivered to storage B (%d)" % (I.ent[b].inv as Inventory).count("steel_plate"))
	sv.delete_save()


func _g_lift() -> void:
	var d := _defs()
	check(float(d.buildings.cargo_lift.get("power_kw", 0)) > 0 and d.buildings.has("underground_transfer_station"), "cargo lift and transfer station exist and draw power")
	# Transfer behaviour (needs power, pairs with a lift on the target layer, transit time
	# by depth, items arrive intact) is the unit suite's lift section, run in section M.


func _h_research() -> void:
	var g := _new()
	var I := g.ind
	I.research_done.erase("ancient_tech")
	check(I.research_block("ancient_tech").contains("Aethron"), "Ancient Technology waits for Aethron's core", I.research_block("ancient_tech"))
	g.ug.aethron_core_claimed = true
	var core_before := g.locker.count("ancient_tech_core") + g.bag.count("ancient_tech_core")
	var rs := _put(g, "research_station", 40, 4)
	var pu := g.outpost.place_module("power_unit", Vector3(42.5, 0, 6.0), 0.0, g.bag, g.locker)
	g.outpost.structures[String(pu.id)].power_ms = 900000
	var n := I.research_node("ancient_tech")
	for k in n.cost:
		(I.ent[rs].inv as Inventory).add(String(k), int(n.cost[k]))
	I.tick_ms(100)
	check(I.start_research("ancient_tech") == "", "Ancient Technology starts once the core is recovered")
	I.tick_ms(int(n.ms) + 1000)
	check(I.research_done.has("ancient_tech") and g.ug.aethron_core_claimed, "researched; the core stays claimed")
	check(g.locker.count("ancient_tech_core") + g.bag.count("ancient_tech_core") == core_before, "the core item count never changes (milestone, not a cost)")
	check(I.is_unlocked("ancient_tech_fabricator"), "Ancient Tech Fabricator unlocked")


func _k_saves() -> void:
	for f in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_from_2b.json", "save_v3_from_4l.json", "save_v3_4l2_web.json", "save_v3_rover_quarry.json", "save_v3_drone_start.json"]:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIX + f))
		var g := GameState1B.new()
		var path := "user://test_saves/qa4m_fixture.json"
		var fh := FileAccess.open(path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(d))
		fh.close()
		var st := SaveService.new(path).load_into(g)
		check(st == SaveService.Status.OK and g.ind.ent.is_empty() and g.ind.research_done.is_empty(), "%s loads with an empty factory" % f, SaveService.status_name(st))
	# A 4M save round trip, then damaged blocks.
	var g := _new()
	L.build(g, 1)
	g.ind.tick_ms(5000)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(g)))
	check(snap.has("industry_4m"), "4M snapshot carries industry_4m")
	var g2 := GameState1B.new()
	check(g2.load_dict(snap).is_empty() and JSON.stringify(g2.ind.to_dict()) == JSON.stringify(g.ind.to_dict()), "4M save round trip is exact")
	for bad in [{"version": 2}, {"version": 1, "step": 1.5}, {"version": 1, "step": 0, "entities": [], "research_done": {}, "research_active": "", "research_ms": 0, "stats": {}, "drones": {}, "labor": {}}]:
		var d := snap.duplicate(true)
		d.industry_4m = bad
		var gb := GameState1B.new()
		check(not gb.load_dict(d).is_empty() and gb.ind.ent.is_empty() and gb.outpost.structures.is_empty(), "damaged industry_4m rejected whole: %s" % JSON.stringify(bad).left(48))


func _l_stress() -> void:
	for size in ["small", "medium"]:
		var g := GameState1B.new()
		var lines: Array = L.build(g, int(L.SIZES[size]))
		var ore_in := 0
		for sec in 60:
			if sec % 10 == 0:
				for ln in lines:
					ore_in += int(L.feed(g, ln, 6, 1).ore_cyan)
			g.ind.tick_ms(1000)
		var tot := g.ind.total_items()
		var in_cycle := 0
		for sid in g.ind.ent:
			if g.ind.kind_of(String(sid)) == "machine" and int(g.ind.ent[sid].progress_ms) > 0:
				in_cycle += 2
		check(lines.size() == int(L.SIZES[size]), "%s factory built (%d lines)" % [size, lines.size()])
		check(int(tot.get("ore_cyan", 0)) + 2 * int(tot.get("crystal_fragment", 0)) + in_cycle == ore_in and int(tot.get("crystal_fragment", 0)) > 0,
			"%s: ore conserved over 60 s (%d in, %d fragments)" % [size, ore_in, int(tot.get("crystal_fragment", 0))])
		check(int(g.ind.stats.used_j) + int(g.ind.stats.charged_j) == int(g.ind.stats.gen_j) + int(g.ind.stats.discharged_j), "%s: energy conserved" % size)
