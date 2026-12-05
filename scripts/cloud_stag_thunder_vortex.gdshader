shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform float gather : hint_range(0.0, 1.0) = 0.0;
uniform float flow = 0.0;
uniform float flash = 0.0;

void fragment() {
	// Rotate the cloud texture before the quad is projected onto the fixed sky ellipse.
	// Padding keeps irregular vapor tips inside the quad throughout the rotation.
	vec2 point = (UV-vec2(0.5))*1.16;
	float radius = length(point);
	float inner = 1.0-clamp(radius*2.0,0.0,1.0);
	float angle = flow*(0.15+inner*0.10)+gather*inner*0.18;
	float c = cos(angle);
	float s = sin(angle);
	vec2 uv = mat2(vec2(c,s),vec2(-s,c))*point+vec2(0.5);
	float inside = step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
	vec4 tex = texture(TEXTURE,clamp(uv,vec2(0.0),vec2(1.0)));
	float core = 1.0-smoothstep(0.035,0.23,radius);
	float gold = smoothstep(0.02,0.19,tex.r-tex.b);
	vec3 electric = mix(vec3(0.23,0.67,1.0),vec3(1.0,0.89,0.56),gold);
	vec3 light = tex.rgb+electric*flash*(0.09+gold*0.10+core*0.20);
	COLOR = vec4(light,tex.a*power*inside);
}
