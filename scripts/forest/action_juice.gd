extends Node3D
class_name ActionJuice

## Lightweight one-shot 3D particle bursts for footstep dust, dash jetpack puffs, and mining/combat sparks.
## Purely visual (Compatibility / WebGL 2 safe, no collisions).

static var _dot_tex: ImageTexture = null


static func _get_dot_texture() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var spark := SpriteManifest.study_id() == "B"
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var a := clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			if spark:
				a = clampf(1.0 - absf(dx * dy) * 13.0 - maxf(absf(dx), absf(dy)), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex


## Phase 4U graphics preset particle multiplier (SettingsState.apply_graphics).
static var particle_scale := 1.0


static func spawn_burst(parent: Node, world_pos: Vector3, color: Color, amount: int = 8, speed_max: float = 2.2, scale_max: float = 0.14, lifetime: float = 0.35, strip := 0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if strip > 0 or amount >= 8:
		play_strip(parent, world_pos, maxi(strip, 1), lifetime)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = maxi(1, int(round(float(amount) * particle_scale)))
	p.lifetime = lifetime
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 80.0
	p.gravity = Vector3(0.0, -3.5, 0.0)
	p.initial_velocity_min = speed_max * 0.35
	p.initial_velocity_max = speed_max
	p.scale_amount_min = scale_max * 0.45
	p.scale_amount_max = scale_max

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = color
	mat.albedo_texture = _get_dot_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	p.mesh = quad

	parent.add_child(p)
	p.global_position = world_pos
	p.emitting = true
	var timer := Timer.new()
	timer.wait_time = lifetime + 0.15
	timer.one_shot = true
	timer.autostart = true
	p.add_child(timer)
	timer.timeout.connect(p.queue_free)


## Phase 4R R1: crisp floating 3D feedback text (+1 Cyan Ore, -42 CRIT!, Weak Point!).
## Bounded auto-freeing Label3D (GL Compatibility & WebGL2 safe).
static func spawn_floating_text(parent: Node, world_pos: Vector3, text: String, color := Color(1.0, 0.94, 0.55), font_px := 28, lifetime := 0.85) -> void:
	if parent == null or not parent.is_inside_tree() or text == "":
		return
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = font_px
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.03, 0.04, 0.09, 0.95)
	lbl.modulate = color
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.render_priority = 12
	lbl.pixel_size = 0.011
	parent.add_child(lbl)
	lbl.global_position = world_pos
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", world_pos.y + 0.95, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, lifetime).set_delay(lifetime * 0.45)
	tw.chain().tween_callback(lbl.queue_free)


## Phase 4R R4: crisp crimson/magenta/cyan ground telegraph ring for Guardian attacks.
static func spawn_telegraph_ring(parent: Node, world_pos: Vector3, radius: float, color := Color(1.0, 0.22, 0.52, 0.72), duration := 0.65) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.15, radius - 0.16)
	tm.outer_radius = radius
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = Vector3(world_pos.x, world_pos.y + 0.06, world_pos.z)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)


## Phase 4U Guardian telegraph: shape + motion + colour (readable without colour). The inner fill grows from
## the centre and reaches the border exactly when the attack lands (timing indicator); the dashed border
## turns. Shapes: Vespara = ring with three claw chevrons, Kryolith = hexagon, Neravoss = double wave ring.
## Every piece frees itself after `duration` (+0.1 s); returns the root for tests.
static func spawn_guardian_telegraph(parent: Node, world_pos: Vector3, radius: float, guardian_id: String, color: Color, duration := 0.9) -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var root := Node3D.new()
	root.name = "GuardianTelegraph_" + guardian_id
	parent.add_child(root)
	root.global_position = Vector3(world_pos.x, world_pos.y + 0.06, world_pos.z)
	root.set_meta("guardian", guardian_id)
	root.set_meta("duration", duration)
	var border_mat := StandardMaterial3D.new()
	border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	border_mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.albedo_color = Color(color.r, color.g, color.b, 0.28)
	var sides := 6 if guardian_id == "kryolith" else 32
	# Dashed border (segments) that turns.
	var border := Node3D.new()
	border.name = "Border"
	root.add_child(border)
	var dashes := 6 if guardian_id == "kryolith" else 12
	for i in dashes:
		var a0 := TAU * float(i) / float(dashes)
		var a1 := a0 + TAU / float(dashes) * (0.98 if guardian_id == "kryolith" else 0.62)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var chord := 2.0 * radius * sin((a1 - a0) * 0.5)
		bm.size = Vector3(chord, 0.03, 0.16)
		seg.mesh = bm
		var am := (a0 + a1) * 0.5
		seg.position = Vector3(cos(am), 0.0, sin(am)) * radius * cos((a1 - a0) * 0.5)
		seg.rotation.y = -am + PI * 0.5
		seg.material_override = border_mat
		border.add_child(seg)
	if guardian_id == "vespara":
		# Three claw chevrons pointing inward.
		for i in 3:
			var a := TAU * float(i) / 3.0
			for side in [-1.0, 1.0]:
				var cl := MeshInstance3D.new()
				var cb := BoxMesh.new()
				cb.size = Vector3(0.5, 0.03, 0.1)
				cl.mesh = cb
				cl.position = Vector3(cos(a), 0, sin(a)) * (radius + 0.35)
				cl.rotation.y = -a + side * 0.6
				cl.material_override = border_mat
				border.add_child(cl)
	elif guardian_id == "neravoss":
		var outer := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = radius + 0.3
		tm.outer_radius = radius + 0.42
		tm.rings = 32
		tm.ring_segments = 4
		outer.mesh = tm
		outer.material_override = border_mat
		outer.name = "Wave"
		root.add_child(outer)
		var wt := outer.create_tween().set_loops(int(ceil(duration / 0.3)))
		wt.tween_property(outer, "scale", Vector3(1.08, 1, 1.08), 0.15)
		wt.tween_property(outer, "scale", Vector3.ONE, 0.15)
	# Timing fill: grows from the centre to the border over `duration`.
	var fill := MeshInstance3D.new()
	fill.name = "Fill"
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = sides
	fill.mesh = cm
	fill.material_override = fill_mat
	fill.scale = Vector3(0.05, 1.0, 0.05)
	root.add_child(fill)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill, "scale", Vector3(1.0, 1.0, 1.0), duration)
	tw.tween_property(border, "rotation:y", 1.2 if guardian_id != "kryolith" else 0.0, duration)
	tw.set_parallel(false)
	tw.tween_property(fill_mat, "albedo_color:a", 0.0, 0.1)
	tw.tween_callback(root.queue_free)
	return root


## VFX slots are six-frame horizontal strips. Never slice a legacy single cell.
static func play_strip(parent: Node, pos: Vector3, kind: int, duration: float, repeat := false) -> void:
	if SpriteManifest.study_id() != "B" or particle_scale <= 0 or kind not in [1,2,3,4]:
		return
	var frames := SpriteFrames.new()
	frames.set_animation_loop(&"default", repeat)
	frames.set_animation_speed(&"default", 6.0 / maxf(.05,duration))
	var id := "vfx.%d" % kind
	var tiles: Array = AssetLibrary4V.sheet_frames(id).get("burst", []) if AssetLibrary4V.is_filled(id) else []
	for col in 6:
		var tex: Texture2D = tiles[col] if tiles.size() == 6 else CanopyFacing.frame("burst_%d"%kind,col,0,6,Vector2i(64,64),1)
		if not tex:
			return
		frames.add_frame(&"default",tex)
	var fx := AnimatedSprite3D.new()
	fx.name = "CanopyBurst"
	fx.sprite_frames = frames
	fx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fx.pixel_size = .015 if kind == 4 else .012
	fx.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.modulate.a = minf(particle_scale,1.0)
	parent.add_child(fx)
	fx.global_position = pos
	if not repeat:
		fx.animation_finished.connect(fx.queue_free)
	fx.play()
