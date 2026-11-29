shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Bioluminescent vine archway shimmer & hanging spore veil (Compatibility / WebGL 2 safe).
uniform vec4 vine_color : source_color = vec4(0.08, 0.34, 0.38, 0.72);
uniform vec4 glow_color : source_color = vec4(0.30, 0.98, 0.88, 0.95);
uniform float pulse_speed : hint_range(0.2, 4.0) = 1.6;
uniform float strand_density : hint_range(3.0, 18.0) = 9.0;

void fragment() {
	// Vertical hanging tendril strands with soft bottom fade
	float wave = sin(UV.x * strand_density * 6.28318 + sin(UV.y * 4.5 + TIME * 0.9) * 0.6);
	float strand = smoothstep(0.35, 0.85, wave);
	float vertical_fade = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));

	// Hanging glowing droplets moving slowly down the vines
	float drop_phase = fract(UV.y * 2.5 - TIME * 0.22 + floor(UV.x * strand_density) * 0.37);
	float droplet = smoothstep(0.84, 0.96, drop_phase) * strand;

	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed + UV.x * 5.0);
	float alpha = clamp((strand * 0.42 + droplet * 0.75) * vertical_fade, 0.0, 0.92);
	if (alpha <= 0.02) {
		discard;
	}

	ALBEDO = mix(vine_color.rgb, glow_color.rgb, clamp(droplet * 1.1 + 0.35 * pulse, 0.0, 1.0));
	ALPHA = alpha;
}
