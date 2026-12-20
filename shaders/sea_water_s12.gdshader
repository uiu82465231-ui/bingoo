shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Sprint 12B Shallow Sea sheet: luminous turquoise shallows over the pale sand floor.
// ONE shared material for every sea chunk: the pattern is periodic over 48 m (value-noise lattices taken mod 16 / 32 cells),
// and the toroidal world is 2064 m = 43 x 48 m, so a chunk drawn as an image across the world seam matches with no
// per-image uniform. Unshaded + alpha like the wetland pond; the S9 depth fog still applies (no fog_disabled).
// Sprint 13: dark bioluminescent alien teal with bright cyan glints (brightened albedo; unshaded, no emission).
uniform vec4 shallow_color : source_color = vec4(0.05, 0.32, 0.38, 0.72);
uniform vec4 deep_color : source_color = vec4(0.02, 0.11, 0.19, 0.9);
uniform vec3 glint_color : source_color = vec3(0.5, 1.0, 1.0);
uniform float speed : hint_range(0.0, 3.0) = 0.55;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Value noise on an integer lattice wrapped every `period` cells (periodic in p).
float pnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 i0 = mod(i, period);
	vec2 i1 = mod(i + 1.0, period);
	float a = hash21(i0);
	float b = hash21(vec2(i1.x, i0.y));
	float c = hash21(vec2(i0.x, i1.y));
	float d = hash21(i1);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME * speed;
	// 3 m cells, period 16 cells = 48 m: broad deeper channels between the shallows
	float depth_n = pnoise(p / 3.0, 16.0);
	float deep = smoothstep(0.38, 0.78, depth_n);
	// 1.5 m cells, period 32 cells = 48 m: drifting ripples (scrolling keeps the period)
	float r1 = pnoise(p / 1.5 + vec2(t * 0.35, -t * 0.22), 32.0);
	float r2 = pnoise(p / 1.5 + vec2(-t * 0.27 + 7.0, t * 0.31 + 3.0), 32.0);
	float ripple = (r1 + r2) * 0.5;
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, deep * 0.85);
	col += shallow_color.rgb * smoothstep(0.6, 0.84, ripple) * 0.22;
	col += glint_color * smoothstep(0.80, 0.96, r1 * r2 * 1.55) * 0.45;
	ALBEDO = col;
	ALPHA = mix(shallow_color.a, deep_color.a, deep);
}
