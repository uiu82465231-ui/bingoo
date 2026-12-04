extends RefCounted
## Phase 4M factory layouts for stress runs, the benchmark and QA (rules layer only).
## A "line" is: storage -> inserter -> 3 belts -> Ore Crusher -> belt -> storage,
## with a pole, a Bio-Fuel Generator and a battery (13 buildings, 10 x 5 m).
## build(g, lines) places as many lines as fit on free surface ground, in a
## fixed scan order (deterministic), unlocking all research first (a fixture,
## not a play route). Costs are paid from the locker, which is filled first.

const LINE := [
	["industrial_storage", 0.0, 0.0],
	["inserter_basic", 1.5, 0.5],
	["conveyor_basic", 2.5, 0.5],
	["conveyor_basic", 3.5, 0.5],
	["conveyor_basic", 4.5, 0.5],
	["ore_crusher", 6.0, 0.0],
	["conveyor_basic", 7.5, 0.5],
	["industrial_storage", 9.0, 0.0],
	["power_pole", 5.5, 2.5],
	["biofuel_generator", 6.0, 4.0],
	["industrial_battery", 8.5, 3.5],
]

const SIZES := {"small": 1, "medium": 8, "large": 24}


static func unlock_all(g: GameState1B) -> void:
	for n in g.ind.research_nodes():
		g.ind.research_done[String(n.id)] = true


## Returns [{src, dst, gen, crusher}] for each line placed.
static func build(g: GameState1B, lines: int, center := Vector3(10, 0, -24), span := 70) -> Array:
	unlock_all(g)
	var I := g.ind
	var op := g.outpost
	g.locker.slots = maxi(g.locker.slots, 64)
	var out: Array = []
	var z := -span
	while z <= span and out.size() < lines:
		var x := -span
		while x <= span and out.size() < lines:
			var o := center + Vector3(x, 0, z)
			var ok := true
			for e in LINE:
				var p := I.snap(String(e[0]), o + Vector3(float(e[1]), 0, float(e[2])))
				if not bool(op.validate_placement(String(e[0]), p, 0.0).ok):
					ok = false
					break
			if ok:
				var ids := {}
				for e in LINE:
					var mid := String(e[0])
					for k in op.module_def(mid).get("cost", {}):
						g.locker.add(String(k), int(op.module_def(mid).cost[k]))
					var p2 := I.snap(mid, o + Vector3(float(e[1]), 0, float(e[2])))
					var r := op.place_module(mid, p2, 0.0, g.bag, g.locker, "surface")
					if not bool(r.ok):
						ok = false
						break
					ids["%s@%s" % [mid, str(e[1])]] = String(r.id)
				I.refresh()
				if ok:
					out.append({"src": ids["industrial_storage@0.0"], "dst": ids["industrial_storage@9.0"],
						"gen": ids["biofuel_generator@6.0"], "crusher": ids["ore_crusher@6.0"]})
			x += 12
		z += 7
	return out


## Top up a line: ore into the source storage and fuel into the generator (bounded by free room).
static func feed(g: GameState1B, line: Dictionary, ore: int, fuel: int) -> Dictionary:
	var I := g.ind
	var added := {"ore_cyan": 0, "bio_fuel_cell": 0}
	var inv: Inventory = I.ent[line.src].inv
	added.ore_cyan = ore - inv.add("ore_cyan", ore)
	for i in fuel:
		if I.accept(String(line.gen), "bio_fuel_cell"):
			added.bio_fuel_cell += 1
	return added
