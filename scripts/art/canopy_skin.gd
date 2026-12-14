extends RefCounted
## Shared colours. Keep button geometry and semantic warning colours intact.

static func apply(box: StyleBoxFlat) -> StyleBoxFlat:
	if SpriteManifest.study_id() != "B":
		return box
	var bg := box.bg_color
	var edge := box.border_color
	var tint := Color("25192f") if bg.v < 0.18 else Color("623751")
	box.bg_color = Color(bg.lerp(tint, 0.78), bg.a)
	if edge.r < edge.g or edge.r < edge.b:
		box.border_color = Color(edge.lerp(Color("f8b366") if edge.v > 0.82 else Color("a16476"), 0.83), edge.a)
	box.set_corner_radius_all(3)
	return box


static func focus(button: Button) -> void:
	if SpriteManifest.study_id() != "B": return
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = Color("8bfff0")
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", rim)


# Let control-specific overrides keep their semantic colours and spacing.
# This also covers controls created later by a tab switch or inventory refresh.
static func install(layer: CanvasLayer) -> void:
	if SpriteManifest.study_id() != "B":
		return
	var theme := Theme.new()
	var palette := {"normal":["37233e","94617a"], "hover":["633953","ffbf70"],
		"pressed":["214954","98f6d8"], "disabled":["271e32","48384f"],
		"focus":["00000000","91ffdf"]}
	for state in palette:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.set_border_width_all(2 if state=="focus" else 1)
		box.draw_center = state != "focus"
		box.bg_color = Color(palette[state][0])
		box.border_color = Color(palette[state][1])
		# Use the engine's original minimum sizes to preserve small-screen layouts.
		var original := ThemeDB.get_default_theme().get_stylebox(state, "Button")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, original.get_margin(side))
		theme.set_stylebox(state, "Button", box)
		if state == "focus":
			theme.set_stylebox(state, "LineEdit", box)
			theme.set_stylebox(state, "TextEdit", box)
	theme.set_color("font_hover_color","Button",Color("fff5ce"))
	theme.set_color("font_pressed_color","Button",Color("bbffe4"))
	theme.set_color("font_disabled_color","Button",Color("baabc3"))
	theme.set_color("selection_color","LineEdit",Color("83517d"))
	for child in layer.get_children():
		if child is Control and not child.theme:
			child.theme = theme
