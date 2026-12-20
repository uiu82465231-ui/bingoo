class_name EmberPet
extends Node3D
## Emberling, the Phase 2A hatchling. Position and pose follow its Kit
## PetInstance status in Phase2AState:
##   ship       -> rests on the incubator bed
##   following  -> trails the explorer on the opposite side from Lumen
##   critical   -> lies where it fell, red pulse + countdown; E revives it
##   in_pod / dead / none -> hidden (a field Pod shows in_pod)
## Visual: CharacterArt "emberling/idle" (painted, grounded) or the old
## Lumen-silhouette placeholder;
## the revive interaction point is a separate child node.

const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
var FLOAT_TEX: Texture2D = CharacterArt.texture("emberling", "idle")
## Painted Emberling walks: feet on the floor (canvas bottom at the node) with
## a contact shadow; the placeholder floats like Lumen.
var grounded_art := CharacterArt.has_art("emberling", "idle")
const EMBER_TINT := Color(1.0, 1.0, 1.0)
const GOLD_TINT := Color(1.0, 0.92, 0.6)

@export var follow_distance := 1.3
@export var follow_side := -0.8
@export var hover_height := 0.75
@export var follow_speed := 6.5

var status := ""
var player: Node3D
var bed: Node3D
var incident_position = null
var trait_id := "ember_red"

var _t := 0.0
var _last_pos := Vector3.ZERO
var _skill_left := 0.0
var _hit_left := 0.0
var _recovery_left := 0.0
var _ember_face := 4
var _ember_sheets := {}
var _anim4d := {}
var _anim4d_loaded := false
var _visual: Node3D
var _sprite: Sprite3D
var _glow: OmniLight3D
var _label: Label3D
var revive_point: Interactable

const EMBER_4D_ROOT := "res://assets/sprites/animations_4d/emberling/"
const EMBER_4D_COUNTS := {
	"idle": 4,
	"follow": 6,
	"work": 4,
	"skill": 4,
	"hit": 2,
	"critical": 2,
	"recovery": 3,
}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_load_anim4d()
	for key in EMBER_4D_COUNTS:
		var sheet := SpriteManifest.study_texture("ember_" + String(key))
		if not sheet or sheet.get_size()!=Vector2(80*int(EMBER_4D_COUNTS[key]),640):
			_ember_sheets.clear()
			break
		_ember_sheets[key] = sheet
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = _anim4d_frame("idle", 0) if _anim4d_loaded else FLOAT_TEX
	_sprite.pixel_size = 0.0076 if _anim4d_loaded else 0.0024
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.double_sided = true
	_sprite.modulate = EMBER_TINT
	_visual.add_child(_sprite)
	if _anim4d_loaded:
		hover_height = 0.0
		_sprite.offset = Vector2(0.0, float(_sprite.texture.get_height()) * 0.5)
		_visual.add_child(ClickFeedbackScript.make_contact_shadow(0.42, 0.24))
	elif grounded_art:
		hover_height = 0.0
		_sprite.pixel_size = 0.0034
		_sprite.offset = Vector2(0.0, float(FLOAT_TEX.get_height()) * 0.5)
		_visual.add_child(ClickFeedbackScript.make_contact_shadow(0.42, 0.24))
	_glow = OmniLight3D.new()
	_glow.name = "Glow"
	_glow.light_color = Color(1.0, 0.5, 0.2)
	_glow.light_energy = 1.0
	_glow.omni_range = 3.0
	_visual.add_child(_glow)
	_label = Label3D.new()
	_label.name = "Status"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.outline_size = 10
	_label.pixel_size = 0.006
	_label.no_depth_test = true
	_label.position.y = 1.1
	_label.modulate = Color(1.0, 0.7, 0.45)
	_visual.add_child(_label)
	revive_point = Interactable.new()
	revive_point.name = "Revive"
	revive_point.kind = "ember_revive"
	revive_point.target_id = "ember_revive"
	revive_point.prompt = "Revive Emberling"
	revive_point.range_m = 1.8
	revive_point.max_height_diff = 1.6
	revive_point.enabled = false
	add_child(revive_point)


func setup(p_player: Node3D, p_bed: Node3D) -> void:
	player = p_player
	bed = p_bed


func set_trait(t: String) -> void:
	trait_id = t
	if _sprite:
		_sprite.modulate = GOLD_TINT if t == "ember_gold" else EMBER_TINT


func set_status(s: String, incident_pos: Variant = null, snap := false) -> void:
	status = s
	incident_position = incident_pos
	visible = s in ["ship", "following", "critical"]
	if revive_point:
		revive_point.enabled = s == "critical"
	if snap or s == "critical":
		global_position = _goal()


func set_countdown(seconds_left: float) -> void:
	if _label:
		_label.text = "EMBERLING DOWN %ds  [E]" % int(ceil(seconds_left)) if status == "critical" else ""


func _goal() -> Vector3:
	match status:
		"following":
			if player:
				var aim: Vector3 = player.aim_dir if player.get("aim_dir") != null else Vector3.FORWARD
				var right := aim.cross(Vector3.UP).normalized()
				return player.global_position - aim * follow_distance + right * follow_side + Vector3.UP * hover_height
		"critical":
			if incident_position is Vector3:
				return incident_position + Vector3.UP * 0.25
		_:
			if bed:
				return bed.global_position
	return global_position


func _load_anim4d() -> void:
	_anim4d.clear()
	var ok := true
	for k in EMBER_4D_COUNTS.keys():
		var count: int = EMBER_4D_COUNTS[k]
		var arr: Array = []
		for i in range(1, count + 1):
			var p := "%s%s_%02d.png" % [EMBER_4D_ROOT, k, i]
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


func on_hit() -> void:
	_hit_left = 0.35


func play_recovery() -> void:
	_recovery_left = 0.65


func _process(delta: float) -> void:
	_t += delta
	_skill_left = maxf(0.0, _skill_left - delta)
	_hit_left = maxf(0.0, _hit_left - delta)
	_recovery_left = maxf(0.0, _recovery_left - delta)
	if not visible:
		return
	var goal := _goal()
	if status == "following" and global_position.distance_to(goal) < 20.0:
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
	else:
		global_position = goal
	var vel := (global_position - _last_pos) / maxf(delta, 1e-4)
	_last_pos = global_position
	if _anim4d_loaded and _sprite:
		var st := "idle"
		if status == "critical":
			st = "critical"
		elif _hit_left > 0.0:
			st = "hit"
		elif _recovery_left > 0.0:
			st = "recovery"
		elif _skill_left > 0.0:
			st = "skill"
		elif status == "following" and Vector2(vel.x, vel.z).length() > 0.35:
			st = "follow"
		elif status == "working":
			st = "work"
		var tex := _anim4d_frame(st, int(floor(_t * 8.0)))
		if not _ember_sheets.is_empty():
			var cam := get_viewport().get_camera_3d()
			if cam and vel.length_squared() > .04:
				_ember_face = PlayerVisual.heading(vel,cam.global_basis,_ember_face)
			if _sprite.texture != _ember_sheets[st]:
				_sprite.texture = _ember_sheets[st]
				_sprite.hframes = EMBER_4D_COUNTS[st]
				_sprite.vframes = 8
				_sprite.offset = Vector2(0,36)
				_sprite.pixel_size = .0125
				_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_sprite.frame_coords = Vector2i(int(_t*8.) % _sprite.hframes,_ember_face)
		elif tex != null and _sprite.texture != tex:
			_sprite.texture = tex
	match status:
		"critical":
			_visual.rotation.z = lerpf(_visual.rotation.z, 0.35 if _anim4d_loaded else 1.3, 1.0 - exp(-8.0 * delta))
			_glow.light_color = Color(1.0, 0.15, 0.1)
			_glow.light_energy = 0.6 + 0.6 * absf(sin(_t * 5.0))
			_visual.position.y = 0.0
		_:
			_visual.rotation.z = lerpf(_visual.rotation.z, 0.0, 1.0 - exp(-8.0 * delta))
			_glow.light_color = Color(1.0, 0.5, 0.2)
			_glow.light_energy = 1.0 if status == "following" else 0.4
			if grounded_art or _anim4d_loaded:
				# Heavy walker: no hover, a slow breathing squash instead.
				_visual.position.y = 0.0
				_visual.scale = Vector3(1.0 + 0.025 * sin(_t * 3.2), 1.0 - 0.03 * sin(_t * 3.2), 1.0)
			else:
				_visual.position.y = sin(_t * 2.8) * (0.06 if status == "following" else 0.02)
			if _label and status != "critical":
				_label.text = ""


## Short flare when Ember burn fires.
func flare() -> void:
	_skill_left = 0.55
	if _glow:
		_glow.light_energy = 4.0
		var tw := create_tween()
		tw.tween_property(_glow, "light_energy", 1.0, 0.5)
