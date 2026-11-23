shader_type canvas_item;
render_mode unshaded;

uniform sampler2D pose_mask : filter_nearest, repeat_disable;
uniform bool hands_only = false;
uniform bool combat_grip = false;
uniform vec2 hand_uv;
uniform vec2 other_hand_uv;
uniform vec2 hand_radius;

void fragment() {
	// Godot 4 的 fragment 输入 COLOR 已经包含纹理和调制色。
	vec4 pixel = COLOR;
	if (combat_grip) {
		float hand = length((UV - hand_uv) / hand_radius);
		float other = length((UV - other_hand_uv) / hand_radius);
		pixel.a *= 1.0 - smoothstep(0.78, 1.07, min(hand, other));
	} else {
		vec2 mask = texture(pose_mask, UV).rg;
		pixel.a *= hands_only ? mask.g : (1.0 - mask.r);
	}
	COLOR = pixel;
}
