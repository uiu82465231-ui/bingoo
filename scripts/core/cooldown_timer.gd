class_name CooldownTimer
extends RefCounted
## Minimal gameplay-time cooldown (e.g. fire interval). Ticked from physics.
##
## Phase 4W-01A: trigger() takes the interval of the action that fires (each weapon has its own), and the part of the
## physics tick that went past readiness is credited to the next interval *only* when the action fires again in that same
## tick (held fire). Without it a 240 ms weapon fired every 15 ticks at 60 Hz (250 ms) and a 200 ms one every 12 or 13; with
## it the average interval equals the configured one at any tick rate. The credit is capped (MAX_CARRY_S) and dropped on any
## idle tick, so a long frame, a pause or a menu can never bank extra shots, and the time left is never negative.

const MAX_CARRY_S := 1.0 / 30.0

var interval := 0.24
var last_interval := 0.24
var _left := 0.0
var _carry := 0.0


func _init(p_interval := 0.24) -> void:
	interval = p_interval
	last_interval = p_interval


func is_ready() -> bool:
	return _left <= 0.0


func time_left() -> float:
	return _left


## Fraction of the last interval still to wait (1 just after firing, 0 when ready). For HUD feedback.
func fraction_left() -> float:
	return clampf(_left / maxf(0.001, last_interval), 0.0, 1.0)


func trigger(p_interval := -1.0) -> void:
	var iv := interval if p_interval <= 0.0 else p_interval
	last_interval = iv
	_left = maxf(0.0, iv - _carry)
	_carry = 0.0


func tick(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_carry = minf(-_left, minf(delta, MAX_CARRY_S))
			_left = 0.0
		else:
			_carry = 0.0
	else:
		_carry = 0.0


func reset() -> void:
	_left = 0.0
	_carry = 0.0
