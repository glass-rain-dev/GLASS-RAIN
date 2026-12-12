shader_type spatial;

// One woven field per carpet. Fit an integer repeat inside a continuous
// guard stripe, including on the 43 metre runners through the gallery.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 extent;
uniform vec3 ground : source_color;
uniform vec3 border : source_color;
uniform vec3 braid : source_color;
uniform int design;
uniform bool storm;
uniform ivec2 broken;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float line(float d,float radius,float aa) {
	return 1.-smoothstep(radius-aa,radius+aa,abs(d));
}

void fragment() {
	vec2 q = (UV-0.5)*extent;
	if (extent.y>extent.x) q=q.yx;
	float w = min(extent.x,extent.y);
	float l = max(extent.x,extent.y);
	float guard = min(0.77,0.141*w);
	vec2 p = q/guard;
	vec2 edge = vec2(l,w)*0.5/guard-abs(p);
	float x = min(edge.x,edge.y);
	float aa = clamp(length(fwidth(p))*0.48,0.002,0.48);
	vec3 fibre = texture(grain,world.xz*2.86).rgb;
	vec3 cloth = texture(grain,world.xz*0.34).rgb;
	vec2 field = vec2(l,w)/guard-2.29;
	float count = max(1.,round(field.x/field.y));
	vec2 repeat = vec2(field.x/count,field.y);
	vec2 cell = fract((p+field*0.5)/repeat)-0.5;
	vec2 v = cell*2.;
	float r = length(v);
	float a = atan(v.y,v.x+0.00001);
	float lobes = design==1 ? 6. : 8.;
	float petals = abs(cos(lobes*a));
	float star = r+0.089*(1.-petals);
	float scale = aa*2./repeat.y;
	vec3 ivory = vec3(0.65,0.494,0.299);
	vec3 ink = mix(border,ground,0.23)*0.67;
	vec3 jade = vec3(0.041,0.128,0.108);

	// Seeded diamonds between medallions, cloves in the four corners.
	vec2 tile = abs(fract(p*0.98+0.5)-0.5);
	float knot = tile.x+tile.y;
	float seed = line(knot-0.144,0.032,aa)+line(knot,0.046,aa);
	vec3 base = mix(ground,braid,seed*0.48);
	float corner = length(1.-abs(v));
	base = mix(base,border,1.-smoothstep(0.49,0.52,corner));
	base = mix(base,braid,line(corner-0.465,0.016,scale));
	base = mix(base,ivory,line(corner-0.33-0.052*petals,0.016,scale)*0.77);
	if (design==3) {
		star = max(max(abs(v.x),abs(v.y)),0.7071*(abs(v.x)+abs(v.y)));
	}
	base = mix(base,ink,1.-smoothstep(0.69-scale,0.69+scale,star));
	base = mix(base,braid,line(star-0.679,0.018,scale));
	base = mix(base,border,1.-smoothstep(0.56-scale,0.56+scale,star));
	base = mix(base,ivory,line(star-0.585,0.012,scale));
	float leaf = length(vec2((r-0.331)*0.89,sin(a*lobes*0.5)*0.257));
	base = mix(base,jade,1.-smoothstep(0.092-scale,0.092+scale,leaf));
	base = mix(base,braid,line(leaf-0.099,0.022,scale));
	base = mix(base,ivory,line(leaf,0.021,scale));
	base = mix(base,braid,line(r-0.13,0.027,scale));
	base = mix(base,ivory,line(r,0.061,scale));
	// Fine radial stems and double lines on large carpets. Fade these
	// before the stitch width falls below a pixel on a distant runner.
	float stem = abs(cos(a*lobes*0.5))*r;
	float tendril = line(stem-0.033*sin(33.*r),0.008,scale);
	tendril *= smoothstep(0.137,0.21,r)*(1.-smoothstep(0.425,0.49,r));
	float lace = max(tendril,line(star-0.733,0.007,scale));
	base = mix(base,braid,lace*0.87*(1.-smoothstep(0.002,0.022,scale)));
	if (x<1.17) {
		float u = edge.x<edge.y ? p.y : p.x;
		float rope = sin(u*7.7);
		vec2 loop = vec2(fract(u*0.614+0.5)-0.5,x-0.575);
		float lozenge = abs(loop.x)*0.68+abs(loop.y);
		vec3 band = mix(border,ink,step(0.32,abs(x-0.575)));
		band = mix(band,braid,line(lozenge-0.209,0.032,aa));
		band = mix(band,ivory,line(lozenge,0.055,aa));
		band = mix(band,braid,line(abs(x-0.575)-0.414-rope*0.041,0.03,aa));
		band = mix(band,braid,line(abs(x-0.575)-0.307,0.017,aa));
		band = mix(band,ivory,line(abs(x-0.575)-0.532,0.024,aa));
		base = mix(band,base,smoothstep(1.12-aa,1.12+aa,x));
	}
	float fuzz = 0.87+0.34*(fibre.g-0.5)+0.26*cloth.r;
	float wet = 0.;
	if (storm) {
		wet = 1.-smoothstep(1.6,3.8,length(world.xz));
		ivec2 bay = ivec2(clamp(floor((world.xz+vec2(50.,35.))/5.),vec2(0.),vec2(19.,13.)));
		if ((broken.x & (1<<bay.x))!=0) wet = max(wet,smoothstep(29.8,34.,-world.z+cloth.r));
		if ((broken.y & (1<<bay.y))!=0) wet = max(wet,smoothstep(44.8,49.,world.x+cloth.r));
	}
	ALBEDO = mix(base,vec3(dot(base,vec3(0.21,0.72,0.07))),0.105)*fuzz*(1.-wet*0.36);
	ROUGHNESS = 0.967-wet*0.323;
	RIM = 0.12;
	RIM_TINT = 0.88;
}
