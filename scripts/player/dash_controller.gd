class_name DashController
extends RefCounted
## Dash timing driven by gameplay time (physics delta), independent of visuals.
##
## Timeline: request -> active for `duration` -> cooldown for `cooldown`
## (measured from the end of the dash) -> ready. A request made while not ready
## is buffered for `buffer_window` seconds; holding the dash key does not repeat.

signal started(direction: Vector3)
signal finished

var duration := 0.18
var cooldown := 0.65
var buffer_window := 0.1

var direction := Vector3.ZERO

var _active_left := 0.0
var _cooldown_left := 0.0
var _buffer_left := 0.0
var _buffered_direction := Vector3.ZERO


func _init(p_duration := 0.18, p_cooldown := 0.65, p_buffer := 0.1) -> void:
	duration = p_duration
	cooldown = p_cooldown
	buffer_window = p_buffer


func is_active() -> bool:
	return _active_left > 0.0


func is_ready() -> bool:
	return _active_left <= 0.0 and _cooldown_left <= 0.0


func cooldown_left() -> float:
	return _cooldown_left


## 0 = ready, 1 = cooldown just started. Active dash also reports 1.
func cooldown_ratio() -> float:
	if is_active():
		return 1.0
	if cooldown <= 0.0:
		return 0.0
	return clampf(_cooldown_left / cooldown, 0.0, 1.0)


## Returns true when the dash starts immediately.
func request(dir: Vector3) -> bool:
	if dir.length_squared() < 1e-6:
		return false
	if is_ready():
		_start(dir)
		return true
	_buffer_left = buffer_window
	_buffered_direction = dir
	return false


## Advance timers. Returns true if a buffered dash started during this tick.
func tick(delta: float) -> bool:
	if _active_left > 0.0:
		_active_left -= delta
		if _active_left <= 0.0:
			_active_left = 0.0
			_cooldown_left = cooldown
			finished.emit()
	elif _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)

	if _buffer_left > 0.0:
		_buffer_left -= delta
		if is_ready():
			_buffer_left = 0.0
			_start(_buffered_direction)
			return true
	return false


func clear_buffer() -> void:
	_buffer_left = 0.0
	_buffered_direction = Vector3.ZERO


func reset() -> void:
	_active_left = 0.0
	_cooldown_left = 0.0
	_buffer_left = 0.0
	direction = Vector3.ZERO


func _start(dir: Vector3) -> void:
	direction = Vector3(dir.x, 0.0, dir.z).normalized()
	_active_left = duration
	_buffer_left = 0.0
	started.emit(direction)
