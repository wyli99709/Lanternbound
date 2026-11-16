shader_type canvas_item;
render_mode unshaded;

uniform float current_time = 0.0;
uniform float light_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 original = texture(TEXTURE, UV);
	// Mask the moving light to the painted rays in the upper water.
	float ray_axis = UV.x + UV.y * 0.13;
	float sway = sin(current_time * 0.37 + UV.y * 3.5) * 0.018;
	float broad = sin((ray_axis - sway) * 35.0 - current_time * 0.51);
	float narrow = sin((ray_axis + sway * 0.5) * 71.0 - UV.y * 2.0 - current_time * 0.79);
	float rays = smoothstep(-0.35, 0.83, broad * 0.73 + narrow * 0.27) - 0.31;
	float open_water = smoothstep(0.23, 0.43, UV.x) * (1.0 - smoothstep(0.65, 0.85, UV.x));
	float depth_fade = 1.0 - smoothstep(0.075, 0.51, UV.y);
	float brightness = dot(original.rgb, vec3(0.2126, 0.7152, 0.0722));
	float cool_light = smoothstep(0.21, 0.58, brightness) * smoothstep(0.16, 0.45, original.b - original.r);
	float light = rays * open_water * depth_fade * cool_light * light_strength * 0.17;
	vec3 scattering = vec3(0.52, 0.85, 0.98) * (1.0 - original.rgb * 0.63);
	COLOR = vec4(original.rgb + scattering * light, original.a);
}
