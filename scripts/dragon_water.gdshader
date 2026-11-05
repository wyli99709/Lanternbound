shader_type canvas_item;
render_mode unshaded;

// All motion uses the simulation clock: pausing the game pauses the water.
uniform int effect = 0; // pearl, jet, wave, column, vortex, charge
uniform float age = 0.0;
uniform float progress : hint_range(0.0,1.0) = 1.0;
uniform float opacity : hint_range(0.0,1.0) = 1.0;
uniform float gold : hint_range(0.0,1.0) = 0.0;
uniform float facing = 1.0;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float water(vec2 p) { return noise(p)*0.57+noise(p*2.07+7.1)*0.28+noise(p*4.13)*0.15; }
float band(float v,float center,float width) { return 1.0-smoothstep(width*0.4,width,abs(v-center)); }

void fragment() {
	vec2 uv=UV;
	if(facing<0.0) uv.x=1.0-uv.x;
	vec2 p=uv*2.0-1.0;
	float t=age;
	float n=water(vec2(uv.x*7.0-t*3.0,uv.y*9.0+t));
	float alpha=0.0;
	float light=0.0;
	vec3 deep=mix(vec3(0.015,0.19,0.39),vec3(0.40,0.19,0.045),gold);
	vec3 cyan=mix(vec3(0.08,0.67,0.87),vec3(1.0,0.65,0.16),gold);
	vec3 white=mix(vec3(0.78,0.98,1.0),vec3(1.0,0.97,0.74),gold);
	if(effect==0 || effect==5) {
		float r=length(p), a=atan(p.y,p.x);
		float radius=effect==5 ? mix(0.12,0.62,progress) : 0.62;
		float edge=r+sin(a*5.0-t*8.0)*0.025+sin(a*9.0+t*5.0)*0.014;
		float body=1.0-smoothstep(radius-0.035,radius+0.025,edge);
		float swirl=sin(a*3.0+r*14.0-t*10.0+water(p*4.0)*3.0);
		float veins=smoothstep(0.60,0.98,swirl)*body;
		float rim=band(edge,radius-0.045,0.055);
		float glow=exp(-r*r*4.5)*0.35;
		light=clamp(0.50+n*0.32+veins*0.42+rim*0.45+(1.0-smoothstep(0.0,0.6,r))*0.22,0.0,1.3);
		alpha=body*0.95+glow*(1.0-body);
		// Broken orbital spray has a different angular speed than the core.
		float orbit=band(r,0.81+sin(a*3.0-t*2.0)*0.025,0.035);
		orbit*=smoothstep(-0.15,0.4,sin(a*4.0+t*7.0));
		alpha=max(alpha,orbit*0.75); light=max(light,orbit);
	} else if(effect==1) {
		float y=p.y+sin(uv.x*22.0-t*24.0)*0.025;
		float edge=(0.43+(n-0.5)*0.14)*progress;
		float body=1.0-smoothstep(edge-0.04,edge+0.035,abs(y));
		float streak=pow(max(0.0,sin(uv.x*48.0-t*38.0+y*16.0)),10.0);
		float rope=band(y,0.17*sin(uv.x*18.0-t*17.0),0.055);
		rope*=mix(0.2,1.0,smoothstep(0.25,0.65,water(vec2(uv.x*60.0-t*21.0,y*8.0))));
		float core=band(y,0.0,0.11);
		float ends=smoothstep(0.0,0.025,uv.x)*(1.0-smoothstep(0.96,1.0,uv.x));
		alpha=body*ends*0.94;
		light=0.42+n*0.3+rope*0.45+core*0.4+streak*0.4;
	} else if(effect==2) {
		float crest=0.73-0.55*exp(-pow((uv.x-0.64)*3.3,2.0));
		crest+=sin(uv.x*17.0-t*15.0)*0.024;
		float body=smoothstep(crest-0.015,crest+0.045,uv.y)*(1.0-smoothstep(0.91,0.97,uv.y));
		body*=smoothstep(0.04,0.25,uv.x)*(1.0-smoothstep(0.86,0.97,uv.x));
		vec2 curl=(uv-vec2(0.66,0.36))*vec2(1.0,0.83);
		float cr=length(curl), ca=atan(curl.y,curl.x);
		float foam=band(uv.y,crest+0.02,0.05);
		float spiral=band(cr,0.12+0.025*sin(ca*2.0-t*11.0),0.035);
		spiral*=smoothstep(-2.6,-1.3,ca);
		alpha=max(body*0.92,spiral*0.9);
		light=0.38+n*0.45+foam*0.6+spiral*0.65;
	} else if(effect==3) {
		float x=p.x+sin(uv.y*18.0+t*15.0)*0.055;
		float width=(0.48+(n-0.5)*0.16)*progress;
		float body=1.0-smoothstep(width-0.06,width+0.04,abs(x));
		float streams=pow(max(0.0,sin(x*22.0+uv.y*10.0+t*24.0)),7.0);
		streams*=smoothstep(0.2,0.65,water(vec2(x*16.0,uv.y*38.0+t*18.0)));
		float crown=band(uv.y,0.08+sin(p.x*9.0+t*20.0)*0.025,0.045);
		float ends=smoothstep(0.01,0.07,uv.y)*(1.0-smoothstep(0.97,1.0,uv.y));
		alpha=body*ends*0.9;
		light=0.36+n*0.4+streams*0.7+crown*0.7;
	} else {
		float r=length(p), a=atan(p.y,p.x);
		float ring=band(r,0.45+progress*0.33,0.035);
		float spiral=pow(max(0.0,sin(a*3.0+r*22.0-t*11.0)),9.0);
		float disk=(1.0-smoothstep(0.68,0.98,r))*smoothstep(0.05,0.26,r);
		alpha=max(ring*0.6,spiral*disk*0.7);
		light=0.6+spiral*0.5;
	}
	vec3 color=mix(deep,cyan,clamp(light,0.0,1.0));
	color=mix(color,white,clamp((light-0.6)*1.6,0.0,1.0));
	COLOR=vec4(color,clamp(alpha,0.0,1.0)*opacity)*COLOR;
}
