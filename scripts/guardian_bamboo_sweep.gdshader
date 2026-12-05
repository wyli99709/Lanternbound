shader_type canvas_item;
render_mode unshaded;

uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float flow : hint_range(0.0, 1.0) = 0.0;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	uv.y += sin(uv.x * 11.0 - flow * 5.0) * 0.009 * flow;
	vec4 paint = texture(TEXTURE, uv);
	// Reveal from the tight left root along the selected bamboo wind strokes.
	float travel = UV.x * 0.77 + (1.0 - UV.y) * 0.23;
	float growth = smoothstep(travel - 0.075, travel + 0.04, reveal * 1.15);
	float noise = grain(floor(UV * vec2(104.0, 52.0)));
	float erosion = smoothstep(dissolve - 0.17, dissolve + 0.07, noise);
	float tail = 1.0 - smoothstep(0.45, 1.0, dissolve);
	paint.a *= growth * mix(1.0, erosion * tail, smoothstep(0.0, 0.20, dissolve));
	COLOR = paint * vertex_tint;
}
