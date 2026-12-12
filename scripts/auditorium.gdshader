shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int fabric : hint_enum("Scagliola", "House", "Boards", "Velour", "Gold leaf") = 0;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

float noise(vec2 cell) {
	vec3 p = fract(cell.xyx*vec3(0.1031,0.1030,0.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec3 n = abs(face);
	vec2 p = n.y > 0.65 ? world.xz : vec2(n.x>n.z ? world.z : world.x,world.y);
	vec3 grit = texture(grain,p*0.91).rgb;
	vec3 cloud = texture(grain,p*0.12).rgb;
	vec3 large = texture(grain,p*0.047).rgb;
	float rough = 0.82;
	float relief = grit.g*0.0014;
	float grime = smoothstep(0.41,0.75,0.59*cloud.r + 0.41*large.r);
	float dust = (grit.g-0.5)*0.23;
	vec3 base;
	if (fabric == 0) {
		vec2 q = p + vec2(cloud.r*0.19+grit.r*0.03,cloud.r*0.61);
		float vein = texture(grain,q*0.17).b;
		float crack = (1.-smoothstep(0.018,0.048,vein))*smoothstep(0.32,0.63,grit.r);
		float worn = smoothstep(0.642,0.689,0.31*cloud.r+0.55*large.r+0.14*grit.r+dust*0.19);
		float seam = 1.-smoothstep(0.004,0.015,min(abs(mod(p.x+0.75,1.5)-0.75),abs(mod(p.y+1.5,3.)-1.5)));
		base = mix(vec3(0.352,0.286,0.216),vec3(0.228,0.174,0.124),grime);
		base *= 1.-0.43*crack-0.14*seam;
		base = mix(base,vec3(0.108,0.09,0.071)*(grit.r+0.51),worn);
		relief -= crack*0.004+worn*0.012+seam*0.002;
	} else if (fabric == 1) {
		// Rows torn down to their anchors. A worn carpet still runs down
		// either aisle, with the original moonlight catching the exposed slab.
		vec2 q = p + (grit.rg-0.5)*0.016;
		vec2 grid = q/vec2(2.1,2.6);
		vec2 d = (0.5-abs(fract(grid)-0.5))*vec2(2.1,2.6);
		float joint = 1.-smoothstep(0.005,0.014,min(d.x,d.y));
		float bolt = 1.-smoothstep(0.022,0.033,length(vec2(mod(p.x+0.35,0.7)-0.35,mod(p.y,2.6)-1.3)));
		float chip = (1.-smoothstep(0.03,0.07,cloud.b))*smoothstep(0.42,0.73,large.r);
		base = vec3(0.122,0.105,0.092)*(0.64+cloud.r*0.43+0.3*noise(floor(grid)));
		base *= (1.-0.53*joint)*(1.-0.51*chip)*(1.-0.91*bolt);
		relief -= joint*0.004+bolt*0.009+chip*0.004;
		float aisle = abs(abs(q.x)-9.15);
		if (aisle < 1.48 && face.y>0.95 && world.y<0.1 && p.y > -8.6) {
			float edge = smoothstep(1.31,1.48,aisle);
			float bald = smoothstep(0.6,0.68,cloud.r*0.55+grit.r*0.45+edge);
			float braid = 1.-smoothstep(0.015,0.032,min(abs(aisle-1.24),abs(aisle-1.03-0.105*sin(p.y*12.))));
			base = mix(mix(vec3(0.138,0.012,0.019),vec3(0.33,0.166,0.041),braid),base,bald);
			relief += 0.008*(1.-bald);
		}
		float scorch = 1.-smoothstep(1.4,3.45,length(world.xz-vec2(-3.5,-4.5))+cloud.r-0.55);
		base *= (1.-0.55*grime)*(1.-0.82*scorch);
		rough = 0.76;
	} else if (fabric == 2) {
		vec2 q = p.yx / vec2(0.182,3.42);
		q.y += floor(q.x)*0.37;
		vec2 d = (0.5-abs(fract(q)-0.5))*vec2(0.182,3.42);
		float seam = 1.-smoothstep(0.001,0.0045,min(d.x,d.y));
		float oak = texture(grain,vec2(0.13*p.x,2.13*p.y+cloud.r*0.36)).r;
		base = vec3(0.205,0.096,0.043)*(0.22+0.71*oak+0.54*noise(floor(q)));
		base *= (1.-0.65*seam)*(1.-0.5*grime);
		relief += 0.003*oak-0.006*seam;
		rough = 0.48+0.22*grime;
	} else if (fabric == 3) {
		float worn = smoothstep(0.52,0.78,grit.r*0.28+cloud.r*0.72);
		base = mix(vec3(0.174,0.009,0.017),vec3(0.073,0.005,0.01),worn);
		base *= 1.-0.51*grime;
		rough = 0.93;
		RIM = 0.28;
		RIM_TINT = 0.87;
		EMISSION = base*0.062;
	} else {
		float patina = smoothstep(0.59,0.789,0.61*cloud.r+0.39*grit.r);
		base = mix(vec3(0.68,0.339,0.088),vec3(0.072,0.094,0.069),patina);
		METALLIC = 0.59;
		rough = 0.36+0.39*patina;
		EMISSION = base*0.048;
	}
	ALBEDO = base*(1.+dust);
	ROUGHNESS = rough;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(relief)+b*dFdy(relief))/max(0.0000001,abs(det)));
}
