shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Painted 2.5D meadow: olive grass with muted-yellow patches and soft green
// shade pools. Every pattern is in world XZ, so tiles, caps and streamed
// chunks that share this material continue across their seams.
// Compatibility / WebGL 2 safe (value noise only, no textures).
uniform vec3 olive : source_color = vec3(0.41, 0.45, 0.23);
uniform vec3 mustard : source_color = vec3(0.57, 0.53, 0.27);
uniform vec3 shade : source_color = vec3(0.27, 0.35, 0.21);
uniform vec3 stroke_light : source_color = vec3(0.62, 0.60, 0.33);
uniform float patch_scale = 0.2;
uniform float stroke_scale = 1.6;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.95;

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

float fbm(vec2 p) {
	return noise2d(p) * 0.55 + noise2d(p * 2.03 + 7.1) * 0.3 + noise2d(p * 4.1 + 2.7) * 0.15;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	// Large painted patches: two soft-stepped levels, like gouache washes.
	float big = fbm(p * patch_scale);
	float warm = smoothstep(0.50, 0.58, big) * 0.65 + smoothstep(0.62, 0.70, big) * 0.35;
	float pool = smoothstep(0.42, 0.34, fbm(p * patch_scale * 0.9 + 19.3));
	vec3 col = mix(olive, mustard, warm);
	col = mix(col, shade, pool * 0.6);
	// Short brush strokes, stretched along a slowly turning direction.
	// Fixed diagonal so the strokes never curl into contour rings.
	vec2 q = vec2(p.x * 0.8 + p.y * 0.6, -p.x * 0.6 + p.y * 0.8);
	q = vec2(q.x * 1.1, q.y * 5.5) * stroke_scale;
	float stroke = noise2d(q) * 0.65 + noise2d(q * 2.3 + 5.0) * 0.35;
	float tuft = smoothstep(0.62, 0.8, stroke);
	col = mix(col, stroke_light, tuft * 0.12 * (1.0 - pool));
	col *= 0.96 + 0.06 * (stroke - 0.5);
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.12;
}
