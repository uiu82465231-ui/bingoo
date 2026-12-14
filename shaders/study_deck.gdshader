shader_type spatial;
render_mode unshaded;
uniform bool rich;
varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = pos.xz-vec2(0.,15.5);
	vec2 a = abs(p);
	vec2 tile = abs(fract(p*vec2(.87,1.0)+.5)-.5);
	float seam = max(tile.x,tile.y);
	vec3 paint = rich ? vec3(.39,.305,.366) : vec3(.226,.335,.384);
	vec3 trim = rich ? vec3(1.,.633,.266) : vec3(.385,.861,.787);
	vec3 ink = rich ? vec3(.151,.122,.218) : vec3(.081,.147,.207);
	paint += .033*floor(3.*smoothstep(3.5,.0,length(p+vec2(.6,.7))));
	paint *= 1.-.46*smoothstep(1.46,2.54,max(a.x-.99,a.y));
	paint = mix(paint, ink, .55*step(.485,seam));
	paint += .038*step(.465,seam)*(1.-step(.485,seam));
	float rail = abs(a.x-.89);
	if (p.y < 1.5 && rail < .046) {
		paint = rail < .019 ? trim*.83 : ink;
	}
	float hatch = length(p-vec2(0.,.53));
	if (abs(hatch-.72)<.025) paint = mix(paint,trim,.45);
	if (rich) {
		// Recessed runner, station sockets and matching threshold lights.
		if (a.x < .82 && p.y < -.3) {
			paint = mix(paint,vec3(.215,.166,.285),.7);
			if(a.x > .72 && fract(p.y*2.)>.16) paint=trim;
		}
		vec2 bay = vec2(abs(a.x-2.2),abs(p.y+1.0));
		float rim = max(max(bay.x,bay.y*1.4),.68*bay.x+.87*bay.y);
		if(rim<.66) paint = ink*1.2;
		if(abs(rim-.62)<.022) paint = p.x<0. ? vec3(.31,.91,.88) : trim;
		float pad = length(p-vec2(1.9,.8));
		if(pad<.77) paint=ink;
		if(abs(pad-.69)<.03) paint=vec3(.32,.86,.76);
		if (min(tile.x,tile.y)>.394 && seam<.443) paint=ink;
		if (abs(a.x-2.91)<.13 && fract(p.y*12.)<.5) paint=ink;
		if (abs(p.y+2.16+.5*a.x)<.046 && a.x<.35) paint=trim;
		if (abs(hatch-.79)<.045 && fract(atan(p.y-.53,p.x)*2.)<.79) paint=trim*.88;
	}
	if (pos.y<.44) paint = ink;
	ALBEDO = paint;
}
