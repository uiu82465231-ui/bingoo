shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Organic bioluminescent alien pond water (Compatibility / WebGL 2 safe).
uniform vec4 deep_color : source_color = vec4(0.03, 0.16, 0.28, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.52, 0.68, 0.88);
uniform vec4 glow_rim_color : source_color = vec4(0.28, 0.96, 0.92, 1.0);
uniform float ripple_speed : hint_range(0.1, 3.0) = 0.85;
uniform float shoreline_softness : hint_range(0.05, 0.45) = 0.22;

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
	vec2 centered = (UV - 0.5) * 2.0;
	float angle_warp = value_noise(centered * 2.2 + vec2(3.1, 1.7)) * 0.28 - 0.14;
	float radial = length(centered) + angle_warp;

	float shore_mask = 1.0 - smoothstep(1.0 - shoreline_softness, 1.0, radial);
	if (shore_mask <= 0.01) {
		discard;
	}

	float t = TIME * ripple_speed;
	float n1 = value_noise(UV * 7.5 + vec2(t * 0.35, -t * 0.25));
	float n2 = value_noise(UV * 12.0 - vec2(t * 0.22, t * 0.4));
	float ripple = (n1 + n2) * 0.5;

	float depth_t = clamp(radial, 0.0, 1.0);
	vec3 water_rgb = mix(deep_color.rgb, shallow_color.rgb, depth_t * 0.8 + ripple * 0.25);

	float rim = smoothstep(0.62, 0.92, radial) * shore_mask;
	float caustic = smoothstep(0.66, 0.88, ripple) * (1.0 - depth_t * 0.4);
	water_rgb += glow_rim_color.rgb * (rim * 0.48 + caustic * 0.28);

	ALBEDO = water_rgb;
	ALPHA = mix(deep_color.a, shallow_color.a, depth_t) * shore_mask;
}
