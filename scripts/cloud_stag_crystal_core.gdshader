shader_type canvas_item;
render_mode unshaded;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float clip_bottom = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE,UV);
	float local_y = (UV.y-atlas_rect.y)/atlas_rect.w;
	COLOR = vec4(tex.rgb,tex.a*step(local_y,clip_bottom));
}
