class_name PetController
extends Node3D
## Lumen, the glow pet. Position and pose follow GameState1B.pet_status:
##   ship      -> rests on the pet pad (lumen_idle pose, dim light)
##   working   -> hovers at the battery station port (lumen_work pose, pulsing light)
##   following -> trails the explorer at a fixed offset (lumen_fly/lumen_idle poses,
##                mint light + lumen_pulse flare that lights the dark shortcut)
##   in_pod    -> hidden; the field Pod shows it instead
## Visual bobbing uses SpriteMotion (BOB_FLOAT) on the visual child node.

var FLOAT_FRAMES: Array = _frames("float")
const FLOAT_PLACEHOLDER_OFFSETS := [
	Vector2(-17.0, 22.0),
	Vector2(-14.0, 2.0),
	Vector2(-5.0, -8.0),
	Vector2(8.0, 21.0),
]
var FLOAT_OFFSETS: Array = _offsets("float", FLOAT_PLACEHOLDER_OFFSETS)
var FOLLOW_FRAMES: Array = _frames("follow")
const FOLLOW_PLACEHOLDER_OFFSETS := [
	Vector2(-18.0, -6.0),
	Vector2(-12.0, 5.0),
	Vector2(-10.0, 0.0),
	Vector2(-4.0, 9.0),
]
var FOLLOW_OFFSETS: Array = _offsets("follow", FOLLOW_PLACEHOLDER_OFFSETS)
var WORK_FRAMES: Array = _frames("work")
const WORK_PLACEHOLDER_OFFSETS := [
	Vector2(-15.0, 3.0),
	Vector2(-7.0, 3.0),
	Vector2(-13.0, 9.0),
	Vector2(-2.0, -5.0),
]
var WORK_OFFSETS: Array = _offsets("work", WORK_PLACEHOLDER_OFFSETS)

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

var _emergence: Tween
var _light_left := 0.0
var _hit_left := 0.0
var _recovery_left := 0.0
var _critical := false
var _t := 0.0
var _last_pos := Vector3.ZERO
var _pose: StringName = &"rest"
var _anim4d := {}
var _field_frames := SpriteManifest.field_sheet("lumen")
var _flight := SpriteManifest.field_sheet("flight")
var _heading := 4
var _anim4d_loaded := false

const LUMEN_4D_ROOT := "res://assets/sprites/animations_4d/lumen/"
const LUMEN_4D_COUNTS := {
	"idle": 4,
	"follow": 4,
	"work": 4,
	"skill": 4,
	"hit": 2,
	"critical": 2,
	"recovery": 3,
}

@onready var sprite: Sprite3D = get_node_or_null("Visual/Sprite") as Sprite3D if has_node("Visual/Sprite") else get_node_or_null("Sprite") as Sprite3D
@onready var glow: OmniLight3D = $Glow
## Phase 4V: "slot:companion.lumen" or "4d".
var anim_source := "4d"


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_load_anim4d()
	if sprite:
		sprite.pixel_size = (AssetLibrary4V.pixel_size("companion.lumen", 0.0072) if anim_source != "4d" else 0.0072) if _anim4d_loaded else pixel_size
		sprite.centered = true
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sprite.shaded = false
		sprite.double_sided = true
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sprite.scale = Vector3(1.0, 1.0 / cos(deg_to_rad(36.0)), 1.0)
		if _anim4d_loaded:
			_apply_texture(_anim4d_frame("idle", 0), Vector2.ZERO)
		else:
			_apply_texture(FLOAT_FRAMES[0], FLOAT_OFFSETS[0])


func _load_anim4d() -> void:
	_anim4d.clear()
	# Phase 4V: the delivered Batch A Lumen sheet (slot companion.lumen) replaces the 4D frames when present.
	var lib := AssetLibrary4V.sheet_frames("companion.lumen")
	if lib.has("idle") and lib.has("follow"):
		_anim4d = lib
		_anim4d_loaded = true
		anim_source = "slot:companion.lumen"
		return
	anim_source = "4d"
	var ok := true
	for k in LUMEN_4D_COUNTS.keys():
		var count: int = LUMEN_4D_COUNTS[k]
		var arr: Array = []
		for i in range(1, count + 1):
			var p := "%s%s_%02d.png" % [LUMEN_4D_ROOT, k, i]
			if ResourceLoader.exists(p):
				var tex := load(p) as Texture2D
				if tex != null:
					arr.append(tex)
		if arr.size() == count:
			_anim4d[k] = arr
		else:
			ok = false
	_anim4d_loaded = ok and _anim4d.has("idle")


func _anim4d_frame(state_name: String, idx: int) -> Texture2D:
	if not _anim4d.has(state_name):
		return null
	var arr: Array = _anim4d[state_name]
	return arr[posmod(idx, arr.size())] as Texture2D if not arr.is_empty() else null


func anim_4d_frame_count(state_name: String) -> int:
	return (_anim4d[state_name] as Array).size() if _anim4d.has(state_name) else 0


func play_hit() -> void:
	_hit_left = 0.35


func play_recovery() -> void:
	_recovery_left = 0.65


func set_critical(active: bool) -> void:
	_critical = active


## Lumen poses from CharacterArt: new painted frames are centred on their
## 352 px canvas (offset zero); the placeholder frames keep their offsets.
static func _frames(mode: String) -> Array:
	var out: Array = []
	for i in 4:
		out.append(CharacterArt.texture("lumen", "%s_%02d" % [mode, i + 1]))
	return out


static func _offsets(mode: String, placeholder: Array) -> Array:
	var out: Array = []
	for i in 4:
		out.append(Vector2.ZERO if CharacterArt.has_art("lumen", "%s_%02d" % [mode, i + 1]) else placeholder[i])
	return out


func setup(p_player: Node3D, pad: Node3D, work: Node3D, p_camera: Camera3D) -> void:
	player = p_player
	pad_marker = pad
	work_marker = work
	camera = p_camera


func set_status(s: String, snap := false) -> void:
	if _emergence and _emergence.is_valid():
		_emergence.kill()
		sprite.position = Vector3.ZERO
		sprite.show()
	var prev := status
	status = s
	visible = s != "in_pod"
	if not snap and s != prev and (s == "following" or s == "working"):
		_light_left = 0.6
	if snap:
		global_position = _goal()
		_last_pos = global_position


## Use the live sprite once the painted dome opens. Its gameplay position
## already follows the player, so only the visual offset travels from the pod.
func emerge_from_pod(origin: Vector3) -> void:
	if not sprite:
		return
	sprite.hide()
	_emergence = create_tween()
	_emergence.tween_interval(FieldMarker.POD_OPEN_TIME)
	_emergence.tween_callback(sprite.show)
	_emergence.tween_method(_rise_from_pod.bind(origin), 0.0, 1.0, 0.66)


func _rise_from_pod(progress: float, origin: Vector3) -> void:
	var visual := sprite.get_parent() as Node3D
	var start := visual.to_local(origin + Vector3.UP * 0.55)
	sprite.position = start * (1.0 - smoothstep(0.0, 1.0, progress))
	sprite.position.y += 0.75 * sin(PI * progress)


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


## Phase 4N: while following, Lumen drifts toward a nearby ready pollen pod (INF = none).
var hint_target := Vector3.INF


func _goal() -> Vector3:
	match status:
		"following":
			if hint_target != Vector3.INF and player:
				# Halfway between the explorer and the pod, so it points without leaving.
				return player.global_position.lerp(hint_target, 0.6) + Vector3.UP * (hover_height + 0.2)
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
	_hit_left = maxf(0.0, _hit_left - delta)
	_recovery_left = maxf(0.0, _recovery_left - delta)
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
		if _anim4d_loaded:
			_apply_texture(_anim4d_frame("skill", int(floor(_t / 0.12))), Vector2.ZERO)
		else:
			var fi := int(floor(_t / 0.14)) % FOLLOW_FRAMES.size()
			_apply_texture(FOLLOW_FRAMES[fi], FOLLOW_OFFSETS[fi])
	else:
		_pose = want
		if _anim4d_loaded:
			if _critical:
				_apply_texture(_anim4d_frame("critical", int(floor(_t / 0.22))), Vector2.ZERO)
			elif _hit_left > 0.0:
				_apply_texture(_anim4d_frame("hit", int(floor(_t / 0.12))), Vector2.ZERO)
			elif _recovery_left > 0.0:
				_apply_texture(_anim4d_frame("recovery", int(floor(_t / 0.16))), Vector2.ZERO)
			elif want == &"work":
				_apply_texture(_anim4d_frame("work", int(floor(_t / 0.16))), Vector2.ZERO)
			elif want == &"follow":
				_apply_texture(_anim4d_frame("follow", int(floor(_t / 0.12))), Vector2.ZERO)
			else:
				_apply_texture(_anim4d_frame("idle", int(floor(_t / 0.18))), Vector2.ZERO)
		else:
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
	var directed := sprite != null and anim_source == "4d" and not _flight.is_empty()
	if directed:
		if status == "ship":
			_heading = 4
		elif camera and Vector2(vel.x, vel.z).length() > 0.3:
			_heading = PlayerVisual.heading(vel, camera.global_basis, _heading)
		var job := 2 if want == &"work" else (1 if want == &"follow" else 0)
		if _light_left > 0: job = 3
		elif _critical: job = 4
		elif _hit_left > 0: job = 5
		elif _recovery_left > 0: job = 6
		var fps := 9.0 if job in [1, 3, 5] else 5.0
		sprite.pixel_size = 0.014
		sprite.shaded = false
		sprite.flip_h = false
		_apply_texture(_flight[job * 8 + _heading][int(_t * fps) % 4], Vector2(0, 25 if status == "ship" else 0))
	elif sprite and anim_source == "4d" and not _field_frames.is_empty():
		var regular := not _critical and maxf(_light_left, maxf(_hit_left, _recovery_left)) <= 0.0
		sprite.pixel_size = 0.014 if regular else 0.0072
		sprite.shaded = false
		if regular:
			var row := 2 if want == &"work" else (1 if want == &"follow" else 0)
			_apply_texture(_field_frames[row][int(_t * [5.0, 9.0, 6.0][row]) % 4], Vector2(0, 25 if status == "ship" else 0))
	# Face screen side of travel (art faces screen-right).
	if not directed and camera and Vector2(vel.x, vel.z).length() > 0.3:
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
