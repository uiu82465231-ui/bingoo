class_name FieldMarker
extends Interactable
## Beacon or stasis Pod placed in the field from GameState1B. Recovery plays
## the recover ring at the marker; the item/pet transfer is in the state.

const InteractPromptScript := preload("res://scripts/forest/interact_prompt.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const TEX_POD_CLOSED := preload("res://assets/sprites/polish_1b/lumen-pod/pod_closed.png")
const TEX_POD_UNLATCHED := preload("res://assets/sprites/polish_1b/lumen-pod/pod_unlatched.png")
const TEX_POD_OPEN := preload("res://assets/sprites/polish_1b/lumen-pod/pod_open.png")
const TEX_POD_VAPOR := preload("res://assets/sprites/polish_1b/lumen-pod/pod_vapor.png")
const TEX_LUMEN_EMERGE := preload("res://assets/sprites/starlit_night/actors/lumen-pod/follow_01.png")
const POD_PIXEL_SIZE := 0.0056
const POD_CLOSED_PIVOT := Vector2(197.0, 282.0)
const POD_UNLATCHED_PIVOT := Vector2(196.0, 282.0)
const POD_OPEN_PIVOT := Vector2(191.0, 285.0)

@export var asset_key := "forest/beacon"
@export var light_color := Color(0.32, 0.94, 1.0)

var prop: ForestProp
var light: OmniLight3D
var label: Label3D
var ring: AnimatedSprite3D
var interact_prompt: InteractPrompt
var _pulse_t := 0.0


static func _field_texture(id: String, fallback: Texture2D) -> Texture2D:
	var art := SpriteManifest.study_texture(id)
	return art if art else fallback


func _ready() -> void:
	super()
	prop = ForestProp.new()
	prop.name = "Prop"
	if kind == "pod" or asset_key == "ship/stasis_pod":
		prop.custom_texture = _field_texture("rescue_closed", TEX_POD_CLOSED)
		prop.custom_pivot_px = POD_CLOSED_PIVOT
		prop.smooth_alpha = true
		prop.pixel_size = POD_PIXEL_SIZE
	elif ResourceLoader.exists("res://assets/sprites/starlit_night/beacon_hd.png"):
		var signal_art := SpriteManifest.study_texture("rescue_beacon")
		if signal_art:
			prop.custom_texture = signal_art
			light_color = Color("ffb34e")
		else:
			prop.custom_texture = load("res://assets/sprites/starlit_night/beacon_hd.png")
			prop.glow_texture = load("res://assets/sprites/starlit_night/beacon_hd_glow.png")
		prop.custom_pivot_px = Vector2(128.0, 224.0)
		prop.smooth_alpha = true
		prop.pixel_size = 0.0068
	else:
		prop.asset_key = asset_key
		prop.pixel_size = 0.0055
	add_child(prop)
	add_child(ClickFeedbackScript.make_contact_shadow(0.65, 0.45))
	light = OmniLight3D.new()
	light.light_color = light_color
	light.light_energy = 1.3
	light.omni_range = 3.8
	light.position.y = 1.0
	add_child(light)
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
	# The dome and signal mast fill the old prompt height. Reuse the nameplate
	# position while selected so the action stays above either silhouette.
	interact_prompt.base_height = label.position.y
	add_child(interact_prompt)
	if kind == "pod" or asset_key == "ship/stasis_pod":
		interact_prompt.set_prompt("[E] FREE LUMEN", Color(0.32, 0.98, 0.90, 1.0))
	else:
		interact_prompt.set_prompt("[E] RECOVER GEAR", Color(1.0, 0.78, 0.28, 1.0))


func _process(delta: float) -> void:
	_pulse_t += delta
	if light:
		light.light_energy = 1.15 + 0.55 * sin(_pulse_t * 3.4)


func update_prompt(selected: bool, delta: float) -> void:
	if interact_prompt:
		label.visible = not selected
		interact_prompt.update_selected(selected, delta)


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
	if kind == "pod" or asset_key == "ship/stasis_pod":
		_spawn_pod_open_sequence()


func _spawn_pod_open_sequence() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var seq := Node3D.new()
	seq.name = "PodOpenSequence"
	parent.add_child(seq)
	seq.global_position = global_position
	SfxSynthScript.play_tone(seq, &"pod_open")

	var vertical := 1.0 / cos(deg_to_rad(45.0))
	var pod_closed := _pod_layer("PodClosedStage", _field_texture("rescue_closed", TEX_POD_CLOSED), POD_CLOSED_PIVOT, vertical)
	seq.add_child(pod_closed)

	var pod_unlatched := _pod_layer("PodUnlatchedStage", _field_texture("rescue_unlatched", TEX_POD_UNLATCHED), POD_UNLATCHED_PIVOT, vertical)
	pod_unlatched.visible = false
	seq.add_child(pod_unlatched)

	var pod_open := _pod_layer("PodOpenStage", _field_texture("rescue_open", TEX_POD_OPEN), POD_OPEN_PIVOT, vertical)
	pod_open.visible = false
	seq.add_child(pod_open)

	var steam := Sprite3D.new()
	steam.name = "PodVapor"
	SpriteFx.configure_character(steam, 1.0, 0.0044)
	steam.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	steam.shaded = false
	steam.render_priority = 6
	steam.texture = TEX_POD_VAPOR
	steam.offset = Vector2(11.0, -1.0)
	steam.position = Vector3(0.0, 0.42, 0.14)
	steam.scale = Vector3(0.55, 0.55, 0.55)
	steam.modulate = Color(0.78, 1.0, 0.96, 0.92)
	steam.visible = false
	seq.add_child(steam)

	var lumen := Sprite3D.new()
	lumen.name = "LumenRise"
	SpriteFx.configure_character(lumen, 1.0, 0.0032)
	lumen.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	lumen.shaded = false
	lumen.render_priority = 7
	var flight := SpriteManifest.field_sheet("lumen")
	if not flight.is_empty():
		lumen.texture = flight[0][0]
		lumen.pixel_size = 0.014
	else:
		lumen.texture = TEX_LUMEN_EMERGE
		lumen.offset = Vector2(-18.0, -6.0)
	lumen.position = Vector3(0.0, 0.42, 0.16)
	lumen.scale = Vector3(0.42, 0.42 * vertical, 0.42)
	lumen.modulate = Color(1.0, 1.0, 1.0, 1.0)
	lumen.visible = false
	seq.add_child(lumen)

	var glow := OmniLight3D.new()
	glow.name = "OpenGlow"
	glow.light_color = Color(0.28, 0.98, 0.92)
	glow.light_energy = 1.9
	glow.omni_range = 4.4
	glow.position = Vector3(0.0, 1.0, 0.12)
	seq.add_child(glow)

	# 0.00s closed -> 0.10s unlatched + vapor burst -> 0.24s open + chime -> 0.30s Lumen emerges.
	# At 1.15s seq cleans up cleanly (seamless handoff to persistent ReleasedPodShell at pod_open pose).
	var tw := seq.create_tween()
	tw.tween_interval(0.10)
	tw.tween_property(pod_closed, "visible", false, 0.0)
	tw.tween_property(pod_unlatched, "visible", true, 0.0)
	tw.tween_property(steam, "visible", true, 0.0)
	tw.tween_property(steam, "position:y", 1.30, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(steam, "scale", Vector3(1.38, 1.38, 1.38), 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(steam, "modulate:a", 0.0, 0.62)

	var main_tw := seq.create_tween()
	main_tw.tween_interval(0.24)
	main_tw.tween_property(pod_unlatched, "visible", false, 0.0)
	main_tw.tween_property(pod_open, "visible", true, 0.0)
	main_tw.tween_callback(Callable(SfxSynthScript, "play_tone").bind(seq, &"lumen_chime"))
	main_tw.tween_interval(0.06)
	main_tw.tween_property(lumen, "visible", true, 0.0)
	main_tw.tween_property(lumen, "position:y", 1.50, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	main_tw.parallel().tween_property(lumen, "scale", Vector3(1.0, 1.0 * vertical, 1.0), 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	main_tw.tween_property(lumen, "modulate:a", 0.0, 0.25)
	main_tw.parallel().tween_property(glow, "light_energy", 0.0, 0.25)
	main_tw.tween_callback(seq.queue_free)


static func _pod_layer(node_name: String, tex: Texture2D, pivot_px: Vector2, vertical: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	SpriteFx.configure_character(sp, 1.0, POD_PIXEL_SIZE)
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.texture = tex
	sp.offset = Vector2(float(tex.get_width()) * 0.5 - pivot_px.x, pivot_px.y - float(tex.get_height()) * 0.5)
	sp.scale = Vector3(1.0, vertical, 1.0)
	return sp


static func make_open_pod_shell() -> Node3D:
	var holder := Node3D.new()
	holder.name = "ReleasedPodShell"
	var p := ForestProp.new()
	p.name = "Prop"
	p.custom_texture = _field_texture("rescue_open", TEX_POD_OPEN)
	p.custom_pivot_px = POD_OPEN_PIVOT
	p.smooth_alpha = true
	p.pixel_size = POD_PIXEL_SIZE
	holder.add_child(p)
	var glow := OmniLight3D.new()
	glow.name = "OpenGlow"
	glow.light_color = Color(0.28, 0.96, 1.0)
	glow.light_energy = 0.65
	glow.omni_range = 3.2
	glow.position = Vector3(0.0, 0.7, 0.25)
	holder.add_child(glow)
	holder.add_child(ClickFeedbackScript.make_contact_shadow(0.65, 0.45))
	return holder
