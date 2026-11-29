shader_type spatial;
// Glowing pond surface (look taken from set/pond_water). Visual only; the
// pond edge is blocked by colliders.
render_mode specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.02, 0.18, 0.24);
uniform vec3 shallow : source_color = vec3(0.1, 0.55, 0.55);
uniform vec3 glow : source_color = vec3(0.2, 0.9, 0.85);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = sin(wpos.x * 2.1 + TIME * 1.3) * sin(wpos.z * 1.7 - TIME * 1.1);
	float ripple = smoothstep(0.75, 0.98, r);
	ALBEDO = mix(deep, shallow, 0.35 + 0.25 * r);
	EMISSION = glow * (0.12 + ripple * 0.5);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
}
