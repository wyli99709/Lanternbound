shader_type canvas_item;

uniform float half_height = 300.0;
varying float cliff_height;

void vertex() {
	cliff_height = VERTEX.y / half_height;
}

void fragment() {
	float top_mist = smoothstep(-1.0, -0.53, cliff_height);
	float bottom_mist = 1.0 - smoothstep(0.48, 1.0, cliff_height);
	COLOR.a *= top_mist * bottom_mist;
}
