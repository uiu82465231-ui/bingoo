class_name CaveGenerator
extends RefCounted
## Deterministic 5-Layer Procedural Cave Generator for STARLiT Phase 4K.
## Combines handcrafted signature chambers (preserving exact L-1 CaveState.CHAMBER_RECT
## compatibility on seed 40291) with seed-driven procedural side chambers, corridors,
## destructible barriers, water pools, hazard zones, resources, and creatures.
## Guarantees full connectivity via 2.0m grid BFS (Entrance -> Main Rooms -> Exit -> Next Layer).

const GENERATOR_VERSION := 1
const GRID_STEP := 2.0
const LAYER_IDS := [
	"underground_l1",
	"underground_l2",
	"underground_l3",
	"underground_l4",
	"underground_l5",
]
const LAYER_Y_MAP := {
	"surface": 0.0,
	"underground_l1": -40.0,
	"underground_l2": -80.0,
	"underground_l3": -120.0,
	"underground_l4": -160.0,
	"underground_l5": -200.0,
}

static var _cache: Dictionary = {}   # "seed:layer:ver" -> spec Dictionary


static func layer_y(layer_id: String) -> float:
	return float(LAYER_Y_MAP.get(layer_id, 0.0))


static func layer_index(layer_id: String) -> int:
	return LAYER_IDS.find(layer_id)


static func _h(a: int, b: int, seed_val: int, salt: int) -> int:
	var x: int = (a * 374761393 + b * 668265263 + seed_val * 1442695041 + salt * 2246822519) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return (x ^ (x >> 16)) & 0x7fffffff


static func _hf(a: int, b: int, seed_val: int, salt: int) -> float:
	return float(_h(a, b, seed_val, salt) & 0xffff) / 65535.0


static func generate_layer(world_seed: int, layer_id: String, version := GENERATOR_VERSION) -> Dictionary:
	var s := world_seed if world_seed > 0 else FrontierState.DEFAULT_SEED
	var key := "%d:%s:%d" % [s, layer_id, version]
	if _cache.has(key):
		return _cache[key]
	var spec: Dictionary
	match layer_id:
		"underground_l1":
			spec = _build_l1(s, version)
		"underground_l2":
			spec = _build_l2(s, version)
		"underground_l3":
			spec = _build_l3(s, version)
		"underground_l4":
			spec = _build_l4(s, version)
		"underground_l5":
			spec = _build_l5(s, version)
		_:
			spec = {}
	if not spec.is_empty():
		spec["perimeter_walls"] = _compute_perimeter_walls(spec.walkable_rects, float(spec.layer_y))
		spec["connectivity"] = verify_connectivity(spec)
		_cache[key] = spec
	return spec


static func _add_room(rooms: Array, walkable: Array, id: String, rname: String, kind: String, rect: Rect2, safe := false, hazard := "") -> void:
	rooms.append({"id": id, "name": rname, "kind": kind, "rect": rect, "safe_zone": safe, "hazard": hazard})
	walkable.append(rect)


static func _add_corridor(corridors: Array, walkable: Array, rect: Rect2) -> void:
	corridors.append(rect)
	walkable.append(rect)


static func _shift_even(seed_val: int, salt: int, span: int) -> float:
	var off := (_h(seed_val, salt, seed_val, salt * 3 + 7) % (span * 2 + 1)) - span
	return float(off * 2)


# --- L-1: Luminous Caverns (y = -40) ---------------------------------------
# Preserves exact existing CaveState.CHAMBER_RECT (-10..14, -14..6) + expands N & E procedurally!
static func _build_l1(s: int, ver: int) -> Dictionary:
	var y := -40.0
	var rooms: Array[Dictionary] = []
	var corridors: Array[Rect2] = []
	var walkable: Array[Rect2] = []
	var dx_east := _shift_even(s, 11, 2)
	var dx_west := _shift_even(s, 17, 2)

	# Core handcrafted Luminous Cavern (exact compatibility with CaveState!)
	_add_room(rooms, walkable, "l1_main", "Luminous Cavern Hall", "main", Rect2(-10.0, -14.0, 24.0, 20.0), false)
	# East procedural excavation chamber (behind Soft Sediment wall)
	_add_corridor(corridors, walkable, Rect2(14.0, -6.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l1_east_alcove", "Crystal Sediment Alcove", "resource", Rect2(20.0, -10.0 + dx_east, 12.0, 12.0), false)
	# West secret prism chamber (behind Basalt Wall)
	_add_corridor(corridors, walkable, Rect2(-16.0, -8.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l1_west_secret", "Hidden Prism Pocket", "secret", Rect2(-28.0, -12.0 + dx_west, 12.0, 12.0), true)
	# North descent gallery leading to L-2 Ancient Root Network
	_add_corridor(corridors, walkable, Rect2(-2.0, -20.0, 6.0, 6.0))
	_add_room(rooms, walkable, "l1_descent_hall", "Root-Bound Descent Hall", "descent", Rect2(-8.0, -32.0, 18.0, 12.0), true)

	var walls: Array[Dictionary] = [
		{"id": "w_l1_east_sed", "wall_type": "soft_sediment", "pos": Vector3(16.0, y, -4.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l1_west_bas", "wall_type": "basalt_wall", "pos": Vector3(-13.0, y, -6.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l1_north_crys", "wall_type": "crystalline_barrier", "pos": Vector3(1.0, y, -16.5), "size": Vector3(5.6, 2.8, 1.6)},
	]
	var resources: Array[Dictionary] = [
		{"id": "ug_l1_prism_e", "type": "vein", "item_id": "cavern_prism", "charges": 3, "pos": Vector3(26.0, y, -5.0 + dx_east)},
		{"id": "ug_l1_dust_e", "type": "vein", "item_id": "cave_crystal_dust", "charges": 3, "pos": Vector3(23.0, y, -2.0 + dx_east)},
		{"id": "ug_l1_alloy_w", "type": "vein", "item_id": "ancient_alloy", "charges": 2, "pos": Vector3(-23.0, y, -6.0 + dx_west)},
		{"id": "ug_l1_basalt_n", "type": "rock", "item_id": "basalt_core", "charges": 3, "pos": Vector3(-4.5, y, -25.0)},
	]
	var creatures: Array[Dictionary] = [
		{"id": "ug_l1_prism_crawler_a", "species_id": "prism_crawler", "home": Vector3(24.0, y, -6.0 + dx_east), "anchor": Vector3(28.0, y, -3.0 + dx_east)},
		{"id": "ug_l1_prism_crawler_b", "species_id": "prism_crawler", "home": Vector3(4.5, y, -24.0), "anchor": Vector3(-1.5, y, -26.0)},
	]
	var water: Array[Rect2] = [CaveState.CAVE_POOL_RECT]
	var wf := _waterfall_l1(rooms, corridors, walkable, water, resources, dx_east, y)

	return {
		"waterfall": wf,
		"layer_id": "underground_l1",
		"name": "Luminous Caverns",
		"short": "L-1",
		"depth_m": 40,
		"layer_y": y,
		"seed": s,
		"version": ver,
		"biome": "luminous_cavern",
		"rooms": rooms,
		"corridors": corridors,
		"walkable_rects": walkable,
		"destructible_walls": walls,
		"water_rects": water,
		"hazard_zones": [],
		"o2_vents": [],
		"resources": resources,
		"creatures": creatures,
		"ruins_objects": [],
		"entry_pos": CaveState.CAVE_SPAWN,
		"exit_pos": CaveState.CAVE_EXIT,
		"safe_spawn": CaveState.CAVE_SPAWN,
		"next_layer_pos": Vector3(1.0, y, -29.0),
		"shortcut_up_pos": null,
		"boss_pos": null,
		"boss_arena_rect": Rect2(),
	}


## Phase 4U additive chamber (generator v1 rooms, ids and positions untouched): the Mistfall Grotto, a
## waterfall chamber east of the Crystal Sediment Alcove (reached through the same Soft Sediment wall).
## Adds one corridor, one safe room (kind "waterfall"), a swimmable lower pool, a walkable rock terrace
## with a ramp and a prism vein on the terrace. Returns the scene data for `UndergroundController`.
static func _waterfall_l1(rooms: Array, corridors: Array, walkable: Array, water: Array, resources: Array, dz: float, y: float) -> Dictionary:
	_add_corridor(corridors, walkable, Rect2(32.0, -6.0 + dz, 4.0, 4.0))
	var room := Rect2(36.0, -12.0 + dz, 16.0, 16.0)
	_add_room(rooms, walkable, "l1_mistfall", "Mistfall Grotto", "waterfall", room, true)
	var pool := Rect2(40.0, -11.0 + dz, 7.0, 4.2)
	water.append(pool)
	var terrace := Rect2(47.0, -11.6 + dz, 4.6, 4.6)
	resources.append({"id": "ug_l1_mistfall_prism", "type": "vein", "item_id": "cavern_prism", "charges": 3,
		"pos": Vector3(49.3, y + 0.8, -9.6 + dz)})
	return {
		"room": room,
		"pool": pool,
		"fall_pos": Vector3(43.5, y, -11.75 + dz),
		"fall_width": 3.4,
		"fall_height": 6.0,
		"terrace": terrace,
		"terrace_h": 0.8,
		"ramp_from": Vector3(49.3, y, -3.2 + dz),
		"ramp_to": Vector3(49.3, y + 0.8, -7.0 + dz),
		"exit_pos": Vector3(34.0, y, -4.0 + dz),
	}


# --- L-2: Ancient Root Network (y = -80) -----------------------------------
static func _build_l2(s: int, ver: int) -> Dictionary:
	var y := -80.0
	var rooms: Array[Dictionary] = []
	var corridors: Array[Rect2] = []
	var walkable: Array[Rect2] = []
	var dz_w := _shift_even(s, 23, 2)
	var dz_e := _shift_even(s, 29, 2)

	_add_room(rooms, walkable, "l2_entry", "Upper Root Landing", "entry", Rect2(-8.0, -6.0, 16.0, 12.0), true)
	_add_corridor(corridors, walkable, Rect2(-2.0, -14.0, 4.0, 8.0))
	_add_room(rooms, walkable, "l2_hub", "Mycelium Heart Chamber", "main", Rect2(-12.0, -30.0, 24.0, 16.0), false, "spore_gas")
	# West biological grove (cuttable root barrier!)
	_add_corridor(corridors, walkable, Rect2(-18.0, -24.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l2_west_grove", "Spore-Weaver Hollow", "resource", Rect2(-32.0, -28.0 + dz_w, 14.0, 14.0), false, "spore_gas")
	# East safe rest alcove & sap sanctuary
	_add_corridor(corridors, walkable, Rect2(12.0, -24.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l2_east_rest", "Lumina Sap Sanctuary", "safe", Rect2(18.0, -28.0 + dz_e, 12.0, 12.0), true)
	# North root descent tunnel to L-3
	_add_corridor(corridors, walkable, Rect2(-2.0, -36.0, 4.0, 6.0))
	_add_room(rooms, walkable, "l2_descent", "Sunken Root Sinkhole", "descent", Rect2(-8.0, -48.0, 16.0, 12.0), true)

	var walls: Array[Dictionary] = [
		{"id": "w_l2_west_root", "wall_type": "ancient_root_barrier", "pos": Vector3(-15.0, y, -22.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l2_east_sed", "wall_type": "soft_sediment", "pos": Vector3(15.0, y, -22.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l2_north_root", "wall_type": "ancient_root_barrier", "pos": Vector3(0.0, y, -33.0), "size": Vector3(3.8, 2.8, 1.6)},
	]
	var hazards: Array[Dictionary] = [
		{"id": "hz_l2_hub", "kind": "spore_gas", "rect": Rect2(-10.0, -28.0, 20.0, 12.0), "intensity": 1.0},
		{"id": "hz_l2_west", "kind": "spore_gas", "rect": Rect2(-30.0, -26.0 + dz_w, 10.0, 10.0), "intensity": 1.2},
	]
	var resources: Array[Dictionary] = [
		{"id": "ug_l2_root_a", "type": "tree", "item_id": "root_fiber", "charges": 3, "pos": Vector3(-6.0, y, -20.0)},
		{"id": "ug_l2_myc_a", "type": "flora", "item_id": "mycelium_cluster", "charges": 3, "pos": Vector3(7.0, y, -25.0)},
		{"id": "ug_l2_sap_e", "type": "tree", "item_id": "lumina_sap", "charges": 3, "pos": Vector3(24.0, y, -22.0 + dz_e)},
		{"id": "ug_l2_bio_w", "type": "flora", "item_id": "bio_filament", "charges": 3, "pos": Vector3(-25.0, y, -20.0 + dz_w)},
		{"id": "ug_l2_spore_w", "type": "flora", "item_id": "spore_dust", "charges": 3, "pos": Vector3(-27.0, y, -25.0 + dz_w)},
		{"id": "ug_l2_myc_n", "type": "flora", "item_id": "mycelium_cluster", "charges": 3, "pos": Vector3(4.5, y, -42.0)},
	]
	var creatures: Array[Dictionary] = [
		{"id": "ug_l2_weaver_a", "species_id": "root_weaver", "home": Vector3(-2.5, y, -23.0), "anchor": Vector3(3.5, y, -25.0)},
		{"id": "ug_l2_weaver_b", "species_id": "root_weaver", "home": Vector3(-24.0, y, -22.0 + dz_w), "anchor": Vector3(-28.0, y, -19.0 + dz_w)},
		{"id": "ug_l2_mite_a", "species_id": "spore_mite", "home": Vector3(4.0, y, -18.5), "anchor": Vector3(8.0, y, -21.0)},
		{"id": "ug_l2_mite_b", "species_id": "spore_mite", "home": Vector3(5.8, y, -19.5), "anchor": Vector3(8.5, y, -22.5)},
		{"id": "ug_l2_grazer_a", "species_id": "hollow_grazer", "home": Vector3(22.0, y, -24.0 + dz_e), "anchor": Vector3(26.5, y, -20.0 + dz_e)},
	]

	return {
		"layer_id": "underground_l2",
		"name": "Ancient Root Network",
		"short": "L-2",
		"depth_m": 80,
		"layer_y": y,
		"seed": s,
		"version": ver,
		"biome": "ancient_root_network",
		"rooms": rooms,
		"corridors": corridors,
		"walkable_rects": walkable,
		"destructible_walls": walls,
		"water_rects": [],
		"hazard_zones": hazards,
		"o2_vents": [],
		"resources": resources,
		"creatures": creatures,
		"ruins_objects": [],
		"entry_pos": Vector3(0.0, y, 1.5),
		"exit_pos": Vector3(0.0, y, 4.0),
		"safe_spawn": Vector3(0.0, y, 1.5),
		"next_layer_pos": Vector3(0.0, y, -45.0),
		"shortcut_up_pos": null,
		"boss_pos": null,
		"boss_arena_rect": Rect2(),
	}


# --- L-3: Subterranean Wetlands (y = -120) ---------------------------------
static func _build_l3(s: int, ver: int) -> Dictionary:
	var y := -120.0
	var rooms: Array[Dictionary] = []
	var corridors: Array[Rect2] = []
	var walkable: Array[Rect2] = []
	var dx_s := _shift_even(s, 37, 2)

	_add_room(rooms, walkable, "l3_entry", "Dry Limestone Shore", "entry", Rect2(-8.0, -4.0, 16.0, 10.0), true)
	# Wide subterranean emerald lake & islands
	_add_room(rooms, walkable, "l3_lake", "Subterranean Emerald Lake", "main", Rect2(-14.0, -28.0, 28.0, 24.0), false)
	# East underwater dive tunnel -> secret submerged grotto
	_add_corridor(corridors, walkable, Rect2(14.0, -20.0, 8.0, 6.0))
	_add_room(rooms, walkable, "l3_secret_grotto", "Sunken Pearl Grotto", "secret", Rect2(22.0, -26.0 + dx_s, 12.0, 14.0), false)
	# West shortcut alcove climbing back up to L-1!
	_add_corridor(corridors, walkable, Rect2(-20.0, -18.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l3_shortcut_shaft", "L-1 Shortcut Chimney", "shortcut", Rect2(-30.0, -22.0, 10.0, 10.0), true)
	# North dry descent bank to L-4 Abyssal Mineral Depths
	_add_room(rooms, walkable, "l3_descent", "Abyssal Drain Shore", "descent", Rect2(-10.0, -40.0, 20.0, 12.0), true)

	var water_rects: Array[Rect2] = [
		Rect2(-11.0, -24.0, 22.0, 16.0),
		Rect2(14.0, -20.0, 18.0, 6.0),
	]
	var o2_vents: Array[Vector3] = [
		Vector3(-4.0, y, -16.0),
		Vector3(6.0, y, -17.0),
		Vector3(25.0, y, -18.0 + dx_s),
	]
	var walls: Array[Dictionary] = [
		{"id": "w_l3_west_bas", "wall_type": "basalt_wall", "pos": Vector3(-17.0, y, -16.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l3_east_crys", "wall_type": "crystalline_barrier", "pos": Vector3(18.0, y, -17.0), "size": Vector3(1.6, 2.8, 5.6)},
	]
	var resources: Array[Dictionary] = [
		{"id": "ug_l3_fiber_a", "type": "flora", "item_id": "deepwater_fiber", "charges": 3, "pos": Vector3(-7.0, y, -12.0)},
		{"id": "ug_l3_pearl_e", "type": "vein", "item_id": "luminescent_pearl", "charges": 3, "pos": Vector3(28.0, y, -19.0 + dx_s)},
		{"id": "ug_l3_resin_a", "type": "flora", "item_id": "abyssal_resin", "charges": 3, "pos": Vector3(8.0, y, -22.0)},
		{"id": "ug_l3_tissue_n", "type": "flora", "item_id": "luminous_tissue", "charges": 3, "pos": Vector3(-6.0, y, -34.0)},
		{"id": "ug_l3_chitin_n", "type": "flora", "item_id": "chitin_plate", "charges": 2, "pos": Vector3(6.0, y, -34.0)},
	]
	var creatures: Array[Dictionary] = [
		{"id": "ug_l3_glowfin_a", "species_id": "cave_glowfin", "home": Vector3(-5.0, y, -15.0), "anchor": Vector3(2.0, y, -13.0)},
		{"id": "ug_l3_glowfin_b", "species_id": "cave_glowfin", "home": Vector3(3.0, y, -18.0), "anchor": Vector3(-2.0, y, -20.0)},
		{"id": "ug_l3_pale_a", "species_id": "pale_shellback", "home": Vector3(-9.5, y, -20.0), "anchor": Vector3(-9.5, y, -11.0)},
		{"id": "ug_l3_blind_a", "species_id": "blind_stalker", "home": Vector3(5.5, y, -23.0), "anchor": Vector3(-2.0, y, -25.0)},
		{"id": "ug_l3_jelly_a", "species_id": "subterranean_jelly", "home": Vector3(26.0, y, -21.0 + dx_s), "anchor": Vector3(29.0, y, -16.0 + dx_s)},
	]

	return {
		"layer_id": "underground_l3",
		"name": "Subterranean Wetlands",
		"short": "L-3",
		"depth_m": 120,
		"layer_y": y,
		"seed": s,
		"version": ver,
		"biome": "subterranean_wetlands",
		"rooms": rooms,
		"corridors": corridors,
		"walkable_rects": walkable,
		"destructible_walls": walls,
		"water_rects": water_rects,
		"hazard_zones": [],
		"o2_vents": o2_vents,
		"resources": resources,
		"creatures": creatures,
		"ruins_objects": [],
		"entry_pos": Vector3(0.0, y, 1.5),
		"exit_pos": Vector3(0.0, y, 4.0),
		"safe_spawn": Vector3(0.0, y, 1.5),
		"next_layer_pos": Vector3(0.0, y, -37.0),
		"shortcut_up_pos": Vector3(-25.0, y, -17.0),
		"boss_pos": null,
		"boss_arena_rect": Rect2(),
	}


# --- L-4: Abyssal Mineral Depths (y = -160) --------------------------------
static func _build_l4(s: int, ver: int) -> Dictionary:
	var y := -160.0
	var rooms: Array[Dictionary] = []
	var corridors: Array[Rect2] = []
	var walkable: Array[Rect2] = []
	var dz_w := _shift_even(s, 43, 2)
	var dz_e := _shift_even(s, 53, 2)

	_add_room(rooms, walkable, "l4_entry", "Basalt Cooling Landing", "entry", Rect2(-8.0, -6.0, 16.0, 12.0), true)
	_add_corridor(corridors, walkable, Rect2(-2.0, -14.0, 4.0, 8.0))
	_add_room(rooms, walkable, "l4_magma_hall", "Thermal Magma Vein Hall", "main", Rect2(-14.0, -32.0, 28.0, 18.0), false, "thermal_heat")
	# West high-pressure prism vault (behind Tier-3 Reinforced Alien Wall!)
	_add_corridor(corridors, walkable, Rect2(-20.0, -25.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l4_west_vault", "Deep Prism Fault", "secret", Rect2(-34.0, -30.0 + dz_w, 14.0, 14.0), false, "thermal_heat")
	# East cooled refuge & Surface Express Shaft
	_add_corridor(corridors, walkable, Rect2(14.0, -25.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l4_east_refuge", "Cooled Miner Refuge", "safe", Rect2(20.0, -30.0 + dz_e, 14.0, 14.0), true)
	# North threshold to L-5 Forgotten Civilization
	_add_corridor(corridors, walkable, Rect2(-2.0, -38.0, 4.0, 6.0))
	_add_room(rooms, walkable, "l4_descent", "Ancient Gate Threshold", "descent", Rect2(-10.0, -50.0, 20.0, 12.0), true)

	var walls: Array[Dictionary] = [
		{"id": "w_l4_west_alien", "wall_type": "reinforced_alien_wall", "pos": Vector3(-17.0, y, -23.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l4_east_bas", "wall_type": "basalt_wall", "pos": Vector3(17.0, y, -23.0), "size": Vector3(1.6, 2.8, 3.8)},
		{"id": "w_l4_north_crys", "wall_type": "crystalline_barrier", "pos": Vector3(0.0, y, -35.0), "size": Vector3(3.8, 2.8, 1.6)},
	]
	var hazards: Array[Dictionary] = [
		{"id": "hz_l4_heat", "kind": "thermal_heat", "rect": Rect2(-12.0, -30.0, 24.0, 14.0), "intensity": 1.0},
		{"id": "hz_l4_gas", "kind": "volcanic_gas", "rect": Rect2(-32.0, -28.0 + dz_w, 10.0, 10.0), "intensity": 1.0},
	]
	var resources: Array[Dictionary] = [
		{"id": "ug_l4_obs_a", "type": "vein", "item_id": "obsidian_alloy", "charges": 3, "pos": Vector3(-8.5, y, -20.0)},
		{"id": "ug_l4_therm_a", "type": "vein", "item_id": "thermal_crystal", "charges": 3, "pos": Vector3(8.5, y, -26.0)},
		{"id": "ug_l4_dense_a", "type": "rock", "item_id": "dense_mineral_core", "charges": 3, "pos": Vector3(-5.0, y, -28.0)},
		{"id": "ug_l4_deep_w", "type": "vein", "item_id": "deep_cavern_prism", "charges": 3, "pos": Vector3(-27.0, y, -23.0 + dz_w)},
		{"id": "ug_l4_alloy_e", "type": "vein", "item_id": "ancient_alloy", "charges": 2, "pos": Vector3(26.0, y, -21.0 + dz_e)},
		{"id": "ug_l4_shell_n", "type": "flora", "item_id": "pressure_shell", "charges": 2, "pos": Vector3(5.5, y, -44.0)},
	]
	var creatures: Array[Dictionary] = [
		{"id": "ug_l4_magma_a", "species_id": "magma_shellback", "home": Vector3(-5.0, y, -22.0), "anchor": Vector3(3.0, y, -20.0)},
		{"id": "ug_l4_obsidian_a", "species_id": "obsidian_crawler", "home": Vector3(6.0, y, -25.0), "anchor": Vector3(-1.0, y, -28.0)},
		{"id": "ug_l4_burrower_w", "species_id": "crystal_burrower", "home": Vector3(-26.0, y, -24.0 + dz_w), "anchor": Vector3(-29.0, y, -20.0 + dz_w)},
	]

	return {
		"layer_id": "underground_l4",
		"name": "Abyssal Mineral Depths",
		"short": "L-4",
		"depth_m": 160,
		"layer_y": y,
		"seed": s,
		"version": ver,
		"biome": "abyssal_mineral_depths",
		"rooms": rooms,
		"corridors": corridors,
		"walkable_rects": walkable,
		"destructible_walls": walls,
		"water_rects": [],
		"hazard_zones": hazards,
		"o2_vents": [],
		"resources": resources,
		"creatures": creatures,
		"ruins_objects": [],
		"entry_pos": Vector3(0.0, y, 1.5),
		"exit_pos": Vector3(0.0, y, 4.0),
		"safe_spawn": Vector3(0.0, y, 1.5),
		"next_layer_pos": Vector3(0.0, y, -47.0),
		"shortcut_up_pos": Vector3(27.0, y, -24.0 + dz_e),
		"boss_pos": null,
		"boss_arena_rect": Rect2(),
	}


# --- L-5: Forgotten Civilization (y = -200) --------------------------------
# All 6 signature landmarks + Ancient Switches/Machine/Door + AETHRON Miniboss!
static func _build_l5(s: int, ver: int) -> Dictionary:
	var y := -200.0
	var rooms: Array[Dictionary] = []
	var corridors: Array[Rect2] = []
	var walkable: Array[Rect2] = []

	# 1. Entry Atrium & Ancient Archive
	_add_room(rooms, walkable, "l5_archive", "Ancient Archive", "entry", Rect2(-10.0, -6.0, 20.0, 12.0), true)
	# 2. West: Abandoned Research Facility
	_add_corridor(corridors, walkable, Rect2(-16.0, -2.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l5_research", "Abandoned Research Facility", "research", Rect2(-30.0, -8.0, 14.0, 14.0), true)
	# 3. East: Alien Energy Chamber
	_add_corridor(corridors, walkable, Rect2(10.0, -2.0, 6.0, 4.0))
	_add_room(rooms, walkable, "l5_energy", "Alien Energy Chamber", "energy", Rect2(16.0, -8.0, 14.0, 14.0), false)
	# 4. North-East: Sealed Vault (unlockable via switches/repair or Reinforced Alien Wall!)
	_add_corridor(corridors, walkable, Rect2(20.0, -14.0, 4.0, 6.0))
	_add_room(rooms, walkable, "l5_vault", "Sealed Vault", "vault", Rect2(16.0, -26.0, 14.0, 12.0), true)
	# 5. North Center: Guardian Hall (AETHRON — The Forgotten Sentinel!)
	_add_corridor(corridors, walkable, Rect2(-3.0, -14.0, 6.0, 8.0))
	_add_room(rooms, walkable, "l5_guardian_hall", "Guardian Hall", "boss", Rect2(-12.0, -34.0, 24.0, 20.0), false)
	# 6. Far North: Navigation Artifact Chamber (beyond Guardian Hall)
	_add_corridor(corridors, walkable, Rect2(-3.0, -40.0, 6.0, 6.0))
	_add_room(rooms, walkable, "l5_nav_chamber", "Navigation Artifact Chamber", "artifact", Rect2(-9.0, -52.0, 18.0, 12.0), true)

	var walls: Array[Dictionary] = [
		{"id": "w_l5_vault_wall", "wall_type": "reinforced_alien_wall", "pos": Vector3(22.0, y, -11.0), "size": Vector3(3.8, 2.8, 1.6)},
	]
	var ruins_objects: Array[Dictionary] = [
		{"id": "ruins_switch_a", "kind": "ruins_switch", "label": "Archive Power Switch A", "pos": Vector3(-23.0, y, -1.0)},
		{"id": "ruins_switch_b", "kind": "ruins_switch", "label": "Energy Chamber Relay B", "pos": Vector3(23.0, y, -1.0)},
		{"id": "ruins_machine", "kind": "ruins_machine", "label": "Dormant Conduit Generator (Needs 2 Proto-Tech Fragment)", "pos": Vector3(23.0, y, 2.5)},
		{"id": "ruins_log_archive", "kind": "ruins_log", "label": "Ancient Builder Archive Log", "pos": Vector3(-5.5, y, -2.5), "lore": "LOG 01: Verdant Moon's subterranean biosphere was engineered as a living energy reservoir."},
		{"id": "ruins_nav_artifact", "kind": "ruins_artifact", "label": "Navigation Artifact Obelisk", "pos": Vector3(0.0, y, -46.5), "lore": "STARLIGHT MATRIX: Coordinates beyond Cinder Spire resonate with the Sentinel Core."},
	]
	var resources: Array[Dictionary] = [
		{"id": "ug_l5_proto_a", "type": "vein", "item_id": "proto_tech_fragment", "charges": 3, "pos": Vector3(-26.0, y, -4.0)},
		{"id": "ug_l5_circuit_a", "type": "flora", "item_id": "ancient_circuit", "charges": 3, "pos": Vector3(-20.0, y, 3.0)},
		{"id": "ug_l5_relic_v", "type": "vein", "item_id": "relic_core", "charges": 3, "pos": Vector3(22.0, y, -20.0)},
		{"id": "ug_l5_void_v", "type": "vein", "item_id": "void_alloy", "charges": 3, "pos": Vector3(26.5, y, -22.0)},
		{"id": "ug_l5_mem_n", "type": "flora", "item_id": "alien_memory_crystal", "charges": 3, "pos": Vector3(-5.0, y, -45.0)},
		{"id": "ug_l5_proto_e", "type": "vein", "item_id": "proto_tech_fragment", "charges": 2, "pos": Vector3(19.0, y, -4.5)},
	]
	var creatures: Array[Dictionary] = [
		{"id": "ug_l5_drone_a", "species_id": "defense_drone", "home": Vector3(20.0, y, -1.5), "anchor": Vector3(25.0, y, -4.0)},
	]

	return {
		"layer_id": "underground_l5",
		"name": "Forgotten Civilization",
		"short": "L-5",
		"depth_m": 200,
		"layer_y": y,
		"seed": s,
		"version": ver,
		"biome": "forgotten_civilization",
		"rooms": rooms,
		"corridors": corridors,
		"walkable_rects": walkable,
		"destructible_walls": walls,
		"water_rects": [],
		"hazard_zones": [],
		"o2_vents": [],
		"resources": resources,
		"creatures": creatures,
		"ruins_objects": ruins_objects,
		"entry_pos": Vector3(0.0, y, 1.5),
		"exit_pos": Vector3(0.0, y, 4.0),
		"safe_spawn": Vector3(0.0, y, 1.5),
		"next_layer_pos": null,
		"shortcut_up_pos": null,
		"boss_pos": Vector3(0.0, y, -25.0),
		"boss_arena_rect": Rect2(-12.0, -34.0, 24.0, 20.0),
	}


# --- Perimeter Bedrock Wall Computation & Grid BFS Connectivity ------------

static func _point_in_any(pt: Vector2, rects: Array) -> bool:
	for r in rects:
		if (r as Rect2).has_point(pt):
			return true
	return false


static func _compute_perimeter_walls(walkable: Array, y: float) -> Array[Dictionary]:
	if walkable.is_empty():
		return []
	var bb := walkable[0] as Rect2
	for i in range(1, walkable.size()):
		bb = bb.merge(walkable[i] as Rect2)
	var min_gx := int(floor(bb.position.x / GRID_STEP)) - 1
	var max_gx := int(ceil(bb.end.x / GRID_STEP)) + 1
	var min_gz := int(floor(bb.position.y / GRID_STEP)) - 1
	var max_gz := int(ceil(bb.end.y / GRID_STEP)) + 1

	var walk_cells := {}
	for gx in range(min_gx, max_gx + 1):
		for gz in range(min_gz, max_gz + 1):
			var cx := (float(gx) + 0.5) * GRID_STEP
			var cz := (float(gz) + 0.5) * GRID_STEP
			if _point_in_any(Vector2(cx, cz), walkable):
				walk_cells[Vector2i(gx, gz)] = true

	# Mark perimeter cells adjacent to any walkable cell and merge horizontal runs!
	var wall_cells := {}
	for cell: Vector2i in walk_cells:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nb: Vector2i = cell + d
			if not walk_cells.has(nb):
				wall_cells[nb] = true

	var out: Array[Dictionary] = []
	for gz in range(min_gz, max_gz + 1):
		var gx := min_gx
		while gx <= max_gx:
			if not wall_cells.has(Vector2i(gx, gz)):
				gx += 1
				continue
			var start_x := gx
			while gx <= max_gx and wall_cells.has(Vector2i(gx, gz)):
				gx += 1
			var run_len := gx - start_x
			var wx := (float(start_x) + float(run_len) * 0.5) * GRID_STEP
			var wz := (float(gz) + 0.5) * GRID_STEP
			out.append({
				"pos": Vector3(wx, y + 1.6, wz),
				"size": Vector3(float(run_len) * GRID_STEP, 3.2, GRID_STEP),
			})
	return out


static func verify_connectivity(spec: Dictionary) -> Dictionary:
	var walkable: Array = spec.get("walkable_rects", [])
	var entry: Vector3 = spec.get("entry_pos", Vector3.ZERO)
	var exit_p: Vector3 = spec.get("exit_pos", Vector3.ZERO)
	var start_cell := Vector2i(int(floor(entry.x / GRID_STEP)), int(floor(entry.z / GRID_STEP)))
	var visited := {start_cell: true}
	var q: Array[Vector2i] = [start_cell]
	var head := 0
	while head < q.size():
		var cur := q[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if visited.has(nb):
				continue
			var center := Vector2((float(nb.x) + 0.5) * GRID_STEP, (float(nb.y) + 0.5) * GRID_STEP)
			if _point_in_any(center, walkable):
				visited[nb] = true
				q.append(nb)

	var exit_cell := Vector2i(int(floor(exit_p.x / GRID_STEP)), int(floor(exit_p.z / GRID_STEP)))
	var exit_ok := visited.has(exit_cell)
	var next_ok := true
	if spec.get("next_layer_pos") is Vector3:
		var np: Vector3 = spec.next_layer_pos
		next_ok = visited.has(Vector2i(int(floor(np.x / GRID_STEP)), int(floor(np.z / GRID_STEP))))
	var rooms_ok := true
	for r: Dictionary in spec.get("rooms", []):
		var rc := (r.rect as Rect2).get_center()
		if not visited.has(Vector2i(int(floor(rc.x / GRID_STEP)), int(floor(rc.y / GRID_STEP)))):
			rooms_ok = false
	var boss_ok := true
	if spec.get("boss_pos") is Vector3:
		var bp: Vector3 = spec.boss_pos
		boss_ok = visited.has(Vector2i(int(floor(bp.x / GRID_STEP)), int(floor(bp.z / GRID_STEP))))
	return {
		"ok": exit_ok and next_ok and rooms_ok and boss_ok,
		"exit_reachable": exit_ok,
		"next_reachable": next_ok,
		"all_rooms_reachable": rooms_ok,
		"boss_reachable": boss_ok,
		"cells_visited": visited.size(),
	}


static func point_in_walkable(spec: Dictionary, p: Vector2) -> bool:
	return _point_in_any(p, spec.get("walkable_rects", []))


static func room_at(spec: Dictionary, pos: Vector3) -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	for r: Dictionary in spec.get("rooms", []):
		if (r.rect as Rect2).has_point(p):
			return r
	return {}


static func water_at(spec: Dictionary, pos: Vector3) -> bool:
	if spec.is_empty():
		return false
	if absf(pos.y - float(spec.get("layer_y", 0.0))) > 3.0:
		return false
	var p := Vector2(pos.x, pos.z)
	for wr in spec.get("water_rects", []):
		var r := wr as Rect2
		if spec.get("layer_id") == "underground_l1":
			if FrontierState.pond_radial(p, r) <= FrontierState.POND_WATER_RADIUS:
				return true
		elif r.has_point(p):
			return true
	return false
