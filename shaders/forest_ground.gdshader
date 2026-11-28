shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Subtle procedural alien forest ground shader to break up flat rectangular floors.
uniform vec4 soil_color : source_color = vec4(0.11, 0.12, 0.13, 1.0);
uniform vec4 moss_color : source_color = vec4(0.06, 0.18, 0.18, 1.0);
uniform vec4 accent_glow : source_color = vec4(0.08, 0.34, 0.36, 1.0);
uniform float noise_scale : hint_range(0.5, 20.0) = 4.5;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.88;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * (noise_scale * 0.12);
	float n_large = noise2d(p);
	float n_fine = noise2d(p * 3.2 + vec2(4.7, 2.3));
	float blend = clamp(n_large * 0.72 + n_fine * 0.28, 0.0, 1.0);

	vec3 col = mix(soil_color.rgb, moss_color.rgb, smoothstep(0.32, 0.74, blend));
	float biolum_vein = smoothstep(0.80, 0.94, n_fine * n_large * 1.45);

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	EMISSION = accent_glow.rgb * biolum_vein * 0.35;
}
