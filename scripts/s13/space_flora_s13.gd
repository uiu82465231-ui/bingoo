class_name SpaceFloraS13
extends RefCounted
## Sprint 13 (2.5D space art): alien flora geometry for the shared S5 model builder. WorldMeshBuilderS5 keeps its ids, cache,
## materials and sizes; only the shapes and colours change here, so every collider, footprint, occluder box and test contract
## stays the same (trunk grounded and >= 1 m, canopy >= 1.8 m with a glow surface, resting on the trunk).
##
##   tree_root    -> Xenogrove organ pipes (teal glass pipes on a violet root bulb)
##   tree_giant   -> tall magenta / teal organ-pipe spire cluster
##   tree_wetland -> spore stalks with glowing bulb caps (Alien Sea shores)
##   tree_crystal -> stepped hexagonal basalt columns crowned by magenta / cyan crystal spires (Crystal Highlands)
## bush -> spore pod cluster, stump -> sheared pipe stub, mushroom_ring -> crystal sprout ring, rubble -> meteoric iron scrap.

const STALK := Color(0.20, 0.15, 0.28)
const STALK_HI := Color(0.30, 0.23, 0.40)
const PIPE_TEAL := Color(0.16, 0.42, 0.48)
const PIPE_TEAL_HI := Color(0.42, 0.80, 0.82)
const PIPE_MAG := Color(0.42, 0.17, 0.45)
const PIPE_MAG_HI := Color(0.82, 0.42, 0.80)
const GLOW_CYAN := Color(0.55, 1.0, 0.96)
const GLOW_MAG := Color(1.0, 0.55, 0.95)
const GLOW_AMBER := Color(1.0, 0.78, 0.38)
const COLUMN := Color(0.11, 0.11, 0.16)
const COLUMN_HI := Color(0.24, 0.23, 0.32)
const IRON := Color(0.24, 0.20, 0.22)
const IRON_HI := Color(0.46, 0.40, 0.42)


static func build_tree(variant: String) -> Dictionary:
	var trunk := WorldMeshBuilderS5._st()
	var canopy := WorldMeshBuilderS5._st()
	var glow := WorldMeshBuilderS5._st()
	var tg := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(variant.hash() + 1300)
	var base := Vector3(0.0, -WorldMeshBuilderS5.GROUND_SINK, 0.0)
	match variant:
		"tree_giant":
			_root_bulb(trunk, base, 0.62, rng)
			_pipe_cluster(trunk, canopy, glow, rng, 7, 0.58, Vector2(0.16, 0.30), Vector2(2.6, 4.3), PIPE_MAG, PIPE_MAG_HI, GLOW_MAG, GLOW_CYAN)
		"tree_wetland":
			_root_bulb(trunk, base, 0.34, rng)
			for i in 4:
				var a := TAU * float(i) / 4.0 + rng.randf_range(-0.3, 0.3)
				var foot := Vector3(cos(a) * 0.16, -WorldMeshBuilderS5.GROUND_SINK, sin(a) * 0.16)
				var h := rng.randf_range(1.15, 1.6)
				var lean := Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45)
				var top := WorldMeshBuilderS5._trunk(trunk, foot, h, 0.07, 0.05, 3, 5, lean, rng, STALK, STALK_HI, STALK_HI)
				var c := WorldMeshBuilderS5._centroid(top)
				var cap_c := c + Vector3(0.0, 0.32, 0.0)
				WorldMeshBuilderS5._blob(canopy, cap_c, Vector3(0.42, 0.34, 0.42) * rng.randf_range(0.85, 1.15), 4, 7, rng, 0.08, Color(0.18, 0.30, 0.42), Color(0.38, 0.62, 0.74))
				WorldMeshBuilderS5._blob(glow, cap_c + Vector3(0.0, 0.3, 0.0), Vector3(0.14, 0.1, 0.14), 2, 6, rng, 0.0, GLOW_CYAN.darkened(0.1), GLOW_CYAN)
				WorldMeshBuilderS5._pods(glow, cap_c - Vector3(0.0, 0.1, 0.0), 0.3, 3, rng, GLOW_MAG)
			# a tall central spore stalk keeps the canopy an occluder (>= 1.05 m tall)
			var ct := WorldMeshBuilderS5._trunk(canopy, Vector3(0.0, 0.9, 0.0), 1.2, 0.08, 0.05, 2, 5, Vector3(0.05, 0.0, -0.05), rng, STALK_HI, STALK_HI.lightened(0.15), STALK_HI)
			var cc := WorldMeshBuilderS5._centroid(ct)
			WorldMeshBuilderS5._blob(canopy, cc + Vector3(0.0, 0.18, 0.0), Vector3(0.36, 0.26, 0.36), 3, 7, rng, 0.08, Color(0.30, 0.20, 0.44), Color(0.58, 0.42, 0.74))
			WorldMeshBuilderS5._blob(glow, cc + Vector3(0.0, 0.42, 0.0), Vector3(0.12, 0.1, 0.12), 2, 6, rng, 0.0, GLOW_MAG.darkened(0.1), GLOW_MAG)
		"tree_crystal":
			# stepped hexagonal basalt columns (the trunk), crowned by crystal spires (the canopy)
			var cols := [[Vector3(0.0, 0.0, 0.0), 0.3, 1.25], [Vector3(0.42, 0.0, 0.16), 0.22, 0.85], [Vector3(-0.34, 0.0, 0.26), 0.2, 0.6],
				[Vector3(0.08, 0.0, -0.4), 0.2, 1.05]]
			for e in cols:
				WorldMeshBuilderS5._trunk(trunk, (e[0] as Vector3) + base, float(e[2]), float(e[1]), float(e[1]), 1, 6, Vector3.ZERO, rng, COLUMN, COLUMN_HI, COLUMN_HI.lightened(0.12))
			var top_y := 1.25 - WorldMeshBuilderS5.GROUND_SINK
			WorldMeshBuilderS5._crystal(canopy, Vector3(0.0, top_y - 0.1, 0.0), Vector3.UP, 0.34, 1.9, Color(0.46, 0.26, 0.62))
			WorldMeshBuilderS5._crystal(canopy, Vector3(0.2, top_y - 0.15, 0.1), Vector3(0.35, 1.0, 0.2).normalized(), 0.2, 1.15, Color(0.22, 0.52, 0.66))
			WorldMeshBuilderS5._crystal(canopy, Vector3(-0.2, top_y - 0.15, -0.08), Vector3(-0.4, 1.0, -0.1).normalized(), 0.18, 1.0, Color(0.56, 0.30, 0.66))
			WorldMeshBuilderS5._crystal(glow, Vector3(0.0, top_y + 1.55, 0.0), Vector3.UP, 0.07, 0.5, GLOW_MAG)
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				WorldMeshBuilderS5._crystal(glow, Vector3(cos(a) * 0.5, 0.35 + 0.1 * float(i % 2), sin(a) * 0.5), Vector3(cos(a), 0.9, sin(a)).normalized(), 0.05, 0.3,
					GLOW_CYAN if i % 2 == 0 else GLOW_MAG)
		_:   # tree_root: Xenogrove organ pipes
			_root_bulb(trunk, base, 0.44, rng)
			_pipe_cluster(trunk, canopy, glow, rng, 6, 0.42, Vector2(0.12, 0.22), Vector2(2.1, 3.3), PIPE_TEAL, PIPE_TEAL_HI, GLOW_CYAN, GLOW_MAG)
	return {"trunk": WorldMeshBuilderS5._commit(trunk, tg, false), "canopy": WorldMeshBuilderS5._commit(canopy, glow, true)}


## A low violet root bulb with splayed tendrils; the trunk part also carries short pipe stubs so it stands >= 1 m.
static func _root_bulb(st: SurfaceTool, base: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	WorldMeshBuilderS5._blob(st, base + Vector3(0.0, r * 0.35, 0.0), Vector3(r, r * 0.6, r), 3, 8, rng, 0.1, STALK.darkened(0.1), STALK_HI)
	WorldMeshBuilderS5._roots(st, r * 0.8, 5, r * 0.9, rng, STALK.darkened(0.05))


## Organ pipes: the lower stubs (to y 1.15) go in the trunk, the tall glassy pipes from y 0.95 up go in the canopy; each pipe
## ends in a glowing rim cap (glow surface) and a few spore beads.
static func _pipe_cluster(trunk: SurfaceTool, canopy: SurfaceTool, glow: SurfaceTool, rng: RandomNumberGenerator, count: int, spread: float,
		radius: Vector2, height: Vector2, col: Color, col_hi: Color, rim: Color, bead: Color) -> void:
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.25, 0.25)
		var d := spread * (0.35 if i == 0 else rng.randf_range(0.55, 1.0))
		var foot := Vector3(cos(a) * d, -WorldMeshBuilderS5.GROUND_SINK, sin(a) * d) if i > 0 else Vector3(0.0, -WorldMeshBuilderS5.GROUND_SINK, 0.0)
		var r := lerpf(radius.y, radius.x, float(i) / float(maxi(1, count - 1)))
		var h := lerpf(height.y, height.x, float(i) / float(maxi(1, count - 1))) * rng.randf_range(0.92, 1.05)
		var lean := Vector3(cos(a), 0.0, sin(a)) * (0.06 + 0.1 * d)
		WorldMeshBuilderS5._trunk(trunk, foot, 1.25, r * 1.08, r, 1, 6, lean * 0.2, rng, STALK, STALK_HI, STALK_HI)
		var top := WorldMeshBuilderS5._trunk(canopy, foot + Vector3(0.0, 1.05, 0.0) + lean * 0.2, h - 1.05, r, r * 0.82, 3, 6, lean, rng, col, col_hi, col.darkened(0.45))
		var c := WorldMeshBuilderS5._centroid(top)
		WorldMeshBuilderS5._crystal(glow, c - Vector3(0.0, 0.06, 0.0), Vector3.UP, r * 0.9, 0.14, rim)
		if i % 2 == 0:
			WorldMeshBuilderS5._blob(glow, c + Vector3(r * 1.3, -0.4, 0.0), Vector3(0.06, 0.06, 0.06), 2, 5, rng, 0.0, bead.darkened(0.1), bead)


static func build_bush() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1371)
	var offs := [Vector3(0.0, 0.26, 0.0), Vector3(0.34, 0.18, 0.12), Vector3(-0.3, 0.2, -0.16), Vector3(0.05, 0.16, 0.34)]
	for i in offs.size():
		var o: Vector3 = offs[i]
		var col := Color(0.22, 0.16, 0.34) if i % 2 == 0 else Color(0.14, 0.30, 0.36)
		WorldMeshBuilderS5._blob(st, o + Vector3(0.0, -WorldMeshBuilderS5.GROUND_SINK, 0.0), Vector3(0.34, 0.3, 0.32) * (1.0 - 0.12 * float(i)), 3, 6, rng, 0.12, col.darkened(0.1), col.lightened(0.22))
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.2
		WorldMeshBuilderS5._crystal(g, Vector3(cos(a) * 0.3, 0.3 + 0.08 * float(i % 2), sin(a) * 0.28), Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4).normalized(), 0.04, 0.22,
			GLOW_CYAN if i % 2 == 0 else GLOW_MAG)
	return WorldMeshBuilderS5._commit(st, g, true)


static func build_stump() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1383)
	var top := WorldMeshBuilderS5._trunk(st, Vector3(0.0, -WorldMeshBuilderS5.GROUND_SINK, 0.0), 0.48, 0.34, 0.3, 1, 6, Vector3.ZERO, rng, STALK, STALK_HI, Color(0.10, 0.08, 0.14))
	var c := WorldMeshBuilderS5._centroid(top)
	for i in top.size():
		WorldMeshBuilderS5._tri(g, top[i], top[(i + 1) % top.size()], c + Vector3(0.0, 0.004, 0.0), PIPE_TEAL_HI.darkened(0.2), c - Vector3(0, 0.3, 0))
	WorldMeshBuilderS5._roots(st, 0.34, 4, 0.35, rng, STALK.darkened(0.08))
	return WorldMeshBuilderS5._commit(st, g, true)


static func build_rubble() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1397)
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.1, 0.45)
		var sz := rng.randf_range(0.1, 0.2)
		if i % 2 == 0:
			WorldMeshBuilderS5._box(st, Vector3(cos(a) * r, sz * 0.25 - WorldMeshBuilderS5.GROUND_SINK * 0.5, sin(a) * r), Vector3(sz * 2.0, sz * 0.5, sz * 1.2), IRON_HI.darkened(0.15))
		else:
			WorldMeshBuilderS5._blob(st, Vector3(cos(a) * r, sz * 0.6 - WorldMeshBuilderS5.GROUND_SINK, sin(a) * r), Vector3(sz, sz * 0.8, sz), 3, 5, rng, 0.25, IRON, IRON_HI)
	return WorldMeshBuilderS5._commit(st, g, false)


static func build_sprout_ring() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1401)
	var tips := [GLOW_CYAN, GLOW_AMBER, GLOW_MAG]
	for i in 7:
		var a := TAU * float(i) / 7.0 + rng.randf_range(-0.15, 0.15)
		var p := Vector3(cos(a) * 1.15, -WorldMeshBuilderS5.GROUND_SINK, sin(a) * 1.1)
		var h := rng.randf_range(0.32, 0.6) + WorldMeshBuilderS5.GROUND_SINK
		WorldMeshBuilderS5._crystal(st, p, Vector3(rng.randf_range(-0.2, 0.2), 1.0, rng.randf_range(-0.2, 0.2)).normalized(), 0.07, h, COLUMN_HI)
		WorldMeshBuilderS5._crystal(g, p + Vector3(0.0, h * 0.55, 0.0), Vector3.UP, 0.05, h * 0.6, tips[i % tips.size()])
	return WorldMeshBuilderS5._commit(st, g, true)
