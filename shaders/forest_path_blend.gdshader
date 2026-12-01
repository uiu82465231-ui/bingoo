shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Soft-edged alien soil/moss path overlay so dirt clearing rectangles dissolve organically into surrounding ground.
uniform vec3 color_a : source_color = vec3(0.27, 0.21, 0.15);
uniform vec3 color_b : source_color = vec3(0.36, 0.28, 0.19);
uniform vec3 moss : source_color = vec3(0.22, 0.27, 0.17);
uniform float scale = 0.9;
uniform float roughness_value = 0.95;
// Painted-forest pass: larger edge wobble plus grass "bites" (world space) so
// trail edges break up instead of reading as cut lines. Defaults keep the
// original look.
uniform float edge_wobble = 1.0;
uniform float bite = 0.0;
uniform vec3 edge_tint : source_color = vec3(0.0, 0.0, 0.0);
uniform float edge_tint_amount = 0.0;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * scale;
	float n = noise(p) * 0.6 + noise(p * 2.7) * 0.3 + noise(p * 7.1) * 0.1;
	float m = smoothstep(0.55, 0.8, noise(p * 0.6 + 13.0));
	vec3 c = mix(color_a, color_b, n);
	c = mix(c, moss, m * 0.7);

	float edge_noise = ((noise(wpos.xz * 0.85) - 0.5) * 0.14 + (noise(wpos.xz * 2.3) - 0.5) * 0.06) * edge_wobble;
	edge_noise -= smoothstep(0.55, 0.8, noise(wpos.xz * 4.3 + 11.0)) * bite;
	float mx = min(UV.x, 1.0 - UV.x) + edge_noise * 0.65;
	float my = min(UV.y, 1.0 - UV.y) + edge_noise;
	float fade_x = smoothstep(0.01, 0.14, mx);
	float fade_y = smoothstep(0.01, 0.24, my);

	float a = clamp(fade_x * fade_y, 0.0, 1.0);
	c = mix(c, edge_tint, (1.0 - smoothstep(0.35, 0.9, a)) * edge_tint_amount);
	ALBEDO = c;
	ALPHA = a * 0.92;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.08;
}
