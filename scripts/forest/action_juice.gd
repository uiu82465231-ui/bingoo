extends Node3D
class_name ActionJuice

## Lightweight one-shot 3D particle bursts for footstep dust, dash jetpack puffs, and mining/combat sparks.
## Purely visual (Compatibility / WebGL 2 safe, no collisions).

static var _dot_tex: ImageTexture = null


static func _get_dot_texture() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var a := clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex


static func spawn_burst(parent: Node, world_pos: Vector3, color: Color, amount: int = 8, speed_max: float = 2.2, scale_max: float = 0.14, lifetime: float = 0.35) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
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
