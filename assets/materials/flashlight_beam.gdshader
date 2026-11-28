shader_type spatial;
// Cosmetic flashlight cone. Never used for hit detection.
// Uses normal alpha blending on purpose: blend_add materials inside a visible
// SpotLight3D render solid white in the Godot 4.7 Compatibility renderer
// (seen on Mesa/llvmpipe), while blend_mix renders correctly.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.22;
uniform float beam_length = 7.0;

varying float v_t;

void vertex() {
	// CylinderMesh is centred on its origin; +Y (top) is the apex at the lamp.
	v_t = clamp((VERTEX.y + beam_length * 0.5) / beam_length, 0.0, 1.0);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(intensity * v_t * v_t * facing, 0.0, 1.0);
}
