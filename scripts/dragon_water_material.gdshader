shader_type canvas_item;
render_mode unshaded;

uniform sampler2D sprite_sheet : source_color, filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.0,0.0,1.0,1.0);
uniform float age = 0.0;
uniform float progress = 1.0;
uniform float opacity = 1.0;
uniform float gold = 0.0;
uniform float facing = 1.0;
uniform float fps = 15.0;
uniform bool one_shot = false;
uniform float dissolve = 0.0;
uniform float flow_strength = 0.005;
varying vec4 vertex_tint;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
vec4 sample_frame(float frame,vec2 uv) {
	vec2 cell=vec2(mod(frame,4.0),floor(frame/4.0));
	vec2 source=crop.xy+uv*crop.zw;
	return texture(sprite_sheet,(cell+source)*vec2(0.25,0.5));
}
void vertex() { vertex_tint=COLOR; }
void fragment() {
	vec2 uv = UV;
	if (facing < 0.0) uv.x = 1.0 - uv.x;
	float phase = one_shot ? clamp(progress, 0.0, 1.0) * 7.0 : mod(age * fps, 8.0);
	float frame = floor(phase);
	float next = one_shot ? min(frame + 1.0, 7.0) : mod(frame + 1.0, 8.0);
	float blend = smoothstep(0.0, 1.0, fract(phase));
	vec2 drift = vec2(
		sin(uv.y * 25.0 - age * 13.0) + 0.45 * cos(uv.x * 19.0 + age * 5.0),
		sin(uv.x * 27.0 + age * 11.0) + 0.45 * cos(uv.y * 17.0 - age * 4.0)
	) * flow_strength;
	vec2 flow = clamp(uv + drift, vec2(0.003), vec2(0.997));
	vec4 water = mix(sample_frame(frame, flow), sample_frame(next, flow), blend);
	if (water.a < 0.025) {
		COLOR = vec4(0.0);
	} else {
		float luminance = dot(water.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 color = mix(vec3(luminance), water.rgb, 1.14);
		if (gold > 0.001) {
			vec3 royal_gold = mix(vec3(0.17, 0.04, 0.22), vec3(1.0, 0.77, 0.21), pow(luminance, 0.6));
			royal_gold = mix(royal_gold, vec3(1.0, 0.98, 0.80), smoothstep(0.76, 1.0, luminance));
			color = mix(color, royal_gold, gold);
		}
		color *= 1.06 + 0.04 * sin(age * 12.0 + uv.x * 19.0 + uv.y * 11.0);
		float edge = smoothstep(0.0, 0.025, uv.x) * smoothstep(0.0, 0.025, uv.y) * smoothstep(0.0, 0.025, 1.0 - uv.x) * smoothstep(0.0, 0.025, 1.0 - uv.y);
		float alpha = water.a * smoothstep(0.025, 0.16, water.a) * edge;
		if (dissolve > 0.001) {
			float erosion = noise(uv * 18.0 + vec2(age * 6.0, -age * 4.0)) * 0.75 + noise(uv * 35.0 - age * 3.0) * 0.25;
			alpha *= 1.0 - smoothstep(erosion - 0.08, erosion + 0.08, dissolve);
		}
		COLOR = vec4(color, alpha * opacity) * vertex_tint;
	}
}
