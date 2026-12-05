shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 aspect_vec = vec2(1.7778, 1.0);
uniform float zoom_punch = 0.0;
uniform vec2 zoom_center = vec2(0.5, 0.5);
uniform vec4 wave1 = vec4(0.5, 0.5, -1.0, 0.0);
uniform vec4 wave2 = vec4(0.5, 0.5, -1.0, 0.0);
uniform float chroma = 0.0;
uniform float timestop_amount = 0.0;
uniform vec2 timestop_center = vec2(0.5, 0.5);
uniform float timestop_radius = 2.0;

vec2 calc_wave(vec2 uv, vec4 w, out float ring_strength) {
	ring_strength = 0.0;
	if (w.z <= 0.0 || w.w <= 0.0001) {
		return vec2(0.0);
	}
	vec2 diff = uv - w.xy;
	float dist = length(diff * aspect_vec);
	float thick = 0.068;
	float ring = smoothstep(w.z - thick, w.z, dist) * (1.0 - smoothstep(w.z, w.z + thick, dist));
	ring_strength = ring * (w.w / 0.038);
	vec2 dir = dist > 0.0005 ? normalize(diff) : vec2(0.0);
	return dir * ring * w.w;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = (UV - zoom_center) * (1.0 - clamp(zoom_punch, 0.0, 0.14)) + zoom_center;
	float r1 = 0.0;
	float r2 = 0.0;
	vec2 off = calc_wave(uv, wave1, r1) + calc_wave(uv, wave2, r2);
	vec2 uv_g = clamp(uv - off, vec2(0.002), vec2(0.998));
	vec3 col;
	float c_split = chroma * max(0.35, clamp(r1 + r2, 0.0, 1.5));
	if (c_split > 0.0001) {
		vec2 dir_c = length(off) > 0.0001 ? normalize(off) * c_split : vec2(c_split * 0.5, 0.0);
		float cr = texture(screen_tex, clamp(uv_g - dir_c, vec2(0.002), vec2(0.998))).r;
		float cg = texture(screen_tex, uv_g).g;
		float cb = texture(screen_tex, clamp(uv_g + dir_c, vec2(0.002), vec2(0.998))).b;
		col = vec3(cr, cg, cb);
	} else {
		col = texture(screen_tex, uv_g).rgb;
	}

	if (timestop_amount > 0.001) {
		float td = length((uv - timestop_center) * aspect_vec);
		float mask = (1.0 - smoothstep(timestop_radius - 0.10, timestop_radius + 0.02, td)) * timestop_amount;
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float grain = (hash21(floor(uv * vec2(480.0, 270.0))) - 0.5) * 0.06;
		float ink_tone = smoothstep(0.10, 0.88, clamp(luma + grain, 0.0, 1.0));
		vec3 paper = mix(vec3(0.055, 0.055, 0.075), vec3(0.94, 0.91, 0.84), ink_tone);
		float edge_d = length((uv - vec2(0.5)) * vec2(1.15, 1.0));
		paper *= 1.0 - smoothstep(0.45, 0.92, edge_d) * 0.36;
		col = mix(col, paper, clamp(mask, 0.0, 1.0));
	}

	COLOR = vec4(col, 1.0);
}
