shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float strength : hint_range(0.0, 1.3) = 0.0;
uniform float flow = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE,UV);
	float gold = smoothstep(0.06,0.23,tex.r-tex.b)*smoothstep(0.01,0.10,tex.r-tex.g);
	float ivory = smoothstep(0.6,0.89,min(tex.r,min(tex.g,tex.b)));
	float veins = 0.75+0.25*sin(UV.x*39.0+UV.y*27.0-flow*10.0);
	vec3 light = mix(vec3(0.42,0.84,1.0),vec3(1.0,0.87,0.42),gold);
	COLOR = vec4(light,tex.a*(gold*0.63+ivory*0.10)*strength*veins);
}
