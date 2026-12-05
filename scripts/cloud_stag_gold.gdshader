shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float strength : hint_range(0.0, 2.0) = 0.0;
uniform float flow = 0.0;
uniform vec4 gold : source_color = vec4(1.0, 0.65, 0.23, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float warm = smoothstep(0.07, 0.22, tex.r - tex.b) * smoothstep(0.01, 0.10, tex.r - tex.g);
	float pulse = 0.72 + 0.28 * sin(UV.x * 31.0 - UV.y * 22.0 - flow * 11.0);
	float filaments = 0.55 + 0.45 * pow(0.5 + 0.5 * sin((UV.x + UV.y * 0.55) * 104.0 - flow * 19.0), 3.0);
	COLOR = vec4(mix(gold.rgb, vec3(1.0, 0.97, 0.80), filaments * 0.65), tex.a * warm * strength * pulse);
}
