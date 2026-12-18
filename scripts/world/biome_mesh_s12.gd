class_name BiomeMeshS12
extends RefCounted
## Sprint 12B shared low-poly biome terrain: Shallow Sea islands / crags / sandbars / beaches, the sea sheet, 3D impact
## craters with their central shards, and the per-biome ground palette (vertex-colour weights on the Frontier floor).
##
## Every mesh is built once per variant and cached (WorldMeshBuilderS5 helpers and its two shared materials: lit vertex
## colour body, unshaded glow), the sea uses ONE shared ShaderMaterial (a 48 m periodic pattern: 2064 m = 43 x 48 m, so the
## world seam needs no per-image material), collision shapes are cached too. Nothing here has a script, a light or a
## _process(); every mesh stays under OcclusionFadeController.MIN_OCCLUDER_HEIGHT so streaming never schedules a rescan.

const SeaShader := preload("res://shaders/sea_water_s12.gdshader")
const W := preload("res://scripts/world/world_mesh_builder_s5.gd")
const SEA_Y := 0.04                   # sea sheet height (the explorer swims at FrontierState water, y 0)
const BAR_Y := 0.022                  # sandbars sit just under the sheet: wadeable shallows
const BLEND_M := 3.0                  # ground palette blend band at chunk edges
# Sprint 13 space palette: crystalline pale-cyan sandbars, dark basalt coastal rocks, slate-lavender crater regolith.
const SAND := Color(0.56, 0.66, 0.76)
const SAND_HI := Color(0.74, 0.86, 0.92)
const WET_SAND := Color(0.28, 0.38, 0.48)
const LIMESTONE := Color(0.20, 0.20, 0.28)
const LIMESTONE_HI := Color(0.34, 0.34, 0.45)
const REGOLITH := Color(0.50, 0.48, 0.62)
const REGOLITH_HI := Color(0.66, 0.64, 0.78)
const REGOLITH_DUST := Color(0.27, 0.26, 0.36)
const DOWN := Vector3(0.0, -20.0, 0.0)   # flat-shading reference point far below: terrain faces get upward normals

static var _cache: Dictionary = {}
static var _shapes: Dictionary = {}
static var _sea_mat: ShaderMaterial
static var _sea_plane: PlaneMesh
static var builds := 0                   # meshes actually built (cache misses), for tests / diagnostics
static var nodes_built := 0              # S12B scene nodes created (diagnostics)


static func sea_material() -> ShaderMaterial:
	if _sea_mat == null:
		_sea_mat = ShaderMaterial.new()
		_sea_mat.shader = SeaShader
		_sea_mat.resource_name = "SeaWaterS12"
	return _sea_mat


static func sea_plane() -> PlaneMesh:
	if _sea_plane == null:
		_sea_plane = PlaneMesh.new()
		_sea_plane.size = Vector2(FrontierState.CHUNK_SIZE, FrontierState.CHUNK_SIZE)
	return _sea_plane


static func clear_cache() -> void:
	_cache.clear()
	_shapes.clear()


static func _commit(body: SurfaceTool, glow: SurfaceTool = null) -> ArrayMesh:
	builds += 1
	var m := ArrayMesh.new()
	body.commit(m)
	m.surface_set_material(0, W.body_material())
	if glow != null:
		glow.commit(m)
		m.surface_set_material(1, W.glow_material())
	return m


static func _mget(key: String) -> ArrayMesh:
	return _cache.get(key) as ArrayMesh


static func _mput(key: String, m: ArrayMesh) -> ArrayMesh:
	_cache[key] = m
	return m


## Ring of a closed "terrain" outline: radius(a) * f around the origin at height y.
static func _outline(rad_fn: Callable, f: float, y: float, sides: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in sides:
		var a := TAU * float(i) / float(sides)
		var r := float(rad_fn.call(a)) * f
		pts.append(Vector3(cos(a) * r, y, sin(a) * r))
	return pts


## Terrain band between two rings (upward normals), one colour per face with a light checker.
static func _terrain_band(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, col: Color, alt: Color) -> void:
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		W._quad(st, a[i], a[j], b[j], b[i], col if i % 2 == 0 else alt, DOWN)


# --- Shallow Sea ------------------------------------------------------------------------------------------------------

## Unit-radius island of outline variant v (scale x / z by the island radius; never rotate: the outline is SeaIslandsS12's).
static func island_mesh(v: int) -> ArrayMesh:
	var k := "island:%d" % v
	return _mget(k) if _cache.has(k) else _mput(k, _build_island(v))


static func _build_island(v: int) -> ArrayMesh:
	var st := W._st()
	var sides := 28
	var rad := func(a: float) -> float: return SeaIslandsS12.island_edge(a, v)
	var fs := [0.0, 0.42, 0.78, 1.0, 1.14]
	var ys := [0.076, 0.074, 0.066, 0.048, -0.01]
	var rings: Array[PackedVector3Array] = []
	for k in fs.size():
		rings.append(_outline(rad, maxf(float(fs[k]), 0.001), float(ys[k]), sides))
	var lime0 := (v * 7) % sides
	for i in sides:   # centre fan
		var j := (i + 1) % sides
		W._tri(st, Vector3(0.0, 0.078, 0.0), rings[1][i], rings[1][j], SAND_HI if i % 3 else SAND, DOWN)
	for k in range(1, rings.size() - 1):
		var col: Color = SAND if k == 1 else (SAND.lerp(WET_SAND, 0.35) if k == 2 else WET_SAND)
		var alt: Color = col.lightened(0.05)
		var a := rings[k]
		var b := rings[k + 1]
		for i in sides:
			var j := (i + 1) % sides
			var c := col if i % 2 == 0 else alt
			if k == 1 and (i - lime0 + sides) % sides < 5:
				c = LIMESTONE if i % 2 == 0 else LIMESTONE_HI   # a pale limestone shelf on one side
			W._quad(st, a[i], a[j], b[j], b[i], c, DOWN)
	return _commit(st)


## A low limestone crag (variant 0..2), under 0.9 m tall, base sunk into the sand.
static func crag_mesh(v: int) -> ArrayMesh:
	var k := "crag:%d" % v
	return _mget(k) if _cache.has(k) else _mput(k, _build_crag(v))


static func _build_crag(v: int) -> ArrayMesh:
	var st := W._st()
	var rng := W._rng(12401 + v)
	var hs := [0.55, 0.72, 0.84]
	var h: float = hs[v % 3]
	W._blob(st, Vector3(0.0, h * 0.42 - 0.08, 0.0), Vector3(0.42, h * 0.5, 0.36), 3, 7, rng, 0.16, LIMESTONE.darkened(0.25), LIMESTONE_HI)
	W._blob(st, Vector3(0.26, 0.12, 0.18), Vector3(0.22, 0.18, 0.2), 2, 6, rng, 0.2, LIMESTONE.darkened(0.3), LIMESTONE)
	W._blob(st, Vector3(-0.22, 0.08, -0.2), Vector3(0.18, 0.13, 0.16), 2, 5, rng, 0.2, LIMESTONE.darkened(0.3), LIMESTONE)
	return _commit(st)


## Sandbar strip along +x from 0 to 1 (scale x by its length), half width SeaIslandsS12.BAR_HALF_W.
static func bar_mesh() -> ArrayMesh:
	return _mget("bar") if _cache.has("bar") else _mput("bar", _build_bar())


static func _build_bar() -> ArrayMesh:
	var st := W._st()
	var hw := SeaIslandsS12.BAR_HALF_W
	var zs := [-hw * 1.25, -hw * 0.8, 0.0, hw * 0.8, hw * 1.25]
	var ys := [-0.012, BAR_Y, BAR_Y + 0.004, BAR_Y, -0.012]
	var segs := 4
	for s in segs:
		var x0 := float(s) / float(segs)
		var x1 := float(s + 1) / float(segs)
		for k in 4:
			var c := WET_SAND if k == 0 or k == 3 else WET_SAND.lightened(0.08 + 0.03 * float(s % 2))
			W._quad(st, Vector3(x0, ys[k], zs[k]), Vector3(x1, ys[k], zs[k]), Vector3(x1, ys[k + 1], zs[k + 1]), Vector3(x0, ys[k + 1], zs[k + 1]), c, DOWN)
	return _commit(st)


## Round sand pad where two chunks' sandbars meet on a shared edge.
static func pad_mesh() -> ArrayMesh:
	return _mget("pad") if _cache.has("pad") else _mput("pad", _build_pad())


static func _build_pad() -> ArrayMesh:
	var st := W._st()
	var r := SeaIslandsS12.BAR_HALF_W
	var inner := _outline(func(_a: float) -> float: return r * 0.8, 1.0, BAR_Y, 12)
	var outer := _outline(func(_a: float) -> float: return r * 1.25, 1.0, -0.012, 12)
	for i in 12:
		W._tri(st, Vector3(0.0, BAR_Y + 0.004, 0.0), inner[i], inner[(i + 1) % 12], WET_SAND.lightened(0.1), DOWN)
	_terrain_band(st, inner, outer, WET_SAND, WET_SAND.lightened(0.04))
	return _commit(st)


## Coast beach strip for the WEST edge of a chunk, in chunk-centre coordinates (rotate 0 / 180 / -90 / 90 for W / E / N / S).
static func beach_mesh() -> ArrayMesh:
	return _mget("beach") if _cache.has("beach") else _mput("beach", _build_beach())


static func _build_beach() -> ArrayMesh:
	var st := W._st()
	var half := FrontierState.CHUNK_SIZE * 0.5
	var n := 32
	var rows: Array[PackedVector3Array] = []
	for k in 4:
		rows.append(PackedVector3Array())
	for i in n + 1:
		var t := FrontierState.CHUNK_SIZE * float(i) / float(n)
		var d := SeaIslandsS12.beach_depth(t)
		var z := t - half
		rows[0].append(Vector3(-half, 0.05, z))
		rows[1].append(Vector3(-half + maxf(d - 0.5, 0.2), 0.052, z))
		rows[2].append(Vector3(-half + d, 0.046, z))
		rows[3].append(Vector3(-half + d + 0.45, -0.01, z))
	var cols := [SAND, SAND.lerp(WET_SAND, 0.5), WET_SAND]
	for k in 3:
		for i in n:
			var c: Color = cols[k]
			W._quad(st, rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i], c if i % 2 == 0 else c.lightened(0.04), DOWN)
	return _commit(st)


## Quarter-disc beach patch for the NORTH-WEST corner (extends +x / +z; yaw 0 / -90 / 180 / 90 for NW / NE / SE / SW).
static func corner_mesh() -> ArrayMesh:
	return _mget("corner") if _cache.has("corner") else _mput("corner", _build_corner())


static func _build_corner() -> ArrayMesh:
	var st := W._st()
	var r := SeaIslandsS12.CORNER_R
	var n := 8
	var rows: Array[PackedVector3Array] = []
	var radii := [r - 0.4, r, r + 0.4]
	var ys := [0.05, 0.046, -0.01]
	for k in 3:
		var row := PackedVector3Array()
		for i in n + 1:
			var a := PI * 0.5 * float(i) / float(n)
			row.append(Vector3(cos(a) * float(radii[k]), float(ys[k]), sin(a) * float(radii[k])))
		rows.append(row)
	for i in n:
		W._tri(st, Vector3(0.0, 0.05, 0.0), rows[0][i], rows[0][i + 1], SAND, DOWN)
		W._quad(st, rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i], SAND.lerp(WET_SAND, 0.5), DOWN)
		W._quad(st, rows[1][i], rows[1][i + 1], rows[2][i + 1], rows[2][i], WET_SAND, DOWN)
	return _commit(st)


static func crag_shape() -> CylinderShape3D:
	if not _shapes.has("crag"):
		var c := CylinderShape3D.new()
		c.radius = SeaIslandsS12.CRAG_R
		c.height = 1.6
		_shapes["crag"] = c
	return _shapes["crag"]


static func _mi(root: Node3D, nm: String, mesh: Mesh, pos: Vector3, yaw_rad: float, scl := Vector3.ONE, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw_rad
	mi.scale = scl
	if mat != null:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	nodes_built += 1
	return mi


## The Shallow Sea of one chunk under `root` (canonical local coordinates): sea sheet, islands, crags (+ colliders), sandbars,
## pads, coast beaches and corner patches. All names start with an OcclusionFadeController skip prefix.
static func build_sea(root: Node3D, lay: Dictionary) -> Node3D:
	var sea := Node3D.new()
	sea.name = "SeaS12"
	root.add_child(sea)
	var rect: Rect2 = lay.rect
	var mid := rect.get_center()
	_mi(sea, "WaterSea", sea_plane(), Vector3(mid.x, SEA_Y, mid.y), 0.0, Vector3.ONE, sea_material())
	var rocks := StaticBody3D.new()
	rocks.name = "IslandRocks"
	rocks.collision_layer = 1
	rocks.collision_mask = 0
	sea.add_child(rocks)
	var ii := 0
	for isl in lay.islands:
		var c: Vector2 = isl.c
		var r := float(isl.r)
		_mi(sea, "TopIsland_%d" % ii, island_mesh(int(isl.v)), Vector3(c.x, 0.0, c.y), 0.0, Vector3(r, 1.0, r))
		var ki := 0
		for cr in isl.crags:
			var cp: Vector2 = cr.p
			_mi(sea, "EdgeCrag_%d_%d" % [ii, ki], crag_mesh(int(cr.v)), Vector3(cp.x, 0.0, cp.y), float(cr.yaw))
			var cs := CollisionShape3D.new()
			cs.name = "Crag_%d_%d" % [ii, ki]
			cs.shape = crag_shape()
			cs.position = Vector3(cp.x, 0.8, cp.y)
			rocks.add_child(cs)
			ki += 1
		ii += 1
	var bi := 0
	for b in lay.bars:
		var a: Vector2 = b.a
		var d: Vector2 = (b.b as Vector2) - a
		_mi(sea, "TopBar_%d" % bi, bar_mesh(), Vector3(a.x, 0.0, a.y), atan2(-d.y, d.x), Vector3(maxf(d.length(), 0.01), 1.0, 1.0))
		bi += 1
	var pi := 0
	for p in lay.pads:
		var pp: Vector2 = p
		_mi(sea, "TopPad_%d" % pi, pad_mesh(), Vector3(pp.x, 0.0, pp.y), 0.0)
		pi += 1
	var yaws := [0.0, PI, -PI * 0.5, PI * 0.5]   # W, E, N, S
	for e in 4:
		if bool(lay.coast[e]):
			_mi(sea, "EdgeBeach_%d" % e, beach_mesh(), Vector3(mid.x, 0.0, mid.y), float(yaws[e]))
	var qyaws := [0.0, -PI * 0.5, PI, PI * 0.5]   # NW, NE, SE, SW
	for cn in lay.corners:
		var cp: Vector2 = cn.p
		_mi(sea, "EdgeCorner_%d" % int(cn.q), corner_mesh(), Vector3(cp.x, 0.0, cp.y), float(qyaws[int(cn.q)]))
	return sea


# --- Crater Plains ----------------------------------------------------------------------------------------------------

## Faceted regolith impact crater of size 0..2 (CratersS12.SIZES): dusty floor, inner wall, crest, outer flank, ejecta.
static func crater_mesh(size: int) -> ArrayMesh:
	var k := "crater:%d" % size
	return _mget(k) if _cache.has(k) else _mput(k, _build_crater(size, true))


## Trimesh collision of the crater rings (no ejecta pebbles), double sided, cached per size.
static func crater_shape(size: int) -> ConcavePolygonShape3D:
	var key := "crater:%d" % size
	if not _shapes.has(key):
		var shp: ConcavePolygonShape3D = _build_crater(size, false).create_trimesh_shape()
		shp.backface_collision = true
		_shapes[key] = shp
	return _shapes[key]


static func _crater_rings(size: int) -> Array[PackedVector3Array]:
	var d := CratersS12.size_def(size)
	var rng := W._rng(12501 + size * 17)
	var sides := 14 + size * 4
	var fl := float(d.floor)
	var crest := float(d.crest)
	var outer := float(d.outer)
	var h := float(d.rim_h)
	var radii := [fl, (fl + crest) * 0.5, crest, (crest + outer) * 0.5, outer]
	var hs := [0.012, h * 0.5, h, h * 0.5, -0.02]
	var jr: Array = []
	var jh: Array = []
	for i in sides:
		jr.append(1.0 + rng.randf_range(-0.03, 0.03))   # one radial factor per angle for every ring: the slope runs stay even
		jh.append(1.0 + rng.randf_range(-0.04, 0.04))
	var rings: Array[PackedVector3Array] = []
	for k in radii.size():
		var row := PackedVector3Array()
		for i in sides:
			var a := TAU * float(i) / float(sides)
			var rr := float(radii[k]) * float(jr[i])
			var yy := float(hs[k]) * (float(jh[i]) if k > 0 and k < radii.size() - 1 else 1.0)
			row.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
		rings.append(row)
	return rings


static func _build_crater(size: int, detail: bool) -> ArrayMesh:
	var st := W._st()
	var rings := _crater_rings(size)
	var n := rings[0].size()
	for i in n:   # recessed dusty floor
		W._tri(st, Vector3(0.0, 0.01, 0.0), rings[0][i], rings[0][(i + 1) % n], REGOLITH_DUST.lightened(0.04) if i % 5 == 0 else REGOLITH_DUST, DOWN)
	var cols := [REGOLITH_DUST.lerp(REGOLITH, 0.5), REGOLITH, REGOLITH_HI, REGOLITH.darkened(0.12)]
	for k in rings.size() - 1:
		var c: Color = cols[k]
		_terrain_band(st, rings[k], rings[k + 1], c, c.lightened(0.06) if k != 2 else c.darkened(0.06))
	if detail:
		var rng := W._rng(12601 + size)
		var d := CratersS12.size_def(size)
		for i in 3 + size * 2:   # ejecta pebbles on the outer flank and a few dust clods on the floor
			var a := TAU * float(i) / float(3 + size * 2) + rng.randf_range(-0.3, 0.3)
			var rr := lerpf(float(d.crest), float(d.outer), rng.randf_range(0.35, 0.8))
			var y := lerpf(float(d.rim_h), 0.0, (rr - float(d.crest)) / (float(d.outer) - float(d.crest)))
			W._blob(st, Vector3(cos(a) * rr, y - 0.02, sin(a) * rr), Vector3(0.14, 0.09, 0.12) * (1.0 + 0.25 * float(size)), 2, 5, rng, 0.2,
				REGOLITH.darkened(0.15), REGOLITH_HI)
		for i in 2 + size:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(0.3, float(d.floor) * 0.8)
			W._blob(st, Vector3(cos(a) * rr, 0.02, sin(a) * rr), Vector3(0.1, 0.05, 0.09), 2, 5, rng, 0.2, REGOLITH_DUST, REGOLITH)
	return _commit(st)


## Central shard: "crystal" (violet / cyan glow, S9 boost applies) or "basalt". Under 0.86 m tall.
static func shard_mesh(kind: String) -> ArrayMesh:
	var k := "shard:" + kind
	return _mget(k) if _cache.has(k) else _mput(k, _build_shard(kind))


static func _build_shard(kind: String) -> ArrayMesh:
	var st := W._st()
	var rng := W._rng(12701 + (1 if kind == "crystal" else 2))
	W._blob(st, Vector3(0.0, 0.02, 0.0), Vector3(0.36, 0.14, 0.32), 2, 7, rng, 0.2, W.BASALT.darkened(0.2), W.BASALT)
	if kind == "crystal":
		var g := W._st()
		W._crystal(g, Vector3(0.0, 0.05, 0.0), Vector3(0.05, 1.0, 0.02), 0.11, 0.78, Color(0.72, 0.52, 1.0))
		W._crystal(g, Vector3(0.14, 0.04, 0.06), Vector3(0.45, 1.0, 0.2), 0.07, 0.48, Color(0.42, 0.92, 1.0))
		W._crystal(g, Vector3(-0.12, 0.04, -0.05), Vector3(-0.4, 1.0, -0.25), 0.06, 0.4, Color(0.62, 0.62, 1.0))
		return _commit(st, g)
	W._trunk(st, Vector3(0.0, -0.08, 0.0), 0.84, 0.17, 0.05, 3, 5, Vector3(0.06, 0.0, 0.02), rng, W.BASALT.darkened(0.15), W.BASALT_HI, W.BASALT_HI)
	W._trunk(st, Vector3(0.18, -0.08, 0.08), 0.5, 0.1, 0.03, 2, 5, Vector3(0.08, 0.0, 0.0), rng, W.BASALT.darkened(0.15), W.BASALT_HI, W.BASALT_HI)
	return _commit(st)


static func shard_shape() -> CylinderShape3D:
	if not _shapes.has("shard"):
		var c := CylinderShape3D.new()
		c.radius = CratersS12.SHARD_R
		c.height = 1.6
		_shapes["shard"] = c
	return _shapes["shard"]


## One crater under `root`: mesh + a Layer-1 StaticBody3D with the shared trimesh (walkable rim) and the shard cylinder.
static func build_crater(root: Node3D, cr: Dictionary) -> Node3D:
	var c: Vector2 = cr.c
	var size := int(cr.size)
	var body := StaticBody3D.new()
	body.name = "CraterS12_%s" % String(cr.id)
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(c.x, 0.0, c.y)
	body.rotation.y = float(cr.yaw)
	body.add_to_group("crater_s12")
	body.set_meta("crater_id", String(cr.id))
	root.add_child(body)
	_mi(body, "EdgeCraterRim", crater_mesh(size), Vector3.ZERO, 0.0)
	var cs := CollisionShape3D.new()
	cs.name = "Rim"
	cs.shape = crater_shape(size)
	body.add_child(cs)
	var shard := String(cr.get("shard", ""))
	if shard != "":
		_mi(body, "EdgeCraterShard", shard_mesh(shard), Vector3.ZERO, 0.0)
		var ss := CollisionShape3D.new()
		ss.name = "Shard"
		ss.shape = shard_shape()
		ss.position = Vector3(0.0, 0.8, 0.0)
		body.add_child(ss)
	return body


# --- ground palette ---------------------------------------------------------------------------------------------------

## Palette weight of a chunk as a vertex colour: r = Crater Plains, g = Glow Forest, b = Shallow Sea, a = Crystal Highlands;
## all zero = the legacy noise blend (protected starter valley).
static func biome_weight(cx: int, cz: int, world_seed: int) -> Color:
	var c := WorldWrap.wrap_chunk(cx, cz)
	if BiomeMapS12.in_legacy_valley(c.x, c.y):
		return Color(0.0, 0.0, 0.0, 0.0)
	match BiomeMapS12.chunk_biome(c.x, c.y, world_seed):
		BiomeMapS12.CRATER:
			return Color(1.0, 0.0, 0.0, 0.0)
		BiomeMapS12.FOREST:
			return Color(0.0, 1.0, 0.0, 0.0)
		BiomeMapS12.SEA:
			return Color(0.0, 0.0, 1.0, 0.0)
		_:
			return Color(0.0, 0.0, 0.0, 1.0)


## The 3 x 3 neighbourhood weights of chunk (cx, cz), index (dz + 1) * 3 + (dx + 1).
static func weights_around(cx: int, cz: int, world_seed: int) -> Array[Color]:
	var out: Array[Color] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append(biome_weight(cx + dx, cz + dz, world_seed))
	return out


## Palette weight at local chunk coordinates (u, v in 0..16): own weight inside, a 50 / 50 mix on the edges, the 4-chunk
## average at the corners (continuous across chunks, bilinear inside each blend cell).
static func weight_at(u: float, v: float, wts: Array[Color]) -> Color:
	var size := FrontierState.CHUNK_SIZE
	var tx := 0.0
	var sx := 0
	if u < BLEND_M:
		tx = 0.5 * (1.0 - u / BLEND_M)
		sx = -1
	elif u > size - BLEND_M:
		tx = 0.5 * (1.0 - (size - u) / BLEND_M)
		sx = 1
	var tz := 0.0
	var sz := 0
	if v < BLEND_M:
		tz = 0.5 * (1.0 - v / BLEND_M)
		sz = -1
	elif v > size - BLEND_M:
		tz = 0.5 * (1.0 - (size - v) / BLEND_M)
		sz = 1
	var w0: Color = wts[4]
	var wx: Color = wts[4 + sx]
	var wz: Color = wts[4 + sz * 3]
	var wxz: Color = wts[4 + sx + sz * 3]
	return w0 * ((1.0 - tx) * (1.0 - tz)) + wx * (tx * (1.0 - tz)) + wz * ((1.0 - tx) * tz) + wxz * (tx * tz)


## Flat top floor mesh for walkable sub-rect `fr` of chunk `rect` with palette weights in the vertex colours (world coordinates,
## y = 0; the MeshInstance3D stays at the chunk root's origin).
static func floor_mesh(fr: Rect2, rect: Rect2, wts: Array[Color]) -> ArrayMesh:
	var xs := _breaks(fr.position.x, fr.end.x, rect.position.x)
	var zs := _breaks(fr.position.y, fr.end.y, rect.position.y)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in zs:
		for x in xs:
			verts.append(Vector3(x, 0.0, z))
			norms.append(Vector3.UP)
			cols.append(weight_at(x - rect.position.x, z - rect.position.y, wts))
	var nx := xs.size()
	for j in zs.size() - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _breaks(a: float, b: float, origin: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([a])
	for x in [origin + BLEND_M, origin + FrontierState.CHUNK_SIZE - BLEND_M]:
		if float(x) > a + 0.01 and float(x) < b - 0.01:
			out.append(float(x))
	out.append(b)
	out.sort()
	return out
