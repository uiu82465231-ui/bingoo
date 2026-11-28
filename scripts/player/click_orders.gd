class_name ClickOrders
extends Node3D
## Phase 1B click orders. Navigation uses the same static collision geometry
## as movement, with separate cached meshes for the open and closed gate.

const ARRIVAL := 0.32
const ATTACK_RANGE := 7.0
const REPATH_INTERVAL := 0.25

var level: Node3D
var gate: ShortcutGate
var destination := Vector3.ZERO
var target: PrototypeEnemy
var _map := RID()
var _region := RID()
var _ramp_link := RID()
var ramp_start := Vector3.ZERO
var ramp_end := Vector3.ZERO
var _meshes: Dictionary = {}
var _map_open: Variant = null
var _map_iteration_before_change := 0
var _queued := false
var _path := PackedVector3Array()
var _next := 0
var _repath_left := 0.0
var _marker: MeshInstance3D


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


func _exit_tree() -> void:
	NavigationServer3D.free_rid(_ramp_link)
	NavigationServer3D.free_rid(_region)
	NavigationServer3D.free_rid(_map)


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


func aim_target() -> Vector3:
	return target.global_position + Vector3.UP * 0.65


func _update_map() -> bool:
	var open := gate.is_open
	if _map_open == open:
		return false
	# The physics shape's deferred visibility must agree with the gate state.
	if gate.blocker.disabled != open:
		return false
	if not _meshes.has(open):
		var mesh := NavigationMesh.new()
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
		_meshes[open] = mesh
	# Wait for a new server iteration before querying the replacement mesh.
	_map_iteration_before_change = NavigationServer3D.map_get_iteration_id(_map)
	NavigationServer3D.region_set_navigation_mesh(_region, _meshes[open])
	NavigationServer3D.map_force_update(_map)
	_map_open = open
	return true


func desired_direction(from: Vector3, delta: float, has_attack_line: bool) -> Vector3:
	if is_instance_valid(target) and target.hp <= 0:
		cancel()
	if not _queued and _path.is_empty() and not is_instance_valid(target):
		return Vector3.ZERO
	if _update_map():
		_queued = true
	if _map_open != gate.is_open or NavigationServer3D.map_get_iteration_id(_map) == _map_iteration_before_change:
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
