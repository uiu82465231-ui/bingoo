shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Continuous World-XZ Semi-Pixel HD-2D night alien ground for Seeded Frontier.
// Every wash, moss patch, and stone grain is sampled from world_pos.xz so
// adjacent chunks and partial border strips join with ZERO visible seams!
uniform vec3 forest_base : source_color = vec3(0.085, 0.125, 0.175);
uniform vec3 forest_moss : source_color = vec3(0.115, 0.215, 0.210);
uniform vec3 wetland_base : source_color = vec3(0.065, 0.155, 0.185);
uniform vec3 wetland_moss : source_color = vec3(0.105, 0.265, 0.255);
uniform vec3 highland_base : source_color = vec3(0.115, 0.105, 0.215);
uniform vec3 highland_accent : source_color = vec3(0.175, 0.145, 0.285);
uniform vec3 shade_col : source_color = vec3(0.045, 0.065, 0.110);
uniform bool canopy = false;
uniform float roughness_val : hint_range(0.4, 1.0) = 0.94;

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
	vec2 p = world_pos.xz;
	// Lightweight continuous world-XZ biome blending (4 cheap noise lookups total -> smooth on WebGL/SwiftShader)
	float moist = noise2d(p * 0.045 + vec2(3.1, 7.4));
	float elev = noise2d(p * 0.042 + vec2(19.7, 2.3));
	float w_wet = smoothstep(0.46, 0.64, moist);
	float w_hi = smoothstep(0.48, 0.66, elev) * (1.0 - w_wet * 0.7);

	float patch_n = noise2d(p * 0.22);
	float wash = smoothstep(0.42, 0.64, patch_n);
	vec3 c_for = mix(forest_base, forest_moss, wash);
	vec3 c_wet = mix(wetland_base, wetland_moss, wash);
	vec3 c_hi = mix(highland_base, highland_accent, wash);
	vec3 col = mix(c_for, c_hi, w_hi);
	col = mix(col, c_wet, w_wet);

	// Soft shade hollows & subtle semi-pixel soil grain (continuous across seams)
	float shade_pool = smoothstep(0.42, 0.26, patch_n);
	col = mix(col, shade_col, shade_pool * 0.48);

	vec2 q = vec2(p.x * 0.8 + p.y * 0.6, -p.x * 0.6 + p.y * 0.8);
	float grain = noise2d(floor(q * 3.5) * 0.35 + q * 0.45);
	col *= 0.92 + 0.16 * grain;

	// Faint bioluminescent lichen flecks in wet/forest soil
	float fleck = smoothstep(0.92, 0.98, hash21(floor(p * 2.2) + vec2(4.2, 8.8)));
	if (canopy) {
		// Break large square flecks into irregular sprays on a common world grid.
		fleck *= step(.68,hash21(floor(p*vec2(13.,21.))));
		col += vec3(.052,.034,.049)*step(.86,hash21(floor(q*vec2(7.,17.))))*grain;
	}
	col += vec3(0.06, 0.20, 0.18) * fleck * (0.35 + 0.65 * w_wet);

	// Broken light catching damp soil, continuous through streamed chunk seams.
	vec2 bank = floor(p * vec2(6.0, 22.0));
	float glint = smoothstep(0.962, 0.997, hash21(bank));
	float wet = w_wet * (0.42 + 0.58 * wash);
	col += vec3(0.012, 0.055, 0.064) * wet;
	EMISSION = vec3(0.038, 0.21, 0.19) * glint * wet;
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.14;
}
