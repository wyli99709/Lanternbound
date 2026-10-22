shader_type canvas_item;
// 不切图的跑动蒙皮：整张 run_a 作为纹理，只在髋部以下对两条腿
// 施加平滑的左右摆动/抬脚权重；灯坠区域权重置零，避免灯坠被拉扯。
// 披风单独加一点滞后摆动，手、短棍和灯坠始终完整。
uniform float phase = 0.0;
uniform float leg_amp = 15.0;
uniform float leg_lift = 10.0;
uniform float lean = 0.04;
uniform float bob = 0.0;
uniform float cape_amp = 2.0;

void vertex() {
	vec2 p = VERTEX.xy;
	float hip = 0.735 * 512.0;
	float w = smoothstep(hip - 10.0, hip + 42.0, p.y);
	// 左腿（后腿）与右腿（前腿）平滑分区，避免中缝硬切。
	float side = smoothstep(0.40, 0.60, UV.x);
	float swing = sin(phase + side * 3.14159265);
	// 小腿比大腿多摆一点，近似膝盖弯曲，避免整条腿像一根棍子。
	float lower = smoothstep(hip, hip + 92.0, p.y);
	float legx = swing * leg_amp * w * (0.58 + 0.42 * lower);
	float legy = -max(0.0, swing) * leg_lift * w;
	// 灯坠区域保持不动。
	float ld = distance(UV, vec2(0.468, 0.747));
	float lw = 1.0 - smoothstep(0.036, 0.070, ld);
	legx *= (1.0 - lw);
	legy *= (1.0 - lw);

	p.x += legx;
	p.y += legy;

	// 披风尾端轻微滞后摆动，靠领口处权重为 0。
	float cape_w = smoothstep(0.47, 0.20, UV.x)
		* smoothstep(0.50, 0.56, UV.y)
		* (1.0 - smoothstep(0.63, 0.68, UV.y));
	p.x += sin(phase * 2.0 + UV.y * 9.0) * cape_amp * cape_w;
	p.y += cos(phase * 2.0 + UV.x * 8.0) * cape_amp * 0.35 * cape_w;

	// 上身轻微前倾 + 上下起伏；腿的权重区域不受前倾影响。
	float upper = max(0.0, hip - p.y);
	p.x += lean * upper;
	p.y -= bob * (1.0 - w);
	VERTEX.xy = p;
}
