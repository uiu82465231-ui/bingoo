shader_type spatial;
// Cosmetic flashlight cone. Never used for hit detection.
// Uses normal alpha blending on purpose: blend_add materials inside a visible
// SpotLight3D render solid white in the Godot 4.7 Compatibility renderer
// (seen on Mesa/llvmpipe), while blend_mix renders correctly.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.80, 0.46, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.44;
uniform float beam_length = 7.2;

varying float v_t;

void vertex() {
	// CylinderMesh is centred on its origin; +Y (top) is the apex at the lamp.
	v_t = clamp((VERTEX.y + beam_length * 0.5) / beam_length, 0.0, 1.0);
}

void fragment() {
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.65);
	ALBEDO = mix(beam_color.rgb, vec3(1.0, 0.95, 0.78), v_t * 0.45);
	ALPHA = clamp(intensity * pow(v_t, 1.35) * facing, 0.0, 0.72);
}
