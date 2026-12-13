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
