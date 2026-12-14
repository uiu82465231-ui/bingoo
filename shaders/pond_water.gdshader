shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Organic curved emerald-teal bioluminescent pond with mossy mud shoreline rim.
uniform vec4 deep_color : source_color = vec4(0.055, 0.30, 0.27, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.11, 0.49, 0.41, 0.94);
uniform vec4 glow_rim_color : source_color = vec4(0.36, 0.95, 0.84, 1.0);
uniform vec3 mud_bank_color : source_color = vec3(0.22, 0.25, 0.20);
uniform vec3 moss_bank_color : source_color = vec3(0.18, 0.42, 0.33);
uniform bool canopy = false;
uniform bool study_ripples = false;
uniform float ripple_speed : hint_range(0.1, 3.0) = 0.75;
uniform float shoreline_softness : hint_range(0.05, 0.45) = 0.16;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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
	vec2 centered = (UV - 0.5) * 2.0;
	// Organic pinched kidney/cove contour so pond never reads as a rectangle or plain oval.
	float pinch = 0.16 * sin(centered.y * 3.1 + 0.6) * (centered.x > 0.0 ? 1.0 : -0.6);
	// The highlight makes the original midpoint discontinuity visible at the north bank.
	if (study_ripples) {
		pinch = 0.16 * sin(centered.y * 3.1 + 0.6) * mix(-0.6, 1.0, smoothstep(-0.27, 0.27, centered.x));
	}
	vec2 warped = vec2(centered.x + pinch, centered.y);
	float n_shape = value_noise(warped * 2.4 + vec2(2.7, 1.4)) * 0.22 - 0.11;
	float n_fine = value_noise(warped * 6.0 + vec2(5.1, 3.3)) * 0.08 - 0.04;
	float radial = length(warped) + n_shape + n_fine;

	float outer_mask = 1.0 - smoothstep(0.88, 1.0, radial);
	if (outer_mask <= 0.01) {
		discard;
	}

	float water_mask = 1.0 - smoothstep(0.74, 0.84, radial);
	float t = TIME * ripple_speed;
	float n1 = value_noise(UV * 8.0 + vec2(t * 0.30, -t * 0.20));
	float n2 = value_noise(UV * 14.0 - vec2(t * 0.18, t * 0.32));
	float ripple = (n1 + n2) * 0.5;

	float depth_t = clamp(radial / 0.80, 0.0, 1.0);
	vec3 water_rgb = mix(deep_color.rgb, shallow_color.rgb, depth_t * 0.78 + ripple * 0.24);
	float rim = smoothstep(0.56, 0.78, radial) * water_mask;
	float caustic = smoothstep(0.68, 0.88, ripple) * (1.0 - depth_t * 0.35);
	water_rgb += glow_rim_color.rgb * (rim * 0.38 + caustic * 0.26);

	// Mossy mud bank collar between water_mask and outer_mask.
	float moss_n = value_noise(UV * 9.5 + vec2(1.3, 4.7));
	vec3 bank_rgb = mix(mud_bank_color, moss_bank_color, smoothstep(0.35, 0.72, moss_n));
	bank_rgb *= 0.85 + 0.25 * smoothstep(0.76, 0.94, radial);

	vec3 final_rgb = mix(bank_rgb, water_rgb, water_mask);
	float final_a = mix(outer_mask * 0.92, mix(deep_color.a, shallow_color.a, depth_t), water_mask);
	if(study_ripples){
		vec2 cells = floor(vec2(UV.x * 48., UV.y * 132.));
		float streak = hash21(cells);
		float sweep = sin(cells.y*.85 + t*2.3 + cells.x*.43);
		float bank = step(.709,radial)*step(radial,.727);
		final_rgb += glow_rim_color.rgb*(bank*.18 + step(.93,streak)*smoothstep(-.1,1.,sweep)*.33*water_mask);
		final_rgb *= 1.-.13*rim;
	}
	if (canopy) {
		vec2 pix = floor(UV*vec2(186.,148.));
		float wave = radial + .012*sin(pix.x*.23 + pix.y*.12 + t*2.);
		float lace = step(.667,wave)*step(wave,.681)*step(.41,moss_n);
		float rock = hash21(floor(pix/vec2(5.,3.)));
		final_rgb += vec3(.18,.13,.17)*step(.74,rock)*(1.-water_mask);
		final_rgb += vec3(.35,.67,.52)*lace;
		final_rgb *= 1.-.25*step(.83,radial);
	}
	ALBEDO = final_rgb;
	ALPHA = final_a;
}
