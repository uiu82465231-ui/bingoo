shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Painted jade river. Colour, ripples and the pale shallows along both banks
// come from world position, so the two streamed river halves (one mesh per
// chunk) meet without a seam. Compatibility / WebGL 2 safe.
uniform vec3 deep : source_color = vec3(0.19, 0.45, 0.43);
uniform vec3 shallow : source_color = vec3(0.45, 0.69, 0.60);
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.84);
uniform vec3 pebble : source_color = vec3(0.32, 0.48, 0.40);
uniform vec2 bank_x = vec2(-13.5, -11.0);
uniform float flow_speed = 0.35;
uniform float alpha_deep = 0.9;
uniform float alpha_shallow = 0.78;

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
	// Distance to the nearer bank, wobbled so the shallows are not ruled lines.
	float wob = (noise2d(vec2(p.y * 1.3, 4.0)) - 0.5) * 0.35;
	float to_bank = min(p.x - bank_x.x, bank_x.y - p.x) + wob;
	float depth = smoothstep(0.05, 0.95, to_bank);
	// Pebbles seen through the shallows (cellular-ish blobs).
	float peb = smoothstep(0.62, 0.72, noise2d(p * 3.4));
	vec3 col = mix(shallow, deep, depth);
	col = mix(col, pebble, peb * (1.0 - depth) * 0.45);
	// Flowing painted ripples (the river runs along z).
	float r1 = noise2d(vec2(p.x * 2.2, p.y * 0.9 - t));
	float r2 = noise2d(vec2(p.x * 3.7 + 3.0, p.y * 1.6 - t * 1.4));
	float band = smoothstep(0.72, 0.8, r1 * 0.6 + r2 * 0.4);
	col = mix(col, shallow * 1.12, band * 0.55);
	// Broken foam lines along the banks.
	float edge = smoothstep(0.22, 0.0, to_bank) * smoothstep(0.3, 0.55, noise2d(vec2(p.y * 2.5 - t * 0.6, p.x)));
	col = mix(col, foam, edge * 0.8);
	ALBEDO = col;
	ALPHA = mix(alpha_shallow, alpha_deep, depth);
}
