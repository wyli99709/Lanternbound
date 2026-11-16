shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 tint : source_color = vec4(0.08,0.48,1.0,0.3);
uniform float age = 0.0;
uniform float progress = 0.0;
uniform float opacity = 1.0;
uniform bool shock = false;
void fragment() {
	vec2 p=UV*2.0-1.0;
	float r=length(p);
	float field=exp(-r*r*4.5)*(1.0-smoothstep(0.65,1.0,r));
	if(shock) {
		float a=atan(p.y,p.x);
		float radius=0.10+progress*0.84;
		float turbulence=sin(a*11.0+age*17.0)*0.009+sin(a*17.0-age*9.0)*0.006;
		float ring=1.0-smoothstep(0.012,0.04,abs(r-radius+turbulence));
		float inner=1.0-smoothstep(0.006,0.022,abs(r-radius*0.81));
		field=(ring+inner*0.4)*(1.0-progress);
	}
	COLOR=vec4(tint.rgb,tint.a*field*opacity);
}
