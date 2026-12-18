class_name SpaceMeshS13
extends RefCounted
## Sprint 13 (2.5D space art): cached procedural meshes for the space base. Built once per id with the S5 helpers onto the two
## shared S5 materials (lit vertex colour body + unshaded glow, which S9 brightens by albedo), plus one shared glass material and
## a few shared flat materials for the habitat restyle. No lights, no scripts, no colliders: every mesh is visual only.
##
## Ids: habitat_relay (replaces the camp campfire art), crashed_starship (landmark with three empty core bays), planter_frame,
## crop meshes ("crop:<style>:<stage>", styles algae / crystal / bulb), habitat_porthole, habitat_solar, habitat_airlock,
## habitat_cables.

const HULL := Color(0.80, 0.82, 0.86)
const HULL_DARK := Color(0.40, 0.42, 0.50)
const HULL_BURN := Color(0.16, 0.14, 0.18)
const ORANGE := Color(0.96, 0.50, 0.16)
const ALLOY := Color(0.46, 0.49, 0.56)
const ALLOY_DARK := Color(0.22, 0.24, 0.30)
const SOLAR := Color(0.10, 0.16, 0.36)
const SOLAR_LINE := Color(0.34, 0.52, 0.82)
const BAY_DARK := Color(0.03, 0.03, 0.06)
## The three empty core bays of the crashed starship, in hull order (tail to nose): id, display name, socket glow colour.
const CORE_BAYS := [
	{"id": "thruster_core", "name": "Thruster Core", "color": Color(1.0, 0.62, 0.22), "x": -1.55},
	{"id": "life_support_regulator", "name": "Life-Support Regulator", "color": Color(0.45, 1.0, 0.95), "x": -0.3},
	{"id": "quantum_nav_core", "name": "Quantum Nav-Core", "color": Color(0.82, 0.52, 1.0), "x": 0.95},
]
## Crop styles: which space crop each S3 crop id reads as (ids unchanged; colours from the style).
const CROP_STYLE := {"glowroot": "algae", "starleaf": "algae", "sungrain": "crystal", "emberpepper": "crystal", "dewberry": "bulb"}
const STYLE_COLOR := {"algae": Color(0.36, 0.95, 1.0), "crystal": Color(1.0, 0.72, 0.28), "bulb": Color(0.74, 0.46, 1.0)}

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}
static var builds := 0


static func mesh(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var m: ArrayMesh
	if id.begins_with("crop:"):
		var p := id.split(":")
		m = _build_crop(p[1], int(p[2]), int(p[3]) if p.size() > 3 else 0)
	else:
		match id:
			"habitat_relay":
				m = _build_relay()
			"crashed_starship":
				m = _build_starship()
			"planter_frame":
				m = _build_planter_frame()
			"habitat_porthole":
				m = _build_porthole()
			"habitat_solar":
				m = _build_solar()
			"habitat_airlock":
				m = _build_airlock()
			"habitat_cables":
				m = _build_cables()
			"habitat_stripe":
				m = _build_stripe()
			_:
				m = WorldMeshBuilderS5.mesh("rubble")
	builds += 1
	_cache[id] = m
	return m


## Shared flat materials for restyled primitive meshes (white habitat panels, orange trim, glass ...). Unshaded ones are lit
## looks by brightened albedo, never emission.
static func material(id: String) -> StandardMaterial3D:
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	m.resource_name = "S13_" + id
	match id:
		"habitat_panel":
			m.albedo_color = Color(0.80, 0.82, 0.87)
		"habitat_panel_alt":
			m.albedo_color = Color(0.76, 0.78, 0.84)
		"habitat_trim":
			m.albedo_color = ORANGE
		"habitat_dome":
			m.albedo_color = Color(0.82, 0.84, 0.90)   # off-white + rough: no glare under the starlight
			m.roughness = 0.9
		"habitat_deck":
			m.albedo_color = Color(1.05, 0.86, 0.62)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.render_priority = -1
		"beacon_cyan":
			m.albedo_color = Color(0.6, 1.25, 1.3)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"glass":
			m.albedo_color = Color(0.62, 0.92, 1.0, 0.22)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.15
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		"nutrient_gel":
			m.albedo_color = Color(0.10, 0.26, 0.30)
		"nutrient_gel_wet":
			m.albedo_color = Color(0.12, 0.40, 0.46)
		"alloy":
			m.albedo_color = ALLOY
		_:
			m.albedo_color = Color(1, 0, 1)
	_mats[id] = m
	return m


## Shared glass hemisphere for the hydroponic planter domes (radius 0.7 m, 0.66 m tall).
static func planter_dome() -> Mesh:
	if _cache.has("planter_dome"):
		return _cache["planter_dome"]
	var sm := SphereMesh.new()
	sm.radius = 0.68
	sm.height = 1.32
	sm.is_hemisphere = true
	sm.radial_segments = 12
	sm.rings = 4
	sm.material = material("glass")
	_cache["planter_dome"] = sm
	return sm


static func clear_cache() -> void:
	_cache.clear()


# --- helpers ----------------------------------------------------------------------------------------------------------

## A ring in the YZ plane at x (the starship hull runs along x).
static func _ring_x(x: float, cy: float, ry: float, rz: float, sides: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in sides:
		var a := TAU * float(i) / float(sides) + PI / float(sides)
		pts.append(Vector3(x, cy + sin(a) * ry, cos(a) * rz))
	return pts


static func _band_x(st: SurfaceTool, lo: PackedVector3Array, hi: PackedVector3Array, top: Color, belly: Color, center: Vector3) -> void:
	var n := lo.size()
	for i in n:
		var j := (i + 1) % n
		var up := (lo[i].y + lo[j].y) * 0.5 - center.y
		WorldMeshBuilderS5._quad(st, lo[i], lo[j], hi[j], hi[i], belly.lerp(top, clampf(0.5 + up * 1.4, 0.0, 1.0)), center)


static func _cap(st: SurfaceTool, ring: PackedVector3Array, tip: Vector3, col: Color, center: Vector3) -> void:
	for i in ring.size():
		WorldMeshBuilderS5._tri(st, ring[i], ring[(i + 1) % ring.size()], tip, col, center)


# --- meshes -----------------------------------------------------------------------------------------------------------

## Habitat Relay pylon (stands where the camp campfire was): hex foot plate, three struts, an orange collar and a glowing
## cyan relay ring with a beacon tip. ~1.45 m.
static func _build_relay() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1301)
	WorldMeshBuilderS5._trunk(st, Vector3(0.0, -WorldMeshBuilderS5.GROUND_SINK, 0.0), 0.16 + WorldMeshBuilderS5.GROUND_SINK, 0.42, 0.38, 1, 6, Vector3.ZERO, rng, ALLOY_DARK, ALLOY, ALLOY)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		var foot := Vector3(cos(a) * 0.34, 0.04, sin(a) * 0.34)
		var top := Vector3(cos(a) * 0.08, 0.95, sin(a) * 0.08)
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.035
		WorldMeshBuilderS5._quad(st, foot - side, foot + side, top + side, top - side, ALLOY.lightened(0.1), Vector3(0.0, 0.5, 0.0))
	var mast_top := WorldMeshBuilderS5._trunk(st, Vector3(0.0, 0.1, 0.0), 1.05, 0.07, 0.05, 2, 6, Vector3.ZERO, rng, ALLOY, HULL, HULL)
	WorldMeshBuilderS5._trunk(st, Vector3(0.0, 0.55, 0.0), 0.16, 0.13, 0.13, 1, 6, Vector3.ZERO, rng, ORANGE.darkened(0.1), ORANGE, ORANGE)
	var c := WorldMeshBuilderS5._centroid(mast_top)
	# relay ring: eight glowing segments around the mast head, and the beacon tip above it
	for i in 8:
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		var p0 := c + Vector3(cos(a0) * 0.3, -0.12, sin(a0) * 0.3)
		var p1 := c + Vector3(cos(a1) * 0.3, -0.12, sin(a1) * 0.3)
		WorldMeshBuilderS5._quad(g, p0, p1, p1 + Vector3(0.0, 0.07, 0.0), p0 + Vector3(0.0, 0.07, 0.0), Color(0.45, 1.0, 0.95), c - Vector3(0.0, 0.1, 0.0))
	WorldMeshBuilderS5._crystal(g, c, Vector3.UP, 0.07, 0.28, Color(0.6, 1.0, 1.0))
	return WorldMeshBuilderS5._commit(st, g, true)


## A crashed starship lying along x (nose +x buried in the regolith, tail raised), white hull with orange bands, one wing torn
## into the ground, scorched skid trench, three open dorsal core bays (dark recess + empty socket glow in the bay colour).
## Footprint about 7.0 x 4.0 m, top about 2.0 m.
static func _build_starship() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1303)
	var center := Vector3(0.0, 0.6, 0.0)
	# skid trench in front of the nose (flat dark strips just above the ground) and a heap of regolith at the nose
	for i in 5:
		var x0 := 2.4 + 0.45 * float(i)
		var w := 0.55 - 0.06 * float(i)
		WorldMeshBuilderS5._quad(st, Vector3(x0, 0.015, -w), Vector3(x0 + 0.45, 0.015, -w * 0.9), Vector3(x0 + 0.45, 0.015, w * 0.9), Vector3(x0, 0.015, w),
			HULL_BURN.lightened(0.05 * float(i)), Vector3(x0, -1.0, 0.0))
	WorldMeshBuilderS5._blob(st, Vector3(2.55, 0.05, 0.0), Vector3(0.85, 0.42, 0.95), 3, 8, rng, 0.2, WorldMeshBuilderS5.SOIL.darkened(0.1), WorldMeshBuilderS5.SOIL.lightened(0.12))
	# fuselage rings tail -> nose
	var xs := [-3.0, -2.5, -1.9, -1.0, -0.1, 0.8, 1.6, 2.3]
	var rs := [0.5, 0.62, 0.74, 0.8, 0.8, 0.76, 0.62, 0.4]
	var rings: Array[PackedVector3Array] = []
	for i in xs.size():
		var x: float = xs[i]
		var cy := lerpf(1.02, 0.28, (x + 3.0) / 5.3)
		rings.append(_ring_x(x, cy, float(rs[i]) * 0.82, float(rs[i]), 8))
	for i in rings.size() - 1:
		var top := ORANGE if i == 2 or i == 5 else (HULL if i % 2 == 0 else HULL.darkened(0.06))
		_band_x(st, rings[i], rings[i + 1], top, HULL_DARK, center)
	# nose cone into the heap, tail engine block with two dark nozzles and a glow-dead thruster
	_cap(st, rings[rings.size() - 1], Vector3(2.85, 0.12, 0.0), HULL_BURN.lightened(0.1), center)
	_cap(st, rings[0], Vector3(-3.05, 1.02, 0.0), ALLOY_DARK, center)
	for sz in [-0.26, 0.26]:
		var n0 := _ring_x(-3.0, 1.0, 0.2, 0.2, 6)
		var n1 := _ring_x(-3.42, 1.0, 0.27, 0.27, 6)
		for k in n0.size():
			n0[k] += Vector3(0.0, 0.0, sz)
			n1[k] += Vector3(0.0, 0.0, sz)
		_band_x(st, n0, n1, ALLOY_DARK, HULL_BURN, Vector3(-3.2, 1.0, sz))
		_cap(st, n1, Vector3(-3.25, 1.0, sz), BAY_DARK, Vector3(-3.6, 1.0, sz))
	# tail fin (tilted)
	WorldMeshBuilderS5._quad(st, Vector3(-2.9, 1.55, 0.0), Vector3(-2.0, 1.45, 0.0), Vector3(-2.55, 2.05, 0.06), Vector3(-3.05, 2.1, 0.06), HULL.darkened(0.04), Vector3(-2.5, 1.7, 0.6))
	WorldMeshBuilderS5._quad(st, Vector3(-2.9, 1.55, 0.0), Vector3(-2.0, 1.45, 0.0), Vector3(-2.55, 2.05, 0.06), Vector3(-3.05, 2.1, 0.06), HULL.darkened(0.1), Vector3(-2.5, 1.7, -0.6))
	WorldMeshBuilderS5._box(st, Vector3(-2.85, 2.06, 0.04), Vector3(0.3, 0.06, 0.08), ORANGE)
	# torn wing on +z, its tip dug into the ground; a snapped stub on -z with the broken piece lying beside the hull
	var root_a := Vector3(-1.6, 0.62, 0.7)
	var root_b := Vector3(0.4, 0.42, 0.72)
	var tip_a := Vector3(-1.1, -0.05, 2.25)
	var tip_b := Vector3(-0.2, -0.05, 2.05)
	WorldMeshBuilderS5._quad(st, root_a, root_b, tip_b, tip_a, HULL.darkened(0.08), Vector3(-0.6, 1.2, 1.4))
	WorldMeshBuilderS5._quad(st, root_a, root_b, tip_b, tip_a, HULL_DARK, Vector3(-0.6, -0.6, 1.4))
	WorldMeshBuilderS5._quad(st, tip_a + Vector3(0.05, 0.03, -0.12), tip_b + Vector3(-0.05, 0.03, -0.1), tip_b, tip_a, ORANGE.darkened(0.1), Vector3(-0.6, 1.0, 2.0))
	WorldMeshBuilderS5._box(st, Vector3(-0.7, 0.5, -0.95), Vector3(1.4, 0.12, 0.5), HULL.darkened(0.1))
	WorldMeshBuilderS5._box(st, Vector3(-1.9, 0.08, -2.0), Vector3(1.3, 0.1, 0.75), HULL.darkened(0.15))
	WorldMeshBuilderS5._box(st, Vector3(-1.4, 0.13, -2.05), Vector3(0.35, 0.03, 0.6), ORANGE.darkened(0.15))
	# cockpit canopy (dark glass panes) near the nose
	var ck := Vector3(1.75, 0.78, 0.0)
	WorldMeshBuilderS5._quad(st, ck + Vector3(-0.35, 0.0, -0.3), ck + Vector3(0.25, -0.18, -0.24), ck + Vector3(0.25, -0.18, 0.24), ck + Vector3(-0.35, 0.0, 0.3), Color(0.08, 0.16, 0.26), ck - Vector3(0, 0.6, 0))
	# three open dorsal core bays: a dark recess with an alloy frame and a dim empty socket ring in the bay colour
	for bay in CORE_BAYS:
		var bx: float = bay.x
		var by := lerpf(1.02, 0.28, (bx + 3.0) / 5.3) + 0.8 * 0.82 * 0.98
		var bcol: Color = bay.color
		WorldMeshBuilderS5._quad(st, Vector3(bx - 0.34, by + 0.03, -0.3), Vector3(bx + 0.34, by + 0.03, -0.3), Vector3(bx + 0.34, by + 0.03, 0.3), Vector3(bx - 0.34, by + 0.03, 0.3),
			BAY_DARK, Vector3(bx, by - 1.0, 0.0))
		for sz in [-0.34, 0.34]:
			WorldMeshBuilderS5._box(st, Vector3(bx, by + 0.06, sz), Vector3(0.78, 0.07, 0.08), ALLOY)
		for sx in [-0.38, 0.38]:
			WorldMeshBuilderS5._box(st, Vector3(bx + sx, by + 0.06, 0.0), Vector3(0.08, 0.07, 0.6), ALLOY)
		WorldMeshBuilderS5._box(st, Vector3(bx - 0.38, by + 0.1, 0.0), Vector3(0.05, 0.03, 0.64), bcol.darkened(0.25))
		for i in 6:
			var a0 := TAU * float(i) / 6.0
			var a1 := TAU * float(i + 1) / 6.0
			var p0 := Vector3(bx + cos(a0) * 0.17, by + 0.05, sin(a0) * 0.17)
			var p1 := Vector3(bx + cos(a1) * 0.17, by + 0.05, sin(a1) * 0.17)
			WorldMeshBuilderS5._quad(g, p0, p1, p1 + (Vector3(bx, by + 0.05, 0.0) - p1) * 0.35, p0 + (Vector3(bx, by + 0.05, 0.0) - p0) * 0.35,
				bcol.darkened(0.35), Vector3(bx, by - 1.0, 0.0))
	# scattered hull plates and iron scrap
	for i in 6:
		var a := rng.randf_range(-PI, PI)
		var r := rng.randf_range(2.6, 3.4)
		WorldMeshBuilderS5._box(st, Vector3(cos(a) * r * 0.9, 0.04, sin(a) * r * 0.55), Vector3(rng.randf_range(0.25, 0.5), 0.05, rng.randf_range(0.15, 0.35)),
			HULL.darkened(rng.randf_range(0.05, 0.3)) if i % 2 == 0 else SpaceFloraS13.IRON_HI)
	return WorldMeshBuilderS5._commit(st, g, true)


## Hydroponic planter frame: an alloy hex tray rim, four ribs over the glass dome and a cyan status light.
static func _build_planter_frame() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1307)
	var lo := WorldMeshBuilderS5._ring(Vector3(0.0, -0.02, 0.0), 0.74, 0.74, 6, rng, 0.0, PI / 6.0)
	var hi := WorldMeshBuilderS5._ring(Vector3(0.0, 0.22, 0.0), 0.72, 0.72, 6, rng, 0.0, PI / 6.0)
	WorldMeshBuilderS5._band(st, lo, hi, ALLOY_DARK, ALLOY, false, ALLOY)
	var ri := WorldMeshBuilderS5._ring(Vector3(0.0, 0.22, 0.0), 0.64, 0.64, 6, rng, 0.0, PI / 6.0)
	for i in 6:
		var j := (i + 1) % 6
		WorldMeshBuilderS5._quad(st, hi[i], hi[j], ri[j], ri[i], ALLOY.lightened(0.12), Vector3(0.0, -1.0, 0.0))
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var prev := Vector3(cos(a) * 0.68, 0.22, sin(a) * 0.68)
		for k in 4:
			var t := float(k + 1) / 4.0 * PI * 0.5
			var nxt := Vector3(cos(a) * 0.68 * cos(t), 0.22 + 0.66 * sin(t), sin(a) * 0.68 * cos(t))
			var side := Vector3(-sin(a), 0.0, cos(a)) * 0.025
			WorldMeshBuilderS5._quad(st, prev - side, prev + side, nxt + side, nxt - side, ALLOY.lightened(0.05), Vector3(0.0, 0.3, 0.0))
			prev = nxt
	WorldMeshBuilderS5._box(g, Vector3(0.0, 0.25, 0.7), Vector3(0.14, 0.05, 0.05), Color(0.45, 1.0, 0.95))
	return WorldMeshBuilderS5._commit(st, g, true)


## Space crops (style algae / crystal / bulb) by stage 0 sprout, 1 growing, 2 mature. part 0 = body, 1 = fruit / glow head.
static func _build_crop(style: String, stage: int, part: int) -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1311 + stage * 7 + part * 31 + style.hash() % 97)
	var col: Color = STYLE_COLOR.get(style, Color(0.5, 0.9, 0.6))
	var h: float = [0.14, 0.32, 0.46][clampi(stage, 0, 2)]
	match style:
		"algae":   # cyan O2 algae: ribbon fronds, a glowing bead cluster when mature
			if part == 0:
				for i in 3 + stage:
					var a := TAU * float(i) / float(3 + stage)
					var foot := Vector3(cos(a) * 0.04, 0.0, sin(a) * 0.04)
					var tip := Vector3(cos(a) * (0.08 + 0.05 * float(stage)), h, sin(a) * (0.08 + 0.05 * float(stage)))
					var side := Vector3(-sin(a), 0.0, cos(a)) * 0.035
					WorldMeshBuilderS5._quad(st, foot - side, foot + side, tip + side * 0.4, tip - side * 0.4, col.darkened(0.45).lerp(Color(0.1, 0.4, 0.4), 0.3), Vector3(0.0, h * 0.5, 0.0))
			else:
				WorldMeshBuilderS5._blob(g, Vector3(0.0, h + 0.04, 0.0), Vector3(0.09, 0.07, 0.09), 2, 6, rng, 0.0, col.darkened(0.1), col)
		"crystal":   # amber energy crystals: a cluster of shards, the tallest glowing when mature
			if part == 0:
				for i in 2 + stage:
					var a := TAU * float(i) / float(2 + stage) + 0.3
					WorldMeshBuilderS5._crystal(st, Vector3(cos(a) * 0.05, -0.01, sin(a) * 0.05), Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized(), 0.035 + 0.01 * float(stage),
						h * rng.randf_range(0.6, 0.9), col.darkened(0.35))
			else:
				WorldMeshBuilderS5._crystal(g, Vector3(0.0, -0.01, 0.0), Vector3.UP, 0.06, h + 0.12, col)
		_:   # violet bio-polymer bulbs: a stalk and a swollen bulb
			if part == 0:
				WorldMeshBuilderS5._trunk(st, Vector3(0.0, -0.01, 0.0), h, 0.035, 0.025, 2, 5, Vector3(0.02, 0.0, -0.02), rng, Color(0.22, 0.16, 0.30), Color(0.34, 0.26, 0.44), Color(0.34, 0.26, 0.44))
				if stage >= 1:
					WorldMeshBuilderS5._blob(st, Vector3(0.06, h * 0.55, 0.0), Vector3(0.08, 0.03, 0.05), 2, 5, rng, 0.0, Color(0.30, 0.2, 0.42), Color(0.42, 0.3, 0.55))
			else:
				WorldMeshBuilderS5._blob(g, Vector3(0.02, h + 0.06, -0.02), Vector3(0.1, 0.12, 0.1), 3, 7, rng, 0.05, col.darkened(0.15), col.lightened(0.1))
	if part == 0:
		return WorldMeshBuilderS5._commit(st, g, false)
	return _commit_glow_only(g)


static func _commit_glow_only(g: SurfaceTool) -> ArrayMesh:
	var m := ArrayMesh.new()
	g.commit(m)
	m.surface_set_material(0, WorldMeshBuilderS5.glow_material())
	return m


## A warm round porthole (glow disc in an orange-rimmed alloy collar), facing +z.
static func _build_porthole() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rim := PackedVector3Array()
	var inner := PackedVector3Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		rim.append(Vector3(cos(a) * 0.2, sin(a) * 0.2, 0.0))
		inner.append(Vector3(cos(a) * 0.13, sin(a) * 0.13, 0.02))
	for i in 8:
		var j := (i + 1) % 8
		WorldMeshBuilderS5._quad(st, rim[i], rim[j], inner[j], inner[i], ORANGE if i % 2 == 0 else ALLOY, Vector3(0.0, 0.0, -1.0))
		WorldMeshBuilderS5._tri(g, inner[i], inner[j], Vector3(0.0, 0.0, 0.025), Color(1.0, 0.8, 0.45), Vector3(0.0, 0.0, -1.0))
	return WorldMeshBuilderS5._commit(st, g, true)


## A tilted solar panel on a short post (panel faces +z / up), 1.0 x 0.6 m.
static func _build_solar() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	WorldMeshBuilderS5._box(st, Vector3(0.0, 0.12, 0.0), Vector3(0.06, 0.24, 0.06), ALLOY_DARK)
	var c := Vector3(0.0, 0.28, 0.0)
	var tilt := 0.5
	var u := Vector3(0.5, 0.0, 0.0)
	var v := Vector3(0.0, sin(tilt), cos(tilt)) * 0.3
	WorldMeshBuilderS5._quad(st, c - u - v, c + u - v, c + u + v, c - u + v, SOLAR, c + Vector3(0.0, 1.0, -0.4))
	WorldMeshBuilderS5._quad(st, c - u - v, c + u - v, c + u + v, c - u + v, ALLOY_DARK, c - Vector3(0.0, 1.0, -0.4))
	var n := Vector3(0.0, cos(tilt), -sin(tilt)) * 0.006
	for k in 3:
		var x := -0.25 + 0.25 * float(k)
		WorldMeshBuilderS5._quad(st, c + n + Vector3(x - 0.008, 0.0, 0.0) - v, c + n + Vector3(x + 0.008, 0.0, 0.0) - v, c + n + Vector3(x + 0.008, 0.0, 0.0) + v,
			c + n + Vector3(x - 0.008, 0.0, 0.0) + v, SOLAR_LINE, c + Vector3(0.0, 1.0, -0.4))
	return WorldMeshBuilderS5._commit(st, g, false)


## Airlock frame for the habitat door gap (local +z faces outwards): two orange-striped jambs, a header with a cyan status strip.
static func _build_airlock() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	for sx in [-0.62, 0.62]:
		WorldMeshBuilderS5._box(st, Vector3(sx, 0.95, 0.0), Vector3(0.16, 1.9, 0.3), ALLOY)
		WorldMeshBuilderS5._box(st, Vector3(sx, 0.6, 0.16), Vector3(0.12, 0.35, 0.02), ORANGE)
		WorldMeshBuilderS5._box(st, Vector3(sx, 1.3, 0.16), Vector3(0.12, 0.35, 0.02), ORANGE)
	WorldMeshBuilderS5._box(st, Vector3(0.0, 1.92, 0.0), Vector3(1.4, 0.2, 0.34), ALLOY_DARK)
	WorldMeshBuilderS5._box(g, Vector3(0.0, 1.92, 0.18), Vector3(0.7, 0.05, 0.02), Color(0.45, 1.0, 0.95))
	return WorldMeshBuilderS5._commit(st, g, true)


## The habitat's orange trim ring just under the dome (the S11 wall ring, R 1.5 m) with a row of small cyan status lights.
static func _build_stripe() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var r := HomeControllerS11.R_OUT + 0.02
	var y0 := HomeControllerS11.WALL_H - 0.3
	for i in 24:
		var a0 := TAU * float(i) / 24.0
		var a1 := TAU * float(i + 1) / 24.0
		var p0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, y0, sin(a1) * r)
		WorldMeshBuilderS5._quad(st, p0, p1, p1 + Vector3(0.0, 0.14, 0.0), p0 + Vector3(0.0, 0.14, 0.0), ORANGE if i % 6 != 0 else ALLOY_DARK, Vector3(0.0, y0, 0.0))
		if i % 3 == 0:
			var pm := (p0 + p1) * 0.5 * 1.004 + Vector3(0.0, 0.07, 0.0)
			WorldMeshBuilderS5._box(g, pm, Vector3(0.05, 0.04, 0.05), Color(0.45, 1.0, 0.95))
	return WorldMeshBuilderS5._commit(st, g, true)


## Power / data cables snaking from the habitat to the relay (flat strips just above the ground), along local +x, 3.2 m.
static func _build_cables() -> ArrayMesh:
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	for lane in 2:
		var off := -0.08 + 0.16 * float(lane)
		var prev := Vector3(0.0, 0.03, off)
		for k in 8:
			var x := 0.4 * float(k + 1)
			var nxt := Vector3(x, 0.03, off + sin(float(k) * 1.3 + float(lane)) * 0.12)
			var side := Vector3(0.0, 0.0, 0.035)
			WorldMeshBuilderS5._quad(st, prev - side, nxt - side, nxt + side, prev + side, ORANGE.darkened(0.3) if lane == 0 else Color(0.14, 0.16, 0.22), Vector3(x, -1.0, 0.0))
			prev = nxt
	return WorldMeshBuilderS5._commit(st, g, false)
