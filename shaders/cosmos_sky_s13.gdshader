shader_type sky;
// Sprint 13: deep starry cosmos background (stars, indigo / teal nebula band, ringed gas planet). Screen-space for the
// orthographic camera: it samples the cosmos baked once by SpaceArtControllerS13 (shaders/cosmos_bake_s13.gdshader), so the
// full-screen sky pass is one texture fetch. The radiance pass (unused: ambient is a colour, reflections are off) is flat.
uniform sampler2D cosmos : filter_nearest, repeat_disable;   // raw values: the bake wrote them unconverted

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.03, 0.03, 0.08);
	} else {
		COLOR = texture(cosmos, SCREEN_UV).rgb;
	}
}
