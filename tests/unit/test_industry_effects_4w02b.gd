extends RefCounted
## Phase 4W-02B: the four Guardian industry upgrades act on the real factory simulation.
## Each one is a permanent unlock (crafted once in the Guardian Arsenal, never equipped or removed); the bonus is read
## live from `guardian4r.crafted_tech`, so nothing about it is stored in the industry save block and nothing can stack.

var t


func run(runner) -> void:
	t = runner
	_bio_reactor()
	_crystal_amplifier()
	_capacitor_array()
	_cooling_module()


# --- helpers -----------------------------------------------------------------------------------

func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 600
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "crystal_processor", "thermal_ceramic", "industrial_bearing",
			"fuel_catalyst", "cavern_prism", "crystal_fragment", "ore_cyan", "reinforced_glass", "alien_wood",
			"advanced_composite", "void_alloy", "transport_container", "drone_component", "ancient_tech_module",
			"fiber_weave", "bio_polymer", "thermal_crystal", "ore_violet"]:
		gs.locker.add(iid, 50)
	return gs


## Craft through the real rule (attunement + material cost), the way the Guardian Arsenal screen does.
func _craft(gs: GameState1B, rid: String) -> void:
	var r: Dictionary = gs.guardian4r.recipe_def(rid)
	gs.guardian4r.attuned[String(r.guardian)] = true
	for iid in r.cost:
		gs.locker.add(String(iid), int(r.cost[iid]))
	var res: Dictionary = gs.guardian4r.craft_guardian_item(rid, gs.bag, gs.locker)
	t.check(bool(res.ok), "4W-02B: craft %s" % rid, String(res.get("reason", "")))


func _put(gs: GameState1B, mid: String, x: float, z: float) -> String:
	var p := gs.ind.snap(mid, Vector3(x, 0.0, z))
	var r := gs.outpost.place_module(mid, p, 0.0, gs.bag, gs.locker, "surface", 0)
	t.check(bool(r.ok), "4W-02B: place %s at (%.1f, %.1f)" % [mid, x, z], String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))


func _snap(gs: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/industry_effects_4w02b.json").snapshot(gs)))


func _reload(gs: GameState1B, label: String) -> GameState1B:
	var g := GameState1B.new(ContentDB.load_default())
	var errs := g.load_dict(_snap(gs))
	t.check(errs.is_empty(), "4W-02B: %s reloads" % label, ", ".join(errs))
	return g


func _balanced(gs: GameState1B) -> bool:
	var s: Dictionary = gs.ind.stats
	return int(s.gen_j) + int(s.discharged_j) == int(s.used_j) + int(s.charged_j)


## Energy a fuel generator took out of its fuel: whole units burned minus what is still unspent in the firebox.
func _fuel_spent_j(gs: GameState1B, gen: String, item: String, loaded: int) -> int:
	var mid := String(gs.outpost.structures[gen].module_id)
	var per := int(gs.ind.bdef(mid).fuel[item])
	var left: int = (gs.ind.ent[gen].fuel as Inventory).count(item)
	return (loaded - left) * per - int(gs.ind.ent[gen].burn_j)


## A fuel generator feeding a 60 kW High-Capacity Energy Cell (so the cell never limits the generator).
func _rig(gen_id: String, item: String, loaded: int, craft_id := "") -> Dictionary:
	var gs := _fresh()
	if craft_id != "":
		_craft(gs, craft_id)
	var gen := _put(gs, gen_id, 39.0, 5.0)
	var cell := _put(gs, "high_cap_energy_cell", 42.0, 5.0)
	for _i in loaded:
		gs.ind.accept(gen, item)
	return {"gs": gs, "gen": gen, "cell": cell}


# --- 1. Advanced Bio Reactor Core: +25 % Bio-Fuel Generator output ------------------------------

func _bio_reactor() -> void:
	var base := _rig("biofuel_generator", "bio_fuel_cell", 2)
	var gs: GameState1B = base.gs
	gs.ind.tick_ms(1000)
	t.check(int(gs.ind.ent[base.cell].charge_j) == 20000, "4W-02B bio: without the core 20 kW -> 20000 J/s",
		"got %d" % int(gs.ind.ent[base.cell].charge_j))
	# Crafting in a running factory takes effect on the next step.
	_craft(gs, "advanced_bio_reactor")
	gs.ind.tick_ms(1000)
	t.check(int(gs.ind.ent[base.cell].charge_j) == 45000, "4W-02B bio: crafted mid-run, the next second makes 25000 J",
		"got %d" % int(gs.ind.ent[base.cell].charge_j))
	t.check(int(gs.ind.ent[base.gen].out_w) == 25000, "4W-02B bio: generator reports 25 kW", "got %d" % int(gs.ind.ent[base.gen].out_w))
	t.check(_balanced(gs) and _fuel_spent_j(gs, base.gen, "bio_fuel_cell", 2) == int(gs.ind.stats.gen_j),
		"4W-02B bio: every generated joule came out of fuel (no free energy)",
		"fuel %d gen %d" % [_fuel_spent_j(gs, base.gen, "bio_fuel_cell", 2), int(gs.ind.stats.gen_j)])
	# Run dry: total energy per fuel cell is unchanged, only the rate is higher; then the generator stops.
	gs.ind.tick_ms(60000)
	t.check(int(gs.ind.stats.gen_j) == 1200000 and int(gs.ind.ent[base.cell].charge_j) == 1200000 and int(gs.ind.ent[base.gen].out_w) == 0,
		"4W-02B bio: 2 fuel cells still give exactly 1200000 J, then output stops", "gen %d" % int(gs.ind.stats.gen_j))
	var g2 := _reload(_reload(gs, "bio factory"), "bio factory twice")
	g2.ind.ent[base.gen].fuel.add("bio_fuel_cell", 1)
	g2.ind.tick_ms(1000)
	t.check(int(g2.ind.ent[base.gen].out_w) == 25000, "4W-02B bio: still 25 kW (not stacked) after two loads",
		"got %d" % int(g2.ind.ent[base.gen].out_w))
	# Only the Bio-Fuel Generator: the crystal generators keep their rating.
	var other := _rig("crystal_resonance_gen", "cavern_prism", 1, "advanced_bio_reactor")
	(other.gs as GameState1B).ind.tick_ms(1000)
	t.check(int(other.gs.ind.ent[other.cell].charge_j) == 60000, "4W-02B bio: Crystal Resonance Generator unaffected",
		"got %d" % int(other.gs.ind.ent[other.cell].charge_j))


# --- 2. Crystal Grid Amplifier: +25 % Crystal Resonance Generator output ------------------------

func _crystal_amplifier() -> void:
	# The cell charges at 60 kW at most, so the boosted 75 kW is measured with two cells.
	var base := _rig("crystal_resonance_gen", "cavern_prism", 2)
	var gs: GameState1B = base.gs
	var cell2 := _put(gs, "high_cap_energy_cell", 42.0, 8.0)
	var stored := func() -> int: return int(gs.ind.ent[base.cell].charge_j) + int(gs.ind.ent[cell2].charge_j)
	gs.ind.tick_ms(1000)
	t.check(stored.call() == 60000, "4W-02B crystal: without the amplifier 60 kW", "got %d" % stored.call())
	_craft(gs, "crystal_power_upgrade")
	gs.ind.tick_ms(1000)
	t.check(stored.call() == 135000, "4W-02B crystal: with the amplifier the next second makes 75000 J", "got %d" % stored.call())
	t.check(int(gs.ind.ent[base.gen].out_w) == 75000, "4W-02B crystal: generator reports 75 kW", "got %d" % int(gs.ind.ent[base.gen].out_w))
	t.check(_balanced(gs) and _fuel_spent_j(gs, base.gen, "cavern_prism", 2) == int(gs.ind.stats.gen_j),
		"4W-02B crystal: every generated joule came out of fuel")
	gs.ind.tick_ms(60000)
	t.check(int(gs.ind.stats.gen_j) == 2400000, "4W-02B crystal: 2 prisms still give exactly 2400000 J",
		"gen %d" % int(gs.ind.stats.gen_j))
	var g2 := _reload(_reload(gs, "crystal factory"), "crystal factory twice")
	g2.ind.ent[base.gen].fuel.add("cavern_prism", 1)
	g2.ind.tick_ms(1000)
	t.check(int(g2.ind.ent[base.gen].out_w) == 75000, "4W-02B crystal: still 75 kW after two loads",
		"got %d" % int(g2.ind.ent[base.gen].out_w))
	# The 4M "Crystal Energy Generator" is a different building and keeps its 30 kW; so does the Bio-Fuel Generator.
	var old := _rig("crystal_generator", "crystal_fragment", 2, "crystal_power_upgrade")
	(old.gs as GameState1B).ind.tick_ms(1000)
	t.check(int(old.gs.ind.ent[old.gen].out_w) == 30000, "4W-02B crystal: Crystal Energy Generator (4M) unaffected",
		"got %d" % int(old.gs.ind.ent[old.gen].out_w))
	var bio := _rig("biofuel_generator", "bio_fuel_cell", 1, "crystal_power_upgrade")
	(bio.gs as GameState1B).ind.tick_ms(1000)
	t.check(int(bio.gs.ind.ent[bio.gen].out_w) == 20000, "4W-02B crystal: Bio-Fuel Generator unaffected",
		"got %d" % int(bio.gs.ind.ent[bio.gen].out_w))


# --- 3. Resonant Capacitor Array: +25 % capacity on every industrial battery --------------------

func _capacitor_array() -> void:
	var caps := {"industrial_battery": 2000000, "small_battery_bank": 1000000, "industrial_battery_bank": 5000000,
		"high_cap_energy_cell": 10000000, "emergency_backup_unit": 3000000}
	var plain := _fresh()
	var boosted := _fresh()
	_craft(boosted, "advanced_energy_storage")
	var x := 39.0
	for mid in caps:
		var a := _put(plain, mid, x, 5.0)
		var b := _put(boosted, mid, x, 5.0)
		t.check(plain.ind.battery_cap(a) == int(caps[mid]) and boosted.ind.battery_cap(b) == int(caps[mid]) * 125 / 100,
			"4W-02B battery: %s %d -> %d J" % [mid, int(caps[mid]), int(caps[mid]) * 125 / 100],
			"got %d / %d" % [plain.ind.battery_cap(a), boosted.ind.battery_cap(b)])
		x += 3.0

	var base := _rig("biofuel_generator", "bio_fuel_cell", 4)
	var gs: GameState1B = base.gs
	var cell: String = base.cell
	gs.ind.ent[cell].charge_j = 9999000
	gs.ind.tick_ms(1000)
	t.check(int(gs.ind.ent[cell].charge_j) == 10000000, "4W-02B battery: without the array a full cell stops at 10000000 J",
		"got %d" % int(gs.ind.ent[cell].charge_j))
	var gen_j := int(gs.ind.stats.gen_j)
	_craft(gs, "advanced_energy_storage")
	t.check(int(gs.ind.ent[cell].charge_j) == 10000000, "4W-02B battery: crafting adds room, never charge")
	gs.ind.tick_ms(1000)
	t.check(int(gs.ind.ent[cell].charge_j) == 10020000 and int(gs.ind.stats.gen_j) == gen_j + 20000,
		"4W-02B battery: the extra room is filled only by generated energy", "got %d" % int(gs.ind.ent[cell].charge_j))
	t.check(int(gs.ind.net_stats()[0].battery_cap_j) == 12500000, "4W-02B battery: network panel reports 12500 kJ",
		"got %d" % int(gs.ind.net_stats()[0].battery_cap_j))
	# A save holding more than the base capacity must load: the unlock is read before the factory block is validated.
	var g2 := _reload(gs, "battery above base capacity")
	g2 = _reload(g2, "battery above base capacity twice")
	t.check(int(g2.ind.ent[cell].charge_j) == 10020000 and g2.ind.battery_cap(cell) == 12500000,
		"4W-02B battery: charge kept, capacity not stacked", "got %d / %d" % [int(g2.ind.ent[cell].charge_j), g2.ind.battery_cap(cell)])
	# Loading in place (the game's Load) keeps the bonus wired to the restored state.
	var snap := _snap(g2)
	t.check(g2.load_dict(snap).is_empty() and g2.ind.battery_cap(cell) == 12500000, "4W-02B battery: in-place load keeps the bonus")
	g2.ind.ent[cell].charge_j = 12490000
	g2.ind.tick_ms(2000)
	t.check(int(g2.ind.ent[cell].charge_j) == 12500000, "4W-02B battery: a full boosted cell stops at 12500000 J",
		"got %d" % int(g2.ind.ent[cell].charge_j))
	# Without the unlock in the file the same charge is still refused, and a fresh game has the base capacity again.
	var bad := _snap(g2)
	bad.guardians_4r.crafted_tech.erase("advanced_energy_storage")
	var errs := GameState1B.new(g2.db).load_dict(bad)
	t.check(", ".join(errs).contains("charge over capacity"), "4W-02B battery: over-capacity charge without the unlock is rejected", ", ".join(errs))
	g2.reset_new_game()
	var fresh_cell := _put_after_reset(g2, "high_cap_energy_cell")
	t.check(g2.ind.battery_cap(fresh_cell) == 10000000, "4W-02B battery: a new game starts at base capacity",
		"got %d" % g2.ind.battery_cap(fresh_cell))
	# Discharge out of the extra room, then run empty.
	var dry := _rig("biofuel_generator", "bio_fuel_cell", 0, "advanced_energy_storage")
	var d: GameState1B = dry.gs
	var sm := _put(d, "industrial_smelter", 45.0, 5.0)
	d.ind.ent[dry.cell].charge_j = 12500000
	d.ind.accept(sm, "ore_cyan")
	d.ind.accept(sm, "ore_cyan")
	d.ind.accept(sm, "basalt_core")
	d.ind.set_recipe(sm, "smelt_alloy")
	d.ind.tick_ms(3000)
	t.check(int(d.ind.ent[dry.cell].charge_j) == 12500000 - int(d.ind.stats.discharged_j) and int(d.ind.stats.discharged_j) > 0,
		"4W-02B battery: discharge leaves the boosted store exactly", "got %d" % int(d.ind.ent[dry.cell].charge_j))
	d.ind.ent[dry.cell].charge_j = 0
	var used := int(d.ind.stats.used_j)
	d.ind.tick_ms(1000)
	t.check(int(d.ind.stats.used_j) == used and String(d.ind.ent[sm].status) == "No Power",
		"4W-02B battery: empty boosted battery powers nothing", String(d.ind.ent[sm].status))


func _put_after_reset(gs: GameState1B, mid: String) -> String:
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 600
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "copper_conductor", "electronic_circuit",
			"precision_circuit", "motor_unit", "battery", "energy_capacitor", "aerospace_alloy", "crystal_processor",
			"thermal_ceramic", "industrial_bearing", "cavern_prism", "treated_timber", "reinforced_glass"]:
		gs.locker.add(iid, 50)
	return _put(gs, mid, 39.0, 5.0)


# --- 4. Cryo-Abyssal Machine Cooler: +15 % processing speed on smelters and fabricators ----------

const COOLED := ["industrial_smelter", "circuit_fabricator", "composite_fabricator", "ancient_tech_fabricator"]
const UNCOOLED := ["ore_crusher", "mechanical_assembler", "component_workbench", "bio_polymer_processor",
	"industrial_refinery", "advanced_assembler"]


func _load_inputs(gs: GameState1B, sid: String, cycles: int) -> void:
	var r: Dictionary = gs.ind.recipe(String(gs.ind.ent[sid].recipe))
	for iid in r.inputs:
		for _i in int(r.inputs[iid]) * cycles:
			gs.ind.accept(sid, String(iid))


## One machine on a High-Capacity Energy Cell holding `charge` joules.
func _line(mid: String, cooled: bool, cycles := 1, charge := 5000000) -> Dictionary:
	var gs := _fresh()
	if cooled:
		_craft(gs, "industrial_cooling_module")
	var cell := _put(gs, "high_cap_energy_cell", 39.0, 5.0)
	var m := _put(gs, mid, 42.0, 5.0)
	gs.ind.ent[cell].charge_j = charge
	_load_inputs(gs, m, cycles)
	return {"gs": gs, "m": m, "cell": cell}


func _steps_to_finish(gs: GameState1B, m: String, limit := 2000) -> int:
	var done := int(gs.ind.ent[m].crafted)
	for i in limit:
		gs.ind.tick_ms(100)
		if int(gs.ind.ent[m].crafted) > done:
			return i + 1
	return -1


func _outputs_match(gs: GameState1B, m: String, cycles: int) -> bool:
	var r: Dictionary = gs.ind.recipe(String(gs.ind.ent[m].recipe))
	var e: Dictionary = gs.ind.ent[m]
	for iid in r.outputs:
		if int(e.outb.get(iid, 0)) != int(r.outputs[iid]) * cycles:
			return false
	return (e.inb as Dictionary).is_empty()


func _cooling_module() -> void:
	for mid in COOLED + UNCOOLED:
		var base := _line(mid, false)
		var cool := _line(mid, true)
		var ms := int(base.gs.ind.recipe(String(base.gs.ind.ent[base.m].recipe)).ms)
		var rate := 115 if mid in COOLED else 100
		var a := _steps_to_finish(base.gs, base.m)
		var b := _steps_to_finish(cool.gs, cool.m)
		t.check(a == ceili(ms / 100.0) and b == ceili(ms / float(rate)),
			"4W-02B cooling: %s %d -> %d steps" % [mid, ceili(ms / 100.0), ceili(ms / float(rate))], "got %d / %d" % [a, b])
		t.check(_outputs_match(base.gs, base.m, 1) and _outputs_match(cool.gs, cool.m, 1),
			"4W-02B cooling: %s uses and makes exactly one recipe either way" % mid)
		var power := int(base.gs.ind.power_w(base.m))
		t.check(int(base.gs.ind.stats.used_j) == a * power / 10 and int(cool.gs.ind.stats.used_j) == b * power / 10
			and _balanced(cool.gs), "4W-02B cooling: %s draws its normal power for fewer steps" % mid,
			"used %d / %d" % [int(base.gs.ind.stats.used_j), int(cool.gs.ind.stats.used_j)])

	# Two machines, many cycles: nothing extra comes out, and the faster line stops when its inputs do.
	var two := _line("industrial_smelter", true, 3)
	var gs: GameState1B = two.gs
	_put(gs, "power_distributor", 43.5, 8.0)
	var m2 := _put(gs, "industrial_smelter", 46.0, 5.0)
	t.check(gs.ind.network_of(m2) == gs.ind.network_of(two.m) and gs.ind.network_of(m2) >= 0, "4W-02B cooling: both smelters on one network")
	_load_inputs(gs, m2, 3)
	gs.ind.tick_ms(40000)
	t.check(_outputs_match(gs, two.m, 3) and _outputs_match(gs, m2, 3) and int(gs.ind.stats.crafted) == 6,
		"4W-02B cooling: two smelters make 3 + 3 plates from exactly 3 + 3 batches", "crafted %d" % int(gs.ind.stats.crafted))
	t.check(String(gs.ind.ent[two.m].status) == "Waiting for Input" and int(gs.ind.stats.used_j) == 2 * 3 * 70 * 1000 and _balanced(gs),
		"4W-02B cooling: idle smelters draw nothing", "used %d" % int(gs.ind.stats.used_j))

	# Crafting again is refused and the speed stays 1.15x; the unlock also applies to a cycle already running.
	var mid_run := _line("industrial_smelter", false, 2)
	var g: GameState1B = mid_run.gs
	g.ind.tick_ms(4000)
	var p0 := int(g.ind.ent[mid_run.m].progress_ms)
	_craft(g, "industrial_cooling_module")
	t.check(not bool(g.guardian4r.craft_guardian_item("industrial_cooling_module", g.bag, g.locker).ok),
		"4W-02B cooling: cannot be crafted twice")
	g.ind.tick_ms(100)
	t.check(p0 == 4000 and int(g.ind.ent[mid_run.m].progress_ms) == 4115, "4W-02B cooling: running cycle speeds up, progress kept",
		"%d -> %d" % [p0, int(g.ind.ent[mid_run.m].progress_ms)])

	# Full output, missing inputs, zero power, no network: nothing moves and nothing is consumed.
	var full := _line("industrial_smelter", true)
	full.gs.ind.ent[full.m].outb["refined_alloy"] = 12
	var inb: Dictionary = full.gs.ind.ent[full.m].inb.duplicate()
	full.gs.ind.tick_ms(10000)
	t.check(String(full.gs.ind.ent[full.m].status) == "Output Full" and full.gs.ind.ent[full.m].inb == inb
		and int(full.gs.ind.stats.used_j) == 0, "4W-02B cooling: full output buffer holds the line")
	var empty := _line("industrial_smelter", true, 0)
	empty.gs.ind.tick_ms(10000)
	t.check(String(empty.gs.ind.ent[empty.m].status) == "Waiting for Input" and int(empty.gs.ind.stats.used_j) == 0,
		"4W-02B cooling: missing materials make nothing")
	var dark := _line("industrial_smelter", true, 1, 0)
	dark.gs.ind.tick_ms(10000)
	t.check(String(dark.gs.ind.ent[dark.m].status) == "No Power" and int(dark.gs.ind.ent[dark.m].progress_ms) == 0
		and dark.gs.ind.ent[dark.m].inb == inb, "4W-02B cooling: zero power consumes nothing")
	var lone := _fresh()
	_craft(lone, "industrial_cooling_module")
	var ls := _put(lone, "industrial_smelter", 52.0, 5.0)
	_load_inputs(lone, ls, 1)
	lone.ind.tick_ms(10000)
	t.check(lone.ind.network_of(ls) == -1 and String(lone.ind.ent[ls].status) == "No Power" and lone.ind.ent[ls].inb == inb,
		"4W-02B cooling: a machine off the grid stays unpowered")

	# Not enough power: 20 kW for three smelters is 666 per mille, and the cooler scales that share.
	var low := _rig("biofuel_generator", "bio_fuel_cell", 5, "industrial_cooling_module")
	var lg: GameState1B = low.gs
	lg.ind.ent[low.cell].charge_j = 0
	var sms: Array = []
	_put(lg, "power_distributor", 43.5, 8.0)
	for i in 3:
		sms.append(_put(lg, "industrial_smelter", 45.0 + i * 3.0, 5.0))
		t.check(lg.ind.network_of(sms[i]) == lg.ind.network_of(low.gen) and lg.ind.network_of(low.gen) >= 0,
			"4W-02B cooling: smelter %d on the generator's network" % i)
	for s in sms:
		_load_inputs(lg, s, 1)
	lg.ind.tick_ms(1000)
	t.check(String(lg.ind.ent[sms[0]].status) == "Low Power" and int(lg.ind.ent[sms[0]].progress_ms) == 760 and _balanced(lg),
		"4W-02B cooling: low power progresses 76 ms per step (66 x 1.15)",
		"%s %d" % [String(lg.ind.ent[sms[0]].status), int(lg.ind.ent[sms[0]].progress_ms)])
	# Generator stops: the line stops with it and keeps its progress.
	lg.ind.ent[low.gen].on = false
	var held := int(lg.ind.ent[sms[0]].progress_ms)
	lg.ind.tick_ms(5000)
	t.check(int(lg.ind.ent[sms[0]].progress_ms) == held and String(lg.ind.ent[sms[0]].status) == "No Power" and _balanced(lg),
		"4W-02B cooling: a stopped generator pauses the cycle", "got %d" % int(lg.ind.ent[sms[0]].progress_ms))

	# Underground, off the home planet, and long frames.
	var deep := _fresh()
	_craft(deep, "industrial_cooling_module")
	var cell_u := _put_layer(deep, "high_cap_energy_cell", -4.0, -5.0)
	var sm_u := _put_layer(deep, "industrial_smelter", -1.0, -5.0)
	_put_layer(deep, "power_pole", 0.5, -6.5)
	t.check(deep.ind.network_of(sm_u) == deep.ind.network_of(cell_u) and deep.ind.network_of(cell_u) >= 0,
		"4W-02B cooling: underground smelter is powered")
	deep.ind.ent[cell_u].charge_j = 1000000
	_load_inputs(deep, sm_u, 1)
	deep.ind.tick(10.0, false)
	t.check(int(deep.ind.ent[sm_u].progress_ms) == 0, "4W-02B cooling: no progress away from the home planet")
	t.check(_steps_to_finish(deep, sm_u) == 70 and _outputs_match(deep, sm_u, 1), "4W-02B cooling: underground smelter is cooled too")


func _put_layer(gs: GameState1B, mid: String, x: float, z: float) -> String:
	var p := gs.ind.snap(mid, Vector3(x, CaveGenerator.layer_y("underground_l1"), z))
	var r := gs.outpost.place_module(mid, p, 0.0, gs.bag, gs.locker, "underground_l1", 0)
	t.check(bool(r.ok), "4W-02B: place %s underground" % mid, String(r.get("reason", "")))
	gs.ind.refresh()
	return String(r.get("id", ""))
