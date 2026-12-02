shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

uniform vec4 mist_color : source_color = vec4(0.18, 0.34, 0.48, 0.22);
uniform vec4 mist_tint : source_color = vec4(0.32, 0.72, 0.78, 0.16);
uniform float drift_speed = 0.045;
uniform float density = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	vec2 uv = UV;
	float edge = smoothstep(0.0, 0.24, uv.x) * smoothstep(1.0, 0.76, uv.x)
		* smoothstep(0.0, 0.24, uv.y) * smoothstep(1.0, 0.76, uv.y);
	vec2 p1 = uv * 4.5 + vec2(TIME * drift_speed, TIME * drift_speed * 0.45);
	vec2 p2 = uv * 8.2 - vec2(TIME * drift_speed * 0.6, -TIME * drift_speed * 0.35);
	float n = vnoise(p1) * 0.65 + vnoise(p2) * 0.35;
	float wisp = smoothstep(0.32, 0.85, n);
	vec3 col = mix(mist_color.rgb, mist_tint.rgb, smoothstep(0.45, 0.9, n));
	ALBEDO = col;
	ALPHA = wisp * edge * mist_color.a * density;
}
