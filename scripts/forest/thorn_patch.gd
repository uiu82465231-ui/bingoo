class_name ThornPatch
extends Node3D
## Light-shy thorns on the detour. Unlit: they scratch (damage on an interval)
## and slow the explorer. Lit by the flashlight beam: they curl back and are
## harmless. Lumen's mint light does not affect them (different tool, colour
## and job). "Lit" is a gameplay test on the SpotLight3D cone, not a render
## read-back.

const TEX_THORNS := preload("res://assets/sprites/polish_1b/forest/thorns.png")

@export var size := Vector3(3.0, 1.0, 2.5)
@export var spikes := 26

var lit := false
var _spikes: Array[Node3D] = []
var _retract := 0.0
var _warning: MeshInstance3D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.08, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.05, 0.25)
	mat.emission_energy_multiplier = 0.6
	for i in spikes:
		var m := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(0.06, 0.12)
		cone.height = rng.randf_range(0.45, 0.9)
		cone.radial_segments = 5
		cone.rings = 1
		m.mesh = cone
		m.material_override = mat
		m.position = Vector3(rng.randf_range(-0.5, 0.5) * size.x, cone.height * 0.5, rng.randf_range(-0.5, 0.5) * size.z)
		m.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		add_child(m)
		_spikes.append(m)
	# Painted bioluminescent magenta thorn clusters for crisp silhouette reading.
	var brambles := maxi(3, int(round(size.x * size.z / 2.2)))
	var vertical := 1.0 / cos(deg_to_rad(45.0))
	for j in brambles:
		var sp := Sprite3D.new()
		sp.texture = TEX_THORNS
		sp.pixel_size = 0.0046
		sp.centered = true
		sp.offset = Vector2(-1.0, 84.0)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.shaded = false
		sp.double_sided = true
		sp.flip_h = j % 2 == 1
		sp.scale = Vector3(1.0, vertical, 1.0)
		sp.position = Vector3(rng.randf_range(-0.38, 0.38) * size.x, 0.02, rng.randf_range(-0.38, 0.38) * size.z)
		add_child(sp)
		_spikes.append(sp)
	_warning = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x * 1.1, size.z * 1.1)
	_warning.mesh = plane
	var warn_shader := Shader.new()
	warn_shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float alpha_level = 0.22;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	float a = smoothstep(1.0, 0.18, r) * alpha_level;
	ALBEDO = vec3(0.74, 0.10, 0.36);
	ALPHA = a;
}
"""
	var wm := ShaderMaterial.new()
	wm.shader = warn_shader
	wm.set_shader_parameter("alpha_level", 0.22)
	_warning.material_override = wm
	_warning.position.y = 0.02
	add_child(_warning)


func contains(pos: Vector3) -> bool:
	var l := global_transform.affine_inverse() * pos
	return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.z * 0.5 and l.y > -0.5 and l.y < 2.0


## Lit = flashlight on and (part of the patch is inside the beam cone, or
## the patch is within `spill_radius` of the lamp: the glow around you keeps
## the thorns you are standing in curled back).
func is_lit_by(light: SpotLight3D, light_on: bool, spill_radius := 1.6) -> bool:
	if not light_on or light == null or not light.is_visible_in_tree():
		return false
	var origin := light.global_position
	var local := global_transform.affine_inverse() * origin
	var nearest := Vector3(clampf(local.x, -size.x * 0.5, size.x * 0.5), clampf(local.y, 0.0, 1.0),
		clampf(local.z, -size.z * 0.5, size.z * 0.5))
	if (global_transform * nearest).distance_to(origin) <= spill_radius:
		return true
	var fwd := -light.global_basis.z.normalized()
	var cos_limit := cos(deg_to_rad(light.spot_angle + 6.0))
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.0, 0.5]:
			var p := global_transform * Vector3(sx * size.x, 0.3, sz * size.z)
			var to := p - origin
			var dist := to.length()
			if dist <= light.spot_range and dist > 0.01 and fwd.dot(to / dist) >= cos_limit:
				return true
	return false


func set_lit(v: bool) -> void:
	lit = v


func _process(delta: float) -> void:
	_retract = move_toward(_retract, 1.0 if lit else 0.0, delta * 4.0)
	var sy := lerpf(1.0, 0.15, _retract)
	var vertical := 1.0 / cos(deg_to_rad(45.0))
	for m in _spikes:
		if m is Sprite3D:
			m.scale = Vector3(1.0, vertical * sy, 1.0)
			(m as Sprite3D).modulate = Color(1.0, 1.0, 1.0, 1.0) if not lit else Color(0.55, 0.65, 0.72, 0.75)
		else:
			m.scale = Vector3(1.0, sy, 1.0)
	if _warning:
		(_warning.material_override as ShaderMaterial).set_shader_parameter("alpha_level", lerpf(0.22, 0.04, _retract))
