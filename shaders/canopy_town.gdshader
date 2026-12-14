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
	vec2 cell = q * (roof ? vec2(2.5,4.) : vec2(.72,2.8));
	cell.x += .5 * floor(cell.y);
	vec2 pos = fract(cell);
	float seam = step(.94,pos.y) + .42*step(.964,pos.x);
	float glint = step(pos.y,.13);
	float variation = fract(dot(floor(cell),vec2(.453,.739)));
	vec3 base = mix(paint, vec3(.31,.16,.31), roof ? .18 : .39);
	vec3 color = base * (1.04 + .11 * variation - .29*seam);
	color += glint*vec3(.1,.052,.037);
	if (!roof && abs(direction.y)<.5) {
		float trim = step(abs(q.y-.22),.046);
		color = mix(color, vec3(.9,.55,.31), trim*.8);
		color *= 1. - .26 * step(abs(q.x),.065);
	}
	if (delta.z > -.20 && dist < 1.19) color = vec3(.95,.61,.38);
	ALBEDO = color;
	ROUGHNESS = .83;
}
