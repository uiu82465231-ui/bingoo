class_name FaunaBoltS3
extends Node3D
## Sprint 3: the Spore Spitter's glob. A small glowing sphere that flies straight (in its chunk's canonical frame), dies on a
## wall or after `life` seconds, and hurts the explorer once if it comes within `radius`. Not saved; it never outlives its chunk.

var dir := Vector3.FORWARD
var speed := 8.0
var life := 1.7
var radius := 0.55
var damage := 1
var knockback := 2.0
var host: Node = null
var spent := false
var hits := 0


func setup(p_host: Node, p_dir: Vector3, p_speed: float, p_life: float, p_radius: float, p_damage: int, p_knockback: float) -> void:
	host = p_host
	dir = Vector3(p_dir.x, 0.0, p_dir.z).normalized()
	speed = p_speed
	life = p_life
	radius = p_radius
	damage = p_damage
	knockback = p_knockback
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 1.0, 0.35, 1.0)
	mi.material_override = mat
	add_child(mi)


func _physics_process(delta: float) -> void:
	if spent:
		return
	if ModalFreeze.frozen_host(host):
		return
	life -= delta
	if life <= 0.0:
		_end()
		return
	var step := dir * speed * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + dir * 0.2, 1)
	if not space.intersect_ray(q).is_empty():
		_end()
		return
	position += step
	var player = host.get("player") if host != null else null
	if player == null or bool(player.get("is_down")):
		return
	var off: Vector3 = (get_parent() as Node3D).position if get_parent() is Node3D else Vector3.ZERO
	var tgt: Vector3 = (player as Node3D).global_position - off
	var d := WorldWrap.wrapped_delta(position, tgt)
	if Vector2(d.x, d.z).length() <= radius and absf(d.y + 0.9) < 1.0:
		hits += 1
		player.take_hit(damage, global_position, false)
		player.apply_current(Vector3(dir.x, 0.0, dir.z) * knockback, 0.15)
		ActionJuice.spawn_floating_text(get_parent(), global_position + Vector3.UP * 0.8, "-%d" % damage, Color(0.7, 1.0, 0.4), 30, 0.7)
		_end()


func _end() -> void:
	spent = true
	hide()
	queue_free()
