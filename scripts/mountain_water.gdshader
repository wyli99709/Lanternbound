shader_type canvas_item;
render_mode unshaded;

uniform sampler2D water_paint : source_color, filter_linear, repeat_disable;
uniform vec4 paint_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 basin_size = vec2(400.0, 30.0);
uniform float bank_inset = 60.0;
uniform float flow_time = 0.0;
uniform bool foreground = false;

varying vec2 stream_position;

void vertex() {
	stream_position = VERTEX;
}

vec3 painted_current(float x, float depth) {
	float bend = sin(depth * 11.0 + flow_time * 1.8) * 0.013;
	float phase = fract((x - flow_time * 61.0) / 310.0 + bend);
	float staggered_phase = fract(phase + 0.5);
	float row = clamp(depth + sin(x * 0.025 - flow_time * 2.8) * 0.035, 0.02, 0.98);
	vec3 main_paint = texture(water_paint, paint_region.xy + vec2(phase, row) * paint_region.zw).rgb;
	vec3 second_paint = texture(water_paint, paint_region.xy + vec2(staggered_phase, row) * paint_region.zw).rgb;
	// Crossfade the two offsets so the painted ripples have no traveling seam.
	float seam = smoothstep(0.0, 0.20, phase) * (1.0 - smoothstep(0.80, 1.0, phase));
	return mix(second_paint, main_paint, seam);
}

float moving_foam(float x, float depth, float lane, float speed) {
	float drift_x = x - flow_time * speed;
	float crest = lane + sin(drift_x * 0.032 + lane * 12.0) * 0.065;
	float ribbon = 1.0 - smoothstep(0.020, 0.080, abs(depth - crest));
	float streaks = smoothstep(0.16, 0.89, cos(drift_x * 0.054 + lane * 31.0));
	return ribbon * streaks;
}

void fragment() {
	float x = stream_position.x;
	float depth = clamp(stream_position.y / basin_size.y, 0.0, 1.0);
	float cut = depth * bank_inset;
	float shore_distance = min(x - cut, basin_size.x - cut - x);
	float edge = smoothstep(0.0, 7.0, shore_distance);
	float foam = max(moving_foam(x, depth, 0.28, 74.0), moving_foam(x, depth, 0.54, 55.0));
	foam = max(foam, moving_foam(x, depth, 0.79, 88.0) * 0.88);

	vec3 glint = vec3(0.86, 0.93, 0.96);
	if (foreground) {
		float wading_depth = smoothstep(0.47, 0.93, depth);
		vec3 tint = mix(vec3(0.38, 0.55, 0.65), glint, foam * 0.45);
		COLOR = vec4(tint, edge * wading_depth * (0.23 + foam * 0.12));
	} else {
		vec3 paint = painted_current(x, depth);
		float luminance = dot(paint, vec3(0.2126, 0.7152, 0.0722));
		vec3 reflected_tone = mix(vec3(0.26, 0.42, 0.53), vec3(0.66, 0.75, 0.79), smoothstep(0.18, 0.83, luminance));
		vec3 deep_water = mix(vec3(0.23, 0.40, 0.51), vec3(0.15, 0.27, 0.36), depth);
		vec3 color = mix(deep_water, reflected_tone, 0.70);
		float waterline = (1.0 - smoothstep(0.0, 0.12, depth));
		waterline *= 0.26 + 0.25 * sin(x * 0.031 - flow_time * 2.9);
		float shore_glint = (1.0 - smoothstep(2.0, 16.0, shore_distance)) * 0.18;
		color = mix(color, glint, clamp(foam * 0.79 + waterline + shore_glint, 0.0, 0.89));
		COLOR = vec4(color, edge * (0.81 + depth * 0.12));
	}
}
