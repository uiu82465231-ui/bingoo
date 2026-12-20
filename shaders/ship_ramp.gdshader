shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Warm glowing amber slatted boarding ramp (Compatibility / WebGL 2 safe).
uniform vec4 frame_color : source_color = vec4(0.28, 0.30, 0.35, 1.0);
uniform vec4 slat_amber : source_color = vec4(1.0, 0.72, 0.22, 1.0);
uniform float slat_count : hint_range(3.0, 14.0) = 7.0;
uniform float glow_strength : hint_range(0.2, 2.0) = 0.95;

void fragment() {
	float edge_frame = step(UV.x, 0.09) + step(0.91, UV.x);
	float slat_uv = fract(UV.y * slat_count);
	float slat_bar = smoothstep(0.14, 0.24, slat_uv) * (1.0 - smoothstep(0.76, 0.86, slat_uv));

	// Gentle breathing pulse so the ramp clearly invites the player back to ship
	float pulse = 0.88 + 0.12 * sin(TIME * 2.2);
	float lit = slat_bar * (1.0 - clamp(edge_frame, 0.0, 1.0));

	ALBEDO = mix(frame_color.rgb, slat_amber.rgb, lit);
	METALLIC = 0.35;
	ROUGHNESS = mix(0.65, 0.25, lit);
	// Paired guide lights mark both edges without washing out the steps.
	float rail = step(0.025, min(UV.x, 1.0-UV.x)) * edge_frame;
	float guide = rail * (1.0-step(0.5, fract(UV.y*5.0)));
	ALBEDO = mix(ALBEDO, vec3(0.06,0.32,0.36), guide);
	EMISSION = slat_amber.rgb * lit * glow_strength * pulse * 0.55 + vec3(0.08,0.79,0.72)*guide;
}
