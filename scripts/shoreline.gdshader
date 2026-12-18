shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind : hint_enum("Lime", "Red", "Inside", "Pier", "Hull", "Stone", "Steps", "Posts", "Stringer");
uniform bool storm;
varying vec3 world;
varying vec3 axis;
varying vec3 local;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	local = VERTEX;
	axis = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	vec3 n = abs(axis);
	vec2 p = n.y>0.7 ? world.xz : vec2(n.x>n.z ? world.z : world.x,world.y);
	if (kind==4) p = vec2(local.z,local.y+local.x*0.24);
	if (kind==8) p = p.yx;
	vec3 sand = texture(grain,p*0.089).rgb;
	vec3 grit = texture(grain,p*0.57).rgb;
	vec3 fine = texture(grain,p*2.21).rgb;
	float broad = texture(grain,p*0.031).r;
	float salt = smoothstep(0.52,0.77,sand.r*0.48+grit.r*0.36+fine.r*0.16);
	float wet = max(storm ? 0.71 : 0.,1.-smoothstep(0.,1.5,world.y + sand.r-0.8));
	float h = fine.g*0.0018 + grit.r*0.003;
	float rough = 0.83;
	vec3 base;
	if (kind<=2 || kind==6) {
		// The lighthouse courses close exactly around the shaft (main.gd LH_AT).
		// Outside it is bare granite since 2026-12-17 (it was whitewash banded
		// red): big courses, sooted and pocked where the landing's shells hit it.
		vec2 tower = world.xz-vec2(-36.,60.5);
		float turn = atan(tower.y,tower.x+0.00001)/6.283185;
		float rows = (world.y-13.75)/(kind==2 ? 0.244 : 0.46);
		float wall = length(tower);
		float across = turn*(kind==2?40.:30.);
		if (wall>5.37 || n.y>0.74) across = p.x*(kind==2 ? 1.89 : 1.0);
		vec2 uv = vec2(across,rows);
		if (kind==6) uv = p*1.63;
		uv += 0.018*(fine.rg-0.5);
		uv.x += 0.5*mod(floor(uv.y),2.);
		vec2 edge = abs(fract(uv)-0.5);
		float aa = min(0.15,length(fwidth(p))*1.29);
		float joint = smoothstep(0.469-aa,0.495+aa,max(edge.x,edge.y));
		float leach = texture(grain,vec2(p.x*0.66,p.y*0.066)).r;
		float scab = smoothstep(0.642,0.688,0.34*sand.r+0.38*grit.r+0.28*fine.r);
		vec3 plaster = kind<=1 ? vec3(0.45,0.452,0.448) : vec3(0.896,0.851,0.732);
		if (kind==2 && mod(world.y-13.75-(turn-0.16667)*5.+5.,5.)<1.14) {
			plaster = vec3(0.064,0.179,0.191);
		}
		if (kind==6) plaster = vec3(0.252,0.249,0.213);
		base = mix(plaster,kind<=1 ? vec3(0.15,0.16,0.14) : vec3(0.27,0.157,0.087),scab*0.81);
		base *= (1.-0.29*joint)*(1.-0.294*smoothstep(0.39,0.83,leach))*(0.85+0.2*sand.r);
		h -= 0.004*joint+0.003*scab;
		if (kind<=1) {
			base *= 0.82+0.3*texture(grain,floor(uv)*0.137).r;   // block by block
			base *= 0.9+0.2*fine.b;
			float soot = smoothstep(0.6,0.8,texture(grain,vec2(turn*3.1,world.y*0.045)).g+0.25*grit.g);
			base = mix(base,vec3(0.045,0.042,0.04),soot*0.85);
			float pock = smoothstep(0.84,0.9,texture(grain,vec2(turn*23.,world.y*0.55)).b);
			base *= 1.-pock*0.65;
			h -= pock*0.012;
		}
		rough = 0.741;
	} else if (kind==5) {
		float y = world.y+0.58*sin(world.x*0.207+world.z*0.116)+sand.r*0.47+grit.r*0.09;
		float bed = texture(grain,vec2(y*0.092,p.x*0.017)).r;
		float lip = smoothstep(0.33,0.42,bed);
		float crack = 1.-smoothstep(0.018,0.086,sand.b+0.11*grit.r-0.056);
		// dark coastal rock since 2026-12-17 (it was tan sandstone)
		base = mix(vec3(0.075,0.078,0.082),vec3(0.36,0.365,0.37),bed*0.765+lip*0.31);
		base = mix(base,vec3(0.13,0.155,0.14),smoothstep(0.49,0.86,broad));
		base *= vec3(0.54,0.545,0.55)*(0.74+0.43*grit.r)*(1.-crack*0.47);
		base = mix(base,vec3(0.25,0.27,0.22),salt*smoothstep(0.28,0.79,axis.y)*0.59);
		h += lip*0.013-crack*0.019+grit.r*0.025;
	} else {
		if (kind==7) p = p.yx;
		vec2 q = vec2(p.x*0.119,p.y*1.632+sand.r*0.286+grit.r*0.101);
		vec3 timber = texture(grain,q).rgb;
		float splits = (1.-smoothstep(0.01,0.12,timber.b))*smoothstep(0.38,0.58,grit.r);
		base = mix(vec3(0.081,0.046,0.022),vec3(0.387,0.281,0.183),timber.r*0.81+salt*0.136);
		base *= 1.-0.71*splits;
		if (kind==4) {
			float paint = smoothstep(0.404,0.521,sand.r*0.43+grit.r*0.46+fine.r*0.11);
			float line = local.y-0.0068*local.z*local.z;
			vec3 old = (line<2.96 ? vec3(0.038,0.148,0.144) : vec3(0.54,0.409,0.223));
			base = mix(base,old,paint*0.77);
		}
		if (kind==7) base *= vec3(0.47,0.49,0.49);
		h += 0.004*timber.r-0.007*splits;
		rough = 0.69;
	}
	ALBEDO = base*(1.-wet*0.33)*(0.9+fine.g*0.19);
	ROUGHNESS = mix(rough,0.271,wet);
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(0.0000001,abs(det)));
}
