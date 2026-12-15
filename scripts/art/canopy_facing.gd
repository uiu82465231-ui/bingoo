class_name CanopyFacing
extends RefCounted
## Camera rows follow Explorer (N clockwise). Regions are immutable and shared.
static var _tiles := {}

static func frame(id: String, col: int, row: int, columns: int, size: Vector2i, rows := 8) -> Texture2D:
	if col < 0 or col >= columns or row < 0 or row >= rows:
		return null
	var key := "%s/%d/%d" % [id, col, row]
	if _tiles.has(key):
		return _tiles[key]
	var atlas := SpriteManifest.study_texture(id)
	if not atlas or atlas.get_size() != Vector2(size * Vector2i(columns,rows)):
		return null
	var tile := AtlasTexture.new()
	tile.atlas = atlas
	tile.region = Rect2(Vector2i(col,row) * size, size)
	tile.filter_clip = true
	_tiles[key] = tile
	return tile


static func heading(node: Node3D, delta: Vector3) -> int:
	var camera := node.get_viewport().get_camera_3d()
	var previous := int(node.get_meta("canopy_row", 4))
	var next := PlayerVisual.heading(delta, camera.global_basis if camera else Basis.IDENTITY, previous)
	if previous != next:
		node.set_meta("canopy_row", next)
	return next


## The original enemy disappears immediately on defeat. Only the paint survives.
static func collapse(source: Sprite3D, parent: Node3D, id: String, row: int) -> void:
	if not source or not parent or not source.is_inside_tree():
		return
	var ghost := Sprite3D.new()
	ghost.name = "CanopyAfterglow"
	ghost.billboard = source.billboard
	ghost.pixel_size = source.pixel_size
	ghost.offset = source.offset
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.texture = source.texture
	parent.add_child(ghost)
	ghost.global_transform = source.global_transform
	var tw := ghost.create_tween()
	if id != "aethron":
		for col in range(11,14):
			tw.tween_interval(.095)
			tw.tween_callback(ghost.set.bind("texture", frame("turn_"+id,col,row,14,Vector2i(224,224))))
	tw.tween_property(ghost,"modulate:a",0.0,.26)
	tw.tween_callback(ghost.queue_free)
