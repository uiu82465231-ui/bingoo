shader_type spatial;
// Greybox surface with a faint 1 m world-space grid (works on floor, ramp, walls).

uniform vec3 base_color : source_color = vec3(0.42, 0.48, 0.60);
uniform vec3 line_color : source_color = vec3(0.70, 0.76, 0.88);
uniform float line_strength : hint_range(0.0, 1.0) = 0.35;
uniform float cell_size = 1.0;
uniform float line_width : hint_range(0.0, 0.2) = 0.025;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 p) {
	vec2 c = p / cell_size;
	vec2 d = abs(fract(c + 0.5) - 0.5);
	vec2 aa = max(fwidth(c), vec2(0.0001));
	vec2 l = 1.0 - smoothstep(vec2(line_width), vec2(line_width) + aa * 1.5, d);
	return max(l.x, l.y);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	float g = grid_line(p);
	ALBEDO = mix(base_color, line_color, g * line_strength);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.2;
}
