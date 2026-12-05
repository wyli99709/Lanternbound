shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float age = 0.0;
uniform float duration = 0.24;
uniform float seed = 0.0;

void fragment() {
	vec2 local = (UV-atlas_rect.xy)/atlas_rect.zw;
	vec4 tex = texture(TEXTURE,UV);
	float p = clamp(age/duration,0.0,1.0);
	float first = 1.0-smoothstep(0.015,0.075,age);
	float second = exp(-pow((age-0.112)/0.027,2.0));
	float third = exp(-pow((age-0.181)/0.019,2.0));
	float power = (0.53+first*0.47+second*0.40+third*0.22)*(1.0-smoothstep(0.76,1.0,p));
	float filament = 0.92+0.08*sin(local.y*92.0+seed*3.1+age*110.0);
	vec3 color = mix(tex.rgb,vec3(1.0,0.98,0.87),first*0.23+second*0.12);
	COLOR = vec4(color,tex.a*power*filament);
}
