class_name PrototypeEnemy
extends CharacterBody3D
## Coral bug training target. States: Idle, Walk (patrol), Windup, Lunge, Hit, Down.
## Hits are computed from gameplay state and distance, never from sprite frames,
## and a single lunge can damage the player at most once.

signal hp_changed(hp: int, max_hp: int)
signal state_changed(state: int)
signal lunge_started
signal struck_player
signal downed

enum State { IDLE, WALK, WINDUP, LUNGE, HIT, DOWN }
const STATE_NAMES := ["idle", "walk", "windup", "lunge", "hit", "down"]
const ENEMY_ANIMS := ["enemy_idle", "enemy_walk", "enemy_windup", "enemy_lunge", "enemy_hit", "enemy_down"]

@export var max_hp := 5
@export var walk_speed := 1.6
@export var idle_pause := 0.8
@export var windup_range := 3.6
@export var windup_max_height_diff := 1.0
@export var windup_time := 0.45
@export var lunge_speed := 9.0
@export var lunge_time := 0.32
@export var lunge_hit_radius := 1.0
@export var lunge_damage := 1
@export var recover_time := 0.9
@export var hit_stun := 0.22
@export var gravity := 24.0
@export var ai_enabled := true
@export var pixel_size := SpriteFx.DEFAULT_PIXEL_SIZE
@export var flip_dead_zone := 0.12

var hp := 5
var state: State = State.IDLE
var patrol_points: Array[Vector3] = []
var target: Node3D
var camera: Camera3D

var _patrol_index := 0
var _state_time := 0.0
var _recover_left := 0.0
var _lunge_dir := Vector3.ZERO
var _lunge_has_hit := false
var _facing := Vector3.LEFT
var _flipped := false
var _default_layer := 4

@onready var body_sprite: AnimatedSprite3D = $Visual/Body


func _ready() -> void:
	add_to_group("enemy")
	_default_layer = collision_layer
	hp = max_hp
	var manifest := SpriteManifest.load_default()
	if manifest.is_valid():
		SpriteFx.configure_character(body_sprite, 1.0, pixel_size)
		body_sprite.sprite_frames = manifest.build_sprite_frames(ENEMY_ANIMS, "enemy_")
		body_sprite.offset = manifest.sprite_offset("enemy/idle_01")
	else:
		push_error("PrototypeEnemy: manifest invalid: %s" % ", ".join(manifest.errors))
	_enter(State.IDLE)


func setup(p_target: Node3D, p_camera: Camera3D) -> void:
	target = p_target
	camera = p_camera
	if camera and body_sprite:
		var pitch := absf(camera.global_basis.get_euler().x)
		body_sprite.scale = Vector3(1.0, 1.0 / maxf(cos(pitch), 0.2), 1.0)


func state_name() -> String:
	return STATE_NAMES[state]


func current_animation() -> StringName:
	return body_sprite.animation if body_sprite else &""


func _physics_process(delta: float) -> void:
	_state_time += delta
	_recover_left = maxf(0.0, _recover_left - delta)
	var move := Vector3.ZERO

	match state:
		State.IDLE:
			if _try_windup():
				pass
			elif ai_enabled and patrol_points.size() > 1 and _state_time >= idle_pause:
				_enter(State.WALK)
		State.WALK:
			if not ai_enabled:
				_enter(State.IDLE)
			elif _try_windup():
				pass
			else:
				move = _patrol_step()
		State.WINDUP:
			if _state_time >= windup_time:
				_enter(State.LUNGE)
		State.LUNGE:
			if _has_floor_ahead(_lunge_dir):
				move = _lunge_dir * lunge_speed
			_check_lunge_hit()
			if _state_time >= lunge_time:
				_recover_left = recover_time
				_enter(State.IDLE)
		State.HIT:
			if _state_time >= hit_stun:
				_enter(State.DOWN if hp <= 0 else State.IDLE)
		State.DOWN:
			pass

	velocity.x = move.x
	velocity.z = move.z
	if is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if move.length_squared() > 0.01:
		_facing = Vector3(move.x, 0.0, move.z).normalized()
	_update_flip()


func _try_windup() -> bool:
	if not ai_enabled or _recover_left > 0.0 or target == null or not is_instance_valid(target):
		return false
	if target.get("is_down") == true:
		return false
	var to_target := target.global_position - global_position
	if absf(to_target.y) > windup_max_height_diff:
		return false
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	if flat.length() > windup_range or flat.length() < 0.05:
		return false
	if not _has_line_of_sight(target.global_position):
		return false
	_lunge_dir = flat.normalized()
	_facing = _lunge_dir
	_enter(State.WINDUP)
	return true


func _check_lunge_hit() -> void:
	if _lunge_has_hit or target == null or not is_instance_valid(target):
		return
	var to_target := target.global_position - global_position
	if absf(to_target.y) > windup_max_height_diff:
		return
	if Vector2(to_target.x, to_target.z).length() <= lunge_hit_radius:
		_lunge_has_hit = true
		if target.has_method("take_hit"):
			target.take_hit(lunge_damage, global_position)
		struck_player.emit()


func _patrol_step() -> Vector3:
	var goal := patrol_points[_patrol_index]
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	if flat.length() < 0.2:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		_enter(State.IDLE)
		return Vector3.ZERO
	var dir := flat.normalized()
	if not _has_floor_ahead(dir):
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		_enter(State.IDLE)
		return Vector3.ZERO
	return dir * walk_speed


func _has_line_of_sight(point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var to := point + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, [get_rid()])
	return space.intersect_ray(q).is_empty()


## Ledge guard: keeps patrols and lunges from walking off the platform.
func _has_floor_ahead(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var probe := global_position + dir * 0.8 + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * 1.4, ShotResolver.LAYER_WORLD, [get_rid()])
	return not space.intersect_ray(q).is_empty()


func _update_flip() -> void:
	if body_sprite == null:
		return
	var right := Vector3.RIGHT
	if camera:
		right = camera.global_basis.x
		right.y = 0.0
		right = right.normalized()
	# Source art faces screen-left; flip when facing screen-right.
	_flipped = MovementMath.resolve_flip(_flipped, -_facing.dot(right), flip_dead_zone)
	body_sprite.flip_h = _flipped


## Called by ShotResolver consumers for a confirmed hit.
func apply_shot(damage: int, _result: Dictionary = {}) -> void:
	if state == State.DOWN or hp <= 0:
		return
	hp = maxi(0, hp - damage)
	hp_changed.emit(hp, max_hp)
	_enter(State.HIT)
	if hp == 0:
		collision_layer = 0
		downed.emit()


func reset_at(position_: Vector3, points: Array[Vector3]) -> void:
	global_position = position_
	velocity = Vector3.ZERO
	patrol_points = points
	_patrol_index = 0
	hp = max_hp
	collision_layer = _default_layer
	_recover_left = 0.0
	_enter(State.IDLE)
	reset_physics_interpolation()
	hp_changed.emit(hp, max_hp)


func _enter(s: State) -> void:
	state = s
	_state_time = 0.0
	if s == State.LUNGE:
		_lunge_has_hit = false
		lunge_started.emit()
	if body_sprite and body_sprite.sprite_frames:
		var anim := StringName(STATE_NAMES[s])
		if body_sprite.sprite_frames.has_animation(anim):
			body_sprite.stop()
			body_sprite.play(anim)
	state_changed.emit(s)
