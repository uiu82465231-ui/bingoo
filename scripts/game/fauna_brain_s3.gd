class_name FaunaBrainS3
extends RefCounted
## Sprint 3 hostile / defensive alien fauna AI (no nodes, unit-testable). One brain per animal.
##
## The scene body (scripts/world/fauna_body_s3.gd) feeds it where the animal and the explorer are; the brain answers with a
## horizontal displacement for this physics step and a list of events (telegraph, hit, spit). Everything uses physics delta.
##
##   IDLE      wander near home; wake when the explorer is inside the aggro range (or the animal was provoked / alerted).
##   CHASE     close in (or keep range, for the spitter) and start a telegraph when in attack range and off cooldown.
##   TELEGRAPH the attack is announced and locked (floor ring / line in the scene), so a mover can dodge it.
##   STRIKE    lunge / charge motion (melee swings and spit bolts resolve at the end of the telegraph).
##   RECOVER   cooldown pause after the attack. RETREAT: leash or lost target, walk home, forget the fight.
##
## Sprint 2 rule: every distance and direction to the explorer uses WorldWrap.wrapped_delta, so an animal on one side of the
## planet seam hunts an explorer standing on the other side along the SHORT way round. `pos`, `target` and `home` may be any
## lattice images of the true positions; only differences between them matter.

enum S { IDLE, CHASE, TELEGRAPH, STRIKE, RECOVER, RETREAT }
const STATE_NAMES := ["IDLE", "CHASE", "TELEGRAPH", "STRIKE", "RECOVER", "RETREAT"]
const MAX_DY := 3.0              # the explorer must be on about the same level to be noticed
const STUCK_S := 3.0             # chasing without closing in for this long gives up

var def: Dictionary = {}
var attack: Dictionary = {}
var state: int = S.IDLE
var home := Vector3.ZERO
var provoked := false            # neutral fauna: only fights once hurt (or when a pack mate was)
var alert_left := 0.0            # a pack mate noticed the explorer: wake up from farther away
var cd := 0.0
var tele_left := 0.0
var strike_left := 0.0
var recover_left := 0.0
var retreat_left := 0.0
var lock_dir := Vector3.ZERO     # direction locked at the start of a telegraph
var lock_target := Vector3.ZERO  # explorer position (offset from the animal) locked at the start of a telegraph
var phase := 0.0
var attacks_made := 0
var hits_landed := 0

var _t := 0.0
var _struck := false
var _stuck_left := STUCK_S
var _best_gap := 1e9


func _init(p_def: Dictionary = {}, p_home := Vector3.ZERO, p_phase := 0.0) -> void:
	def = p_def
	attack = p_def.get("attack", {})
	home = p_home
	phase = p_phase


func state_name() -> String:
	return STATE_NAMES[state]


func is_hostile() -> bool:
	return String(def.get("temperament", "hostile")) == "hostile"


## The animal was hurt: a neutral animal turns on the attacker, a sleeping hostile one wakes up.
func provoke() -> void:
	provoked = true
	if state == S.IDLE or state == S.RETREAT:
		state = S.CHASE
		retreat_left = 0.0


## A pack mate saw the explorer.
func alert(seconds := 8.0) -> void:
	alert_left = maxf(alert_left, seconds)


func aggro_range(night: bool) -> float:
	var base := float(def.get("aggro_m", 0.0))
	var nt: Dictionary = def.get("night", {})
	if night:
		base *= float(nt.get("aggro_mult", 1.0))
	else:
		base *= float(nt.get("day_aggro_mult", 1.0))
	if alert_left > 0.0 and base > 0.0:
		base += float((def.get("pack", {}) as Dictionary).get("alert_m", 0.0)) if def.get("pack") is Dictionary else 0.0
	return base


func cooldown(night: bool) -> float:
	var c := float(attack.get("cooldown_s", 1.5))
	if night:
		c *= float((def.get("night", {}) as Dictionary).get("night_cooldown_mult", 1.0))
	return c


func damage(night: bool) -> int:
	if night and attack.has("night_damage"):
		return int(attack.night_damage)
	return int(attack.get("damage", 1))


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## One physics step. Returns {"move": Vector3 (displacement), "events": Array[Dictionary]}.
func think(delta: float, pos: Vector3, target: Vector3, target_ok: bool, night: bool) -> Dictionary:
	_t += delta
	cd = maxf(0.0, cd - delta)
	alert_left = maxf(0.0, alert_left - delta)
	var to_t := WorldWrap.wrapped_delta(pos, target)          # shortest way round the planet
	var to_home := WorldWrap.wrapped_delta(pos, home)
	var dist := flat(to_t).length()
	var dy := absf(to_t.y)
	var out := {"move": Vector3.ZERO, "events": []}
	var events: Array = out.events
	var spd := float(def.get("speed", 2.0))
	var chase := float(def.get("chase_speed", spd))
	var rng := float(attack.get("range", 1.5))
	var kind := String(attack.get("kind", "melee"))
	var aggro := aggro_range(night)
	var noticed: bool = target_ok and dy < MAX_DY and ((aggro > 0.0 and dist <= aggro) or (provoked and dist <= maxf(aggro, 16.0)))
	match state:
		S.IDLE:
			if noticed:
				state = S.CHASE
				_stuck_left = STUCK_S
				_best_gap = 1e9
			else:
				var wr := float(_wander_radius())
				var wander_to := Vector3(cos(_t * 0.4 + phase) * wr, 0.0, sin(_t * 0.31 + phase) * wr * 0.7)
				out.move = _toward(flat(to_home) + wander_to, spd * 0.45, delta, 0.1)
		S.CHASE:
			if not target_ok or flat(to_home).length() > float(def.get("leash_m", 16.0)) or (not provoked and dist > maxf(aggro, 1.0) * 1.8 and is_hostile()):
				_begin_retreat()
			else:
				var goal_gap := dist
				match kind:
					"spit":
						var keep := float(attack.get("keep_m", 6.0))
						if dist < keep * 0.6:
							out.move = _toward(-flat(to_t), chase, delta, 0.0)
						elif dist > float(attack.get("range", 9.0)) * 0.9:
							out.move = _toward(flat(to_t), chase, delta, 0.0)
					"charge":
						if dist > rng * 0.6:
							out.move = _toward(flat(to_t), chase, delta, rng * 0.55)
					"lunge":
						var reach := float(attack.get("lunge_m", 3.4)) + rng
						if dist > reach * 0.85:
							out.move = _toward(flat(to_t), chase, delta, reach * 0.8)
					_:
						out.move = _toward(flat(to_t), chase, delta, rng * 0.8)
				# stuck on something: stop chasing a target that does not get closer
				if goal_gap < _best_gap - 0.15:
					_best_gap = goal_gap
					_stuck_left = STUCK_S
				else:
					_stuck_left -= delta
					if _stuck_left <= 0.0 and dist > rng + 1.0:
						_begin_retreat()
				if state == S.CHASE and cd <= 0.0 and _in_attack_range(kind, dist, rng) and dy < 2.5:
					_begin_telegraph(events, to_t, kind, night)
		S.TELEGRAPH:
			tele_left -= delta
			if not target_ok:
				# the target went out of reach mid wind-up (boarded the ship, mounted a vehicle, downed): the attack fizzles, no bolt is fired
				state = S.RECOVER
				recover_left = float(attack.get("recover_s", 0.5))
				cd = cooldown(night)
			elif tele_left <= 0.0:
				_resolve_telegraph(events, to_t, dist, dy, target_ok, kind, night)
		S.STRIKE:
			strike_left -= delta
			var step := _strike_speed(kind) * delta
			out.move = lock_dir * step
			if not _struck and target_ok and dy < 2.5:
				var hit_r := float(attack.get("hit_m", 1.2)) if kind == "charge" else 1.2
				if _point_seg_dist(flat(to_t), Vector3.ZERO, lock_dir * step) <= hit_r:
					_struck = true
					_hit(events, to_t, night)
			if strike_left <= 0.0:
				state = S.RECOVER
				recover_left = float(attack.get("recover_s", 0.6))
				cd = cooldown(night)
		S.RECOVER:
			recover_left -= delta
			if recover_left <= 0.0:
				state = S.CHASE if (target_ok and (noticed or provoked)) else S.IDLE
				_stuck_left = STUCK_S
				_best_gap = 1e9
		S.RETREAT:
			retreat_left -= delta
			out.move = _toward(flat(to_home), spd * 1.2, delta, 0.2)
			if retreat_left <= 0.0 or flat(to_home).length() < 0.5:
				state = S.IDLE
				provoked = false
	return out


func _wander_radius() -> float:
	return 2.2


func _in_attack_range(kind: String, dist: float, rng: float) -> bool:
	match kind:
		"spit":
			return dist <= rng
		"charge":
			return dist <= rng and dist >= 2.5
		"lunge":
			return dist <= float(attack.get("lunge_m", 3.4)) + rng * 0.6
		_:
			return dist <= rng + 0.3


func _begin_retreat() -> void:
	state = S.RETREAT
	retreat_left = 3.5


func _begin_telegraph(events: Array, to_t: Vector3, kind: String, night: bool) -> void:
	state = S.TELEGRAPH
	tele_left = float(attack.get("telegraph_s", 0.5))
	if night:
		tele_left *= 0.9
	lock_dir = flat(to_t).normalized() if flat(to_t).length() > 0.01 else Vector3.FORWARD
	lock_target = flat(to_t)
	_struck = false
	events.append({"kind": "telegraph", "attack": kind, "dir": lock_dir, "duration": tele_left,
		"range": float(attack.get("range", 1.5)), "lock": lock_target})


func _resolve_telegraph(events: Array, to_t: Vector3, dist: float, dy: float, target_ok: bool,
		kind: String, night: bool) -> void:
	attacks_made += 1
	match kind:
		"spit":
			events.append({"kind": "spit", "dir": lock_dir, "speed": float(attack.get("bolt_speed", 8.0)),
				"life": float(attack.get("bolt_life_s", 1.7)), "radius": float(attack.get("bolt_radius", 0.55)),
				"damage": damage(night), "knockback": float(attack.get("knockback", 2.0))})
			state = S.RECOVER
			recover_left = float(attack.get("recover_s", 0.5))
			cd = cooldown(night)
		"lunge":
			state = S.STRIKE
			strike_left = float(attack.get("lunge_s", 0.22))
			_struck = false
			events.append({"kind": "strike", "attack": kind})
		"charge":
			state = S.STRIKE
			strike_left = float(attack.get("charge_s", 0.65))
			_struck = false
			events.append({"kind": "strike", "attack": kind})
		_:
			var reach := float(attack.get("range", 1.5)) + 0.4
			if target_ok and dist <= reach and dy < 2.5:
				_hit(events, to_t, night)
			state = S.RECOVER
			recover_left = float(attack.get("recover_s", 0.5))
			cd = cooldown(night)


func _strike_speed(kind: String) -> float:
	if kind == "charge":
		return float(attack.get("charge_speed", 9.0))
	return float(attack.get("lunge_m", 3.4)) / maxf(0.05, float(attack.get("lunge_s", 0.22)))


func _hit(events: Array, to_t: Vector3, night: bool) -> void:
	hits_landed += 1
	var dir := flat(to_t).normalized() if flat(to_t).length() > 0.01 else lock_dir
	events.append({"kind": "hit", "damage": damage(night), "dir": dir, "knockback": float(attack.get("knockback", 3.0))})


## Displacement toward `goal` (a vector from the animal), at most `spd * delta`, stopping `stop_at` short of it.
static func _toward(goal: Vector3, spd: float, delta: float, stop_at: float) -> Vector3:
	var g := flat(goal)
	var d := g.length()
	if d <= stop_at or d < 0.001:
		return Vector3.ZERO
	return g / d * minf(d - stop_at, spd * delta)


static func _point_seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := 0.0 if l2 < 0.000001 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
