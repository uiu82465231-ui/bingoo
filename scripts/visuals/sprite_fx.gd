class_name SpriteFx
extends RefCounted
## Shared sprite configuration and one-shot VFX spawning.

## Pixel size tuned so the explorer (~190 px from boots to helmet) reads ~1.7 m.
const DEFAULT_PIXEL_SIZE := 0.009

static var _impact_frames: SpriteFrames


## Configure a character/prop sprite. Characters use a Y-axis billboard (stay
## upright, so they never clip into walls behind them) with vertical_scale set
## to 1/cos(camera pitch) so the art keeps its proportions under the 45° camera.
static func configure_character(sprite: SpriteBase3D, vertical_scale: float, pixel_size := DEFAULT_PIXEL_SIZE) -> void:
	sprite.pixel_size = pixel_size
	sprite.centered = true
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.scale = Vector3(1.0, vertical_scale, 1.0)


## Configure an emissive, camera-facing VFX sprite (alpha kept, unshaded).
static func configure_fx(sprite: SpriteBase3D, billboard: bool, pixel_size := DEFAULT_PIXEL_SIZE) -> void:
	sprite.pixel_size = pixel_size
	sprite.centered = true
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.shaded = false
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Spawn the impact flash at a confirmed collision point. Freed when finished.
static func spawn_impact(parent: Node, position: Vector3, normal: Vector3) -> AnimatedSprite3D:
	var manifest := SpriteManifest.load_default()
	if not manifest.is_valid() or parent == null or not parent.is_inside_tree():
		return null
	var fx := AnimatedSprite3D.new()
	fx.name = "ImpactFx"
	configure_fx(fx, true, 0.006)
	if _impact_frames == null:
		_impact_frames = manifest.build_sprite_frames(["vfx_impact"], "vfx_")
	fx.sprite_frames = _impact_frames
	fx.offset = manifest.sprite_offset("fx/impact_01")
	fx.no_depth_test = false
	fx.render_priority = 2
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(fx)
	fx.global_position = position + normal * 0.12
	fx.animation_finished.connect(fx.queue_free)
	fx.play(&"impact")
	return fx
