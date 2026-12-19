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
// Sprint 12A Crater Plains: 1.0 = pale slate regolith (one shared material per stream image for crater chunks).
uniform float regolith : hint_range(0.0, 1.0) = 0.0;
uniform vec3 regolith_base : source_color = vec3(0.235, 0.225, 0.300);
uniform vec3 regolith_hi : source_color = vec3(0.330, 0.315, 0.410);
// Sprint 12B macro-biome palettes: with biome_weights on, the vertex colour carries the chunk palette weights
// (r Crater Plains regolith, g Glow Forest moss-teal, b Shallow Sea pale sand, a Crystal Highlands basalt; the rest is the
// legacy noise blend above). The floor mesh blends them over 3 m at chunk edges, so there is no tile seam.
uniform bool biome_weights = false;
uniform vec3 glow_forest_base : source_color = vec3(0.05, 0.13, 0.13);
uniform vec3 glow_forest_moss : source_color = vec3(0.08, 0.22, 0.19);
uniform vec3 sand_base : source_color = vec3(0.22, 0.27, 0.32);
uniform vec3 sand_hi : source_color = vec3(0.30, 0.37, 0.42);
uniform vec3 basalt_base : source_color = vec3(0.07, 0.065, 0.09);
uniform vec3 basalt_hi : source_color = vec3(0.115, 0.105, 0.145);
uniform vec3 mineral_violet : source_color = vec3(0.30, 0.16, 0.48);
uniform vec3 mineral_cyan : source_color = vec3(0.10, 0.36, 0.42);
uniform float roughness_val : hint_range(0.4, 1.0) = 0.94;
// Sprint 2 toroidal overworld: a chunk drawn as an image across a seam is offset by a whole
// lattice vector; subtracting it samples the canonical pattern, so crossing never pops.
// wrap_size = 0 disables the seam blend (any other user of this shader is unchanged).
uniform vec2 wrap_offset = vec2(0.0);
uniform vec2 wrap_min = vec2(0.0);
uniform vec2 wrap_size = vec2(0.0);
uniform float wrap_band = 24.0;

varying vec3 world_pos;
varying vec4 bw;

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

// Large-scale noise made periodic over the wrap rectangle: inside the last `wrap_band` metres
// before the east / south edge it blends toward the samples one period back, so the value at
// the edge equals the value at the opposite edge (continuous across the seam).
float wrap_noise(vec2 p, float freq, vec2 ofs) {
	float v = noise2d(p * freq + ofs);
	if (wrap_size.x <= 0.0 || wrap_size.y <= 0.0) {
		return v;
	}
	vec2 wmax = wrap_min + wrap_size;
	float tx = clamp((p.x - (wmax.x - wrap_band)) / wrap_band, 0.0, 1.0);
	float tz = clamp((p.y - (wmax.y - wrap_band)) / wrap_band, 0.0, 1.0);
	if (tx <= 0.0 && tz <= 0.0) {
		return v;
	}
	vec2 dx = vec2(wrap_size.x, 0.0);
	vec2 dz = vec2(0.0, wrap_size.y);
	float vx = noise2d((p - dx) * freq + ofs);
	float vz = noise2d((p - dz) * freq + ofs);
	float vxz = noise2d((p - dx - dz) * freq + ofs);
	return mix(mix(v, vx, tx), mix(vz, vxz, tx), tz);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bw = biome_weights ? COLOR : vec4(regolith, 0.0, 0.0, 0.0);
}

void fragment() {
	vec2 p = world_pos.xz - wrap_offset;
	// Lightweight continuous world-XZ biome blending (4 cheap noise lookups total -> smooth on WebGL/SwiftShader)
	float moist = wrap_noise(p, 0.045, vec2(3.1, 7.4));
	float elev = wrap_noise(p, 0.042, vec2(19.7, 2.3));
	float w_wet = smoothstep(0.46, 0.64, moist);
	float w_hi = smoothstep(0.48, 0.66, elev) * (1.0 - w_wet * 0.7);

	float patch_n = wrap_noise(p, 0.22, vec2(0.0));
	float wash = smoothstep(0.42, 0.64, patch_n);
	vec3 c_for = mix(forest_base, forest_moss, wash);
	vec3 c_wet = mix(wetland_base, wetland_moss, wash);
	vec3 c_hi = mix(highland_base, highland_accent, wash);
	vec3 col = mix(c_for, c_hi, w_hi);
	col = mix(col, c_wet, w_wet);

	// Soft shade hollows & subtle semi-pixel soil grain (continuous across seams)
	float shade_pool = smoothstep(0.42, 0.26, patch_n);
	col = mix(col, shade_col, shade_pool * 0.48);
	float w_leg = clamp(1.0 - (bw.r + bw.g + bw.b + bw.a), 0.0, 1.0);
	if (w_leg < 0.999) {
		// Crater Plains: pale lunar slate with darker crater pits (no moss, no lichen)
		vec3 rc = mix(regolith_base, regolith_hi, wash);
		rc = mix(rc, regolith_base * 0.62, smoothstep(0.30, 0.16, patch_n) * 0.75);
		// Glow Forest: deep moss-teal
		vec3 fc = mix(glow_forest_base, glow_forest_moss, wash);
		fc = mix(fc, shade_col, shade_pool * 0.4);
		// Shallow Sea: warm pale sand (the sea sheet turns it into turquoise shallows)
		vec3 sc = mix(sand_base, sand_hi, wash);
		// Crystal Highlands: dark volcanic basalt
		vec3 hc = mix(basalt_base, basalt_hi, wash);
		col = col * w_leg + rc * bw.r + fc * bw.g + sc * bw.b + hc * bw.a;
	}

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
	col += vec3(0.06, 0.20, 0.18) * fleck * ((0.35 + 0.65 * w_wet) * w_leg + 0.9 * bw.g + 0.15 * bw.b);
	// Crystal Highlands: sparse violet / cyan mineral glints in the basalt
	float mineral = step(0.955, hash21(floor(p * 3.1) + vec2(9.3, 1.7)));
	col += mix(mineral_violet, mineral_cyan, step(0.5, hash21(floor(p * 3.1) + vec2(2.2, 6.1)))) * mineral * bw.a * (0.6 + 0.4 * grain);

	// Broken light catching damp soil, continuous through streamed chunk seams.
	vec2 bank = floor(p * vec2(6.0, 22.0));
	float glint = smoothstep(0.962, 0.997, hash21(bank));
	float wet = (w_wet * w_leg + 0.7 * bw.g) * (0.42 + 0.58 * wash);
	col += vec3(0.012, 0.055, 0.064) * wet;
	EMISSION = vec3(0.038, 0.21, 0.19) * glint * wet;
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.14;
}
