shader_type canvas_item;
render_mode unshaded;
varying vec4 item_color;

void vertex() { item_color = COLOR; }

void fragment() {
	vec4 original = texture(TEXTURE,UV);
	COLOR = vec4(vec3(1.0),original.a*item_color.a);
}
