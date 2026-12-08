extends SceneTree
## Phase 4V V9 starter-bag evaluation. Runs the early-route pickup stream (first planet, ship -> north clearing
## -> River Glade -> Lookout survey -> workbench harvest -> drone hollow -> first Frontier band -> Brood nest)
## through the real Inventory rules (real max_stack, consumables kept in the bag, everything else deposited at
## the ship) for several bag sizes.
##
## A "natural return" is a planned visit to the ship (end of each leg). A "forced return" happens when a pickup
## does not fit: the explorer walks back, deposits and comes back (the cost the player feels).
## Usage: godot --headless --path . -s res://tools/qa/bag_eval_4v.gd [-- 3 5 6 8]

## [leg name, [[item, amount], ...]] in pickup order. Amounts follow the node yields in content_1b / tuning_1b.
const ROUTE := [
	["Trip 1: north clearing", [["ore_cyan", 2], ["fruit_forest", 1], ["ore_cyan", 2], ["ore_violet", 1], ["ore_violet", 1]]],
	["River Glade", [["water_clean", 1], ["fruit_forest", 2], ["alien_wood", 2], ["survey_part", 1], ["water_clean", 1], ["trail_ration", 1]]],
	["Lookout survey", [["survey_part", 1], ["battery", 1], ["ore_cyan", 2], ["survey_part", 1], ["alien_wood", 2]]],
	["Workbench harvest loop", [["alien_wood", 3], ["bio_filament", 2], ["lumina_sap", 1], ["bio_filament", 2], ["fruit_forest", 1], ["lumina_sap", 1]]],
	["Drone hollow + quarry", [["ore_cyan", 3], ["basalt_core", 1], ["ore_violet", 1], ["battery", 1]]],
	["First Frontier band", [["alien_wood", 2], ["wetland_pollen", 2], ["fruit_forest", 1], ["aqua_crystal", 1], ["wetland_pollen", 1],
		["basalt_core", 1], ["bio_filament", 2], ["aqua_crystal", 1], ["water_clean", 1]]],
	["Brood nest", [["egg_shard", 2], ["ore_violet", 1], ["egg_ember", 1], ["egg_shard", 1]]],
]
const KEEP_KINDS := ["consumable", "tool"]


func _init() -> void:
	var sizes := [3, 5, 6, 8]
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		sizes = []
		for a in args:
			sizes.append(int(a))
	var db := ContentDB.load_default()
	print("bag | pickups | forced returns | worst leg (forced) | max distinct items carried | full-bag pickups")
	for n in sizes:
		var r := evaluate(db, n)
		print("%3d | %7d | %14d | %-30s | %d | %d" % [n, r.pickups, r.forced, r.worst, r.distinct_max, r.full_hits])
		for leg in r.legs:
			print("      %-28s forced %d" % [leg[0], leg[1]])
	quit()


static func evaluate(db: ContentDB, slots: int) -> Dictionary:
	var bag := Inventory.new(db, slots)
	var locker := Inventory.new(db, 0)
	var forced := 0
	var pickups := 0
	var full_hits := 0
	var distinct_max := 0
	var legs := []
	var worst := ""
	var worst_n := -1
	for leg in ROUTE:
		var lf := 0
		for p in leg[1]:
			var left := bag.add(String(p[0]), int(p[1]))
			pickups += int(p[1])
			if left > 0:
				full_hits += 1
				forced += 1
				lf += 1
				_deposit(db, bag, locker)
				left = bag.add(String(p[0]), left)
				if left > 0:
					push_error("pickup still does not fit after a return")
			var ids := {}
			for s in bag.stacks:
				ids[s.item_id] = true
			distinct_max = maxi(distinct_max, ids.size())
		legs.append([leg[0], lf])
		if lf > worst_n:
			worst_n = lf
			worst = "%s (%d)" % [leg[0], lf]
		_deposit(db, bag, locker)
	return {"pickups": pickups, "forced": forced, "full_hits": full_hits, "distinct_max": distinct_max, "legs": legs, "worst": worst}


static func _deposit(db: ContentDB, bag: Inventory, locker: Inventory) -> void:
	for s in bag.stacks.duplicate(true):
		var kind := String(db.item(String(s.item_id)).get("kind", "resource")) if db.has_method("item") else "resource"
		if kind in KEEP_KINDS:
			continue
		bag.transfer_item_to(String(s.item_id), int(s.count), locker)
