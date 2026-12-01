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
var _visual: Node3D
var _sprite: Sprite3D
var _glow: OmniLight3D
var _label: Label3D
var revive_point: Interactable


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = FLOAT_TEX
	_sprite.pixel_size = 0.0024
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.double_sided = true
	_sprite.modulate = EMBER_TINT
	_visual.add_child(_sprite)
	if grounded_art:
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


func _process(delta: float) -> void:
	_t += delta
	if not visible:
		return
	var goal := _goal()
	if status == "following" and global_position.distance_to(goal) < 20.0:
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
	else:
		global_position = goal
	match status:
		"critical":
			_visual.rotation.z = lerpf(_visual.rotation.z, 1.3, 1.0 - exp(-8.0 * delta))
			_glow.light_color = Color(1.0, 0.15, 0.1)
			_glow.light_energy = 0.6 + 0.6 * absf(sin(_t * 5.0))
			_visual.position.y = 0.0
		_:
			_visual.rotation.z = lerpf(_visual.rotation.z, 0.0, 1.0 - exp(-8.0 * delta))
			_glow.light_color = Color(1.0, 0.5, 0.2)
			_glow.light_energy = 1.0 if status == "following" else 0.4
			if grounded_art:
				# Heavy walker: no hover, a slow breathing squash instead.
				_visual.position.y = 0.0
				_visual.scale = Vector3(1.0 + 0.025 * sin(_t * 3.2), 1.0 - 0.03 * sin(_t * 3.2), 1.0)
			else:
				_visual.position.y = sin(_t * 2.8) * (0.06 if status == "following" else 0.02)
			if _label and status != "critical":
				_label.text = ""


## Short flare when Ember burn fires.
func flare() -> void:
	if _glow:
		_glow.light_energy = 4.0
		var tw := create_tween()
		tw.tween_property(_glow, "light_energy", 1.0, 0.5)
