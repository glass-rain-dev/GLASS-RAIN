shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int finish : hint_enum("Plaster", "Terrazzo", "Exposed floor", "Snow", "Bark", "Enamel", "Timber") = 0;
uniform bool whiteout = false;
varying vec3 world;
varying vec3 face;
varying vec3 local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
	local = VERTEX;
}

float hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float segment(vec2 q, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(q-a-d*clamp(dot(q-a,d)/dot(d,d),0.,1.));
}

void fragment() {
	vec3 n = abs(face);
	vec2 p = n.y > 0.7 ? world.xz : vec2(n.x>n.z ? world.z : world.x, world.y);
	if (finish == 4) {
		// Follow the tree's local axis even when windthrow lays it flat.
		p = vec2(atan(local.z,local.x+0.00001)*0.44,local.y);
	}
	vec3 ash = texture(grain, p*0.149).rgb;
	vec3 grit = texture(grain, p*0.89).rgb;
	vec3 fine = texture(grain, p*2.2).rgb;
	float drift = texture(grain, p*0.049).r;
	float burn = smoothstep(-64.,-15.,world.x+(ash.r-0.5)*15.);
	float soot = smoothstep(0.28,0.91,burn+0.52*drift-0.23);
	float dust = (grit.g-0.5)*0.08 + (fine.g-0.5)*0.09;
	float height = grit.r*0.002 + fine.g*0.00065;
	vec3 snow = mix(vec3(0.38,0.47,0.60),vec3(0.93,0.954,0.98),0.34*drift+0.52*ash.r+0.19*grit.r);
	vec3 base = vec3(0.1);
	float rough = 0.88;
	if (finish == 0) {
		// Old lime skim, black rain tracks and courses of common brick
		// where the render has lost its key. The eastern rooms burnt first.
		vec2 q = p + (grit.rg-0.5)*0.012;
		vec2 brick = q/vec2(0.305,0.108);
		brick.x += mod(floor(brick.y),2.)*0.5;
		vec2 edge = (0.5-abs(fract(brick)-0.5))*vec2(0.305,0.108);
		float aa = min(0.08, length(fwidth(q))*0.35);
		float joint = smoothstep(0.002-aa,0.009+aa,min(edge.x,edge.y));
		vec3 clay = vec3(0.22,0.092,0.052)*(0.64+hash(floor(brick))*0.66+grit.r*0.18);
		vec3 masonry = mix(vec3(0.098,0.084,0.072),clay,joint);
		float y = mod(world.y-0.3,4.2);
		float damp = (1.-smoothstep(0.,0.95,y))*0.11;
		float runoff = texture(grain,p*vec2(0.8,0.073)).r;
		float peel = ash.r*0.34+grit.r*0.13+drift*0.53+burn*0.34+damp+dust*0.54-0.096;
		float bare = smoothstep(0.68,0.701,peel);
		float chip = smoothstep(0.65,0.68,peel)-bare;
		float streak = smoothstep(0.36,0.76,runoff+0.12*ash.r)*smoothstep(0.5,3.8,y);
		vec3 skim = mix(vec3(0.47,0.421,0.34),vec3(0.235,0.22,0.198),ash.r);
		skim *= 1. - streak*0.47 - chip*0.38 - damp*2.1;
		// A faded petrol-green dado inside the undamaged west rooms.
		if (abs(world.z)<14.77 && n.y<0.5 && y<1.09 && world.x < -31.) {
			skim *= y>1.045 ? vec3(0.32,0.24,0.16) : vec3(0.34,0.63,0.71);
		}
		base = mix(skim,masonry,bare);
		height += 0.012*(1.-bare)+0.006*joint*bare;
		base *= mix(0.84,0.105,soot)*(1.-0.38*burn*ash.r);
	} else if (finish == 1 || finish == 2) {
		// Brass dividers in terrazzo in the halls. Outside, frost fills the cracks.
		vec2 tile = p/1.5;
		vec2 d = (0.5-abs(fract(tile)-0.5))*1.5;
		float aa = length(fwidth(p))*0.4;
		float edge = 1.-smoothstep(0.002-aa,0.008+aa,min(d.x,d.y));
		float chip = smoothstep(0.76,0.89,fine.b) - 0.52*(1.-smoothstep(0.14,0.23,fine.b));
		float split = (1.-smoothstep(0.02,0.052,ash.b)) * smoothstep(0.47,0.65,grit.r+0.14*burn);
		base = mix(vec3(0.256,0.211,0.174),vec3(0.15,0.161,0.146),hash(floor(tile))*0.59+drift*0.33);
		if (face.y<0.) {
			base = vec3(0.216,0.19,0.174);
			chip = 0.;
		}
		base *= (1.+0.54*chip)*(1.-0.62*split)*(0.63+ash.r*0.73);
		base = mix(base,vec3(0.131,0.081,0.049),edge)*(1.-0.89*soot);
		height += 0.0006*chip-0.003*(split+edge);
		rough = mix(0.49,0.96,soot);
		if (finish==2 && face.y>0.7) {
			float held = smoothstep(0.38,0.54,0.4*ash.r+0.34*drift+0.26*grit.r+(whiteout ? 0.075 : -0.033));
			base = mix(base,snow,held);
			height += held*0.014;
			rough = 0.93;
		}
	} else if (finish == 3) {
		vec2 w = mat2(vec2(0.91,0.414),vec2(-0.414,0.91))*p;
		float ridge = texture(grain,vec2(w.x*0.042,w.y*0.315+ash.r*0.22)).r;
		float pack = 0.;
		if (world.y<0.08) {
			float trail = min(segment(p,vec2(-39.,15.),vec2(-38.,23.)),segment(p,vec2(-38.,23.),vec2(-23.,35.)));
			pack = (1.-smoothstep(0.47,1.31,trail+0.81*(ash.r-0.5)))*(whiteout ? 0.23 : 1.);
		}
		base = snow * (0.81 + 0.4*ridge - 0.2*pack);
		height += ridge*0.031+ash.r*0.012+grit.g*0.0006-pack*0.026;
		rough = 0.87-pack*0.3;
	} else if (finish == 4) {
		float u = p.x + 0.046*(ash.r+grit.r*0.43);
		vec3 scale = texture(grain,vec2(u*2.4,p.y*0.38)).rgb;
		float fissure = smoothstep(0.08,0.6,scale.b+grit.r*0.34-0.12);
		base = mix(vec3(0.018,0.013,0.01),vec3(0.128,0.079,0.047),fissure*scale.r);
		float rime = smoothstep(0.8,1.,0.61*ash.r+0.39*scale.r+0.16*max(face.x,0.)+(whiteout ? 0.11 : 0.0));
		rime = max(rime,1.-smoothstep(0.,0.32,world.y+ash.r*0.24-0.1));
		base = mix(base,snow,rime*0.49);
		height += fissure*0.012 + rime*0.006;
	} else if (finish == 6) {
		vec3 timber = texture(grain,vec2(p.x*0.23,p.y*2.65+ash.r*0.16)).rgb;
		float splits = smoothstep(0.04,0.25,timber.b+0.11*grit.r);
		base = mix(vec3(0.018,0.012,0.01),vec3(0.096,0.043,0.019),timber.r*timber.r*splits);
		base = mix(base,vec3(0.014,0.011,0.009)*splits,soot);
		height += splits*0.0035+timber.r*0.002;
		rough = mix(0.53,0.91,soot);
	} else {
		float rust = smoothstep(0.565,0.661,0.42*ash.r+0.44*grit.r+0.14*fine.r+dust);
		base = mix(vec3(0.212,0.043,0.023),vec3(0.11,0.048,0.019)*ash.r,rust);
		base = mix(base,snow,smoothstep(0.7,0.9,face.y+0.32*(ash.r-0.57)));
		rough = mix(0.39,0.9,max(rust,face.y));
		height += 0.002*rust;
	}
	ALBEDO = base * (1.+dust*1.8);
	ROUGHNESS = rough;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(height)+b*dFdy(height))/max(0.0000001,abs(det)));
}
