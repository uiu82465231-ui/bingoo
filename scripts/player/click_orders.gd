class_name ClickOrders
extends Node3D
## Unified RMB-only click movement (walk + swim + Frontier + Cave) and
## single-click target lock for both standard enemies and Guardian bosses.
##
## Contract:
## - RMB on walkable ground -> shows destination ring & moves there (navmesh in 1B core,
##   obstacle-aware direct steering in Frontier/Cave/streamed zones).
## - RMB on swimmable water -> walks off bank, transitions WALK -> SWIM, swims to point.
## - RMB on dry bank from water -> swims out of water, transitions SWIM -> WALK, walks to point.
## - RMB on living enemy/boss -> locks target (underfoot ring + overhead marker), continuous aim
##   tracking even as target moves or cursor moves away; LMB fires at locked target.
## - Next RMB on ground/water -> clears lock AND starts moving in one click.

const ARRIVAL := 0.34
const ATTACK_RANGE := 7.0
const REPATH_INTERVAL := 0.25
const STUCK_WINDOW := 0.55
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const TEX_TARGET_BRACKETS := preload("res://assets/sprites/polish_1b/ship-fx/target_brackets.png")

var level: Node3D
var camp_gate: CollisionShape3D
var gate: ShortcutGate
## "forest" or another planet id (Phase 2B zone swap).
var zone := "forest"
var destination := Vector3.ZERO
var destination_is_water := false
var has_move_order := false
## Currently locked living enemy or GuardianBoss (null when unlocked).
var target: Node3D
## Callable(pos: Vector3) -> bool returning true when pos is inside swimmable water.
var water_check: Callable
## Callable(msg: String) -> void for brief unreachable-destination feedback.
var feedback_cb: Callable

var _map := RID()
var _region := RID()
var _ramp_link := RID()
var ramp_start := Vector3.ZERO
var ramp_end := Vector3.ZERO
var _meshes: Dictionary = {}
var _map_key := ""
var _map_iteration_before_change := 0
var _queued := false
var _use_direct := false
var _path := PackedVector3Array()
var _next := 0
var _repath_left := 0.0
var _marker: MeshInstance3D
var _target_ring: MeshInstance3D
var _target_overhead: Label3D
var _ring_t := 0.0
var _stuck_t := 0.0
var _stuck_anchor := Vector3.ZERO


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
	target_plane.size = Vector2(1.5, 1.5)
	_target_ring.mesh = target_plane
	var target_mat := StandardMaterial3D.new()
	target_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	target_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	target_mat.albedo_color = Color(1.0, 0.34, 0.32, 0.95)
	target_mat.albedo_texture = TEX_TARGET_BRACKETS if TEX_TARGET_BRACKETS != null else ClickFeedbackScript._get_ring_texture()
	target_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_target_ring.material_override = target_mat
	_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_ring.visible = false
	add_child(_target_ring)

	_target_overhead = Label3D.new()
	_target_overhead.name = "TargetLockMarker"
	_target_overhead.text = "[ LOCKED ]"
	_target_overhead.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_overhead.font_size = 34
	_target_overhead.outline_size = 9
	_target_overhead.pixel_size = 0.0056
	_target_overhead.no_depth_test = true
	_target_overhead.render_priority = 15
	_target_overhead.modulate = Color(1.0, 0.36, 0.32)
	_target_overhead.visible = false
	add_child(_target_overhead)


## Sprint 2: a seam crossing moves the open move order with the explorer (whole lattice vector).
func wrap_shift(shift: Vector3) -> void:
	destination += shift
	_stuck_anchor += shift
	for i in _path.size():
		_path[i] += shift
	if _marker != null and _marker.is_inside_tree():
		_marker.global_position += shift


func _exit_tree() -> void:
	NavigationServer3D.free_rid(_ramp_link)
	NavigationServer3D.free_rid(_region)
	NavigationServer3D.free_rid(_map)


static func is_target_alive(n: Variant) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return false
	if n is Interactable:
		return n.enabled and n.can_process() and n.is_visible_in_tree()
	if not n.is_in_group("enemy") and not n.is_in_group("megafauna_s7"):   # Sprint 7 megafauna: own group, still a weapon target
		return false
	if n is Node3D and (not n.is_visible_in_tree() or not n.can_process()):
		return false
	if n is PrototypeEnemy:
		var pe := n as PrototypeEnemy
		return pe.hp > 0 and pe.state != PrototypeEnemy.State.DOWN
	if n is GuardianBoss:
		var gb := n as GuardianBoss
		return gb.hp > 0.0 and gb.boss_state != GuardianBoss.BossState.DEFEATED
	if n is AethronBoss:
		var ab := n as AethronBoss
		return ab.hp > 0.0 and ab.boss_state != GuardianBoss.BossState.DEFEATED
	if n.get("hp") != null:
		return float(n.get("hp")) > 0.0
	return true


func has_locked_target() -> bool:
	return is_target_alive(target)


func _process(delta: float) -> void:
	_ring_t += delta
	if _target_ring == null:
		return
	if is_target_alive(target):
		var is_boss := (target is GuardianBoss) or (target is AethronBoss)
		var is_ore := target is Interactable
		var base_scale := 1.95 if is_boss else (1.35 if target is DestructibleWall else (1.15 if is_ore else 1.0))
		var s := base_scale * (1.0 + 0.08 * sin(_ring_t * 6.0))
		var ring_col := Color(0.95, 0.72, 0.30, 0.95) if target is DestructibleWall else (Color(0.32, 0.96, 1.0, 0.95) if is_ore else Color(1.0, 0.34, 0.32, 0.95))
		_target_ring.visible = true
		_target_ring.global_position = target.global_position + Vector3(0.0, 0.06, 0.0)
		_target_ring.scale = Vector3(s, 1.0, s)
		var mat := _target_ring.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.76 + 0.20 * sin(_ring_t * 6.0))
		if _target_overhead:
			var head_y := 2.95 if is_boss else (2.45 if target is DestructibleWall else (1.75 if (target is HarvestNode and (target as HarvestNode).node_type == "tree") else (1.45 if is_ore else 1.65)))
			if is_ore:
				var it_target := target as Interactable
				if it_target is DestructibleWall:
					var dw := it_target as DestructibleWall
					var sc := get_tree().current_scene if is_inside_tree() else null
					var ug_s: UndergroundState = sc.state.ug if (sc != null and sc.get("state") != null and sc.state.get("ug") != null) else null
					var res4j_s: HarvestState = sc.state.res4j if (sc != null and sc.get("state") != null and sc.state.get("res4j") != null) else null
					var winfo: Dictionary = dw.lock_label(ug_s, res4j_s)
					_target_overhead.text = String(winfo.text)
					_target_overhead.modulate = winfo.color as Color
				elif it_target is HarvestNode:
					var hn := it_target as HarvestNode
					var sc := get_tree().current_scene if is_inside_tree() else null
					var res4j: HarvestState = sc.state.res4j if (sc != null and sc.get("state") != null and sc.state.get("res4j") != null) else null
					var linfo := hn.lock_label(res4j)
					_target_overhead.text = String(linfo.text)
					_target_overhead.modulate = linfo.color as Color
				elif String(it_target.kind) == "creature_loot":
					var dname := String(it_target.get_meta("display_name", "Loot"))
					_target_overhead.text = "[ LOOT · %s ]" % dname
					_target_overhead.modulate = Color(0.45, 1.0, 0.82)
				else:
					var it_kind := String(it_target.kind)
					_target_overhead.text = "[ MINE ]" if it_kind in ["ore", "frontier_ore", "cave_vein"] else "[ HARVEST ]"
					_target_overhead.modulate = Color(0.36, 0.98, 1.0)
			else:
				_target_overhead.text = "[ LOCKED ]"
				_target_overhead.modulate = Color(1.0, 0.36, 0.32)
			_target_overhead.visible = true
			_target_overhead.global_position = target.global_position + Vector3(0.0, head_y + 0.08 * sin(_ring_t * 5.0), 0.0)
	else:
		if target != null:
			clear_target()
		_target_ring.visible = false
		if _target_overhead:
			_target_overhead.visible = false


func lock_target(node: Node3D) -> bool:
	clear_move()
	if node != null and is_target_alive(node):
		target = node
		return true
	clear_target()
	return false


func clear_target() -> void:
	target = null
	if _target_ring:
		_target_ring.hide()
	if _target_overhead:
		_target_overhead.hide()


func clear_move() -> void:
	has_move_order = false
	destination_is_water = false
	_queued = false
	_use_direct = false
	_path.clear()
	_next = 0
	_stuck_t = 0.0
	if _marker:
		_marker.hide()


func cancel() -> void:
	clear_target()
	clear_move()


## NOT a player input path. The shipped game never calls this: RMB only locks a target (PlayerController._physics_process)
## and WASD moves the explorer. It survives for the scene tests that queue an order on purpose (rover / drone tests assert
## that a queued order is dropped on boarding) and for the ClickOrders rule tests. QA that claims to prove walking must
## press the move_* actions (tests/support/real_walk.gd). See BUG-REGISTER-4V-II 4V2-02 / 4V2-03.
func place_order(hit: Dictionary, from_pos := Vector3.ZERO) -> Dictionary:
	if not hit.get("valid", false):
		return {"accepted": false, "mode": "none"}
	var kind := String(hit.get("kind", "none"))
	var col = hit.get("collider")
	if kind == "enemy" and col is Node3D and is_target_alive(col as Node):
		clear_move()
		target = col as Node3D
		return {"accepted": true, "mode": "lock", "target": target}
	if kind == "floor" or kind == "water" or kind == "plane":
		clear_target()
		var surf: Vector3 = hit.surface
		var is_w := kind == "water" or (water_check.is_valid() and bool(water_check.call(surf)))
		var is_decorative_blocker: bool = col is Node and (col as Node).name == "Bank" and not is_w
		if (kind == "plane" and not is_w) or is_decorative_blocker:
			_show_blocked(surf, "Cannot enter decorative pond — click around the bank")
			return {"accepted": false, "mode": "blocked"}
		destination = surf
		destination_is_water = is_w
		has_move_order = true
		_queued = true
		_use_direct = false
		_repath_left = 0.0
		_stuck_t = 0.0
		_stuck_anchor = from_pos
		_set_marker_color(Color("#4ae8ff") if is_w else Color("#70f0bd"))
		_marker.global_position = Vector3(surf.x, surf.y + 0.05, surf.z)
		_marker.show()
		ClickFeedbackScript.spawn_move_ring(get_parent() if get_parent() else self, surf)
		return {"accepted": true, "mode": "water" if is_w else "walk", "destination": surf}
	if kind == "wall":
		clear_target()
		_show_blocked(hit.surface, "Blocked — click walkable ground or water")
		return {"accepted": false, "mode": "blocked"}
	return {"accepted": false, "mode": "none"}


func _set_marker_color(c: Color) -> void:
	if _marker and _marker.material_override is StandardMaterial3D:
		(_marker.material_override as StandardMaterial3D).albedo_color = c


func _show_blocked(at: Vector3, msg: String) -> void:
	ClickFeedbackScript.spawn_move_ring(get_parent() if get_parent() else self, at)
	if feedback_cb.is_valid():
		feedback_cb.call(msg)


func aim_target() -> Vector3:
	if not is_target_alive(target):
		return Vector3.ZERO
	if target.has_method("aim_center"):
		return target.aim_center()
	if target is Interactable:
		return target.global_position + Vector3.UP * 0.55
	return target.global_position + Vector3.UP * 0.72


func _nav_key() -> String:
	if zone != "forest":
		return zone
	var key := "forest_open" if gate.is_open else "forest_closed"
	return key + "_camp_open" if camp_gate and camp_gate.disabled else key


func _update_map() -> bool:
	if level == null or gate == null:
		return false
	var key := _nav_key()
	if _map_key == key:
		return false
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
	_map_iteration_before_change = NavigationServer3D.map_get_iteration_id(_map)
	NavigationServer3D.region_set_navigation_mesh(_region, _meshes[key])
	NavigationServer3D.map_force_update(_map)
	_map_key = key
	return true


func _is_water(p: Vector3) -> bool:
	return water_check.is_valid() and bool(water_check.call(p))


func _segment_crosses_water(a: Vector3, b: Vector3) -> bool:
	if not water_check.is_valid():
		return false
	var steps := clampi(int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.85)), 2, 24)
	for i in range(1, steps):
		var pt := a.lerp(b, float(i) / float(steps))
		if bool(water_check.call(pt)):
			return true
	return false


func _outside_static_core(p: Vector3) -> bool:
	if absf(p.y) > 5.0:
		return true
	if zone != "forest":
		return false
	# Static 1B navmesh covers Landing/Ship/Camp/Detour/Nest (approx x -20..20, z -15..19).
	return p.x > 19.8 or p.z < -15.5 or p.z > 19.2 or p.x < -20.5


func desired_direction(from: Vector3, delta: float, _has_attack_line: bool) -> Vector3:
	if target != null:
		if not is_target_alive(target) or absf(target.global_position.y - from.y) > 6.0:
			clear_target()
	if not has_move_order:
		return Vector3.ZERO

	var flat_dist := Vector2(destination.x - from.x, destination.z - from.z).length()
	if flat_dist <= ARRIVAL:
		clear_move()
		return Vector3.ZERO

	# Stuck detection so blocked clicks stop cleanly on safe ground instead of pushing forever.
	_stuck_t += delta
	if _stuck_t >= STUCK_WINDOW:
		if Vector2(from.x - _stuck_anchor.x, from.z - _stuck_anchor.z).length() < 0.09:
			clear_move()
			return Vector3.ZERO
		_stuck_t = 0.0
		_stuck_anchor = from

	var from_water := _is_water(from)
	var needs_direct := destination_is_water or from_water or _outside_static_core(from) \
		or _outside_static_core(destination) or _segment_crosses_water(from, destination)

	if needs_direct:
		_use_direct = true
		_queued = false
		_path.clear()
		return _steer_direct(from, destination, from_water)

	# Core 1B static navmesh routing (smoothly routes around Ship, Crates, Pond, Walls, Gates)
	if _update_map():
		_queued = true
	if _map_key != _nav_key() or NavigationServer3D.map_get_iteration_id(_map) == _map_iteration_before_change:
		return Vector3.ZERO
	if _queued:
		if not NavigationServer3D.map_get_closest_point_owner(_map, from).is_valid():
			_use_direct = true
			_queued = false
			return _steer_direct(from, destination, from_water)
		_queued = false
		_next = 0
		var end := NavigationServer3D.map_get_closest_point(_map, destination)
		_path = NavigationServer3D.map_get_path(_map, from, end, true)
		if end.distance_to(destination) > 1.25 or _path.is_empty() or _path[-1].distance_to(end) > 0.75:
			# Fallback: check if destination is reachable via direct steer on streamed floor (e.g. River Glade banks)
			if _has_floor_at(destination):
				_use_direct = true
				_path.clear()
				return _steer_direct(from, destination, from_water)
			_path.clear()
			clear_move()
			_show_blocked(destination, "Cannot reach that spot")
			return Vector3.ZERO
		_marker.global_position = Vector3(end.x, destination.y + 0.05, end.z)
		_marker.show()

	if _use_direct:
		return _steer_direct(from, destination, from_water)

	while _next < _path.size():
		var direction := MovementMath.flat_direction(from, _path[_next], ARRIVAL)
		if direction != Vector3.ZERO:
			return direction
		_next += 1
	clear_move()
	return Vector3.ZERO


func _has_floor_at(pt: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pt + Vector3(0.0, 2.5, 0.0), pt + Vector3(0.0, -1.5, 0.0), ShotResolver.LAYER_WORLD)
	var r := space.intersect_ray(q)
	return not r.is_empty() and r.normal.y > 0.6


func _steer_direct(from: Vector3, goal: Vector3, from_water: bool) -> Vector3:
	var base := MovementMath.flat_direction(from, goal, ARRIVAL)
	if base == Vector3.ZERO:
		clear_move()
		return Vector3.ZERO
	if not is_inside_tree():
		return base
	var space := get_world_3d().direct_space_state
	var probe_y := from.y + 0.65
	var probe_dist := minf(1.15, Vector2(goal.x - from.x, goal.z - from.z).length())
	var angles := [0.0, 0.55, -0.55, 1.05, -1.05, 1.45, -1.45]
	for ang: float in angles:
		var d := base.rotated(Vector3.UP, ang)
		var p_start := Vector3(from.x, probe_y, from.z)
		var p_end := p_start + d * probe_dist
		var q_wall := PhysicsRayQueryParameters3D.create(p_start, p_end, ShotResolver.LAYER_WORLD)
		var hit_w := space.intersect_ray(q_wall)
		if not hit_w.is_empty() and hit_w.normal.y <= 0.55:
			continue
		# Avoid stepping off a cliff into empty void (allow stepping into swimmable water!)
		var step_pt := from + d * minf(0.85, probe_dist)
		if from_water or _is_water(step_pt) or destination_is_water:
			return d
		var q_floor := PhysicsRayQueryParameters3D.create(step_pt + Vector3(0.0, 1.5, 0.0), step_pt + Vector3(0.0, -1.5, 0.0), ShotResolver.LAYER_WORLD)
		var hit_f := space.intersect_ray(q_floor)
		if not hit_f.is_empty() and hit_f.normal.y > 0.55:
			return d
	return base


func in_attack_range(from: Vector3) -> bool:
	return is_target_alive(target) and from.distance_to(target.global_position) <= ATTACK_RANGE
