class_name CanopyUi
extends RefCounted
## Canopy B screen theme (semi-pixel HD-2D): twilight navy-indigo panels, dark ink borders, warm amber primary / active highlights,
## bioluminescent mint focus + discovery accents, ivory text. Used by every non-HUD screen (Esc menu, [I] [O] [J] [H] [8] [M] windows,
## dialogue / trade, civ journal, Beacon travel). Pure restyling: sizes, margins, callbacks and focus order are never touched, and the
## semantic colours (red danger, green ok, yellow warning) pass through unchanged. Study A keeps the old look.

const NAVY_DEEP := Color("141b2d")
const NAVY := Color("1d2742")
const NAVY_HI := Color("2b3a66")
const INK := Color("0c1021")
const AMBER := Color("ff9b3d")
const AMBER_LIGHT := Color("ffd07b")
const MINT := Color("5cf2d6")
const IVORY := Color("f4eedc")
const IVORY_DIM := Color("b9bfd3")


static func active() -> bool:
	return SpriteManifest.study_id() == "B"


## Restyle a StyleBoxFlat the screens built with their own (semantic) colours.
static func apply(box: StyleBoxFlat) -> StyleBoxFlat:
	if not active():
		return box
	var bg := box.bg_color
	var edge := box.border_color
	var semantic := bg.s > 0.50 and bg.v > 0.28 and not _is_teal(bg)   # red / green / yellow state fills stay as authored
	if _is_teal(bg):
		# selected tab / toggle / slot: lighter indigo with the amber highlight rim
		box.bg_color = Color(NAVY_HI, bg.a)
		box.border_color = Color(AMBER_LIGHT, maxf(edge.a, 0.95))
	elif not semantic:
		box.bg_color = Color((NAVY_DEEP if bg.v < 0.12 else NAVY).lerp(bg, 0.12), bg.a)
		box.border_color = _edge(edge)
	else:
		box.border_color = _edge(edge)
	box.set_corner_radius_all(3)
	return box


static func _is_teal(c: Color) -> bool:
	return c.v > 0.25 and c.g > c.r + 0.12 and c.b > c.r + 0.08 and c.s > 0.35 and c.s < 0.80 and absf(c.g - c.b) < 0.18


static func _edge(edge: Color) -> Color:
	var a := edge.a
	if edge.r > edge.b + 0.10:   # warm borders (amber / gold / warning) -> amber
		return Color(AMBER_LIGHT if edge.v > 0.82 else AMBER, a)
	if edge.g >= 0.80 and edge.r < 0.62:   # bright mint / cyan frames = discovery accent
		return Color(MINT, a)
	return Color(INK, maxf(a, 0.9))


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
	rim.border_color = MINT
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", rim)


## One Theme for every child of a screen layer that has no theme of its own (also covers controls created later by a tab switch).
static func install(layer: CanvasLayer) -> void:
	if not active():
		return
	var theme := Theme.new()
	var palette := {"normal": [NAVY, INK], "hover": [NAVY_HI, AMBER], "pressed": [NAVY_DEEP, MINT],
		"disabled": [NAVY_DEEP, Color("2a3150")], "focus": [Color(0, 0, 0, 0), MINT]}
	var original := ThemeDB.get_default_theme()
	for state in palette:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.set_border_width_all(2 if state == "focus" else 1)
		box.draw_center = state != "focus"
		box.bg_color = palette[state][0]
		box.border_color = palette[state][1]
		var src := original.get_stylebox(state, "Button")   # keep the engine minimum sizes: small-screen layouts stay as tested
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, src.get_margin(side))
		theme.set_stylebox(state, "Button", box)
		if state == "focus":
			theme.set_stylebox(state, "LineEdit", box)
			theme.set_stylebox(state, "TextEdit", box)
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_hover_color", "Button", AMBER_LIGHT)
	theme.set_color("font_focus_color", "Button", IVORY)
	theme.set_color("font_pressed_color", "Button", MINT)
	theme.set_color("font_disabled_color", "Button", IVORY_DIM.darkened(0.12))
	theme.set_color("font_color", "Label", IVORY)
	var field := StyleBoxFlat.new()
	field.bg_color = NAVY_DEEP
	field.border_color = INK
	field.set_border_width_all(1)
	field.set_corner_radius_all(3)
	field.set_content_margin_all(4)
	theme.set_stylebox("normal", "TextEdit", field)
	theme.set_stylebox("read_only", "TextEdit", field)
	theme.set_stylebox("normal", "LineEdit", field)
	for kind in ["TextEdit", "LineEdit"]:
		theme.set_color("font_placeholder_color", kind, IVORY_DIM)
	theme.set_color("font_color", "TextEdit", IVORY)
	theme.set_color("font_readonly_color", "TextEdit", IVORY)
	theme.set_color("caret_color", "TextEdit", AMBER_LIGHT)
	theme.set_color("font_color", "LineEdit", IVORY)
	theme.set_color("caret_color", "LineEdit", AMBER_LIGHT)
	theme.set_color("selection_color", "LineEdit", Color(NAVY_HI, 1.0))
	for child in layer.get_children():
		if child is Control and not child.theme:
			child.theme = theme
