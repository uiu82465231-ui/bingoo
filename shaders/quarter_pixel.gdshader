shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	// Crisp ~25% world-only semi-pixel quantization (CanvasLayer layer = -1 keeps HUD razor-sharp).
	vec2 cell = SCREEN_PIXEL_SIZE * 1.6;
	vec2 snapped = (floor(SCREEN_UV / cell) + 0.5) * cell;
	COLOR = texture(scene, snapped);
}
