shader_type canvas_item;
render_mode unshaded;
// Sprint 13: renders the cosmos (shaders/cosmos_s13.gdshaderinc) ONCE into a SubViewport (UPDATE_ONCE, again only on a
// window resize). The sky background and the orbital horizon band then only sample that texture, so a frame never pays for
// the noise / planet maths (the Compatibility renderer draws the sky full-screen before the ground).
#include "res://shaders/cosmos_s13.gdshaderinc"

uniform float pixel_cell = 3.0;
uniform vec3 planet = vec3(0.305, 0.075, 0.068);   // left of centre: clear of the top-right HUD stack
uniform vec2 view_size = vec2(1280.0, 720.0);

void fragment() {
	COLOR = vec4(c13_cosmos(UV * view_size, view_size, pixel_cell, planet), 1.0);
}
