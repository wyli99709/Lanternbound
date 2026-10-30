shader_type canvas_item;
render_mode unshaded;

uniform sampler2D pose_mask : filter_nearest, repeat_disable;
uniform bool hands_only = false;

void fragment() {
	// Godot 4 的 fragment 输入 COLOR 已经包含纹理和调制色。
	vec4 pixel = COLOR;
	vec2 mask = texture(pose_mask, UV).rg;
	pixel.a *= hands_only ? mask.g : (1.0 - mask.r);
	COLOR = pixel;
}
