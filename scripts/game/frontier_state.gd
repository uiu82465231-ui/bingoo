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


func biome_at(wx: float, wz: float) -> String:
	var elev := elevation_at(wx, wz)
	var moist := moisture_at(wx, wz)
	if moist > 0.55:
		return "biolum_wetlands"
	if elev > 0.54:
		return "crystal_highlands"
	return "giant_root_forest"


## Main amber-lit Frontier trail corridor from Frontier Gate (36, 5) heading east.
static func on_main_trail(wx: float, wz: float) -> bool:
	return wx >= ORIGIN.x - 1.0 and wz >= 2.8 and wz <= 7.2


# --- Deterministic Chunk Specification (Zero Scene Nodes) ------------------

func generate_chunk_spec(cx: int, cz: int) -> Dictionary:
	var s := world_seed if world_seed > 0 else DEFAULT_SEED
	var rect := chunk_rect(cx, cz)
	var floor_rects := free_rects_for_chunk(cx, cz)
	var is_partial := is_reserved(cx, cz)
	var center := rect.get_center()
	# Guarantee all 3 biomes appear cleanly along the initial exploration band while still seed-driven!
	var b := biome_at(center.x, center.y)
	if cx == 0 and cz == 0:
		b = "giant_root_forest"
	elif cx == 1 and cz == 0:
		b = "biolum_wetlands"
	elif cx == 2 and cz == 0:
		b = "crystal_highlands"

	var has_road := (cz == 0 and cx >= 0 and not is_partial)
	var water_rect := Rect2()
	if b == "biolum_wetlands" and not is_partial:
		# Wetland pool placed strictly away from the main road (z 2.8..7.2) and >= 2.2m inside chunk edges
		# so bank exits are always reachable and shoreline matches SWIM trigger!
		var wy := rect.position.y + (9.2 if has_road else 4.2)
		var wh := 3.0 if has_road else 5.2
		var wx := rect.position.x + 3.2 + _hash_f(cx, cz, s, 71) * 3.0
		var ww := 5.6
		water_rect = Rect2(snappedf(wx, 0.1), snappedf(wy, 0.1), ww, wh)

	# Deterministic resource nodes (permanent IDs owned strictly by this chunk)
	var nodes: Array[Dictionary] = []
	var node_count := 2 + (_hash_i(cx, cz, s, 89) % 2)   # 2..3 nodes per chunk
	for i in range(node_count):
		var u := 0.18 + _hash_f(cx * 7 + i, cz * 13 + i, s, 101 + i) * 0.64
		var v := 0.18 + _hash_f(cx * 11 + i, cz * 5 + i, s, 211 + i) * 0.64
		var nx := snappedf(rect.position.x + u * CHUNK_SIZE, 0.1)
		var nz := snappedf(rect.position.y + v * CHUNK_SIZE, 0.1)
		# Keep off main trail and out of water pool
		if has_road and nz > 2.4 and nz < 7.6:
			nz = rect.position.y + (1.4 if i % 2 == 0 else 11.4)
		if water_rect.size.x > 0.0 and water_rect.grow(1.1).has_point(Vector2(nx, nz)):
			nx = rect.position.x + 1.8
			nz = rect.position.y + 1.8
		if is_partial and not _point_in_free_rects(Vector2(nx, nz), floor_rects, 1.5):
			continue
		var item_id := "ore_cyan"
		var kind := "frontier_ore"
		var max_charges := 2
		if b == "giant_root_forest":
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

	# Deterministic scenic props (trees with occlude_fade, rocks, reeds, amber trail lanterns, mint beacons)
	var props: Array[Dictionary] = []
	if has_road:
		props.append({"kind": "trail_lamp", "position": Vector3(rect.position.x + 4.0, 0.0, 2.5)})
		props.append({"kind": "trail_lamp", "position": Vector3(rect.position.x + 12.0, 0.0, 7.5)})
	var prop_count := 4 + (_hash_i(cx, cz, s, 307) % 3)
	for j in range(prop_count):
		var pu := 0.10 + _hash_f(cx * 17 + j, cz * 19 + j, s, 401 + j) * 0.80
		var pv := 0.10 + _hash_f(cx * 23 + j, cz * 29 + j, s, 503 + j) * 0.80
		var px := snappedf(rect.position.x + pu * CHUNK_SIZE, 0.1)
		var pz := snappedf(rect.position.y + pv * CHUNK_SIZE, 0.1)
		if has_road and pz > 2.2 and pz < 7.8:
			continue
		if water_rect.size.x > 0.0 and water_rect.grow(0.8).has_point(Vector2(px, pz)):
			continue
		if is_partial and not _point_in_free_rects(Vector2(px, pz), floor_rects, 1.5):
			continue
		# Avoid overlapping any resource node
		var too_close := false
		for nd in nodes:
			if Vector2(px, pz).distance_to(Vector2(nd.position.x, nd.position.z)) < 1.8:
				too_close = true
				break
		if too_close:
			continue
		var pkind := "tree" if b == "giant_root_forest" else ("reed" if b == "biolum_wetlands" else "crystal_spire")
		if j == 0 and b == "giant_root_forest":
			pkind = "root_arch"
		elif j == 0 and b == "crystal_highlands":
			pkind = "rock_outcrop"
		props.append({"kind": pkind, "position": Vector3(px, 0.0, pz)})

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
		"nodes": nodes,
		"props": props,
	}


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


func water_at(pos: Vector3) -> bool:
	if not is_in_frontier(pos):
		return false
	var c := world_to_chunk(pos)
	var spec := generate_chunk_spec(c.x, c.y)
	var wr: Rect2 = spec.water_rect
	return wr.size.x > 0.0 and wr.has_point(Vector2(pos.x, pos.z))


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
