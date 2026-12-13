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
		if (min(tile.x,tile.y)>.394 && seam<.443) paint=ink;
		if (abs(a.x-2.91)<.13 && fract(p.y*12.)<.5) paint=ink;
		if (abs(p.y+1.85)<.078 && a.x<.72 && fract(4.*(a.x+p.y))<.48) paint=trim;
		if (abs(hatch-.79)<.045 && fract(atan(p.y-.53,p.x)*2.)<.79) paint=trim*.88;
	}
	if (pos.y<.44) paint = ink;
	ALBEDO = paint;
}
