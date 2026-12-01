class_name PetController
extends Node3D
## Lumen, the glow pet. Position and pose follow GameState1B.pet_status:
##   ship      -> rests on the pet pad (lumen_idle pose, dim light)
##   working   -> hovers at the battery station port (lumen_work pose, pulsing light)
##   following -> trails the explorer at a fixed offset (lumen_fly/lumen_idle poses,
##                mint light + lumen_pulse flare that lights the dark shortcut)
##   in_pod    -> hidden; the field Pod shows it instead
## Visual bobbing uses SpriteMotion (BOB_FLOAT) on the visual child node.

const FLOAT_FRAMES := [
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/float_01.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/float_02.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/float_03.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/float_04.png"),
]
const FLOAT_OFFSETS := [
	Vector2(-17.0, 22.0),
	Vector2(-14.0, 2.0),
	Vector2(-5.0, -8.0),
	Vector2(8.0, 21.0),
]
const FOLLOW_FRAMES := [
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/follow_01.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/follow_02.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/follow_03.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/follow_04.png"),
]
const FOLLOW_OFFSETS := [
	Vector2(-18.0, -6.0),
	Vector2(-12.0, 5.0),
	Vector2(-10.0, 0.0),
	Vector2(-4.0, 9.0),
]
const WORK_FRAMES := [
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/work_01.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/work_02.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/work_03.png"),
	preload("res://assets/sprites/starlit_night/actors/lumen-pod/work_04.png"),
]
const WORK_OFFSETS := [
	Vector2(-15.0, 3.0),
	Vector2(-7.0, 3.0),
	Vector2(-13.0, 9.0),
	Vector2(-2.0, -5.0),
]

@export var follow_distance := 1.4
@export var follow_side := 0.7
@export var hover_height := 0.9
@export var follow_speed := 6.0
@export var pixel_size := 0.0031

var status := "ship"
var player: Node3D
var pad_marker: Node3D
var work_marker: Node3D
var camera: Camera3D
var flipped := false

var _light_left := 0.0
var _t := 0.0
var _last_pos := Vector3.ZERO
var _pose: StringName = &"rest"

@onready var sprite: Sprite3D = get_node_or_null("Visual/Sprite") as Sprite3D if has_node("Visual/Sprite") else get_node_or_null("Sprite") as Sprite3D
@onready var glow: OmniLight3D = $Glow


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if sprite:
		sprite.pixel_size = pixel_size
		sprite.centered = true
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sprite.shaded = false
		sprite.double_sided = true
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sprite.scale = Vector3(1.0, 1.0 / cos(deg_to_rad(45.0)), 1.0)
		_apply_texture(FLOAT_FRAMES[0], FLOAT_OFFSETS[0])


func setup(p_player: Node3D, pad: Node3D, work: Node3D, p_camera: Camera3D) -> void:
	player = p_player
	pad_marker = pad
	work_marker = work
	camera = p_camera


func set_status(s: String, snap := false) -> void:
	var prev := status
	status = s
	visible = s != "in_pod"
	if not snap and s != prev and (s == "following" or s == "working"):
		_light_left = 0.6
	if snap:
		global_position = _goal()
		_last_pos = global_position


## Mint light skill (opens the shortcut). Visual: pulse pose + light flare.
func play_light() -> void:
	_light_left = 0.6
	_pose = &"light"
	_apply_texture(FOLLOW_FRAMES[0], FOLLOW_OFFSETS[0])


func current_animation() -> StringName:
	return _pose


func _apply_texture(tex: Texture2D, off := Vector2.ZERO) -> void:
	if sprite == null or tex == null:
		return
	if sprite.texture != tex:
		sprite.texture = tex
	sprite.offset = off


func _goal() -> Vector3:
	match status:
		"following":
			if player:
				var aim := Vector3.FORWARD
				if player.get("aim_dir") != null:
					aim = player.aim_dir
				var right := aim.cross(Vector3.UP).normalized()
				return player.global_position - aim * follow_distance + right * follow_side + Vector3.UP * hover_height
		"working":
			if work_marker:
				return work_marker.global_position
		_:
			if pad_marker:
				return pad_marker.global_position
	return global_position


func _process(delta: float) -> void:
	_t += delta
	_light_left = maxf(0.0, _light_left - delta)
	if status == "in_pod":
		return
	var goal := _goal()
	if global_position.distance_to(goal) > 20.0:
		global_position = goal
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
	var vel := (global_position - _last_pos) / maxf(delta, 1e-4)
	_last_pos = global_position
	# Pose & texture
	var want: StringName
	match status:
		"following":
			want = &"follow" if Vector2(vel.x, vel.z).length() > 0.6 else &"hover"
		"working":
			want = &"work"
		_:
			want = &"rest"
	if _light_left > 0.0:
		if _pose != &"light":
			_pose = want
		var fi := int(floor(_t / 0.14)) % FOLLOW_FRAMES.size()
		_apply_texture(FOLLOW_FRAMES[fi], FOLLOW_OFFSETS[fi])
	else:
		_pose = want
		match want:
			&"work":
				var wi := int(floor(_t / 0.18)) % WORK_FRAMES.size()
				_apply_texture(WORK_FRAMES[wi], WORK_OFFSETS[wi])
			&"follow":
				var fli := int(floor(_t / 0.135)) % FOLLOW_FRAMES.size()
				_apply_texture(FOLLOW_FRAMES[fli], FOLLOW_OFFSETS[fli])
			_:
				var hi := int(floor(_t / 0.16)) % FLOAT_FRAMES.size()
				_apply_texture(FLOAT_FRAMES[hi], FLOAT_OFFSETS[hi])
	# Face screen side of travel (art faces screen-right).
	if camera and Vector2(vel.x, vel.z).length() > 0.3:
		var right := camera.global_basis.x
		flipped = MovementMath.resolve_flip(flipped, vel.normalized().dot(Vector3(right.x, 0, right.z).normalized()), 0.15)
		if sprite:
			sprite.flip_h = flipped
	# Light by job
	match status:
		"following":
			glow.light_energy = 1.6 if _light_left <= 0.0 else 3.0
			glow.omni_range = 5.5
		"working":
			glow.light_energy = 0.7 + 0.45 * sin(_t * 3.0)
			glow.omni_range = 3.0
		_:
			glow.light_energy = 0.35
			glow.omni_range = 2.0
