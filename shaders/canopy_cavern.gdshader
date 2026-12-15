shader_type spatial;
render_mode cull_back;
uniform vec3 stone : source_color;
uniform vec3 vein : source_color;
uniform bool wall;
uniform int stratum = 0;
varying vec3 point;
varying vec3 axis;

float seed(vec2 cell) {
	vec3 p=fract(cell.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=NORMAL;
}
void fragment(){
	vec2 uv=point.xz;
	if(abs(axis.y)<.5) uv=vec2(abs(axis.x)>.5?point.z:point.x,point.y);
	vec2 px=floor(uv*24.)/24.;
	vec2 cell=px*vec2(.78,1.46);
	cell.x+=floor(cell.y)*.39;
	float mineral=seed(floor(cell));
	vec2 joint=abs(fract(cell)-.5);
	float cut=step(.49,max(joint.x,joint.y)+max(0.,joint.x+joint.y-.77)*.65);
	float rubble=seed(floor(px*vec2(6.,12.)));
	float grain=.76+.33*mineral+.07*rubble;
	float lode=step(.83,mineral)*step(.89,rubble);
	vec3 enamel=stone*(grain-cut*(wall?.27:.13));
	enamel+=vein*(.036*step(.84,fract(cell.y))+.21*lode);
	if(stratum > 0) {
		// Strata on vertical faces, small broken fault lines on the floor.
		float fold = px.y + .24*sin(px.x*2.1+float(stratum)) + .12*sin(px.x*3.8);
		float line = fract((stratum == 5 ? px.y : fold) * (wall ? 1.3 : .55));
		float seam = step(.92,line) * step(.42,rubble);
		enamel *= .84 + .16 * step(.21,line);
		enamel += vein * seam * (wall ? .19 : .06);
	}
	if(wall && abs(axis.y)>.5) enamel*=.68;
	ALBEDO=enamel;
	EMISSION=enamel*.36 + vein*lode*.14;
	ROUGHNESS=.94;
}
