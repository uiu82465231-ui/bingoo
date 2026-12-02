class_name AimResolver
extends RefCounted
## Turns a screen position into a 3D aim point using a camera ray against the
## real level geometry (floor, ramp, platform, walls, enemies, bosses).
##
## - Enemy / GuardianBoss: clicking any visible part of its 3D collider selects
##   "enemy" reliably without slipping through onto the ground behind it.
## - Floor-like surface (normal.y > FLOOR_NORMAL_Y): aim point is lifted by
##   aim_height above the surface, so shots fly at chest height on that level.
## - Wall-like surface: aim point is the hit itself.
## - No hit: fall back to a horizontal plane at fallback_height.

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
	var end_pt := origin + normal * ray_length
	var q_world := PhysicsRayQueryParameters3D.create(origin, end_pt, AIM_MASK, exclude)
	var r := space.intersect_ray(q_world)

	# Also check an enemy-only ray so clicking an enemy/boss body never slips past to a floor/edge behind it
	# unless a solid wall/cliff is strictly closer along the camera ray.
	var q_enemy := PhysicsRayQueryParameters3D.create(origin, end_pt, ShotResolver.LAYER_ENEMY, exclude)
	var re := space.intersect_ray(q_enemy)
	if not re.is_empty():
		var ec = re.collider
		var enemy_alive: bool = ec is Node3D and (ec as Node).is_in_group("enemy") and (ec as Node3D).visible
		if enemy_alive:
			var d_enemy := origin.distance_to(re.position)
			var occluded_by_wall := false
			if not r.is_empty() and r.collider != ec:
				var d_world := origin.distance_to(r.position)
				var is_wall: bool = r.normal.y <= FLOOR_NORMAL_Y
				if is_wall and d_world + 0.15 < d_enemy:
					occluded_by_wall = true
			if not occluded_by_wall:
				out.valid = true
				out.kind = "enemy"
				out.surface = re.position
				out.normal = re.normal
				out.collider = ec
				out.point = ec.aim_center() if ec.has_method("aim_center") else (re.position)
				return out

	if not r.is_empty():
		out.valid = true
		out.surface = r.position
		out.normal = r.normal
		out.collider = r.collider
		var c = r.collider
		if c is Node and (c as Node).is_in_group("enemy"):
			out.kind = "enemy"
			out.point = c.aim_center() if c.has_method("aim_center") else r.position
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
