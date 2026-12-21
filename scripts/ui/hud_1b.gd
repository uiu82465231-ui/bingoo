class_name Hud1B
extends CanvasLayer
## Phase 1B HUD: HP, flashlight charge + cells, Lumen's job, station, trip
## objective, interaction prompt, bag/locker with item icons, Beacon/Pod
## status, toasts and the 1A reticle. Built in code with anchors so it holds
## at 1280x720 and in small windows (min ~800x450).

## Sprint 4 cozy palette (CanopyUi): cream / honey text on oak frames, soft status accents, no neon.
const MINT := Color("b9e4a4")      # soft sage-light (was neon mint)
const AMBER := CanopyUi.GLOW
const VIOLET := Color("e2c3ea")
const INK_OUTLINE := Color("2b1a0e")   # dark-oak text outline
const WEATHER_BLUE := Color("a9dcf5")
const MinimapWidgetScript := preload("res://scripts/ui/minimap_widget.gd")

var reticle: TextureRect
var _toast: Label
const LOW_LAMP_S := 4.0
var _toast_left := 0.0
var _warn_left := 0.0   # 4W-03B: while > 0 an ordinary toast waits instead of replacing the warning
var _toast_queue: Array[Dictionary] = []
var _toast_history: Array[String] = []
var _ship_hud := preload("res://scripts/ui/ship_hud.gd").new()
var _objective: Label
var _guardian_panel: PanelContainer
var _guardian_title: Label
var _guardian_rows: Label
var _guardian_goal: Label
var _guardian_sig := ""
## Phase 4V: last Guardian summary shown (QA).
var guardian_summary: Dictionary = {}
var _prompt: Label
var _status: Label
var suit_details: VBoxContainer
var _hp: ProgressBar
var _light: ProgressBar
var _light_label: Label
var _needs_row: HBoxContainer
var _hunger: ProgressBar
var _thirst: ProgressBar
var _pet: Label
var _station: Label
var _bag_row: HFlowContainer
var _locker_label: Label
var _recovery: Label
var _weather: Label          # Phase 4N: time of day / season / weather + forecast
## Sprint 11 Explore HUD ([\\]): collapses the bag strip / locker line to "Bag n/m", the Guardian tracker rows, the weather /
## region line and (through ForestLanding.set_explore_hud) the quest tracker. Settings: explore_hud.
var explore_hud := false
var _bag_caption: Label
var _weather_badge: HBoxContainer   # Sprint 9: small cozy badge while spore rain / starfall is active (hidden when clear)
var _weather_badge_dot: ColorRect
var _weather_badge_label: Label
var pet_hint := ""           # Phase 4N: Lumen's pod hint replaces the FOLLOW line while set
var debug_label: Label
var minimap
var _dive_panel: PanelContainer
var _o2_label: Label
var _o2_bar: ProgressBar
var _depth_label: Label
var _gear_label: Label
var _ug_panel: PanelContainer
var _ug_title: Label
var _ug_o2_bar: ProgressBar
var _ug_hazard: Label
var _ug_gear: Label
var _boss_panel: PanelContainer
var _boss_title: Label
var _boss_hp: ProgressBar
var _boss_status: Label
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

	var left_stack := VBoxContainer.new()
	left_stack.name = "LeftStack"
	left_stack.position = Vector2(12, 12)
	left_stack.add_theme_constant_override("separation", 8)
	left_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_stack)

	var panel := _panel(left_stack, "StatusPanel")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	# The field overlay replaces the suit rows only. Keep weather and recovery
	# in the status stack so their real height also positions the dive gauges.
	suit_details = VBoxContainer.new()
	suit_details.name = "SuitDetails"
	suit_details.add_theme_constant_override("separation", 3)
	v.add_child(suit_details)
	_label(suit_details, "STARLiT · Explorer Suit", 15, MINT)
	_hp = _bar(suit_details, CanopyUi.HEART)
	_light_label = _label(suit_details, "Flashlight", 14)
	_light = _bar(suit_details, AMBER)
	_needs_row = HBoxContainer.new()
	_needs_row.name = "NeedsRow"
	_needs_row.add_theme_constant_override("separation", 6)
	suit_details.add_child(_needs_row)
	_label(_needs_row, "Food", 11, Color("f2c48a"))
	_hunger = _bar(_needs_row, CanopyUi.BERRY)
	_hunger.custom_minimum_size = Vector2(72, 8)
	_label(_needs_row, "H2O", 11, Color("a9dcf5"))
	_thirst = _bar(_needs_row, CanopyUi.WATER)
	_thirst.custom_minimum_size = Vector2(72, 8)
	_pet = _label(suit_details, "Lumen", 14, MINT)
	_station = _label(suit_details, "Station", 13)
	_weather = _label(v, "", 13, WEATHER_BLUE)
	_weather.name = "WeatherLine"
	_weather.visible = false
	_weather_badge = HBoxContainer.new()
	_weather_badge.name = "WeatherBadgeS9"
	_weather_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_badge.add_theme_constant_override("separation", 5)
	_weather_badge.visible = false
	v.add_child(_weather_badge)
	_weather_badge_dot = ColorRect.new()
	_weather_badge_dot.name = "Dot"
	_weather_badge_dot.custom_minimum_size = Vector2(8, 8)
	_weather_badge_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_badge_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_badge.add_child(_weather_badge_dot)
	_weather_badge_label = _label(_weather_badge, "", 12, MINT)
	_weather_badge_label.name = "Text"
	_recovery = _label(v, "", 13, CanopyUi.GLOW)

	_dive_panel = _panel(left_stack, "DivePanel")
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	_dive_panel.add_child(dv)
	_o2_label = _label(dv, "O2 100 / 100", 13, WEATHER_BLUE)
	_o2_bar = _bar(dv, CanopyUi.WATER)
	_depth_label = _label(dv, "Depth 4.0m / Safe 12m", 12, Color("cfe8f5"))
	_gear_label = _label(dv, "Gear: Basic", 11, CanopyUi.CREAM_DIM)
	_dive_panel.visible = false

	_ug_panel = _panel(left_stack, "UndergroundPanel")
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 3)
	_ug_panel.add_child(uv)
	_ug_title = _label(uv, "L-1 · Luminous Caverns · -40m", 13, VIOLET)
	_ug_o2_bar = _bar(uv, CanopyUi.WATER)
	_ug_hazard = _label(uv, "Atmosphere: Clear · O2 100%", 12, MINT)
	_ug_gear = _label(uv, "UG Gear: None · [M] Map", 11, CanopyUi.CREAM_DIM)
	_ug_panel.visible = false

	_objective = Label.new()
	_objective.name = "Objective"
	_objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.offset_left = -240
	_objective.offset_right = 240
	_objective.offset_top = 12
	_objective.offset_bottom = 44
	_objective.add_theme_font_size_override("font_size", 17)
	_objective.add_theme_color_override("font_color", Color("fff2d0"))
	_objective.add_theme_color_override("font_outline_color", INK_OUTLINE)
	_objective.add_theme_constant_override("outline_size", 6)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_objective)

	_toast = Label.new()
	_toast.name = "Toast"
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -240
	_toast.offset_right = 240
	_toast.offset_top = 48
	_toast.offset_bottom = 100
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 15)
	_toast.add_theme_color_override("font_color", AMBER)
	_toast.add_theme_color_override("font_outline_color", INK_OUTLINE)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.visible = false
	root.add_child(_toast)

	var right_stack := VBoxContainer.new()
	right_stack.name = "RightStack"
	right_stack.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_stack.offset_left = -256
	right_stack.offset_right = -12
	right_stack.offset_top = 48   # Phase 4V: below the Menu [Esc] button (top-right, y 10..43)
	right_stack.add_theme_constant_override("separation", 8)
	right_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_stack)

	var inv := _panel(right_stack, "InventoryPanel")
	inv.size_flags_horizontal = Control.SIZE_SHRINK_END
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	inv.add_child(iv)
	_bag_caption = _label(iv, "Bag", 13, CanopyUi.CREAM_DIM)
	_bag_caption.name = "BagCaption"
	# Phase 4V: the bag wraps inside the right column (5-slot start, 8 with Cargo Expansion).
	inv.size_flags_horizontal = Control.SIZE_FILL
	_bag_row = HFlowContainer.new()
	_bag_row.name = "BagRow"
	_bag_row.add_theme_constant_override("h_separation", 4)
	_bag_row.add_theme_constant_override("v_separation", 2)
	iv.add_child(_bag_row)
	_locker_label = _label(iv, "Locker", 13, CanopyUi.CREAM_DIM)
	debug_label = _label(iv, "", 11, CanopyUi.CREAM_DIM)
	debug_label.name = "DebugLabel"
	debug_label.visible = false

	# Phase 4V Guardian tracker: the first planet's central goal is always visible (x/3 + next step).
	_guardian_panel = _panel(right_stack, "GuardianTracker")
	_guardian_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 1)
	_guardian_panel.add_child(gv)
	_guardian_title = _label(gv, "PLANET GUARDIANS 0/3", 13, CanopyUi.GLOW)
	_guardian_rows = _label(gv, "", 11, CanopyUi.PARCH)
	_guardian_goal = _label(gv, "", 11, MINT)
	_guardian_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guardian_goal.custom_minimum_size = Vector2(220, 0)

	var map_panel := _panel(right_stack, "MinimapPanel")
	map_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	minimap = MinimapWidgetScript.new()
	minimap.name = "Minimap"
	map_panel.add_child(minimap)

	_boss_panel = _panel(root, "BossPanel")
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -210
	_boss_panel.offset_right = 210
	_boss_panel.offset_top = 46
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	_boss_panel.add_child(bv)
	_boss_title = _label(bv, "GUARDIAN", 14, Color("ffd2c2"))
	_boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp = _bar(bv, CanopyUi.HEART)
	_boss_hp.custom_minimum_size = Vector2(360, 12)
	_boss_status = _label(bv, "", 12, CanopyUi.GLOW)
	_boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_panel.visible = false

	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -280
	_prompt.offset_right = 280
	_prompt.offset_top = -119
	_prompt.offset_bottom = -85
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.add_theme_color_override("font_color", Color("ffe6b3"))
	_prompt.add_theme_color_override("font_outline_color", INK_OUTLINE)
	_prompt.add_theme_constant_override("outline_size", 7)
	root.add_child(_prompt)
	root.add_child(_ship_hud)
	_ship_hud.setup(get_parent())

	var help := Label.new()
	help.name = "Help"
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left = 14
	help.offset_right = -14
	help.offset_top = -25
	help.offset_bottom = -4
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(CanopyUi.PARCH, 0.95))
	help.add_theme_color_override("font_outline_color", INK_OUTLINE)
	help.add_theme_constant_override("outline_size", 5)
	help.text = "WASD  Move     E  Use     LMB  Fire / mine     RMB  Lock     I  Bag     O  Craft     B  Build     M  Map     K / L  Save / load"
	help.autowrap_mode = TextServer.AUTOWRAP_OFF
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
	if ResourceLoader.exists("res://assets/sprites/starlit_night/icon_wetland_pollen.png"):
		_icons["wetland_pollen"] = load("res://assets/sprites/starlit_night/icon_wetland_pollen.png")
	for uw_id in ["aqua_crystal", "deepwater_fiber", "luminescent_pearl", "pressure_shell", "ancient_alloy"]:
		var ip := "res://assets/sprites/starlit_night/icon_%s.png" % uw_id
		if ResourceLoader.exists(ip):
			_icons[uw_id] = load(ip)
	for r4j_id in [
		"alien_wood", "basalt_core", "bio_filament", "lumina_sap", "cavern_prism",
		"shed_shell", "chitin_plate", "spore_dust", "luminous_tissue", "crystal_fragment",
		"abyssal_resin", "refined_alloy", "treated_timber", "fiber_weave", "bio_fuel_cell",
		"cutting_tool", "basic_harvester", "reinforced_mining_tool", "energy_cutter",
		"plasma_extractor", "advanced_bio_harvester",
		"cave_crystal_dust", "mycelium_cluster", "root_fiber", "deep_cavern_prism",
		"dense_mineral_core", "thermal_crystal", "obsidian_alloy", "void_alloy",
		"relic_core", "ancient_circuit", "alien_memory_crystal", "proto_tech_fragment",
		"ancient_technology_core",
		"portable_air_filter", "enhanced_explorer_lamp", "thermal_protection_module",
		"advanced_air_filter", "emergency_oxygen_canister", "deep_mining_upgrade",
	]:
		var rp := "res://assets/sprites/resources_4j/icon_%s.png" % r4j_id
		if ResourceLoader.exists(rp):
			_icons[r4j_id] = load(rp)
	# Phase 4V: early-route icons + the 4R Guardian / 4S sandbox item packs.
	for d in ["res://assets/sprites/icons_4v", "res://assets/sprites/guardians_4r", "res://assets/sprites/sandbox_4s"]:
		for f in ResourceLoader.list_directory(d):
			var fn := String(f)
			if not fn.ends_with(".png"):
				continue
			var id := fn.get_basename().trim_prefix("icon_").trim_prefix("item_")
			if not _icons.has(id):
				_icons[id] = load(d + "/" + fn)
	for file in ResourceLoader.list_directory("res://assets/sprites/studies/" + SpriteManifest.study_id()):
		if not file.begins_with("icon_") or not file.ends_with(".png"):
			continue
		var id := file.get_basename().trim_prefix("icon_")
		var icon := SpriteManifest.study_texture("icon_" + id)
		if icon: _icons[id] = icon


func _panel(parent: Control, n: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = n
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Cozy oak-wood HUD frame (study B skin via canopy_skin: dark-oak border, crisp bottom shadow); study A keeps dark glass.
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
	p.add_theme_stylebox_override("panel", preload("res://scripts/art/canopy_skin.gd").apply(sb))
	parent.add_child(p)
	return p


func _label(parent: Control, text: String, size := 14, color := CanopyUi.PARCH) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK_OUTLINE)
	l.add_theme_constant_override("outline_size", 4)
	parent.add_child(l)
	return l


func _bar(parent: Control, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(220, 10)
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Cozy pixel gauge: recessed dark-oak trough with a hard 1 px edge, flat colour fill (no gradient).
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(1)
	b.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(CanopyUi.WOOD_DARK, 0.92)
	back.set_border_width_all(1)
	back.border_color = Color(CanopyUi.WOOD_DARK.lightened(0.25), 0.9)
	back.set_corner_radius_all(1)
	b.add_theme_stylebox_override("background", back)
	parent.add_child(b)
	return b


## Phase 4N weather line in the status panel (empty text hides it).
func set_weather(text: String, color := WEATHER_BLUE) -> void:
	if _weather == null:
		return
	_weather.visible = text != "" and not explore_hud
	if _weather.text != text:
		_weather.text = text
	_weather.add_theme_color_override("font_color", color)


## Sprint 9 weather badge (spore rain / starfall). Empty text hides it; nothing is rebuilt when the text is unchanged.
func set_weather_badge(text: String, color := MINT) -> void:
	if _weather_badge == null:
		return
	var show := text != ""
	if _weather_badge.visible != show:
		_weather_badge.visible = show
	if _weather_badge_label.text != text:
		_weather_badge_label.text = text
		_weather_badge_label.add_theme_color_override("font_color", color)
		_weather_badge_dot.color = color


func weather_badge_text() -> String:
	return _weather_badge_label.text if _weather_badge != null and _weather_badge.visible else ""


func weather_text() -> String:
	return _weather.text if _weather != null and _weather.visible else ""


## 4W-03B: a hazard warning (empty lamp, no air). Ordinary toasts queue behind it; a newer warning replaces it.
func show_warning(text: String, seconds := 3.0) -> void:
	_warn_left = 0.0
	show_toast(text, seconds)
	_warn_left = seconds


func show_toast(text: String, seconds := 3.0) -> void:
	if text == "":
		return
	if _warn_left > 0.0 and _toast.visible and _toast.text != text:
		queue_notification(text, seconds)
		return
	_toast.text = text
	_toast.visible = true
	_toast_left = seconds
	if _toast_history.is_empty() or _toast_history[-1] != text:
		_toast_history.append(text)
		if _toast_history.size() > 16:
			_toast_history.pop_front()


func queue_notification(text: String, seconds := 2.8) -> void:
	if text == "":
		return
	if not _toast.visible:
		show_toast(text, seconds)
		return
	if _toast.text == text:
		return
	for item in _toast_queue:
		if String(item.text) == text:
			return
	if _toast_queue.size() < 8:
		_toast_queue.append({"text": text, "seconds": seconds})


func toast_text() -> String:
	return _toast.text if _toast.visible else ""


func prompt_text() -> String:
	return _prompt.text


func toggle_debug() -> void:
	if debug_label:
		debug_label.visible = not debug_label.visible


func is_debug_visible() -> bool:
	return debug_label != null and debug_label.visible


var suit_oxygen_ratio := -1.0
var suit_notice := ""
var suit_hazard := ""


func refresh(state: GameState1B, player: PlayerController, objective: String, prompt: String, debug: String) -> void:
	suit_oxygen_ratio = state.uw.oxygen / state.uw.max_oxygen() if state.habitat.enabled else -1.0
	suit_hazard = state.habitat.hazard if state.habitat.enabled else ""
	suit_notice = ""
	if state.habitat.enabled:
		if state.habitat.refilling:
			suit_notice = "O2 REFILLING"
		elif suit_oxygen_ratio <= 0.3:
			suit_notice = "LOW O2   [N] CAPSULE"
		elif state.habitat.charging:
			suit_notice = "SUIT CHARGING"
		elif not suit_hazard.is_empty():
			suit_notice = suit_hazard.get_slice(" · ", 0).to_upper()
		elif state.flashlight_charge / state.flashlight_capacity() <= 0.2:
			suit_notice = "LOW POWER   [Q] CELL"
	_hp.max_value = player.max_hp
	_hp.value = player.hp
	var cap := state.flashlight_capacity()
	_light.max_value = cap
	_light.value = state.flashlight_charge
	var cells := state.bag.count("battery")
	var power := ""
	if state.flashlight_charge <= 0.0:
		power = " · EMPTY"
	elif state.lamp_seconds_left() <= LOW_LAMP_S and cells == 0:
		power = " · LOW"
	_light_label.text = "Flashlight [F] %s · %ds · cells %d [Q]%s" % [
		"ON" if state.flashlight_on else "off", int(ceil(state.lamp_seconds_left())), cells, power]
	if _needs_row and state.route != null:
		_hunger.max_value = 100.0
		_hunger.value = state.route.hunger
		_thirst.max_value = 100.0
		_thirst.value = state.route.thirst
		_needs_row.visible = state.planet_id == Phase2BState.HOME
	if _dive_panel and state.uw != null:
		var show_dive := state.uw.diving and state.planet_id == Phase2BState.HOME
		_dive_panel.visible = show_dive
		if show_dive:
			var o2_max := state.uw.max_oxygen()
			_o2_bar.max_value = o2_max
			_o2_bar.value = state.uw.oxygen
			var low := state.uw.is_low_oxygen()
			_o2_label.text = "O2 %d / %d%s" % [int(ceil(state.uw.oxygen)), int(o2_max), "  LOW O2!" if low else ""]
			_o2_label.add_theme_color_override("font_color", Color("f06a5a") if low else WEATHER_BLUE)
			var over := state.uw.is_over_pressure()
			_depth_label.text = "Depth %.1fm / Safe %.0fm%s" % [state.uw.depth_m, state.uw.safe_depth_m(), "  PRESSURE!" if over else ""]
			_depth_label.add_theme_color_override("font_color", Color("f06a5a") if over else Color("cfe8f5"))
			var eq := PackedStringArray()
			for gid in UnderwaterState.GEAR_IDS:
				if state.uw.has_gear(gid):
					eq.append(gid.replace("_", " ").capitalize())
			_gear_label.text = "Gear: %s" % (", ".join(eq) if not eq.is_empty() else "Basic")
	if _ug_panel and state.ug != null:
		var show_ug := state.ug.is_underground() and state.planet_id == Phase2BState.HOME
		_ug_panel.visible = show_ug
		if show_ug:
			var ldef: Dictionary = state.ug.layer_def()
			_ug_title.text = "%s · %s · -%dm" % [String(ldef.get("short", "L-1")), String(ldef.get("name", "Cavern")), int(ldef.get("depth_m", 40))]
			_ug_o2_bar.max_value = 100.0
			var ug_air := state.ug.ug_oxygen if suit_oxygen_ratio < 0.0 else suit_oxygen_ratio * 100.0
			_ug_o2_bar.value = ug_air
			var htxt := "O2 %d%% · Clear" % int(ceil(ug_air))
			var hcol := MINT
			if state.ug.heat_exposure > 1.0:
				htxt = "O2 %d%% · EXTREME HEAT %d%%" % [int(ceil(ug_air)), int(ceil(state.ug.heat_exposure))]
				hcol = Color("e8693a")
			elif state.ug.gas_exposure > 1.0:
				htxt = "O2 %d%% · TOXIC GAS %d%%" % [int(ceil(ug_air)), int(ceil(state.ug.gas_exposure))]
				hcol = Color("b6d96a")
			elif ug_air < 35.0:
				htxt = "LOW O2 %d%% · Press [N] or find Vent!" % int(ceil(ug_air))
				hcol = Color("f06a5a")
			_ug_hazard.text = htxt
			_ug_hazard.add_theme_color_override("font_color", hcol)
			var gparts := PackedStringArray()
			if state.ug.has_gear("advanced_air_filter"):
				gparts.append("Adv Filter")
			elif state.ug.has_gear("portable_air_filter"):
				gparts.append("Air Filter")
			if state.ug.has_gear("thermal_protection_module"):
				gparts.append("Thermal")
			if state.ug.has_gear("enhanced_explorer_lamp"):
				gparts.append("Lamp+")
			if state.ug.has_gear("deep_mining_upgrade"):
				gparts.append("Deep Mine")
			var o2c := state.bag.count("emergency_oxygen_canister")
			if o2c > 0:
				gparts.append("O2x%d [N]" % o2c)
			_ug_gear.text = "Gear: %s · [M] Map" % (", ".join(gparts) if not gparts.is_empty() else "Basic")
	match state.pet_status:
		"following":
			_pet.text = pet_hint if pet_hint != "" else "Lumen: FOLLOW (lights the shortcut)"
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
	var opening_active := state.habitat.enabled and state.exp4q != null and not state.exp4q.opening_done
	_objective.text = "" if opening_active else objective
	_refresh_guardians(state)
	_prompt.text = prompt
	_ship_hud.refresh(state, player, _objective, _prompt, _toast, _boss_panel.visible)
	debug_label.text = debug
	var sig := JSON.stringify(state.bag.to_array())
	if sig != _bag_sig:
		_bag_sig = sig
		_rebuild_bag(state)
	_locker_label.text = "Locker: violet %d · cyan %d · cells %d" % [
		state.locker.count("ore_violet"), state.locker.count("ore_cyan"), state.locker.count("battery")]
	var bag_cap := "Bag %d/%d" % [state.bag.stacks.size(), state.bag.slots] if explore_hud else "Bag"
	if _bag_caption.text != bag_cap:
		_bag_caption.text = bag_cap
	if explore_hud and _weather.visible:
		_weather.visible = false


## Keep interaction prompt and Ship HUD offer in sync on the same physics tick interact_target updates.
func sync_prompt(prompt: String) -> void:
	if _prompt != null and _prompt.text != prompt:
		_prompt.text = prompt
	if _ship_hud != null and _ship_hud.visible and _ship_hud.offer != prompt:
		_ship_hud.offer = prompt
		_ship_hud.queue_redraw()


## Sprint 11: Explore HUD on / off (minimal HUD while exploring).
func set_explore_hud(on: bool) -> void:
	explore_hud = on
	_bag_row.visible = not on
	_locker_label.visible = not on
	if _guardian_rows != null:
		_guardian_rows.visible = not on
	if _guardian_goal != null:
		_guardian_goal.visible = not on
	if on:
		_weather.visible = false
	_bag_caption.text = "Bag" if not on else _bag_caption.text


func explore_hud_state() -> Dictionary:
	return {"on": explore_hud, "bag_row": _bag_row.visible, "locker": _locker_label.visible,
		"guardian_rows": _guardian_rows.visible if _guardian_rows != null else false, "weather": _weather.visible}


func _rebuild_bag(state: GameState1B) -> void:
	for c in _bag_row.get_children():
		c.queue_free()
	if state.bag.is_empty():
		_label(_bag_row, "empty (%d slots)" % state.bag.slots, 13, CanopyUi.CREAM_DIM)
	for s in state.bag.stacks:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bag_row.add_child(cell)
		var iid := String(s.item_id)
		if _icons.get(iid) != null:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = _icons.get(iid)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(26, 26)
			cell.add_child(tr)
		else:
			cell.add_child(_icon_chip(iid))
		_label(cell, "x%d" % int(s.count), 13)


func _process(delta: float) -> void:
	_warn_left = maxf(0.0, _warn_left - delta)
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			if not _toast_queue.is_empty():
				var nxt: Dictionary = _toast_queue.pop_front()
				show_toast(String(nxt.text), float(nxt.seconds))
			else:
				_toast.visible = false


func set_reticle(mouse: Vector2, blocked: bool) -> void:
	reticle.position = mouse - reticle.size * 0.5
	reticle.texture = _tex_blocked if blocked else _tex_clear


func refresh_boss(boss) -> void:
	if _boss_panel == null:
		return
	if boss == null or not is_instance_valid(boss):
		_boss_panel.visible = false
		if _toast:
			_toast.offset_top = 52
		return
	var is_aethron := boss is AethronBoss
	var defeated: bool = boss.boss_state == GuardianBoss.BossState.DEFEATED
	if defeated:
		_boss_panel.visible = false
		if _toast:
			_toast.offset_top = 52
		return
	_boss_panel.visible = true
	if _toast:
		_toast.offset_top = 128
	_boss_title.text = "%s  ·  %s" % [boss.display_name, boss.phase_title()]
	_boss_hp.max_value = boss.max_hp
	_boss_hp.value = boss.hp
	if is_aethron:
		var ab := boss as AethronBoss
		if ab.weak_point_open:
			_boss_status.text = "HP %d / %d  ·  CORE EXPOSED (1.75x DMG)" % [int(ceil(ab.hp)), int(ceil(ab.max_hp))]
			_boss_status.add_theme_color_override("font_color", CanopyUi.GLOW)
		elif ab.shield_active:
			_boss_status.text = "HP %d / %d  ·  ENERGY SHIELD ACTIVE (25%% DMG)" % [int(ceil(ab.hp)), int(ceil(ab.max_hp))]
			_boss_status.add_theme_color_override("font_color", WEATHER_BLUE)
		elif ab.attack_warning != "":
			_boss_status.text = "HP %d / %d  ·  ! INCOMING: %s" % [int(ceil(ab.hp)), int(ceil(ab.max_hp)), ab.attack_warning]
			_boss_status.add_theme_color_override("font_color", Color("f06a5a"))
		else:
			_boss_status.text = "HP %d / %d" % [int(ceil(ab.hp)), int(ceil(ab.max_hp))]
			_boss_status.add_theme_color_override("font_color", CanopyUi.PARCH)
		return
	var base_armor := 0.90 if boss.host.state.habitat.enabled else float(boss.def.get("armor", 1.0))
	var scanned: bool = boss.host != null and boss.host.state.guardians.is_scanned(boss.guardian_id)
	if boss.weak_point_open:
		_boss_status.text = "HP %d / %d  ·  WEAK POINT EXPOSED (1.75x DMG)" % [int(ceil(boss.hp)), int(boss.max_hp)]
		_boss_status.add_theme_color_override("font_color", CanopyUi.GLOW)
	elif boss.attack_warning != "":
		_boss_status.text = "HP %d / %d  ·  ! INCOMING: %s" % [int(ceil(boss.hp)), int(boss.max_hp), boss.attack_warning]
		_boss_status.add_theme_color_override("font_color", Color("f06a5a"))
	elif base_armor < 0.99 and not scanned:
		_boss_status.text = "HP %d / %d  ·  ARMORED (%d%% DMG)" % [int(ceil(boss.hp)), int(boss.max_hp), int(round(base_armor * 100.0))]
		_boss_status.add_theme_color_override("font_color", Color("cfe8f5"))
	else:
		_boss_status.text = "HP %d / %d" % [int(ceil(boss.hp)), int(boss.max_hp)]
		_boss_status.add_theme_color_override("font_color", CanopyUi.PARCH)


func _refresh_guardians(state: GameState1B) -> void:
	if _guardian_panel == null or state.guardians == null:
		return
	if state.habitat.enabled:
		var expedition_sig := "space|%s|%d|%s" % [JSON.stringify(state.guardians.records),
			state.habitat.installed.size(), str(state.habitat.expedition_complete)]
		if expedition_sig == _guardian_sig:
			return
		_guardian_sig = expedition_sig
		guardian_summary = state.guardians.progress_summary("locked")
		_guardian_title.text = "SHIP REPAIR %d/3" % state.habitat.installed.size()
		var expedition_rows: PackedStringArray = []
		for gid: String in ExpeditionS15.ENCOUNTERS:
			var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
			var prefix := "[x]" if state.guardians.is_defeated(gid) else "[ ]"
			expedition_rows.append("%s %s" % [prefix, encounter.name])
		_guardian_rows.text = "\n".join(expedition_rows)
		_guardian_goal.text = "Expedition Complete" if state.habitat.expedition_complete else "Ship Repair Console"
		return
	var cap := String(state.guardian4r.capsule_state) if state.guardian4r != null else "locked"
	var sig := "%s|%s|%s" % [JSON.stringify(state.guardians.records), cap, state.planet_id]
	if sig == _guardian_sig:
		return
	_guardian_sig = sig
	guardian_summary = state.guardians.progress_summary(cap)
	_guardian_title.text = "PLANET GUARDIANS %d/%d" % [int(guardian_summary.defeated), int(guardian_summary.total)]
	var lines: Array[String] = []
	for r in guardian_summary.rows:
		var mark := "[x]" if bool(r.defeated) else ("[!]" if bool(r.discovered) else "[ ]")
		lines.append("%s %s%s" % [mark, String(r.name), "" if bool(r.defeated) or not bool(r.discovered) else " · found"])
	_guardian_rows.text = "\n".join(lines)
	_guardian_goal.text = String(guardian_summary.goal)


## Phase 4V: an item with no icon art still gets a readable chip (two initials) instead of an empty slot.
var missing_icons: Dictionary = {}


func _icon_chip(item_id: String) -> Control:
	missing_icons[item_id] = true
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(26, 26)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	var hue := float(item_id.hash() % 360) / 360.0
	sb.bg_color = Color.from_hsv(absf(hue), 0.45, 0.45)
	sb.set_corner_radius_all(5)
	sb.border_color = CanopyUi.WOOD_DARK
	sb.set_border_width_all(1)
	pc.add_theme_stylebox_override("panel", sb)
	var parts := item_id.split("_", false)
	var ini := (parts[0].substr(0, 1) + (parts[1].substr(0, 1) if parts.size() > 1 else parts[0].substr(1, 1))).to_upper()
	var l := _label(pc, ini, 11, Color(1, 1, 1))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return pc
