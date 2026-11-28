extends Node3D
class_name ForestSpores

## Lightweight bioluminescent forest spore emitter (Compatibility / WebGL 2 safe).
## Purely visual: no collision shapes, no physics impact.

@export var emission_box_extents: Vector3 = Vector3(12.0, 2.2, 12.0)
@export var particle_amount: int = 42
@export var spore_color_a: Color = Color(0.28, 0.96, 0.88, 0.85)
@export var spore_color_b: Color = Color(0.45, 0.72, 1.0, 0.75)

var _emitter: CPUParticles3D


func _ready() -> void:
	_build_emitter()


func _build_emitter() -> void:
	if _emitter != null:
		return

	_emitter = CPUParticles3D.new()
	_emitter.name = "SporeEmitter"
	_emitter.amount = particle_amount
	_emitter.lifetime = 5.5
	_emitter.preprocess = 2.5
	_emitter.explosiveness = 0.0
	_emitter.randomness = 0.65
	_emitter.local_coords = false

	_emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_emitter.emission_box_extents = emission_box_extents

	_emitter.direction = Vector3(0.0, 1.0, 0.0)
	_emitter.spread = 35.0
	_emitter.gravity = Vector3(0.0, 0.04, 0.0)
	_emitter.initial_velocity_min = 0.12
	_emitter.initial_velocity_max = 0.32
	_emitter.damping_min = 0.05
	_emitter.damping_max = 0.15

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.0))
	scale_curve.add_point(Vector2(0.22, 1.0))
	scale_curve.add_point(Vector2(0.78, 0.9))
	scale_curve.add_point(Vector2(1.0, 0.0))
	_emitter.scale_amount_min = 0.07
	_emitter.scale_amount_max = 0.16
	_emitter.scale_amount_curve = scale_curve

	var color_ramp := Gradient.new()
	color_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	color_ramp.colors = PackedColorArray([
		Color(spore_color_a.r, spore_color_a.g, spore_color_a.b, 0.0),
		spore_color_a,
		spore_color_b,
		Color(spore_color_b.r, spore_color_b.g, spore_color_b.b, 0.0),
	])
	_emitter.color_ramp = color_ramp

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _make_soft_dot_texture(32)
	mat.no_depth_test = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat

	_emitter.mesh = quad
	add_child(_emitter)


func _make_soft_dot_texture(size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var dist := sqrt(dx * dx + dy * dy)
			var alpha := clampf(1.0 - dist, 0.0, 1.0)
			alpha = alpha * alpha
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(img)
