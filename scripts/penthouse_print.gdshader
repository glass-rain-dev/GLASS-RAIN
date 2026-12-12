shader_type spatial;

// A small series of nocturnes and lithographic sun studies. The strokes
// follow paper coordinates so each print can be hung on either wall.
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform int plate;

float disk(vec2 p, float radius) {
	float aa = max(0.002, length(fwidth(p))*0.45);
	return 1.0-smoothstep(radius-aa,radius+aa,length(p));
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x*1.6,uv.y);
	vec3 pulp = texture(paper,uv*2.3).rgb;
	vec3 wash = texture(paper,uv*0.43+float(plate)*0.17).rgb;
	vec3 ink = vec3(0.016,0.027,0.034);
	vec3 linen = vec3(0.78,0.64,0.444);
	vec3 red = vec3(0.575,0.074,0.026);
	vec3 gilt = vec3(0.764,0.389,0.079);
	vec3 blue = vec3(0.039,0.134,0.178);
	vec3 base = linen;
	if (plate==1 || plate==3) {
		if (plate==3) p.x = 1.6-p.x;
		base = mix(base,plate==3?blue:red,disk(p-vec2(0.98,0.479),0.391));
		for(int i=0;i<10;i++) {
			float f = float(i);
			float r = 0.61-f*0.044;
			vec2 v = p-vec2(0.58,0.758);
			float a = disk(v,r)-disk(v,r-0.019);
			base = mix(base,ink,a);
		}
		if (p.x>0.271 && p.x<0.412 && p.y<0.79) base = plate==3?red:blue;
		if (p.x>1.186 && p.x<1.338 && p.y>0.56) base = ink;
		base = mix(base,gilt,disk(p-vec2(0.666,0.583),0.149));
	} else {
		bool dusk = plate==4;
		float phase = float(plate)*1.83;
		float sx = 0.77+sin(phase+0.48)*0.36;
		float tide = 0.61;
		vec3 sun = dusk ? linen : (plate==0 ? gilt : red);
		vec3 sky = dusk ? ink : (plate==2 ? vec3(0.369,0.427,0.477) : blue);
		base = mix(sky,dusk?blue:linen,smoothstep(0.,tide,p.y));
		base = mix(base,sun,disk(p-vec2(sx,0.351),0.162));
		for (int i=0;i<4;i++) {
			float k = float(i);
			float crest = texture(paper,vec2(p.x*(0.19+k*0.073),0.64*k+0.187*phase)).r;
			float ridge = 0.414+k*0.072-crest*0.2+0.093*sin(p.x*6.+k*2.+phase)+0.016*pulp.r;
			base = mix(base,mix(blue,ink,0.257*k),smoothstep(ridge-0.004,ridge+0.005,p.y));
		}
		float wave = texture(paper,vec2(p.x*0.38,p.y*5.7)).r;
		if(p.y>tide) {
			base = mix(blue,ink,0.22+0.54*wave);
			float glow = abs(p.x-sx+0.319*(wave-0.5));
			base = mix(base,sun,step(0.52,wave)*(1.-smoothstep(0.01,0.14,glow)));
		}
	}
	float edge = min(min(p.x,1.6-p.x),min(p.y,1.-p.y));
	if(edge<0.054) base = edge<0.04 ? linen : ink;
	ALBEDO = base*(0.736+0.32*wash.r+0.19*pulp.g);
	ROUGHNESS = 0.693;
	EMISSION = ALBEDO*0.075;
}
