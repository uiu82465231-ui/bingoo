class_name CanopyUi
extends RefCounted
## Cozy Canopy theme (Sprint 4, semi-pixel HD-2D): oak-wood frames with dark-brown pixel borders and a crisp bottom shadow, parchment
## cards, recessed sand slots, honey-amber chunky buttons, ink-brown text on parchment / cream text on wood. Status accents (heart
## red, berry orange, water blue, sage mint) are shared by the HUD. Used by every non-HUD screen (Esc menu, [I] [O] [J] [H] [8] [M]
## windows, dialogue / trade, civ journal, Beacon travel, Campfire Cooking, Title). Pure restyling: sizes, margins, callbacks and focus
## order are never touched (explicit content margins keep the old layout when a border gets thicker), and the semantic colours
## (red danger, green ok, yellow warning) pass through unchanged. Study A keeps the old look.

const WOOD := Color("6e4b30")          # outer frame fill
const WOOD_DARK := Color("3e2716")     # frame border / outline / shadow
const WOOD_HI := Color("8f6543")       # inner highlight, selected / hovered wood
const WOOD_DEEP := Color("55391f")     # recessed wood (fields, nested panels)
const PARCH := Color("f4e9d2")         # parchment panel fill (also light text on wood)
const PARCH_2 := Color("ebdcc0")       # secondary card
const SLOT := Color("d8c39e")          # recessed slot fill
const SLOT_EDGE := Color("7d5a3c")     # recessed slot border
const GLOW := Color("f5c249")          # selected-slot glow / highlight rim
const HONEY := Color("e8a849")         # chunky action button
const HONEY_HI := Color("f3bc63")      # hovered action button
const HONEY_DARK := Color("8c5319")    # action button border / bottom shadow
const INK_TEXT := Color("3a2516")      # text on parchment / honey
const INK_MUTED := Color("6b4f37")     # muted text on parchment
const CREAM_DIM := Color("d6c3a0")     # muted text on wood
const HEART := Color("d94a4a")
const BERRY := Color("d97a36")
const WATER := Color("4ba3d9")
const SAGE := Color("5e9e72")


static func active() -> bool:
	return SpriteManifest.study_id() == "B"


## A crisp pixel box: 2-3 px border, tiny corner radius, one hard bottom-shadow row, no gradient.
static func pixel_box(fill: Color, edge: Color, width := 2, shadow := WOOD_DARK, radius := 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.shadow_color = shadow
	box.shadow_size = 0
	box.shadow_offset = Vector2(0, 2)
	return box


## Oak frame (HUD panels, modal frames): dark-brown border, warm wood fill.
static func frame_box(alpha := 1.0) -> StyleBoxFlat:
	return pixel_box(Color(WOOD, alpha), WOOD_DARK, 3)


## Parchment card inside a frame (recipe cards, inventory board, detail card).
static func card_box(secondary := false) -> StyleBoxFlat:
	return pixel_box(PARCH_2 if secondary else PARCH, SLOT_EDGE, 2, Color(WOOD_DARK, 0.55))


## Recessed square slot; a selected slot gets the honey glow rim.
static func slot_box(selected := false) -> StyleBoxFlat:
	return pixel_box(SLOT, GLOW if selected else SLOT_EDGE, 3 if selected else 2, Color(0, 0, 0, 0), 2)


## Chunky action button in one state: normal | hover | pressed | disabled.
static func button_box(state := "normal") -> StyleBoxFlat:
	var fill := HONEY
	var edge := HONEY_DARK
	match state:
		"hover":
			fill = HONEY_HI
		"pressed":
			fill = Color("d2923c")
		"disabled":
			fill = Color("8a6d4e")
			edge = WOOD_DARK
	var box := pixel_box(fill, edge, 2, edge)
	box.border_width_bottom = 4 if state != "pressed" else 2
	return box


## Cozy text colour for a legacy neon label colour (cyan / mint / blue / violet text drawn for the old navy look).
## Warm colours (red, orange, yellow) and neutral light text keep their meaning; everything else is remapped by hue.
static func cozy_text(c: Color) -> Color:
	if not active():
		return c
	if c.s < 0.22:
		return Color(PARCH, c.a)                       # bluish-white body text -> cream
	var h := c.h
	if h < 0.17 or h > 0.93:
		return c                                      # red / orange / yellow: danger, warning, hunger stay as authored
	if h < 0.28:
		return Color(GLOW, c.a)                       # yellow-green -> honey
	if h < 0.45:
		return Color(Color("b9e4a4"), c.a)            # ok / success greens -> soft sage-light
	if h < 0.72:
		return Color(GLOW if c.s > 0.35 else PARCH, c.a)   # cyan / blue headings -> honey (soft ones cream)
	return Color(Color("eed2b0"), c.a)                # violet / magenta -> warm sand


## Style a legacy button (dark-blue / teal "on" / red danger fills with a bright text colour) in the cozy look.
## Returns false in study A so the caller keeps its own styling. Margins stay at the old 8 px.
static func legacy_button(b: Button, bg: Color, fg: Color) -> bool:
	if not active():
		return false
	var danger := bg.r > bg.g + 0.08 and bg.r > bg.b + 0.04 and bg.v > 0.18
	var on := _is_teal(bg) or (bg.g > bg.r + 0.06 and bg.g >= bg.b - 0.02 and bg.v > 0.28)
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var text := INK_TEXT
	if danger:
		normal = pixel_box(Color("9a443c"), WOOD_DARK, 2, WOOD_DARK)
		hover = pixel_box(Color("b2564c"), GLOW, 2, WOOD_DARK)
		text = PARCH
	elif on:
		normal = pixel_box(WOOD_HI, GLOW, 2, WOOD_DARK)
		hover = pixel_box(WOOD_HI.lightened(0.12), GLOW, 2, WOOD_DARK)
		text = PARCH
	else:
		normal = button_box("normal")
		hover = button_box("hover")
	for box in [normal, hover]:
		box.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", button_box("pressed") if not (danger or on) else hover)
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", text)
	b.add_theme_color_override("font_pressed_color", text)
	return true


## Restyle a StyleBoxFlat the screens built with their own (semantic) colours.
static func apply(box: StyleBoxFlat) -> StyleBoxFlat:
	if not active():
		return box
	var bg := box.bg_color
	var edge := box.border_color
	var semantic := bg.s > 0.50 and bg.v > 0.28 and not _is_teal(bg)   # red / green / yellow state fills stay as authored
	if _is_teal(bg):
		# selected tab / toggle / slot: lighter wood with the honey glow rim
		box.bg_color = Color(WOOD_HI, bg.a)
		box.border_color = Color(GLOW, maxf(edge.a, 0.95))
	elif not semantic:
		box.bg_color = Color((WOOD_DEEP if bg.v < 0.12 else WOOD).lerp(bg, 0.12), bg.a)
		box.border_color = _edge(edge)
	else:
		box.border_color = _edge(edge)
	# thicker pixel border without moving content: freeze the margins the old border implied first
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if box.get_content_margin(side) < 0.0:
			box.set_content_margin(side, box.get_margin(side))
	if box.border_width_left > 0 and box.border_width_left < 2:
		box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(WOOD_DARK, 0.7)
	box.shadow_size = 0
	box.shadow_offset = Vector2(0, 2)
	return box


static func _is_teal(c: Color) -> bool:
	return c.v > 0.25 and c.g > c.r + 0.12 and c.b > c.r + 0.08 and c.s > 0.35 and c.s < 0.80 and absf(c.g - c.b) < 0.18


static func _edge(edge: Color) -> Color:
	var a := edge.a
	if edge.r > edge.b + 0.10:   # warm borders (amber / gold / warning) -> honey glow
		return Color(GLOW if edge.v > 0.82 else HONEY, a)
	return Color(WOOD_DARK, maxf(a, 0.9))   # cool / cyan / mint frames -> the dark oak border


## Restyle a panel another system built with its own `panel` StyleBoxFlat (Star Map, Build Mode strip) without touching its layout.
static func restyle_panel(panel: Control) -> void:
	if panel == null or not active() or panel.has_meta("canopy_ui"):
		return
	var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb == null:
		return
	panel.set_meta("canopy_ui", true)
	panel.add_theme_stylebox_override("panel", apply(sb.duplicate() as StyleBoxFlat))


static func focus(button: Button) -> void:
	if not active():
		return
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = GLOW
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", rim)


## One Theme for every child of a screen layer that has no theme of its own (also covers controls created later by a tab switch).
static func install(layer: CanvasLayer) -> void:
	if not active():
		return
	var theme := Theme.new()
	var original := ThemeDB.get_default_theme()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := button_box(state)
		if state == "focus":
			box = StyleBoxFlat.new()
			box.set_corner_radius_all(3)
			box.set_border_width_all(2)
			box.draw_center = false
			box.border_color = GLOW
		var src := original.get_stylebox(state, "Button")   # keep the engine minimum sizes: small-screen layouts stay as tested
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, src.get_margin(side))
		theme.set_stylebox(state, "Button", box)
		if state == "focus":
			theme.set_stylebox(state, "LineEdit", box)
			theme.set_stylebox(state, "TextEdit", box)
	theme.set_color("font_color", "Button", INK_TEXT)
	theme.set_color("font_hover_color", "Button", INK_TEXT)
	theme.set_color("font_focus_color", "Button", INK_TEXT)
	theme.set_color("font_pressed_color", "Button", INK_TEXT)
	theme.set_color("font_disabled_color", "Button", CREAM_DIM)
	theme.set_color("font_color", "Label", PARCH)
	var field := slot_box()
	field.set_content_margin_all(4)
	theme.set_stylebox("normal", "TextEdit", field)
	theme.set_stylebox("read_only", "TextEdit", field)
	theme.set_stylebox("normal", "LineEdit", field)
	for kind in ["TextEdit", "LineEdit"]:
		theme.set_color("font_placeholder_color", kind, INK_MUTED)
		theme.set_color("font_color", kind, INK_TEXT)
		theme.set_color("caret_color", kind, INK_TEXT)
	theme.set_color("font_readonly_color", "TextEdit", INK_TEXT)
	theme.set_color("selection_color", "LineEdit", Color(GLOW, 0.55))
	for child in layer.get_children():
		if child is Control and not child.theme:
			child.theme = theme
