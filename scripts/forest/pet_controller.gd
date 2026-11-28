class_name PetController
extends Node3D
## Lumen, the glow pet. Position and pose follow GameState1B.pet_status:
##   ship      -> rests on the pet pad (rest pose, dim light)
##   working   -> hovers at the battery station port (work pose, pulsing light)
##   following -> trails the explorer at a fixed offset (follow/hover poses,
##                mint light that lights the dark shortcut)
##   in_pod    -> hidden; the field Pod shows it instead
## Visual bob is a sprite offset only; it never moves gameplay position.

const ANIMS := ["pet_hover", "pet_follow", "pet_light", "pet_work", "pet_rest"]

@export var follow_distance := 1.4
@export var follow_side := 0.7
@export var hover_height := 0.9
@export var follow_speed := 6.0
@export var pixel_size := 0.0055

var status := "ship"
var player: Node3D
var pad_marker: Node3D
var work_marker: Node3D
var camera: Camera3D
var flipped := false

var _light_left := 0.0
var _t := 0.0
var _last_pos := Vector3.ZERO

@onready var sprite: AnimatedSprite3D = $Sprite
@onready var glow: OmniLight3D = $Glow


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := SpriteManifest.load_phase_1b()
	if m.is_valid():
		SpriteFx.configure_fx(sprite, false, pixel_size)
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.shaded = false
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.scale = Vector3(1.0, 1.0 / cos(deg_to_rad(45.0)), 1.0)
		sprite.sprite_frames = m.build_sprite_frames(ANIMS, "pet_")
		sprite.offset = m.sprite_offset("pet/hover_01")
		sprite.play(&"rest")


func setup(p_player: Node3D, pad: Node3D, work: Node3D, p_camera: Camera3D) -> void:
	player = p_player
	pad_marker = pad
	work_marker = work
	camera = p_camera


func set_status(s: String, snap := false) -> void:
	status = s
	visible = s != "in_pod"
	if snap:
		global_position = _goal()
		_last_pos = global_position


## Mint light skill (opens the shortcut). Visual: light pose + light flare.
func play_light() -> void:
	_light_left = 0.3
	sprite.stop()
	sprite.play(&"light")


func current_animation() -> StringName:
	return sprite.animation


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
	# Pose
	var want: StringName
	if _light_left > 0.0:
		want = &"light"
	else:
		match status:
			"following":
				want = &"follow" if Vector2(vel.x, vel.z).length() > 0.6 else &"hover"
			"working":
				want = &"work"
			_:
				want = &"rest"
	if sprite.animation != want or not sprite.is_playing():
		if want != &"light" or sprite.animation != &"light":
			sprite.play(want)
	# Bob (visual only)
	var bob := sin(_t * 2.6) * (0.06 if status != "ship" else 0.02)
	sprite.position.y = bob
	# Face screen side of travel (art faces screen-right).
	if camera and Vector2(vel.x, vel.z).length() > 0.3:
		var right := camera.global_basis.x
		flipped = MovementMath.resolve_flip(flipped, vel.normalized().dot(Vector3(right.x, 0, right.z).normalized()), 0.15)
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
