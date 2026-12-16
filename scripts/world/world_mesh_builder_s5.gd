class_name WorldMeshBuilderS5
extends RefCounted
## Sprint 5 procedural stylized 3D world models (no external .glb): faceted low-poly "cozy alien" meshes built with SurfaceTool,
## flat-shaded with per-face vertex colours. Every mesh is built once per variant id and cached (shared ArrayMesh + two shared
## materials: lit vertex colour body, unshaded glow tips), so a dense chunk costs no extra memory per instance.
## All models stand on y = 0 with their base sunk GROUND_SINK below it (roots / plinths reach into the terrain: never floating).
##
## Trees come in two parts so the canopy can fade on its own: tree_parts(variant) -> {trunk, canopy}.
## Single meshes: stump, rubble, bush, rock, boulder, rock_outcrop, ore_cyan, ore_violet, crystal, mushroom_ring, hill_ridge,
## arch_stone. Variants: tree_root, tree_giant, tree_wetland, tree_crystal.

const GROUND_SINK := 0.12
const TREE_VARIANTS := ["tree_root", "tree_giant", "tree_wetland", "tree_crystal"]
const MESH_IDS := ["stump", "rubble", "bush", "rock", "boulder", "rock_outcrop", "ore_cyan", "ore_violet", "crystal",
	"mushroom_ring", "hill_ridge", "arch_stone"]
## Sprint 6: dig pits (two depths), the wooden mine shaft, the L-1 return ladder, the 3D cave mouth (also the Frontier cave hills).
const S6_MESH_IDS := ["dig_pit", "dig_pit_deep", "mine_shaft", "return_ladder", "cave_mouth"]
const WOOD := Color(0.50, 0.34, 0.20)
const WOOD_DARK := Color(0.32, 0.21, 0.12)
const SOIL := Color(0.30, 0.22, 0.16)

const BARK := Color(0.40, 0.27, 0.19)
const BARK_HI := Color(0.52, 0.36, 0.24)
const BASALT := Color(0.33, 0.33, 0.40)
const BASALT_HI := Color(0.46, 0.46, 0.54)
const MOSS := Color(0.30, 0.50, 0.32)

static var _cache: Dictionary = {}
static var _shapes: Dictionary = {}
static var _mat_body: StandardMaterial3D
static var _mat_glow: StandardMaterial3D
static var builds := 0   # meshes actually built (cache misses), for tests / diagnostics


static func body_material() -> StandardMaterial3D:
	if _mat_body == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.resource_name = "S5Body"
		_mat_body = m
	return _mat_body


static func glow_material() -> StandardMaterial3D:
	if _mat_glow == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.resource_name = "S5Glow"
		_mat_glow = m
	return _mat_glow


## {trunk: ArrayMesh, canopy: ArrayMesh} for a tree variant (cached).
static func tree_parts(variant: String) -> Dictionary:
	var key := "tree:" + variant
	if _cache.has(key):
		return _cache[key]
	var parts := _build_tree(variant)
	_cache[key] = parts
	return parts


## A single cached mesh by id (see MESH_IDS).
static func mesh(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	if id == "cave_hill":
		return mesh("cave_mouth")   # Frontier cave hills reuse the 3D cave mouth
	var m: ArrayMesh
	match id:
		"stump":
			m = _build_stump()
		"rubble":
			m = _build_rubble()
		"bush":
			m = _build_bush()
		"rock":
			m = _build_rock(Vector3(0.55, 0.42, 0.48), false, 11)
		"boulder":
			m = _build_rock(Vector3(0.85, 0.72, 0.78), true, 23)
		"rock_outcrop":
			m = _build_outcrop()
		"ore_cyan":
			m = _build_ore(Color(0.36, 0.95, 1.0), 31)
		"ore_violet":
			m = _build_ore(Color(0.78, 0.46, 1.0), 37)
		"crystal":
			m = _build_ore(Color(0.66, 0.86, 1.0), 41)
		"mushroom_ring":
			m = _build_mushroom_ring()
		"hill_ridge":
			m = _build_hill()
		"arch_stone":
			m = _build_arch()
		"dig_pit":
			m = _build_pit(1)
		"dig_pit_deep":
			m = _build_pit(2)
		"mine_shaft":
			m = _build_mine_shaft()
		"return_ladder":
			m = _build_return_ladder()
		"cave_mouth":
			m = _build_cave_mouth()
		_:
			m = _build_rock(Vector3(0.5, 0.4, 0.5), false, 3)
	_cache[id] = m
	return m


## Convex collision for the large solid scenery (hill ridge), cached.
static func convex_shape(id: String) -> Shape3D:
	if _shapes.has(id):
		return _shapes[id]
	var shp: Shape3D = mesh(id).create_convex_shape(true, true)
	_shapes[id] = shp
	return shp


static func clear_cache() -> void:
	_cache.clear()
	_shapes.clear()


# --- geometry helpers (flat shaded, outward normals from a centre, culling disabled) -------------------------------------

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		n = -n
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, center: Vector3) -> void:
	_tri(st, a, b, c, col, center)
	_tri(st, a, c, d, col, center)


static func _ring(center: Vector3, rx: float, rz: float, sides: int, rng: RandomNumberGenerator, jitter: float, phase := 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in sides:
		var ang := phase + TAU * float(i) / float(sides)
		var j := 1.0 + rng.randf_range(-jitter, jitter)
		pts.append(center + Vector3(cos(ang) * rx * j, 0.0, sin(ang) * rz * j))
	return pts


## Side faces between two rings of the same size (and an optional fan cap on top).
static func _band(st: SurfaceTool, lo: PackedVector3Array, hi: PackedVector3Array, col_lo: Color, col_hi: Color, cap_top: bool, cap_col: Color) -> void:
	var n := lo.size()
	var c := Vector3.ZERO
	for p in lo:
		c += p
	for p in hi:
		c += p
	c /= float(n * 2)
	for i in n:
		var j := (i + 1) % n
		_quad(st, lo[i], lo[j], hi[j], hi[i], col_lo.lerp(col_hi, 0.5 + 0.08 * float(i % 2)), c)
	if cap_top:
		var tc := Vector3.ZERO
		for p in hi:
			tc += p
		tc /= float(n)
		for i in n:
			_tri(st, hi[i], hi[(i + 1) % n], tc, cap_col, c)


## Tapered segmented trunk/pillar from y0 to y1 with a lean; returns the top ring.
static func _trunk(st: SurfaceTool, base: Vector3, height: float, r0: float, r1: float, segs: int, sides: int, lean: Vector3,
		rng: RandomNumberGenerator, col0: Color, col1: Color, cap_col: Color) -> PackedVector3Array:
	var prev := _ring(base, r0, r0, sides, rng, 0.08)
	for s in segs:
		var t := float(s + 1) / float(segs)
		var center := base + Vector3(0.0, height * t, 0.0) + lean * (t * t)
		var r := lerpf(r0, r1, t)
		var nxt := _ring(center, r, r, sides, rng, 0.08)
		_band(st, prev, nxt, col0.lerp(col1, t - 0.5 / float(segs)), col0.lerp(col1, t), s == segs - 1, cap_col)
		prev = nxt
	return prev


## Faceted ellipsoid (lat-long with jitter).
static func _blob(st: SurfaceTool, center: Vector3, radii: Vector3, rings: int, segs: int, rng: RandomNumberGenerator,
		jitter: float, col_lo: Color, col_hi: Color) -> void:
	var grid: Array[PackedVector3Array] = []
	for r in rings + 1:
		var lat := PI * float(r) / float(rings) - PI * 0.5
		var row := PackedVector3Array()
		for sgi in segs:
			var lon := TAU * float(sgi) / float(segs)
			var j := 1.0 + (rng.randf_range(-jitter, jitter) if r > 0 and r < rings else 0.0)
			row.append(center + Vector3(cos(lat) * cos(lon) * radii.x * j, sin(lat) * radii.y * j, cos(lat) * sin(lon) * radii.z * j))
		grid.append(row)
	for r in rings:
		var t := (float(r) + 0.5) / float(rings)
		var col := col_lo.lerp(col_hi, t)
		for sgi in segs:
			var nx := (sgi + 1) % segs
			var a: Vector3 = grid[r][sgi]
			var b: Vector3 = grid[r][nx]
			var c: Vector3 = grid[r + 1][nx]
			var d: Vector3 = grid[r + 1][sgi]
			if r == 0:
				_tri(st, a, c, d, col.darkened(0.08), center)
			elif r == rings - 1:
				_tri(st, a, b, d, col, center)
			else:
				_quad(st, a, b, c, d, col if (r + sgi) % 2 == 0 else col.lightened(0.05), center)


static func _cone(st: SurfaceTool, base: Vector3, r: float, h: float, sides: int, col_base: Color, col_tip: Color, rng: RandomNumberGenerator, tip_off := Vector3.ZERO) -> void:
	var ring := _ring(base, r, r, sides, rng, 0.1)
	var apex := base + Vector3(0.0, h, 0.0) + tip_off
	var c := base + Vector3(0.0, h * 0.33, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		_tri(st, ring[i], ring[j], apex, col_base.lerp(col_tip, 0.45 + 0.1 * float(i % 2)), c)
		_tri(st, ring[i], ring[j], base, col_base.darkened(0.2), c)


## Pointed hexagonal crystal along `dir` (unit) from `base`.
static func _crystal(st: SurfaceTool, base: Vector3, dir: Vector3, r: float, h: float, col: Color) -> void:
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var side2 := up.cross(side).normalized()
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	for i in 6:
		var a := TAU * float(i) / 6.0
		var off := (side * cos(a) + side2 * sin(a)) * r
		lo.append(base + off)
		hi.append(base + off * 0.92 + up * h * 0.72)
	var tip := base + up * h
	var c := base + up * h * 0.4
	for i in 6:
		var j := (i + 1) % 6
		_quad(st, lo[i], lo[j], hi[j], hi[i], col.darkened(0.1 * float(i % 2)), c)
		_tri(st, hi[i], hi[j], tip, col.lightened(0.18), c)


static func _rng(seed_val: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	return r


static func _commit(body: SurfaceTool, glow: SurfaceTool, has_glow: bool) -> ArrayMesh:
	builds += 1
	var m := ArrayMesh.new()
	body.commit(m)
	m.surface_set_material(0, body_material())
	if has_glow:
		glow.commit(m)
		m.surface_set_material(1, glow_material())
	return m


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# --- trees ------------------------------------------------------------------------------------------------------------

static func _roots(st: SurfaceTool, base_r: float, count: int, reach: float, rng: RandomNumberGenerator, col: Color) -> void:
	for i in count:
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var root_top := dir * base_r * 0.6 + Vector3(0.0, 0.42, 0.0)
		var foot := dir * (base_r + reach) + Vector3(0.0, -GROUND_SINK, 0.0)
		var l := dir * base_r * 0.7 + side * base_r * 0.45 + Vector3(0.0, -GROUND_SINK, 0.0)
		var r := dir * base_r * 0.7 - side * base_r * 0.45 + Vector3(0.0, -GROUND_SINK, 0.0)
		var c := dir * base_r * 0.5
		_tri(st, l, foot, root_top, col, c - Vector3(0, 0.4, 0) + side * 0.2)
		_tri(st, r, foot, root_top, col.darkened(0.12), c - Vector3(0, 0.4, 0) - side * 0.2)


static func _build_tree(variant: String) -> Dictionary:
	var trunk := _st()
	var canopy := _st()
	var glow := _st()
	var tg := _st()   # trunk has no glow surface
	var rng := _rng(variant.hash())
	var base := Vector3(0.0, -GROUND_SINK, 0.0)
	match variant:
		"tree_giant":
			var top := _trunk(trunk, base, 2.7, 0.52, 0.28, 4, 8, Vector3(0.15, 0.0, -0.1), rng, BARK, BARK_HI, BARK_HI.lightened(0.2))
			_roots(trunk, 0.52, 6, 0.75, rng, BARK.darkened(0.05))
			var ct := _centroid(top)
			_blob(canopy, ct + Vector3(0.0, 0.55, 0.0), Vector3(1.55, 0.95, 1.45), 4, 9, rng, 0.14, Color(0.17, 0.36, 0.36), Color(0.36, 0.62, 0.55))
			_blob(canopy, ct + Vector3(0.85, 0.15, 0.35), Vector3(0.95, 0.65, 0.9), 3, 8, rng, 0.14, Color(0.16, 0.33, 0.34), Color(0.30, 0.56, 0.50))
			_blob(canopy, ct + Vector3(-0.8, 0.25, -0.4), Vector3(1.0, 0.7, 0.95), 3, 8, rng, 0.14, Color(0.18, 0.35, 0.37), Color(0.33, 0.58, 0.53))
			_glow_tips(glow, ct + Vector3(0.0, 0.55, 0.0), Vector3(1.55, 0.95, 1.45), 9, rng, Color(0.72, 0.55, 1.0))
			_pods(glow, ct, 1.1, 4, rng, Color(1.0, 0.72, 0.32))
		"tree_wetland":
			var top_w := _trunk(trunk, base, 2.1, 0.26, 0.15, 5, 7, Vector3(0.35, 0.0, 0.15), rng, Color(0.33, 0.27, 0.30), Color(0.45, 0.36, 0.42), Color(0.5, 0.4, 0.45))
			_roots(trunk, 0.26, 4, 0.45, rng, Color(0.30, 0.24, 0.27))
			var cw := _centroid(top_w)
			_blob(canopy, cw + Vector3(0.0, 0.18, 0.0), Vector3(1.35, 0.42, 1.25), 3, 10, rng, 0.08, Color(0.30, 0.22, 0.44), Color(0.56, 0.42, 0.72))
			_blob(canopy, cw + Vector3(0.0, 0.52, 0.0), Vector3(0.55, 0.3, 0.5), 3, 7, rng, 0.1, Color(0.42, 0.32, 0.58), Color(0.62, 0.48, 0.78))
			_glow_tips(glow, cw + Vector3(0.0, 0.05, 0.0), Vector3(1.3, 0.2, 1.2), 10, rng, Color(0.66, 0.95, 1.0))
			_pods(glow, cw, 0.9, 5, rng, Color(0.95, 0.62, 1.0))
		"tree_crystal":
			var top_c := _trunk(trunk, base, 1.2, 0.26, 0.18, 2, 6, Vector3.ZERO, rng, Color(0.30, 0.26, 0.34), Color(0.38, 0.33, 0.43), Color(0.45, 0.4, 0.5))
			_roots(trunk, 0.26, 4, 0.4, rng, Color(0.27, 0.23, 0.31))
			var cc := _centroid(top_c)
			_cone(canopy, cc + Vector3(0.0, -0.1, 0.0), 1.15, 1.1, 8, Color(0.20, 0.27, 0.42), Color(0.38, 0.48, 0.66), rng)
			_cone(canopy, cc + Vector3(0.0, 0.55, 0.0), 0.9, 0.95, 8, Color(0.22, 0.30, 0.46), Color(0.42, 0.52, 0.70), rng)
			_cone(canopy, cc + Vector3(0.0, 1.15, 0.0), 0.6, 0.85, 7, Color(0.25, 0.33, 0.50), Color(0.48, 0.58, 0.76), rng)
			_crystal(glow, cc + Vector3(0.0, 1.85, 0.0), Vector3.UP, 0.09, 0.42, Color(1.0, 0.76, 0.34))
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				_crystal(glow, cc + Vector3(cos(a) * 0.95, 0.0, sin(a) * 0.95), Vector3(cos(a), 0.6, sin(a)).normalized(), 0.05, 0.26, Color(1.0, 0.7, 0.3))
		_:   # tree_root
			var top_r := _trunk(trunk, base, 2.05, 0.36, 0.2, 3, 7, Vector3(-0.12, 0.0, 0.18), rng, BARK, BARK_HI, BARK_HI.lightened(0.2))
			_roots(trunk, 0.36, 5, 0.55, rng, BARK.darkened(0.05))
			var cr := _centroid(top_r)
			_blob(canopy, cr + Vector3(0.0, 0.5, 0.0), Vector3(1.2, 0.8, 1.15), 4, 8, rng, 0.15, Color(0.15, 0.36, 0.30), Color(0.32, 0.62, 0.46))
			_blob(canopy, cr + Vector3(0.55, 0.1, -0.3), Vector3(0.75, 0.55, 0.7), 3, 7, rng, 0.15, Color(0.14, 0.33, 0.28), Color(0.28, 0.56, 0.42))
			_blob(canopy, cr + Vector3(-0.5, 0.2, 0.35), Vector3(0.7, 0.5, 0.7), 3, 7, rng, 0.15, Color(0.15, 0.35, 0.30), Color(0.30, 0.58, 0.44))
			_glow_tips(glow, cr + Vector3(0.0, 0.5, 0.0), Vector3(1.2, 0.8, 1.15), 8, rng, Color(0.45, 1.0, 0.85))
			_pods(glow, cr, 0.9, 3, rng, Color(1.0, 0.78, 0.36))
	var trunk_mesh := _commit(trunk, tg, false)
	var canopy_mesh := _commit(canopy, glow, true)
	return {"trunk": trunk_mesh, "canopy": canopy_mesh}


static func _centroid(ring: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	return c / float(maxi(1, ring.size()))


## Small glowing nubs on the upper canopy surface.
static func _glow_tips(st: SurfaceTool, center: Vector3, radii: Vector3, count: int, rng: RandomNumberGenerator, col: Color) -> void:
	for i in count:
		var lon := TAU * float(i) / float(count) + rng.randf_range(-0.25, 0.25)
		var lat := rng.randf_range(0.15, 0.85)
		var p := center + Vector3(cos(lat) * cos(lon) * radii.x, sin(lat) * radii.y, cos(lat) * sin(lon) * radii.z) * 1.02
		var out := (p - center).normalized()
		_crystal(st, p - out * 0.04, out, 0.06, 0.18, col)


## Glowing fruit / spore pods hanging under the canopy.
static func _pods(st: SurfaceTool, center: Vector3, spread: float, count: int, rng: RandomNumberGenerator, col: Color) -> void:
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.4, 0.4)
		var p := center + Vector3(cos(a) * spread * rng.randf_range(0.6, 1.0), -0.15 - rng.randf_range(0.0, 0.25), sin(a) * spread * rng.randf_range(0.6, 1.0))
		_blob(st, p, Vector3(0.11, 0.14, 0.11), 3, 5, rng, 0.05, col.darkened(0.1), col.lightened(0.15))


# --- rocks, ores, plants, scenery -----------------------------------------------------------------------------------------

static func _build_rock(radii: Vector3, mossy: bool, seed_val: int) -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(seed_val)
	var c := Vector3(0.0, radii.y * 0.82 - GROUND_SINK, 0.0)
	_blob(st, c, radii, 4, 7, rng, 0.2, BASALT.darkened(0.1), MOSS if mossy else BASALT_HI)
	if mossy:
		_blob(st, c + Vector3(radii.x * 0.6, -radii.y * 0.35, radii.z * 0.3), radii * 0.45, 3, 6, rng, 0.2, BASALT.darkened(0.15), BASALT_HI)
	return _commit(st, g, false)


static func _build_outcrop() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(57)
	var spec := [[Vector3(0.0, 0.0, 0.0), 0.42, 1.75], [Vector3(0.48, 0.0, 0.22), 0.3, 1.2], [Vector3(-0.36, 0.0, 0.3), 0.28, 0.9], [Vector3(0.1, 0.0, -0.42), 0.26, 0.75]]
	for e in spec:
		var b: Vector3 = e[0]
		_trunk(st, b + Vector3(0.0, -GROUND_SINK, 0.0), float(e[2]), float(e[1]), float(e[1]) * 0.55, 2, 5, Vector3(rng.randf_range(-0.1, 0.1), 0.0, rng.randf_range(-0.1, 0.1)),
			rng, BASALT.darkened(0.1), BASALT_HI, BASALT_HI.lightened(0.1))
	return _commit(st, g, false)


static func _build_ore(col: Color, seed_val: int) -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(seed_val)
	var c := Vector3(0.0, 0.42 - GROUND_SINK, 0.0)
	_blob(st, c, Vector3(0.7, 0.5, 0.62), 4, 7, rng, 0.2, BASALT.darkened(0.15), BASALT_HI.darkened(0.05))
	for i in 5:
		var a := TAU * float(i) / 5.0 + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5).normalized()
		var base := c + Vector3(cos(a) * 0.32, 0.15, sin(a) * 0.32)
		_crystal(g, base, dir, rng.randf_range(0.08, 0.14), rng.randf_range(0.45, 0.9), col)
	_crystal(g, c + Vector3(0.0, 0.3, 0.0), Vector3.UP, 0.16, 1.05, col.lightened(0.1))
	return _commit(st, g, true)


static func _build_bush() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(71)
	var cols := [Color(0.18, 0.40, 0.30), Color(0.22, 0.46, 0.33), Color(0.20, 0.38, 0.36)]
	var offs := [Vector3(0.0, 0.32, 0.0), Vector3(0.36, 0.22, 0.12), Vector3(-0.3, 0.24, -0.16), Vector3(0.05, 0.2, 0.36)]
	for i in offs.size():
		var o: Vector3 = offs[i]
		var col: Color = cols[i % cols.size()]
		_blob(st, o + Vector3(0.0, -GROUND_SINK, 0.0), Vector3(0.42, 0.36, 0.4) * (1.0 - 0.15 * float(i)), 3, 7, rng, 0.15, col.darkened(0.15), col.lightened(0.15))
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.2
		_blob(g, Vector3(cos(a) * 0.38, 0.32 + 0.1 * float(i % 2), sin(a) * 0.36), Vector3(0.06, 0.06, 0.06), 2, 5, rng, 0.0, Color(1.0, 0.45, 0.62), Color(1.0, 0.7, 0.8))
	return _commit(st, g, true)


static func _build_stump() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(83)
	var top := _trunk(st, Vector3(0.0, -GROUND_SINK, 0.0), 0.48, 0.36, 0.3, 1, 8, Vector3.ZERO, rng, BARK, BARK_HI, Color(0.74, 0.58, 0.38))
	var c := _centroid(top)
	var inner := PackedVector3Array()
	for p in top:
		inner.append(c + (p - c) * 0.55 + Vector3(0.0, 0.005, 0.0))
	for i in inner.size():
		_tri(st, inner[i], inner[(i + 1) % inner.size()], c + Vector3(0.0, 0.005, 0.0), Color(0.62, 0.46, 0.30), c - Vector3(0, 0.3, 0))
	_roots(st, 0.36, 4, 0.35, rng, BARK.darkened(0.08))
	return _commit(st, g, false)


static func _build_rubble() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(97)
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.1, 0.45)
		var sz := rng.randf_range(0.1, 0.2)
		_blob(st, Vector3(cos(a) * r, sz * 0.6 - GROUND_SINK, sin(a) * r), Vector3(sz, sz * 0.8, sz), 3, 5, rng, 0.25, BASALT.darkened(0.1), BASALT_HI)
	return _commit(st, g, false)


static func _build_mushroom_ring() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(101)
	var caps := [Color(0.40, 1.0, 0.86), Color(1.0, 0.70, 0.30), Color(0.80, 0.55, 1.0)]
	for i in 7:
		var a := TAU * float(i) / 7.0 + rng.randf_range(-0.15, 0.15)
		var p := Vector3(cos(a) * 1.15, -GROUND_SINK, sin(a) * 1.1)
		var h := rng.randf_range(0.22, 0.5)
		var stem_top := _trunk(st, p, h + GROUND_SINK, 0.05, 0.04, 1, 5, Vector3.ZERO, rng, Color(0.74, 0.70, 0.64), Color(0.86, 0.82, 0.74), Color(0.8, 0.76, 0.7))
		var cap_c := _centroid(stem_top)
		var cc: Color = caps[i % caps.size()]
		_blob(g, cap_c + Vector3(0.0, 0.03, 0.0), Vector3(0.17, 0.09, 0.17) * rng.randf_range(0.8, 1.3), 2, 6, rng, 0.05, cc.darkened(0.2), cc)
	return _commit(st, g, true)


static func _build_hill() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(131)
	var tiers := [[3.2, 2.1, 0.0, 1.0], [2.45, 1.6, 1.0, 1.85], [1.5, 1.0, 1.85, 2.65]]
	var earth := [Color(0.36, 0.30, 0.30), Color(0.40, 0.34, 0.34), Color(0.44, 0.38, 0.38)]
	for ti in tiers.size():
		var t: Array = tiers[ti]
		var y0 := float(t[2]) - (GROUND_SINK if ti == 0 else 0.02)
		var lo := _ring(Vector3(0.12 * float(ti), y0, -0.08 * float(ti)), float(t[0]), float(t[1]), 11, rng, 0.12, 0.2)
		var hi := PackedVector3Array()
		for p in lo:
			hi.append(Vector3(p.x * 0.9, float(t[3]), p.z * 0.9))
		var ec: Color = earth[ti]
		_band(st, lo, hi, ec.darkened(0.12), ec, true, MOSS.lightened(0.05 * float(ti)))
	return _commit(st, g, false)


static func _build_arch() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(151)
	for sx in [-1.0, 1.0]:
		_trunk(st, Vector3(1.6 * sx, -GROUND_SINK, 0.0), 2.6, 0.55, 0.42, 3, 6, Vector3(-0.18 * sx, 0.0, 0.0), rng, BASALT.darkened(0.1), BASALT_HI, BASALT_HI)
	_blob(st, Vector3(0.0, 2.72, 0.0), Vector3(2.15, 0.5, 0.6), 3, 9, rng, 0.14, BASALT, BASALT_HI.lightened(0.05))
	_blob(st, Vector3(0.0, 3.05, 0.0), Vector3(1.2, 0.3, 0.45), 3, 7, rng, 0.14, MOSS.darkened(0.1), MOSS.lightened(0.1))
	for i in 4:
		var x := -1.3 + 0.85 * float(i)
		_crystal(g, Vector3(x, 2.3, 0.2), Vector3(0.0, -1.0, 0.25).normalized(), 0.05, 0.3, Color(0.45, 1.0, 0.86))
	return _commit(st, g, true)


# --- Sprint 6: dig pits, mine shaft, return ladder, cave mouth ----------------------------------------------------------

## Axis-aligned faceted box (6 quads).
static func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	_quad(st, p[0], p[1], p[2], p[3], col.darkened(0.25), c)
	_quad(st, p[4], p[5], p[6], p[7], col.lightened(0.08), c)
	_quad(st, p[0], p[1], p[5], p[4], col, c)
	_quad(st, p[1], p[2], p[6], p[5], col.darkened(0.08), c)
	_quad(st, p[2], p[3], p[7], p[6], col, c)
	_quad(st, p[3], p[0], p[4], p[7], col.darkened(0.08), c)


## A dug pit: a raised soil rim around a dark hole (the hole is drawn just above the terrain so it reads as depth).
static func _build_pit(depth: int) -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(211 + depth)
	var r_in := 0.42 + 0.14 * float(depth)
	var r_mid := r_in + 0.22
	var r_out := r_mid + 0.3
	var rim_h := 0.08 + 0.05 * float(depth)
	var inner := _ring(Vector3(0.0, 0.02, 0.0), r_in, r_in, 12, rng, 0.12)
	var mid := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in inner.size():
		var d := Vector3(inner[i].x, 0.0, inner[i].z).normalized()
		mid.append(d * r_mid * rng.randf_range(0.92, 1.08) + Vector3(0.0, rim_h, 0.0))
		outer.append(d * r_out * rng.randf_range(0.92, 1.1) + Vector3(0.0, -GROUND_SINK, 0.0))
	var c := Vector3(0.0, -0.3, 0.0)
	var n := inner.size()
	for i in n:
		var j := (i + 1) % n
		_quad(st, inner[i], inner[j], mid[j], mid[i], SOIL.lightened(0.06 * float(i % 2)), c)
		_quad(st, mid[i], mid[j], outer[j], outer[i], SOIL.darkened(0.05 * float(i % 2)), c)
	var hole_c := Vector3(0.0, 0.015, 0.0)
	var dark := Color(0.06, 0.04, 0.035) if depth >= 2 else Color(0.11, 0.08, 0.06)
	for i in n:
		_tri(st, inner[i], inner[(i + 1) % n], hole_c, dark, Vector3(0.0, -1.0, 0.0))
	for i in 3 + depth * 2:   # loose clods
		var a := TAU * float(i) / float(3 + depth * 2) + rng.randf_range(-0.3, 0.3)
		_blob(st, Vector3(cos(a), 0.0, sin(a)) * (r_out + 0.12) + Vector3(0.0, 0.02, 0.0), Vector3(0.11, 0.08, 0.1), 2, 5, rng, 0.2, SOIL.darkened(0.1), SOIL.lightened(0.1))
	return _commit(st, g, false)


## The wooden mine shaft that a 3rd dig opens: dark square hole, four posts with cross beams, a ladder and a warm lantern.
static func _build_mine_shaft() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(233)
	var hole := [Vector3(-0.6, 0.02, -0.6), Vector3(0.6, 0.02, -0.6), Vector3(0.6, 0.02, 0.6), Vector3(-0.6, 0.02, 0.6)]
	_quad(st, hole[0], hole[1], hole[2], hole[3], Color(0.02, 0.015, 0.02), Vector3(0.0, -1.0, 0.0))
	for sx in [-1.0, 1.0]:   # collar planks
		_box(st, Vector3(0.72 * sx, 0.03, 0.0), Vector3(0.22, 0.14, 1.66), WOOD_DARK)
		_box(st, Vector3(0.0, 0.03, 0.72 * sx), Vector3(1.22, 0.14, 0.22), WOOD_DARK)
	for px in [-0.72, 0.72]:
		for pz in [-0.72, 0.72]:
			_box(st, Vector3(px, 0.55 - GROUND_SINK * 0.5, pz), Vector3(0.14, 1.1 + GROUND_SINK, 0.14), WOOD)
	_box(st, Vector3(0.0, 1.12, -0.72), Vector3(1.62, 0.14, 0.16), WOOD_DARK)
	_box(st, Vector3(0.0, 1.12, 0.72), Vector3(1.62, 0.14, 0.16), WOOD_DARK)
	_box(st, Vector3(0.0, 1.22, 0.0), Vector3(0.16, 0.12, 1.62), WOOD)
	for sx in [-0.22, 0.22]:   # ladder rails out of the hole
		_box(st, Vector3(sx, 0.35, -0.5), Vector3(0.06, 1.1, 0.06), WOOD.lightened(0.1))
	for i in 4:
		_box(st, Vector3(0.0, -0.05 + 0.26 * float(i), -0.5), Vector3(0.44, 0.05, 0.05), WOOD.lightened(0.15))
	_box(st, Vector3(0.0, 1.0, 0.0), Vector3(0.04, 0.22, 0.04), WOOD_DARK)   # lantern hook
	_blob(g, Vector3(0.0, 0.82, 0.0), Vector3(0.11, 0.15, 0.11), 3, 6, rng, 0.0, Color(1.0, 0.62, 0.22), Color(1.0, 0.86, 0.5))
	return _commit(st, g, true)


## The L-1 return ladder: two rails up to a glowing hatch of daylight.
static func _build_return_ladder() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(241)
	for sx in [-0.26, 0.26]:
		_box(st, Vector3(sx, 1.6 - GROUND_SINK * 0.5, 0.0), Vector3(0.07, 3.2 + GROUND_SINK, 0.07), WOOD)
	for i in 11:
		_box(st, Vector3(0.0, 0.2 + 0.28 * float(i), 0.0), Vector3(0.52, 0.05, 0.05), WOOD.lightened(0.12))
	_box(st, Vector3(0.0, 3.25, 0.0), Vector3(1.3, 0.1, 1.3), WOOD_DARK)
	_quad(g, Vector3(-0.5, 3.19, -0.5), Vector3(0.5, 3.19, -0.5), Vector3(0.5, 3.19, 0.5), Vector3(-0.5, 3.19, 0.5), Color(1.0, 0.92, 0.66), Vector3(0.0, 4.0, 0.0))
	_blob(g, Vector3(0.45, 1.3, 0.0), Vector3(0.09, 0.12, 0.09), 3, 6, rng, 0.0, Color(1.0, 0.62, 0.22), Color(1.0, 0.86, 0.5))
	return _commit(st, g, true)


## A 3D cave mouth embedded in a terraced rock hill: two stone jambs (x +-1.55, matching the cave colliders), a mossy lintel, a deep
## recessed dark tunnel, bioluminescent moss strips and two warm lanterns. The opening faces +z.
static func _build_cave_mouth() -> ArrayMesh:
	var st := _st()
	var g := _st()
	var rng := _rng(263)
	# the hill the cave is cut into (behind the opening)
	var tiers := [[3.0, 2.0, 0.0, 1.3], [2.3, 1.55, 1.3, 2.5], [1.5, 1.05, 2.5, 3.5]]
	for ti in tiers.size():
		var t: Array = tiers[ti]
		var y0 := float(t[2]) - (GROUND_SINK if ti == 0 else 0.02)
		var cz := -2.9 - 0.12 * float(ti)
		var lo := _ring(Vector3(0.0, y0, cz), float(t[0]), float(t[1]), 11, rng, 0.06, 0.25)
		var hi := PackedVector3Array()
		for p in lo:
			hi.append(Vector3(p.x * 0.88, float(t[3]), cz + (p.z - cz) * 0.88))
		_band(st, lo, hi, BASALT.darkened(0.2), BASALT.darkened(0.05), true, MOSS.darkened(0.1 * float(ti)))
	# stone jambs and lintel
	for sx in [-1.0, 1.0]:
		_trunk(st, Vector3(1.55 * sx, -GROUND_SINK, -0.35), 2.55, 0.68, 0.52, 3, 6, Vector3(-0.12 * sx, 0.0, 0.0), rng, BASALT.darkened(0.05), BASALT_HI, BASALT_HI)
	_blob(st, Vector3(0.0, 2.55, -0.35), Vector3(2.3, 0.55, 0.85), 3, 9, rng, 0.12, BASALT, BASALT_HI)
	_blob(st, Vector3(0.0, 2.95, -0.45), Vector3(1.5, 0.3, 0.6), 3, 7, rng, 0.12, MOSS.darkened(0.1), MOSS.lightened(0.1))
	# recessed tunnel: dark walls going back into the hill
	var tunnel := Color(0.035, 0.03, 0.06)
	_quad(st, Vector3(-1.05, -0.02, -0.75), Vector3(1.05, -0.02, -0.75), Vector3(0.95, 2.05, -0.75), Vector3(-0.95, 2.05, -0.75), tunnel, Vector3(0.0, 1.0, 2.0))
	_quad(st, Vector3(-0.85, -0.02, -2.9), Vector3(0.85, -0.02, -2.9), Vector3(0.75, 1.8, -2.9), Vector3(-0.75, 1.8, -2.9), Color(0.01, 0.01, 0.02), Vector3(0.0, 1.0, 0.0))
	for sx in [-1.0, 1.0]:
		_quad(st, Vector3(1.05 * sx, -0.02, -0.75), Vector3(0.85 * sx, -0.02, -2.9), Vector3(0.75 * sx, 1.8, -2.9), Vector3(0.95 * sx, 2.05, -0.75), tunnel.lightened(0.04), Vector3(0.0, 1.0, -1.8))
	_quad(st, Vector3(-0.95, 2.05, -0.75), Vector3(0.95, 2.05, -0.75), Vector3(0.75, 1.8, -2.9), Vector3(-0.75, 1.8, -2.9), tunnel.darkened(0.2), Vector3(0.0, 0.0, -1.8))
	# bioluminescent moss strips around the opening and on the hill
	for i in 7:
		var a := PI * (float(i) + 0.5) / 7.0
		_crystal(g, Vector3(cos(a) * 1.25, 0.4 + sin(a) * 1.75, -0.1), Vector3(0.0, -1.0, 0.3).normalized(), 0.05, 0.28, Color(0.45, 1.0, 0.86))
	for i in 5:
		_blob(g, Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.8, 2.6), -1.6 - rng.randf_range(0.0, 1.2)), Vector3(0.12, 0.06, 0.12), 2, 5, rng, 0.0, Color(0.6, 0.45, 1.0), Color(0.75, 0.6, 1.0))
	# warm lanterns on posts either side of the entrance
	for sx in [-1.0, 1.0]:
		_box(st, Vector3(2.35 * sx, 0.6 - GROUND_SINK * 0.5, 0.55), Vector3(0.1, 1.2 + GROUND_SINK, 0.1), WOOD_DARK)
		_box(st, Vector3(2.35 * sx, 1.24, 0.55), Vector3(0.26, 0.06, 0.26), WOOD_DARK)
		_blob(g, Vector3(2.35 * sx, 1.1, 0.55), Vector3(0.12, 0.15, 0.12), 3, 6, rng, 0.0, Color(1.0, 0.62, 0.22), Color(1.0, 0.88, 0.5))
	return _commit(st, g, true)
