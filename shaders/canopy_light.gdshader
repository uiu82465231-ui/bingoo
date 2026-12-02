shader_type spatial;
render_mode unshaded, depth_draw_never, blend_add, cull_disabled;

uniform vec4 ray_color : source_color = vec4(0.32, 0.62, 0.95, 0.14);
uniform float shimmer_speed = 0.55;

void fragment() {
	vec2 uv = UV;
	float horiz = sin(uv.x * 3.14159265);
	horiz = pow(max(horiz, 0.0), 2.2);
	float vert = smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.15, uv.y);
	float beams = 0.68 + 0.32 * sin(uv.x * 14.0 + TIME * shimmer_speed) * cos(uv.x * 6.0 - TIME * shimmer_speed * 0.5);
	ALBEDO = ray_color.rgb;
	ALPHA = horiz * vert * beams * ray_color.a;
}
