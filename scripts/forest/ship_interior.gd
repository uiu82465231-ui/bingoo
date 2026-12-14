class_name ShipInterior
extends Area3D
## Walk-in ship with smooth camera-aware roof cutaway.
## Uses one logical state computed every physics frame from player position:
## - HIDDEN_INSIDE (alpha 0.0): explorer is inside cabin; roof hidden, interior labels shown.
## - TRANSLUCENT_RAMP (alpha 0.18): explorer is on ramp / doorway apron where the 45-deg roof
##   would occlude their silhouette; canopy becomes translucent so movement stays clear.
## - OPAQUE_OUTSIDE (alpha 1.0): explorer cleared the silhouette shadow; roof solid.
## 4X-fix P1-B: the TRANSLUCENT state also applies wherever the hull itself hides the explorer from the camera (the shadow of the north
## wall segments beside the ramp, the east flank behind the canopy rim): the hull walls fade together with the roof. Collision,
## interaction line of sight and the camera are untouched; only the walls' look changes.

enum RoofState { HIDDEN_INSIDE, TRANSLUCENT_RAMP, OPAQUE_OUTSIDE }

const ROOF_FADE_SHADER := preload("res://shaders/ship_roof_fade.gdshader")
const RAMP_FADE_DURATION := 0.18
const RAMP_TRANSLUCENT_ALPHA := 0.18
const WALL_TRANSLUCENT_ALPHA := 0.22
const HIDDEN_POINT_HEIGHTS := [0.15, 0.8, 1.5]   # feet / middle / head of the explorer sprite
const NEAR_M := 9.0
const HIDDEN_POINTS_NEEDED := 2                  # the hull hides most of the explorer when 2 of the 3 points are behind it
const WALL_NAMES := ["NorthLeft", "NorthRight", "West", "East"]

@export var roof_path: NodePath
@export var zone_path: NodePath   # CollisionShape3D of the wider "on the ship" zone

var roof: Node3D
var roof_alpha := 1.0
var wall_alpha := 1.0
var _labels: Array[Label3D] = []
var _station_visuals: Array[Node3D] = []
var _roof_entries: Array[Dictionary] = []
var _wall_entries: Array[Dictionary] = []
var _occluders: Array[Dictionary] = []  # {inv: world->mesh transform, tm: TriangleMesh} of the walls, pods and roof (the hull's camera shadow)
var _near := AABB()                    # ship bounds grown by NEAR_M: outside it nothing is tested
var _wall_tween: Tween
var _target_wall_alpha := -1.0
var _shape: BoxShape3D
var _shape_xf: Transform3D
var _zone: BoxShape3D
var _zone_xf: Transform3D
var _tween: Tween
var _target_alpha := -1.0
var _last_pos := Vector3.ZERO
var _has_pos := false


func _ready() -> void:
	roof = get_node_or_null(roof_path) as Node3D
	_cache_roof_materials()
	_cache_wall_materials()
	var ship := get_parent()
	if ship:
		for c in ship.find_children("*", "Label3D", true, false):
			if c is Label3D:
				_labels.append(c as Label3D)
		for st_name in ["BatteryStation", "CargoLocker", "CloneBay", "PetPad", "Incubator", "Workbench"]:
			var st := ship.get_node_or_null(st_name)
			if st == null:
				continue
			for vis_name in ["Visual", "Prop", "Leds", "Ring"]:
				var vis := st.get_node_or_null(vis_name) as Node3D
				if vis:
					_station_visuals.append(vis)
	var cs := get_node("CollisionShape3D") as CollisionShape3D
	_shape = cs.shape as BoxShape3D
	_shape_xf = cs.global_transform
	var z := get_node_or_null(zone_path) as CollisionShape3D
	if z:
		_zone = z.shape as BoxShape3D
		_zone_xf = z.global_transform


## Runtime livery is fitted after _ready. Keep those visual meshes in the
## same tween. Include raised surfaces in the visual ray test only.
func fit_livery(mesh: MeshInstance3D, on_roof: bool) -> void:
	if _add_fade_entry(_roof_entries if on_roof else _wall_entries, mesh):
		_add_occluder(mesh)


func _cache_roof_materials() -> void:
	_roof_entries.clear()
	if roof == null:
		return
	for node in roof.find_children("*", "MeshInstance3D", true, false):
		_add_fade_entry(_roof_entries, node as MeshInstance3D)


## 4X-fix P1-B: the four hull walls and the side pods (visual meshes only) fade with the roof while the hull hides the explorer.
func _cache_wall_materials() -> void:
	_wall_entries.clear()
	_occluders.clear()
	var walls := get_parent().get_node_or_null("Walls") if get_parent() else null
	if walls != null:
		for wall_name in WALL_NAMES:
			var holder := walls.get_node_or_null(wall_name)
			if holder == null:
				continue
			for node in holder.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				if _add_fade_entry(_wall_entries, mi):
					_add_occluder(mi)
	# The side armour pods and vents stand 0.0-0.6 m outside the east / west walls (visual only): same camera shadow.
	var ext := get_parent().get_node_or_null("ExteriorVisualRoot") if get_parent() else null
	if ext != null:
		for node in ext.find_children("*", "MeshInstance3D", true, false):
			var em := node as MeshInstance3D
			if (em.name.begins_with("SideArmorPod") or em.name.begins_with("SideVent")) and _add_fade_entry(_wall_entries, em):
				_add_occluder(em)
	if roof != null:
		for node in roof.find_children("*", "MeshInstance3D", true, false):
			_add_occluder(node as MeshInstance3D)


func _add_occluder(mi: MeshInstance3D) -> void:
	if mi == null or mi.mesh == null:
		return
	var tm := mi.mesh.generate_triangle_mesh()
	if tm == null:
		return
	_occluders.append({"inv": mi.global_transform.affine_inverse(), "tm": tm})
	var b: AABB = mi.global_transform * mi.get_aabb()
	_near = b if _near.size == Vector3.ZERO else _near.merge(b)


func _add_fade_entry(store: Array[Dictionary], mi: MeshInstance3D) -> bool:
	if mi == null:
		return false
	var op_mat: Material = mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null)
	if op_mat == null:
		return false
	var fade_mat: Material
	if op_mat is ShaderMaterial:
		var sm_op := op_mat as ShaderMaterial
		var sm := ShaderMaterial.new()
		sm.shader = ROOF_FADE_SHADER
		for p in ["hull_base", "hull_seam", "accent_amber", "panel_grid", "metallic_val", "roughness_val", "show_amber_stripe"]:
			sm.set_shader_parameter(p, sm_op.get_shader_parameter(p))
		sm.set_shader_parameter("roof_alpha", 1.0)
		fade_mat = sm
	elif op_mat is StandardMaterial3D:
		var std := (op_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		std.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		fade_mat = std
	else:
		fade_mat = op_mat
	store.append({
		"mesh": mi,
		"opaque": op_mat,
		"fade": fade_mat,
		"base_energy": (op_mat as StandardMaterial3D).emission_energy_multiplier if op_mat is StandardMaterial3D else 1.4,
	})
	return true


func contains(pos: Vector3) -> bool:
	return _inside(_shape, _shape_xf, pos)


## Ship deck + ramp (used for "on the ship" = location ship).
func on_ship(pos: Vector3) -> bool:
	return contains(pos) or (_zone != null and _inside(_zone, _zone_xf, pos))


## Ramp & northern doorway apron where the 3/4 oblique camera roof overlaps the explorer silhouette.
func is_ramp_occluded(pos: Vector3) -> bool:
	if contains(pos):
		return false
	return absf(pos.x) <= 4.8 and pos.z >= 10.35 and pos.z <= 13.8 and pos.y >= -0.4 and pos.y <= 3.0


## How many of the explorer's feet / middle / head points lie behind the ship's walls or canopy as the camera sees them.
## Orthographic camera: every ray runs along the camera's forward vector; the test is against the meshes' triangles (a box would
## over-reach across the canopy's empty corners and the doorway).
func hull_hidden_points(pos: Vector3) -> int:
	if _occluders.is_empty() or not _near.grow(NEAR_M).has_point(pos):
		return 0
	var fwd := _camera_forward()
	var n := 0
	for h in HIDDEN_POINT_HEIGHTS:
		var from: Vector3 = pos + Vector3(0.0, h, 0.0) - fwd * 80.0
		for o in _occluders:
			var inv: Transform3D = o.inv
			var hit: Dictionary = (o.tm as TriangleMesh).intersect_ray(inv * from, (inv.basis * fwd).normalized())
			if not hit.is_empty() and (inv.affine_inverse() * (hit.position as Vector3)).distance_to(from) < 79.9:
				n += 1
				break
	return n


func _camera_forward() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if cam != null:
		return -cam.global_transform.basis.z
	# No camera yet (boot): the shipped framing, pitch -36 / yaw -18.
	return Basis.from_euler(Vector3(0.0, deg_to_rad(-18.0), 0.0)) * Basis.from_euler(Vector3(deg_to_rad(-36.0), 0.0, 0.0)) * Vector3(0, 0, -1)


func update_roof(player_pos: Vector3, snap := false) -> void:
	var inside := contains(player_pos)
	var ramp_open := is_ramp_occluded(player_pos) or (not inside and hull_hidden_points(player_pos) >= HIDDEN_POINTS_NEEDED)
	for lbl in _labels:
		lbl.visible = inside or ramp_open
	for vis in _station_visuals:
		vis.visible = inside or ramp_open
	var want_state := RoofState.HIDDEN_INSIDE if inside else (
		RoofState.TRANSLUCENT_RAMP if ramp_open else RoofState.OPAQUE_OUTSIDE)
	var want_alpha := 0.0 if want_state == RoofState.HIDDEN_INSIDE else (
		RAMP_TRANSLUCENT_ALPHA if want_state == RoofState.TRANSLUCENT_RAMP else 1.0)
	var want_wall := WALL_TRANSLUCENT_ALPHA if want_state == RoofState.TRANSLUCENT_RAMP else 1.0
	var teleported := _has_pos and _last_pos.distance_to(player_pos) > 2.0
	_last_pos = player_pos
	_has_pos = true

	if snap or teleported or not is_inside_tree():
		if is_instance_valid(_tween):
			_tween.kill()
		_tween = null
		if is_instance_valid(_wall_tween):
			_wall_tween.kill()
		_wall_tween = null
		_target_alpha = want_alpha
		_target_wall_alpha = want_wall
		_apply_roof_alpha(want_alpha)
		_apply_wall_alpha(want_wall)
		return

	_fade_walls(want_wall)

	if is_equal_approx(_target_alpha, want_alpha):
		return
	_target_alpha = want_alpha
	if is_instance_valid(_tween):
		_tween.kill()
	if roof:
		roof.visible = true
	_tween = create_tween()
	_tween.tween_method(_apply_roof_alpha, roof_alpha, want_alpha, RAMP_FADE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if want_alpha <= 0.005:
		_tween.tween_callback(_hide_roof_if_zero)


func _fade_walls(want_wall: float) -> void:
	if is_equal_approx(_target_wall_alpha, want_wall):
		return
	_target_wall_alpha = want_wall
	if is_instance_valid(_wall_tween):
		_wall_tween.kill()
	_wall_tween = create_tween()
	_wall_tween.tween_method(_apply_wall_alpha, wall_alpha, want_wall, RAMP_FADE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_wall_alpha(alpha: float) -> void:
	wall_alpha = clampf(alpha, 0.0, 1.0)
	var use_opaque := wall_alpha >= 0.99
	for entry in _wall_entries:
		var mi: MeshInstance3D = entry.mesh
		if not is_instance_valid(mi):
			continue
		if use_opaque:
			mi.material_override = entry.opaque
		else:
			var fmat: Material = entry.fade
			mi.material_override = fmat
			if fmat is ShaderMaterial:
				(fmat as ShaderMaterial).set_shader_parameter("roof_alpha", wall_alpha)
			elif fmat is StandardMaterial3D:
				var std := fmat as StandardMaterial3D
				std.albedo_color.a = wall_alpha
				std.emission_energy_multiplier = float(entry.base_energy) * wall_alpha


func _apply_roof_alpha(alpha: float) -> void:
	roof_alpha = clampf(alpha, 0.0, 1.0)
	if roof == null:
		return
	if roof_alpha <= 0.005 and is_equal_approx(_target_alpha, 0.0):
		roof.visible = false
		return
	roof.visible = true
	var use_opaque := roof_alpha >= 0.99
	for entry in _roof_entries:
		var mi: MeshInstance3D = entry.mesh
		if not is_instance_valid(mi):
			continue
		if use_opaque:
			mi.material_override = entry.opaque
		else:
			var fmat: Material = entry.fade
			mi.material_override = fmat
			if fmat is ShaderMaterial:
				(fmat as ShaderMaterial).set_shader_parameter("roof_alpha", roof_alpha)
			elif fmat is StandardMaterial3D:
				var std := fmat as StandardMaterial3D
				std.albedo_color.a = roof_alpha
				std.emission_energy_multiplier = float(entry.base_energy) * roof_alpha


func _hide_roof_if_zero() -> void:
	if roof and _target_alpha <= 0.005:
		roof.visible = false


func _inside(box: BoxShape3D, xf: Transform3D, pos: Vector3) -> bool:
	if box == null:
		return false
	var local := xf.affine_inverse() * pos
	var h := box.size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z
