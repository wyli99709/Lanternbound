shader_type canvas_item;

// Use the painted alpha, including the dry edges, as a mask for the ink.
uniform vec4 ink : source_color = vec4(0.1, 0.09, 0.08, 1.0);
void fragment() {
	COLOR = vec4(ink.rgb, ink.a * COLOR.a);
}
