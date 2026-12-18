class_name MegafaunaMeshS7
extends RefCounted
## Sprint 7 articulated low-poly megafauna meshes (procedural, vertex-coloured, faceted, cached per part; no .glb). Built at real
## world size with the same helpers and shared materials as WorldMeshBuilderS5. Each species is a set of parts with pivots so the
## body node can animate them (legs swing at the hip, the neck sways, wings flap at the shoulder, tendrils trail):
##   canopy_titan     ~9.6 m tall, ~12.4 m long, 4 pillar legs, long curving neck, tail, glowing moss / fungus on its back
##   sky_leviathan    ~13.2 m wingspan, ~10 m long manta / sky-whale with glowing wing edges and trailing tendrils
##   basalt_behemoth  ~5.9 m tall (crystal spikes), ~8.2 m long armoured basalt quadruped with horns
## layout(sid) -> [{role, mesh, pivot: Vector3}]; feet reach y = -GROUND_SINK in the rest pose (grounded).

const SINK := 0.12
const PART_IDS := ["titan_body", "titan_neck", "titan_tail", "titan_leg", "behemoth_body", "behemoth_head", "behemoth_leg",
	"leviathan_body", "leviathan_wing_r", "leviathan_wing_l", "leviathan_tendrils"]

static var _cache: Dictionary = {}
static var _mat_glow: StandardMaterial3D

const TITAN_HIP_Y := 4.6
const TITAN_LEGS := [Vector3(1.6, 4.6, 2.6), Vector3(-1.6, 4.6, 2.6), Vector3(1.6, 4.6, -2.4), Vector3(-1.6, 4.6, -2.4)]
const BEHEMOTH_HIP_Y := 2.2
const BEHEMOTH_LEGS := [Vector3(1.45, 2.2, 2.0), Vector3(-1.45, 2.2, 2.0), Vector3(1.45, 2.2, -1.9), Vector3(-1.45, 2.2, -1.9)]


## [{role, mesh: ArrayMesh, pivot: Vector3}] in the species' local frame (+z = forward, y = 0 = ground).
static func layout(sid: String) -> Array:
	var out: Array = []
	match sid:
		"canopy_titan":
			out.append({"role": "body", "mesh": part("titan_body"), "pivot": Vector3.ZERO})
			out.append({"role": "neck", "mesh": part("titan_neck"), "pivot": Vector3(0.0, 6.3, 3.4)})
			out.append({"role": "tail", "mesh": part("titan_tail"), "pivot": Vector3(0.0, 5.4, -3.6)})
			for i in TITAN_LEGS.size():
				out.append({"role": "leg_%d" % i, "mesh": part("titan_leg"), "pivot": TITAN_LEGS[i]})
		"basalt_behemoth":
			out.append({"role": "body", "mesh": part("behemoth_body"), "pivot": Vector3.ZERO})
			out.append({"role": "neck", "mesh": part("behemoth_head"), "pivot": Vector3(0.0, 3.2, 2.9)})
			for i in BEHEMOTH_LEGS.size():
				out.append({"role": "leg_%d" % i, "mesh": part("behemoth_leg"), "pivot": BEHEMOTH_LEGS[i]})
		"sky_leviathan":
			out.append({"role": "body", "mesh": part("leviathan_body"), "pivot": Vector3.ZERO})
			out.append({"role": "wing_r", "mesh": part("leviathan_wing_r"), "pivot": Vector3(1.1, 0.0, 0.6)})
			out.append({"role": "wing_l", "mesh": part("leviathan_wing_l"), "pivot": Vector3(-1.1, 0.0, 0.6)})
			out.append({"role": "tail", "mesh": part("leviathan_tendrils"), "pivot": Vector3(0.0, -0.1, -4.6)})
	return out


## The rest-pose bounding box of a whole species (union of the parts at their pivots).
static func assembled_aabb(sid: String) -> AABB:
	var box := AABB()
	var first := true
	for e in layout(sid):
		var m: ArrayMesh = e.mesh
		var ab := m.get_aabb()
		ab.position += e.pivot as Vector3
		box = ab if first else box.merge(ab)
		first = false
	return box


## Sprint 9: one shared glow material for every megafauna part (Titan back mushrooms / antlers / eyes, Leviathan wing rims,
## spots and tendrils, Behemoth crystal spines / eyes): a copy of the S5 glow look, so WeatherControllerS9 can brighten the
## giants on its own (they are living landmarks in the spore mist). Never a light node.
static func glow_material() -> StandardMaterial3D:
	if _mat_glow == null:
		var m := WorldMeshBuilderS5.glow_material().duplicate() as StandardMaterial3D
		m.resource_name = "S7MegaGlow"
		_mat_glow = m
	return _mat_glow


static func part(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var m: ArrayMesh
	match id:
		"titan_body":
			m = _titan_body()
		"titan_neck":
			m = _titan_neck()
		"titan_tail":
			m = _tail(Vector3(1.1, 0.9, 0.0), 2.8, Color(0.30, 0.40, 0.36), Color(0.40, 0.52, 0.46), 401)
		"titan_leg":
			m = _leg(TITAN_HIP_Y, 0.72, 0.58, Color(0.28, 0.36, 0.33), Color(0.38, 0.48, 0.44), 411)
		"behemoth_body":
			m = _behemoth_body()
		"behemoth_head":
			m = _behemoth_head()
		"behemoth_leg":
			m = _leg(BEHEMOTH_HIP_Y, 0.78, 0.66, Color(0.18, 0.18, 0.22), Color(0.30, 0.29, 0.34), 431)
		"leviathan_body":
			m = _leviathan_body()
		"leviathan_wing_r":
			m = _leviathan_wing(1.0)
		"leviathan_wing_l":
			m = _leviathan_wing(-1.0)
		"leviathan_tendrils":
			m = _leviathan_tendrils()
		_:
			m = WorldMeshBuilderS5.mesh("rock")
	if id != "" and id in PART_IDS and m.get_surface_count() > 1:
		m.surface_set_material(1, glow_material())
	_cache[id] = m
	return m


# --- parts -------------------------------------------------------------------------------------------------------------

## A pillar leg from the hip (y = 0 at the pivot) down to the foot pad at -hip_y - SINK.
static func _leg(hip_y: float, r_top: float, r_foot: float, col_lo: Color, col_hi: Color, seed_v: int) -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(seed_v)
	var foot := Vector3(0.0, -hip_y - SINK, 0.0)
	WorldMeshBuilderS5._trunk(st, foot, hip_y * 0.52, r_foot * 1.25, r_foot, 2, 7, Vector3.ZERO, rng, col_lo.darkened(0.15), col_lo, col_lo)
	WorldMeshBuilderS5._trunk(st, foot + Vector3(0.0, hip_y * 0.5, 0.0), hip_y * 0.52 + SINK, r_foot, r_top, 2, 7, Vector3(0.0, 0.0, 0.05), rng, col_lo, col_hi, col_hi)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, -0.1, 0.0), Vector3(r_top * 1.15, r_top * 0.9, r_top * 1.15), 3, 7, rng, 0.08, col_lo, col_hi)
	for i in 3:   # toes
		var a := -0.6 + 0.6 * float(i)
		WorldMeshBuilderS5._blob(st, foot + Vector3(sin(a) * r_foot * 1.1, 0.12, cos(a) * r_foot * 1.1), Vector3(0.2, 0.14, 0.24) * (r_foot / 0.6), 2, 5, rng, 0.05,
			col_lo.darkened(0.25), col_lo)
	return WorldMeshBuilderS5._commit(st, g, false)


static func _titan_body() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(397)
	var hide := Color(0.30, 0.40, 0.36)
	var top := Color(0.42, 0.56, 0.48)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 5.6, 0.0), Vector3(2.4, 1.6, 4.0), 5, 10, rng, 0.08, hide.darkened(0.2), top)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 6.4, -0.4), Vector3(1.9, 1.0, 3.2), 4, 9, rng, 0.08, hide, top.lightened(0.05))
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 4.6, 0.0), Vector3(1.8, 0.7, 3.2), 3, 8, rng, 0.06, Color(0.50, 0.52, 0.44), Color(0.58, 0.60, 0.50))   # pale belly
	# moss and fungus gardens on the back (body surface) with glowing caps (glow surface)
	for i in 9:
		var z := -2.8 + 0.7 * float(i)
		var x := rng.randf_range(-1.1, 1.1)
		var y := 6.4 + 1.0 * sqrt(maxf(0.0, 1.0 - pow(z / 3.4, 2.0))) - 0.05
		WorldMeshBuilderS5._blob(st, Vector3(x, y, z), Vector3(0.45, 0.22, 0.4), 2, 6, rng, 0.2, Color(0.22, 0.42, 0.26), Color(0.34, 0.58, 0.34))
		var cap := Color(0.45, 1.0, 0.82) if i % 3 != 1 else Color(0.85, 0.6, 1.0)
		WorldMeshBuilderS5._blob(g, Vector3(x + 0.18, y + 0.28, z), Vector3(0.16, 0.1, 0.16), 2, 6, rng, 0.0, cap.darkened(0.2), cap)
		if i % 2 == 0:
			WorldMeshBuilderS5._crystal(g, Vector3(x - 0.2, y + 0.1, z + 0.2), Vector3(0.1, 1.0, 0.0).normalized(), 0.05, 0.35, Color(0.5, 1.0, 0.86))
	return WorldMeshBuilderS5._commit(st, g, true)


## Neck + head, from the shoulder pivot curving up and forward to the head (~9.6 m tall in place).
static func _titan_neck() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(409)
	var hide := Color(0.32, 0.42, 0.38)
	var pts := [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.6), Vector3(0.0, 1.7, 1.1), Vector3(0.0, 2.3, 1.7), Vector3(0.0, 2.7, 2.3)]
	var rad := [1.0, 0.85, 0.7, 0.6, 0.52]
	var prev := WorldMeshBuilderS5._ring(pts[0], rad[0], rad[0], 8, rng, 0.05)
	for i in range(1, pts.size()):
		var nxt := WorldMeshBuilderS5._ring(pts[i], float(rad[i]), float(rad[i]) * 0.9, 8, rng, 0.05)
		WorldMeshBuilderS5._band(st, prev, nxt, hide.darkened(0.1), hide.lightened(0.05 * float(i)), false, hide)
		prev = nxt
	var head := Vector3(0.0, 2.85, 2.7)
	WorldMeshBuilderS5._blob(st, head, Vector3(0.62, 0.55, 0.95), 4, 8, rng, 0.06, hide, hide.lightened(0.15))
	# Sprint 13: an alien geometric head: a faceted prow instead of a muzzle and a vertical tri-sensor crest instead of eyes.
	WorldMeshBuilderS5._crystal(st, head + Vector3(0.0, -0.12, 0.45), Vector3(0.0, -0.15, 1.0).normalized(), 0.36, 0.95, hide.lightened(0.08))
	for k in 3:
		WorldMeshBuilderS5._crystal(g, head + Vector3(0.0, 0.05 + 0.17 * float(k), 0.78 - 0.1 * float(k)), Vector3(0.0, 0.25, 1.0).normalized(), 0.05, 0.16, Color(1.0, 0.86, 0.45))
	for sx in [-1.0, 1.0]:
		WorldMeshBuilderS5._crystal(g, head + Vector3(0.25 * sx, 0.45, -0.1), Vector3(0.3 * sx, 1.0, -0.4).normalized(), 0.06, 0.55, Color(0.55, 1.0, 0.86))   # antler fronds
	return WorldMeshBuilderS5._commit(st, g, true)


static func _tail(r0: Vector3, length: float, col: Color, col_hi: Color, seed_v: int) -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(seed_v)
	var prev := WorldMeshBuilderS5._ring(Vector3.ZERO, r0.x, r0.y, 7, rng, 0.05)
	var segs := 4
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var c := Vector3(0.0, -t * t * 1.6, -t * length)
		var nxt := WorldMeshBuilderS5._ring(c, r0.x * (1.0 - 0.8 * t) + 0.1, r0.y * (1.0 - 0.8 * t) + 0.1, 7, rng, 0.05)
		WorldMeshBuilderS5._band(st, prev, nxt, col, col_hi, i == segs, col_hi)
		prev = nxt
	return WorldMeshBuilderS5._commit(st, g, false)


static func _behemoth_body() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(421)
	var basalt := Color(0.20, 0.20, 0.25)
	var plate := Color(0.34, 0.33, 0.40)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 3.3, 0.0), Vector3(1.9, 1.5, 3.0), 5, 9, rng, 0.12, basalt, plate)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 4.0, -0.3), Vector3(1.6, 0.85, 2.5), 4, 8, rng, 0.15, basalt.lightened(0.05), plate.lightened(0.05))
	for i in 4:   # armour plates
		var z := -2.0 + 1.3 * float(i)
		WorldMeshBuilderS5._blob(st, Vector3(0.0, 4.55, z), Vector3(1.25, 0.32, 0.6), 2, 7, rng, 0.1, plate, plate.lightened(0.12))
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 2.9, -3.3), Vector3(0.75, 0.6, 1.1), 3, 7, rng, 0.1, basalt, plate)   # stub tail
	for i in 7:   # dorsal crystal spikes (amber / violet), tips at ~5.9 m
		var z := -2.4 + 0.8 * float(i)
		var col := Color(1.0, 0.66, 0.26) if i % 2 == 0 else Color(0.78, 0.48, 1.0)
		WorldMeshBuilderS5._crystal(g, Vector3(0.0, 4.75, z), Vector3(0.0, 1.0, -0.15).normalized(), 0.16, 1.12 - 0.08 * absf(float(i) - 3.0), col)
		WorldMeshBuilderS5._crystal(g, Vector3(0.75 * (1.0 if i % 2 == 0 else -1.0), 4.4, z + 0.3), Vector3(0.5 * (1.0 if i % 2 == 0 else -1.0), 1.0, 0.0).normalized(), 0.09, 0.55, col)
	return WorldMeshBuilderS5._commit(st, g, true)


static func _behemoth_head() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(433)
	var basalt := Color(0.22, 0.21, 0.27)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, -0.1, 0.9), Vector3(1.05, 0.85, 1.2), 4, 8, rng, 0.12, basalt, basalt.lightened(0.15))
	WorldMeshBuilderS5._blob(st, Vector3(0.0, -0.45, 1.85), Vector3(0.7, 0.45, 0.6), 3, 7, rng, 0.1, basalt.darkened(0.1), basalt.lightened(0.1))
	for sx in [-1.0, 1.0]:
		WorldMeshBuilderS5._cone(st, Vector3(0.65 * sx, 0.45, 0.9), 0.24, 1.1, 6, Color(0.62, 0.56, 0.46), Color(0.86, 0.80, 0.66), rng, Vector3(0.35 * sx, 0.0, 0.45))
	# Sprint 13: a glowing crystal visor slit across the brow instead of a pair of eyes.
	WorldMeshBuilderS5._box(g, Vector3(0.0, 0.08, 1.72), Vector3(0.95, 0.07, 0.1), Color(1.0, 0.58, 0.24))
	return WorldMeshBuilderS5._commit(st, g, true)


static func _leviathan_body() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(443)
	var skin := Color(0.20, 0.24, 0.42)
	var belly := Color(0.40, 0.46, 0.66)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 0.0, 0.0), Vector3(1.6, 0.7, 5.0), 4, 10, rng, 0.05, belly, skin)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 0.35, 0.6), Vector3(1.1, 0.5, 3.2), 3, 8, rng, 0.05, skin, skin.lightened(0.1))
	for i in 8:   # glowing spots along the back
		var z := -3.6 + 1.0 * float(i)
		WorldMeshBuilderS5._blob(g, Vector3(0.55 * (1.0 if i % 2 == 0 else -1.0), 0.62, z), Vector3(0.12, 0.06, 0.16), 2, 5, rng, 0.0, Color(0.45, 0.95, 1.0), Color(0.75, 1.0, 1.0))
	for k in 5:   # Sprint 13: an arc of sensor nodes along the leading edge instead of a pair of eyes
		var a := -0.9 + 0.45 * float(k)
		WorldMeshBuilderS5._blob(g, Vector3(sin(a) * 1.05, 0.2, 4.3 + cos(a) * 0.25), Vector3(0.08, 0.06, 0.08), 2, 5, rng, 0.0, Color(1.0, 0.9, 0.6), Color(1.0, 1.0, 0.85))
	return WorldMeshBuilderS5._commit(st, g, true)


## One wing from the shoulder pivot out to x = side * 5.5 (the full span is ~13.2 m with the body), swept back, glowing rim.
static func _leviathan_wing(side: float) -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var skin := Color(0.22, 0.26, 0.46)
	var tip := Color(0.30, 0.36, 0.60)
	var pts := [Vector3(0.0, 0.0, 2.6), Vector3(2.2 * side, 0.12, 1.6), Vector3(4.2 * side, 0.18, -0.2), Vector3(5.5 * side, 0.1, -1.8),
		Vector3(3.8 * side, 0.0, -2.2), Vector3(1.6 * side, -0.05, -2.6), Vector3(0.0, 0.0, -3.0)]
	var c := Vector3(1.8 * side, -0.4, -0.3)
	var top := Vector3(1.8 * side, 0.22, 0.0)
	var bottom := Vector3(1.8 * side, -0.12, 0.0)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		WorldMeshBuilderS5._tri(st, a, b, top, skin.lerp(tip, float(i) / 6.0), c)
		WorldMeshBuilderS5._tri(st, a, b, bottom, skin.darkened(0.2), c + Vector3(0.0, 0.8, 0.0))
	for i in range(1, 5):   # glowing leading / trailing rim
		var p: Vector3 = pts[i]
		WorldMeshBuilderS5._blob(g, p, Vector3(0.18, 0.06, 0.18), 2, 5, WorldMeshBuilderS5._rng(451 + i), 0.0, Color(0.45, 1.0, 0.95), Color(0.8, 1.0, 1.0))
	return WorldMeshBuilderS5._commit(st, g, true)


static func _leviathan_tendrils() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	for i in 3:
		var x := -0.5 + 0.5 * float(i)
		var prev := Vector3(x, 0.0, 0.0)
		for k in 6:
			var nxt := prev + Vector3(0.0, -0.18, -0.7)
			WorldMeshBuilderS5._box(g, (prev + nxt) * 0.5, Vector3(0.08, 0.08, 0.72), Color(0.5, 0.9, 1.0).lerp(Color(0.8, 0.55, 1.0), float(k) / 6.0))
			prev = nxt
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 0.0, 0.2), Vector3(0.5, 0.25, 0.6), 2, 6, WorldMeshBuilderS5._rng(461), 0.05, Color(0.2, 0.24, 0.42), Color(0.3, 0.34, 0.5))
	return WorldMeshBuilderS5._commit(st, g, true)
