class_name ClimbRulesS6
extends RefCounted
## Sprint 6 freeform climbing rules (no nodes, integer milli-stamina and integer-ms timers). The scene (PlayerController) probes the
## physics and asks these rules: is this surface a climbable cliff, may a climb start, how much stamina a step costs, when to let go.
## Climbing is on steep Layer-1 faces of climbable scenery (group "climbable": cliffs, ridges, terraced hills, stone arches, cave
## mountains, outcrops, boulders) with a top between MIN_WALL_H and MAX_WALL_H above the feet. The fixed Phase 3 route climbs
## (PlayerController.start_climb) are separate and unchanged.

const STAMINA_MAX := 100000          # milli-stamina
const START_MIN := 20000             # needed to grab a wall
const DRAIN_HOLD_PER_S := 6000       # hanging still
const DRAIN_MOVE_PER_S := 15000      # climbing
const REGEN_PER_S := 30000           # on the ground
const MAX_NORMAL_Y := 0.55           # steeper than this (|normal.y| < 0.55) is a wall
const FLOOR_NORMAL_Y := 0.7          # a ledge top must be at least this flat
const MIN_WALL_H := 0.9
const MAX_WALL_H := 9.0
const CLIMB_SPEED := 1.7             # m/s up / down
const SIDE_SPEED := 1.25             # m/s along the face
const IDLE_LET_GO_MS := 600          # no climb input and no climb key for this long: let go

var stamina := STAMINA_MAX
var idle_ms := 0
var climbs := 0                      # climbs started (diagnostics)
var mantles := 0                     # ledges topped out


static func is_wall_normal(n: Vector3) -> bool:
	return absf(n.y) < MAX_NORMAL_Y


static func is_floor_normal(n: Vector3) -> bool:
	return n.y >= FLOOR_NORMAL_Y


## A face the explorer may grab: steep, climbable scenery, with a reachable top.
static func is_climbable(n: Vector3, climbable: bool, wall_h: float) -> bool:
	return climbable and is_wall_normal(n) and wall_h >= MIN_WALL_H and wall_h <= MAX_WALL_H


## {ok, reason}: may a climb start now. ctx bools: on_floor, modal, down, locked, vehicle, remote, swimming, fixed_climb.
func can_start(ctx: Dictionary) -> Dictionary:
	for k in ["modal", "down", "locked", "vehicle", "remote", "swimming", "fixed_climb"]:
		if bool(ctx.get(k, false)):
			return {"ok": false, "reason": "busy"}
	if stamina < START_MIN:
		return {"ok": false, "reason": "Too tired to climb"}
	return {"ok": true, "reason": ""}


func on_start() -> void:
	idle_ms = 0
	climbs += 1


## Stamina for one climbing step. `moving` = climbing input this step; `holding` = climb key held. Returns true to keep climbing.
func step(dt_ms: int, moving: bool, holding: bool) -> bool:
	if dt_ms <= 0:
		return stamina > 0
	var per_s := DRAIN_MOVE_PER_S if moving else DRAIN_HOLD_PER_S
	stamina = maxi(0, stamina - _scaled(per_s, dt_ms))
	if moving or holding:
		idle_ms = 0
	else:
		idle_ms += dt_ms
	return stamina > 0 and idle_ms < IDLE_LET_GO_MS


## Regeneration on the ground (walking, standing).
func rest(dt_ms: int) -> void:
	if dt_ms > 0 and stamina < STAMINA_MAX:
		stamina = mini(STAMINA_MAX, stamina + _scaled(REGEN_PER_S, dt_ms))


func on_mantle() -> void:
	mantles += 1


func stamina_pct() -> int:
	@warning_ignore("integer_division")
	var pct := stamina * 100 / STAMINA_MAX
	return pct


static func _scaled(per_s: int, dt_ms: int) -> int:
	@warning_ignore("integer_division")
	var v := per_s * dt_ms / 1000
	return maxi(1, v)
