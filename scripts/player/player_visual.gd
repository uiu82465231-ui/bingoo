class_name PlayerVisual
extends Node3D
## Single controller for every player sprite. Gameplay code sends state; this
## node only decides what to show. Priority: Hit > Dash > Shoot > Walk > Idle.
## Timing of dash/shot/hit is owned by gameplay; frames only communicate it.

const PLAYER_ANIMS := ["player_idle", "player_walk", "player_dash", "player_shoot", "player_hit"]
const LOOPING := [&"idle", &"walk"]

@export var pixel_size := SpriteFx.DEFAULT_PIXEL_SIZE
@export var flip_dead_zone := 0.12
## Swap dash_02 for the optional dash_alt pose from the start pack.
@export var use_dash_alt := false
## Height of the body centre used to place the dash streak.
@export var streak_height := 0.75

var manifest: SpriteManifest
var current: StringName = &""
## Activity pose that outranks the combat states (1B: mine, recover, down,
## revive). Set/cleared by gameplay; empty = normal priority rules.
var override_anim: StringName = &""
var flipped := false
var camera: Camera3D

@onready var body: AnimatedSprite3D = $Body
@onready var dash_streak: AnimatedSprite3D = $DashStreak
@onready var muzzle_flash: AnimatedSprite3D = $MuzzleFlash

var _muzzle_anchor: Node3D
var _muzzle_dir := Vector3.RIGHT
var _streak_dir := Vector3.RIGHT


static func select_state(hit_active: bool, dash_active: bool, shoot_active: bool, moving: bool) -> StringName:
	if hit_active:
		return &"hit"
	if dash_active:
		return &"dash"
	if shoot_active:
		return &"shoot"
	if moving:
		return &"walk"
	return &"idle"


func _ready() -> void:
	manifest = SpriteManifest.load_default()
	if not manifest.is_valid():
		push_error("PlayerVisual: manifest invalid: %s" % ", ".join(manifest.errors))
		return
	SpriteFx.configure_character(body, 1.0, pixel_size)
	body.sprite_frames = manifest.build_sprite_frames(PLAYER_ANIMS, "player_")
	if use_dash_alt and manifest.has_asset("player/dash_alt"):
		var frames := body.sprite_frames
		frames.set_frame(&"dash", 1, manifest.texture("player/dash_alt"), frames.get_frame_duration(&"dash", 1))
	body.offset = manifest.sprite_offset("player/idle_01")

	SpriteFx.configure_fx(dash_streak, false, 0.008)
	dash_streak.sprite_frames = manifest.build_sprite_frames(["vfx_dash"], "vfx_")
	dash_streak.offset = manifest.sprite_offset("fx/dash_01")
	dash_streak.visible = false
	dash_streak.top_level = true
	# Placed every rendered frame in _process, so not physics-interpolated.
	dash_streak.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	dash_streak.animation_finished.connect(func() -> void: dash_streak.visible = false)

	SpriteFx.configure_fx(muzzle_flash, false, 0.0045)
	muzzle_flash.sprite_frames = manifest.build_sprite_frames(["vfx_muzzle"], "vfx_")
	muzzle_flash.offset = manifest.sprite_offset("fx/muzzle_01")
	muzzle_flash.visible = false
	muzzle_flash.top_level = true
	muzzle_flash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Drawn over the body so the flash still reads when aiming away from camera.
	muzzle_flash.no_depth_test = true
	muzzle_flash.render_priority = 10
	muzzle_flash.animation_finished.connect(func() -> void: muzzle_flash.visible = false)

	_play(&"idle")


func setup(p_camera: Camera3D, muzzle_anchor: Node3D) -> void:
	camera = p_camera
	_muzzle_anchor = muzzle_anchor
	var pitch := deg_to_rad(45.0)
	if camera:
		pitch = absf(camera.global_basis.get_euler().x)
	# Upright sprite is foreshortened by cos(pitch) under an orthographic camera.
	var vertical := 1.0 / maxf(cos(pitch), 0.2)
	if body:
		body.scale = Vector3(1.0, vertical, 1.0)


## Append clips from another manifest (e.g. the 1B pack) to the body sprite.
## Clips share the same feet pivot; names lose `strip_prefix`.
func add_animations(extra: SpriteManifest, anims: Array, strip_prefix := "player_") -> void:
	if body == null or body.sprite_frames == null or not extra.is_valid():
		return
	var extra_frames := extra.build_sprite_frames(anims, strip_prefix)
	for anim in extra_frames.get_animation_names():
		if body.sprite_frames.has_animation(anim):
			body.sprite_frames.remove_animation(anim)
		body.sprite_frames.add_animation(anim)
		body.sprite_frames.set_animation_loop(anim, extra_frames.get_animation_loop(anim))
		body.sprite_frames.set_animation_speed(anim, extra_frames.get_animation_speed(anim))
		for i in extra_frames.get_frame_count(anim):
			body.sprite_frames.add_frame(anim, extra_frames.get_frame_texture(anim, i), extra_frames.get_frame_duration(anim, i))


## Show an activity pose (restarts it). Pass &"" to return to normal rules.
func set_override(anim: StringName) -> void:
	override_anim = anim
	if anim != &"" and body and body.sprite_frames and body.sprite_frames.has_animation(anim):
		current = anim
		body.stop()
		body.play(anim)


func update_state(hit_active: bool, dash_active: bool, shoot_active: bool, moving: bool) -> void:
	if override_anim != &"":
		return
	var want := select_state(hit_active, dash_active, shoot_active, moving)
	if want != current:
		_play(want)


## Facing from aim, not from movement. screen_x = aim · camera right.
func set_aim_screen_x(screen_x: float) -> void:
	flipped = MovementMath.resolve_flip(flipped, screen_x, flip_dead_zone)
	if body:
		body.flip_h = flipped


## Restart the shoot pose and muzzle flash. Called only for a real shot.
func on_shot(direction: Vector3) -> void:
	if current == &"shoot":
		body.stop()
		body.play(&"shoot")
	_muzzle_dir = direction
	if muzzle_flash.sprite_frames:
		muzzle_flash.visible = true
		muzzle_flash.stop()
		muzzle_flash.play(&"muzzle")
		_place_muzzle()


func on_dash_start(direction: Vector3) -> void:
	if current == &"dash":
		body.stop()
		body.play(&"dash")
	_streak_dir = direction
	if dash_streak.sprite_frames:
		dash_streak.visible = true
		dash_streak.stop()
		dash_streak.play(&"dash")
		_place_streak()


func on_hit() -> void:
	if current == &"hit":
		body.stop()
		body.play(&"hit")


func _process(_delta: float) -> void:
	if muzzle_flash.visible:
		_place_muzzle()
	if dash_streak.visible:
		_place_streak()


func _place_muzzle() -> void:
	if _muzzle_anchor == null or camera == null:
		return
	muzzle_flash.global_transform = Transform3D(
		MovementMath.camera_facing_basis(camera.global_basis, _muzzle_dir),
		_muzzle_anchor.global_position)


func _place_streak() -> void:
	if camera == null:
		return
	dash_streak.global_transform = Transform3D(
		MovementMath.camera_facing_basis(camera.global_basis, _streak_dir),
		global_position + Vector3.UP * streak_height)


func _play(anim: StringName) -> void:
	current = anim
	if body and body.sprite_frames and body.sprite_frames.has_animation(anim):
		body.play(anim)
