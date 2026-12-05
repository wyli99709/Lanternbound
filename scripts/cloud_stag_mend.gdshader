shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float strength : hint_range(0.0, 1.5) = 0.0;
uniform float flow = 0.0;
uniform float release = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float ivory = smoothstep(0.52, 0.86, min(tex.r, min(tex.g, tex.b)));
	float antler = smoothstep(0.06, 0.23, tex.r-tex.b) * smoothstep(0.01, 0.10, tex.r-tex.g);
	float traveling = pow(0.5+0.5*sin(UV.y*22.0+flow*9.0), 3.0);
	float pulse = 0.75+traveling*0.25;
	vec3 jade = mix(vec3(0.13,0.92,0.64),vec3(0.75,1.0,0.86),traveling*0.7);
	vec3 gold = mix(vec3(0.70,0.92,0.49),vec3(1.0,0.87,0.52),0.6);
	vec3 light = mix(jade,gold,antler);
	float mask = ivory*(0.08+release*0.32)+antler*0.50;
	COLOR = vec4(light,tex.a*mask*strength*pulse);
}
