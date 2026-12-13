shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform bool rich;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 c=texture(scene,uv).rgb;
	float brightness=dot(c,vec3(.27,.6,.13));
	vec3 shadows=rich ? vec3(.076,.03,.095) : vec3(.025,.067,.068);
	c=mix(c,shadows,(1.-smoothstep(.07,.38,brightness))*.4);
	float rim=smoothstep(.235,.633,length(uv-.5));
	c=mix(c,vec3(brightness),rim*.25+(rich?.025:.095));
	c*=1.-rim*.325;
	COLOR=vec4(c,1.);
}
