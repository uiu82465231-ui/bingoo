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
@export var occlude_fade := false
@export var occlude_min_alpha := 0.30
@export var occlude_half_width := 1.85
@export var occlude_depth := 3.6

var glow: Sprite3D
var sprite: Sprite3D
var _occlude_alpha := 1.0
var _cached_player: Node3D


func _ready() -> void:
	_rebuild()
	set_process(occlude_fade and not Engine.is_editor_hint())
	if not Engine.is_editor_hint() and not (get_parent() is CollisionObject3D):
		var fn := custom_texture.resource_path.get_file() if custom_texture else ""
		var col_r := 0.0
		var col_h := 1.8
		if fn.begins_with("tree_") or asset_key.contains("tree"):
			col_r = 0.32
		elif fn.begins_with("crystal_spire_giant"):
			col_r = 0.42
			col_h = 2.1
		if col_r > 0.0:
			var trunk := StaticBody3D.new()
			trunk.name = "SolidTrunk"
			trunk.collision_layer = 1
			var collider := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = col_r
			cylinder.height = col_h
			collider.shape = cylinder
			collider.position.y = col_h * 0.5
			trunk.add_child(collider)
			add_child(trunk)


func _process(delta: float) -> void:
	if not occlude_fade or sprite == null or Engine.is_editor_hint():
		return
	if _cached_player == null or not is_instance_valid(_cached_player):
		var sc := get_tree().current_scene
		if sc:
			_cached_player = sc.get_node_or_null("Player") as Node3D
		if _cached_player == null:
			return
	var pp := _cached_player.global_position
	var tp := global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var behind := false
	if cam != null:
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3(0.0, 0.0, -1.0)
		var right := cam.global_basis.x
		right.y = 0.0
		right = right.normalized() if right.length_squared() > 1e-4 else Vector3(1.0, 0.0, 0.0)
		var rel := pp - tp
		var depth_along := rel.dot(fwd)
		var lateral := absf(rel.dot(right))
		behind = depth_along > 0.25 and depth_along < occlude_depth and lateral < occlude_half_width
	else:
		behind = pp.z < tp.z - 0.25 and pp.z > tp.z - occlude_depth and absf(pp.x - tp.x) < occlude_half_width
	var target := occlude_min_alpha if behind else 1.0
	if absf(_occlude_alpha - target) > 0.005:
		_occlude_alpha = lerpf(_occlude_alpha, target, 1.0 - exp(-10.0 * delta))
		sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * _occlude_alpha)
		if glow and glow.visible:
			glow.modulate = Color(glow_strength, glow_strength, glow_strength, _occlude_alpha)


func current_occlude_alpha() -> float:
	return _occlude_alpha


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
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if smooth_alpha else SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = shaded
	sprite.double_sided = true
	sprite.modulate = tint
	sprite.flip_h = flip
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Dynamic camera-pitch compensation so upright 2.5D sprites match 3/4 oblique pitch cleanly.
	var pitch_rad := deg_to_rad(36.0)
	if not Engine.is_editor_hint() and get_viewport() and get_viewport().get_camera_3d():
		pitch_rad = absf(get_viewport().get_camera_3d().global_basis.get_euler().x)
	sprite.scale = Vector3(1.0, 1.0 / maxf(cos(pitch_rad), 0.2), 1.0) if upright else Vector3.ONE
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
