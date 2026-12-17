class_name FrontierState
extends RefCounted
## Pure-rules Phase 4I Seeded Frontier generator & delta persistence.
## Deterministic across load order, traversal direction, and separate processes
## for any (world_seed, generator_version, cx, cz) including negative coords.
## Verified stable coordinate range: cx, cz in [-64, +64] (2048m x 2048m).

const GENERATOR_VERSION := 1
const DEFAULT_SEED := 40291
const CHUNK_SIZE := 16.0
const ORIGIN := Vector2(36.0, -3.0)          # Chunk (0,0) = x [36..52], z [-3..13]
const GATE_POS := Vector3(36.0, 0.0, 5.0)    # Seamless join with QuarryPit / Crescent Ridge
const CAVE_ENTRANCE_POS := Vector3(46.0, 0.0, -0.5) # Luminous Cavern entrance in chunk (0,0), seed 40291
const POND_WATER_RADIUS := 0.78              # Shared curved pond shoreline cutoff (visual + SWIM + build + Rover)
const POND_BUILD_RADIUS := 0.84
const MAX_COORD := 64                        # Verified stable range [-64..+64]
const REGEN_MS := 45000                      # Resource node recovery time (integer ms)

## Handcrafted core areas that the procedural Frontier never overwrites.
## RESERVED_RECTS marks chunks overlapping core areas (kept for compatibility).
const RESERVED_RECTS := [
	Rect2(-22.0, -16.0, 44.0, 36.0),         # Ship, Landing, River Glade, Camp & Nest
	Rect2(19.5, -20.0, 16.5, 32.0),          # QuarryRoad, QuarryPit, Crescent Ridge
	Rect2(28.0, -29.0, 16.0, 10.0),          # GiantRootForest (4D)
	Rect2(44.0, -29.0, 16.0, 25.0),          # BiolumWetlands + CrystalHighlands (4D/4E/4G)
	Rect2(44.0, -82.0, 20.0, 50.0),          # Underwater Reef / Caverns / Abyss (4F/4G)
]

## Exact physical floor footprints of the handcrafted core world (matches ForestLanding colliders).
## Partial-overlap Frontier chunks subtract CORE_FLOOR_RECTS geometrically so NO void gaps remain!
const CORE_FLOOR_RECTS := [
	Rect2(-21.0, -15.5, 42.0, 34.0),         # Level/Ground (Ship, Landing, River Glade, Camp, Pond)
	Rect2(20.5, -1.0, 15.5, 12.0),           # QuarryRoad + QuarryPit
	Rect2(28.0, -19.0, 8.0, 18.5),           # QuarryHollow / Crescent Ridge
	Rect2(28.0, -29.0, 16.0, 10.5),          # GiantRootForest (4D)
	Rect2(44.0, -29.0, 16.0, 12.5),          # BiolumWetlands (4D/4E)
	Rect2(44.0, -17.0, 16.0, 12.5),          # CrystalHighlands (4D/4G)
	Rect2(44.0, -81.0, 20.0, 52.0),          # Underwater Reef / Caverns / Abyss (4F/4G)
]

var _db: ContentDB
var world_seed := 0                          # 0 = Frontier not yet entered
var generator_version := GENERATOR_VERSION
var discovered: Dictionary = {}              # "cx,cz" -> true
var node_deltas: Dictionary = {}             # permanent node_id -> {charges: int, regen_ms: int}
var _ms_accum := 0.0


func _init(p_db: ContentDB = null) -> void:
	_db = p_db
	reset()


func reset() -> void:
	world_seed = 0
	generator_version = GENERATOR_VERSION
	discovered.clear()
	node_deltas.clear()
	_ms_accum = 0.0


func ensure_seed(seed_override: int = 0) -> int:
	if world_seed == 0:
		world_seed = seed_override if seed_override > 0 else DEFAULT_SEED
		generator_version = GENERATOR_VERSION
	return world_seed


static func chunk_key(cx: int, cz: int) -> String:
	return "%d,%d" % [cx, cz]


static func chunk_rect(cx: int, cz: int) -> Rect2:
	return Rect2(ORIGIN.x + float(cx) * CHUNK_SIZE, ORIGIN.y + float(cz) * CHUNK_SIZE, CHUNK_SIZE, CHUNK_SIZE)


static func world_to_chunk(pos: Vector3) -> Vector2i:
	var cx := int(floor((pos.x - ORIGIN.x) / CHUNK_SIZE))
	var cz := int(floor((pos.z - ORIGIN.y) / CHUNK_SIZE))
	return Vector2i(cx, cz)


static func is_reserved(cx: int, cz: int) -> bool:
	if absi(cx) > MAX_COORD or absi(cz) > MAX_COORD:
		return true
	var r := chunk_rect(cx, cz).grow(-0.05)
	for res: Rect2 in RESERVED_RECTS:
		if r.intersects(res):
			return true
	return false


static func _subtract_rect(base: Rect2, cut: Rect2) -> Array[Rect2]:
	var inter := base.intersection(cut)
	if inter.size.x <= 0.02 or inter.size.y <= 0.02:
		return [base]
	var out: Array[Rect2] = []
	# Top strip (North, smaller Z)
	if inter.position.y > base.position.y + 0.02:
		out.append(Rect2(base.position.x, base.position.y, base.size.x, inter.position.y - base.position.y))
	# Bottom strip (South, larger Z)
	if inter.end.y < base.end.y - 0.02:
		out.append(Rect2(base.position.x, inter.end.y, base.size.x, base.end.y - inter.end.y))
	# Left strip (West, smaller X)
	if inter.position.x > base.position.x + 0.02:
		out.append(Rect2(base.position.x, inter.position.y, inter.position.x - base.position.x, inter.size.y))
	# Right strip (East, larger X)
	if inter.end.x < base.end.x - 0.02:
		out.append(Rect2(inter.end.x, inter.position.y, base.end.x - inter.end.x, inter.size.y))
	return out


## Exact walkable Frontier sub-rectangles for chunk (cx, cz) after subtracting handcrafted core floors.
## Guarantees zero void pits on partial-overlap chunks like (0,-1), (1,-1), (-1,0), (-1,1), etc.
static func free_rects_for_chunk(cx: int, cz: int) -> Array[Rect2]:
	if absi(cx) > MAX_COORD or absi(cz) > MAX_COORD:
		return []
	var rects: Array[Rect2] = [chunk_rect(cx, cz)]
	for core: Rect2 in CORE_FLOOR_RECTS:
		var next: Array[Rect2] = []
		for r in rects:
			next.append_array(_subtract_rect(r, core))
		rects = next
		if rects.is_empty():
			break
	return rects


static func has_frontier_floor(cx: int, cz: int) -> bool:
	return not free_rects_for_chunk(cx, cz).is_empty()


static func is_in_core_world(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for core: Rect2 in CORE_FLOOR_RECTS:
		if core.has_point(p):
			return true
	return false


static func is_in_frontier(pos: Vector3) -> bool:
	var c := world_to_chunk(pos)
	if absi(c.x) > MAX_COORD or absi(c.y) > MAX_COORD:
		return false
	return not is_in_core_world(pos)


static func _point_in_free_rects(p: Vector2, rects: Array[Rect2], margin := 0.0) -> bool:
	for r in rects:
		var test := r.grow(-margin) if margin > 0.0 else r
		if test.size.x > 0.0 and test.size.y > 0.0 and test.has_point(p):
			return true
	return false


# --- Deterministic World-Coordinate Hash & Continuous 2D Noise -------------

static func _hash_i(x: int, z: int, seed_val: int, salt: int) -> int:
	var h: int = (x * 374761393 + z * 668265263 + seed_val * 1442695041 + salt * 2246822519) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


static func _hash_f(x: int, z: int, seed_val: int, salt: int) -> float:
	return float(_hash_i(x, z, seed_val, salt) & 0xffff) / 65535.0


static func _smoothstep(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## Continuous 2D value noise in [0, 1] sampled from continuous world coordinates (wx, wz).
## Guarantees exact boundary & 4-chunk corner continuity!
static func noise2(wx: float, wz: float, seed_val: int, salt: int, scale: float) -> float:
	var sx := wx / scale
	var sz := wz / scale
	var ix := int(floor(sx))
	var iz := int(floor(sz))
	var fx := _smoothstep(sx - float(ix))
	var fz := _smoothstep(sz - float(iz))
	var a := _hash_f(ix, iz, seed_val, salt)
	var b := _hash_f(ix + 1, iz, seed_val, salt)
	var c := _hash_f(ix, iz + 1, seed_val, salt)
	var d := _hash_f(ix + 1, iz + 1, seed_val, salt)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


func elevation_at(wx: float, wz: float) -> float:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	return 0.65 * noise2(wx, wz, s, 11, 26.0) + 0.35 * noise2(wx, wz, s, 23, 11.0)


func moisture_at(wx: float, wz: float) -> float:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	return 0.65 * noise2(wx, wz, s, 37, 24.0) + 0.35 * noise2(wx, wz, s, 53, 10.0)


## Sprint 12A: the macro biome of the chunk holding (wx, wz) (BiomeMapS12: four large seamless regions; the protected starter
## valley keeps the pre-Sprint 12 noise, legacy_biome_at).
func biome_at(wx: float, wz: float) -> String:
	var c := world_to_chunk(Vector3(wx, 0.0, wz))
	return BiomeMapS12.chunk_biome(c.x, c.y, world_seed)


## The pre-Sprint 12 noise biome (~24 m patches of the three original biomes).
func legacy_biome_at(wx: float, wz: float) -> String:
	return BiomeMapS12.legacy_biome_at(wx, wz, world_seed)


## Main amber-lit Frontier trail corridor from Frontier Gate (36, 5) heading east.
static func on_main_trail(wx: float, wz: float) -> bool:
	return wx >= ORIGIN.x - 1.0 and wz >= 2.8 and wz <= 7.2


# --- Deterministic Chunk Specification (Zero Scene Nodes) ------------------

func generate_chunk_spec(cx: int, cz: int) -> Dictionary:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	var rect := chunk_rect(cx, cz)
	var floor_rects := free_rects_for_chunk(cx, cz)
	var is_partial := is_reserved(cx, cz)
	# Sprint 12A macro biomes (BiomeMapS12; (0,0) forest, (1,0) wetlands, (2,0) highlands and the starter valley are protected).
	var b := BiomeMapS12.chunk_biome(cx, cz, s)
	var crater := b == BiomeMapS12.CRATER

	var has_road := (cz == 0 and cx >= 0 and not is_partial)
	# Sprint 12B Shallow Sea: open water with islands / sandbars / beaches instead of a pond (SeaIslandsS12).
	var sea_lay := SeaIslandsS12.layout(cx, cz, s)
	var sea := bool(sea_lay.get("sea", false))
	# Sprint 12B: 3D impact craters are planned first; the chunk's content then keeps off their rim bands.
	var craters: Array = []
	if crater:
		craters = CratersS12.plan(cx, cz, s, rect, has_road, is_partial, [])
	var water_rect := Rect2()
	if b == "biolum_wetlands" and not is_partial and not sea:
		# Organic curved pond placed strictly away from the main road (z 2.8..7.2) and >= 2.0m inside chunk edges
		var wy := rect.position.y + (9.0 if has_road else 3.8)
		var wh := 3.6 if has_road else 6.2
		var wx := rect.position.x + 2.8 + _hash_f(cx, cz, s, 71) * 3.0
		var ww := 6.6
		water_rect = Rect2(snappedf(wx, 0.1), snappedf(wy, 0.1), ww, wh)

	# Deterministic resource nodes (permanent IDs owned strictly by this chunk)
	var nodes: Array[Dictionary] = []
	var node_count := 2 + (_hash_i(cx, cz, s, 89) % 2)   # 2..3 nodes per chunk
	if crater:
		node_count = 1   # Sprint 12A Crater Plains: one cyan ore seam in the open regolith
	for i in range(node_count):
		var u := 0.18 + _hash_f(cx * 7 + i, cz * 13 + i, s, 101 + i) * 0.64
		var v := 0.18 + _hash_f(cx * 11 + i, cz * 5 + i, s, 211 + i) * 0.64
		var nx := snappedf(rect.position.x + u * CHUNK_SIZE, 0.1)
		var nz := snappedf(rect.position.y + v * CHUNK_SIZE, 0.1)
		if sea:   # Sprint 12B: resource nodes stand on dry island land only
			var isp := SeaIslandsS12.island_spot(sea_lay, i, s, 1.0, 101 + i)
			if isp == Vector2.INF:
				continue
			nx = isp.x
			nz = isp.y
		elif not craters.is_empty():
			var csp := _off_rim(Vector2(nx, nz), craters, cx, cz, s, 101 + i, rect)
			if csp == Vector2.INF:
				continue
			nx = csp.x
			nz = csp.y
		# Keep off main trail, out of curved pond, and clear of Cave Entrance
		if has_road and nz > 2.3 and nz < 7.7:
			nz = rect.position.y + (1.4 if i % 2 == 0 else 11.4)
		if water_rect.size.x > 0.0 and pond_radial(Vector2(nx, nz), water_rect) <= 1.12:
			nx = rect.position.x + 1.8
			nz = rect.position.y + 1.8
		if cx == 0 and cz == 0 and Vector2(nx, nz).distance_to(Vector2(CAVE_ENTRANCE_POS.x, CAVE_ENTRANCE_POS.z)) < 3.0:
			nx = 40.5
			nz = 10.6 if i % 2 == 0 else 0.8
		if is_partial and not _point_in_free_rects(Vector2(nx, nz), floor_rects, 1.5):
			continue
		var item_id := "ore_cyan"
		var kind := "frontier_ore"
		var max_charges := 2
		if crater:
			item_id = "ore_cyan"
			kind = "frontier_ore"
		elif b == "giant_root_forest":
			item_id = "fruit_forest" if i % 2 == 1 else "ore_cyan"
			kind = "frontier_gather" if item_id == "fruit_forest" else "frontier_ore"
		elif b == "biolum_wetlands":
			item_id = "wetland_pollen" if i % 2 == 0 else "ore_cyan"
			kind = "frontier_gather" if item_id == "wetland_pollen" else "frontier_ore"
		else:
			item_id = "ore_violet" if i % 2 == 0 else "ore_cyan"
			kind = "frontier_ore"
		nodes.append({
			"id": "fn_%d_%d_%d" % [cx, cz, i],
			"item_id": item_id,
			"kind": kind,
			"position": Vector3(nx, 0.0, nz),
			"max_charges": max_charges,
		})

	# Deterministic scenic biome props, landmarks & curved pond shoreline accents
	var props: Array[Dictionary] = []
	if has_road:
		props.append({"kind": "trail_lamp", "position": Vector3(rect.position.x + 4.0, 0.0, 2.4)})
		props.append({"kind": "trail_lamp", "position": Vector3(rect.position.x + 12.0, 0.0, 7.6)})

	# Pond shoreline rocks, glowing reeds, and floating lilies positioned on the exact curved contour!
	if water_rect.size.x > 0.0:
		for s_i in range(6):
			var ang := float(s_i) * (TAU / 6.0) + _hash_f(cx + s_i, cz, s, 613) * 0.45
			var sp_pt := pond_shore_point(water_rect, ang, 0.92 if s_i % 2 == 0 else 0.86)
			if has_road and sp_pt.y > 2.4 and sp_pt.y < 7.6:
				continue
			var skind := "shore_rock" if s_i % 2 == 0 else "reed"
			props.append({"kind": skind, "position": Vector3(snappedf(sp_pt.x, 0.1), 0.0, snappedf(sp_pt.y, 0.1))})
		for l_i in range(2):
			var lang := 0.8 + float(l_i) * 2.8 + _hash_f(cx, cz + l_i, s, 641) * 0.6
			var lpt := pond_shore_point(water_rect, lang, 0.42)
			props.append({"kind": "pond_lily", "position": Vector3(snappedf(lpt.x, 0.1), 0.0, snappedf(lpt.y, 0.1))})

	# Biome-distinct scenic clusters & landmark (keeps wide Rover & walk corridors clear!)
	var prop_count := 6 + (_hash_i(cx, cz, s, 307) % 3)
	if crater:
		prop_count = 1 + (_hash_i(cx, cz, s, 307) % 2)   # Sprint 12A: 1..2 rocks, the horizon stays open
	elif sea:
		prop_count = 3 + (_hash_i(cx, cz, s, 307) % 2)   # Sprint 12B: 3..4 on the islands (they are small)
	for j in range(prop_count):
		var pu := 0.09 + _hash_f(cx * 17 + j, cz * 19 + j, s, 401 + j) * 0.82
		var pv := 0.09 + _hash_f(cx * 23 + j, cz * 29 + j, s, 503 + j) * 0.82
		var px := snappedf(rect.position.x + pu * CHUNK_SIZE, 0.1)
		var pz := snappedf(rect.position.y + pv * CHUNK_SIZE, 0.1)
		if sea:
			var psp := SeaIslandsS12.island_spot(sea_lay, j + 3, s, 0.8, 401 + j)
			if psp == Vector2.INF:
				continue
			px = psp.x
			pz = psp.y
		elif not craters.is_empty():
			var cpp := _off_rim(Vector2(px, pz), craters, cx, cz, s, 401 + j, rect)
			if cpp == Vector2.INF:
				continue
			px = cpp.x
			pz = cpp.y
		if has_road and pz > 2.1 and pz < 7.9:
			continue
		if water_rect.size.x > 0.0 and pond_radial(Vector2(px, pz), water_rect) <= 1.05:
			continue
		if cx == 0 and cz == 0 and Vector2(px, pz).distance_to(Vector2(CAVE_ENTRANCE_POS.x, CAVE_ENTRANCE_POS.z)) < 3.0:
			continue
		if is_partial and not _point_in_free_rects(Vector2(px, pz), floor_rects, 1.5):
			continue
		var too_close := false
		for nd in nodes:
			if Vector2(px, pz).distance_to(Vector2(nd.position.x, nd.position.z)) < 1.8:
				too_close = true
				break
		if too_close:
			continue
		var pkind := "tree"
		if crater:
			pkind = "rock_low" if j % 2 == 0 else ("crystal_spire" if _hash_i(cx, cz, s, 719) % 3 == 0 else "rock_outcrop")
		elif b == "giant_root_forest":
			match j % 5:
				0: pkind = "giant_tree" if (_hash_i(cx, cz, s, 701) % 2 == 0) else "root_arch"
				1: pkind = "flora_cups"
				2: pkind = "rock_low"
				3: pkind = "tree"
				_: pkind = "flora_fibers"
		elif b == "biolum_wetlands":
			match j % 4:
				0: pkind = "spring_landmark" if (_hash_i(cx, cz, s, 709) % 2 == 0) else "reed"
				1: pkind = "flora_fins"
				2: pkind = "rock_low"
				_: pkind = "reed"
		else:
			match j % 4:
				0: pkind = "crystal_spire"
				1: pkind = "rock_outcrop"
				2: pkind = "spore_crystal"
				_: pkind = "rock_low"
		props.append({"kind": pkind, "position": Vector3(px, 0.0, pz)})

	# Deterministic, bounded Frontier wildlife (max 2 per full chunk, 0 on narrow partial strips)
	var wildlife: Array[Dictionary] = []
	if not is_partial and not crater:   # Sprint 12A: the Crater Plains are quiet (no ambient wildlife)
		if sea:
			# Sprint 12B: the wetland moths hover over the first island (harmless fliers, the strider's prey)
			var ic: Vector2 = (sea_lay.islands[0] as Dictionary).c
			wildlife.append({"id": "fw_%d_%d_0" % [cx, cz], "species": "wetland_moth",
				"home": Vector3(ic.x - 0.8, 0.65, ic.y), "anchor": Vector3(ic.x, 0.65, ic.y)})
			wildlife.append({"id": "fw_%d_%d_1" % [cx, cz], "species": "wetland_moth",
				"home": Vector3(ic.x + 1.0, 0.72, ic.y + 0.4), "anchor": Vector3(ic.x, 0.72, ic.y)})
		elif b == "biolum_wetlands" and water_rect.size.x > 0.0:
			var wc := water_rect.get_center()
			wildlife.append({
				"id": "fw_%d_%d_0" % [cx, cz],
				"species": "wetland_moth",
				"home": Vector3(wc.x - 0.8, 0.65, wc.y),
				"anchor": Vector3(wc.x, 0.65, wc.y),
			})
			wildlife.append({
				"id": "fw_%d_%d_1" % [cx, cz],
				"species": "wetland_moth",
				"home": Vector3(wc.x + 1.0, 0.72, wc.y + 0.4),
				"anchor": Vector3(wc.x, 0.72, wc.y),
			})
		elif b == "giant_root_forest":
			var gx := rect.position.x + (4.5 if cx != 0 else 7.2)
			var gz := rect.position.y + (12.2 if has_road else 7.5)
			var water_goal := Vector3(gx + 3.2, 0.0, gz - 1.4)
			wildlife.append({
				"id": "fw_%d_%d_0" % [cx, cz],
				"species": "moss_shellback",
				"home": Vector3(gx, 0.0, gz),
				"anchor": water_goal,
			})
			if (_hash_i(cx, cz, s, 811) % 2 == 0) or (cx == 0 and cz == 0):
				wildlife.append({
					"id": "fw_%d_%d_1" % [cx, cz],
					"species": "moss_shellback",
					"home": Vector3(rect.position.x + 11.8, 0.0, rect.position.y + (11.6 if has_road else 10.5)),
					"anchor": Vector3(rect.position.x + 9.2, 0.0, rect.position.y + (10.2 if has_road else 8.8)),
				})
		else:
			var sx := rect.position.x + 8.0
			var sz := rect.position.y + (12.0 if has_road else 8.0)
			wildlife.append({
				"id": "fw_%d_%d_0" % [cx, cz],
				"species": "shard_strider",
				"home": Vector3(sx, 0.0, sz),
				"anchor": Vector3(sx + 2.4, 0.0, sz - 1.2),
			})

	# Deterministic Phase 4J biome harvestable trees, rocks & glowing flora (permanent IDs, freed on chunk unload)
	var harvest_nodes: Array[Dictionary] = []
	if not is_partial:
		var hcount := 2 + (_hash_i(cx, cz, s, 919) % 2)   # 2..3 per full chunk
		if crater:
			hcount = 1 + (_hash_i(cx, cz, s, 919) % 2)    # Sprint 12A: 1..2 basalt / crystal outcrops
		for hi in range(hcount):
			var hx := 0.0
			var hz := 0.0
			var placed := false
			for attempt in range(8):
				var salt_u := 941 + hi * 17 + attempt * 31
				var salt_v := 977 + hi * 19 + attempt * 37
				var hu := 0.12 + _hash_f(cx * 13 + hi + attempt, cz * 7 + hi, s, salt_u) * 0.76
				var hv := 0.12 + _hash_f(cx * 5 + hi, cz * 17 + hi + attempt, s, salt_v) * 0.76
				hx = snappedf(rect.position.x + hu * CHUNK_SIZE, 0.1)
				hz = snappedf(rect.position.y + hv * CHUNK_SIZE, 0.1)
				if sea:
					var hsp := SeaIslandsS12.island_spot(sea_lay, hi * 3 + attempt + 7, s, 1.0, salt_u)
					if hsp == Vector2.INF:
						continue
					hx = hsp.x
					hz = hsp.y
				if CratersS12.on_rim_list(Vector2(hx, hz), craters, 0.7):
					continue
				if has_road and hz > 2.0 and hz < 8.0:
					hz = rect.position.y + (1.2 if (hi + attempt) % 2 == 0 else 11.8)
				if water_rect.size.x > 0.0 and pond_radial(Vector2(hx, hz), water_rect) <= 1.18:
					continue
				if cx == 0 and cz == 0 and Vector2(hx, hz).distance_to(Vector2(CAVE_ENTRANCE_POS.x, CAVE_ENTRANCE_POS.z)) < 3.4:
					continue
				if cx == 0 and cz == 0 and hx > 38.5 and hx < 43.5 and hz < 3.0:
					continue
				var h_clear := true
				for nd in nodes:
					if Vector2(hx, hz).distance_to(Vector2(nd.position.x, nd.position.z)) < 1.8:
						h_clear = false
						break
				if h_clear:
					for pr in props:
						if Vector2(hx, hz).distance_to(Vector2(pr.position.x, pr.position.z)) < 1.5:
							h_clear = false
							break
				if h_clear:
					for prev_h in harvest_nodes:
						if Vector2(hx, hz).distance_to(Vector2(prev_h.position.x, prev_h.position.z)) < 2.0:
							h_clear = false
							break
				if h_clear:
					placed = true
					break
			if not placed:
				continue
			var h_item := "alien_wood"
			var h_type := "tree"
			var h_charges := 3
			if crater:
				if hi % 2 == 0:
					h_item = "basalt_core"; h_type = "rock"; h_charges = 3
				else:
					h_item = "crystal_fragment"; h_type = "vein"; h_charges = 2
			elif b == "giant_root_forest":
				match hi % 3:
					0: h_item = "alien_wood"; h_type = "tree"; h_charges = 3
					1: h_item = "lumina_sap"; h_type = "tree"; h_charges = 3
					_: h_item = "spore_dust"; h_type = "flora"; h_charges = 2
			elif b == "biolum_wetlands":
				match hi % 3:
					0: h_item = "bio_filament"; h_type = "flora"; h_charges = 3
					1: h_item = "lumina_sap"; h_type = "tree"; h_charges = 3
					_: h_item = "shed_shell"; h_type = "flora"; h_charges = 2
			else:
				match hi % 3:
					0: h_item = "basalt_core"; h_type = "rock"; h_charges = 3
					1: h_item = "crystal_fragment"; h_type = "vein"; h_charges = 3
					_: h_item = "alien_wood"; h_type = "tree"; h_charges = 2
			harvest_nodes.append({
				"id": "fh_%d_%d_%d" % [cx, cz, hi],
				"item_id": h_item,
				"type": h_type,
				"position": Vector3(hx, 0.0, hz),
				"max_charges": h_charges,
			})

	# Phase 4O: settlements and dungeon gates are handcrafted clearings on Frontier floor:
	# nothing procedural spawns inside them (the floor, road lamps and ponds stay). Wetland
	# moths are harmless wind-riding fliers and stay: they are the strider's prey (4N hunts).
	if overlaps_civ_clearing(rect):
		nodes = nodes.filter(func(n: Dictionary) -> bool: return not in_civ_clearing(n.position))
		harvest_nodes = harvest_nodes.filter(func(n: Dictionary) -> bool: return not in_civ_clearing(n.position))
		props = props.filter(func(n: Dictionary) -> bool: return String(n.kind) == "trail_lamp" or not in_civ_clearing(n.position))
		wildlife = wildlife.filter(func(n: Dictionary) -> bool: return String(n.species) == "wetland_moth" or (not in_civ_clearing(n.home) and not in_civ_clearing(n.anchor)))
	return {
		"key": chunk_key(cx, cz),
		"cx": cx,
		"cz": cz,
		"rect": rect,
		"floor_rects": floor_rects,
		"is_partial": is_partial,
		"biome": b,
		"has_road": has_road,
		"water_rect": water_rect,
		"sea": sea,
		"sea_layout": sea_lay,
		"craters": craters,
		"nodes": nodes,
		"harvest_nodes": harvest_nodes,
		"props": props,
		"wildlife": wildlife,
	}


## Sprint 12B: `p` if it is off every crater rim band, else the first seeded spot in the chunk that is (Vector2.INF if none).
static func _off_rim(p: Vector2, craters: Array, cx: int, cz: int, s: int, salt: int, rect: Rect2) -> Vector2:
	if not CratersS12.on_rim_list(p, craters, 0.7):
		return p
	for k in 10:
		var q := Vector2(snappedf(rect.position.x + (0.12 + _hash_f(cx * 3 + k, cz * 7 - k, s, salt + 37 * k) * 0.76) * CHUNK_SIZE, 0.1),
			snappedf(rect.position.y + (0.12 + _hash_f(cx * 5 - k, cz * 3 + k, s, salt + 53 * k) * 0.76) * CHUNK_SIZE, 0.1))
		if not CratersS12.on_rim_list(q, craters, 0.7):
			return q
	return Vector2.INF


## Phase 4O clearings: settlement rects (+1.5 m) and a 3 m circle round each dungeon gate.
static var _civ_rects: Array = []
static var _civ_gates: Array = []


static func _load_civ() -> void:
	if not _civ_rects.is_empty():
		return
	var c := CivDB.load_default()
	for r: Rect2 in c.settlement_rects():
		_civ_rects.append(r.grow(1.5))
	for did in c.dungeons():
		var g: Array = c.dungeon(did).get("gate", [0.0, 0.0])
		_civ_gates.append(Vector2(float(g[0]), float(g[1])))


static func in_civ_clearing(p: Vector3) -> bool:
	_load_civ()
	var q := Vector2(p.x, p.z)
	for r: Rect2 in _civ_rects:
		if r.has_point(q):
			return true
	for g: Vector2 in _civ_gates:
		if g.distance_to(q) < 3.0:
			return true
	return false


static func overlaps_civ_clearing(chunk: Rect2) -> bool:
	_load_civ()
	for r: Rect2 in _civ_rects:
		if chunk.intersects(r):
			return true
	for g: Vector2 in _civ_gates:
		if chunk.grow(3.0).has_point(g):
			return true
	return false


func mark_discovered(cx: int, cz: int) -> bool:
	var k := chunk_key(cx, cz)
	if discovered.has(k):
		return false
	discovered[k] = true
	return true


func node_charges_left(node_id: String, max_charges: int) -> int:
	if not node_deltas.has(node_id):
		return max_charges
	return int(node_deltas[node_id].charges)


func harvest_node(node_id: String, item_id: String, max_charges: int, bag: Inventory) -> Dictionary:
	var left := node_charges_left(node_id, max_charges)
	if left <= 0:
		return {"ok": false, "reason": "Depleted (regenerating)"}
	if bag.space_for(item_id) < 1:
		return {"ok": false, "reason": "Bag full"}
	bag.add(item_id, 1)
	var new_left := left - 1
	node_deltas[node_id] = {
		"charges": new_left,
		"regen_ms": REGEN_MS if new_left < max_charges else 0,
		"max_charges": max_charges,
	}
	return {"ok": true, "item_id": item_id, "charges_left": new_left}


## Exact curved-shoreline radial distance matching shaders/frontier_pond.gdshader.
## <= POND_WATER_RADIUS (0.78) is SWIM water; 0.78..1.00 is dry mossy shore bank; > 1.00 is land.
static func pond_radial(pos_xz: Vector2, water_rect: Rect2) -> float:
	if water_rect.size.x <= 0.01 or water_rect.size.y <= 0.01:
		return 99.0
	var u := (pos_xz.x - water_rect.position.x) / water_rect.size.x
	var v := (pos_xz.y - water_rect.position.y) / water_rect.size.y
	var c := Vector2((u - 0.5) * 2.0, (v - 0.5) * 2.0)
	var pinch := 0.16 * sin(c.y * 3.1 + 0.6) * (1.0 if c.x > 0.0 else -0.6)
	var w := Vector2(c.x + pinch, c.y)
	var ang := atan2(w.y, w.x)
	return w.length() + 0.08 * sin(ang * 3.0 + 1.1) + 0.045 * cos(ang * 5.0 - 0.7)


static func pond_shore_point(water_rect: Rect2, angle: float, target_radial := 0.90) -> Vector2:
	var c_dir := Vector2(cos(angle), sin(angle))
	# Estimate local contour offset along ray and invert pinch cleanly
	var ripple := 0.08 * sin(angle * 3.0 + 1.1) + 0.045 * cos(angle * 5.0 - 0.7)
	var r := maxf(0.35, target_radial - ripple)
	var w := c_dir * r
	var pinch := 0.16 * sin(w.y * 3.1 + 0.6) * (1.0 if w.x > 0.0 else -0.6)
	var c := Vector2(w.x - pinch, w.y)
	var u := c.x * 0.5 + 0.5
	var v := c.y * 0.5 + 0.5
	return Vector2(water_rect.position.x + u * water_rect.size.x, water_rect.position.y + v * water_rect.size.y)


func water_blocks_footprint(corners: Array[Vector2], center_xz: Vector2, cx: int, cz: int) -> bool:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	if SeaIslandsS12.is_sea_chunk(cx, cz, s):   # Sprint 12B: any sea water under the footprint (centre, corners, edge midpoints)
		var pts: Array[Vector2] = [center_xz]
		pts.append_array(corners)
		for i in range(corners.size()):
			pts.append((corners[i] + corners[(i + 1) % corners.size()]) * 0.5)
		for pt in pts:
			if SeaIslandsS12.water_at(pt, s):
				return true
		return false
	var spec := generate_chunk_spec(cx, cz)
	var wr: Rect2 = spec.water_rect
	if wr.size.x <= 0.0:
		return false
	if pond_radial(center_xz, wr) <= POND_BUILD_RADIUS:
		return true
	for pt in corners:
		if pond_radial(pt, wr) <= POND_BUILD_RADIUS:
			return true
	for i in range(corners.size()):
		var mid := (corners[i] + corners[(i + 1) % corners.size()]) * 0.5
		if pond_radial(mid, wr) <= POND_BUILD_RADIUS:
			return true
	return false


func water_at(pos: Vector3) -> bool:
	if not is_in_frontier(pos):
		return false
	var c := world_to_chunk(pos)
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	if SeaIslandsS12.is_sea_chunk(c.x, c.y, s):   # Sprint 12B Shallow Sea (cached layout, no spec rebuild)
		return SeaIslandsS12.water_at(Vector2(pos.x, pos.z), s)
	var wr := pond_rect(c.x, c.y)
	return wr.size.x > 0.0 and pond_radial(Vector2(pos.x, pos.z), wr) <= POND_WATER_RADIUS


## The chunk's wetland pond rect (Rect2() when none), cached per seed: water_at runs every physics tick.
var _pond_cache: Dictionary = {}
var _pond_cache_seed := -1


func pond_rect(cx: int, cz: int) -> Rect2:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	if _pond_cache_seed != s:
		_pond_cache.clear()
		_pond_cache_seed = s
	var k := Vector2i(cx, cz)
	if not _pond_cache.has(k):
		_pond_cache[k] = generate_chunk_spec(cx, cz).water_rect
	return _pond_cache[k]


## Sprint 12B: crater rims / floors block a Build Mode footprint (centre, corners and edge midpoints).
func crater_blocks_footprint(corners: Array[Vector2], center_xz: Vector2, cx: int, cz: int) -> bool:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	if BiomeMapS12.chunk_biome(cx, cz, s) != BiomeMapS12.CRATER:
		return false
	var spec := generate_chunk_spec(cx, cz)
	if (spec.get("craters", []) as Array).is_empty():
		return false
	var pts: Array[Vector2] = [center_xz]
	pts.append_array(corners)
	for i in range(corners.size()):
		pts.append((corners[i] + corners[(i + 1) % corners.size()]) * 0.5)
	for pt in pts:
		if CratersS12.in_crater(pt, spec, 0.2):
			return true
	return false


func tick(delta: float, on_home_planet: bool) -> void:
	if not on_home_planet or delta <= 0.0 or node_deltas.is_empty():
		return
	_ms_accum += delta * 1000.0
	var whole := int(floor(_ms_accum))
	if whole <= 0:
		return
	_ms_accum -= float(whole)
	tick_ms(whole, true)


func tick_ms(dt_ms: int, on_home_planet: bool) -> void:
	if not on_home_planet or dt_ms <= 0:
		return
	var to_clear := []
	for nid in node_deltas:
		var d: Dictionary = node_deltas[nid]
		var mc := int(d.get("max_charges", 2))
		if int(d.charges) >= mc:
			to_clear.append(nid)
			continue
		d.regen_ms = maxi(0, int(d.regen_ms) - dt_ms)
		if int(d.regen_ms) == 0:
			d.charges = mini(mc, int(d.charges) + 1)
			if int(d.charges) < mc:
				d.regen_ms = REGEN_MS
			else:
				to_clear.append(nid)
	for nid in to_clear:
		node_deltas.erase(nid)


# --- Delta-Only SaveV3 Serialization ---------------------------------------

func to_dict() -> Dictionary:
	var disc := discovered.keys()
	disc.sort()
	var deltas := {}
	var nids := node_deltas.keys()
	nids.sort()
	for nid in nids:
		var d: Dictionary = node_deltas[nid]
		deltas[nid] = {
			"charges": int(d.charges),
			"regen_ms": int(d.regen_ms),
			"max_charges": int(d.get("max_charges", 2)),
		}
	return {
		"world_seed": int(world_seed),
		"generator_version": int(generator_version),
		"discovered": disc,
		"node_deltas": deltas,
	}


static func _is_whole_int(v) -> bool:
	return (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and float(v) == float(int(v))


func load_dict(d) -> PackedStringArray:
	var errs := PackedStringArray()
	if typeof(d) != TYPE_DICTIONARY:
		errs.append("frontier must be a Dictionary")
		return errs
	var allowed := ["world_seed", "generator_version", "discovered", "node_deltas"]
	for k in d:
		if not (String(k) in allowed):
			errs.append("frontier: unknown field '%s'" % String(k))
	if not d.has("world_seed") or not _is_whole_int(d.world_seed) or int(d.world_seed) < 0:
		errs.append("frontier: bad world_seed")
	if not d.has("generator_version") or not _is_whole_int(d.generator_version) or int(d.generator_version) < 1:
		errs.append("frontier: bad generator_version")
	var disc_in = d.get("discovered", [])
	if typeof(disc_in) != TYPE_ARRAY:
		errs.append("frontier: discovered must be Array")
	var del_in = d.get("node_deltas", {})
	if typeof(del_in) != TYPE_DICTIONARY:
		errs.append("frontier: node_deltas must be Dictionary")
	var rebuilt_disc := {}
	if typeof(disc_in) == TYPE_ARRAY:
		for k in disc_in:
			rebuilt_disc[String(k)] = true
	var rebuilt_del := {}
	if typeof(del_in) == TYPE_DICTIONARY:
		for nid in del_in:
			var rec = del_in[nid]
			if typeof(rec) != TYPE_DICTIONARY:
				errs.append("frontier: bad delta for %s" % String(nid))
				continue
			if not _is_whole_int(rec.get("charges", -1)) or int(rec.get("charges", -1)) < 0:
				errs.append("frontier: bad charges for %s" % String(nid))
				continue
			if not _is_whole_int(rec.get("regen_ms", -1)) or int(rec.get("regen_ms", -1)) < 0:
				errs.append("frontier: bad regen_ms for %s" % String(nid))
				continue
			rebuilt_del[String(nid)] = {
				"charges": int(rec.charges),
				"regen_ms": int(rec.regen_ms),
				"max_charges": int(rec.get("max_charges", 2)),
			}
	if errs.is_empty():
		world_seed = int(d.world_seed)
		generator_version = int(d.generator_version)
		discovered = rebuilt_disc
		node_deltas = rebuilt_del
		_ms_accum = 0.0
	return errs
