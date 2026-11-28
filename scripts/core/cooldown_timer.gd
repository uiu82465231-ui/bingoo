class_name CooldownTimer
extends RefCounted
## Minimal gameplay-time cooldown (e.g. fire interval). Ticked from physics.

var interval := 0.24
var _left := 0.0


func _init(p_interval := 0.24) -> void:
	interval = p_interval


func is_ready() -> bool:
	return _left <= 0.0


func time_left() -> float:
	return _left


func trigger() -> void:
	_left = interval


func tick(delta: float) -> void:
	_left = maxf(0.0, _left - delta)


func reset() -> void:
	_left = 0.0
