shader_type canvas_item;
uniform float light_amount = 1.0;
void fragment() {
	vec4 src = texture(TEXTURE,UV);
	vec3 silhouette = vec3(0.26,0.31,0.29);
	COLOR = vec4(mix(silhouette,src.rgb,light_amount),src.a*mix(0.42,1.0,light_amount));
}
