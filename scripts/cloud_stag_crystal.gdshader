shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float strength = 0.0;
uniform float flow = 0.0;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float clip_bottom = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE,UV);
	float gold = smoothstep(0.12,0.29,tex.r-tex.b) * smoothstep(0.025,0.12,tex.r-tex.g);
	float ripple = 0.50 + 0.50 * pow(0.5+0.5*sin(UV.y*53.0 + UV.x*23.0 + flow*16.0),3.0);
	float local_y = (UV.y-atlas_rect.y)/atlas_rect.w;
	COLOR = vec4(mix(vec3(1.0,0.57,0.17),vec3(1.0,0.95,0.76),ripple),tex.a*gold*strength*(0.65+ripple*0.35)*step(local_y,clip_bottom));
}
