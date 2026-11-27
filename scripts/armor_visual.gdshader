shader_type canvas_item;
render_mode unshaded;

uniform sampler2D body_texture : filter_nearest, repeat_disable;
uniform vec2 body_origin;
uniform vec2 body_pixel_size;
varying vec2 body_uv;

void vertex() {
	body_uv = body_origin + VERTEX * body_pixel_size;
}

void fragment() {
	vec4 original = texture(body_texture, body_uv);
	// Follow the original teal tunic. Face, hair, scarf, palms, belt and legs
	// retain their source pixels as the existing animation turns and bends.
	float green_red = original.g - original.r;
	float green_blue = original.g - original.b * 0.98;
	float cloth = smoothstep(0.018, 0.055, green_red);
	cloth *= smoothstep(-0.009, 0.015, green_blue);
	cloth *= smoothstep(0.06, 0.15, original.g);
	COLOR.a *= cloth * original.a;
}
