shader_type canvas_item;
render_mode unshaded;

uniform sampler2D dissolve_field : filter_linear, repeat_disable;
uniform float erosion : hint_range(0.0, 1.0) = 0.0;
varying vec4 item_color;

void vertex() { item_color = COLOR; }

void fragment() {
	float source_alpha = texture(TEXTURE,UV).a;
	float threshold = texture(dissolve_field,UV).r;
	float distance_to_edge = threshold-erosion;
	// A smooth, continuous turbulence field makes curled, ragged edges, without tiles.
	float keep = smoothstep(-0.021,0.021,distance_to_edge);
	float active = smoothstep(0.0,0.08,erosion);
	float petal_edge = (1.0-smoothstep(0.008,0.14,distance_to_edge))*active;
	vec3 blush = vec3(1.0,0.67,0.79);
	vec3 body = mix(vec3(1.0),blush,petal_edge*0.86);
	COLOR = vec4(body,source_alpha*keep*item_color.a);
}
