class_name GuardianTelegraph4W
extends RefCounted
## Phase 4W-01B: draws a GuardianAttacks4W shape on the ground. The drawing is made from the same dictionary the hit test
## uses, so the marked area is the damaging area. Placeholder primitives (unshaded, no textures, no screen effects): they
## stay readable at the Low graphics preset and are separate from gameplay (a future 3D/VFX pass can replace this file).
##
## Readability without colour: the shape itself (lane / cone / disk / ring / zone), a timing fill that grows until the hit,
## a border that turns solid and bright when the attack commits (tracking ends), and hazards drawn with spokes.

const Y_OFFSET := 0.07


static func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.render_priority = 2
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, yaw: float, mat: Material, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = yaw
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


static func _flat_torus(parent: Node3D, r0: float, r1: float, mat: Material, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.01, r0)
	tm.outer_radius = maxf(r0 + 0.02, r1)
	tm.rings = 48
	tm.ring_segments = 4
	mi.mesh = tm
	mi.scale = Vector3(1.0, 0.03 / maxf(0.02, r1 - r0), 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = nm
	parent.add_child(mi)
	return mi


static func _fan_mesh(r: float, half: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var steps := 20
	for i in steps:
		var a0 := -half + 2.0 * half * float(i) / float(steps)
		var a1 := -half + 2.0 * half * float(i + 1) / float(steps)
		verts.append(Vector3.ZERO)
		verts.append(Vector3(sin(a0) * r, 0.0, cos(a0) * r))
		verts.append(Vector3(sin(a1) * r, 0.0, cos(a1) * r))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## Build the drawing for `shape` at ground height `y`. `hazard` = a placed zone (spokes, solid look once armed).
## Returns the root (top-level, so it does not follow the Guardian). Children: "Fill" (timing) and "Border".
static func build(parent: Node, shape: Dictionary, y: float, col: Color, hazard := false, cue_id := "") -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var root := Node3D.new()
	root.name = "Telegraph4W_" + String(shape.get("type", "?"))
	root.top_level = true
	parent.add_child(root)
	var fill_mat := _mat(Color(col.r, col.g, col.b, 0.26 if not hazard else 0.18))
	var edge := col.lerp(Color("ffcb54"), 0.70) if SpriteManifest.study_id() == "B" else col
	var border_mat := _mat(Color(edge.r, edge.g, edge.b, 0.96))
	if SpriteManifest.study_id() == "B":
		# A faint second edge recovers outlines behind sprites or a raised arena prop.
		# The opaque outline and timing fill are still depth-tested.
		var trace := _mat(Color(edge, .32))
		trace.no_depth_test = true
		trace.render_priority = 3
		trace.cull_mode = BaseMaterial3D.CULL_BACK
		border_mat.next_pass = trace
	root.set_meta("fill_mat", fill_mat)
	root.set_meta("border_mat", border_mat)
	root.set_meta("col", col)
	root.set_meta("edge", edge)
	root.set_meta("shape", shape)
	var border := Node3D.new()
	border.name = "Border"
	root.add_child(border)
	var fill: MeshInstance3D
	match String(shape.get("type", "")):
		"circle":
			var c: Vector2 = shape.c
			var r := float(shape.r)
			root.global_position = Vector3(c.x, y + Y_OFFSET, c.y)
			fill = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = r
			cm.bottom_radius = r
			cm.height = 0.02
			cm.radial_segments = 40
			fill.mesh = cm
			fill.material_override = fill_mat
			_flat_torus(border, r - 0.13, r, border_mat, "Edge")
			if hazard:
				for k in 6:
					var a := TAU * float(k) / 6.0
					_box(border, Vector3(0.08, 0.03, r * 0.9), Vector3(sin(a), 0.0, cos(a)) * r * 0.45, a, border_mat)
		"ring":
			var c2: Vector2 = shape.c
			root.global_position = Vector3(c2.x, y + Y_OFFSET, c2.y)
			fill = _flat_torus(root, float(shape.r0), float(shape.r1), fill_mat, "Fill")
			root.remove_child(fill)
			_flat_torus(border, float(shape.r0), float(shape.r0) + 0.13, border_mat, "Inner")
			_flat_torus(border, float(shape.r1) - 0.13, float(shape.r1), border_mat, "Outer")
		"fan":
			var c3: Vector2 = shape.c
			var d3: Vector2 = shape.dir
			var r3 := float(shape.r)
			var h3 := float(shape.half)
			root.global_position = Vector3(c3.x, y + Y_OFFSET, c3.y)
			root.rotation.y = atan2(d3.x, d3.y)
			fill = MeshInstance3D.new()
			fill.mesh = _fan_mesh(r3, h3)
			fill.material_override = fill_mat
			for side in [-h3, h3]:
				_box(border, Vector3(0.12, 0.03, r3), Vector3(sin(side), 0.0, cos(side)) * r3 * 0.5, side, border_mat)
			for i in 8:
				var a0 := -h3 + 2.0 * h3 * (float(i) + 0.5) / 8.0
				var chord := 2.0 * r3 * sin(h3 / 8.0)
				_box(border, Vector3(chord, 0.03, 0.12), Vector3(sin(a0), 0.0, cos(a0)) * r3, a0, border_mat)
		"rect":
			var o: Vector2 = shape.o
			var d4: Vector2 = shape.dir
			var ln := float(shape.len)
			var hw := float(shape.hw)
			root.global_position = Vector3(o.x, y + Y_OFFSET, o.y)
			root.rotation.y = atan2(d4.x, d4.y)
			var mid := (ln - 0.6) * 0.5
			fill = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(hw * 2.0, 0.02, ln + 0.6)
			fill.mesh = bm
			fill.position = Vector3(0.0, 0.0, mid)
			fill.material_override = fill_mat
			_box(border, Vector3(0.12, 0.03, ln + 0.6), Vector3(-hw, 0.0, mid), 0.0, border_mat)
			_box(border, Vector3(0.12, 0.03, ln + 0.6), Vector3(hw, 0.0, mid), 0.0, border_mat)
			_box(border, Vector3(hw * 2.0, 0.03, 0.12), Vector3(0.0, 0.0, ln), 0.0, border_mat)
			# chevrons along the lane show the direction (shape cue, not colour)
			var n := int(clampf(ln / 2.2, 1.0, 6.0)) if cue_id.is_empty() else 0
			for i in n:
				var z := ln * (float(i) + 0.6) / float(n + 0.4)
				for side in [-1.0, 1.0]:
					_box(border, Vector3(0.1, 0.03, minf(hw, 0.9)), Vector3(side * minf(hw, 0.9) * 0.35, 0.0, z), side * 0.75, border_mat)
		_:
			root.queue_free()
			return null
	fill.name = "Fill"
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fill)
	root.set_meta("fill", fill)
	if not cue_id.is_empty():
		CanopyGuardianCue.attach(root, shape, cue_id, col)
	set_progress(root, 0.0)
	return root


## 0..1 from telegraph start to the moment it hurts: the fill grows from the Guardian (or the zone centre) to the border.
static func set_progress(root: Node3D, f: float) -> void:
	if root == null or not is_instance_valid(root):
		return
	var fill: MeshInstance3D = root.get_meta("fill", null)
	if fill == null:
		return
	var shape: Dictionary = root.get_meta("shape", {})
	var k := clampf(f, 0.05, 1.0)
	if root.has_meta("cue_material"):
		var cue: StandardMaterial3D = root.get_meta("cue_material")
		cue.albedo_color.a = lerpf(.42, .96, k)
	match String(shape.get("type", "")):
		"rect":
			var ln := float(shape.len) + 0.6
			fill.scale = Vector3(1.0, 1.0, k)
			fill.position = Vector3(0.0, 0.0, -0.6 + ln * k * 0.5)
		"ring":
			var fm: StandardMaterial3D = root.get_meta("fill_mat")
			var c: Color = root.get_meta("col")
			fm.albedo_color = Color(c.r, c.g, c.b, 0.08 + 0.3 * k)
		_:
			fill.scale = Vector3(k, 1.0, k)


## Tracking has ended: the border turns solid and bright (the attack direction will not change any more).
static func set_committed(root: Node3D) -> void:
	if root == null or not is_instance_valid(root):
		return
	var bm: StandardMaterial3D = root.get_meta("border_mat")
	var c: Color = root.get_meta("edge")
	bm.albedo_color = Color(lerpf(c.r, 1.0, 0.55), lerpf(c.g, 1.0, 0.55), lerpf(c.b, 1.0, 0.55), 0.98)
	root.set_meta("committed", true)


## The area is damaging now (execute window / armed hazard).
static func set_active(root: Node3D) -> void:
	if root == null or not is_instance_valid(root):
		return
	set_progress(root, 1.0)
	set_committed(root)
	var fm: StandardMaterial3D = root.get_meta("fill_mat")
	var c: Color = root.get_meta("col")
	fm.albedo_color = Color(c.r, c.g, c.b, 0.42)
	root.set_meta("active", true)


## Move / re-aim a tracking telegraph (rect / fan) to a new origin and direction.
static func update_pose(root: Node3D, shape: Dictionary, y: float) -> void:
	if root == null or not is_instance_valid(root):
		return
	root.set_meta("shape", shape)
	if shape.has("o"):
		var o: Vector2 = shape.o
		root.global_position = Vector3(o.x, y + Y_OFFSET, o.y)
	elif shape.has("c"):
		var c: Vector2 = shape.c
		root.global_position = Vector3(c.x, y + Y_OFFSET, c.y)
	if shape.has("dir"):
		var d: Vector2 = shape.dir
		root.rotation.y = atan2(d.x, d.y)
