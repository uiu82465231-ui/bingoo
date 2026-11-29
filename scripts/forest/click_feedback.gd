extends Node3D
class_name ClickFeedback

## Purely visual feedback helpers: ground click-to-move ring, enemy target reticle, and soft contact shadows.
## Compatibility / WebGL 2 safe, zero collision shapes.

const TEX_MOVE_RING := preload("res://assets/sprites/polish_1b/ship-fx/move_ring.png")

static var _ring_tex: ImageTexture = null
static var _shadow_tex: ImageTexture = null


static func _get_ring_texture() -> ImageTexture:
	if _ring_tex != null:
		return _ring_tex
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var band := 1.0 - clampf(absf(r - 0.78) / 0.14, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, band * band))
	_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


static func _get_shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var size := 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.02, 0.03, 0.05, a * a * 0.58))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func make_contact_shadow(radius_x: float = 0.85, radius_z: float = 0.65) -> MeshInstance3D:
	## Creates a soft dark oval ground contact shadow to anchor props and characters.
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	mi.mesh = plane
	mi.position = Vector3(0.0, 0.02, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_shadow_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func spawn_move_ring(parent: Node, world_pos: Vector3, color: Color = Color(0.42, 1.0, 0.88, 0.95)) -> void:
	## Spawns an expanding ground ring at the RMB click destination.
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	mi.name = "ClickMoveRing"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mat.albedo_texture = TEX_MOVE_RING if TEX_MOVE_RING != null else _get_ring_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = world_pos + Vector3(0.0, 0.05, 0.0)
	mi.scale = Vector3(0.45, 1.0, 0.45)

	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.18, 1.0, 1.18), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.chain().tween_callback(mi.queue_free)
