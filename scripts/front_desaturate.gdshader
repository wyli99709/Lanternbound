shader_type canvas_item;
uniform float desaturation : hint_range(0.0,1.0) = 0.0;
uniform float brightness : hint_range(0.0,1.2) = 1.0;
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float grey = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(source.rgb, vec3(grey), desaturation) * brightness, source.a);
}
