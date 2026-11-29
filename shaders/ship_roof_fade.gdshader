shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Translucent cutaway pass for Ship Roof canopy (Compatibility / WebGL 2 safe).
uniform vec4 hull_base : source_color = vec4(0.62, 0.65, 0.70, 1.0);
uniform vec4 hull_seam : source_color = vec4(0.24, 0.27, 0.33, 1.0);
uniform vec4 accent_amber : source_color = vec4(0.98, 0.64, 0.16, 1.0);
uniform vec2 panel_grid = vec2(4.0, 3.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.28;
uniform float roughness_val : hint_range(0.1, 1.0) = 0.52;
uniform bool show_amber_stripe = true;
uniform float roof_alpha : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	vec2 gv = fract(UV * panel_grid);
	float seam_x = step(gv.x, 0.035) + step(0.965, gv.x);
	float seam_y = step(gv.y, 0.035) + step(0.965, gv.y);
	float seam = clamp(seam_x + seam_y, 0.0, 1.0);

	vec2 cell = floor(UV * panel_grid);
	float tone = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = hull_base.rgb * (0.93 + tone * 0.12);
	col = mix(col, hull_seam.rgb, seam * 0.75);

	float stripe = 0.0;
	if (show_amber_stripe) {
		stripe = step(0.08, UV.y) * step(UV.y, 0.15) * (1.0 - seam);
		col = mix(col, accent_amber.rgb, stripe);
	}

	ALBEDO = col;
	METALLIC = metallic_val;
	ROUGHNESS = mix(roughness_val, 0.78, seam);
	EMISSION = accent_amber.rgb * stripe * 0.22 * roof_alpha;
	ALPHA = clamp(roof_alpha, 0.0, 1.0);
}
