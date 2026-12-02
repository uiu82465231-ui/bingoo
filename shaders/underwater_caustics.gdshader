shader_type spatial;
render_mode unshaded, depth_draw_never, blend_add, cull_disabled;

uniform vec4 caustic_color : source_color = vec4(0.18, 0.78, 0.86, 0.24);
uniform vec4 deep_color : source_color = vec4(0.32, 0.22, 0.72, 0.14);
uniform float depth_factor : hint_range(0.0, 1.0) = 0.0;
uniform float speed = 0.55;

void fragment() {
	vec2 uv = UV * 9.0;
	float t = TIME * speed;
	float w1 = sin(uv.x * 1.4 + t + sin(uv.y * 1.1 - t * 0.7));
	float w2 = cos(uv.y * 1.6 - t * 0.8 + cos(uv.x * 1.3 + t * 0.6));
	float net = pow(clamp(1.0 - abs(w1 + w2) * 0.65, 0.0, 1.0), 3.2);
	float edge = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x)
		* smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	vec3 col = mix(caustic_color.rgb, deep_color.rgb, depth_factor);
	ALBEDO = col;
	ALPHA = net * edge * mix(caustic_color.a, deep_color.a, depth_factor);
}
