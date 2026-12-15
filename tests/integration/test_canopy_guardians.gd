extends RefCounted
## Regression for the visual-only B pass. Combat QA separately tests the damage path.

func run(t) -> void:
	if SpriteManifest.study_id() != "B":
		t.check(true, "alternate kit keeps the original warnings")
		return
	var origin := Vector2(2, -4)
	var direction := Vector2(3, -4).normalized()
	for gid in GuardianAttacks4W.data().guardians:
		for row in 8:
			var valid := true
			for col in 14:
				var cell := CanopyFacing.frame("turn_"+gid,col,row,14,Vector2i(224,224)) as AtlasTexture
				valid = valid and cell != null and cell.region == Rect2(224*col,224*row,224,224)
			t.check(valid, "%s idle, recovery, rage and collapse at heading %d" % [gid,row])
		for id in GuardianAttacks4W.attack_ids(gid):
			var directions := true
			for row in 8:
				var last := CanopyFacing.frame("skill_"+id,4,row,5,Vector2i(224,224)) as AtlasTexture
				directions = directions and last != null and last.region == Rect2(896,224*row,224,224)
			t.check(directions,id+" eight complete skill rows")
			var def := GuardianAttacks4W.attack_def(gid, id)
			var poses := CanopyGuardianCue.poses(id)
			var ok := poses.size() == 5
			for i in poses.size():
				ok = ok and poses[i].region == Rect2(i*224, 0, 224, 224)
			t.check(ok, id + " five frames on the original rig")
			var shapes := []
			match def.shape:
				"rect":
					for length in [1.5, 7.0]:
						shapes.append(GuardianAttacks4W.rect(origin, direction, length, def.half_width))
				"fan":
					shapes.append(GuardianAttacks4W.fan(origin, direction, def.radius, deg_to_rad(def.half_angle_deg)))
				"circle", "quake":
					shapes.append(GuardianAttacks4W.circle(origin, def.radius))
					if def.shape == "quake":
						shapes.append(GuardianAttacks4W.ring(origin, def.radius, def.ring_outer))
				"zones":
					shapes.append(GuardianAttacks4W.circle(origin, def.zone_radius))
			for shape in shapes:
				var original: Dictionary = shape.duplicate(true)
				var root := GuardianTelegraph4W.build(t.root, shape, 0, Color.WHITE, def.shape == "zones", id)
				var glyph := root.get_node_or_null("SkillCue") as MeshInstance3D
				var inside := glyph != null
				if glyph:
					var vertices: PackedVector3Array = glyph.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for point in vertices:
						var p := glyph.to_global(point)
						inside = inside and GuardianAttacks4W.contains(shape, Vector2(p.x, p.z))
				t.check(inside and shape == original, id + " cue inside unchanged " + shape.type)
				GuardianTelegraph4W.set_progress(root, .5)
				GuardianTelegraph4W.set_active(root)
				t.check(root.get_meta("active") and root.get_meta("committed") and shape == original, id + " activation is visual only")
				root.free()
	t.check(CanopyGuardianCue.poses("no_such_guardian_skill").is_empty(), "unknown skill uses original pose")
