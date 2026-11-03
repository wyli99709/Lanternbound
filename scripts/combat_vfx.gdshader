shader_type canvas_item;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float phase = 0.0;
uniform float dissolve : hint_range(0.0,1.0) = 0.0;
uniform int half_layer = 0;
varying vec4 tint;
void vertex(){tint=COLOR;}
float noise(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
	vec2 q=(UV-atlas_rect.xy)/atlas_rect.zw;
	vec2 wave=vec2(sin(q.y*19.0-phase*38.0),cos(q.x*23.0+phase*31.0))*0.008*sin(q.x*3.14159)*sin(q.y*3.14159);
	vec2 sample_uv=atlas_rect.xy+clamp(q+wave,vec2(0.001),vec2(0.999))*atlas_rect.zw;
	vec4 src=texture(TEXTURE,sample_uv);
	float grain=noise(floor(q*80.0));
	float keep=smoothstep(dissolve-0.08,dissolve+0.1,grain*0.5+0.5*(1.0-q.x));
	if(dissolve<0.001)keep=1.0;
	if(half_layer<0 && q.y>0.5)keep=0.0;
	if(half_layer>0 && q.y<=0.5)keep=0.0;
	float flow=0.94+0.06*sin(q.x*28.0-q.y*19.0-phase*22.0);
	COLOR=vec4(src.rgb*flow,src.a*keep)*tint;
}
