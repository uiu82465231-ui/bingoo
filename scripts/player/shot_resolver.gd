class_name ShotResolver
extends RefCounted
## Hitscan resolution from real 3D collision shapes.
##
## A shot is a ray from the MuzzleSocket through the aim point, extended to the
## weapon range. The FIRST collider wins: a wall in front of an enemy takes the
## hit even if the camera can still see the enemy. A guard ray from the body
## centre to the muzzle stops shots from leaking through a wall the player is
## hugging (when the muzzle itself pokes through).

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const SHOT_MASK := LAYER_WORLD | LAYER_ENEMY


## Returns a Dictionary:
##   hit: bool, position: Vector3, normal: Vector3, collider: Object,
##   origin: Vector3, direction: Vector3, distance: float, end: Vector3
static func resolve(space: PhysicsDirectSpaceState3D, body_center: Vector3, muzzle: Vector3,
		target: Vector3, exclude: Array[RID], max_range := 30.0, mask := SHOT_MASK) -> Dictionary:
	var dir := target - muzzle
	if dir.length_squared() < 1e-6:
		dir = muzzle - body_center
		dir.y = 0.0
	if dir.length_squared() < 1e-6:
		dir = Vector3.FORWARD
	dir = dir.normalized()

	var result := {
		"hit": false,
		"position": muzzle + dir * max_range,
		"normal": Vector3.ZERO,
		"collider": null,
		"origin": muzzle,
		"direction": dir,
		"distance": max_range,
		"end": muzzle + dir * max_range,
		"guard_blocked": false,
	}

	# Guard: body centre -> muzzle.
	var guard := PhysicsRayQueryParameters3D.create(body_center, muzzle, mask, exclude)
	guard.hit_from_inside = false
	var g := space.intersect_ray(guard)
	if not g.is_empty():
		result.hit = true
		result.guard_blocked = true
		result.position = g.position
		result.normal = g.normal
		result.collider = g.collider
		result.distance = 0.0
		result.end = g.position
		return result

	var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * max_range, mask, exclude)
	var r := space.intersect_ray(query)
	if not r.is_empty():
		result.hit = true
		result.position = r.position
		result.normal = r.normal
		result.collider = r.collider
		result.distance = muzzle.distance_to(r.position)
		result.end = r.position
	return result


## True when the first thing the shot meets is in front of the aim target
## (used by the HUD reticle: clear vs blocked).
static func is_blocked_before(result: Dictionary, muzzle: Vector3, target: Vector3, tolerance := 0.35) -> bool:
	if not result.hit:
		return false
	var c = result.collider
	if c is Node and (c as Node).is_in_group("enemy"):
		return false
	return result.distance + tolerance < muzzle.distance_to(target)
