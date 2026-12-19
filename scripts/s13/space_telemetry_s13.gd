class_name SpaceTelemetryS13
extends RefCounted
## Sprint 13 suit telemetry for the field HUD (drawn by scripts/art/study.gd in place of the old Explorer card). It only READS
## the live Hud1B bars, so every value, rule and test hook stays in Hud1B:
##   - Suit integrity (HP, red) on top;
##   - O2 (cyan): the dive tank while swimming, the cavern O2 while underground, else a full suit tank;
##   - Suit Power (amber): the suit lamp cell (flashlight charge, [Q] swaps a cell);
##   - Rations / H2O as the small needs row;
##   - visor-edge hazard glows (low integrity red, low O2 cyan, empty power amber), thin and only while the hazard lasts.

const O2_CYAN := Color("5ef2ff")
const PWR_AMBER := Color("ffc24d")
const HP_RED := Color("ff7666")
const RATION_GREEN := Color("a4e7a4")
const H2O_BLUE := Color("77c7fa")
const LOW := 0.3


## O2 ratio the suit shows (0..1) from the live Hud1B gauges.
static func o2_ratio(hud: Hud1B) -> float:
	if hud.suit_oxygen_ratio >= 0.0:
		return hud.suit_oxygen_ratio
	if hud._dive_panel != null and hud._dive_panel.visible and hud._o2_bar != null:
		return hud._o2_bar.ratio
	if hud._ug_panel != null and hud._ug_panel.visible and hud._ug_o2_bar != null:
		return hud._ug_o2_bar.ratio
	return 1.0


static func power_ratio(hud: Hud1B) -> float:
	return hud._light.ratio if hud._light != null else 1.0


static func hp_ratio(hud: Hud1B) -> float:
	return hud._hp.ratio if hud._hp != null else 1.0


## Active visor hazards, most urgent first: "integrity", "o2", "power".
static func hazards(hud: Hud1B) -> PackedStringArray:
	var out := PackedStringArray()
	if hp_ratio(hud) <= LOW:
		out.append("integrity")
	if o2_ratio(hud) <= LOW:
		out.append("o2")
	if power_ratio(hud) <= 0.001:
		out.append("power")
	if not hud.suit_hazard.is_empty():
		out.append("environment")
	return out


## Draw the telemetry card into `ci` (a full-rect Control). `box` is the card style, `ink` the empty bar colour.
static func draw_card(ci: CanvasItem, font: Font, hud: Hud1B, box: StyleBox, ink: Color, paper: Color, accent: Color, px_boost: int, avatar: Texture2D) -> void:
	ci.draw_style_box(box, Rect2(16, 16, 263, 98))
	if avatar != null:
		ci.draw_texture_rect(avatar, Rect2(14, 12, 72, 72), false)
	_text(ci, font, 86, 33, "EVA SUIT", 13, paper, px_boost)
	_text(ci, font, 212, 33, "%d / %d" % [hud._hp.value, hud._hp.max_value], 12, accent, px_boost)
	_bar(ci, Rect2(86, 38, 172, 5), hp_ratio(hud), ink, HP_RED)
	# O2 row: a pixel bubble icon
	_icon_o2(ci, Vector2(86, 47))
	_text(ci, font, 98, 55, "O2", 11, O2_CYAN, px_boost)
	_bar(ci, Rect2(118, 48, 140, 7), o2_ratio(hud), ink, O2_CYAN)
	# Suit Power row: a pixel bolt icon
	_icon_bolt(ci, Vector2(86, 59))
	_text(ci, font, 98, 68, "PWR", 11, PWR_AMBER, px_boost)
	_bar(ci, Rect2(126, 61, 132, 7), power_ratio(hud), ink, PWR_AMBER)
	if not hud.suit_notice.is_empty():
		_text(ci, font, 98, 82, hud.suit_notice, 10, O2_CYAN, px_boost)
	ci.draw_line(Vector2(32, 85), Vector2(262, 85), accent.darkened(0.61))
	_text(ci, font, 30, 100, SpaceThemeLabels.display("Food"), 12, paper, px_boost)
	_bar(ci, Rect2(88, 91, 54, 6), hud._hunger.ratio, ink, RATION_GREEN)
	_text(ci, font, 152, 100, "H₂O", 12, paper, px_boost)
	_bar(ci, Rect2(190, 91, 68, 6), hud._thirst.ratio, ink, H2O_BLUE)


## Thin visor-edge glows for the active hazards (stacked bands of falling alpha along the screen border).
static func draw_visor(ci: CanvasItem, size: Vector2, hud: Hud1B) -> void:
	var hz := hazards(hud)
	if hz.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	var col: Color = {"integrity": HP_RED, "o2": O2_CYAN, "power": PWR_AMBER, "environment": Color("cf9df0")}[hz[0]]
	for i in 4:
		var w := 3.0 * float(i + 1)
		var c := Color(col.r, col.g, col.b, 0.10 - 0.02 * float(i))
		ci.draw_rect(Rect2(0, 0, size.x, w), c)
		ci.draw_rect(Rect2(0, size.y - w, size.x, w), c)
		ci.draw_rect(Rect2(0, 0, w, size.y), c)
		ci.draw_rect(Rect2(size.x - w, 0, w, size.y), c)
	# corner brackets (visor reticle frame) in the hazard colour
	var k := 18.0
	var cc := Color(col.r, col.g, col.b, 0.55)
	for corner in [Vector2(6, 6), Vector2(size.x - 6, 6), Vector2(6, size.y - 6), Vector2(size.x - 6, size.y - 6)]:
		var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
		ci.draw_line(corner, corner + Vector2(k * sx, 0), cc, 2.0)
		ci.draw_line(corner, corner + Vector2(0, k * sy), cc, 2.0)


static func _text(ci: CanvasItem, font: Font, x: float, y: float, value: String, px: int, color: Color, boost: int) -> void:
	ci.draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px + boost, color)


static func _bar(ci: CanvasItem, rect: Rect2, ratio: float, ink: Color, hue: Color) -> void:
	ci.draw_rect(rect, ink)
	var r := rect
	r.size.x *= clampf(ratio, 0.0, 1.0)
	if r.size.x > 0.0:
		ci.draw_rect(r, hue)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), hue.lightened(0.35))


static func _icon_o2(ci: CanvasItem, o: Vector2) -> void:
	for p in [Vector2(2, 0), Vector2(3, 0), Vector2(1, 1), Vector2(4, 1), Vector2(0, 2), Vector2(5, 2), Vector2(0, 3), Vector2(5, 3),
			Vector2(1, 4), Vector2(4, 4), Vector2(2, 5), Vector2(3, 5), Vector2(7, 0), Vector2(8, 1), Vector2(7, 2)]:
		ci.draw_rect(Rect2(o + p * 1.5, Vector2(1.5, 1.5)), O2_CYAN)


static func _icon_bolt(ci: CanvasItem, o: Vector2) -> void:
	for p in [Vector2(4, 0), Vector2(3, 1), Vector2(2, 2), Vector2(3, 2), Vector2(4, 2), Vector2(5, 2), Vector2(4, 3), Vector2(3, 4), Vector2(2, 5)]:
		ci.draw_rect(Rect2(o + p * 1.5, Vector2(1.5, 1.5)), PWR_AMBER)
