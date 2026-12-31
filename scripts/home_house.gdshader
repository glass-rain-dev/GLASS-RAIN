shader_type spatial;
// The Homestead's house, and everything there of stone, brick, plaster and
// wood. UV metres along a face and down it from its top edge; UV2.x what it is,
// UV2.y its own chance (1 more than that: it is the house's own, and the fire
// that went through it from the east has been at it); COLOR its colour, in
// alpha how open to the sky it lies. The first twenty kinds are the Rooftops'
// (roof.gdshaderinc `skin`); its own:
//   20 terrazzo   21 plaster, painted, in a room   22 charred timber   23 field
//   stone   24 a wall broken through: hollow block   25 rock   26 a ceiling: its
//   plaster coming off the laths   27 a slab's broken edge   28 a length of wood,
//   painted or bare, with no joints in it
#include "roof.gdshaderinc"
#include "home_snow.gdshaderinc"
varying vec3 world;
varying vec3 way;
varying flat vec2 own;
varying vec3 paint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

// Stones of every size fitted together at p: this one's chance (x), how far in from its edge (y).
vec2 fitted(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec3 h = h23(c + o);
			vec2 r = o + 0.18 + 0.64 * h.xy - f;
			float d = dot(r, r) * mix(0.75, 1.35, h.z);
			if (d < d1) { d2 = d1; d1 = d; id = h.z * 0.7 + h.x * 0.3; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec2(id, sqrt(d2) - sqrt(d1));
}

void fragment() {
	int k = int(own.x + 0.5);
	float house = step(1.0, own.y);
	float mine = fract(own.y);
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(7.0, 22.0, far);
	vec3 n = normalize(NORMAL);
	float open = COLOR.a;
	vec2 p = UV;
	float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
	vec4 big = texture(relief, p * 0.037 + mine * 3.1);
	vec4 mid = texture(relief, p * 0.21 + mine * 7.7);
	vec3 g = texture(grain, p * 0.66 + mine).rgb;
	vec3 f = texture(grain, p * 2.4).rgb;
	// how the fire had it here: 0 smoked, at the west end, 1 burnt out
	float burn = house * clamp((world.x + 60.0) / 44.0 + (big.a - 0.5) * 0.30, 0.0, 1.0);
	float storey = clamp(floor((world.y - 0.25) / 4.2), 0.0, 3.0);
	float up_wall = (world.y - 0.3 - storey * 4.2) / 4.2;      // (up this storey, 0 to 1)
	float pit = 0.0;                                             // (how far down in a joint)
	Skin s;
	if (k < 20) {
		s = skin(k, p, paint, mine, far, way.y);
	} else {
		s.metal = 0.0;
		s.spec = 0.35;
		s.rough = 0.9;
		s.lean = (mid.rg * 2.0 - 1.0) * 0.3;
		s.col = paint;
		if (k == 20) {
			// chips of marble in a grey ground, laid between brass strips; dull, stained, cracked
			vec2 w = world.xz;
			vec2 q = w * 26.0;
			vec2 st = fitted(q);
			float vis = clamp(1.6 - px * 26.0, 0.0, 1.0);
			vec3 chip = mix(vec3(0.185, 0.165, 0.140), vec3(0.37, 0.35, 0.32), st.x) * mix(vec3(1.0), paint * 2.2, 0.35);
			vec3 bed = vec3(0.165, 0.160, 0.150);
			s.col = mix(bed * 1.45, mix(bed, chip, smoothstep(0.02, 0.10, st.y)), vis) * (0.80 + 0.35 * big.a);
			vec2 e = abs(fract(w / 1.5 + 0.5) - 0.5) * 1.5;
			float strip = line(min(e.x, e.y), 0.008);
			s.col = mix(s.col, vec3(0.23, 0.165, 0.075), strip * 0.8);
			s.rough = mix(0.42, 0.9, smoothstep(0.35, 0.7, texture(relief, w * 0.13).a));
			float crack = (1.0 - smoothstep(0.012, 0.045, texture(relief, w * 0.37 + 0.3).b)) * smoothstep(0.52, 0.66, texture(relief, w * 0.071 + 0.2).a) * near;
			s.col *= 1.0 - 0.6 * crack;
			float dirt = smoothstep(0.36, 0.72, texture(relief, w * 0.19 + 0.6).a * 0.6 + texture(grain, w * 0.8).r * 0.4);
			s.col = mix(s.col, vec3(0.072, 0.062, 0.052) * (0.75 + 0.5 * f.r), dirt * 0.58);
			s.rough = mix(s.rough, 0.95, dirt);
			s.lean = (texture(relief, w * 0.7).rg * 2.0 - 1.0) * (0.06 + 0.4 * dirt);
		} else if (k == 21) {
			// two coats of paint over plaster, blistered and coming away
			vec3 coat = paint * (0.86 + 0.2 * g.r) * (0.9 + 0.2 * big.a);
			float peel = mid.a * 0.55 + g.r * 0.25 + big.a * 0.20;
			float off = smoothstep(0.575 - 0.13 * burn, 0.59 - 0.13 * burn, peel);
			float lift = smoothstep(0.545 - 0.13 * burn, 0.575 - 0.13 * burn, peel) * (1.0 - off);
			vec3 under = mix(vec3(0.205, 0.195, 0.175), vec3(0.32, 0.305, 0.275), g.r) * (0.8 + 0.3 * f.g);
			s.col = mix(coat, under, off);
			s.col = mix(s.col, coat * 1.35, lift * 0.5);
			float bare = smoothstep(0.70 - 0.24 * burn, 0.715 - 0.24 * burn, big.a * 0.55 + mid.a * 0.30 + g.r * 0.15);
			vec4 b = courses(p, vec2(0.40, 0.20), 0.012, 0.5, px);
			s.col = mix(s.col, vec3(0.235, 0.135, 0.095) * mix(0.7, 1.15, b.x) * (1.0 - 0.45 * b.y), bare);
			float crack = (1.0 - smoothstep(0.012, 0.045, texture(relief, p * 0.43 + mine).b)) * smoothstep(0.54, 0.70, texture(relief, p * 0.083 + mine * 5.0).a) * near;
			s.col *= 1.0 - 0.55 * crack;
			// water that has come down it
			float wet = runs(p + mine * 9.0, 1.1, 3.4) * smoothstep(0.4, 0.7, big.a);
			s.col = mix(s.col, vec3(0.105, 0.078, 0.050), wet * 0.45);
			s.lean = s.lean * 0.5 + b.zw * 0.5 * bare + (vec2(mid.r, mid.g) - 0.5) * lift * 2.0;
		} else if (k == 22) {
			// char: crazed in blocks across the grain, silvered where the weather has had it
			vec2 q = p * vec2(0.9, 2.1) + mine * 11.0;
			float cz = texture(relief, q * vec2(1.6, 1.5)).b;
			float cut = 1.0 - smoothstep(0.02, 0.13, cz);
			s.col = mix(vec3(0.010, 0.0095, 0.0095), vec3(0.052, 0.049, 0.047), g.r * 0.6 + f.r * 0.4);
			s.col = mix(s.col, vec3(0.115, 0.112, 0.108), smoothstep(0.52, 0.80, mid.a) * open * 0.55);
			s.col *= 1.0 - 0.7 * cut * mix(0.4, 1.0, near);
			s.rough = 0.72;
			s.spec = 0.45;
			s.lean = s.lean * 0.6 + (texture(relief, q * vec2(1.6, 1.5)).rg * 2.0 - 1.0) * 0.9;
		} else if (k == 23) {
			vec2 q = p * vec2(1.9, 3.1) + (mid.rg - 0.5) * 0.35;
			vec2 st = fitted(q);
			float vis = clamp(1.6 - px * 4.5, 0.0, 1.0);
			float in_ = mix(0.8, smoothstep(0.03, 0.14, st.y), vis);
			vec3 stone = mix(vec3(0.115, 0.108, 0.104), vec3(0.315, 0.285, 0.240), st.x) * paint * 1.9 * (0.72 + 0.5 * g.r);
			stone = mix(stone, stone * vec3(1.12, 0.92, 0.76), step(0.62, fract(st.x * 5.3)));
			s.col = mix(vec3(0.120, 0.112, 0.100) * (0.7 + 0.5 * f.g), stone, in_);
			vec2 t = vec2(dFdx(in_), dFdy(in_));
			s.lean = (texture(relief, q * 0.43).rg * 2.0 - 1.0) * 0.9 + (texture(relief, p * 1.7).rg * 2.0 - 1.0) * 0.45 * near;
			s.col *= mix(0.62, 1.0, in_);
			pit = 1.0 - in_;
		} else if (k == 24) {
			vec4 b = courses(p, vec2(0.30, 0.20), 0.016, 0.5, px);
			s.col = vec3(0.215, 0.115, 0.078) * mix(0.62, 1.25, b.x) * (0.6 + 0.7 * g.r);
			vec2 q = fract(p / vec2(0.10, 0.10)) - 0.5;
			float hole = smoothstep(0.30, 0.24, max(abs(q.x), abs(q.y))) * step(0.35, b.x);
			s.col = mix(s.col, vec3(0.014, 0.012, 0.011), hole * 0.9 * near);
			s.col = mix(s.col, vec3(0.23, 0.22, 0.20) * (0.6 + 0.7 * g.r), max(b.y * 0.7, smoothstep(0.5, 0.75, mid.a) * 0.7));
			s.lean = (texture(relief, p * 1.5).rg * 2.0 - 1.0) * 1.3;
		} else if (k == 25) {
			vec3 aw = abs(way);
			vec2 w = aw.y > max(aw.x, aw.z) ? world.xz : (aw.x > aw.z ? world.zy : world.xy);
			vec4 r1 = texture(relief, w * 0.31 + mine);
			vec4 r2 = texture(relief, w * 1.3);
			s.col = mix(vec3(0.090, 0.092, 0.096), vec3(0.235, 0.232, 0.225), r1.a * 0.55 + texture(grain, w * 0.9).r * 0.45) * paint * 1.6;
			s.col *= 1.0 - 0.6 * (1.0 - smoothstep(0.015, 0.09, r1.b));
			s.col = mix(s.col, vec3(0.175, 0.190, 0.165), smoothstep(0.60, 0.72, r2.a) * 0.45);
			s.lean = (r1.rg * 2.0 - 1.0) * 1.3 + (r2.rg * 2.0 - 1.0) * 0.8 * near;
		} else if (k == 26) {
			vec2 w = world.xz;
			float fell = texture(relief, w * 0.083 + mine).a * 0.6 + texture(relief, w * 0.33).a * 0.3 + texture(grain, w * 0.9).r * 0.1;
			float gone = smoothstep(0.60 - 0.34 * burn, 0.612 - 0.34 * burn, fell);
			float lath = fract(w.y / 0.052);
			float vis = clamp(1.5 - px / 0.02, 0.0, 1.0);
			vec3 slat = mix(vec3(0.085, 0.062, 0.042), vec3(0.150, 0.112, 0.078), texture(grain, vec2(w.x * 0.2, floor(w.y / 0.052) * 0.37)).r);
			slat = mix(slat, vec3(0.006), (1.0 - smoothstep(0.10, 0.20, min(lath, 1.0 - lath))) * vis);
			float joist = 1.0 - smoothstep(0.045, 0.055, abs(fract(w.x / 0.6) - 0.5) * 0.6);
			slat *= 1.0 - 0.35 * joist;
			s.col = mix(paint * (0.8 + 0.25 * g.r), slat, gone);
			float ring = smoothstep(0.50, 0.56, big.a) * (1.0 - smoothstep(0.56, 0.62, big.a));
			s.col = mix(s.col, vec3(0.155, 0.112, 0.066), ring * 0.5 * (1.0 - gone));
			s.lean = s.lean * 0.6;
		} else if (k == 28) {
			float fig = texture(grain, p * vec2(1.7, 9.0) + mine * 3.0).r * 0.5 + texture(grain, p * vec2(9.0, 1.7) + mine * 5.0).g * 0.5;
			s.col = paint * (0.62 + 0.75 * fig) * (0.85 + 0.3 * mid.a);
			float worn = smoothstep(0.56, 0.68, mid.a * 0.6 + g.r * 0.4);
			s.col = mix(s.col, vec3(0.105, 0.080, 0.056) * (0.6 + 0.8 * fig), worn * 0.6);
			s.rough = 0.78;
		} else {
			// a slab snapped off: gravel in cement
			vec2 st = fitted(p * 15.0);
			s.col = mix(vec3(0.150, 0.146, 0.140), mix(vec3(0.120, 0.105, 0.090), vec3(0.34, 0.32, 0.29), st.x), smoothstep(0.03, 0.12, st.y) * near) * (0.7 + 0.55 * g.r);
			s.lean = (texture(relief, p * 1.9).rg * 2.0 - 1.0) * 1.7;
		}
	}
	float fl = way.y;
	float wall = 1.0 - smoothstep(0.35, 0.8, abs(fl));
	if (open > 0.5 && k != 25 && k != 22) {
		// out in it these twenty years
		float r = runs(p + mine * 9.0, 1.4, 2.8) * 0.7 + runs(p + 3.3, 4.1, 1.3) * 0.55 + runs(p + 7.1, 9.0, 0.6) * 0.35;
		float had = smoothstep(0.50, 0.68, open);
		r = clamp(r * (0.35 + 1.1 * big.a), 0.0, 1.0) * wall * had;
		s.col *= 1.0 - 0.50 * r;
		float moss = smoothstep(0.50, 0.74, big.a * 0.6 + g.r * 0.4) * (smoothstep(0.5, 0.95, fl) + wall * smoothstep(1.2, 0.2, world.y) * 0.8);
		s.col = mix(s.col, vec3(0.058, 0.066, 0.040) * (0.7 + 0.6 * g.g), clamp(moss, 0.0, 1.0) * 0.6 * had);
	}
	if (house > 0.5) {
		// smoke: up every wall to its ceiling, and out over each window it came from
		float haze = (g.r - 0.5) * 0.16 + (mid.a - 0.5) * 0.35;
		float soot = smoothstep(0.92 - 1.05 * burn, 1.12 - 0.75 * burn, up_wall + haze) * wall;
		soot = max(soot, step(fl, -0.5) * smoothstep(0.02, 0.45, burn + haze) * 0.94);
		soot = max(soot, smoothstep(0.42, 0.95, burn + haze * 0.7) * mix(0.9, 0.62, step(0.5, fl)));
		// (one runs into the other by how open it lies: a wall at just the
		// number they had been told apart by broke up into both)
		float outer = 0.0;
		if (open > 0.5 && wall > 0.5) {
			float bay = mod(world.x + 66.0, 6.0);
			float south = step(0.0, world.z);
			float head = mix(3.0, 3.3, south) / 4.2;
			float above = up_wall - head;
			above += step(above, -0.45);                                     // (it goes on over the next one's sill)
			float half_ = mix(1.0, 2.0, south);
			float d = abs(bay - 3.0) / half_ + above * 0.9 + haze * 1.6;
			outer = (1.0 - smoothstep(0.55, 1.15, d)) * smoothstep(0.75, 0.0, above) * smoothstep(0.10, 0.52, burn) * step(0.7, abs(way.z)) * step(abs(world.x + 36.0), 31.0);
			outer = max(outer, smoothstep(0.62, 1.05, burn + haze) * 0.72);
		}
		soot = mix(soot, outer, smoothstep(0.50, 0.70, open));
		s.col = mix(s.col, vec3(0.0125, 0.0118, 0.0118) * (0.8 + 0.6 * f.r), clamp(soot, 0.0, 1.0) * (k == 20 ? 0.75 : 0.95));
		s.rough = mix(s.rough, 0.95, soot);
	}
	// its edges rubbed pale
	float chip = smoothstep(9.0, 26.0, turning(n, VERTEX)) * smoothstep(0.34, 0.62, texture(grain, UV * 0.9).r) * (1.0 - smoothstep(8.0, 20.0, far));
	s.col = mix(s.col, s.col * 1.5 + 0.02, chip * 0.45);
	// the snow
	Snow sn = snow(world.xz + world.y * 0.37, far);
	float lie = held(fl, open, mid.a * 0.55 + g.r * 0.45);
	// (driven against a wall that faces the wind: in its joints, thicker toward its foot)
	float cling = texture(relief, p * vec2(0.13, 0.09) + 0.7).a * 0.50 + g.r * 0.28 + f.r * 0.22 + 0.16 * smoothstep(2.2, 0.0, world.y) + (k == 23 ? pit * 0.09 : 0.0);
	float to = max(dot(way.xz, -blown), 0.0) * 0.20 + (laden - 1.0) * 0.36;
	float drive = smoothstep(0.78, 1.06, cling + to) * wall * smoothstep(0.55, 0.75, open);
	lie = max(lie, drive * 0.70);
	s.col = mix(s.col, sn.col, lie);
	ALBEDO = s.col * mix(0.62, 1.0, open);
	ROUGHNESS = mix(s.rough, sn.rough, lie);
	METALLIC = s.metal * (1.0 - lie);
	SPECULAR = mix(s.spec, sn.spec, lie) * mix(0.35, 1.0, open);
	AO = mix(0.55, 1.0, open);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = leant(n, VERTEX, UV, -mix(s.lean, sn.lean, lie) * (1.0 - smoothstep(20.0, 55.0, far)));
}
