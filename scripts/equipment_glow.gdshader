shader_type canvas_item;
uniform vec4 rarity_color : source_color = vec4(0.36, 0.95, 0.45, 1.0);
uniform float line_width = 0.014;
uniform float glow_width = 0.045;
void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float edge = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * 0.39269908;
		vec2 dir = vec2(cos(angle), sin(angle));
		edge = max(edge, texture(TEXTURE, clamp(UV + dir * line_width, vec2(0.0), vec2(1.0))).a);
		halo += texture(TEXTURE, clamp(UV + dir * glow_width, vec2(0.0), vec2(1.0))).a;
	}
	float rim = edge * 0.95 * (1.0 - src.a);
	float glow = halo / 16.0 * 0.7 * (1.0 - src.a);
	float alpha = src.a + (1.0 - src.a) * max(rim, glow);
	vec3 rgb = (src.rgb * src.a + rarity_color.rgb * (alpha - src.a)) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha);
}
