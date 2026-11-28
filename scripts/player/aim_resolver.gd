class_name AimResolver
extends RefCounted
## Turns a screen position into a 3D aim point using a camera ray against the
## real level geometry (floor, ramp, platform, walls, enemies).
##
## - Floor-like surface (normal.y > FLOOR_NORMAL_Y): aim point is lifted by
##   aim_height above the surface, so shots fly at chest height on that level
##   (works on the upper platform, the ramp and the lower floor alike).
## - Wall-like surface: aim point is the hit itself.
## - Enemy: aim point is the hit on its collider.
## - No hit: fall back to a horizontal plane at fallback_height. If that fails
##   too, `valid` is false and the caller keeps its previous facing.

const FLOOR_NORMAL_Y := 0.6
const AIM_MASK := ShotResolver.LAYER_WORLD | ShotResolver.LAYER_ENEMY


static func from_camera(camera: Camera3D, screen_pos: Vector2, space: PhysicsDirectSpaceState3D,
		exclude: Array[RID], aim_height: float, fallback_height: float, ray_length := 300.0) -> Dictionary:
	var origin := camera.project_ray_origin(screen_pos)
	var normal := camera.project_ray_normal(screen_pos)
	return from_ray(origin, normal, space, exclude, aim_height, fallback_height, ray_length)


static func from_ray(origin: Vector3, normal: Vector3, space: PhysicsDirectSpaceState3D,
		exclude: Array[RID], aim_height: float, fallback_height: float, ray_length := 300.0) -> Dictionary:
	var out := {
		"valid": false,
		"point": Vector3.ZERO,
		"surface": Vector3.ZERO,
		"normal": Vector3.UP,
		"collider": null,
		"kind": "none",
	}
	var q := PhysicsRayQueryParameters3D.create(origin, origin + normal * ray_length, AIM_MASK, exclude)
	var r := space.intersect_ray(q)
	if not r.is_empty():
		out.valid = true
		out.surface = r.position
		out.normal = r.normal
		out.collider = r.collider
		var c = r.collider
		if c is Node and (c as Node).is_in_group("enemy"):
			out.kind = "enemy"
			out.point = r.position
		elif r.normal.y > FLOOR_NORMAL_Y:
			out.kind = "floor"
			out.point = r.position + Vector3.UP * aim_height
		else:
			out.kind = "wall"
			out.point = r.position
		return out

	var plane := Plane(Vector3.UP, fallback_height)
	var p = plane.intersects_ray(origin, normal)
	if p != null:
		out.valid = true
		out.kind = "plane"
		out.surface = p
		out.point = p + Vector3.UP * aim_height
	return out
