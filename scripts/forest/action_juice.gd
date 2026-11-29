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
