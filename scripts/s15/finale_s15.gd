class_name FinaleS15
extends CanvasLayer

const LENGTH := 20.0
const PAUSE_ID := &"expedition_finale"

var host: ForestLanding
var active := false
var ending := false
var persisted := false
var elapsed := 0.0
var _camera: Camera3D
var _ship: Node3D
var _ignition: Node3D
var _origin: Vector3
var _fade: ColorRect
var _stage: Label
var _menu: VBoxContainer
var _save_status: Label
var _retry: Button
var _title: Button
var _hud_visible := true
var _menu_ui_visible := true


func setup(world: ForestLanding) -> void:
	host = world
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)


func start() -> void:
	if active or not host.phase4j_ui._launch_confirm or not host.habitat_ctl.console_in_use() \
			or not host.state.habitat.repaired \
			or host.state.habitat.expedition_complete or host.state.habitat.installed.size() != HabitatStateS14.PARTS.size():
		return
	var wreck := host.space_art.wreck
	if not is_instance_valid(wreck):
		return
	host.acquire_pause(PAUSE_ID)
	host.phase4j_ui.close()
	active = true
	ending = false
	persisted = false
	elapsed = 0.0
	visible = true
	var hud_root := host.hud.get_node("Root") as Control
	_hud_visible = hud_root.visible
	hud_root.hide()
	_menu_ui_visible = host.menu_ui.visible
	host.menu_ui.hide()
	_origin = wreck.global_position
	_ship = wreck.duplicate(0) as Node3D
	host.add_child(_ship)
	_ship.global_transform = wreck.global_transform
	wreck.hide()
	_ignition = Node3D.new()
	_ignition.position = Vector3(-2.9, 0.50, 0.0)
	_ship.add_child(_ignition)
	for z in [-0.48, 0.48]:
		var plume := ExpeditionS15.geometry(_ignition, "crystal", Vector3(-0.35, 0, z),
			Vector3(0.48, 1.8, 0.48), Color("75dfff"), true)
		plume.rotation.z = PI * 0.5
	_ignition.hide()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 15.0
	host.add_child(_camera)
	_camera.make_current()
	_build_overlay()
	_camera_shot()
	set_process(true)
	_next_cue("Ship systems waking", &"ship_startup")


func _build_overlay() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0.024, 0.04, 0.085, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caption := MarginContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.add_theme_constant_override("margin_bottom", 28)
	_stage = Label.new()
	_stage.size_flags_vertical = Control.SIZE_SHRINK_END
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_theme_font_size_override("font_size", 18)
	_stage.add_theme_color_override("font_outline_color", Color("06101f"))
	_stage.add_theme_constant_override("outline_size", 8)
	caption.add_child(_stage)


func _next_cue(line: String, cue: StringName) -> void:
	_stage.text = line
	SfxSynth.play_tone(self, cue, -13.0)


func _camera_shot() -> void:
	if elapsed < 11.0:
		var drift := elapsed / 11.0
		_camera.position = _origin + Vector3(8.0 - drift * 5.0, 11.0 - drift * 2.0, 17.0)
		_camera.look_at(_origin + Vector3(-1.9, 0.9, 4.0), Vector3.UP)
	else:
		var flight := clampf((elapsed - 11.0) / 7.0, 0.0, 1.0)
		var heading := _ship.global_basis.x.normalized()
		_ship.global_position = _origin + Vector3.UP * (0.65 + 29.0 * flight * flight) + heading * (19.0 * flight * flight)
		_camera.position = _origin + Vector3(2.0, 7.0, 19.0)
		_camera.look_at(_origin + Vector3(heading.x * 7.0 * flight, 2.0 + flight * 14.0, 0.0), Vector3.UP)
	_fade.color.a = smoothstep(17.0, 19.6, elapsed)


func _process(delta: float) -> void:
	if host.focus_lost or not active or ending:
		return
	var before := elapsed
	elapsed += delta
	if before < 4.0 and elapsed >= 4.0:
		_next_cue("Navigation signal confirmed", &"lumen_chime")
	if before < 8.0 and elapsed >= 8.0:
		_ignition.show()
		_next_cue("Thrusters online", &"ship_ignition")
	if before < 13.0 and elapsed >= 13.0:
		_next_cue("STARLiT · departure confirmed", &"ship_departure")
	if elapsed >= LENGTH:
		_complete()
	else:
		_camera_shot()


func _complete() -> void:
	ending = true
	set_process(false)
	host.state.habitat.expedition_complete = true
	_fade.color.a = 1.0
	_stage.hide()
	var center := CenterContainer.new()
	_fade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	center.add_child(_menu)
	_label("STARLiT", 48)
	_label("Expedition Complete", 26)
	_label("Ship repaired · Three systems restored", 15)
	_save_status = _label("Saving expedition…", 13)
	_retry = _button("Retry Save", _retry_save)
	_retry.hide()
	_button("Continue World", close).name = "ContinueWorld"
	_title = _button("Return to Main Menu", _return_to_title)
	_title.name = "ReturnToMainMenu"
	_title.disabled = true
	host.call_deferred("sync_ui_focus")
	host._request_save("expedition_complete")
	SfxSynth.play_tone(self, &"victory_sting", -17.0)


func _label(line: String, size: int) -> Label:
	var label := Label.new()
	label.text = line
	label.add_theme_font_size_override("font_size", size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(label)
	return label


func _button(line: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = line
	button.custom_minimum_size = Vector2(268, 38)
	button.pressed.connect(action)
	_menu.add_child(button)
	return button


func save_result(success: bool) -> void:
	if not ending:
		return
	persisted = success
	_save_status.text = "Expedition saved" if success else "Save pending · retry or continue in this world"
	_retry.visible = not success
	_title.disabled = not success


func _retry_save() -> void:
	host._request_save("expedition_complete")


func _return_to_title() -> void:
	if not persisted:
		return
	close()
	host.title_screen.open()


func focus_root() -> Node:
	return _menu if ending else null


func close() -> void:
	if not active:
		return
	set_process(false)
	if is_instance_valid(host.space_art.wreck):
		host.space_art.wreck.show()
	host.player.camera.make_current()
	host.hud.get_node("Root").visible = _hud_visible
	host.menu_ui.visible = _menu_ui_visible
	_camera.queue_free()
	_ship.queue_free()
	_fade.queue_free()
	_menu = null
	active = false
	ending = false
	visible = false
	host.release_pause(PAUSE_ID)


func debug() -> Dictionary:
	var buttons := {}
	if ending:
		for node in _menu.get_children():
			if node is Button and node.visible:
				var position_on_screen: Vector2 = node.get_global_rect().get_center()
				buttons[String(node.name)] = [position_on_screen.x, position_on_screen.y, node.disabled]
	return {"active": active, "ending": ending, "persisted": persisted, "elapsed": elapsed, "buttons": buttons}
