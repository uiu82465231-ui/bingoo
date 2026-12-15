class_name FeatureBuilder4T
extends RefCounted
## Phase 4T: builds a FrontierFeatures spec into scene nodes under a chunk root (owned by the
## chunk, freed with it). Walkable tops and ramps join the "frontier_floor" group (saved
## checkpoints and the floor guard accept them); walls are plain world colliders (layer 1).
## Discovery points and shortcuts are Interactables handled by ExplorationController4T.

const LOOK := {
	"stone": Color(0.30, 0.33, 0.38), "root": Color(0.26, 0.19, 0.16), "bridge": Color(0.38, 0.27, 0.18),
	"crystal_rock": Color(0.22, 0.24, 0.36), "basalt": Color(0.13, 0.15, 0.22), "cliff": Color(0.16, 0.22, 0.24),
	"ruin": Color(0.30, 0.27, 0.40), "moss": Color(0.11, 0.30, 0.22), "glow": Color(0.10, 0.34, 0.33),
	"stream": Color(0.12, 0.42, 0.48),
}
const SPRITES := {
	"flora_fibers": ["plant_fibers.png", "plant_fibers_glow.png", 0.014, 0.48],
	"flora_cups": ["plant_cups.png", "plant_cups_glow.png", 0.013, 0.45],
	"flora_fins": ["plant_fins.png", "plant_fins_glow.png", 0.014, 0.50],
	"root_arch": ["tree_crescent_b.png", "tree_crescent_b_glow.png", 0.022, 1.45],
	"crystal_spire": ["crystal_spire_giant.png", "crystal_spire_giant_glow.png", 0.018, 1.10],
	"spore_crystal": ["spore_crystal.png", "spore_crystal_glow.png", 0.014, 0.58],
	"pond_lily": ["pond_lily_glow.png", "pond_lily_glow_glow.png", 0.012, 0.09],
	"reed": ["wetland_reed_glow.png", "wetland_reed_glow_glow.png", 0.016, 0.68],
	"tree": ["tree_crescent_a.png", "tree_crescent_a_glow.png", 0.020, 1.30],
}
const DISCOVERY_COLOR := Color(0.45, 1.0, 0.86)


static func _mat(c: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m


static func _solid(parent: Node3D, nm: String, center: Vector3, size: Vector3, look: String, walk_top: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.add_to_group("world")
	if walk_top:
		body.add_to_group("frontier_floor")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(LOOK.get(look, Color(0.3, 0.3, 0.3)))
	body.add_child(mi)
	# Dark navy rim along the top edge (pixel-art outline read from the 45 deg camera).
	if size.y > 0.3:
		var rim := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(size.x + 0.04, 0.06, size.z + 0.04)
		rim.mesh = rm
		rim.position = Vector3(0.0, size.y * 0.5, 0.0)
		rim.material_override = _mat(Color(0.05, 0.07, 0.14))
		body.add_child(rim)
	parent.add_child(body)
	body.position = center
	return body


## A ramp collider from `a` (bottom, ground level) to `b` (top edge at deck height).
static func _ramp(parent: Node3D, nm: String, a: Vector3, b: Vector3, width: float, look: String) -> StaticBody3D:
	var run := Vector2(b.x - a.x, b.z - a.z)
	var rise := b.y - a.y
	var length := sqrt(run.length_squared() + rise * rise)
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.add_to_group("world")
	body.add_to_group("frontier_floor")
	var thick := 0.2
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(length, thick, width)
	cs.shape = bx
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, thick, width)
	mi.mesh = bm
	mi.material_override = _mat(LOOK.get(look, Color(0.3, 0.3, 0.3)).lightened(0.08))
	body.add_child(mi)
	parent.add_child(body)
	# Box centre sits half a thickness below the slope line so its top surface is the ramp.
	var mid := (a + b) * 0.5
	var yaw := atan2(-run.y, run.x)
	var pitch := atan2(rise, run.length())
	body.rotation = Vector3(0.0, yaw, pitch)
	var normal := body.transform.basis.y
	body.position = mid - normal * (thick * 0.5)
	return body


static func _sprite(ctl, parent: Node3D, kind: String, pos: Vector3) -> void:
	var row: Array = SPRITES.get(kind, SPRITES.tree)
	if kind in ["tree", "root_arch", "crystal_spire", "spore_crystal"]:
		var body := StaticBody3D.new()
		body.name = "PropSolid"
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("world")
		body.position = pos + Vector3(0.0, 0.8, 0.0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.38
		cyl.height = 1.6
		cs.shape = cyl
		body.add_child(cs)
		parent.add_child(body)
	var tex: Texture2D = ctl._tex(String(row[0]))
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = float(row[2])
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	if kind == "pond_lily":
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.position = pos + Vector3(0.0, float(row[3]), 0.0)
	else:
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		if tex != null:
			spr.offset = Vector2(0.0, float(tex.get_height()) * 0.46)
		spr.position = pos + Vector3(0.0, -0.04, 0.0)
		spr.set_meta("ground_y", pos.y)
	parent.add_child(spr)
	if String(row[1]) != "":
		var gl := Sprite3D.new()
		gl.texture = ctl._tex(String(row[1]))
		gl.billboard = spr.billboard
		gl.pixel_size = float(row[2])
		gl.offset = spr.offset
		gl.shaded = false
		gl.position = spr.position + Vector3(0.0, 0.0, 0.02)
		if kind != "pond_lily":
			gl.set_meta("ground_y", pos.y)
		parent.add_child(gl)
	# Contact shadow under every standing sprite.
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.5)
	sh.mesh = pm
	var sm := _mat(Color(0.02, 0.03, 0.08, 0.55))
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.material_override = sm
	sh.position = pos + Vector3(0.0, 0.015, 0.0)
	parent.add_child(sh)


static func _plane(parent: Node3D, nm: String, r: Rect2, y: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var pm := PlaneMesh.new()
	pm.size = r.size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(r.get_center().x, y, r.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Builds the feature; returns {root, discoveries: {id: Node3D}, shortcuts: {id: StaticBody3D}}.
static func build(ctl, parent: Node3D, f: Dictionary, exp4t: ExplorationState4T) -> Dictionary:
	var root := Node3D.new()
	root.name = "Feature_" + String(f.id)
	parent.add_child(root)
	for e in f.get("elements", []):
		match String(e.t):
			"box":
				_solid(root, String(e.name), e.pos, e.size, String(e.look), bool(e.walk_top))
			"ramp":
				_ramp(root, String(e.name), e.from, e.to, float(e.width), String(e.look))
			"ground":
				var gm := _mat(LOOK.get(String(e.look), LOOK.moss), 0.15 if String(e.look) == "glow" else 0.0)
				gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				gm.albedo_color.a = 0.75
				_plane(root, "Ground", e.rect, 0.008, gm)
			"water":
				var wm: Material = ctl._pond_mat if ctl._pond_mat != null else _mat(LOOK.stream, 0.3)
				_plane(root, "Stream", e.rect, 0.02, wm)
			"falls":
				var p: Vector3 = e.pos
				var h := float(e.h)
				var fall := MeshInstance3D.new()
				fall.name = "Waterfall"
				var qm := QuadMesh.new()
				qm.size = Vector2(1.0, h)
				fall.mesh = qm
				var fm := _mat(Color(0.55, 0.92, 1.0, 0.65), 0.8)
				fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				fm.cull_mode = BaseMaterial3D.CULL_DISABLED
				fall.material_override = fm
				fall.position = Vector3(p.x, h * 0.5, p.z)
				fall.rotation.y = PI * 0.5
				root.add_child(fall)
				var pool := _mat(LOOK.stream, 0.35)
				_plane(root, "FallPool", Rect2(p.x - 0.7, p.z - 0.9, 1.4, 1.8), 0.02, pool)
			"sprite":
				_sprite(ctl, root, String(e.kind), e.pos)
			"light":
				var l := OmniLight3D.new()
				l.position = e.pos
				l.light_color = e.color
				l.omni_range = 5.0
				l.light_energy = 0.8
				root.add_child(l)
	var shortcuts := {}
	for sc in f.get("shortcuts", []):
		var sid := String(sc.id)
		if exp4t != null and exp4t.is_open(sid):
			continue
		var look := "root" if String(sc.type) == "cut_root" else ("ruin" if String(sc.type) == "ancient_door" else "basalt")
		var body := _solid(root, "Shortcut_" + sid, sc.pos, sc.size, look, false)
		var it := Interactable.new()
		it.name = "Use"
		it.kind = "shortcut_4t"
		it.target_id = sid
		it.range_m = 2.0
		it.max_height_diff = 1.6
		it.set_meta("need", String(sc.need))
		it.set_meta("type", String(sc.type))
		body.add_child(it)
		it.position = Vector3(0.0, -float((sc.size as Vector3).y) * 0.5, 0.0)
		shortcuts[sid] = body
	var discs := {}
	for d in f.get("discoveries", []):
		discs[String(d.id)] = discovery_marker(root, d, exp4t)
	return {"root": root, "discoveries": discs, "shortcuts": shortcuts}


## A mint discovery marker (glowing obelisk shard + Interactable); dim once claimed.
static func discovery_marker(parent: Node3D, d: Dictionary, exp4t: ExplorationState4T) -> Node3D:
	var n := Node3D.new()
	n.name = "Discovery_" + String(d.id)
	parent.add_child(n)
	n.position = d.position
	var claimed := exp4t != null and exp4t.is_claimed(String(d.id))
	var mi := MeshInstance3D.new()
	mi.name = "Shard"
	var pm := PrismMesh.new()
	pm.size = Vector3(0.32, 0.7, 0.32)
	mi.mesh = pm
	mi.position = Vector3(0.0, 0.35, 0.0)
	mi.material_override = _mat(Color(0.25, 0.30, 0.36) if claimed else DISCOVERY_COLOR, 0.0 if claimed else 1.4)
	n.add_child(mi)
	var sh := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(0.7, 0.7)
	sh.mesh = spm
	var smat := _mat(Color(0.02, 0.03, 0.08, 0.5))
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.material_override = smat
	sh.position = Vector3(0.0, 0.012, 0.0)
	n.add_child(sh)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = "discovery_4t"
	it.target_id = String(d.id)
	it.range_m = 1.9
	it.max_height_diff = 1.4
	n.add_child(it)
	n.set_meta("claimed", claimed)
	return n
