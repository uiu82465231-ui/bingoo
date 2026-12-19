shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Painted sandstone for cliff and ridge boxes: warm layered strata on the
// faces, a mossy band under the top edge, and darker damp rock at the foot.
// World-space, so faces of separate boxes (and chunks) line up.
uniform bool canopy = false;
uniform vec3 sand : source_color = vec3(0.74, 0.64, 0.50);
uniform vec3 sand_dark : source_color = vec3(0.55, 0.46, 0.36);
uniform vec3 moss : source_color = vec3(0.50, 0.53, 0.25);
uniform vec3 top_color : source_color = vec3(0.50, 0.52, 0.26);
uniform float top_y = 2.4;
uniform float moss_band = 0.35;
uniform float foot_y = 0.0;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.95;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rim = smoothstep(0.25, 1.0, world_pos.y);
	VERTEX.x += 0.25 * rim * sin(world_pos.z * 1.7);
	VERTEX.z += 0.25 * rim * sin(world_pos.x * 1.3);
	VERTEX.y += 0.12 * rim * sin(world_pos.x * 1.9 + world_pos.z);
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float along = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	float y = world_pos.y;
	vec3 col;
	if (world_normal.y > 0.5) {
		col = top_color * (0.92 + 0.12 * noise2d(world_pos.xz * 1.7));
	} else {
		// Strata: wavy horizontal bands, stepped like painted layers.
		float wave = (noise2d(vec2(along * 0.45, y * 0.3)) - 0.5) * 0.5;
		float layer = fract((y + wave) * 2.1);
		float lit = smoothstep(0.08, 0.22, layer) - smoothstep(0.82, 0.96, layer) * 0.6;
		col = mix(sand_dark, sand, clamp(lit, 0.0, 1.0));
		// Vertical cracks.
		float crack = smoothstep(0.93, 0.98, noise2d(vec2(along * 2.3, y * 0.35)));
		col = mix(col, sand_dark * 0.8, crack * 0.6);
		// Ragged moss band hanging under the top edge.
		float drip = noise2d(vec2(along * 2.8, 1.0)) * moss_band * 1.4;
		float m = smoothstep(top_y - moss_band - drip, top_y - moss_band * 0.4 - drip, y);
		col = mix(col, moss, m * 0.32);
		// Damp foot.
		col *= mix(0.72, 1.0, smoothstep(foot_y, foot_y + 0.6, y));
	}
	if (canopy) {
		// Stagger the stone joints. Sample from world coordinates even across chunks.
		vec2 cut = floor(vec2(along,y)*24.)/24.;
		float ledge = (cut.y + noise2d(vec2(cut.x*.74, 4.))*.42)*1.76;
		float joint = cut.x*.73 + floor(ledge)*.43 + .08*fract(ledge);
		float facet = hash21(vec2(floor(joint),floor(ledge)));
		float trim = step(.92,fract(ledge));
		if(world_normal.y < .5){
			col = mix(col,mix(sand_dark,sand,.30+.6*facet),.52);
			col *= .86+.16*step(.3,fract(ledge));
			col += trim*vec3(.115,.055,.063);
			col *= 1.-.29*step(.958,fract(joint));
			float overhang = top_y-cut.y-.39*noise2d(vec2(cut.x*3.,3.));
			col = mix(col,mix(moss,top_color,facet),.72*step(overhang,.10));
		} else {
			float patch_n = noise2d(floor(world_pos.xz*18.)*.09);
			col *= .74 + floor(patch_n*4.)*.073;
			col += vec3(.13,.076,.023)*step(.95,hash21(floor(world_pos.xz*vec2(6.,12.))));
		}
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.1;
}
