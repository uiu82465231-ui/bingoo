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


const CONTAINER_PARENTS := [
	"Level", "Ship", "Shortcut", "ForestCamp", "ForestRoute", "Quarry",
	"Cave", "LuminousCavernLayer", "SporeMoon", "FieldMarkers", "Ores", "Blockers",
]


func _ready() -> void:
	add_to_group("interactables")


func can_use_from(pos: Vector3, facing: Vector3) -> bool:
	# A disabled zone (Phase 2B: the planet you are not on) is not usable.
	if not enabled or not is_inside_tree() or is_queued_for_deletion() or not can_process():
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
	return has_line_of_sight_from(pos)


## Phase 4W-05A: bounded world-layer line-of-sight reachability check.
## Only called after cheap range/height/facing checks succeed. Blocks interaction through
## solid layer-1 walls while never letting the explorer, decorative sprites, or the target's
## own collider block a valid interaction.
func has_line_of_sight_from(pos: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var w3d := get_world_3d()
	if w3d == null:
		return true
	var space := w3d.direct_space_state
	if space == null:
		return true
	var target_pos := global_position
	var flat_dist := Vector2(target_pos.x - pos.x, target_pos.z - pos.z).length()
	if flat_dist < 0.15:
		return true
	var from := Vector3(pos.x, pos.y + 0.65, pos.z)
	var to_y := (pos.y + 0.65) if absf(target_pos.y - pos.y) <= 0.7 else (target_pos.y + 0.45)
	var to := Vector3(target_pos.x, to_y, target_pos.z)
	var q := PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, _los_exclude_rids())
	q.collide_with_areas = false
	q.hit_from_inside = false
	return space.intersect_ray(q).is_empty()


func _los_exclude_rids() -> Array[RID]:
	var exclude: Array[RID] = []
	var tree := get_tree()
	if tree != null:
		var p := tree.get_first_node_in_group("player")
		if p is CollisionObject3D:
			exclude.append((p as CollisionObject3D).get_rid())
	for ch in get_children():
		if ch is CollisionObject3D:
			exclude.append((ch as CollisionObject3D).get_rid())
	var par := get_parent()
	if par is CollisionObject3D:
		exclude.append((par as CollisionObject3D).get_rid())
	elif par is Node3D and _is_single_prop_parent(par):
		var col_child := _single_prop_collider(par)
		if col_child != null:
			exclude.append(col_child.get_rid())
	return exclude


func _is_single_prop_parent(par: Node) -> bool:
	var pname := String(par.name)
	if pname in CONTAINER_PARENTS or pname.begins_with("Dungeon") or pname.begins_with("Settlement"):
		return false
	if par.get_node_or_null("Player") != null or par.get_node_or_null("Level") != null:
		return false
	return true


func _single_prop_collider(par: Node) -> CollisionObject3D:
	var found: CollisionObject3D = null
	for ch in par.get_children():
		if ch is CollisionObject3D:
			if found != null:
				return null
			found = ch as CollisionObject3D
	if found == null:
		return null
	var df := Vector2(found.global_position.x - global_position.x, found.global_position.z - global_position.z).length()
	return found if df <= 1.5 else null


func distance_from(pos: Vector3) -> float:
	return Vector2(global_position.x - pos.x, global_position.z - pos.z).length()
