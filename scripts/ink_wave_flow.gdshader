shader_type canvas_item;

uniform float phase = 0.0;
uniform float erode : hint_range(0.0, 1.0) = 0.0;
uniform float facing_sign = 1.0;

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

float ink_noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float cell_base = UV.x >= 0.5 ? 0.5 : 0.0;
	float local_x = (UV.x - cell_base) * 2.0;
	// Keep the leading razor crescent crisp while writhing trailing bristles.
	float tail_weight = clamp((0.82 - local_x) / 0.82, 0.0, 1.0);
	float wave_y = sin(local_x * 22.0 - phase * 20.0) * 0.018 * tail_weight;
	float wave_x = cos(UV.y * 28.0 + phase * 16.0) * 0.010 * tail_weight;
	vec2 sample_uv = vec2(
		clamp(UV.x + wave_x * 0.5, cell_base + 0.002, cell_base + 0.498),
		clamp(UV.y + wave_y, 0.002, 0.998)
	);
	vec4 tex = texture(TEXTURE, sample_uv);
	float alpha = tex.a;
	if (erode > 0.001) {
		float n = ink_noise(floor(vec2(local_x, UV.y) * 96.0));
		float cut = smoothstep(erode - 0.14, erode + 0.08, n * 0.45 + local_x * 0.68);
		alpha *= cut;
	}
	float shimmer = 0.95 + 0.08 * sin(local_x * 30.0 - phase * 24.0);
	COLOR = vec4(tex.rgb * shimmer, alpha) * v_mod;
}
