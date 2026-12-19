shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int finish : hint_enum("Plaster", "Terrazzo", "Exposed floor", "Snow", "Bark", "Enamel", "Timber") = 0;
uniform bool whiteout = false;
// Where each storey lies open to the sky (red the ground floor, green the first,
// blue the second), over the house's own ground: main.gd _est_sky.
uniform sampler2D sky : repeat_disable, filter_linear, hint_default_white;
const vec4 HOUSE = vec4(-66., -15., 60., 30.);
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

// The grain read through a cubic (four taps between texels): stretched over
// metres and read plainly, its smallest specks stood as blocks underfoot.
float soft(vec2 uv) {
	vec2 size = vec2(textureSize(grain, 0));
	vec2 q = uv*size-0.5;
	vec2 f = fract(q);
	vec2 i = q-f;
	vec2 f2 = f*f;
	vec2 f3 = f2*f;
	vec2 w0 = (1.-3.*f+3.*f2-f3)/6.;
	vec2 w1 = (4.-6.*f2+3.*f3)/6.;
	vec2 w3 = f3/6.;
	vec2 g0 = w0+w1;
	vec2 g1 = 1.-g0;
	vec2 a = (i-0.5+w1/g0)/size;
	vec2 b = (i+1.5+w3/g1)/size;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	return g0.y*(g0.x*textureGrad(grain,a,dx,dy).r + g1.x*textureGrad(grain,vec2(b.x,a.y),dx,dy).r)
		+ g1.y*(g0.x*textureGrad(grain,vec2(a.x,b.y),dx,dy).r + g1.x*textureGrad(grain,b,dx,dy).r);
}

// How open to the sky the floor is at p: 1 out of doors, 0 well under a roof,
// its edge wandering, as the wind carries the snow.
float open_at(vec2 p) {
	vec2 q = p+(vec2(soft(p*0.061+0.37),soft(p*0.057+0.71))-0.5)*2.6;
	vec2 uv = (q-HOUSE.xy)/HOUSE.zw;
	vec2 at = (p-HOUSE.xy)/HOUSE.zw;
	if (at.x<0. || at.y<0. || at.x>1. || at.y>1.) {
		return 1.;
	}
	vec3 s = textureLod(sky,uv,0.).rgb;
	return world.y<4.2 ? s.r : (world.y<8.4 ? s.g : s.b);
}

// How deep the snow lies on a floor (none under 0): whole out in the open,
// thinning in toward the roof, the stone through it where it is thin.
float lying(vec2 p, float open) {
	return (open-0.5)*0.8+0.5*(soft(p*0.049)-0.5)+0.3*(soft(p*0.149)-0.5)
		+0.06*(texture(grain,p*0.89).r-0.5)+0.03*(texture(grain,p*3.7).r-0.5)+(whiteout ? 0.15 : 0.);
}

// Its height: it banks up from its edge, rippled by the wind, powder on top.
float bank(float lie, vec2 p) {
	vec2 w = mat2(vec2(0.91,0.414),vec2(-0.414,0.91))*p;
	return 0.035*smoothstep(0.,0.45,lie)+smoothstep(0.,0.12,lie)*(0.012*soft(vec2(w.x*0.05,w.y*0.26))+0.0011*texture(grain,p*1.7).g);
}

void fragment() {
	vec2 slope = vec2(0.);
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
		// Brass dividers in terrazzo, one floor through the house, and the snow on it
		// wherever there is no roof (2 is the same, tagged snow underfoot).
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
		float open = face.y>0.7 ? open_at(p) : 0.;
		if (open>0.01) {
			float lie = lying(p,open);
			// The stone is dark and wet along the melt, then rimed, then under snow.
			float damp = smoothstep(-0.2,-0.04,lie);
			float rime = smoothstep(-0.09,0.03,lie)*(0.25+0.5*grit.g);
			float held = smoothstep(-0.01,0.1,lie+0.07*(fine.g-0.5));
			base *= 1.-0.35*damp;
			base = mix(base,vec3(0.42,0.49,0.59),rime*0.6);
			vec3 powder = mix(vec3(0.56,0.64,0.75),vec3(0.92,0.945,0.975),smoothstep(0.,0.36,lie));
			powder *= 0.95+0.1*fine.g;
			base = mix(base,powder,held);
			rough = mix(mix(rough,0.45,damp*(1.-rime)),0.93,held);
			float e = max(0.0025,length(fwidth(p))*0.6);
			float h = bank(lie,p);
			slope = vec2(bank(lying(p+vec2(e,0.),open),p+vec2(e,0.))-h,bank(lying(p+vec2(0.,e),open),p+vec2(0.,e))-h)/e;
			height *= 1.-held;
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
	// (the snow's own relief, worked out at the point: by the pixel's neighbours it came in blocks of two)
	NORMAL = normalize(NORMAL-(VIEW_MATRIX*vec4(slope.x,0.,slope.y,0.)).xyz);
}
