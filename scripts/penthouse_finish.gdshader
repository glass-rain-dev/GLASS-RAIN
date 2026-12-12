shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int finish : hint_enum("Calacatta", "Nero", "Walnut", "Brass", "Silk", "Damask", "Lacquer");
uniform vec3 tint : source_color = vec3(1.);
uniform bool storm;
varying vec3 world;
varying vec3 face;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

float stroke(float d, float w, float a) {
	return 1.-smoothstep(w-a,w+a,abs(d));
}

void fragment() {
	vec3 n = abs(face);
	vec2 p = n.y>0.68 ? world.xz : vec2(n.x>n.z ? world.z : world.x, world.y);
	float aa = min(0.08,length(fwidth(p))*0.4);
	vec3 swirl = texture(grain,p*0.067).rgb;
	vec3 haze = texture(grain,p*0.36).rgb;
	vec3 fleck = texture(grain,p*2.67).rgb;
	vec3 base = tint;
	float rough = 0.73;
	float metal = 0.;
	if (finish<2) {
		vec2 q = vec2(p.x+p.y*0.61,p.y-p.x*0.31);
		q += 0.48*(swirl.rr-0.5)+0.127*(haze.rr-0.5)+0.031*(fleck.rr-0.5);
		vec3 slab = texture(grain,q*vec2(0.123,0.045)).rgb;
		float ribbon = smoothstep(0.56,0.76,slab.r);
		float vein = 1.-smoothstep(0.009,0.062,slab.b+0.063*(fleck.r-0.5));
		float thread = 1.-smoothstep(0.016,0.048,haze.b);
		float t = (ribbon*0.39+vein*0.57+thread*0.14)*(0.38+haze.r);
		vec3 pale = vec3(0.769,0.75,0.679)*(0.87+swirl.r*0.23);
		base = finish==0 ? mix(pale,vec3(0.201,0.221,0.232),t) : mix(vec3(0.011,0.017,0.021),vec3(0.184,0.165,0.133),t);
		rough = 0.186+0.12*t+0.032*fleck.r;
		if (n.y>0.94 && world.y<0.035 && world.y>0.009 && finish==0) {
			vec2 joint = abs(mod(p+0.89,1.78)-0.89);
			base *= 1.-0.66*stroke(min(joint.x,joint.y),0.004,aa);
			float r = length(p);
			if (r<3.17) {
				float a = atan(p.y,p.x+0.00001);
				float ray = abs(sin(a*8.))*0.54+r;
				float tip = 2.22+0.39*cos(4.*a)+0.25*cos(8.*a);
				float rose = max(stroke(r-2.956,0.071,aa),stroke(r-2.724,0.037,aa));
				float inlay = max(stroke(r-3.076,0.013,aa),stroke(r-2.835,0.02,aa));
				if (ray<tip) {
					rose = 1.;
					inlay = step(0.,sin(8.*a))*0.84;
				}
				base = mix(base,vec3(0.018,0.035,0.037),rose);
				base = mix(base,vec3(0.51,0.293,0.105),inlay);
				metal = inlay*0.69;
				if (storm) rough *= 0.56;
			}
		}
	} else if (finish==2 || finish==6) {
		vec2 q = vec2(1.61*p.x+swirl.r*0.43+haze.r*0.05,p.y*0.19);
		if (finish==6) q = vec2(0.17*p.x,2.123*p.y+swirl.r*0.31);
		vec3 wood = texture(grain,q).rgb;
		base = mix(vec3(0.038,0.012,0.008),vec3(0.202,0.075,0.021),wood.r*wood.r);
		base *= 0.75+wood.b*0.29+swirl.r*0.27;
		rough = 0.343+0.041*wood.g;
		if (finish==2) {
			float x = abs(mod(p.x+0.49,0.98)-0.49);
			float d = max(x-0.371,abs(p.y-0.528)-0.334);
			base *= 1.-0.49*stroke(d,0.016,aa)-0.65*stroke(x-0.486,0.008,aa);
			metal = max(stroke(d-0.031,0.006,aa),stroke(p.y-0.934,0.012,aa));
			base = mix(base,vec3(0.52,0.299,0.086),metal);
		}
	} else if (finish==3) {
		metal = 0.68;
		rough = 0.289+0.059*fleck.g;
		base = mix(vec3(0.483,0.236,0.077),vec3(0.851,0.578,0.227),haze.r);
		EMISSION = base*0.027;
	} else {
		base *= 0.947 + 0.078*swirl.r+0.032*fleck.g;
		if (finish==5 && n.y<0.65) {
			vec2 cell = p/vec2(0.723,1.078);
			cell.x += floor(cell.y)*0.5;
			vec2 v = abs(fract(cell)-0.5);
			float leaf = length(vec2(v.x-0.094-0.104*sin(v.y*8.),(v.y-0.174)*0.71));
			float vine = max(stroke(leaf-0.093,0.009,aa),stroke(v.x+v.y-0.49,0.014,aa));
			base *= 0.66+0.22*vine;
			base += vec3(0.045,0.028,0.011)*vine;
			rough -= 0.24*vine;
		}
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
}
