class_name SeaIslandsS12
extends RefCounted
## Sprint 12B Shallow Sea & Islands (rules only, no scene nodes).
##
## A "sea chunk" is a full Frontier chunk of the Shallow Sea macro biome (BiomeMapS12.SEA) outside the protected
## starter valley, off the main road (cz == 0, cx >= 0), not partial and at least SEA_CIV_MARGIN_M from every settlement
## / dungeon-gate clearing. Everything else keeps the pre-S12B wetlands pond. A sea chunk is open water (swim, at the
## existing swim speed: there is no drowning) except its dry land:
##   * 1..2 islands: wobbly discs (island_edge) with 2..3 low limestone crags on the rim (solid, < 1 m tall);
##   * sandbars: wadeable 2.1 m wide strips (walk, never swim) joining the chunk's two islands, and from an island to
##     the midpoint of a chunk edge. An edge link is decided once per edge (both chunks agree), so neighbouring sea
##     chunks join into multi-chunk island chains;
##   * beach bands along every edge that faces a non-sea chunk (the coast) and quarter-disc beach patches in a corner
##     whose diagonal neighbour is land while both side neighbours are sea (no water notch touches land).
## The layout is a pure function of (world seed, chunk) and cached per seed. All shapes stay inside the chunk.

const SALT := 12201
const SEA_CIV_MARGIN_M := 8.0          # a settlement / gate clearing keeps a land ring (its chunk and close neighbours)
const BAR_HALF_W := 1.05               # sandbar half width (m)
const BEACH_M := 1.5                   # coast beach depth (m) ...
const BEACH_W2 := 0.45                 # ... + cos(2 * TAU * t / 16) wobble
const BEACH_W3 := 0.2                  # ... + cos(3 * TAU * t / 16) wobble (symmetric: the same strip fits all 4 edges)
const CORNER_R := 2.15                 # corner beach patch radius == the beach depth at a corner (edges meet exactly)
const LINK_PCT := 60                   # chance (%) an edge gets a sandbar link
const CRAG_R := 0.42                   # crag collider radius (m)
const VARIANTS := 4                    # island outline variants (shared meshes)
const EDGES := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]   # W, E, N, S

static var _cache: Dictionary = {}     # seed -> {Vector2i: layout}
static var _sea_cache: Dictionary = {} # seed -> {Vector2i: bool}


static func _seed(world_seed: int) -> int:
	return world_seed if world_seed > 0 else FrontierState.DEFAULT_SEED


static func _h(x: int, z: int, s: int, salt: int) -> int:
	return absi(FrontierState._hash_i(x, z, s, salt))


static func _hf(x: int, z: int, s: int, salt: int) -> float:
	return FrontierState._hash_f(x, z, s, salt)


## True when canonical-or-raw chunk (cx, cz) is open Shallow Sea (see the class notes).
static func is_sea_chunk(cx: int, cz: int, world_seed: int) -> bool:
	var s := _seed(world_seed)
	var c := WorldWrap.wrap_chunk(cx, cz)
	if not _sea_cache.has(s):
		_sea_cache[s] = {}
	var cache: Dictionary = _sea_cache[s]
	if cache.has(c):
		return bool(cache[c])
	var sea := false
	if not BiomeMapS12.in_legacy_valley(c.x, c.y) and not (c.y == 0 and c.x >= 0) and not FrontierState.is_reserved(c.x, c.y) \
			and FrontierState.has_frontier_floor(c.x, c.y) and BiomeMapS12.chunk_biome(c.x, c.y, s) == BiomeMapS12.SEA:
		sea = not FrontierState.overlaps_civ_clearing(FrontierState.chunk_rect(c.x, c.y).grow(SEA_CIV_MARGIN_M))
	cache[c] = sea
	return sea


## The island outline radius factor at angle `ang` for outline variant `v` (1.0 = nominal radius).
static func island_edge(ang: float, v: int) -> float:
	return 1.0 + 0.09 * sin(3.0 * ang + float(v) * 1.7) + 0.05 * cos(5.0 * ang - float(v) * 0.9)


## Beach depth (m) at distance `t` (0..16) along a coast edge.
static func beach_depth(t: float) -> float:
	var u := t / FrontierState.CHUNK_SIZE
	return BEACH_M + BEACH_W2 * cos(TAU * 2.0 * u) + BEACH_W3 * cos(TAU * 3.0 * u)


## Symmetric per-edge link decision: the east edge of (cx, cz) is the west edge of (cx + 1, cz).
static func _edge_linked(cx: int, cz: int, dir: Vector2i, s: int) -> bool:
	var a := Vector2i(cx, cz)
	if dir.x < 0 or dir.y < 0:
		a = WorldWrap.wrap_chunk(cx + dir.x, cz + dir.y)
	var axis := 0 if dir.x != 0 else 1
	return _h(a.x * 2 + axis, a.y, s, SALT + 7) % 100 < LINK_PCT


## Cached layout of chunk (cx, cz): {sea: false} or {sea, cx, cz, islands[{c, r, v, crags[{p, v, yaw}]}],
## bars[{a, b}], pads[Vector2], coast[bool W, E, N, S], corners[{p, q}]} (world-space Vector2; q = quadrant 0..3).
static func layout(cx: int, cz: int, world_seed: int) -> Dictionary:
	var s := _seed(world_seed)
	var c := WorldWrap.wrap_chunk(cx, cz)
	if not _cache.has(s):
		_cache[s] = {}
	var cache: Dictionary = _cache[s]
	if cache.has(c):
		return cache[c]
	var out := _build(c.x, c.y, s)
	cache[c] = out
	return out


static func clear_cache() -> void:
	_cache.clear()
	_sea_cache.clear()


static func _build(cx: int, cz: int, s: int) -> Dictionary:
	if not is_sea_chunk(cx, cz, s):
		return {"sea": false}
	var rect := FrontierState.chunk_rect(cx, cz)
	var o := rect.position
	var islands: Array = []
	if _h(cx, cz, s, SALT) % 100 < 45:
		var r := 4.0 + _hf(cx, cz, s, SALT + 1) * 1.3
		var cc := o + Vector2(8.0 + (_hf(cx, cz, s, SALT + 2) - 0.5) * 2.0, 8.0 + (_hf(cx, cz, s, SALT + 3) - 0.5) * 2.0)
		islands.append({"c": _snap(cc), "r": snappedf(r, 0.01), "v": _h(cx, cz, s, SALT + 4) % VARIANTS})
	else:
		var diag := _h(cx, cz, s, SALT + 5) % 2
		var spots := [Vector2(4.7, 4.7), Vector2(11.3, 11.3)] if diag == 0 else [Vector2(11.3, 4.7), Vector2(4.7, 11.3)]
		for i in 2:
			var r := 2.7 + _hf(cx + i, cz, s, SALT + 11) * 0.6
			var j := Vector2((_hf(cx, cz + i, s, SALT + 12) - 0.5) * 0.6, (_hf(cx + i, cz + i, s, SALT + 13) - 0.5) * 0.6)
			islands.append({"c": _snap(o + spots[i] + j), "r": snappedf(r, 0.01), "v": _h(cx + i, cz, s, SALT + 14) % VARIANTS})
	var bars: Array = []
	if islands.size() == 2:
		bars.append({"a": islands[0].c, "b": islands[1].c})
	var coast: Array = []
	var pads: Array = []
	for di in EDGES.size():
		var d: Vector2i = EDGES[di]
		var n := WorldWrap.wrap_chunk(cx + d.x, cz + d.y)
		var land := not is_sea_chunk(n.x, n.y, s)
		coast.append(land)
		if not _edge_linked(cx, cz, d, s):
			continue
		var mid := rect.get_center() + Vector2(d.x, d.y) * FrontierState.CHUNK_SIZE * 0.5
		var best: Dictionary = islands[0]
		for isl in islands:
			if (isl.c as Vector2).distance_to(mid) < (best.c as Vector2).distance_to(mid):
				best = isl
		bars.append({"a": best.c, "b": mid})
		if not land:
			pads.append(mid)
	# Corner beach patches: diagonal neighbour is land, both side neighbours are sea.
	var corners: Array = []
	var qd := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
	for q in 4:
		var dq: Vector2i = qd[q]
		var side_x: bool = coast[0] if dq.x < 0 else coast[1]
		var side_z: bool = coast[2] if dq.y < 0 else coast[3]
		if side_x or side_z:
			continue
		var dn := WorldWrap.wrap_chunk(cx + dq.x, cz + dq.y)
		if is_sea_chunk(dn.x, dn.y, s):
			continue
		var cp := Vector2(rect.position.x if dq.x < 0 else rect.end.x, rect.position.y if dq.y < 0 else rect.end.y)
		corners.append({"p": cp, "q": q})
	# Crags on each island rim, kept off the sandbar directions.
	for ii in islands.size():
		var isl: Dictionary = islands[ii]
		var crags: Array = []
		var want := 2 + _h(cx + ii, cz, s, SALT + 21) % 2
		var base_a := _hf(cx, cz + ii, s, SALT + 22) * TAU
		for k in 6:
			if crags.size() >= want:
				break
			var a := base_a + float(k) * TAU / 3.0 + (0.45 if k >= 3 else 0.0)
			var clear := true
			for b in bars:
				var bc: Vector2 = isl.c
				if (b.a as Vector2) == bc or (b.b as Vector2) == bc:
					var other: Vector2 = b.b if (b.a as Vector2) == bc else b.a
					var ba := (other - bc).angle()
					if absf(angle_difference(a, ba)) < 0.75:
						clear = false
						break
			if not clear:
				continue
			var rr := float(isl.r) * island_edge(a, int(isl.v)) * 0.8
			crags.append({"p": _snap(isl.c + Vector2(cos(a), sin(a)) * rr), "v": (_h(cx + k, cz + ii, s, SALT + 23)) % 3,
				"yaw": snappedf(_hf(cx + k, cz + ii, s, SALT + 24) * TAU, 0.01)})
		isl["crags"] = crags
	return {"sea": true, "cx": cx, "cz": cz, "rect": rect, "islands": islands, "bars": bars, "pads": pads, "coast": coast, "corners": corners}


static func _snap(p: Vector2) -> Vector2:
	return Vector2(snappedf(p.x, 0.01), snappedf(p.y, 0.01))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-6:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## How far inside island `isl` the point is (m; > 0 inside the outline).
static func island_inset(p: Vector2, isl: Dictionary) -> float:
	var d: Vector2 = p - (isl.c as Vector2)
	var edge := float(isl.r) * island_edge(d.angle(), int(isl.v))
	return edge - d.length()


## True on an island, `inset` metres or more inside its outline (scatter / node placement uses an inset).
static func on_island(p: Vector2, lay: Dictionary, inset := 0.0) -> bool:
	for isl in lay.get("islands", []):
		if island_inset(p, isl) >= inset:
			return true
	return false


## True on a crag's footprint (+ margin).
static func on_crag(p: Vector2, lay: Dictionary, margin := 0.0) -> bool:
	for isl in lay.get("islands", []):
		for cr in isl.get("crags", []):
			if p.distance_to(cr.p) < CRAG_R + margin:
				return true
	return false


## True on dry land or wadeable sand of a sea chunk layout (islands, sandbars, beaches, corner patches).
static func is_dry(p: Vector2, lay: Dictionary) -> bool:
	if not bool(lay.get("sea", false)):
		return true
	if on_island(p, lay):
		return true
	for b in lay.bars:
		if _seg_dist(p, b.a, b.b) <= BAR_HALF_W:
			return true
	for pd in lay.pads:
		if p.distance_to(pd) <= BAR_HALF_W:
			return true
	var rect: Rect2 = lay.rect
	var lx := p.x - rect.position.x
	var lz := p.y - rect.position.y
	var coast: Array = lay.coast
	if coast[0] and lx < beach_depth(lz):
		return true
	if coast[1] and FrontierState.CHUNK_SIZE - lx < beach_depth(lz):
		return true
	if coast[2] and lz < beach_depth(lx):
		return true
	if coast[3] and FrontierState.CHUNK_SIZE - lz < beach_depth(lx):
		return true
	for cn in lay.corners:
		if p.distance_to(cn.p) < CORNER_R:
			return true
	return false


## True when the canonical point is Shallow Sea swim water.
static func water_at(p: Vector2, world_seed: int) -> bool:
	var c := FrontierState.world_to_chunk(Vector3(p.x, 0.0, p.y))
	var lay := layout(c.x, c.y, world_seed)
	if not bool(lay.get("sea", false)):
		return false
	return not is_dry(p, lay)


## Dry island spot for content slot `i` of a sea chunk (`inset` m inside an outline, clear of crags), or Vector2.INF.
static func island_spot(lay: Dictionary, i: int, s: int, inset: float, salt: int) -> Vector2:
	var islands: Array = lay.get("islands", [])
	if islands.is_empty():
		return Vector2.INF
	var cx := int(lay.cx)
	var cz := int(lay.cz)
	for attempt in 10:
		var isl: Dictionary = islands[(i + attempt) % islands.size()]
		var a := _hf(cx * 7 + i, cz * 3 + attempt, s, salt) * TAU
		var f := sqrt(_hf(cx * 5 + attempt, cz * 11 + i, s, salt + 1))
		var room := float(isl.r) * island_edge(a, int(isl.v)) - inset
		if room <= 0.0:
			continue
		var p := _snap((isl.c as Vector2) + Vector2(cos(a), sin(a)) * room * f)
		if island_inset(p, isl) >= inset and not on_crag(p, lay, 0.9):
			return p
	return Vector2.INF
