shader_type canvas_item;
render_mode unshaded;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float seal : hint_range(0.0,1.0) = 0.0;
uniform float light : hint_range(0.0,1.0) = 0.0;
uniform vec2 clip_x = vec2(0.0,1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 local = (UV - atlas_rect.xy) / atlas_rect.zw;
	float distance_ = length((local - vec2(0.50,0.49)) * vec2(1.0,1.15));
	float radius = mix(0.95,-0.08,seal);
	float closing = 1.0 - smoothstep(radius,radius+0.13,distance_);
	closing *= step(clip_x.x,local.x) * step(local.x,clip_x.y);
	float warm = smoothstep(0.12,0.32,tex.r-tex.b);
	tex.rgb += vec3(0.20,0.08,0.015) * warm * light;
	COLOR = vec4(tex.rgb,tex.a * closing * (1.0-smoothstep(0.90,1.0,seal)));
}
