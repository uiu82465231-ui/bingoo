class_name Hud1B
extends CanvasLayer
## Phase 1B HUD: HP, flashlight charge + cells, Lumen's job, station, trip
## objective, interaction prompt, bag/locker with item icons, Beacon/Pod
## status, toasts and the 1A reticle. Built in code with anchors so it holds
## at 1280x720 and in small windows (min ~800x450).

const MINT := Color(0.5, 1.0, 0.82)
const AMBER := Color(1.0, 0.74, 0.36)
const VIOLET := Color(0.8, 0.6, 1.0)

var reticle: TextureRect
var _toast: Label
var _toast_left := 0.0
var _objective: Label
var _prompt: Label
var _status: Label
var _hp: ProgressBar
var _light: ProgressBar
var _light_label: Label
var _pet: Label
var _station: Label
var _bag_row: HBoxContainer
var _locker_label: Label
var _recovery: Label
var debug_label: Label
var _icons := {}
var _tex_clear: Texture2D
var _tex_blocked: Texture2D
var _bag_sig := "-"


func _ready() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := _panel(root, "StatusPanel")
	panel.position = Vector2(12, 12)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	_label(v, "STARLiT · Phase 2B", 15, MINT)
	_hp = _bar(v, Color(0.94, 0.42, 0.36))
	_light_label = _label(v, "Flashlight", 14)
	_light = _bar(v, AMBER)
	_pet = _label(v, "Lumen", 14, MINT)
	_station = _label(v, "Station", 13)
	_recovery = _label(v, "", 13, Color(1.0, 0.85, 0.5))

	_objective = Label.new()
	_objective.name = "Objective"
	_objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.offset_left = -330
	_objective.offset_right = 330
	_objective.offset_top = 12
	_objective.offset_bottom = 44
	_objective.add_theme_font_size_override("font_size", 18)
	_objective.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	_objective.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	_objective.add_theme_constant_override("outline_size", 6)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_objective)

	_toast = Label.new()
	_toast.name = "Toast"
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -330
	_toast.offset_right = 330
	_toast.offset_top = 48
	_toast.offset_bottom = 100
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 15)
	_toast.add_theme_color_override("font_color", AMBER)
	_toast.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.visible = false
	root.add_child(_toast)

	var inv := _panel(root, "InventoryPanel")
	inv.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	inv.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	inv.offset_left = -230
	inv.offset_right = -12
	inv.offset_top = 12
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	inv.add_child(iv)
	_label(iv, "Bag", 13, Color(0.75, 0.8, 0.9))
	_bag_row = HBoxContainer.new()
	_bag_row.add_theme_constant_override("separation", 6)
	iv.add_child(_bag_row)
	_locker_label = _label(iv, "Locker", 13, Color(0.75, 0.8, 0.9))
	debug_label = _label(iv, "", 11, Color(0.6, 0.65, 0.75))
	debug_label.name = "DebugLabel"
	debug_label.visible = false

	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -320
	_prompt.offset_right = 320
	_prompt.offset_top = -92
	_prompt.offset_bottom = -60
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.64))
	_prompt.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	_prompt.add_theme_constant_override("outline_size", 7)
	root.add_child(_prompt)

	var help := Label.new()
	help.name = "Help"
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left = 12
	help.offset_right = -12
	help.offset_top = -42
	help.offset_bottom = -6
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.92))
	help.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	help.add_theme_constant_override("outline_size", 5)
	help.text = "RMB move/attack · WASD override · Shift dash · LMB shoot · E use · C craft · Q insert cell · F flashlight · G drone · K save · L load · F9 new game"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.clip_text = false
	root.add_child(help)

	_status = help

	var m1 := SpriteManifest.load_default()
	_tex_clear = m1.hud_texture("clear")
	_tex_blocked = m1.hud_texture("blocked")
	reticle = TextureRect.new()
	reticle.name = "Reticle"
	reticle.texture = _tex_clear
	reticle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reticle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	reticle.size = Vector2(72, 72)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)

	var m := SpriteManifest.load_phase_1b()
	for id in ["ore_cyan", "ore_violet", "battery", "beacon"]:
		_icons[id] = m.icon_texture(id)


func _panel(parent: Control, n: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = n
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Suit field display: dark glass, hairline cyan frame, amber edge tab.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.035, 0.07, 0.8)
	sb.set_corner_radius_all(2)
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.border_color = Color(0.36, 0.88, 1.0, 0.5)
	sb.shadow_color = Color(0.2, 0.7, 1.0, 0.12)
	sb.shadow_size = 4
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _label(parent: Control, text: String, size := 14, color := Color(0.92, 0.94, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	l.add_theme_constant_override("outline_size", 4)
	parent.add_child(l)
	return l


func _bar(parent: Control, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(220, 10)
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(1)
	b.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.07, 0.12, 0.9)
	back.set_border_width_all(1)
	back.border_color = Color(color.r, color.g, color.b, 0.45)
	back.set_corner_radius_all(1)
	b.add_theme_stylebox_override("background", back)
	parent.add_child(b)
	return b


func show_toast(text: String, seconds := 3.0) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_left = seconds


func toast_text() -> String:
	return _toast.text if _toast.visible else ""


func prompt_text() -> String:
	return _prompt.text


func toggle_debug() -> void:
	if debug_label:
		debug_label.visible = not debug_label.visible


func is_debug_visible() -> bool:
	return debug_label != null and debug_label.visible


func refresh(state: GameState1B, player: PlayerController, objective: String, prompt: String, debug: String) -> void:
	_hp.max_value = player.max_hp
	_hp.value = player.hp
	var cap := state.flashlight_capacity()
	_light.max_value = cap
	_light.value = state.flashlight_charge
	_light_label.text = "Flashlight [F] %s · %ds · cells %d [Q]" % [
		"ON" if state.flashlight_on else "off", int(ceil(state.flashlight_charge)), state.bag.count("battery")]
	match state.pet_status:
		"following":
			_pet.text = "Lumen: FOLLOW (lights the shortcut)"
		"working":
			_pet.text = "Lumen: WORK (making battery cells)"
		"in_pod":
			_pet.text = "Lumen: in stasis pod (go get it)"
		_:
			_pet.text = "Lumen: resting (set a job at the pet pad)"
	var st := state.station
	if st.running and not st.is_full():
		_station.text = "Station: %d/%d cells · next %ds" % [st.stored, st.capacity, int(ceil(st.time_left_ms / 1000.0))]
	elif st.is_full():
		_station.text = "Station: FULL %d/%d cells" % [st.stored, st.capacity]
	else:
		_station.text = "Station: %d/%d cells · paused" % [st.stored, st.capacity]
	var rec := PackedStringArray()
	if state.beacon != null:
		var n := 0
		for s in state.beacon.loot:
			n += int(s.count)
		rec.append("Beacon: %d items waiting" % n)
	if state.pet_status == "in_pod":
		rec.append("Pod: Lumen waiting")
	_recovery.text = "\n".join(rec)
	_recovery.visible = not rec.is_empty()
	_objective.text = objective
	_prompt.text = prompt
	debug_label.text = debug
	var sig := JSON.stringify(state.bag.to_array())
	if sig != _bag_sig:
		_bag_sig = sig
		_rebuild_bag(state)
	_locker_label.text = "Locker: violet %d · cyan %d · cells %d" % [
		state.locker.count("ore_violet"), state.locker.count("ore_cyan"), state.locker.count("battery")]


func _rebuild_bag(state: GameState1B) -> void:
	for c in _bag_row.get_children():
		c.queue_free()
	if state.bag.is_empty():
		_label(_bag_row, "empty (%d slots)" % state.bag.slots, 13, Color(0.6, 0.65, 0.75))
	for s in state.bag.stacks:
		var tr := TextureRect.new()
		tr.texture = _icons.get(String(s.item_id))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(30, 30)
		_bag_row.add_child(tr)
		_label(_bag_row, "x%d" % int(s.count), 14)


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false


func set_reticle(mouse: Vector2, blocked: bool) -> void:
	reticle.position = mouse - reticle.size * 0.5
	reticle.texture = _tex_blocked if blocked else _tex_clear
