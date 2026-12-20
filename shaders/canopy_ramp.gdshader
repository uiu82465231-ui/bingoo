shader_type spatial;
render_mode unshaded;
varying vec2 deck;
void vertex() {
	deck = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
// The generated ramp's UVs run along the slope on one face and across it on
// another. Use the real 2.5 x 1.5 m threshold for treads, chevrons and rails.
void fragment() {
	float x = abs(deck.x);
	float t = (deck.y - 11.5) / 1.5;
	float tooth = fract(t*6.);
	vec3 ink = vec3(.112,.082,.180);
	vec3 amber = vec3(1.,.674,.306);
	vec3 mint = vec3(.46,.960,.90);
	vec3 plate = vec3(.33,.269,.391);
	vec3 c = plate + .05*floor(tooth*2.);
	if(tooth < .10) c = ink;
	if(tooth > .88) c = vec3(.65,.515,.52);
	if(x < .36 && abs(fract((t + .44*x)*3.)-.76)<.095)
		c = mix(amber,vec3(1.,.94,.7),.35);
	if(x > .88) c = ink;
	if(x > .93 && x < 1.03 && tooth>.19) c = mint;
	if(x > 1.09) c = mix(plate,amber,step(.2,fract(t*3.)));
	ALBEDO = c;
}
