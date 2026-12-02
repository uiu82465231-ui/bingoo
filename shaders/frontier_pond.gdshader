shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Organic curved-shoreline bioluminescent Frontier pond.
// Uses the EXACT same closed-form radial contour as FrontierState.pond_radial():
//   radial <= 0.78 -> SWIM water; 0.78..1.00 -> mossy shallow bank; > 1.00 -> dry land.
uniform vec4 deep_color : source_color = vec4(0.045, 0.26, 0.28, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.11, 0.52, 0.46, 0.92);
uniform vec4 glow_rim_color : source_color = vec4(0.36, 0.96, 0.86, 1.0);
uniform vec3 mud_bank_color : source_color = vec3(0.15, 0.19, 0.18);
uniform vec3 moss_bank_color : source_color = vec3(0.14, 0.36, 0.30);
uniform float ripple_speed : hint_range(0.1, 3.0) = 0.85;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float pinch = 0.16 * sin(c.y * 3.1 + 0.6) * (c.x > 0.0 ? 1.0 : -0.6);
	vec2 w = vec2(c.x + pinch, c.y);
	float ang = atan(w.y, w.x);
	float radial = length(w) + 0.08 * sin(ang * 3.0 + 1.1) + 0.045 * cos(ang * 5.0 - 0.7);

	float outer_mask = 1.0 - smoothstep(0.92, 1.02, radial);
	if (outer_mask <= 0.01) {
		discard;
	}

	// Exact shoreline match to FrontierState.POND_WATER_RADIUS (0.78)
	float water_mask = 1.0 - smoothstep(0.75, 0.81, radial);
	float t = TIME * ripple_speed;
	float n1 = value_noise(UV * 7.5 + vec2(t * 0.28, -t * 0.22));
	float n2 = value_noise(UV * 13.5 - vec2(t * 0.18, t * 0.30));
	float ripple = (n1 + n2) * 0.5;

	float depth_t = clamp(radial / 0.78, 0.0, 1.0);
	vec3 water_rgb = mix(deep_color.rgb, shallow_color.rgb, depth_t * 0.74 + ripple * 0.26);

	// Shallow translucent rim glow + animated starlight reflections on dark water
	float rim = smoothstep(0.58, 0.78, radial) * water_mask;
	float caustic = smoothstep(0.66, 0.86, ripple) * (1.0 - depth_t * 0.30);
	float glint = smoothstep(0.82, 0.94, value_noise(UV * 20.0 + vec2(t * 0.5, t * 0.35))) * water_mask;
	water_rgb += glow_rim_color.rgb * (rim * 0.42 + caustic * 0.28) + vec3(0.65, 0.98, 1.0) * (glint * 0.38);

	// Mossy damp shoreline bank collar (0.78 .. 1.00)
	float moss_n = value_noise(UV * 10.0 + vec2(1.7, 4.3));
	vec3 bank_rgb = mix(mud_bank_color, moss_bank_color, smoothstep(0.32, 0.72, moss_n));
	float wet_edge = 1.0 - smoothstep(0.78, 0.88, radial);
	bank_rgb = mix(bank_rgb, shallow_color.rgb * 0.55, wet_edge * 0.55);

	vec3 final_rgb = mix(bank_rgb, water_rgb, water_mask);
	float final_a = mix(outer_mask * 0.92, mix(deep_color.a, shallow_color.a, depth_t), water_mask);
	ALBEDO = final_rgb;
	ALPHA = final_a;
}
