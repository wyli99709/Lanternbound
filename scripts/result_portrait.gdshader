shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// Blend only the upper-left illustration into the original result board.
	float horizontal = 1.0 - smoothstep(0.378, 0.454, UV.x);
	float vertical = 1.0 - smoothstep(0.503, 0.62, UV.y);
	COLOR.a *= horizontal * vertical;
}
