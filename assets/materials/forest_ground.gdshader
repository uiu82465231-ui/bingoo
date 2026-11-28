shader_type spatial;
// Night forest floor: two-tone mottled soil/moss from world-space value noise.

uniform vec3 color_a : source_color = vec3(0.13, 0.17, 0.12);
uniform vec3 color_b : source_color = vec3(0.21, 0.19, 0.15);
uniform vec3 moss : source_color = vec3(0.12, 0.26, 0.18);
uniform float scale = 0.45;
uniform float roughness_value = 0.95;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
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
	ALBEDO = c;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.1;
}
