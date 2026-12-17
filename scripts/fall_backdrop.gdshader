shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float fade = 0.0;

void fragment() {
	vec3 scene = texture(screen, SCREEN_UV).rgb;
	float gray = dot(scene, vec3(0.299, 0.587, 0.114));
	float rim = smoothstep(0.12, 0.62, length(UV - vec2(0.5)));
	vec3 paper = mix(vec3(0.72, 0.71, 0.66), vec3(0.07, 0.08, 0.11), rim);
	COLOR = vec4(mix(scene, paper * (0.76 + 0.45 * gray), fade), 1.0);
}
