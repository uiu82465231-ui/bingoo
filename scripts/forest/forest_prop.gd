@tool
class_name ForestProp
extends Node3D
## Upright 2.5D prop from the 1B manifest (Y-billboard like the characters).
## Visual only: collision is authored separately as Godot shapes, never derived
## from the PNG size. Runs in the editor so the layout is visible there.

@export var asset_key := "forest/fern":
	set(v):
		asset_key = v
		_rebuild()
@export var pixel_size := 0.01:
	set(v):
		pixel_size = v
		_rebuild()
@export var tint := Color(1, 1, 1, 1):
	set(v):
		tint = v
		_rebuild()
@export var flip := false:
	set(v):
		flip = v
		_rebuild()
@export var custom_texture: Texture2D:
	set(v):
		custom_texture = v
		_rebuild()
@export var smooth_alpha := false:
	set(v):
		smooth_alpha = v
		_rebuild()
## Lying-flat props (none in 1B yet) would use false.
@export var upright := true
@export var shaded := true
@export var cast_shadow := true
@export var custom_pivot_px := Vector2(-1.0, -1.0)
## Night art: bright parts of the prop (same size/pivot as the texture),
## drawn unshaded on top, so glows stay lit while the body takes scene and
## flashlight light.
@export var glow_texture: Texture2D:
	set(v):
		glow_texture = v
		_rebuild()
@export var glow_strength := 1.0

var glow: Sprite3D

var sprite: Sprite3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var tex: Texture2D = custom_texture
	var off := Vector2.ZERO
	if tex != null:
		if custom_pivot_px.x >= 0.0:
			off = Vector2(float(tex.get_width()) * 0.5 - custom_pivot_px.x, custom_pivot_px.y - float(tex.get_height()) * 0.5)
		else:
			off = Vector2(0.0, float(tex.get_height()) * 0.5)
	else:
		var m := SpriteManifest.load_phase_1b()
		if not m.is_valid() or not m.has_asset(asset_key):
			return
		tex = m.texture(asset_key)
		off = m.sprite_offset(asset_key)
	if sprite == null:
		sprite = get_node_or_null("Sprite") as Sprite3D
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = "Sprite"
		add_child(sprite)   # not owned: rebuilt at runtime, never saved
	sprite.texture = tex
	sprite.offset = off
	sprite.pixel_size = pixel_size
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if upright else BaseMaterial3D.BILLBOARD_DISABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if smooth_alpha else SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = shaded
	sprite.double_sided = true
	sprite.modulate = tint
	sprite.flip_h = flip
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Same 45° compensation as the characters (camera pitch is fixed in 1B).
	sprite.scale = Vector3(1.0, 1.0 / cos(deg_to_rad(45.0)), 1.0) if upright else Vector3.ONE
	_rebuild_glow()


func _rebuild_glow() -> void:
	if glow == null:
		glow = get_node_or_null("Glow") as Sprite3D
	if glow_texture == null:
		if glow:
			glow.visible = false
		return
	if glow == null:
		glow = Sprite3D.new()
		glow.name = "Glow"
		add_child(glow)   # not owned: rebuilt at runtime, never saved
	glow.visible = true
	glow.texture = glow_texture
	glow.offset = sprite.offset
	glow.pixel_size = sprite.pixel_size
	glow.billboard = sprite.billboard
	glow.texture_filter = sprite.texture_filter
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.shaded = false
	glow.double_sided = true
	glow.flip_h = flip
	glow.modulate = Color(glow_strength, glow_strength, glow_strength, 1.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.render_priority = 1
	glow.scale = sprite.scale
	glow.position = Vector3(0, 0, 0.002)
