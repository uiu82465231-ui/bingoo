shader_type spatial;
render_mode unshaded;
uniform bool rich;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float hash(vec2 v){
	vec3 p=fract(vec3(v.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise(vec2 v){
	vec2 i=floor(v);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(v));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),t.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),t.x),t.y);
}
void fragment(){
	vec2 p=floor(world.xz*26.)/26.;
	float m=noise(p*.37)+.36*noise(p*1.6);
	float band=floor(7.*m)/7.;
	vec3 base=rich ? vec3(.135,.116,.237):vec3(.062,.136,.199);
	vec3 moss=rich ? vec3(.343,.219,.324):vec3(.124,.285,.296);
	vec3 soil=rich ? vec3(.504,.332,.370):vec3(.247,.391,.401);
	float path=abs(p.x-46.46-.48*sin(p.y*.99));
	if(p.x<25.) path=abs(p.x+.84*sin(p.y*.84));
	float light=1.-smoothstep(.55,1.57,path+m*.63);
	vec3 c=mix(base,moss,band);
	c=mix(c,soil,light*.63);
	vec2 line_pos=vec2(p.x*.95+p.y*.31,p.y*.95-p.x*.31)*vec2(5.,21.);
	float grain=hash(floor(line_pos));
	c+=.014*(grain-.5);
	if(rich){
		// Shallow terraces of clover, broken pavers and glints along worn trails.
		float damp=noise(p*.85+vec2(4.,7.))+.12*(grain-.5);
		float tufts=step(.68,damp)*(1.-light);
		c=mix(c,vec3(.16,.277,.314)+.036*band,tufts*.54);
		vec2 grid=vec2(p.x*1.48+floor(p.y*2.8)*.43,p.y*2.8);
		vec2 stone=abs(fract(grid)-.5);
		float chip=hash(floor(grid));
		float inset=step(stone.x+stone.y*.19,.46)*step(stone.y,.39);
		c+=vec3(.082,.065,.05)*light*inset*step(.38,chip)*(.55+chip);
		c-=vec3(.048,.035,.03)*light*step(.38,chip)*step(.39,stone.y);
		float leaf=hash(floor(vec2(p.x+p.y*.42,p.y)*vec2(8.,14.)));
		c+=vec3(.116,.073,.083)*step(.91,leaf)*step(.56,m)*(1.-light);
		c+=vec3(.49,.32,.15)*step(.994,grain)*step(.77,m);
	} else c+=vec3(.05,.094,.09)*step(.974,grain)*step(.59,m);
	ALBEDO=c;
}
