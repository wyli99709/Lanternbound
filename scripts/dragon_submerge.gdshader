shader_type canvas_item;
render_mode unshaded;
uniform vec4 atlas_rect = vec4(0.0,0.0,1.0,1.0);
uniform float visible_height : hint_range(0.0,1.0) = 1.0;
uniform float age = 0.0;
void fragment() {
	// Fragment COLOR already includes the sprite texture and modulation.
	vec4 tex=COLOR;
	vec2 local=(UV-atlas_rect.xy)/atlas_rect.zw;
	float line=visible_height+sin(local.x*28.0+age*18.0)*0.014;
	float keep=1.0-smoothstep(line-0.012,line+0.012,local.y);
	float edge=(1.0-smoothstep(0.0,0.025,abs(local.y-line)))*step(0.01,visible_height)*step(visible_height,0.99);
	tex.rgb=mix(tex.rgb,vec3(0.45,0.94,1.0),edge*0.8);
	COLOR=vec4(tex.rgb,tex.a*keep);
}
