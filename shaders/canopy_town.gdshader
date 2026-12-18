shader_type spatial;
uniform vec3 paint : source_color;
uniform bool roof = false;
uniform vec3 explorer = vec3(0.,-500.,0.);
varying vec3 local;
varying vec3 direction;
void vertex() {
	local = VERTEX;
	direction = NORMAL;
}
void fragment() {
	// View-space opening follows both camera pitch and zoom. Discard only
	// fragments in front of the Explorer, leaving the far side solid.
	vec3 target = (VIEW_MATRIX * vec4(explorer,1.)).xyz;
	vec3 delta = VERTEX - target;
	float dist = length(delta.xy * vec2(1.,.86));
	if (delta.z > -.20 && dist < 1.14) { discard; }
	vec2 p = abs(direction.x) > .5 ? local.zy : local.xy;
	if (roof) p = vec2(local.z, local.y);
	vec2 q = floor(p*32.)/32.;
	// Sprint 13 (space): prefab habitat modules: large alloy wall panels with seams and corner rivets (no staggered bricks),
	// domed caps with ring panels; the faction colour stays as a tint.
	vec2 cell = q * (roof ? vec2(1.7,2.6) : vec2(.85,1.3));
	vec2 pos = fract(cell);
	float seam = step(.95,pos.y) + step(.965,pos.x);
	float rivet = step(length(pos - vec2(.08,.86)), .045) + step(length(pos - vec2(.92,.86)), .045);
	float glint = step(pos.y,.1) * .6;
	float variation = fract(dot(floor(cell),vec2(.453,.739)));
	vec3 base = mix(paint, vec3(.48,.51,.60), roof ? .5 : .58);
	vec3 color = base * (1.0 + .08 * variation - .32*min(seam,1.) + .22*rivet);
	color += glint*vec3(.05,.07,.09);
	if (!roof && abs(direction.y)<.5) {
		float trim = step(abs(q.y-.22),.046);
		color = mix(color, vec3(.9,.55,.31), trim*.8);
		color *= 1. - .26 * step(abs(q.x),.065);
	}
	if (delta.z > -.20 && dist < 1.19) color = vec3(.95,.61,.38);
	ALBEDO = color;
	ROUGHNESS = .83;
}
