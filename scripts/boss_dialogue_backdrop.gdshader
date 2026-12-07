shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink : source_color;

void fragment() {
	vec2 edge = (UV - vec2(0.5, 0.36)) * vec2(1.35, 1.0);
	float vignette = smoothstep(0.28, 0.78, length(edge));
	float lower = smoothstep(0.29, 0.97, UV.y);
	float shade = 0.07 + vignette * 0.14 + lower * 0.31;
	COLOR = vec4(ink.rgb, shade) * COLOR;
}
