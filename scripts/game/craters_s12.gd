class_name CratersS12
extends RefCounted
## Sprint 12B 3D impact craters of the Crater Plains (rules only, no scene nodes).
##
## Every full, off-road Crater Plains chunk gets 1..2 craters in three sizes (rim crest diameter ~3.5 / 6 / 9 m). A crater is
## a raised faceted regolith rim ring (walkable slopes < 33 deg) round a recessed dusty floor, sometimes with a central
## crystal or basalt shard. Craters are planned first in a Crater Plains chunk (FrontierState then keeps the chunk's ore node,
## rocks and outcrops off the rim band; they may sit on the flat floor), clear of the road, settlement and dungeon-gate
## clearings and the chunk edges. The whole disc (out to `outer`) is a keep-out for the S5 scatter, 4T features, the S10
## waystone and Build Mode.

const SALT := 12301
## id, rim crest radius, outer foot radius, floor radius, rim height (m).
const SIZES := [
	{"id": "small", "crest": 1.75, "outer": 2.6, "floor": 1.0, "rim_h": 0.42},
	{"id": "medium", "crest": 3.0, "outer": 4.2, "floor": 1.9, "rim_h": 0.66},
	{"id": "large", "crest": 4.5, "outer": 6.0, "floor": 3.0, "rim_h": 0.9},
]
const CLEAR_M := 0.9            # gap between a crater foot and any legacy content
const EDGE_M := 0.3             # gap between a crater foot and the chunk edge
const SHARD_R := 0.38           # central shard collider radius
const FLOOR_KEEP_M := 0.75      # legacy content may stay on the crater floor this far inside the inner wall foot
const MAX_SLOPE_DEG := 33.0     # rim slopes stay walkable (explorer floor_max_angle is 46 deg)


static func size_def(size: int) -> Dictionary:
	return SIZES[clampi(size, 0, SIZES.size() - 1)]


static func outer_r(cr: Dictionary) -> float:
	return float(size_def(int(cr.size)).outer)


## Steepest rim slope of a size (degrees): inner wall and outer flank.
static func max_slope_deg(size: int) -> float:
	var d := size_def(size)
	var inner := atan2(float(d.rim_h), float(d.crest) - float(d.floor))
	var outer := atan2(float(d.rim_h), float(d.outer) - float(d.crest))
	return rad_to_deg(maxf(inner, outer))


## Craters of a chunk spec (pass the spec fields computed so far). [{id, c: Vector2, size, yaw, shard: "" | crystal | basalt}].
static func plan(cx: int, cz: int, s: int, rect: Rect2, has_road: bool, is_partial: bool, blockers: Array) -> Array:
	var out: Array = []
	if has_road or is_partial:
		return out
	var count := 1 + absi(FrontierState._hash_i(cx, cz, s, SALT)) % 2
	for i in count:
		var roll := absi(FrontierState._hash_i(cx + i, cz, s, SALT + 1)) % 100
		var size := 2 if roll < 30 else (1 if roll < 65 else 0)
		if i > 0:
			size = mini(size, 1)
		var placed := false
		for attempt in 12:
			var d := size_def(size)
			var outer := float(d.outer)
			var inner := rect.grow(-(outer + EDGE_M))
			if inner.size.x <= 0.0 or inner.size.y <= 0.0:
				break
			var u := FrontierState._hash_f(cx * 3 + i, cz * 7 + attempt, s, SALT + 10 + attempt)
			var v := FrontierState._hash_f(cx * 5 + attempt, cz * 3 + i, s, SALT + 40 + attempt)
			var c := Vector2(snappedf(inner.position.x + u * inner.size.x, 0.1), snappedf(inner.position.y + v * inner.size.y, 0.1))
			if not inner.has_point(c):
				continue
			if _clear(c, d, blockers, out):
				var sr := absi(FrontierState._hash_i(cx + i, cz + attempt, s, SALT + 70)) % 100
				for b in blockers:
					if c.distance_to(b) < SHARD_R + 1.0:
						sr = 99   # a legacy node already sits in the middle of the floor: no shard
				out.append({"id": "cr_%d_%d_%d" % [cx, cz, i], "c": c, "size": size,
					"yaw": snappedf(FrontierState._hash_f(cx + i, cz, s, SALT + 71) * TAU, 0.01),
					"shard": "crystal" if sr < 35 else ("basalt" if sr < 60 else "")})
				placed = true
				break
			if attempt == 5 and size > 0:
				size -= 1   # a crowded chunk falls back to a smaller crater
		if not placed:
			continue
	return out


## Legacy content may stand on the flat crater floor (well inside the inner wall), never on the rim band.
static func _clear(c: Vector2, d: Dictionary, blockers: Array, taken: Array) -> bool:
	var outer := float(d.outer)
	var bb := Rect2(c - Vector2(outer, outer), Vector2(outer, outer) * 2.0)
	if FrontierState.overlaps_civ_clearing(bb):
		return false
	for b in blockers:
		var dist := c.distance_to(b)
		if dist < outer + CLEAR_M and dist > float(d.floor) - FLOOR_KEEP_M:
			return false
	for t in taken:
		if c.distance_to(t.c) < outer + outer_r(t) + 1.2:
			return false
	return true


## True when `p` is on the crater rim band (from just inside the floor edge out to the foot, + margin).
static func on_rim(p: Vector2, spec: Dictionary, margin := 0.0) -> bool:
	return on_rim_list(p, spec.get("craters", []), margin)


static func on_rim_list(p: Vector2, craters: Array, margin := 0.0) -> bool:
	for cr in craters:
		var dist := p.distance_to(cr.c)
		var d := size_def(int(cr.size))
		if dist < float(d.outer) + margin and dist > float(d.floor) - FLOOR_KEEP_M - margin:
			return true
	return false


## True when `p` is within `margin` metres of any crater disc of the spec.
static func in_crater(p: Vector2, spec: Dictionary, margin := 0.0) -> bool:
	for cr in spec.get("craters", []):
		if p.distance_to(cr.c) < outer_r(cr) + margin:
			return true
	return false
