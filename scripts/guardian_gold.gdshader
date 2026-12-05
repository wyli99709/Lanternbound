shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float charge_time = 0.0;

void fragment() {
	vec4 base = COLOR;
	if (strength > 0.001) {
		float near_alpha = 0.0;
		float far_alpha = 0.0;
		float inner_alpha = 1.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5235987756;
			vec2 ray = vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE;
			near_alpha = max(near_alpha, texture(TEXTURE, UV + ray * 3.8).a);
			far_alpha = max(far_alpha, texture(TEXTURE, UV + ray * 10.0).a);
			inner_alpha = min(inner_alpha, texture(TEXTURE, UV + ray * 2.7).a);
		}
		float rim = (1.0 - inner_alpha) * base.a;
		float warm_trim = smoothstep(0.12, 0.39, base.r - base.g * 0.60 - base.b * 0.22);
		float pulse = 0.94 + sin(charge_time * 19.0) * 0.06;
		float light = strength * pulse;
		vec3 gold = vec3(1.0, 0.72, 0.20);
		base.rgb = mix(base.rgb, vec3(1.0, 0.86, 0.43), rim * light * 0.90);
		base.rgb += gold * warm_trim * light * 0.25;
		float glow = (near_alpha * 0.72 + far_alpha * 0.20) * light * (1.0 - base.a);
		float alpha = base.a + glow;
		vec3 rgb = (base.rgb * base.a + gold * glow) / max(alpha, 0.001);
		base = vec4(rgb, alpha);
	}
	COLOR = base;
}
