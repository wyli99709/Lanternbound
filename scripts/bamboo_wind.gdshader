shader_type canvas_item;
render_mode unshaded;

uniform float wind_time = 0.0;
uniform float lantern_strength : hint_range(0.0, 0.4) = 0.16;

float lamp_mask(vec2 uv, vec2 center, vec2 radius) {
	vec2 p = (uv-center)/radius;
	return exp(-dot(p,p)*2.0);
}

void fragment() {
	float t = wind_time;
	vec4 original = texture(TEXTURE, UV);
	// Never displace the painted photograph/illustration coordinates.
	// Bamboo trunks, rocks and paths stay rigid. Separate canopy geometry
	// supplies wind movement, while this shader only modulates lamp light.
	vec4 color = original;
	float left = lamp_mask(UV,vec2(0.196,0.452),vec2(0.025,0.055));
	float path = lamp_mask(UV,vec2(0.582,0.630),vec2(0.012,0.028));
	float distant = lamp_mask(UV,vec2(0.741,0.596),vec2(0.010,0.025));
	float shrine = lamp_mask(UV,vec2(0.731,0.482),vec2(0.012,0.030));
	float a = 0.68*sin(t*1.65)+0.32*sin(t*3.17+0.7);
	float b = 0.65*sin(t*1.43+2.1)+0.35*sin(t*2.73+1.3);
	float flicker = left*a+path*b+distant*sin(t*1.57+4.2)+shrine*sin(t*1.24+0.8);
	color.rgb *= 1.0+flicker*lantern_strength;
	color.rgb += vec3(1.0,0.55,0.15)*max(0.0,flicker)*lantern_strength*0.12;
	COLOR = color;
}
