class_name CanopyGuardianCue
extends RefCounted
## Supplemental glyphs inside the actual warning mesh. One unlit draw per zone.
## Local +Z follows a tracking lane. Nothing here samples a clock or owns hit state.

static func poses(id: String) -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	var sheet := SpriteManifest.study_texture("skill_" + id)
	if sheet and sheet.get_size() in [Vector2(1120, 224), Vector2(1120, 1792)]:
		for i in 5:
			var tile := AtlasTexture.new()
			tile.atlas = sheet
			tile.region = Rect2(224 * i, 0, 224, 224)
			frames.append(tile)
	return frames


static func _stroke(v: PackedVector3Array, a: Vector2, b: Vector2, width := 0.075) -> void:
	var n := (b-a).normalized().orthogonal() * (width * 0.5)
	for p: Vector2 in [a-n, a+n, b+n, a-n, b+n, b-n]:
		v.append(Vector3(p.x, 0.045, p.y))


static func _lane(v: PackedVector3Array, s: Dictionary, id: String) -> void:
	var length := float(s.len)
	var w := float(s.hw)
	if length < 0.45:
		return
	if id == "resonance_beam":
		# Twin filament with a prism at the end.
		for side: int in [-1, 1]:
			var x := w * .38 * side
			_stroke(v, Vector2(x, 0), Vector2(x, length * .87))
			_stroke(v, Vector2(x, length * .87), Vector2(0, length * .97))
		return
	var n := maxi(1, int(length / 1.8))
	var step := length / n
	for i in n:
		var z := step * (i + .5)
		for side: int in [-1, 1]:
			var dx := w * .69 * side
			var dz := minf(.35, step * .32)
			if id == "claw_rush":
				_stroke(v, Vector2(dx, z-dz), Vector2(0, z+dz), .105)
				_stroke(v, Vector2(dx, z), Vector2(dx*.55, z+dz))
			elif id == "current_surge":
				# Pull is opposite to the outward direction of the lane.
				_stroke(v, Vector2(dx, z+dz), Vector2(0, z-dz), .12)
				_stroke(v, Vector2(dx, z+dz), Vector2(dx, z))
			else:
				# Tidal crest, two shoulders and a sharp leading tooth.
				_stroke(v, Vector2(dx, z), Vector2(dx*.42, z-dz))
				_stroke(v, Vector2(dx*.42, z-dz), Vector2(0, z+dz), .12)


static func _radial(v: PackedVector3Array, s: Dictionary, id: String) -> void:
	var r := float(s.get("r", s.get("r1", 0.0)))
	if id == "sweeping_claw":
		for j in 3:
			var radius := r * (.57 + j * .14)
			for i in 12:
				var a := (float(s.half) - .03) * (i-6) / 6.0
				var b := a + (float(s.half) - .03) / 6.0
				_stroke(v, Vector2(sin(a), cos(a))*radius, Vector2(sin(b), cos(b))*radius)
		return
	var n := 6 if id in ["spore_bloom", "crystal_eruption"] else 12
	for i in n:
		var u := Vector2.from_angle(TAU * i / n)
		var t := u.orthogonal()
		match id:
			"spore_bloom":
				# Open petals between the existing hazard spokes.
				for side: int in [-1, 1]:
					_stroke(v, u*r*.48, (u*.7 + t*.23*side)*r)
			"crystal_eruption":
				var petal := u.rotated(PI/n)
				for side: int in [-1, 1]:
					_stroke(v, petal*r*.91, (petal*.44 + petal.orthogonal()*.12*side)*r)
			"pressure_pulse":
				for j in 2:
					var c := u*r*(.66+.2*j)
					_stroke(v, c-t*.35, c+t*.35, .105)
			"crystal_quake":
				var start := lerpf(float(s.get("r0", 0.0)), r, .52)
				var kink := u * lerpf(start,r,.45) + t*.22
				_stroke(v, u*start, kink, .10)
				_stroke(v, kink, u*(r-.20), .10)


static func attach(root: Node3D, s: Dictionary, id: String, tint: Color) -> void:
	var vertices := PackedVector3Array()
	if s.type == "rect":
		_lane(vertices, s, id)
	else:
		_radial(vertices, s, id)
	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var marker := MeshInstance3D.new()
	marker.name = "SkillCue"
	marker.mesh = mesh
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 4
	mat.albedo_color = Color(tint.lerp(Color.WHITE, .66), .5)
	marker.material_override = mat
	root.set_meta("cue_material", mat)
	root.add_child(marker)
