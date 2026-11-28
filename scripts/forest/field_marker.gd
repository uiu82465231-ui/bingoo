class_name FieldMarker
extends Interactable
## Beacon or stasis Pod placed in the field from GameState1B. Recovery plays
## the recover ring at the marker; the item/pet transfer is in the state.

const InteractPromptScript := preload("res://scripts/forest/interact_prompt.gd")

@export var asset_key := "forest/beacon"
@export var light_color := Color(0.5, 1.0, 0.8)

var prop: ForestProp
var label: Label3D
var ring: AnimatedSprite3D
var interact_prompt: InteractPrompt


func _ready() -> void:
	super()
	prop = ForestProp.new()
	prop.name = "Prop"
	prop.asset_key = asset_key
	prop.pixel_size = 0.0055 if asset_key == "forest/beacon" else 0.006
	add_child(prop)
	var l := OmniLight3D.new()
	l.light_color = light_color
	l.light_energy = 1.2
	l.omni_range = 3.5
	l.position.y = 1.0
	add_child(l)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.2
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	label.no_depth_test = true
	add_child(label)
	ring = _create_ring()
	interact_prompt = InteractPromptScript.new()
	interact_prompt.name = "InteractPrompt"
	add_child(interact_prompt)
	if kind == "pod" or asset_key == "ship/stasis_pod":
		interact_prompt.set_prompt("[E] FREE LUMEN", Color(0.32, 0.98, 0.90, 1.0))
	else:
		interact_prompt.set_prompt("[E] RECOVER GEAR", Color(1.0, 0.78, 0.28, 1.0))


func update_prompt(player_pos: Vector3, delta: float) -> void:
	if interact_prompt:
		interact_prompt.update_for_player(player_pos, delta)


func _create_ring() -> AnimatedSprite3D:
	var r := AnimatedSprite3D.new()
	SpriteFx.configure_fx(r, false, 0.008)
	var m := SpriteManifest.load_phase_1b()
	r.sprite_frames = m.build_sprite_frames(["vfx_recover"], "vfx_")
	r.offset = m.sprite_offset("fx/recover_ring_01")
	r.rotation = Vector3(-PI * 0.5, 0, 0)   # flat on the ground
	r.position.y = 0.05
	r.visible = false
	r.animation_finished.connect(func() -> void:
		if is_instance_valid(r):
			r.queue_free())
	add_child(r)
	return r


func set_text(t: String) -> void:
	if label:
		label.text = t


func play_recover() -> void:
	if not is_instance_valid(ring):
		ring = _create_ring()
	var fx := ring
	ring = null
	if get_parent() != null and fx.get_parent() == self:
		var pos := fx.global_position
		remove_child(fx)
		get_parent().add_child(fx)
		fx.global_position = pos
	fx.visible = true
	fx.stop()
	fx.play(&"recover")
