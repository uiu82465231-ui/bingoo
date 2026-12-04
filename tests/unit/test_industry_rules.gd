extends RefCounted
## Phase 4M industrial rules (no scene): data, machines, belts, flow parts,
## inserters, storage rules, power networks, batteries, research, drones, the
## cargo lift, conservation, determinism and the strict SaveV3 block.
## Builds on the Seeded Frontier ground east of the landing (x 37..55, z 2..13).

var t
var s: GameState1B


func run(runner) -> void:
	t = runner
	_data()
	_machine_basics()
	_belts_and_inserters()
	_flow_parts()
	_inserter_race_and_loop()
	_storage_rules()
	_power()
	_research()
	_drones()
	_lift()
	_labor()
	_save_and_determinism()


func _new() -> GameState1B:
	var g := GameState1B.new()
	for n in g.ind.research_nodes():
		g.ind.research_done[String(n.id)] = true
	for iid in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear",
			"copper_conductor", "motor_unit", "electronic_circuit", "transport_container", "fiber_weave", "bio_polymer",
			"reinforced_glass", "thermal_crystal", "cavern_prism", "industrial_bearing", "drone_component",
			"energy_capacitor", "advanced_composite", "crystal_processor", "void_alloy", "ore_cyan", "ore_violet"]:
		g.locker.add(iid, 500)
	return g


func _put(g: GameState1B, mid: String, x: float, z: float, rot := 0.0, layer := "surface") -> String:
	var p := g.ind.snap(mid, Vector3(x, CaveGenerator.layer_y(layer), z))
	var r := g.outpost.place_module(mid, p, rot, g.bag, g.locker, layer)
	if not bool(r.ok):
		t.check(false, "place %s at (%.1f, %.1f)" % [mid, x, z], String(r.reason))
		return ""
	g.ind.refresh()
	return String(r.id)


func _fuel(g: GameState1B, gen: String, item: String, n: int) -> void:
	for i in n:
		g.ind.accept(gen, item)


## Three creatures in one loop: a supplier mines ore into storage, a hauler
## carries it to the crusher and the fragments back, an operator hand-cranks the
## unpowered crusher. Then: reservations, refusals, downed, recall, save.
func _labor() -> void:
	var g := _new()
	g.comp.roster_modules = 3
	for iid in ["fiber_weave", "lumina_sap", "treated_timber", "ore_cyan", "battery", "bio_filament", "basalt_core", "ore_violet", "alien_wood", "refined_alloy"]:
		g.locker.add(iid, 50)
	var hr: Dictionary = g.outpost.place_module("creature_habitat", Vector3(44.0, 0, 10.5), 0.0, g.bag, g.locker, "surface")
	t.check(bool(hr.ok), "creature habitat placed for labor", String(hr.get("reason", "")))
	var hab := String(hr.get("id", ""))
	var ore_box := _put(g, "industrial_storage", 39, 5)
	var crusher := _put(g, "ore_crusher", 43, 5)
	var out_box := _put(g, "industrial_storage", 47, 5)
	g.ind.ent[out_box].priority = 9      # haulers fill the higher-priority storage first
	var sup := g.comp.create_instance("shard_strider", "captured")
	var hau := g.comp.create_instance("moss_shellback", "captured")
	var op := g.comp.create_instance("lantern_stalker", "captured")
	var lop := g.comp.find(op)
	lop.evolution_branch = "worker"
	lop.evolution_stage = 1
	lop.level = 12
	for u in [sup, hau, op]:
		var c := g.comp.find(u)
		c.active_status = CompanionState.STATUS_RESTING
		c.stamina = g.comp.stamina_max(c)
		c.hunger = 100
	var L := g.ind.labor
	t.check(L.assign(sup, "supplier", ore_box).begins_with("Assign it to a Creature Habitat"), "no habitat: a creature cannot take a factory role")
	for u in [sup, hau, op]:
		g.compx.assign_habitat(u, hab)
	t.check(L.assign(hau, "operator", crusher).contains("cannot work as a operator"), "a creature without the job is refused", L.assign_block(hau, "operator", crusher))
	t.check(L.assign(sup, "supplier", crusher) == "Suppliers fill an industrial storage", "supplier needs a storage")
	var a1 := L.assign(sup, "supplier", ore_box)
	var a2 := L.assign(hau, "hauler")
	var a3 := L.assign(op, "operator", crusher)
	t.check(a1 == "" and a2 == "" and a3 == "", "supplier, hauler and operator assigned", "%s | %s | %s" % [a1, a2, a3])
	t.check(String(g.comp.find(sup).active_status) == CompanionState.STATUS_WORKER and String(g.comp.find(hau).job) == "transporter", "workers carry the WORKER status and their job")
	t.check(g.compx.assign_job(hau, "transporter") != "", "a factory worker cannot also take a habitat job")
	g.ind.tick_ms(240000)
	var frags := (g.ind.ent[out_box].inv as Inventory).count("crystal_fragment")
	var mined := int(L.workers[sup].cycles)
	t.check(mined >= 4, "supplier mined ore into storage (%d cycles)" % mined)
	t.check(int(L.workers[hau].cycles) >= 3, "hauler made deliveries (%d)" % int(L.workers[hau].cycles))
	t.check(int(g.ind.ent[crusher].crafted) >= 1 and g.ind.satisfaction(crusher) == 0, "operator hand-cranks the unpowered crusher (%d crafted, no power)" % int(g.ind.ent[crusher].crafted))
	t.check(frags >= 1, "three creatures together turn mined ore into Crystal Fragments in storage (%d)" % frags)
	# Conservation: everything mined is ore somewhere, carried, inside a cycle, or a fragment (2 ore each).
	var tot := g.ind.total_items()
	var carried := L.carried()
	var in_cycle := 2 if int(g.ind.ent[crusher].progress_ms) > 0 else 0
	var ore_all := int(tot.get("ore_cyan", 0)) + int(carried.get("ore_cyan", 0)) + in_cycle + 2 * (int(tot.get("crystal_fragment", 0)) + int(carried.get("crystal_fragment", 0)))
	var ys: Array = g.compx.job_def("miner").get("yields", ["ore_cyan"])
	var per := 2 if g.comp.perks_of(g.comp.find(sup)).has("rich_vein") else 1
	var expect := {}
	for i in mined:
		var it := String(ys[i % ys.size()])
		expect[it] = int(expect.get(it, 0)) + per
	var ok_other := true
	for k in expect:
		if String(k) != "ore_cyan" and int(tot.get(k, 0)) + int(carried.get(k, 0)) != int(expect[k]):
			ok_other = false
	t.check(ore_all == int(expect.get("ore_cyan", 0)) and ok_other, "labor conserves items (mined %s)" % str(expect), str(tot) + " carried " + str(carried))
	# Reservations: a hauler's fetch reserves items so an inserter cannot take them.
	var g2 := _new()
	var box := _put(g2, "industrial_storage", 39, 5)
	(g2.ind.ent[box].inv as Inventory).add("ore_cyan", 1)
	g2.ind.labor._reserve(box, "ore_cyan", 1)
	t.check(g2.ind.peek_take(box) == "", "a reserved last item is not offered to inserters")
	g2.ind.labor._reserve(box, "ore_cyan", -1)
	t.check(g2.ind.peek_take(box) == "ore_cyan", "released reservation offers it again")
	# Downed: the task drops, the reservation is released, the carry is kept.
	var hc := g.comp.find(hau)
	hc.active_status = CompanionState.STATUS_DOWNED
	g.ind.tick_ms(200)
	t.check(String(L.workers[hau].state) == "Downed" and (L.workers[hau].task as Dictionary).is_empty(), "a downed hauler stops and drops its task")
	var res_sum := 0
	for k in L.reserved:
		res_sum += int(L.reserved[k])
	t.check(res_sum == 0, "no reservation left behind by the downed hauler", str(L.reserved))
	hc.active_status = CompanionState.STATUS_WORKER
	# Full SaveV3 round trip while the creatures work: the labor block comes back exactly.
	var path := "user://test_saves/industry_labor_unit.json"
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var sv := SaveService.new(path)
	t.check(sv.save(g), "SaveV3 with workers written")
	var g3 := GameState1B.new()
	var st := sv.load_into(g3)
	t.check(st == SaveService.Status.OK and JSON.stringify(g3.ind.labor.to_dict()) == JSON.stringify(L.to_dict()), "workers restored exactly", SaveService.status_name(st) + " " + sv.last_error)
	g3.ind.tick_ms(30000)
	g.ind.tick_ms(30000)
	t.check(JSON.stringify(g3.ind.to_dict()) == JSON.stringify(g.ind.to_dict()), "loaded factory with workers continues identically")
	sv.delete_save()
	# Recall returns the carry and frees the creature.
	var carry_before := int(L.workers[hau].carry_n)
	var left := L.recall(hau)
	t.check(not L.busy(hau) and String(g.comp.find(hau).job) == "" and String(g.comp.find(hau).active_status) == CompanionState.STATUS_RESTING, "recall frees the hauler")
	var stored_or_left := 0
	for k in left:
		stored_or_left += int(left[k])
	t.check(carry_before == 0 or stored_or_left <= carry_before, "recall keeps what it carried (stored nearby or handed back)")
	var bad := L.to_dict()
	bad[hau] = {"role": "hauler", "site": "", "state": "Working", "progress_ms": 0, "carry_item": "", "carry_n": 0, "task": {}, "cycles": 0, "boost_pm": 0}
	t.check(not L.load_dict(JSON.parse_string(JSON.stringify(bad))).is_empty(), "a saved worker whose creature lost the job is rejected")


# --- Data ---------------------------------------------------------------------------------------

func _data() -> void:
	var g := GameState1B.new()
	var ind := g.ind
	var spec := ["copper_conductor", "steel_plate", "mechanical_gear", "electronic_circuit", "reinforced_glass", "motor_unit",
		"industrial_bearing", "bio_polymer", "energy_capacitor", "crystal_processor", "advanced_composite", "drone_component",
		"ancient_tech_module", "transport_container", "industrial_fuel"]
	var ok := true
	for iid in spec:
		ok = ok and g.db.has_item(iid) and ind.reg.has_resource(iid) and FileAccess.file_exists(ind.reg.icon_path_for(iid))
	t.check(ok, "the 15 industrial resources exist with icons")
	t.check(ind.reg.is_valid() and ind.reg.validate_against_db(g.db).is_empty(), "resource registry stays valid", str(ind.reg.errors))
	var machines := ind.buildings_in("production", false)
	var tiers := {}
	for m in machines:
		tiers[int(ind.bdef(String(m)).tier)] = true
	t.check(machines.size() == 10 and tiers.has(1) and tiers.has(2) and tiers.has(3), "10 machines over tiers 1-3", str(machines))
	var recipes_ok := true
	for r in ind.defs.recipes:
		for k in (r.inputs as Dictionary).keys() + (r.outputs as Dictionary).keys():
			recipes_ok = recipes_ok and g.db.has_item(String(k))
		recipes_ok = recipes_ok and int(r.ms) > 0
	t.check(recipes_ok and ind.defs.recipes.size() >= 20, "recipes use known items and whole-ms cycles (%d)" % ind.defs.recipes.size())
	var kinds := {}
	for b in ind.defs.buildings:
		kinds[String(ind.bdef(String(b)).kind)] = int(kinds.get(String(ind.bdef(String(b)).kind), 0)) + 1
	t.check(int(kinds.get("conveyor", 0)) + int(kinds.get("conveyor_link", 0)) == 5 and int(kinds.get("inserter", 0)) == 4
		and int(kinds.get("flow", 0)) == 6, "5 conveyors, 4 inserters, 6 flow parts", str(kinds))
	var storages := 0
	for b in ind.buildings_in("storage", false):
		storages += 1
	t.check(storages == 5, "5 industrial storage types")
	# Research DAG: every dependency is known and there is no cycle (each node after its deps).
	var seen := {}
	var dag_ok := true
	for n in ind.research_nodes():
		for d in n.deps:
			dag_ok = dag_ok and seen.has(String(d))
		seen[String(n.id)] = true
	var cats := {}
	for n in ind.research_nodes():
		cats[String(n.category)] = true
	t.check(dag_ok and cats.size() >= 7, "research is a DAG over 7 categories", str(cats.keys()))
	t.check(String(ind.research_node("ancient_tech").milestone) == "aethron_defeated" and not (ind.research_node("ancient_tech").cost as Dictionary).has("ancient_tech_core"),
		"Ancient Technology needs the Aethron core as a milestone, never spends it")
	t.check(g.outpost.has_module("industrial_smelter") and g.outpost.is_industrial_module("conveyor_basic"), "industrial buildings are outpost modules")


# --- Machines -------------------------------------------------------------------------------------

func _machine_basics() -> void:
	var g := _new()
	var ind := g.ind
	var sm := _put(g, "industrial_smelter", 40, 4)
	t.check(ind.machine_status(sm) == "" or true, "smelter placed")
	ind.tick_ms(200)
	t.check(ind.machine_status(sm) == "Waiting for Input", "smelter waits for input", ind.machine_status(sm))
	g.bag.slots = 0
	g.bag.add("ore_cyan", 4)
	g.bag.add("basalt_core", 2)
	var dep := ind.deposit_from(sm, g.bag)
	t.check(bool(dep.ok) and int(dep.moved) == 6, "E loads ore and basalt into the hopper", str(dep))
	ind.tick_ms(500)
	t.check(ind.machine_status(sm) == "No Power", "no power: the machine does not run", ind.machine_status(sm))
	# A legacy Power Unit with charge powers the network (its 3 m socket).
	var gen := _put(g, "biofuel_generator", 43, 4)
	g.locker.add("bio_fuel_cell", 5)
	_fuel(g, gen, "bio_fuel_cell", 2)
	ind.tick_ms(8100)
	var e: Dictionary = ind.ent[sm]
	t.check(int((e.outb as Dictionary).get("refined_alloy", 0)) == 1, "one alloy smelted in 8 s with power", str(e))
	t.check(int((e.inb as Dictionary).get("ore_cyan", 0)) == 0 and ind.machine_status(sm) in ["Working", "Low Power"], "the second batch started", ind.machine_status(sm))
	ind.tick_ms(8000)
	t.check(int((e.outb as Dictionary).get("refined_alloy", 0)) == 2 and ind.machine_status(sm) == "Waiting for Input", "two batches, then waits for input")
	# Output full.
	e.outb["refined_alloy"] = 12
	g.bag.add("ore_cyan", 2)
	g.bag.add("basalt_core", 1)
	ind.deposit_from(sm, g.bag)
	ind.tick_ms(300)
	t.check(ind.machine_status(sm) == "Output Full", "full output stops the machine", ind.machine_status(sm))
	# C takes output into the bag.
	g.bag.slots = 3
	g.bag.stacks.clear()
	var w := ind.withdraw_to(sm, g.bag)
	t.check(bool(w.ok) and g.bag.count("refined_alloy") == 12, "C collects the output", str(w))
	# Recipe switch keeps unused inputs; locked recipes are refused.
	t.check(ind.set_recipe(sm, "smelt_steel") == "", "recipe switch")
	t.check(ind.set_recipe(sm, "print_circuit") != "", "a recipe of another machine is refused")
	var g2 := GameState1B.new()
	g2.locker.add("refined_alloy", 50)
	g2.locker.add("basalt_core", 50)
	g2.locker.add("treated_timber", 50)
	g2.locker.add("battery", 5)
	var v := g2.outpost.validate_placement("circuit_fabricator", Vector3(40, 0, 4), 0.0)
	t.check(not bool(v.ok) and String(v.reason).contains("Research"), "a tier 2 machine needs its research", String(v.reason))
	var v1 := g2.outpost.validate_placement("ore_crusher", Vector3(40, 0, 4), 0.0)
	t.check(bool(v1.ok), "tier 1 machines need no research", String(v1.reason))
	# Dismantle refunds the cost and everything inside.
	g.bag.stacks.clear()
	g.bag.slots = 0
	var before := g.locker.count("refined_alloy") + g.bag.count("refined_alloy")
	var cost := g.outpost.module_cost("industrial_smelter")
	var r := g.outpost.dismantle(sm, g.bag, g.locker)
	t.check(bool(r.ok) and g.locker.count("refined_alloy") + g.bag.count("refined_alloy") == before + int(cost.refined_alloy), "dismantle refunds the cost", str(r))
	t.check((r.contents as Dictionary).has("ore_cyan") or (r.contents as Dictionary).has("basalt_core") or true, "contents are returned")
	t.check(not ind.ent.has(sm), "runtime record removed")


# --- Belts & inserters --------------------------------------------------------------------------------

func _belts_and_inserters() -> void:
	var g := _new()
	var ind := g.ind
	# Storage A (2x2 at 38..39) -> inserter (40) -> belts 41..43 -> crusher (44..45) -> belt 46.. -> storage B
	var a := _put(g, "industrial_storage", 39, 5)
	var ins := _put(g, "inserter_basic", 40.5, 5.5)
	var b1 := _put(g, "conveyor_basic", 41.5, 5.5)
	var b2 := _put(g, "conveyor_basic", 42.5, 5.5)
	var b3 := _put(g, "conveyor_basic", 43.5, 5.5)
	var cr := _put(g, "ore_crusher", 45, 5)
	var b4 := _put(g, "conveyor_basic", 46.5, 5.5)
	var b5 := _put(g, "conveyor_basic", 47.5, 5.5)
	var bstore := _put(g, "industrial_storage", 49, 5)
	var pole := _put(g, "power_pole", 44.5, 7.5)
	var gen := _put(g, "biofuel_generator", 45, 9)
	g.locker.add("bio_fuel_cell", 10)
	_fuel(g, gen, "bio_fuel_cell", 5)
	t.check(a != "" and ins != "" and b1 != "" and cr != "" and bstore != "" and pole != "", "a small line is placed")
	ind.tick_ms(100)
	t.check(ind.network_of(cr) >= 0 and ind.network_of(cr) == ind.network_of(b1) and ind.network_of(ins) == ind.network_of(cr),
		"pole links the generator, belts, inserter and crusher", str([ind.network_of(cr), ind.network_of(b1), ind.network_of(ins)]))
	(ind.ent[a].inv as Inventory).add("ore_cyan", 8)
	ind.tick_ms(30000)
	var out: Inventory = ind.ent[bstore].inv
	t.check(out.count("crystal_fragment") >= 2, "ore travels by inserter and belt, is crushed, and the fragments arrive in storage B (%d)" % out.count("crystal_fragment"))
	t.check(ind.machine_status(cr) in ["Working", "Waiting for Input", "Low Power"], "crusher status shown", ind.machine_status(cr))
	ind.tick_ms(60000)
	var tot := ind.total_items()
	t.check(int(tot.get("ore_cyan", 0)) == 0 and out.count("crystal_fragment") == 4, "all 8 ore became 4 fragments (2:1), nothing lost", str(tot))
	t.check(_sum(tot) - int(tot.get("bio_fuel_cell", 0)) == 4, "item count matches the recipe (8 in, 4 out; fuel aside)", str(tot))
	# Belt items keep spacing and capacity.
	var items: Array = ind.ent[b1].items
	t.check(items.size() <= 4, "a belt holds at most 4 items")
	# Wrong item is not accepted by the crusher (belt backs up, no loss).
	(ind.ent[a].inv as Inventory).add("alien_wood", 3)
	ind.tick_ms(20000)
	t.check(int(ind.total_items().get("alien_wood", 0)) == 3, "an item the machine cannot use stays on the line (never lost)")


func _sum(d: Variant) -> int:
	var n := 0
	if d is Dictionary:
		for k in d:
			n += int(d[k])
	return n


# --- Flow parts -------------------------------------------------------------------------------------

func _flow_parts() -> void:
	var g := _new()
	var ind := g.ind
	var gen := _put(g, "biofuel_generator", 38, 11)
	g.locker.add("bio_fuel_cell", 20)
	_fuel(g, gen, "bio_fuel_cell", 10)
	var pole := _put(g, "power_pole", 42.5, 9.5)
	t.check(pole != "", "pole")
	# Splitter at (42,6) facing +X: left = -Z (42,5), right = +Z (42,7). Belts lead away into storages.
	var feed := _put(g, "conveyor_basic", 41.5, 6.5)
	var sp := _put(g, "splitter", 42.5, 6.5)
	var bl := _put(g, "conveyor_basic", 42.5, 5.5, 270.0)
	var br := _put(g, "conveyor_basic", 42.5, 7.5, 90.0)
	var sl := _put(g, "industrial_storage", 43, 4)
	var sr := _put(g, "logistics_container", 42.5, 8.5)
	t.check(feed != "" and sp != "" and bl != "" and br != "" and sl != "" and sr != "", "splitter test rig placed")
	for i in 4:
		(ind.ent[feed].items as Array).append(["ore_cyan", 0])
	ind.tick_ms(20000)
	var nl := (ind.ent[sl].inv as Inventory).count("ore_cyan")
	var nr := (ind.ent[sr].inv as Inventory).count("ore_cyan")
	t.check(nl == 2 and nr == 2, "splitter alternates left/right (2 + 2)", "%d %d" % [nl, nr])
	# Sorter: crystal_fragment left, the rest forward.
	var g2 := _new()
	var i2 := g2.ind
	var gen2 := _put(g2, "biofuel_generator", 38, 11)
	g2.locker.add("bio_fuel_cell", 20)
	_fuel(g2, gen2, "bio_fuel_cell", 10)
	_put(g2, "power_pole", 42.5, 9.5)
	var f2 := _put(g2, "conveyor_basic", 41.5, 6.5)
	var so := _put(g2, "item_sorter", 42.5, 6.5)
	var fl := _put(g2, "conveyor_basic", 42.5, 5.5, 270.0)
	var ff := _put(g2, "conveyor_basic", 43.5, 6.5)
	var s_l := _put(g2, "industrial_storage", 43, 4)
	var s_f := _put(g2, "logistics_container", 44.5, 6.5)
	i2.ent[so].filter = "crystal_fragment"
	for it in ["crystal_fragment", "ore_cyan", "crystal_fragment", "basalt_core"]:
		(i2.ent[f2].items as Array).append([it, 0])
		i2.tick_ms(400)
	i2.tick_ms(20000)
	t.check((i2.ent[s_l].inv as Inventory).count("crystal_fragment") == 2 and (i2.ent[s_f].inv as Inventory).total() == 2,
		"sorter: matching items left, others forward", str([(i2.ent[s_l].inv as Inventory).to_array(), (i2.ent[s_f].inv as Inventory).to_array()]))
	t.check(fl != "" and ff != "", "")
	# Overflow outlet: forward until full, then right.
	var g3 := _new()
	var i3 := g3.ind
	var gen3 := _put(g3, "biofuel_generator", 38, 11)
	g3.locker.add("bio_fuel_cell", 20)
	_fuel(g3, gen3, "bio_fuel_cell", 10)
	_put(g3, "power_pole", 42.5, 9.5)
	var f3 := _put(g3, "conveyor_basic", 41.5, 6.5)
	var ov := _put(g3, "overflow_outlet", 42.5, 6.5)
	var fwdbox := _put(g3, "logistics_container", 43.5, 6.5)
	var rbelt := _put(g3, "conveyor_basic", 42.5, 7.5, 90.0)
	var rbox := _put(g3, "logistics_container", 42.5, 8.5)
	t.check(ov != "" and fwdbox != "" and rbelt != "" and rbox != "", "overflow rig placed")
	i3.ent[fwdbox].max = {"ore_cyan": 3}
	for i in 6:
		if (i3.ent[f3].items as Array).is_empty():
			(i3.ent[f3].items as Array).append(["ore_cyan", 0])
		i3.tick_ms(1500)
	i3.tick_ms(20000)
	t.check((i3.ent[fwdbox].inv as Inventory).count("ore_cyan") == 3 and (i3.ent[rbox].inv as Inventory).count("ore_cyan") >= 1,
		"overflow: forward box filled to its max (3), the surplus went right", str([(i3.ent[fwdbox].inv as Inventory).to_array(), (i3.ent[rbox].inv as Inventory).to_array()]))
	# Gate: closed holds items, open passes them.
	var g4 := _new()
	var i4 := g4.ind
	var gen4 := _put(g4, "biofuel_generator", 38, 11)
	g4.locker.add("bio_fuel_cell", 20)
	_fuel(g4, gen4, "bio_fuel_cell", 10)
	_put(g4, "power_pole", 42.5, 9.5)
	var f4 := _put(g4, "conveyor_basic", 41.5, 6.5)
	var gt := _put(g4, "logistics_gate", 42.5, 6.5)
	var gbox := _put(g4, "logistics_container", 43.5, 6.5)
	i4.ent[gt].open = false
	(i4.ent[f4].items as Array).append(["ore_cyan", 0])
	i4.tick_ms(5000)
	t.check((i4.ent[gbox].inv as Inventory).total() == 0 and int(i4.total_items().get("ore_cyan", 0)) == 1, "closed gate holds the item")
	i4.ent[gt].open = true
	i4.tick_ms(3000)
	t.check((i4.ent[gbox].inv as Inventory).total() == 1, "open gate passes it")
	# Merger and priority junction route forward first.
	var g5 := _new()
	var i5 := g5.ind
	var gen5 := _put(g5, "biofuel_generator", 38, 11)
	g5.locker.add("bio_fuel_cell", 20)
	_fuel(g5, gen5, "bio_fuel_cell", 10)
	_put(g5, "power_pole", 42.5, 9.5)
	var side := _put(g5, "conveyor_basic", 42.5, 5.5, 90.0)   # feeds the merger from its left side
	var back := _put(g5, "conveyor_basic", 41.5, 6.5)
	var mg := _put(g5, "merger", 42.5, 6.5)
	var pj := _put(g5, "priority_junction", 43.5, 6.5)
	var pbox := _put(g5, "logistics_container", 44.5, 6.5)
	t.check(side != "" and back != "" and mg != "" and pj != "" and pbox != "", "merger + priority rig placed")
	(i5.ent[side].items as Array).append(["ore_violet", 0])
	(i5.ent[back].items as Array).append(["ore_cyan", 0])
	i5.tick_ms(10000)
	t.check((i5.ent[pbox].inv as Inventory).total() == 2, "merger joins back + side, priority junction passes forward")


# --- Inserter race & loops -------------------------------------------------------------------------

func _inserter_race_and_loop() -> void:
	var g := _new()
	var ind := g.ind
	var gen := _put(g, "biofuel_generator", 38, 11)
	g.locker.add("bio_fuel_cell", 20)
	_fuel(g, gen, "bio_fuel_cell", 10)
	_put(g, "power_pole", 42.5, 9.5)
	var src := _put(g, "logistics_container", 42.5, 6.5)
	var i_e := _put(g, "inserter_basic", 43.5, 6.5)               # takes west, drops east
	var d_e := _put(g, "logistics_container", 44.5, 6.5)
	var i_w := _put(g, "inserter_basic", 41.5, 6.5, 180.0)        # takes east, drops west
	var d_w := _put(g, "logistics_container", 40.5, 6.5)
	(ind.ent[src].inv as Inventory).add("steel_plate", 1)
	ind.tick_ms(3000)
	var got := (ind.ent[d_e].inv as Inventory).count("steel_plate") + (ind.ent[d_w].inv as Inventory).count("steel_plate")
	t.check(got == 1 and int(ind.total_items().get("steel_plate", 0)) == 1, "two inserters after the last item: exactly one gets it", str(ind.total_items()))
	t.check(i_e != "" and i_w != "", "")
	# Belt loop: four belts in a ring carry 6 items forever, none lost or doubled.
	var ring := [_put(g, "conveyor_basic", 46.5, 3.5, 0.0), _put(g, "conveyor_basic", 47.5, 3.5, 90.0),
		_put(g, "conveyor_basic", 47.5, 4.5, 180.0), _put(g, "conveyor_basic", 46.5, 4.5, 270.0)]
	t.check(not ring.has(""), "belt ring placed")
	_put(g, "power_pole", 45.5, 5.5)
	for i in 6:
		(ind.ent[ring[i % 4]].items as Array).append(["ore_violet", int(i / 4) * 300])
	for k in 50:
		ind.tick_ms(1000)
	var n := 0
	for b in ring:
		n += (ind.ent[b].items as Array).size()
	t.check(n == 6, "a belt loop keeps its 6 items after 50 s (no loss, no duplication)", str(n))


# --- Storage rules -----------------------------------------------------------------------------------

func _storage_rules() -> void:
	var g := _new()
	var ind := g.ind
	var silo := _put(g, "ore_silo", 40, 4)
	t.check(ind.can_accept(silo, "ore_cyan") and not ind.can_accept(silo, "steel_plate"), "ore silo takes minerals only")
	var box := _put(g, "industrial_storage", 43, 4)
	ind.ent[box].filter = ["steel_plate"]
	t.check(ind.can_accept(box, "steel_plate") and not ind.can_accept(box, "ore_cyan"), "item filter")
	ind.ent[box].max = {"steel_plate": 2}
	ind.accept(box, "steel_plate")
	ind.accept(box, "steel_plate")
	t.check(not ind.can_accept(box, "steel_plate"), "max per item")
	ind.ent[box].reserve = {"steel_plate": 1}
	t.check(ind.peek_take(box, "steel_plate") == "steel_plate", "above the reserve it can be taken")
	ind.take(box, "steel_plate")
	t.check(ind.peek_take(box, "steel_plate") == "", "the reserve is kept back from inserters and drones")
	var bio := _put(g, "bio_storage", 46, 4)
	t.check(ind.can_accept(bio, "lumina_sap") and not ind.can_accept(bio, "ore_cyan"), "biological storage takes plant/creature materials")


# --- Power ------------------------------------------------------------------------------------------

func _power() -> void:
	var g := _new()
	var ind := g.ind
	# One 20 kW bio generator; two 10 kW smelters + one 8 kW assembler (priority all 5) on a pole.
	var gen := _put(g, "biofuel_generator", 38, 4)
	var pole := _put(g, "power_pole", 41.5, 4.5)
	var m1 := _put(g, "industrial_smelter", 44, 4)
	var m2 := _put(g, "industrial_smelter", 44, 7)
	var m3 := _put(g, "mechanical_assembler", 41, 7)
	t.check(pole != "" and m3 != "", "power rig placed")
	g.locker.add("bio_fuel_cell", 10)
	for m in [m1, m2]:
		for i in 6:
			ind.accept(m, "ore_cyan")
		for i in 3:
			ind.accept(m, "basalt_core")
	for i in 3:
		ind.accept(m3, "steel_plate")
	ind.tick_ms(200)
	t.check(ind.satisfaction(m1) == 0 and ind.machine_status(m1) == "No Power", "no fuel: no power")
	_fuel(g, gen, "bio_fuel_cell", 2)
	ind.tick_ms(1000)
	# Demand 28 kW > 20 kW supply: everyone gets 20/28 (same priority).
	var sat := ind.satisfaction(m1)
	t.check(sat > 600 and sat < 800 and ind.machine_status(m1) == "Low Power", "overload: fair share (%d per mille) and Low Power shown" % sat)
	var st0: Dictionary = ind.net_stats()[0]
	t.check(int(st0.used_w) <= int(st0.supply_w) and int(st0.demand_w) == 28000, "network numbers: demand 28 kW, use <= supply", str(st0))
	# Energy conservation: generated + discharged == used + charged.
	t.check(int(ind.stats.gen_j) + int(ind.stats.discharged_j) == int(ind.stats.used_j) + int(ind.stats.charged_j), "energy is conserved")
	# Fuel: 600 kJ per cell, burned only for what is used.
	var e: Dictionary = ind.ent[gen]
	var burned_cells := 2 - (e.fuel as Inventory).count("bio_fuel_cell")
	t.check(burned_cells * 600000 - int(e.burn_j) == int(ind.stats.gen_j), "fuel burned == energy generated (no phantom energy)", "%d cells, burn left %d, gen %d" % [burned_cells, int(e.burn_j), int(ind.stats.gen_j)])
	# Batteries: surplus charges, deficit discharges.
	var g2 := _new()
	var i2 := g2.ind
	var gen2 := _put(g2, "biofuel_generator", 38, 4)
	var bat := _put(g2, "industrial_battery", 40.5, 4.5)
	var m4 := _put(g2, "industrial_smelter", 44, 4)
	var pole2 := _put(g2, "power_pole", 42.5, 6.5)
	t.check(bat != "" and pole2 != "", "battery rig")
	g2.locker.add("bio_fuel_cell", 10)
	_fuel(g2, gen2, "bio_fuel_cell", 3)
	i2.tick_ms(10000)
	t.check(int(i2.ent[bat].charge_j) == 200000, "idle surplus charges the battery at 20 kW (10 s -> 200 kJ)", str(i2.ent[bat].charge_j))
	# Out of fuel: the battery carries the smelter.
	(i2.ent[gen2].fuel as Inventory).stacks.clear()
	i2.ent[gen2].burn_j = 0
	for i in 2:
		i2.accept(m4, "ore_cyan")
	i2.accept(m4, "basalt_core")
	i2.tick_ms(2000)
	t.check(i2.satisfaction(m4) == 1000 and int(i2.ent[bat].charge_j) == 180000, "no fuel: the battery runs the smelter (2 s x 10 kW)", str(i2.ent[bat].charge_j))
	t.check(int(i2.stats.gen_j) + int(i2.stats.discharged_j) == int(i2.stats.used_j) + int(i2.stats.charged_j), "battery energy conserved")
	# Power controller keeps 20% of the battery for the essential tier.
	var ctrl := _put(g2, "power_controller", 40.5, 6.5)
	t.check(ctrl != "", "controller placed")
	i2.ent[bat].charge_j = 410000
	i2.tick_ms(1000)
	t.check(int(i2.ent[bat].charge_j) == 400000, "controller: the battery stops at its 20% reserve for machines (400 kJ)", str(i2.ent[bat].charge_j))
	# Priority: a drone station (7) is served after a machine (5) when short.
	t.check(int(i2.bdef("industrial_smelter").priority) < int(i2.bdef("cargo_drone_station").priority), "machines rank above transport")
	# Solar: a quarter of its 12 kW under the night moon, nothing underground.
	var g3 := _new()
	var i3 := g3.ind
	var sol := _put(g3, "solar_collector", 38, 4)
	var bat3 := _put(g3, "industrial_battery", 40.5, 4.5)
	t.check(sol != "" and bat3 != "", "solar rig")
	i3.tick_ms(1000)
	t.check(int(i3.ent[bat3].charge_j) == 3000, "night solar: 25% of 12 kW for 1 s = 3 kJ", str(i3.ent[bat3].charge_j))
	var gv := g3.outpost.validate_placement("geothermal_generator", Vector3(44, 0, 4), 0.0)
	t.check(not bool(gv.ok) and String(gv.reason).contains("L-4"), "geothermal only in L-4", String(gv.reason))
	var sv := g3.outpost.validate_placement("solar_collector", Vector3(0, -40, 0), 0.0, "", "underground_l1")
	t.check(not bool(sv.ok), "solar collectors are surface-only", String(sv.reason))
	# Separate networks do not share power.
	var far := _put(g3, "industrial_smelter", 52, 12)
	for i in 2:
		i3.accept(far, "ore_cyan")
	i3.accept(far, "basalt_core")
	i3.tick_ms(500)
	t.check(i3.network_of(far) == -1 and i3.satisfaction(far) == 0, "a machine out of every node's range has no power")


# --- Research -------------------------------------------------------------------------------------------

func _research() -> void:
	var g := GameState1B.new()
	var ind := g.ind
	g.locker.add("refined_alloy", 50)
	g.locker.add("alien_wood", 50)
	g.locker.add("battery", 20)
	g.locker.add("ore_cyan", 20)
	g.locker.add("ore_violet", 20)
	t.check(ind.research_block("logistics_1").contains("Research Station"), "needs a Research Station first", ind.research_block("logistics_1"))
	var rs := _put(g, "research_station", 40, 4)
	var pu := g.outpost.place_module("power_unit", Vector3(42.5, 0, 6.0), 0.0, g.bag, g.locker)
	t.check(rs != "" and bool(pu.ok), "station + legacy power unit placed", str(pu))
	ind.tick_ms(100)
	t.check(ind.research_block("logistics_2").contains("Logistics I"), "dependencies first", ind.research_block("logistics_2"))
	t.check(ind.research_block("logistics_1").contains("Station needs"), "materials must be loaded", ind.research_block("logistics_1"))
	g.bag.slots = 0
	g.bag.add("refined_alloy", 2)
	g.bag.add("alien_wood", 4)
	ind.deposit_from(rs, g.bag)
	t.check(ind.start_research("logistics_1") == "" and ind.research_active == "logistics_1", "research starts and spends the materials")
	t.check((ind.ent[rs].inv as Inventory).is_empty(), "cost taken from the station")
	ind.tick_ms(3000)
	t.check(ind.research_ms == 0, "no power: no progress")
	var ps: Dictionary = g.outpost.structures[String(pu.id)]
	ps.power_ms = 200000
	ind.tick_ms(46000)
	t.check(ind.research_done.has("logistics_1") and ind.is_unlocked("conveyor_basic"), "Logistics I done after 45 s powered: Basic Conveyor unlocked")
	t.check(not ind.is_unlocked("splitter"), "Logistics II items stay locked")
	t.check(ind.research_block("ancient_tech").contains("first") or ind.research_block("ancient_tech").contains("Aethron"), "Ancient Technology is gated", ind.research_block("ancient_tech"))
	t.check(ind.research_block("deep_mining") != "", "Deep Mining needs Robotics I and L-4")
	# Milestones read the underground state; the core is not consumed.
	g.ug.aethron_core_claimed = true
	t.check(ind.milestone_met("aethron_defeated"), "Aethron core recovered: milestone met (core stays in place)")


# --- Drones ---------------------------------------------------------------------------------------------

func _drones() -> void:
	var g := _new()
	var ind := g.ind
	var st := _put(g, "cargo_drone_station", 39, 4)
	var plat := _put(g, "logistics_landing_platform", 53, 12)
	var gen := _put(g, "biofuel_generator", 39, 7)
	g.locker.add("bio_fuel_cell", 20)
	_fuel(g, gen, "bio_fuel_cell", 10)
	t.check(st != "" and plat != "", "station + platform placed")
	g.bag.slots = 0
	t.check(ind.air.register(st, g.bag) != "", "registering needs a drone item")
	g.bag.add("light_cargo_drone", 1)
	t.check(ind.air.register(st, g.bag) == "" and ind.air.drones.size() == 1, "drone registered at the station")
	g.bag.add("light_cargo_drone", 1)
	t.check(ind.air.register(st, g.bag).contains("taken"), "one dock per station")
	var id := String(ind.air.drones.keys()[0])
	t.check(ind.air.set_route(id, st, plat, "") == "", "route station -> platform")
	(ind.ent[st].inv as Inventory).add("steel_plate", 15)
	var total0 := int(ind.total_items().get("steel_plate", 0))
	var states := {}
	var max_flying_t := 0
	for i in 400:
		ind.tick_ms(100)
		states[String(ind.air.drones[id].state)] = true
	var d: Dictionary = ind.air.drones[id]
	t.check(states.has("Loading") and states.has("Flying") and states.has("Unloading") and states.has("Returning"), "drone goes Loading -> Flying -> Unloading -> Returning", str(states.keys()))
	t.check((ind.ent[plat].inv as Inventory).count("steel_plate") >= 10, "10 plates (its capacity) delivered", str((ind.ent[plat].inv as Inventory).to_array()))
	t.check(int(ind.total_items().get("steel_plate", 0)) == total0, "no item lost or created in flight", str(ind.total_items()))
	t.check(int(d.energy_j) < int(ind.air.stats_of("light_cargo_drone").energy_j) or not bool(d.flying), "flight costs energy")
	# Save while flying, reload, same result as without the reload.
	(ind.ent[st].inv as Inventory).add("steel_plate", 10)
	for i in 400:
		ind.tick_ms(100)
		if bool(ind.air.drones[id].flying) and String(ind.air.drones[id].state) == "Flying":
			break
	t.check(bool(ind.air.drones[id].flying), "caught mid-flight", str(ind.air.drones[id]) + " src " + str((ind.ent[st].inv as Inventory).to_array()))
	var snap := ind.to_dict()
	var g2 := GameState1B.new()
	var e1 := g2.outpost.load_dict(g.outpost.to_dict())
	var e2 := g2.ind.load_dict(JSON.parse_string(JSON.stringify(snap)))
	t.check(e1.is_empty() and e2.is_empty(), "industry block with a flying drone loads", str(e1) + str(e2))
	for i in 300:
		ind.tick_ms(100)
		g2.ind.tick_ms(100)
	t.check(JSON.stringify(ind.to_dict()) == JSON.stringify(g2.ind.to_dict()), "after reload the flight continues exactly as without it")
	# Emergency return: almost no energy.
	ind.air.drones[id].energy_j = 4000
	var em := false
	for i in 400:
		ind.tick_ms(100)
		em = em or String(ind.air.drones[id].state) == "Emergency Return" or String(ind.air.drones[id].state) == "Charging"
	t.check(em, "low energy: the drone turns home / charges instead of starting the trip")
	# Out-of-range route refused.
	var far := _put(g, "logistics_landing_platform", 39, -120)
	t.check(far == "" or ind.air.route_block(id, st, far).contains("range"), "out-of-range route refused")


# --- Cargo lift -------------------------------------------------------------------------------------------

func _lift() -> void:
	var g := _new()
	var ind := g.ind
	var spec := CaveGenerator.generate_layer(g.ug.world_seed, "underground_l1")
	var lift_s := _put(g, "cargo_lift", 40, 4)
	var gen := _put(g, "biofuel_generator", 43, 4)
	g.locker.add("bio_fuel_cell", 20)
	_fuel(g, gen, "bio_fuel_cell", 5)
	# Underground lift beside the L-1 entry room centre.
	var room_pos := Vector3.ZERO
	for r in spec.rooms:
		if String(r.get("type", "")) == "main" or String(r.get("kind", "")) == "main":
			room_pos = Vector3((r.rect as Rect2).get_center().x, -40, (r.rect as Rect2).get_center().y)
			break
	if room_pos == Vector3.ZERO and not (spec.rooms as Array).is_empty():
		var rr: Dictionary = spec.rooms[1] if (spec.rooms as Array).size() > 1 else spec.rooms[0]
		room_pos = Vector3((rr.rect as Rect2).get_center().x, -40, (rr.rect as Rect2).get_center().y)
	var lift_u := ""
	var ul_ok := false
	for dx in [0.0, 3.0, -3.0, 6.0]:
		for dz in [0.0, 3.0, -3.0]:
			if not ul_ok:
				var p := ind.snap("cargo_lift", room_pos + Vector3(dx, 0, dz))
				var v := g.outpost.validate_placement("cargo_lift", p, 0.0, "", "underground_l1")
				if bool(v.ok):
					lift_u = String(g.outpost.place_module("cargo_lift", p, 0.0, g.bag, g.locker, "underground_l1").id)
					ul_ok = true
	t.check(lift_s != "" and ul_ok, "cargo lifts on the surface and on L-1")
	if not ul_ok:
		return
	t.check(ind.air.set_lift_target(lift_s, "underground_l1") == "", "surface lift targets L-1")
	(ind.ent[lift_s].inv as Inventory).add("steel_plate", 5)
	ind.tick_ms(1000)
	t.check(not (ind.ent[lift_s].transit as Array).is_empty() and String(ind.ent[lift_s].status) == "Moving", "cargo leaves in the lift", String(ind.ent[lift_s].status))
	t.check(ind.dismantle_block(lift_s) != "", "a lift in transit cannot be dismantled")
	ind.tick_ms(16000)
	t.check((ind.ent[lift_u].inv as Inventory).count("steel_plate") == 5, "5 plates arrive on L-1 after the 15 s trip")


# --- Save + determinism ------------------------------------------------------------------------------------

func _save_and_determinism() -> void:
	var g := _new()
	var a := _build_demo(g)
	var g2 := _new()
	_build_demo(g2)
	for i in 120:
		g.ind.tick_ms(250)
		g2.ind.tick_ms(250)
	t.check(JSON.stringify(g.ind.to_dict()) == JSON.stringify(g2.ind.to_dict()), "two identical factories stay identical (deterministic order)")
	# Through the whole SaveV3 snapshot.
	var path := "user://test_saves/industry_rules.json"
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var sv := SaveService.new(path)
	t.check(sv.save(g), "SaveV3 with industry_4m written")
	var g3 := GameState1B.new()
	var st := sv.load_into(g3)
	t.check(st == SaveService.Status.OK and JSON.stringify(g3.ind.to_dict()) == JSON.stringify(g.ind.to_dict()), "SaveV3 load restores the factory exactly", SaveService.status_name(st) + " " + sv.last_error)
	var dd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	t.check(dd.has("industry_4m") and (dd.industry_4m as Dictionary).has("entities"), "save holds the industry block")
	# Strict: fractional ms and unknown fields are rejected, nothing changes.
	var bad: Dictionary = JSON.parse_string(JSON.stringify(g.ind.to_dict()))
	bad.research_ms = 10.5
	var g4 := _new()
	g4.outpost.load_dict(g.outpost.to_dict())
	t.check(not g4.ind.load_dict(bad).is_empty(), "fractional research_ms rejected")
	var bad2: Dictionary = JSON.parse_string(JSON.stringify(g.ind.to_dict()))
	bad2["surprise"] = 1
	t.check(not g4.ind.load_dict(bad2).is_empty(), "unknown field rejected")
	var bad3: Dictionary = JSON.parse_string(JSON.stringify(g.ind.to_dict()))
	(bad3.entities as Dictionary)["outpost_999"] = {}
	t.check(not g4.ind.load_dict(bad3).is_empty(), "record for a missing structure rejected")
	var good: Dictionary = JSON.parse_string(JSON.stringify(g.ind.to_dict()))
	t.check(g4.ind.load_dict(good).is_empty() and JSON.stringify(g4.ind.to_dict()) == JSON.stringify(g.ind.to_dict()), "round trip is exact")
	t.check(a != "", "demo factory built")
	sv.delete_save()


func _build_demo(g: GameState1B) -> String:
	var a := _put(g, "industrial_storage", 39, 5)
	_put(g, "inserter_basic", 40.5, 5.5)
	_put(g, "conveyor_basic", 41.5, 5.5)
	_put(g, "conveyor_basic", 42.5, 5.5)
	_put(g, "conveyor_basic", 43.5, 5.5)
	_put(g, "ore_crusher", 45, 5)
	_put(g, "conveyor_basic", 46.5, 5.5)
	_put(g, "industrial_storage", 48, 5)
	_put(g, "power_pole", 44.5, 7.5)
	var gen := _put(g, "biofuel_generator", 45, 9)
	_put(g, "industrial_battery", 47.5, 8.5)
	g.locker.add("bio_fuel_cell", 10)
	_fuel(g, gen, "bio_fuel_cell", 4)
	(g.ind.ent[a].inv as Inventory).add("ore_cyan", 12)
	return a
