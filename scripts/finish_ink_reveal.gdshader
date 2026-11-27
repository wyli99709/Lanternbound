shader_type canvas_item;
render_mode unshaded;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float glint : hint_range(0.0, 1.0) = 0.0;
varying vec4 item_color;

void vertex() { item_color = COLOR; }

void fragment() {
	vec4 art = texture(TEXTURE,UV);
	float across = UV.x*0.72+(1.0-UV.y)*0.28;
	float wipe = 1.0-smoothstep(reveal-0.08,reveal,across*0.84);
	art.rgb = mix(art.rgb,vec3(1.0,0.98,0.86),glint*0.64);
	COLOR = vec4(art.rgb,art.a*wipe)*item_color;
}
