shader_type sky;
// Sprint 13: deep starry cosmos background (stars, indigo / teal nebula band, ringed gas planet). Screen-space for the
// orthographic camera; the radiance pass (unused: ambient comes from a colour, reflections are off) gets the flat base colour.
#include "res://shaders/cosmos_s13.gdshaderinc"

uniform float pixel_cell = 3.0;
uniform vec3 planet = vec3(0.78, 0.30, 0.20);
uniform vec2 view_size = vec2(1280.0, 720.0);   // sky shaders have no SCREEN_PIXEL_SIZE: the controller keeps this current

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.03, 0.03, 0.08);
	} else {
		vec2 res = max(view_size, vec2(1.0));
		COLOR = c13_cosmos(SCREEN_UV * res, res, pixel_cell, planet);
	}
}
