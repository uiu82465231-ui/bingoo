class_name BiomeMapS12
extends RefCounted
## Sprint 12A macro-biome field (pure, deterministic per world seed, seamless on the WorldWrap torus).
## The home-planet surface is cut into large regions of four biomes:
##   crater_plains      Crater Plains          ~33 %  vast, quiet regolith plains (new)
##   giant_root_forest  Glow Forest            ~25 %  (internal id kept for SaveV3 / tests)
##   biolum_wetlands    Shallow Sea & Islands  ~22 %  (internal id kept)
##   crystal_highlands  Crystal Highlands      ~20 %
## Method: a jittered grid of CELLS x CELLS seed points over the torus (one point per ~129 m cell, ~8 chunks), each point carrying
## a biome picked by a seeded hash with the weights above; a chunk takes the biome of the nearest point measured with
## WorldWrap distances after a small periodic domain warp (integer wave numbers over the circumference, so the field is exactly
## periodic: no seam where the world wraps). Neighbouring cells of one biome merge into regions of 100..300+ m.
## Biomes are chunk-aligned: every point of a chunk has the chunk's biome (FrontierState.biome_at delegates here).
## Protected starter valley: chunks cx -1..2, cz -2..2 keep the pre-Sprint 12 noise biome (FrontierState.legacy_biome_at) so every
## 4I / 4T / 4U / S5 / Web QA route around the landing, the Frontier Gate, Beacon B and the first settlements stays exactly as it
## was (legacy_biome_at), with (0,0) Glow Forest, (1,0) Shallow Sea, (2,0) Crystal Highlands forced; the Crater Plains start east of it
## (chunks cx 3..4, cz -1..1 forced, and the macro cell nearest (4, 0) is crater plains).

const CRATER := "crater_plains"
const FOREST := "giant_root_forest"
const SEA := "biolum_wetlands"
const HIGHLANDS := "crystal_highlands"
const IDS := [CRATER, FOREST, SEA, HIGHLANDS]
const NAMES := {CRATER: "Crater Plains", FOREST: "Glow Forest", SEA: "Shallow Sea & Islands", HIGHLANDS: "Crystal Highlands"}
## Map / minimap / HUD colours (readable on the dark map frame).
const COLORS := {CRATER: Color(0.66, 0.66, 0.70), FOREST: Color(0.30, 0.72, 0.46), SEA: Color(0.22, 0.58, 0.86), HIGHLANDS: Color(0.66, 0.46, 0.92)}
## Cumulative weights (permille): crater 330, forest 250, sea 220, highlands 200.
const WEIGHTS := [[CRATER, 330], [FOREST, 580], [SEA, 800], [HIGHLANDS, 1000]]

const CELLS := 16                                   # 16 x 16 seed points over the 2064 m torus (129 m cells)
const WARP_M := 38.0                                # domain-warp amplitude (organic edges)
const SALT_POINT := 12011
const SALT_BIOME := 12013
const SALT_WARP := 12017
const LEGACY_CX := Vector2i(-1, 2)                  # starter valley (inclusive)
const LEGACY_CZ := Vector2i(-2, 2)
const CRATER_START_CX := Vector2i(3, 4)             # guaranteed crater plains right east of the starter valley
const CRATER_START_CZ := Vector2i(-1, 1)
const CRATER_ANCHOR_CHUNK := Vector2i(4, 0)

static var _cache: Dictionary = {}                  # seed -> {points: PackedVector2Array, biomes: PackedStringArray, crater_cell: int, chunks: {}}


static func display_name(id: String) -> String:
	return String(NAMES.get(id, id.replace("_", " ").capitalize()))


static func color_of(id: String) -> Color:
	return COLORS.get(id, Color(0.4, 0.45, 0.5))


static func _seed(world_seed: int) -> int:
	return world_seed if world_seed > 0 else FrontierState.DEFAULT_SEED


static func _field(world_seed: int) -> Dictionary:
	var s := _seed(world_seed)
	if _cache.has(s):
		return _cache[s]
	var cell := WorldWrap.WIDTH / float(CELLS)
	var pts := PackedVector2Array()
	var bio := PackedStringArray()
	for j in CELLS:
		for i in CELLS:
			var jx := 0.15 + 0.7 * FrontierState._hash_f(i, j, s, SALT_POINT)
			var jz := 0.15 + 0.7 * FrontierState._hash_f(i, j, s, SALT_POINT + 1)
			pts.append(Vector2(WorldWrap.MIN_X + (float(i) + jx) * cell, WorldWrap.MIN_Z + (float(j) + jz) * cell))
			var r := absi(FrontierState._hash_i(i, j, s, SALT_BIOME)) % 1000
			var b := HIGHLANDS
			for w in WEIGHTS:
				if r < int(w[1]):
					b = String(w[0])
					break
			bio.append(b)
	var f := {"points": pts, "biomes": bio, "chunks": {}}
	_cache[s] = f
	# the macro cell nearest the crater anchor (east of the starter valley) is always Crater Plains
	var anchor := FrontierState.chunk_rect(CRATER_ANCHOR_CHUNK.x, CRATER_ANCHOR_CHUNK.y).get_center()
	bio[_nearest_cell(f, _warp(anchor, s))] = CRATER
	f.biomes = bio
	return f


## Periodic domain warp: integer wave numbers over the circumference keep the field exactly periodic on the torus.
static func _warp(p: Vector2, s: int) -> Vector2:
	var u := TAU * (p.x - WorldWrap.MIN_X) / WorldWrap.WIDTH
	var v := TAU * (p.y - WorldWrap.MIN_Z) / WorldWrap.HEIGHT
	var ph := float(absi(FrontierState._hash_i(1, 2, s, SALT_WARP)) % 628) / 100.0
	var ph2 := float(absi(FrontierState._hash_i(3, 4, s, SALT_WARP)) % 628) / 100.0
	var dx := WARP_M * (0.6 * sin(5.0 * v + ph) + 0.4 * sin(11.0 * u + 9.0 * v + ph2))
	var dz := WARP_M * (0.6 * sin(5.0 * u + ph2) + 0.4 * sin(9.0 * u - 11.0 * v + ph))
	return WorldWrap.wrap_xz(p + Vector2(dx, dz))


static func _nearest_cell(f: Dictionary, p: Vector2) -> int:
	var pts: PackedVector2Array = f.points
	var cell := WorldWrap.WIDTH / float(CELLS)
	var ci := floori((p.x - WorldWrap.MIN_X) / cell)
	var cj := floori((p.y - WorldWrap.MIN_Z) / cell)
	var best := 0
	var best_d := INF
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var i := posmod(ci + di, CELLS)
			var j := posmod(cj + dj, CELLS)
			var k := j * CELLS + i
			var d := WorldWrap.wrapped_delta_xz(p, pts[k]).length_squared()
			if d < best_d:
				best_d = d
				best = k
	return best


## The macro biome of the point (x, z) before the starter-valley rules (any position; exactly periodic).
static func macro_biome_at(wx: float, wz: float, world_seed: int) -> String:
	var s := _seed(world_seed)
	var f := _field(s)
	var p := _warp(WorldWrap.wrap_xz(Vector2(wx, wz)), s)
	return String((f.biomes as PackedStringArray)[_nearest_cell(f, p)])


static func in_legacy_valley(cx: int, cz: int) -> bool:
	return cx >= LEGACY_CX.x and cx <= LEGACY_CX.y and cz >= LEGACY_CZ.x and cz <= LEGACY_CZ.y


## The pre-Sprint 12 biome noise (~24 m patches), kept only for the protected starter valley.
static func legacy_biome_at(wx: float, wz: float, world_seed: int) -> String:
	var s := _seed(world_seed)
	var elev := 0.65 * FrontierState.noise2(wx, wz, s, 11, 26.0) + 0.35 * FrontierState.noise2(wx, wz, s, 23, 11.0)
	var moist := 0.65 * FrontierState.noise2(wx, wz, s, 37, 24.0) + 0.35 * FrontierState.noise2(wx, wz, s, 53, 10.0)
	if moist > 0.55:
		return SEA
	if elev > 0.54:
		return HIGHLANDS
	return FOREST


## The biome of Frontier chunk (cx, cz) (canonical or not; wrapped first).
static func chunk_biome(cx: int, cz: int, world_seed: int) -> String:
	var c := WorldWrap.wrap_chunk(cx, cz)
	if c.x == 0 and c.y == 0:
		return FOREST
	if c.x == 1 and c.y == 0:
		return SEA
	if c.x == 2 and c.y == 0:
		return HIGHLANDS
	if c.x >= CRATER_START_CX.x and c.x <= CRATER_START_CX.y and c.y >= CRATER_START_CZ.x and c.y <= CRATER_START_CZ.y:
		return CRATER
	var s := _seed(world_seed)
	var f := _field(s)
	var key := c.x * 1000 + c.y
	var ch: Dictionary = f.chunks
	if ch.has(key):
		return String(ch[key])
	var mid := FrontierState.chunk_rect(c.x, c.y).get_center()
	var b := ""
	if in_legacy_valley(c.x, c.y):
		b = legacy_biome_at(mid.x, mid.y, s)
	else:
		b = macro_biome_at(mid.x, mid.y, s)
	ch[key] = b
	return b
