extends Node3D
class_name InteractPrompt

## World-space floating [E] prompt that appears only when the player is within interact range.
## Purely visual (no colliders, no gameplay side effects).

@export var prompt_text: String = "[E] RECOVER"
@export var accent_color: Color = Color(0.32, 0.98, 0.90, 1.0)
@export var show_distance: float = 2.6
@export var max_dy: float = 1.0
@export var base_height: float = 1.35

var _label: Label3D
var _bob_time: float = 0.0


func _ready() -> void:
	_label = Label3D.new()
	_label.name = "PromptLabel"
	_label.text = prompt_text
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 34
	_label.pixel_size = 0.0085
	_label.modulate = accent_color
	_label.outline_size = 10
	_label.outline_modulate = Color(0.03, 0.05, 0.08, 0.95)
	_label.position = Vector3(0.0, base_height, 0.0)
	_label.visible = false
	add_child(_label)


func set_prompt(text_val: String, color_val: Color) -> void:
	prompt_text = text_val
	accent_color = color_val
	if _label != null:
		_label.text = prompt_text
		_label.modulate = accent_color


func update_for_player(player_pos: Vector3, delta: float) -> void:
	if _label == null:
		return
	var origin := global_position
	var flat_dist := Vector2(player_pos.x - origin.x, player_pos.z - origin.z).length()
	var dy := absf(player_pos.y - origin.y)
	var in_range := flat_dist <= show_distance and dy <= max_dy
	_label.visible = in_range
	if in_range:
		_bob_time += delta
		_label.position.y = base_height + sin(_bob_time * 4.2) * 0.08


func is_prompt_visible() -> bool:
	return _label != null and _label.visible
