extends Control
## Presentation only. The world owns target selection, role changes and save results.
const MINT := Color("70f5d5")
const GOLD := Color("ffcc72")
const INK := Color("091829")
const PAPER := Color("effaff")
const PLATE := Color("08172af5")
const EDGE := Color("37657b")
var signs: Array[Label3D] = []
var origins: Array[Vector3] = []
var mission := ""
var offer := ""
var notice := ""
var font: Font
var opening := false
var tip_visible := false


func setup(world: Node) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	font = get_theme_default_font()
	for station in ["CargoLocker", "BatteryStation", "PetPad", "Incubator", "CloneBay", "Cockpit"]:
		var sign := world.get_node_or_null("Level/Ship/" + station + "/Sign") as Label3D
		if sign:
			signs.append(sign)
			origins.append(sign.position)


func refresh(state: GameState1B, player: Node3D, objective: Label, prompt: Label, toast: Label, in_combat: bool) -> void:
	var pos := player.global_position
	var nearby := absf(pos.x) < 7 and pos.z > 9 and pos.z < 22 and absf(pos.y) < 2
	if nearby or visible:
		_move_signs(player, nearby)
	visible = nearby and not in_combat
	objective.visible = not visible
	prompt.visible = not visible
	# The existing toast queue relies on visible, even while rendered here.
	toast.self_modulate.a = 0.0 if visible else 1.0
	if not visible:
		return
	var message := toast.text if toast.visible else ""
	var has_banner := state.exp4q != null and not state.exp4q.current_opening_prompt().is_empty()
	var has_tip := state.exp4q != null and not state.exp4q.active_tip().is_empty()
	if opening != has_banner or tip_visible != has_tip:
		opening = has_banner
		tip_visible = has_tip
		queue_redraw()
	if mission != objective.text or offer != prompt.text or notice != message:
		mission = objective.text
		offer = prompt.text
		notice = message
		queue_redraw()


func _move_signs(player: Node3D, nearby: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var feet := camera.unproject_position(player.global_position)
	var head := camera.unproject_position(player.global_position + Vector3.UP * 1.65)
	for i in signs.size():
		var sign := signs[i]
		var station := sign.get_parent_node_3d()
		var origin := station.to_global(origins[i])
		# Separate the two signs on the left and keep Pet Pad clear of Cargo.
		var shift := Vector3.ZERO
		if nearby:
			match station.name:
				&"PetPad": shift = camera.global_basis.x * 1.08
				&"Cockpit": shift = -camera.global_basis.x * 0.85
				&"CloneBay": shift = Vector3.UP * 0.52
		origin += shift
		var anchor := camera.unproject_position(origin)
		var lift := 0.0
		if nearby:
			var overlap := 1.0 - smoothstep(100.0, 165.0, absf(anchor.x - head.x))
			# Fade out below the feet before returning to the original anchor.
			var below := anchor.y - feet.y
			var fade := smoothstep(10.0, 36.0, below) * (1.0 - smoothstep(75.0, 100.0, below))
			sign.modulate.a = 1.0 - fade * overlap
			overlap *= 1.0 - smoothstep(36.0, 75.0, below)
			var scale_y := anchor.y - camera.unproject_position(origin + Vector3.UP).y
			lift = overlap * maxf(0.0, anchor.y - head.y + 28.0) / maxf(scale_y, 1.0)
		else:
			sign.modulate.a = 1.0
		sign.global_position = origin + Vector3.UP * lift


func _plate(box: Rect2, color: Color) -> void:
	var a := box.position
	var b := box.end
	var points := PackedVector2Array([a, Vector2(b.x-9,a.y), Vector2(b.x,a.y+9),
		b, Vector2(a.x+9,b.y), Vector2(a.x,b.y-9), a])
	draw_colored_polygon(points, PLATE)
	draw_polyline(points, EDGE, 1.5, true)
	draw_rect(Rect2(a, Vector2(3,box.size.y-10)), color)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	var x := Vector2.RIGHT * radius
	var y := Vector2.DOWN * radius
	draw_colored_polygon(PackedVector2Array([center-y,center+x,center+y,center-x]),color)


func _text(at: Vector2, value: String, px: int, color: Color) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _lumen(center: Vector2, rescue: bool) -> void:
	# A stasis shell surrounds the same two-eyed sprite as the active companion.
	if rescue:
		draw_arc(center, 16, 0, TAU, 12, GOLD, 2, true)
		draw_rect(Rect2(center + Vector2(-8,15),Vector2(16,3)),GOLD)
	else:
		_diamond(center + Vector2(10,-10),4,GOLD)
	draw_rect(Rect2(center - Vector2(8,9),Vector2(16,18)),MINT)
	draw_rect(Rect2(center - Vector2(11,6),Vector2(22,12)),MINT)
	for x in [-5,2]:
		draw_rect(Rect2(center + Vector2(x,-3),Vector2(3,6)),INK)


func _draw() -> void:
	var mid := floorf(size.x * 0.5)
	var start := Vector2(mid-238, 14)
	var lines := font.get_multiline_string_size(mission,HORIZONTAL_ALIGNMENT_LEFT,404,17)
	var height := maxf(64, lines.y + 38)
	if not mission.is_empty() and (not opening or not notice.is_empty()):
		_plate(Rect2(start,Vector2(476,height)), MINT)
		var pin := start + Vector2(31,32)
		_diamond(pin,17,MINT)
		_diamond(pin,13,INK)
		_diamond(pin,6,GOLD)
		_text(start+Vector2(61,22),"MISSION",13,MINT)
		draw_line(start+Vector2(134,17),start+Vector2(453,17),EDGE,1)
		draw_multiline_string(font,start+Vector2(60,47),mission,HORIZONTAL_ALIGNMENT_LEFT,404,17,-1,PAPER)
	if not notice.is_empty():
		var width := minf(476, font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 62)
		var origin := Vector2(floorf(mid-width/2), start.y+height+7)
		var success := notice == "Game saved" or notice == "Save loaded"
		var tint := MINT if success else GOLD
		var extent := font.get_multiline_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,width-46,16)
		_plate(Rect2(origin,Vector2(width,extent.y+14)),tint)
		if success:
			draw_polyline(PackedVector2Array([origin+Vector2(13,17),origin+Vector2(19,23),origin+Vector2(29,11)]),MINT,3,true)
		else:
			_diamond(origin+Vector2(21,17),6,GOLD)
		draw_multiline_string(font,origin+Vector2(38,23),notice,HORIZONTAL_ALIGNMENT_LEFT,width-46,16,-1,tint)
	if offer.is_empty():
		return
	var use := offer.begins_with("[E] ")
	var rescue := offer.begins_with("Rescue Lumen")
	var message := offer.trim_prefix("[E] ")
	var color := GOLD if rescue else MINT
	var inset := 65 if use else 20
	var lumen := rescue or offer.begins_with("[E] Set Lumen")
	if lumen:
		inset += 40
	var width := clampf(font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+inset+26,250,680)
	var extent := font.get_multiline_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,width-inset-18,18)
	var origin := Vector2(floorf(mid-width/2),size.y - 116 - extent.y)
	_plate(Rect2(origin,Vector2(width,extent.y+28)),color)
	if use:
		draw_rect(Rect2(origin+Vector2(15,10),Vector2(34,34)),Color("28667a"))
		draw_rect(Rect2(origin+Vector2(15,8),Vector2(34,32)),MINT)
		_text(origin+Vector2(26,31),"E",19,INK)
	if lumen:
		_lumen(origin+Vector2(inset-25,25),rescue)
	draw_multiline_string(font,origin+Vector2(inset,32),message,HORIZONTAL_ALIGNMENT_LEFT,width-inset-18,18,-1,color if rescue else PAPER)
