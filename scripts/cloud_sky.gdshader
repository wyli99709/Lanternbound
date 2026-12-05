shader_type canvas_item;
render_mode unshaded;

uniform sampler2D cliff_painting : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D summit_painting : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 painted_window = vec2(0.93);
uniform float wind_time = 0.0;
uniform float ascent = 0.0;
uniform float summit_mix = 0.0;
uniform float restored_light = 0.0;

float sun_beam(float across, float center, float width) {
	float distance_to_center = (across - center) / width;
	return exp(-distance_to_center * distance_to_center);
}

void fragment() {
	vec2 uv = (UV - vec2(0.5)) * painted_window + vec2(0.5, mix(0.526, 0.474, ascent));

	// Restrict the deformation to the painted cloud banks below the skyline.
	float valley = smoothstep(0.16, 0.30, uv.x) * (1.0 - smoothstep(0.70, 0.85, uv.x));
	float valley_clouds = smoothstep(0.61, 0.87, uv.y) * valley;
	float summit_clouds = smoothstep(0.46, 0.68, uv.y);
	vec2 curl = vec2(
		sin(uv.y * 9.0 + uv.x * 5.4 - wind_time * 0.42) * 0.013
			+ sin(uv.y * 25.0 - uv.x * 11.0 - wind_time * 0.59) * 0.004,
		sin(uv.x * 19.0 + uv.y * 9.0 - wind_time * 0.35) * 0.006
	);
	vec3 sky;
	if (summit_mix <= 0.0) {
		sky = texture(cliff_painting, uv + curl * valley_clouds).rgb;
	} else if (summit_mix >= 1.0) {
		sky = texture(summit_painting, uv + curl * summit_clouds).rgb;
	} else {
		vec3 cliffs = texture(cliff_painting, uv + curl * valley_clouds).rgb;
		vec3 summit = texture(summit_painting, uv + curl * summit_clouds).rgb;
		sky = mix(cliffs, summit, summit_mix);
	}

	// The fan starts at the painted sunrise and diffuses below the horizon.
	vec2 sun = uv - vec2(0.263, 0.336);
	if (summit_mix > 0.0 && sun.y > 0.012 && sun.y < 0.49) {
		float across = sun.x / (0.048 + sun.y * 0.94);
		float sway = 0.10 * sin(wind_time * 0.24);
		float rays = 0.64 * sun_beam(across, 0.43 + sway, 0.38)
			+ 0.28 * sun_beam(across, 0.92 + sway * 0.7, 0.19)
			+ 0.30 * sun_beam(across, -0.21 + sway * 0.62, 0.24);
		float depth = smoothstep(0.012, 0.115, sun.y) * (1.0 - smoothstep(0.22, 0.49, sun.y));
		float pulse = 0.85 + 0.15 * cos(wind_time * 0.45 + uv.y * 5.2);
		float gleam = summit_mix * depth * rays * pulse * (0.20 + 0.19 * restored_light);
		sky += vec3(1.0, 0.66, 0.25) * (1.0 - sky * 0.59) * gleam;
	}

	COLOR = vec4(sky, 1.0);
}
