shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pose_mask : filter_nearest, repeat_disable;
uniform bool erase_active = false;
varying vec4 item_color;

void vertex() { item_color = COLOR; }

void fragment() {
	vec4 original = texture(TEXTURE,UV);
	float alpha_mask = erase_active ? (1.0 - texture(pose_mask,UV).r) : 1.0;
	COLOR = vec4(vec3(1.0),original.a*alpha_mask*item_color.a);
}
