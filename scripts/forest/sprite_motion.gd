extends Node3D
class_name SpriteMotion

## Purely visual 2.5D procedural motion controller for STARLiT sprites (Compatibility / WebGL 2 safe).
## Attach to a Sprite3D or its visual parent node (never attach to physics/collider root).

enum MotionMode { BOB_FLOAT, WIND_SWAY, PULSE_BREATHE }

@export var mode: MotionMode = MotionMode.BOB_FLOAT
@export var amplitude: float = 0.08
@export var speed: float = 2.6
@export var phase_offset: float = 0.0

var _base_pos: Vector3
var _base_scale: Vector3
var _base_rot_z: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	_base_pos = position
	_base_scale = scale
	_base_rot_z = rotation.z
	_t = phase_offset


func _process(delta: float) -> void:
	_t += delta * speed
	match mode:
		MotionMode.BOB_FLOAT:
			position.y = _base_pos.y + sin(_t) * amplitude
			scale.y = _base_scale.y * (1.0 + sin(_t * 2.0) * 0.03)
			scale.x = _base_scale.x * (1.0 - sin(_t * 2.0) * 0.02)
		MotionMode.WIND_SWAY:
			rotation.z = _base_rot_z + sin(_t) * amplitude
		MotionMode.PULSE_BREATHE:
			var s := 1.0 + sin(_t) * amplitude
			scale = Vector3(_base_scale.x * s, _base_scale.y * s, _base_scale.z)
