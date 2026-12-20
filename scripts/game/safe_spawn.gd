class_name SafeSpawn
extends RefCounted
## Pure-rules + physics-verified randomized safe spawn selector for New World.
## Ensures the Explorer always starts on solid dry ground, clear of water,
## thorns, ship walls, ores, rocks, and trees with >= MIN_CLEARANCE_M walkable radius.

const MIN_CLEARANCE_M := 2.0
const FALLBACK_SPAWN := Vector3(0.0, 0.0, 9.5)

## Playable dry landing clearing bounds for initial spawn.
const SAFE_RECTS := [
	Rect2(-7.2, 4.8, 15.2, 12.2),
]

## Exclusion zones (ship footprint, river, pond, ridge, camp, walls, thorns, enemy patrol).
const EXCLUDE_RECTS := [
	Rect2(-4.6, 11.8, 9.2, 7.2),    # Ship deck, walls & ramp apron
	Rect2(-15.5, 2.5, 6.5, 12.0),   # River & Glade water + margin
	Rect2(9.0, -8.0, 9.0, 14.0),    # Pond + margin
	Rect2(-7.0, -7.5, 20.0, 13.0),  # Central Ridge + margin
	Rect2(7.5, 5.0, 13.5, 14.5),    # Relay Camp & SE Forest + margin
	Rect2(-22.0, -16.0, 14.5, 36.0),# West Forest walls & glade
	Rect2(3.5, -10.5, 9.5, 5.5),    # Enemy patrol clearing
]

## Fixed props / interactables / ores in the landing clearing that need >= 2.0 m clearance.
const AVOID_POINTS := [
	Vector2(-5.2, 13.6),   # CrateW
	Vector2(5.0, 14.4),    # CrateE
	Vector2(-5.6, 8.6),    # cyan_landing_a
	Vector2(6.4, 9.2),     # cyan_landing_b
	Vector2(18.6, -0.9),   # cyan_detour_a
	Vector2(-1.6, -10.2),  # violet_field_a
	Vector2(1.8, -10.6),   # violet_field_b
	Vector2(-4.6, 6.2),    # GiantTreeWestTrail
	Vector2(4.8, 2.0),     # GiantTreeEastTrail
	Vector2(-3.0, 7.2),    # RoverBay
	Vector2(1.6, 7.6),     # DroneCradle
	Vector2(-7.4, 8.2),    # GiantRootA
	Vector2(8.4, 7.6),     # GiantRootB
	Vector2(17.75, 1.5),   # ThornsSouth
	Vector2(17.75, -3.3),  # ThornsMid
	Vector2(13.2, -7.5),   # ThornsNorth
]


## Parses user seed input into a positive 31-bit integer. Blank text picks a random seed.
static func parse_seed(seed_text: String) -> int:
	var s := seed_text.strip_edges()
	if s.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		return clampi(int(rng.randi() & 0x7fffffff), 1, 2147483646)
	if s.is_valid_int():
		var v := absi(int(s))
		return clampi(v if v > 0 else 4201, 1, 2147483646)
	var h: int = 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ int(b)) * 16777619) & 0x7fffffff
	return clampi(h if h > 0 else 4201, 1, 2147483646)


static func is_geometrically_safe(p: Vector2) -> bool:
	var in_safe := false
	for r: Rect2 in SAFE_RECTS:
		if r.has_point(p):
			in_safe = true
			break
	if not in_safe:
		return false
	for ex: Rect2 in EXCLUDE_RECTS:
		if ex.has_point(p):
			return false
	for pt: Vector2 in AVOID_POINTS:
		if p.distance_to(pt) < MIN_CLEARANCE_M:
			return false
	return true


static func _clear_of_thorns_and_extra(p: Vector2, thorns: Array, extra_avoid: Array) -> bool:
	for th in thorns:
		if th is ThornPatch:
			var tp := th as ThornPatch
			var c := Vector2(tp.global_position.x, tp.global_position.z)
			var half := Vector2(tp.size.x * 0.5 + MIN_CLEARANCE_M, tp.size.z * 0.5 + MIN_CLEARANCE_M)
			if absf(p.x - c.x) <= half.x and absf(p.y - c.y) <= half.y:
				return false
		elif th is Rect2:
			if (th as Rect2).grow(MIN_CLEARANCE_M).has_point(p):
				return false
	for ea in extra_avoid:
		var ep := Vector2(ea.x, ea.z) if ea is Vector3 else (ea as Vector2)
		if p.distance_to(ep) < MIN_CLEARANCE_M:
			return false
	return true


static func _physics_clear(world_3d: World3D, x: float, z: float) -> Variant:
	var space := world_3d.direct_space_state
	if space == null:
		return 0.0
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 5.0, z), Vector3(x, -2.0, z), 1)
	ray.collide_with_areas = false
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return null
	var n: Vector3 = hit.normal
	var gy: float = float((hit.position as Vector3).y)
	if n.y < 0.8 or absf(gy) > 0.15:
		return null
	for off: Vector2 in [Vector2(1.5, 0.0), Vector2(-1.5, 0.0), Vector2(0.0, 1.5), Vector2(0.0, -1.5)]:
		var p_ray := PhysicsRayQueryParameters3D.create(Vector3(x + off.x, 5.0, z + off.y), Vector3(x + off.x, -2.0, z + off.y), 1)
		p_ray.collide_with_areas = false
		var p_hit := space.intersect_ray(p_ray)
		if p_hit.is_empty() or (p_hit.normal as Vector3).y < 0.75 or absf(float((p_hit.position as Vector3).y) - gy) > 0.18:
			return null
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = MIN_CLEARANCE_M
	cyl.height = 1.6
	q.shape = cyl
	q.collision_mask = 1
	q.collide_with_areas = false
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, gy + 0.95, z))
	if not space.intersect_shape(q, 1).is_empty():
		return null
	return gy


## Picks a deterministic safe spawn coordinate derived from `world_seed`.
static func pick_safe_spawn(world_seed: int, world_3d: World3D = null, thorns: Array = [], extra_avoid: Array = []) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(1, world_seed)
	var base_r: Rect2 = SAFE_RECTS[0]
	for _i in 180:
		var x := snappedf(rng.randf_range(base_r.position.x, base_r.end.x), 0.05)
		var z := snappedf(rng.randf_range(base_r.position.y, base_r.end.y), 0.05)
		var p2 := Vector2(x, z)
		if not is_geometrically_safe(p2):
			continue
		if not _clear_of_thorns_and_extra(p2, thorns, extra_avoid):
			continue
		if world_3d != null:
			var gy: Variant = _physics_clear(world_3d, x, z)
			if gy == null:
				continue
			return Vector3(x, float(gy), z)
		return Vector3(x, 0.0, z)
	# Deterministic shuffled grid fallback
	var grid: Array[Vector2] = []
	var gx := -6.5
	while gx <= 7.0:
		var gz := 5.0
		while gz <= 16.5:
			grid.append(Vector2(snappedf(gx, 0.05), snappedf(gz, 0.05)))
			gz += 0.6
		gx += 0.6
	for idx in range(grid.size() - 1, 0, -1):
		var sw := rng.randi_range(0, idx)
		var tmp := grid[idx]
		grid[idx] = grid[sw]
		grid[sw] = tmp
	for p2 in grid:
		if not is_geometrically_safe(p2):
			continue
		if not _clear_of_thorns_and_extra(p2, thorns, extra_avoid):
			continue
		if world_3d != null:
			var gy2: Variant = _physics_clear(world_3d, p2.x, p2.y)
			if gy2 == null:
				continue
			return Vector3(p2.x, float(gy2), p2.y)
		return Vector3(p2.x, 0.0, p2.y)
	return FALLBACK_SPAWN
