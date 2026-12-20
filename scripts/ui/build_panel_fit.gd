class_name BuildPanelFit
extends RefCounted
## Build Mode strip (OutpostController, scripts/world) at small windows: category names ran together in one line, and a 560 px strip is wider
## than a narrow viewport's safe area. Fitted from the UI side so the world script stays untouched: the labels wrap at word breaks instead of
## clipping, the category row gets separators, and the strip never exceeds the visible width. Its bottom edge (above the Quickbar) is not moved.

const MAX_W := 560.0
const SIDE_MARGIN := 12.0
const SEP := "  ·  "


static func fit(ctl: Node, viewport: Viewport) -> void:
	if ctl == null or viewport == null or not ctl.build_mode:
		return
	var panel := ctl.get("_build_panel") as PanelContainer
	if panel == null:
		return
	CanopyUi.restyle_panel(panel)
	var w := minf(MAX_W, viewport.get_visible_rect().size.x - 2.0 * SIDE_MARGIN)
	panel.offset_left = -w * 0.5
	panel.offset_right = w * 0.5
	for n in ["_build_title", "_build_mats", "_build_status", "_build_cats", "_build_hint"]:
		var l := ctl.get(n) as Label
		if l != null and l.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 0.0
	var cats := ctl.get("_build_cats") as Label
	if cats != null:
		cats.text = separate(cats.text)


## "Category [9]: [All] Basic Storage   Search: "x"" -> "Category [9]: [All]  ·  Basic  ·  Storage   Search: "x"" (idempotent).
static func separate(text: String) -> String:
	var prefix := "Category [9]: "
	if not text.begins_with(prefix) or text.contains("·"):
		return text
	var tail := ""
	var body := text.trim_prefix(prefix)
	var at := body.find("   Search:")
	if at >= 0:
		tail = body.substr(at)
		body = body.substr(0, at)
	return prefix + SEP.join(body.split(" ", false)) + tail
