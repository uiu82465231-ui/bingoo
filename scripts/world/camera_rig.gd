class_name CameraRig
extends Node3D
## Orthographic ~45° follow camera. The rig follows the target's interpolated
## world position (including height, so climbing the ramp moves the view
## continuously) with exponential smoothing. Aim rays are cast from the Camera3D
## child; camera follow and aiming are separate systems.

@export var target_path: NodePath
@export var pitch_deg := -45.0
@export var yaw_deg := 0.0
@export var distance := 24.0
@export var ortho_size := 16.0
@export var follow_speed := 7.0
@export var vertical_follow_speed := 5.0
## Frame the view slightly north of the player (overridden in forest_landing.tscn for 3/4 oblique).
@export var look_offset := Vector3(0.0, 0.6, -4.0)
## Sprint 11: the player's view rotation on top of `yaw_deg` (CameraControlS11 snaps it in 90 deg steps with a tween). 0 = the
## shipped framing, so every existing route and test sees exactly the old camera. `look_offset` turns with it.
var view_yaw_offset := 0.0

var target: Node3D

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not target_path.is_empty():
		target = get_node_or_null(target_path) as Node3D
	apply_projection()
	snap_to_target()


func apply_projection() -> void:
	rotation = Vector3(0.0, deg_to_rad(yaw_deg + view_yaw_offset), 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.near = 0.1
	camera.far = 200.0
	var pitch := deg_to_rad(pitch_deg)
	camera.transform = Transform3D(Basis.from_euler(Vector3(pitch, 0.0, 0.0)),
		Vector3(0.0, -sin(pitch) * distance, cos(pitch) * distance))


## Jump straight to the target (spawn, reset, teleport). Uses the current
## transform, not the interpolated one, which lags one tick after a teleport.
func snap_to_target() -> void:
	if camera != null:
		apply_projection()
	if target:
		global_position = target.global_position + view_look_offset()


func _process(delta: float) -> void:
	if target == null:
		return
	var goal := _target_point()
	var p := global_position
	var dt := minf(delta, 1.0 / 30.0)
	var t_flat := 1.0 - exp(-follow_speed * dt)
	var t_up := 1.0 - exp(-vertical_follow_speed * dt)
	p.x = lerpf(p.x, goal.x, t_flat)
	p.z = lerpf(p.z, goal.z, t_flat)
	p.y = lerpf(p.y, goal.y, t_up)
	global_position = p


func _target_point() -> Vector3:
	var origin := target.get_global_transform_interpolated().origin \
		if target.is_inside_tree() else target.global_position
	return origin + view_look_offset()


## Sprint 11: the effective yaw of the view (shipped yaw + the player's rotation).
func view_yaw_deg() -> float:
	return yaw_deg + view_yaw_offset


func view_look_offset() -> Vector3:
	if view_yaw_offset == 0.0:
		return look_offset
	return look_offset.rotated(Vector3.UP, deg_to_rad(view_yaw_offset))
