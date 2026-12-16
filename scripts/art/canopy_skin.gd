extends RefCounted
## HUD skin hook (study B): the suit-field panels become oak-wood frames in the shared cozy palette (CanopyUi).
## Keeps button geometry, content margins and semantic warning colours intact; study A keeps the old look.


static func apply(box: StyleBoxFlat) -> StyleBoxFlat:
	if SpriteManifest.study_id() != "B":
		return box
	var alpha := clampf(box.bg_color.a + 0.12, 0.0, 1.0)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if box.get_content_margin(side) < 0.0:
			box.set_content_margin(side, box.get_margin(side))   # the thicker border must not move the content
	box.bg_color = Color(CanopyUi.WOOD, alpha)
	box.border_color = CanopyUi.WOOD_DARK
	box.set_border_width_all(3)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(CanopyUi.WOOD_DARK, 0.85)
	box.shadow_size = 0
	box.shadow_offset = Vector2(0, 2)
	return box


static func focus(button: Button) -> void:
	CanopyUi.focus(button)


# Let control-specific overrides keep their semantic colours and spacing.
# This also covers controls created later by a tab switch or inventory refresh.
static func install(layer: CanvasLayer) -> void:
	CanopyUi.install(layer)
