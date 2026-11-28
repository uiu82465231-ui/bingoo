class_name ThornPatch
extends Node3D
## Light-shy thorns on the detour. Unlit: they scratch (damage on an interval)
## and slow the explorer. Lit by the flashlight beam: they curl back and are
## harmless. Lumen's mint light does not affect them (different tool, colour
## and job). "Lit" is a gameplay test on the SpotLight3D cone, not a render
## read-back.

@export var size := Vector3(3.0, 1.0, 2.5)
@export var spikes := 26

var lit := false
var _spikes: Array[MeshInstance3D] = []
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
	_warning = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	_warning.mesh = plane
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.7, 0.1, 0.35, 0.18)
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
	for m in _spikes:
		m.scale = Vector3(1.0, sy, 1.0)
	if _warning:
		(_warning.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.18, 0.04, _retract)
