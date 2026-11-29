class_name Interactable
extends Node3D
## A thing the explorer can use with E. Behaviour lives in the level
## controller (by `kind`); this node only carries identity and placement.
## Range is measured on the ground plane from the node origin, and the
## explorer must stand on the same floor level (|dy| <= max_height_diff).

@export var kind := "station"          # station, locker, pet_pad, ore, gate_lever, beacon, pod
@export var target_id := ""
@export var prompt := "Use"
@export var range_m := 1.8
@export var max_height_diff := 1.0
## Ore needs the explorer to face it (aim direction); props on the ship do not.
@export var needs_facing := false
@export var facing_dot := 0.3
@export var enabled := true


func _ready() -> void:
	add_to_group("interactables")


func can_use_from(pos: Vector3, facing: Vector3) -> bool:
	# A disabled zone (Phase 2B: the planet you are not on) is not usable.
	if not enabled or not is_inside_tree() or not can_process():
		return false
	var d := global_position - pos
	if absf(d.y) > max_height_diff:
		return false
	var flat := Vector2(d.x, d.z)
	if flat.length() > range_m:
		return false
	if needs_facing and flat.length() > 0.35:
		var f := Vector2(facing.x, facing.z).normalized()
		if f.dot(flat.normalized()) < facing_dot:
			return false
	return true


func distance_from(pos: Vector3) -> float:
	return Vector2(global_position.x - pos.x, global_position.z - pos.z).length()
