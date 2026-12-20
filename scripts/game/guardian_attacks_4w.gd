class_name GuardianAttacks4W
extends RefCounted
## Phase 4W-01B: Guardian attack rules with no nodes (unit-tested). Data: data/definitions/guardian_combat_4w.json.
##
## One shared attack lifecycle for Vespara, Kryolith and Neravoss (GuardianBoss drives it):
##   DORMANT (idle) -> AWAKENING (engage) -> COMBAT (select attack / reposition) -> TELEGRAPH -> ATTACKING (execute)
##   -> RECOVERING (weak point only after a heavy attack) -> COMBAT ... ; ENRAGED = phase transition; RESETTING = disengaged.
## Attacks are chosen from a fixed per-phase pattern with a cursor (deterministic: no random numbers), skipping entries whose
## range rule does not hold. Every attack is a list of shapes on the ground plane (Vector2 = world x, z). The same shape
## dictionary is drawn as the telegraph and used for the hit test, so what is marked is exactly what hurts.

const DATA_PATH := "res://data/definitions/guardian_combat_4w.json"
## Explorer radius is not used: the explorer is hit when its centre is inside the marked area (generous to the player).

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var txt := FileAccess.get_file_as_string(DATA_PATH)
		var parsed = JSON.parse_string(txt)
		_data = parsed if typeof(parsed) == TYPE_DICTIONARY else {"guardians": {}, "difficulty": {}}
	return _data


static func guardian(gid: String) -> Dictionary:
	return (data().get("guardians", {}) as Dictionary).get(gid, {})


static func attack_def(gid: String, aid: String) -> Dictionary:
	return (guardian(gid).get("attacks", {}) as Dictionary).get(aid, {})


static func attack_ids(gid: String) -> Array:
	return (guardian(gid).get("attacks", {}) as Dictionary).keys()


static func profile(difficulty: String) -> Dictionary:
	var d: Dictionary = data().get("difficulty", {})
	return d.get(difficulty, d.get("standard", {"telegraph_mult": 1.0, "recover_mult": 1.0, "gap_mult": 1.0, "turn_rate_mult": 1.0,
		"hazard_count_delta": 0, "hazard_duration_mult": 1.0, "damage_cap": 99, "heavy_damage_add": 0}))


static func pattern(gid: String, phase: int, config: Dictionary = {}) -> Array:
	var source := guardian(gid) if config.is_empty() else config
	var pats: Array = source.get("patterns", [])
	if pats.is_empty():
		return []
	return pats[clampi(phase - 1, 0, pats.size() - 1)]


static func gap_s(gid: String, phase: int, prof: Dictionary) -> float:
	var g: Array = guardian(gid).get("gap_s", [1.6])
	return float(g[clampi(phase - 1, 0, g.size() - 1)]) * float(prof.get("gap_mult", 1.0))


## Next attack: the first pattern entry from `cursor` whose range rule holds at `dist`. Returns {id, cursor} ("" = none in range).
static func pick_attack(gid: String, phase: int, cursor: int, dist: float, config: Dictionary = {}) -> Dictionary:
	var source := guardian(gid) if config.is_empty() else config
	var pat := pattern(gid, phase, source)
	var n := pat.size()
	for k in n:
		var idx := (cursor + k) % n
		var aid := String(pat[idx])
		var a: Dictionary = source.attacks.get(aid, {})
		if dist >= float(a.get("min_range", 0.0)) and dist <= float(a.get("max_range", 99.0)):
			return {"id": aid, "cursor": (idx + 1) % n}
	return {"id": "", "cursor": cursor}


static func telegraph_s(a: Dictionary, prof: Dictionary) -> float:
	return float(a.get("telegraph_s", 1.0)) * float(prof.get("telegraph_mult", 1.0))


static func recover_s(a: Dictionary, prof: Dictionary) -> float:
	return float(a.get("recover_s", 1.0)) * float(prof.get("recover_mult", 1.0))


static func turn_rate(a: Dictionary, prof: Dictionary) -> float:
	return deg_to_rad(float(a.get("turn_rate_deg", 0.0))) * float(prof.get("turn_rate_mult", 1.0))


## Damage of one hit in player HP (0 for a displacement-only attack). Heavy attacks get the Hardcore bonus; Explorer caps at 1.
static func damage_out(a: Dictionary, prof: Dictionary) -> int:
	var base := int(a.get("damage", 1))
	if base <= 0:
		return 0
	if bool(a.get("heavy", false)):
		base += int(prof.get("heavy_damage_add", 0))
	return maxi(1, mini(base, int(prof.get("damage_cap", 99))))


static func zone_count(a: Dictionary, phase: int, prof: Dictionary) -> int:
	var arr: Array = a.get("count", [1])
	var c := int(arr[clampi(phase - 1, 0, arr.size() - 1)]) + int(prof.get("hazard_count_delta", 0))
	return maxi(1, c)


# --- shapes -----------------------------------------------------------------------------------------------------------

static func circle(c: Vector2, r: float) -> Dictionary:
	return {"type": "circle", "c": c, "r": r}


static func ring(c: Vector2, r0: float, r1: float) -> Dictionary:
	return {"type": "ring", "c": c, "r0": r0, "r1": r1}


static func fan(c: Vector2, dir: Vector2, r: float, half_angle: float) -> Dictionary:
	return {"type": "fan", "c": c, "dir": dir.normalized(), "r": r, "half": half_angle}


## Lane from `o` along `dir`, `length` long and 2 x `hw` wide. It starts 0.6 m behind `o` (the Guardian's body).
static func rect(o: Vector2, dir: Vector2, length: float, hw: float) -> Dictionary:
	return {"type": "rect", "o": o, "dir": dir.normalized(), "len": length, "hw": hw}


static func contains(s: Dictionary, p: Vector2) -> bool:
	match String(s.get("type", "")):
		"circle":
			return p.distance_to(s.c) <= float(s.r)
		"ring":
			var d := p.distance_to(s.c)
			return d >= float(s.r0) and d <= float(s.r1)
		"fan":
			var v: Vector2 = p - s.c
			var d := v.length()
			if d > float(s.r):
				return false
			if d < 0.3:
				return true
			return absf(v.angle_to(s.dir)) <= float(s.half)
		"rect":
			var dir: Vector2 = s.dir
			var v: Vector2 = p - s.o
			var along := v.dot(dir)
			var across := absf(v.dot(Vector2(-dir.y, dir.x)))
			return along >= -0.6 and along <= float(s.len) and across <= float(s.hw)
	return false


## Rough area in m^2 (diagnostics and the "no full-arena attack" check).
static func area(s: Dictionary) -> float:
	match String(s.get("type", "")):
		"circle":
			return PI * float(s.r) * float(s.r)
		"ring":
			return PI * (float(s.r1) * float(s.r1) - float(s.r0) * float(s.r0))
		"fan":
			return float(s.half) * float(s.r) * float(s.r)
		"rect":
			return (float(s.len) + 0.6) * 2.0 * float(s.hw)
	return 0.0


## Turn `cur` toward `want` by at most `max_rad` (limited tracking before an attack commits).
static func rotate_toward(cur: Vector2, want: Vector2, max_rad: float) -> Vector2:
	if want.length_squared() < 1e-6:
		return cur
	if cur.length_squared() < 1e-6:
		return want.normalized()
	var a := cur.angle_to(want)
	return cur.rotated(clampf(a, -max_rad, max_rad)).normalized()


# --- placement and escape ---------------------------------------------------------------------------------------------

static func clamp_to_arena(p: Vector2, arena: Rect2, inset: float) -> Vector2:
	return Vector2(clampf(p.x, arena.position.x + inset, arena.end.x - inset), clampf(p.y, arena.position.y + inset, arena.end.y - inset))


## Deterministic zone centres: the first on the explorer, the others around it `spacing` apart, rotated by the attack
## sequence number. Zones are dropped from the end until a free point stays reachable within `reach` m (an escape route).
static func place_zones(player: Vector2, boss: Vector2, arena: Rect2, count: int, radius: float, spacing: float, seq: int, reach: float, grid := {}) -> Array:
	var pts: Array = [clamp_to_arena(player, arena, radius * 0.5)]
	var to_p := player - boss
	var base := atan2(to_p.y, to_p.x) + 0.9 * float(seq)
	var others := count - 1
	for i in others:
		var ang := base + TAU * float(i) / float(maxi(others, 1)) + 0.6
		var c := clamp_to_arena(player + Vector2(cos(ang), sin(ang)) * spacing, arena, radius * 0.5)
		if grid_free(grid, c):
			pts.append(c)
	while pts.size() > 1:
		var shapes: Array = []
		for c in pts:
			shapes.append(circle(c, radius))
		if escape_point(shapes, player, arena, reach, Vector2.ZERO, grid) != null:
			break
		pts.pop_back()
	return pts


## Nearest point within `reach` m of `from` that is inside the arena (0.8 m inset) and outside every shape; null if none.
## 24 directions x rings every 0.5 m. With a walkability grid (arena_grid) the point must be free and the straight way
## to it clear of walls / spires. Also used by the QA agent to "read" a telegraph and pick where to move.
static func escape_point(shapes: Array, from: Vector2, arena: Rect2, reach: float, prefer := Vector2.ZERO, grid := {}):
	var inner := arena.grow(-0.8)
	if inner.has_point(from) and not _inside_any(shapes, from):
		return from
	var r := 0.5
	while r <= reach + 1e-4:
		var best = null
		var best_score := INF
		for k in 24:
			var ang := TAU * float(k) / 24.0
			var p := from + Vector2(cos(ang), sin(ang)) * r
			if not inner.has_point(p) or _inside_any(shapes, p) or not path_free(grid, from, p):
				continue
			var score := 0.0
			if prefer.length_squared() > 0.0:
				score = -Vector2(cos(ang), sin(ang)).dot(prefer.normalized())
			if score < best_score:
				best_score = score
				best = p
		if best != null:
			return best
		r += 0.5
	return null


# --- walkability grid (built once per encounter by GuardianBoss from the arena's colliders) ----------------------------
# {"o": Vector2 (cell 0,0 centre), "s": step m, "c": cols, "r": rows, "solid": PackedByteArray}. An empty grid = all free.

static func make_grid(arena: Rect2, step: float) -> Dictionary:
	var cols := int(ceil(arena.size.x / step)) + 1
	var rows := int(ceil(arena.size.y / step)) + 1
	var solid := PackedByteArray()
	solid.resize(cols * rows)
	return {"o": arena.position, "s": step, "c": cols, "r": rows, "solid": solid}


static func grid_cell_pos(g: Dictionary, cx: int, cz: int) -> Vector2:
	return Vector2(g.o) + Vector2(cx, cz) * float(g.s)


## Packed arrays are copied on write when read out of a Dictionary, so the array is written back (bulk fills should
## build a local PackedByteArray and assign it once, as GuardianBoss.build_arena_grid does).
static func grid_set(g: Dictionary, cx: int, cz: int, v: bool) -> void:
	var sol: PackedByteArray = g.solid
	sol[cz * int(g.c) + cx] = 1 if v else 0
	g["solid"] = sol


static func grid_free(g: Dictionary, p: Vector2) -> bool:
	if g.is_empty():
		return true
	var q: Vector2 = (p - Vector2(g.o)) / float(g.s)
	var cx := int(round(q.x))
	var cz := int(round(q.y))
	if cx < 0 or cz < 0 or cx >= int(g.c) or cz >= int(g.r):
		return false
	return (g.solid as PackedByteArray)[cz * int(g.c) + cx] == 0


## The straight way a -> b is clear (sampled every 0.25 m).
static func path_free(g: Dictionary, a: Vector2, b: Vector2) -> bool:
	if g.is_empty():
		return true
	var d := a.distance_to(b)
	var n := maxi(1, int(ceil(d / 0.25)))
	for i in range(1, n + 1):
		if not grid_free(g, a.lerp(b, float(i) / float(n))):
			return false
	return true


## How far a lane from `o` along `dir` runs before a wall / spire or the arena edge (at most max_len, at least min_len).
## Lanes (charges, beams, currents) stop there, and the telegraph is drawn with the same length.
static func lane_length(g: Dictionary, o: Vector2, dir: Vector2, max_len: float, arena: Rect2, min_len := 1.5) -> float:
	var d := 0.5
	while d <= max_len + 1e-4:
		var p := o + dir * d
		if not arena.grow(0.3).has_point(p) or (not g.is_empty() and not grid_free(g, p)):
			return clampf(d - 0.25, minf(min_len, max_len), max_len)
		d += 0.25
	return max_len


static func free_fraction(g: Dictionary) -> float:
	if g.is_empty():
		return 1.0
	var sol: PackedByteArray = g.solid
	var n := 0
	for v in sol:
		if v == 0:
			n += 1
	return float(n) / float(maxi(1, sol.size()))


static func inside_any(shapes: Array, p: Vector2) -> bool:
	return _inside_any(shapes, p)


static func _inside_any(shapes: Array, p: Vector2) -> bool:
	for s in shapes:
		if contains(s, p):
			return true
	return false
