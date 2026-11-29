class_name ClickOrders
extends Node3D
## Phase 1B click orders. Navigation uses the same static collision geometry
## as movement, with separate cached meshes for the open and closed gate.
## Phase 2B: on another planet zone the mesh is baked from the nodes in group
## "nav_<zone>" (shared ground, ship, that zone) and cached per zone.

const ARRIVAL := 0.32
const ATTACK_RANGE := 7.0
const REPATH_INTERVAL := 0.25
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const TEX_TARGET_BRACKETS := preload("res://assets/sprites/polish_1b/ship-fx/target_brackets.png")

var level: Node3D
var camp_gate: CollisionShape3D
var gate: ShortcutGate
## "forest" or another planet id (Phase 2B zone swap).
var zone := "forest"
var destination := Vector3.ZERO
var target: PrototypeEnemy
var _map := RID()
var _region := RID()
var _ramp_link := RID()
var ramp_start := Vector3.ZERO
var ramp_end := Vector3.ZERO
var _meshes: Dictionary = {}
var _map_key := ""
var _map_iteration_before_change := 0
var _queued := false
var _path := PackedVector3Array()
var _next := 0
var _repath_left := 0.0
var _marker: MeshInstance3D
var _target_ring: MeshInstance3D
var _ring_t := 0.0


func _ready() -> void:
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(_map, true)
	NavigationServer3D.map_set_cell_height(_map, 0.1)
	NavigationServer3D.map_set_link_connection_radius(_map, 0.8)
	_ramp_link = NavigationServer3D.link_create()
	NavigationServer3D.link_set_start_position(_ramp_link, ramp_start)
	NavigationServer3D.link_set_end_position(_ramp_link, ramp_end)
	NavigationServer3D.link_set_map(_ramp_link, _map)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, _map)
	_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.22
	ring.outer_radius = 0.34
	ring.rings = 16
	ring.ring_segments = 8
	_marker.mesh = ring
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#70f0bd")
	_marker.material_override = material
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)
	_target_ring = MeshInstance3D.new()
	_target_ring.name = "EnemyTargetReticle"
	var target_plane := PlaneMesh.new()
	target_plane.size = Vector2(1.4, 1.4)
	_target_ring.mesh = target_plane
	var target_mat := StandardMaterial3D.new()
	target_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	target_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	target_mat.albedo_color = Color(1.0, 0.32, 0.32, 0.95)
	target_mat.albedo_texture = TEX_TARGET_BRACKETS if TEX_TARGET_BRACKETS != null else ClickFeedbackScript._get_ring_texture()
	target_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_target_ring.material_override = target_mat
	_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_ring.visible = false
	add_child(_target_ring)


func _exit_tree() -> void:
	NavigationServer3D.free_rid(_ramp_link)
	NavigationServer3D.free_rid(_region)
	NavigationServer3D.free_rid(_map)


func _process(delta: float) -> void:
	_ring_t += delta
	if _target_ring == null:
		return
	if is_instance_valid(target) and target.hp > 0 and target.state != PrototypeEnemy.State.DOWN:
		_target_ring.visible = true
		_target_ring.global_position = target.global_position + Vector3(0.0, 0.05, 0.0)
		var s := 1.0 + 0.10 * sin(_ring_t * 6.0)
		_target_ring.scale = Vector3(s, 1.0, s)
		var mat := _target_ring.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 0.72 + 0.22 * sin(_ring_t * 6.0)
	else:
		_target_ring.visible = false


func place_order(hit: Dictionary) -> void:
	if not hit.get("valid", false):
		return
	if hit.kind == "enemy" and hit.collider is PrototypeEnemy:
		target = hit.collider
		_marker.hide()
	elif hit.kind == "floor":
		target = null
		destination = hit.surface
		_marker.hide()
		ClickFeedbackScript.spawn_move_ring(get_parent() if get_parent() else self, hit.surface)
	else:
		return
	_queued = true
	_repath_left = 0.0


func cancel() -> void:
	target = null
	_queued = false
	_path.clear()
	_next = 0
	if _marker:
		_marker.hide()
	if _target_ring:
		_target_ring.hide()


func aim_target() -> Vector3:
	return target.global_position + Vector3.UP * 0.65


func _nav_key() -> String:
	if zone != "forest":
		return zone
	var key := "forest_open" if gate.is_open else "forest_closed"
	return key + "_camp_open" if camp_gate and camp_gate.disabled else key


func _update_map() -> bool:
	var key := _nav_key()
	if _map_key == key:
		return false
	# The physics shape's deferred visibility must agree with the gate state.
	if zone == "forest" and gate.blocker.disabled != gate.is_open:
		return false
	if not _meshes.has(key):
		var mesh := NavigationMesh.new()
		if zone != "forest":
			mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
			mesh.geometry_source_group_name = StringName("nav_" + zone)
		mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		mesh.geometry_collision_mask = ShotResolver.LAYER_WORLD
		mesh.agent_radius = 0.5
		mesh.agent_height = 1.6
		mesh.agent_max_climb = 0.2
		mesh.cell_size = 0.25
		mesh.cell_height = 0.1
		var data := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(mesh, data, level)
		NavigationServer3D.bake_from_source_geometry_data(mesh, data)
		_meshes[key] = mesh
	# Wait for a new server iteration before querying the replacement mesh.
	_map_iteration_before_change = NavigationServer3D.map_get_iteration_id(_map)
	NavigationServer3D.region_set_navigation_mesh(_region, _meshes[key])
	NavigationServer3D.map_force_update(_map)
	_map_key = key
	return true


func desired_direction(from: Vector3, delta: float, has_attack_line: bool) -> Vector3:
	if is_instance_valid(target) and target.hp <= 0:
		cancel()
	if not _queued and _path.is_empty() and not is_instance_valid(target):
		return Vector3.ZERO
	if _update_map():
		_queued = true
	if _map_key != _nav_key() or NavigationServer3D.map_get_iteration_id(_map) == _map_iteration_before_change:
		return Vector3.ZERO
	if is_instance_valid(target):
		if in_attack_range(from) and has_attack_line:
			_path.clear()
			_queued = false
			return Vector3.ZERO
		_repath_left -= delta
		if _repath_left <= 0.0:
			_queued = true
			_repath_left = REPATH_INTERVAL
	if _queued:
		if not NavigationServer3D.map_get_closest_point_owner(_map, from).is_valid():
			return Vector3.ZERO
		_queued = false
		_next = 0
		var goal := target.global_position if is_instance_valid(target) else destination
		var end := NavigationServer3D.map_get_closest_point(_map, goal)
		_path = NavigationServer3D.map_get_path(_map, from, end, true)
		if end.distance_to(goal) > 1.0 or _path.is_empty() or _path[-1].distance_to(end) > 0.6:
			_path.clear()
			_marker.hide()
		elif not is_instance_valid(target):
			_marker.global_position = Vector3(end.x, goal.y + 0.04, end.z)
			_marker.show()
	while _next < _path.size():
		var direction := MovementMath.flat_direction(from, _path[_next], ARRIVAL)
		if direction != Vector3.ZERO:
			return direction
		_next += 1
	_path.clear()
	_marker.hide()
	return Vector3.ZERO


func in_attack_range(from: Vector3) -> bool:
	return is_instance_valid(target) and target.hp > 0 and from.distance_to(target.global_position) <= ATTACK_RANGE
