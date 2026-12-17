shader_type canvas_item;
render_mode blend_premul_alpha;

uniform bool gilded = false;
uniform bool petals = false;
uniform float bloom : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 light = texture(TEXTURE, UV).rgb;
	float peak = max(light.r, max(light.g, light.b));
	// Retain the dark jade inside the leaves while their edges cast light.
	float opacity = smoothstep(0.03, 0.53, peak) * 0.85;
	if (gilded) {
		light = vec3(peak, peak * (0.43 + 0.46 * peak), 0.45 * light.r * peak);
	} else {
		light *= vec3(0.97, 1.12, 1.07);
	}
	float power = COLOR.a * smoothstep(0.012, 0.09, peak);
	if (petals) {
		vec2 d = (UV - vec2(0.5, 0.79)) * vec2(1.5, 1.0);
		float edge = bloom * 1.27 - length(d) + 0.05 * sin(11.0 * atan(d.y, d.x));
		power *= smoothstep(0.0, 0.25, edge);
		light *= 1.0 + 0.6 * (1.0 - smoothstep(0.0, 0.35, edge));
	}
	COLOR = vec4(light, opacity) * power;
}
