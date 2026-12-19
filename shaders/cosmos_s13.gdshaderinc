// Sprint 13 cosmos (shared by the sky shader and the orbital horizon band). Screen-space, because the game camera is
// orthographic: every pixel looks the same way, so an EYEDIR sky would be one flat colour. Pixel-quantized (crisp semi-pixel
// stars), static (no time input: nothing animates, nothing re-renders the radiance cube), no textures.

float c13_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float c13_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(c13_hash(i), c13_hash(i + vec2(1.0, 0.0)), f.x), mix(c13_hash(i + vec2(0.0, 1.0)), c13_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float c13_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * c13_noise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

// px: the pixel coordinate (FRAGCOORD.xy), res: the viewport size in pixels, cell: the art pixel size (screen px).
// Returns rgb; the nebula band crosses diagonally.
// planet: xy = centre as a fraction of the width / height, z = radius as a fraction of the height.
vec3 c13_cosmos(vec2 px, vec2 res, float cell, vec3 planet) {
	vec2 q = floor(px / cell) * cell + cell * 0.5;
	vec2 uv = q / res;                       // 0..1, y down
	float aspect = res.x / max(res.y, 1.0);
	vec2 p = vec2(uv.x * aspect, uv.y);
	// deep space gradient: near-black indigo at the top, a little lighter towards the horizon (bottom of the band)
	vec3 col = mix(vec3(0.010, 0.012, 0.035), vec3(0.040, 0.034, 0.095), smoothstep(0.0, 1.0, uv.y));
	// nebula band (indigo with a teal core)
	vec2 dir = normalize(vec2(1.0, 0.42));
	float across = dot(p - vec2(0.5 * aspect, 0.35), vec2(-dir.y, dir.x));
	float n = c13_fbm(p * 3.2 + vec2(3.0, 1.0));
	float band = exp(-pow(across / (0.16 + 0.07 * n), 2.0));
	col += vec3(0.16, 0.08, 0.32) * band * (0.35 + 0.65 * n);
	col += vec3(0.03, 0.22, 0.24) * band * band * smoothstep(0.45, 0.85, c13_fbm(p * 6.0 + vec2(9.0, 4.0)));
	// stars: three brightness tiers, a few tinted cyan / amber
	vec2 sc = floor(px / cell);
	float h = c13_hash(sc);
	if (h > 0.9935) {
		float tier = c13_hash(sc + 7.0);
		float b = tier > 0.92 ? 1.0 : (tier > 0.6 ? 0.62 : 0.34);
		vec3 tint = tier > 0.97 ? vec3(0.7, 1.0, 1.0) : (tier < 0.08 ? vec3(1.0, 0.85, 0.6) : vec3(0.92, 0.92, 1.0));
		col = max(col, tint * b);
	}
	// ringed gas planet
	vec2 pc = vec2(planet.x * aspect, planet.y);
	float pr = planet.z;
	vec2 d = (p - pc) / pr;
	float r2 = dot(d, d);
	// ring: a tilted ellipse in the plane; the back half is hidden by the planet, the front half crosses it
	float tilt = -0.32;
	vec2 rd = vec2(d.x * cos(tilt) - d.y * sin(tilt), d.x * sin(tilt) + d.y * cos(tilt));
	float re = length(vec2(rd.x, rd.y * 3.4));
	float ring = smoothstep(1.32, 1.36, re) * (1.0 - smoothstep(1.86, 1.9, re)) * (0.75 + 0.25 * step(0.5, fract(re * 9.0)));
	bool ring_front = rd.y > 0.0;
	if (ring > 0.0 && r2 > 1.0) {
		col = mix(col, vec3(0.78, 0.66, 0.84), 0.55 * ring);
	}
	if (r2 <= 1.0) {
		float z = sqrt(1.0 - r2);
		vec3 nrm = vec3(d.x, d.y, z);
		float lit = clamp(dot(nrm, normalize(vec3(-0.65, -0.35, 0.68))), 0.0, 1.0);
		float stripes = sin((d.y * 9.0 + 0.6 * c13_fbm(d * 3.0 + 2.0)) * 3.14159);
		vec3 base = mix(vec3(0.36, 0.22, 0.52), vec3(0.20, 0.42, 0.58), 0.5 + 0.5 * stripes);
		base = mix(base, vec3(0.86, 0.62, 0.48), smoothstep(0.82, 0.98, 0.5 + 0.5 * sin(d.y * 4.0 + 1.3)) * 0.5);
		vec3 pl = base * (0.10 + 0.95 * lit);
		pl += vec3(0.25, 0.75, 0.85) * pow(1.0 - z, 3.0) * 0.55 * (0.4 + lit);   // atmospheric rim
		col = pl;
		if (ring > 0.0 && ring_front) {
			col = mix(col, vec3(0.84, 0.72, 0.88), 0.7 * ring);
		}
	}
	return col;
}
