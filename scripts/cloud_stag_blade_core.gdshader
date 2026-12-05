shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float flow = 0.0;

void fragment() {
	vec2 local = (UV-atlas_rect.xy)/atlas_rect.zw;
	vec4 tex = texture(TEXTURE,UV);
	float edge = smoothstep(0.58,0.91,min(tex.r,min(tex.g,tex.b)));
	float moving = pow(0.5+0.5*sin(local.x*21.0-flow*17.0),8.0);
	float front = smoothstep(0.28,0.94,local.x);
	vec3 glint = vec3(0.84,0.96,1.0)*edge*moving*front*0.12;
	COLOR = vec4(tex.rgb+glint,tex.a);
}
