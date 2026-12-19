class_name OreNode
extends Interactable
## Mineable ore. Charges live in GameState1B (by stable node id); this node
## only shows them. Depleted nodes dim and stop glowing.

@export var item_id := "ore_cyan"
@export var glow_color := Color(0.3, 1.0, 0.9)
## Phase 2B: placeholder tint (spore crystal reuses the cyan sprite) and name.
@export var tint := Color.WHITE
@export var ore_label := ""

@onready var prop: ForestProp = $Prop
@onready var glow: OmniLight3D = $Glow

var _facet: Sprite3D
var _pulse_t := 0.0
var _base_energy := 1.0


func _ready() -> void:
	super()
	kind = "ore"
	# A small four-point glint, only on live veins. No collision or prompt.
	_facet = Sprite3D.new()
	_facet.name = "VeinGlint"
	_facet.texture = SpriteManifest.field_sheet("glint")[0][0] if not SpriteManifest.field_sheet("glint").is_empty() else null
	_facet.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_facet.pixel_size = 0.016
	_facet.position = Vector3(0.12, 1.02, 0.08)
	_facet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_facet)
	needs_facing = true
	if get_node_or_null("Body") == null:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.position = Vector3(0.0, 0.0, -0.1)
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("world", true)
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.48
		cyl.height = 1.3
		cs.shape = cyl
		cs.position.y = 0.65
		body.add_child(cs)
		add_child(body)
	if glow:
		_base_energy = maxf(glow.light_energy, 0.5)
	_pulse_t = fmod(absf(global_position.x * 1.3 + global_position.z * 0.7), 6.28)


func _process(delta: float) -> void:
	if glow and glow.visible:
		_pulse_t += delta
		_facet.modulate.a = smoothstep(0.1, 0.9, sin(_pulse_t * 2.6))
		glow.light_energy = _base_energy * (0.88 + 0.24 * sin(_pulse_t * 2.6))


func play_pickup_pop(text: String) -> void:
	if not is_inside_tree():
		return
	var host_parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if host_parent == null:
		return
	var pop := Label3D.new()
	pop.text = text
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = 34
	pop.outline_size = 10
	pop.pixel_size = 0.0055
	pop.no_depth_test = true
	pop.render_priority = 12
	pop.modulate = Color(0.84, 0.58, 1.0, 1.0) if item_id == "ore_violet" else Color(0.42, 0.98, 1.0, 1.0)
	host_parent.add_child(pop)
	pop.global_position = global_position + Vector3(0.0, 0.95, 0.0)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "global_position:y", pop.global_position.y + 0.95, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.75).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)


func show_charges(charges: int) -> void:
	enabled = charges > 0
	if _facet:
		_facet.visible = enabled
	if prop and prop.sprite:
		prop.sprite.modulate = tint if charges > 0 else Color(0.35, 0.35, 0.4, 1)
	if glow:
		glow.visible = charges > 0
	var label := ore_label if ore_label != "" else ("violet ore" if item_id == "ore_violet" else "cyan ore")
	prompt = "Mine %s (%d left)" % [label, charges]
