shader_type canvas_item;
render_mode unshaded;
// Sprint 13 orbital horizon: the fixed 45 deg orthographic camera never sees a horizon, so the far (top) edge of the view
// gets a thin band of the cosmos (stars, nebula, the ringed gas planet rising over the rim) that fades into a cool soft haze
// over the far ground (screen-space distance fog). Drawn over the world, under the HUD, never takes mouse input.
// The cosmos itself is baked once (shaders/cosmos_bake_s13.gdshader); the band only samples it.
uniform sampler2D cosmos : filter_nearest, repeat_disable;   // raw values: the bake wrote them unconverted

uniform float band_h = 0.13;      // fraction of the screen height that is open sky
uniform float fade_h = 0.07;      // sky -> haze fade
uniform float haze_h = 0.16;      // haze reach below the band
uniform vec4 haze_col : source_color = vec4(0.10, 0.12, 0.24, 0.42);
uniform vec4 rim_col : source_color = vec4(0.35, 0.85, 0.92, 0.55);
uniform float pixel_cell = 3.0;
uniform vec2 view_size = vec2(1280.0, 720.0);

void fragment() {
	// The rect only covers the top band (anchor_bottom = band_h + fade_h + haze_h); positions come from the screen so the
	// pattern is the same whatever the rect size. The baked cosmos is sampled only where open sky shows; the haze is cheap.
	vec2 res = view_size;
	vec2 px = SCREEN_UV * res;
	float y = floor(px.y / pixel_cell) * pixel_cell / res.y;
	float sky_a = 1.0 - smoothstep(band_h, band_h + fade_h, y);
	float rim = exp(-pow((y - (band_h + fade_h * 0.45)) / 0.012, 2.0)) * rim_col.a;
	float haze_a = haze_col.a * (1.0 - smoothstep(band_h, band_h + fade_h + haze_h, y));
	vec3 col = haze_col.rgb;
	if (sky_a > 0.0) {
		col = mix(col, texture(cosmos, SCREEN_UV).rgb, sky_a);
	}
	col = mix(col, rim_col.rgb, rim * (1.0 - sky_a * 0.6));
	COLOR = vec4(col, max(sky_a, max(haze_a, rim)));
}
