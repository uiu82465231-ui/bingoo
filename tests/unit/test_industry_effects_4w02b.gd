extends RefCounted
## Phase 4W-02B: the four Guardian industry upgrades act on the real factory simulation.
## Each one is a permanent unlock (crafted once in the Guardian Arsenal, never equipped or removed); the bonus is read
## live from `guardian4r.crafted_tech`, so nothing about it is stored in the industry save block and nothing can stack.

var t


func run(runner) -> void:
	t = runner
	_bio_reactor()


# --- helpers -----------------------------------------------------------------------------------

func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for n in gs.ind.research_nodes():
		gs.ind.research_done[String(n.id)] = true
	gs.locker.slots = 240
	for iid in ["steel_plate", "refined_alloy", "basalt_core", "mechanical_gear", "treated_timber",
			"copper_conductor", "electronic_circuit", "precision_circuit", "motor_unit", "battery",
			"energy_capacitor", "aerospace_alloy", "crystal_processor", "thermal_ceramic", "industrial_bearing",
			"fuel_catalyst", "cavern_prism", "crystal_fragment", "ore_cyan", "reinforced_glass", "alien_wood"]:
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
