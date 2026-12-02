shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Emerald-teal forest river with feathered mossy mud banks aligned to the swim boundary.
uniform vec3 deep : source_color = vec3(0.055, 0.29, 0.27);
uniform vec3 shallow : source_color = vec3(0.12, 0.48, 0.40);
uniform vec3 foam : source_color = vec3(0.55, 0.94, 0.84);
uniform vec3 pebble : source_color = vec3(0.14, 0.28, 0.25);
uniform vec2 bank_x = vec2(-13.6, -10.9);
uniform vec2 bank_z = vec2(4.5, 12.5);
uniform float flow_speed = 0.35;
uniform float alpha_deep = 0.94;
uniform float alpha_shallow = 0.84;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	float t = TIME * flow_speed;
	float wob = (noise2d(vec2(p.y * 1.4, 4.0)) - 0.5) * 0.32;
	float to_bank = min(p.x - bank_x.x, bank_x.y - p.x) + wob;
	float z_wob = (noise2d(vec2(p.x * 1.6, 9.2)) - 0.5) * 0.40;
	float to_end = min(p.y - bank_z.x, bank_z.y - p.y) + z_wob;
	float bank_alpha = smoothstep(-0.14, 0.24, to_bank) * smoothstep(-0.15, 0.55, to_end);
	if (bank_alpha <= 0.01) {
		discard;
	}

	float depth = smoothstep(0.08, 0.95, to_bank);
	float peb = smoothstep(0.62, 0.74, noise2d(p * 3.4));
	vec3 col = mix(shallow, deep, depth);
	col = mix(col, pebble, peb * (1.0 - depth) * 0.42);

	float r1 = noise2d(vec2(p.x * 2.2, p.y * 0.9 - t));
	float r2 = noise2d(vec2(p.x * 3.7 + 3.0, p.y * 1.6 - t * 1.4));
	float band = smoothstep(0.72, 0.82, r1 * 0.6 + r2 * 0.4);
	col = mix(col, shallow * 1.18, band * 0.50);

	float edge = smoothstep(0.24, 0.02, to_bank) * smoothstep(0.32, 0.58, noise2d(vec2(p.y * 2.5 - t * 0.6, p.x)));
	col = mix(col, foam, edge * 0.72);
	ALBEDO = col;
	ALPHA = mix(alpha_shallow, alpha_deep, depth) * bank_alpha;
}
