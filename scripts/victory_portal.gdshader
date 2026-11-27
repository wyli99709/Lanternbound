shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float age = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float flare : hint_range(0.0, 2.0) = 0.0;

float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}

void fragment() {
	float h = 1.0-UV.y;
	float x = (UV.x-0.5)*2.0;
	float n = noise(vec2(x*5.2,h*7.0-age*2.8));
	float detail = noise(vec2(x*10.5,h*13.0-age*5.4));
	float width = pow(1.0-h,0.70)*0.54+0.025;
	float bend = sin(h*9.0-age*4.0)*0.065*h;
	float flame = pow(max(0.0,1.0-abs(x+bend)/width),2.0);
	flame *= smoothstep(0.15,0.78,n*0.73+detail*0.35+(1.0-h)*0.25);
	float core = exp(-abs(x)*16.0)*pow(1.0-h,1.6);
	float halo = exp(-x*x*7.0-h*h*2.6)*0.13;
	float rays = 0.0;
	for (int i=0; i<9; i++) {
		float f = float(i);
		float slant = (f-4.0)*0.145;
		float pulse = 0.46+0.54*sin(age*(2.1+f*0.17)+f*2.2);
		float shaft = exp(-abs(x-slant*h)*115.0)*pow(1.0-h,1.15);
		rays += shaft*pulse*0.35;
	}
	float base = exp(-x*x*44.0-h*h*480.0)*1.5;
	float energy = flame*1.3+core*0.75+rays+base;
	vec3 gold = mix(vec3(1.0,0.36,0.025),vec3(1.0,0.87,0.11),clamp(energy,0.0,1.0));
	gold = mix(gold,vec3(1.0,1.0,0.87),clamp(energy-0.6,0.0,1.0));
	float edge = smoothstep(0.0,0.035,UV.x)*smoothstep(0.0,0.035,1.0-UV.x)*smoothstep(0.0,0.05,UV.y);
	COLOR = vec4(gold,clamp(energy+halo,0.0,1.0)*edge*reveal*(1.0+flare));
}
