shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;
// Phase 4U Mistfall Grotto waterfall: falling streaks scrolled in world time, a brighter core,
// soft edges and a foam band at the bottom. Stepped (quarter-pixel feel) so it matches the HD-2D art.

uniform vec4 water_deep : source_color = vec4(0.10, 0.46, 0.58, 0.78);
uniform vec4 water_light : source_color = vec4(0.36, 0.84, 0.96, 0.92);
uniform vec4 foam : source_color = vec4(0.82, 1.0, 0.97, 0.95);
uniform float speed = 1.35;
uniform float pixel_steps = 48.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = floor(UV * pixel_steps) / pixel_steps;
	float col = floor(uv.x * 22.0);
	float lane_speed = speed * (0.75 + 0.5 * hash11(col));
	float streak = fract(uv.y * 3.0 - TIME * lane_speed + hash11(col + 7.0));
	float s = smoothstep(0.55, 0.95, streak);
	float core = 1.0 - abs(uv.x - 0.5) * 2.0;
	vec4 c = mix(water_deep, water_light, clamp(s * 0.8 + core * 0.25, 0.0, 1.0));
	float edge = smoothstep(0.0, 0.12, uv.x) * (1.0 - smoothstep(0.88, 1.0, uv.x));
	float gap = step(.8, hash11(col)) * step(.48, streak);
	c.rgb *= 1.0 - .24*gap;
	float crest = .90 + .04*sin(uv.x*32.0 + floor(TIME*12.)*.65);
	float bottom = smoothstep(crest-.06, crest+.04, uv.y);
	c.rgb += foam.rgb * .25 * step(.92, streak) * step(.5, core);
	c = mix(c, foam, bottom * (0.6 + 0.4 * s));
	ALBEDO = c.rgb;
	ALPHA = c.a * edge;
}
