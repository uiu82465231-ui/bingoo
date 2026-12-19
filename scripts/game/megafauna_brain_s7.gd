class_name MegafaunaBrainS7
extends RefCounted
## Sprint 7 megafauna AI (no nodes, integer-ms timers, canonical coordinates measured with WorldWrap.wrapped_delta so a chase or a
## slam works across the planet seam). One brain per Canopy Titan / Basalt Behemoth (the Sky Leviathan only follows `sky_offset`).
##
## Canopy Titan: wanders slowly around its home and sheds a glowing pod every pod_ms; peaceful until damaged, then (provoked) it
## closes in and answers with a telegraphed heavy stomp; it calms down after calm_ms without being hit or when the explorer is out
## of reach, and walks home. Basalt Behemoth: hostile inside aggro_m; telegraphed Ground-Slam Shockwave (expanding ring, damage +
## knockback inside the radius) at close range, a telegraphed charge lunge at mid range; cooldowns, leash and retreat home.
## `target_ok` false (aboard the ship, in a vehicle, downed, AI off) means no aggro and any wind-up fizzles; a blocking modal freezes
## the body (no think at all). events: footstep, shed_pod, telegraph {attack, radius, duration_ms, at}, hit {damage, knockback (Vector3)},
## charge_start, fizzle, calm, defeated.
## Sprint 8 (species with a "lure" entry, the Basalt Behemoth): while it is not chasing the explorer, a bait (`bait` = {id, pos}
## canonical) within lure range makes it roar (LURED, telegraph "lure") and then charge the bait (CHARGE_BAIT, straight line, wrapped).
## It eats the bait on arrival (bait_reached {id}) or gives up after max_ms (lure_timeout). A Sealed Basalt Monolith (`obstacles` =
## [{key, pos}] canonical) within monolith_hit_m of its charge path stops it: monolith_hit {key}, then it recovers.

enum S { IDLE, CHASE, TELEGRAPH, CHARGE, RECOVER, RETREAT, DEAD, LURED, CHARGE_BAIT }

var sid := ""
var def: Dictionary = {}
var home := Vector3.ZERO
var hp := 0
var max_hp := 0
var state := S.IDLE
var provoked := false
var t_ms := 0
var cd_ms := 0              # slam cooldown
var charge_cd_ms := 0
var tele_ms := 0
var tele_attack := ""
var recover_ms := 0
var charge_ms := 0
var calm_ms := 0            # since the last hit (provoked titan)
var pod_ms := 0
var step_ms := 0
var lock_dir := Vector3.FORWARD
var lock_at := Vector3.ZERO
var phase := 0.0
var attacks := 0
var _struck := false
var bait: Dictionary = {}         # Sprint 8: {id, pos} the scene offers (nearest bait in range), {} = none
var obstacles: Array = []         # Sprint 8: [{key, pos}] intact monoliths near the giant (canonical)
var lure_id := -1
var lure_ms := 0
var lures := 0
var monoliths_hit := 0


func _init(p_sid := "", p_home := Vector3.ZERO, p_phase := 0.0) -> void:
	sid = p_sid
	def = MegafaunaS7.def(p_sid)
	home = p_home
	max_hp = int(def.get("hp", 0))
	hp = max_hp
	phase = p_phase
	pod_ms = int(def.get("pod_ms", 0))


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func is_hostile() -> bool:
	return String(def.get("temperament", "")) == "hostile" or provoked


func state_name() -> String:
	return S.keys()[state]


func is_dead() -> bool:
	return state == S.DEAD


## Damage from the explorer. Provokes (a peaceful titan turns on its attacker). {defeated}.
func damage(amount: int) -> Dictionary:
	if state == S.DEAD or amount <= 0 or max_hp <= 0:
		return {"defeated": false, "hp": hp}
	hp = maxi(0, hp - amount)
	provoked = true
	calm_ms = 0
	if hp == 0:
		state = S.DEAD
		return {"defeated": true, "hp": 0}
	if state == S.IDLE or state == S.RETREAT:
		state = S.CHASE
	return {"defeated": false, "hp": hp}


static func _scaled(speed: float, dt_ms: int) -> float:
	return speed * float(dt_ms) / 1000.0


static func _toward(dir: Vector3, dist: float, step: float, stop_at: float) -> Vector3:
	if dist <= stop_at or dist < 0.001:
		return Vector3.ZERO
	return dir / dist * minf(dist - stop_at, step)


## One step. pos / target canonical. Returns {move: Vector3 displacement, events: Array}.
func think(dt_ms: int, pos: Vector3, target: Vector3, target_ok: bool) -> Dictionary:
	var out := {"move": Vector3.ZERO, "events": []}
	if state == S.DEAD or dt_ms <= 0:
		return out
	var events: Array = out.events
	t_ms += dt_ms
	cd_ms = maxi(0, cd_ms - dt_ms)
	charge_cd_ms = maxi(0, charge_cd_ms - dt_ms)
	var to_t := flat(WorldWrap.wrapped_delta(pos, target))
	var dist := to_t.length()
	var to_home := flat(WorldWrap.wrapped_delta(pos, home))
	var home_d := to_home.length()
	var slam: Dictionary = def.get("slam", {})
	var charge: Dictionary = def.get("charge", {})
	var speed := float(def.get("speed", 1.0))
	var fast := float(def.get("provoked_speed", speed))
	var leash := float(def.get("leash_m", 30.0))
	var aggro := float(def.get("aggro_m", 0.0))
	var moved := Vector3.ZERO
	if provoked and String(def.get("temperament", "")) != "hostile":
		calm_ms += dt_ms
		if calm_ms >= int(def.get("calm_ms", 20000)) and state != S.TELEGRAPH and state != S.CHARGE:
			provoked = false
			state = S.RETREAT
			events.append({"kind": "calm"})
	var wants_target := target_ok and is_hostile() and (provoked or dist <= aggro)
	match state:
		S.IDLE:
			if wants_target:
				state = S.CHASE
			elif _try_lure(events, pos):
				pass
			else:
				var wr := float(def.get("wander_m", 8.0))
				var goal := home + Vector3(cos(float(t_ms) * 0.00011 + phase) * wr, 0.0, sin(float(t_ms) * 0.00008 + phase) * wr * 0.7)
				var to_g := flat(WorldWrap.wrapped_delta(pos, goal))
				moved = _toward(to_g, to_g.length(), _scaled(speed * 0.5, dt_ms), 0.3)
				if pod_ms > 0 and int(def.get("pod_ms", 0)) > 0:
					pod_ms -= dt_ms
					if pod_ms <= 0:
						pod_ms = int(def.get("pod_ms", 0))
						events.append({"kind": "shed_pod"})
		S.CHASE:
			if not wants_target or home_d > leash:
				if home_d > leash:
					provoked = provoked and String(def.get("temperament", "")) != "hostile"
				state = S.RETREAT
			elif not slam.is_empty() and cd_ms == 0 and dist <= float(slam["range"]):
				_begin(events, "slam", int(slam.telegraph_ms), float(slam.radius), pos, to_t)
			elif not charge.is_empty() and charge_cd_ms == 0 and dist >= float(charge.min_m) and dist <= float(charge.max_m):
				_begin(events, "charge", int(charge.telegraph_ms), float(charge.hit_m), pos, to_t)
			else:
				moved = _toward(to_t, dist, _scaled(fast, dt_ms), float(slam.get("range", 4.0)) * 0.7)
		S.TELEGRAPH:
			if not target_ok:
				events.append({"kind": "fizzle", "attack": tele_attack})
				state = S.RECOVER
				recover_ms = 600
				cd_ms = int(slam.get("cooldown_ms", 3000))
			else:
				tele_ms -= dt_ms
				if tele_ms <= 0:
					_resolve(events, pos, to_t, dist, slam, charge)
		S.CHARGE:
			charge_ms -= dt_ms
			var step := _scaled(float(charge.get("speed", 8.0)), dt_ms)
			moved = lock_dir * step
			if not _struck and target_ok:
				var rel := to_t - moved
				if rel.length() <= float(charge.get("hit_m", 2.4)):
					_struck = true
					attacks += 1
					events.append({"kind": "hit", "attack": "charge", "damage": int(charge.get("damage", 2)),
						"knockback": lock_dir * float(charge.get("knockback", 5.0))})
			if charge_ms <= 0:
				state = S.RECOVER
				recover_ms = 900
				charge_cd_ms = int(charge.get("cooldown_ms", 6000))
		S.RECOVER:
			recover_ms -= dt_ms
			if recover_ms <= 0:
				state = S.CHASE if wants_target else S.IDLE
		S.RETREAT:
			moved = _toward(to_home, home_d, _scaled(speed * 1.2, dt_ms), 1.0)
			if home_d <= 1.5:
				state = S.IDLE
			elif wants_target and home_d < leash * 0.6:
				state = S.CHASE
			elif not wants_target:
				_try_lure(events, pos)
		S.LURED:
			lure_ms -= dt_ms
			if bait.is_empty() or int(bait.get("id", -1)) != lure_id:
				state = S.IDLE
				events.append({"kind": "lure_lost"})
			elif lure_ms <= 0:
				var lure: Dictionary = def.get("lure", {})
				state = S.CHARGE_BAIT
				lure_ms = int(lure.get("max_ms", 6000))
				events.append({"kind": "charge_start", "attack": "bait"})
		S.CHARGE_BAIT:
			moved = _charge_bait_step(events, dt_ms, pos)
	out.move = moved
	if moved.length() > 0.0001 and int(def.get("step_ms", 0)) > 0:
		step_ms += dt_ms
		if step_ms >= int(def.get("step_ms", 1000)):
			step_ms = 0
			events.append({"kind": "footstep"})
	return out


func can_be_lured() -> bool:
	return not (def.get("lure", {}) as Dictionary).is_empty()


## IDLE / RETREAT without the explorer in reach: a bait within lure range starts the roar (telegraph) before the charge.
func _try_lure(events: Array, pos: Vector3) -> bool:
	if not can_be_lured() or bait.is_empty():
		return false
	var lure: Dictionary = def.lure
	var to_b := flat(WorldWrap.wrapped_delta(pos, bait.pos as Vector3))
	if to_b.length() > float(lure.get("range_m", 30.0)):
		return false
	state = S.LURED
	lure_id = int(bait.id)
	lure_ms = int(lure.get("telegraph_ms", 900))
	lures += 1
	lock_dir = to_b.normalized() if to_b.length() > 0.01 else Vector3.FORWARD
	events.append({"kind": "telegraph", "attack": "lure", "radius": 2.5, "duration_ms": lure_ms, "at": pos, "bait": lure_id})
	return true


## Charging the bait: straight at it (re-aimed every step, wrapped); a monolith on the way stops it, arrival eats the bait.
func _charge_bait_step(events: Array, dt_ms: int, pos: Vector3) -> Vector3:
	var lure: Dictionary = def.get("lure", {})
	lure_ms -= dt_ms
	if bait.is_empty() or int(bait.get("id", -1)) != lure_id:
		_end_lure(events, "lure_lost", lure)
		return Vector3.ZERO
	var to_b := flat(WorldWrap.wrapped_delta(pos, bait.pos as Vector3))
	var dist := to_b.length()
	var eat := float(lure.get("eat_m", 1.4))
	var mv := _toward(to_b, dist, _scaled(float(lure.get("speed", 8.0)), dt_ms), eat * 0.8)
	var next := pos + mv
	var hit_m := float(lure.get("monolith_hit_m", 2.6))
	for ob in obstacles:
		var o: Dictionary = ob
		var to_o := flat(WorldWrap.wrapped_delta(next, o.pos as Vector3))
		if to_o.length() <= hit_m:
			monoliths_hit += 1
			events.append({"kind": "monolith_hit", "key": String(o.key), "at": o.pos})
			_end_lure(events, "", lure)
			return mv
	if dist - mv.length() <= eat:
		events.append({"kind": "bait_reached", "id": lure_id})
		_end_lure(events, "", lure)
	elif lure_ms <= 0:
		_end_lure(events, "lure_timeout", lure)
	return mv


func _end_lure(events: Array, ev: String, lure: Dictionary) -> void:
	if ev != "":
		events.append({"kind": ev, "id": lure_id})
	lure_id = -1
	state = S.RECOVER
	recover_ms = int(lure.get("recover_ms", 1200))


func _begin(events: Array, attack: String, dur_ms: int, radius: float, pos: Vector3, to_t: Vector3) -> void:
	state = S.TELEGRAPH
	tele_attack = attack
	tele_ms = dur_ms
	lock_dir = to_t.normalized() if to_t.length() > 0.01 else Vector3.FORWARD
	lock_at = pos if attack == "slam" else pos + to_t
	events.append({"kind": "telegraph", "attack": attack, "radius": radius, "duration_ms": dur_ms, "at": lock_at})


func _resolve(events: Array, pos: Vector3, to_t: Vector3, dist: float, slam: Dictionary, charge: Dictionary) -> void:
	if tele_attack == "slam":
		attacks += 1
		events.append({"kind": "shockwave", "radius": float(slam.radius)})
		if dist <= float(slam.radius):
			var away := to_t.normalized() if dist > 0.01 else Vector3.FORWARD
			events.append({"kind": "hit", "attack": "slam", "damage": int(slam.damage), "knockback": away * float(slam.knockback)})
		state = S.RECOVER
		recover_ms = int(slam.get("recover_ms", 1000))
		cd_ms = int(slam.cooldown_ms)
	else:
		state = S.CHARGE
		charge_ms = int(charge.get("charge_ms", 900))
		_struck = false
		events.append({"kind": "charge_start"})


## Sky Leviathan glide: offset from its home (y = altitude) at gameplay time t_ms. Slow wide loop, altitude 9-14 m.
static func sky_offset(t_ms: int, phase_v: float) -> Vector3:
	var d := MegafaunaS7.def("sky_leviathan")
	var r := float(d.get("orbit_m", 26.0))
	var w := float(d.get("speed", 3.2)) / r   # rad/s
	var a := float(t_ms) / 1000.0 * w + phase_v
	var lo := float(d.get("altitude_min", 9.0))
	var hi := float(d.get("altitude_max", 14.0))
	var alt := lo + (hi - lo) * (0.5 + 0.5 * sin(float(t_ms) / 1000.0 * 0.11 + phase_v * 2.0))
	return Vector3(cos(a) * r, alt, sin(a) * r * 0.8)


## Heading (yaw) of the glide at t_ms: tangent of the loop.
static func sky_heading(t_ms: int, phase_v: float) -> float:
	var a := sky_offset(t_ms, phase_v)
	var b := sky_offset(t_ms + 200, phase_v)
	return atan2(b.x - a.x, b.z - a.z)
