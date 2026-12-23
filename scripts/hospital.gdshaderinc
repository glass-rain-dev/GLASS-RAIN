// The hospital's finish, all of it (hospital_kit.gd): the vertex colour says
// what a face is made of. Two shaders are made of it. The rooms
// (hospital.gdshader): a cell's own number, its lamps, how far its glass has
// gone and which of its sides are torn away come with the instance. And, with
// SHARDS defined, what his last stage breaks their fronts into
// (hospital_shard.gdshader, cut by hospital_shards.gd): there the room's part
// comes with the vertex, and where each shard is, and what he is doing with it,
// out of a texture. Whole, the two draw the same.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet : hint_range(0, 1) = 0.45;
uniform float power : hint_range(0, 1) = 1.0;   // the lamps still burning, as a share
uniform vec3 sky_tint : source_color = vec3(0.62, 0.64, 0.68);
#ifdef SHARDS
uniform sampler2D shards : filter_nearest, repeat_disable;     // five texels a shard
instance uniform float loose = 0.0;             // 0 whole, 1 hung apart with light in the cracks
uniform vec3 joint_col : source_color = vec3(1.0, 0.88, 0.7);
uniform vec3 wrath : source_color = vec3(1.0, 0.16, 0.07);     // ...where he is about to do something with it
#else
uniform float beyond : hint_range(0, 1) = 0.0;  // how far gone the blocks past the plaza are
instance uniform vec4 tag = vec4(0.0);          // (a thing drawn by itself: what INSTANCE_CUSTOM is to a cell)
instance uniform float gather = 0.0;            // the small stuff, on its way back up into the walls it came out of
#endif

varying vec3 lp;
varying vec3 ln;
varying vec3 wp;
varying vec3 wn;
varying vec2 lay;
varying flat vec3 eye;
varying flat vec4 cu;
varying flat float kind;

#ifdef SHARDS
varying vec2 fp;                // where on its face, from the shard's own middle
varying float dep;              // ...and how far in behind it
varying flat vec3 e0;           // the sides of the shard that pass near here: the way out over each, and how far off it is
varying flat vec3 e1;
varying flat vec3 e2;
varying flat vec3 e3;
varying flat float hot;
varying flat float lamp_on;     // the light is behind it: it hangs where it hung
varying flat float what;        // 0 the front of a room, 1 the wall broken through, 2 what is behind the glass, 3 a splinter, 4 the ends of floors and walls
varying flat float num;

vec3 turned(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

// About w, by as much as it is long.
vec4 turn(vec3 w) {
	float a = length(w);
	return a < 1e-5 ? vec4(0.0, 0.0, 0.0, 1.0) : vec4(w / a * sin(a * 0.5), cos(a * 0.5));
}

void vertex() {
	int id = int(CUSTOM1.x + 0.5);
	vec4 at = texelFetch(shards, ivec2(0, id), 0);       // where its middle is, and how big it is drawn
	vec4 q = texelFetch(shards, ivec2(1, id), 0);        // how it is turned from the way it stood
	vec4 how = texelFetch(shards, ivec2(2, id), 0);      // how red, how much of its glass has gone, its lamps, the light behind it
	vec4 off = texelFetch(shards, ivec2(3, id), 0);      // how it hangs: how far out of its place, and how much that still holds
	vec4 askew = texelFetch(shards, ivec2(4, id), 0);    // ...how askew, and how far drawn in from its neighbours
	what = floor(CUSTOM1.w + 0.5);
	lp = CUSTOM0.xyz;
	ln = NORMAL;
	fp = UV;
	dep = UV2.x;
	hot = how.x;
	lamp_on = how.w;
	num = fract(float(id) * 0.61803);
	float s = num * 6.2832;
	float k = loose * off.w;
	vec3 rest = VERTEX;
	vec3 v = rest;
	if (what == 3.0) {
		// a splinter: up out of the crack it came of, and turning over there
		vec3 c = CUSTOM3.xyz;
		v = c + turned(turn(normalize(CUSTOM2.xyz).yzx * (TIME * (0.2 + 0.5 * fract(c.x * 7.7)) + c.y * 3.0) * min(loose, 1.0)), v - c)
			+ CUSTOM2.xyz * (loose + 0.09 * sin(TIME * 0.6 + s * 3.0 + c.x) * loose);
	}
	// each a little askew, and never still: it hangs there, out and back, up and
	// down, the whole front of it like something breathing (less by the ground,
	// where you are). And it shakes when he has hold of it
	float free = mix(0.3, 1.0, smoothstep(3.0, 11.0, at.y));
	float breath = 0.5 + 0.5 * sin(TIME * 0.85 - at.y * 0.17 + at.x * 0.12 + s * 0.35);
	vec4 lean = turn((askew.xyz + vec3(sin(TIME * 0.61 + s * 5.0), sin(TIME * 0.47 + s * 8.0), sin(TIME * 0.55 + s * 3.0)) * 0.045 * free) * k);
	float size = 1.0 - askew.w * min(k, 1.6);
	vec3 move = off.xyz * k + (normalize(off.xyz + vec3(0.0, 0.0, 1e-4)) * breath * 0.42
			+ vec3(sin(TIME * 0.73 + s * 3.0), 1.7 * sin(TIME * 0.62 - at.x * 0.10 + s * 0.8), sin(TIME * 0.66 + s * 11.0)) * 0.13) * free * k
		+ vec3(sin(TIME * 53.0 + s * 9.0), sin(TIME * 61.0 + s * 4.0), sin(TIME * 47.0 + s * 6.0)) * 0.05 * hot * k;
	VERTEX = at.xyz + turned(q, turned(lean, v * size) + move) * at.w;
	NORMAL = turned(q, turned(lean, NORMAL));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(0.0, 1e-6, 0.0));
	// the eye, where the room this is the front of has it
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	cam = turned(vec4(-q.xyz, q.w), cam - at.xyz) / max(at.w, 0.01) - move;
	eye = turned(vec4(-lean.xyz, lean.w), cam) / size - rest + lp;
	cu = vec4(CUSTOM0.w, CUSTOM1.y * how.z, how.y, 0.0);
	kind = floor(COLOR.r * 32.0 + 0.5);
	lay = COLOR.gb;
	e0 = vec3(cos(CUSTOM2.x), sin(CUSTOM2.x), CUSTOM2.y);
	e1 = vec3(cos(CUSTOM2.z), sin(CUSTOM2.z), CUSTOM2.w);
	e2 = vec3(cos(CUSTOM3.x), sin(CUSTOM3.x), CUSTOM3.y);
	e3 = vec3(cos(CUSTOM3.z), sin(CUSTOM3.z), CUSTOM3.w);
}

// How far in from the nearest of the shard's sides.
float side_in(vec2 p, vec3 a, vec3 b, vec3 c, vec3 d) {
	return min(min(a.z - dot(a.xy, p), b.z - dot(b.xy, p)), min(c.z - dot(c.xy, p), d.z - dot(d.xy, p)));
}
#else
varying flat float tall;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	if (gather > 0.0 && abs(determinant(mat3(MODEL_MATRIX))) > 1e-8) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float r = fract(INSTANCE_CUSTOM.x * 17.31);
		float g = clamp(gather * 1.7 - r * 0.7, 0.0, 1.0);
		g *= g;
		vec3 w = mix((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, o, g);
		w += vec3(normalize(o.xz + vec2(1e-3)) * (5.0 + 9.0 * r), 0.0).xzy * g + vec3(0.0, (5.0 + 19.0 * fract(r * 7.7)) * g, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(0.0, 1e-6, 0.0));
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	cu = INSTANCE_CUSTOM + tag;
	kind = floor(COLOR.r * 32.0 + 0.5);
	tall = length(MODEL_MATRIX[1].xyz);
	lay = COLOR.gb;
}
#endif

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// The wards are painted by floor: rose, mint or a pale blue.
vec3 ward_tint(float s) {
	float k = fract(s * 7.13);
	return k < 0.4 ? vec3(0.72, 0.47, 0.47) : (k < 0.72 ? vec3(0.44, 0.6, 0.54) : vec3(0.45, 0.55, 0.66));
}

vec3 paint(float y, float s, float par) {
	vec3 upper = vec3(0.8, 0.79, 0.75);
	vec3 lower = par > 0.25 ? vec3(0.78, 0.55, 0.55) : ward_tint(s);
	float band = smoothstep(1.5, 1.515, y) * (1.0 - smoothstep(1.585, 1.6, y));
	return mix(mix(lower, upper, smoothstep(1.5, 1.51, y)), vec3(0.34, 0.3, 0.3), band * 0.6);
}

// What is behind a pane: the room, drawn from where the eye is, its bed or its
// chairs, a blind let down over some of them, the lamp on its ceiling.
vec3 inside(vec3 ro, vec3 rd, float s, float lit, float par) {
	vec3 lo = vec3(-1.9, 0.3, -3.88);
	vec3 hi = vec3(1.9, 3.92, 0.0);
	rd += vec3(1e-4) * sign(rd + vec3(1e-5));
	vec3 t = (mix(lo, hi, step(vec3(0.0), rd)) - ro) / rd;
	float d = min(t.x, min(t.y, t.z));
	vec3 h = ro + rd * d;
	vec3 c;
	float lamp = 0.0;
	if (d >= t.y) {
		if (rd.y < 0.0) {
			c = vec3(0.42, 0.46, 0.48);
		} else {
			c = vec3(0.74);
			lamp = step(abs(h.x), 0.34) * step(abs(h.z + 2.0), 0.68);
		}
	} else {
		c = paint(h.y, s, 0.0);
		if (d >= t.z) {
			c *= 0.86;
			vec2 door = abs(vec2(h.x - 0.75, h.y - 1.42));
			if (door.x < 0.62 && door.y < 1.12) { c = vec3(0.4, 0.3, 0.22); }
		}
	}
	// a bed standing in it (a box, met by the same ray)
	if (par < 0.4 && fract(s * 13.7) < 0.75) {
		vec3 a = (vec3(-1.2, 0.35, -3.3) - ro) / rd;
		vec3 b = (vec3(-0.3, 1.02, -1.3) - ro) / rd;
		vec3 n0 = min(a, b);
		vec3 f0 = max(a, b);
		float near = max(n0.x, max(n0.y, n0.z));
		float far = min(f0.x, min(f0.y, f0.z));
		if (near > 0.0 && near < far && near < d) {
			h = ro + rd * near;
			c = h.y > 0.72 ? vec3(0.78, 0.8, 0.82) : vec3(0.3, 0.32, 0.34);
			lamp = 0.0;
		}
	}
	vec3 warm = fract(s * 3.1) < 0.3 ? vec3(1.0, 0.8, 0.58) : vec3(0.86, 0.95, 1.0);
	float dist = length(h - vec3(0.0, 3.9, -2.0));
	vec3 light = warm * lit * (0.25 + 1.5 / (1.0 + dist * dist * 0.45));
	vec3 o = c * (light + 0.022 * sky_tint) + warm * lamp * lit * 3.0;
	// the blind
	float down = fract(s * 5.77);
	if (down < 0.42) {
		float k = (-0.18 - ro.z) / rd.z;
		vec3 p = ro + rd * max(k, 0.0);
		float foot = mix(1.0, 3.0, down / 0.42);
		if (p.y > foot) {
			float slat = 0.72 + 0.28 * smoothstep(0.2, 0.5, abs(fract(p.y * 11.0) - 0.5));
			o = vec3(0.62, 0.61, 0.58) * slat * (0.05 * sky_tint + warm * lit * 0.32);
		}
	}
	return o;
}

// How far in from the nearest side of a room that nothing stands against any more.
float edge_in(vec3 p, int gone) {
	float er = 9.0;
	if ((gone & 1) != 0) { er = min(er, p.x + 2.0); }
	if ((gone & 2) != 0) { er = min(er, 2.0 - p.x); }
	if ((gone & 4) != 0) { er = min(er, 4.0 - p.y); }
	if ((gone & 8) != 0) { er = min(er, 0.1 - p.z); }
	if ((gone & 16) != 0) { er = min(er, p.y); }
	return er;
}

void fragment() {
	int k = int(kind);
	vec3 an = abs(ln);
	bool flat_on = an.y > max(an.x, an.z);
	vec2 uv = flat_on ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	float s = cu.x;
	vec3 g0 = texture(grain, uv * 0.09 + s * 3.7).rgb;
	vec3 g1 = texture(grain, uv * 0.47 + s * 1.3).rgb;
	vec3 g2 = texture(grain, uv * 1.9 + s).rgb;

	// ---- torn: what stood beside it has gone, and it with it for some way in.
	// It breaks as slabs break: in pieces with straight sides, whole pieces of
	// it there or not there
	int gone = int(cu.a + 0.05);
	float raw = 0.0;
#ifdef SHARDS
	// a shard did not break clean: all along its sides bits of the front have
	// come away, more of it the further it has opened
	float er = 9.0;
	float split = 0.0;
	if (what < 0.5) {
		er = side_in(fp, e0, e1, e2, e3);
		float open = max(min(loose, 1.0), 1.0 - lamp_on);
		if (er < 0.8 && open > 0.0) {
			float bite = 0.36;
			if (k == 2 || k == 12) { bite = 0.7; }
			else if (k == 1 || k == 7 || k == 10 || k == 17) { bite = 0.14; }
			vec2 q = fp * 2.2 + num * 31.0;
			vec2 ip = floor(q);
			float best = 9.0;
			float next = 9.0;
			vec2 seed = q;
			float id = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = ip + vec2(float(x), float(y));
					vec2 at = o + vec2(hash(o), hash(o + 7.7));
					float dd = length(at - q);
					if (dd < best) { next = best; best = dd; seed = at; id = hash(o + 3.1); }
					else if (dd < next) { next = dd; }
				}
			}
			float there = side_in((seed - num * 31.0) / 2.2, e0, e1, e2, e3) - bite * id * id * open + 0.7 * (1.0 - open);
			if (there < 0.0 && er < bite) { discard; }
			raw = (1.0 - smoothstep(0.0, 0.3, there)) * (0.3 + 0.7 * smoothstep(0.12, 0.02, next - best)) * open;
			split = smoothstep(0.05, 0.0, next - best) * smoothstep(0.75, 0.1, er) * open;
		}
	}
#else
	if (gone > 0) {
		float bite = 1.25;
		if (k == 2 || k == 10 || k == 12) { bite = 2.4; }
		else if (k == 3 || k == 5 || k == 6 || k == 11) { bite = 1.05; }
		else if (k == 7 || k == 8 || k == 9 || k == 14 || k == 15) { bite = 0.5; }
		else if (k == 1) { bite = 2.0; }
		if ((gone & 32) != 0) { bite *= 0.42; }         // (a room that has come away whole: most of it is still there)
		if (edge_in(lp, gone) < bite + 0.75) {
			vec2 q = uv * 1.45 + s * 31.0;
			vec2 ip = floor(q);
			float best = 9.0;
			float next = 9.0;
			vec2 seed = q;
			float id = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = ip + vec2(float(x), float(y));
					vec2 at = o + vec2(hash(o), hash(o + 7.7));
					float dd = length(at - q);
					if (dd < best) { next = best; best = dd; seed = at; id = hash(o + 3.1); }
					else if (dd < next) { next = dd; }
				}
			}
			vec2 w = (seed - s * 31.0) / 1.45;
			vec3 at3 = flat_on ? vec3(w.x, lp.y, w.y) : (an.x > an.z ? vec3(lp.x, w.y, w.x) : vec3(w, lp.z));
			float there = edge_in(at3, gone) - bite * (0.12 + 0.95 * id);
			if (there < 0.0) { discard; }
			// a crack round every piece that is only just holding, the rest of it raw where it broke
			raw = (1.0 - smoothstep(0.0, 0.45, there)) * (0.35 + 0.65 * smoothstep(0.12, 0.02, next - best));
		}
	}
#endif

	vec3 col = vec3(0.6);
	float rough = 0.6;
	float metal = 0.0;
	float spec = 0.5;
	float h = 0.0;
	vec3 glow = vec3(0.0);
	float shade = lay.x;
	float lamps = cu.y * step(fract(s * 9.31), power * 1.001);

	if (k == 17) {
		// a line of light, a plain cross: rose and white, out when the power is
		col = vec3(0.7, 0.64, 0.64);
		glow = vec3(1.0, 0.8, 0.8) * 2.4 * power;
	} else if (k == 0) {
		// the white cladding: big flat panels, the rain's marks run down from every joint
		vec2 q = lay.y > 0.75 ? uv * vec2(2.0, 5.0) : (lay.y > 0.25 ? vec2(uv.x * 2.4, uv.y * 0.25) : vec2(uv.x * 0.5 + 0.5, uv.y));
		vec2 e = abs(fract(q) - 0.5) * 2.0;
		float seam = max(smoothstep(0.985, 0.995, e.x), lay.y > 0.25 ? smoothstep(0.985, 0.995, e.y) : 0.0);
		vec2 side = normalize(vec2(-wn.z, wn.x) + vec2(1e-5));
		float run = dot(wp.xz, side);
		float streak = texture(grain, vec2(run * 0.31, wp.y * 0.013)).r * 0.6 + texture(grain, vec2(run * 1.3, wp.y * 0.03)).r * 0.4;
		streak = smoothstep(0.5, 0.78, streak);
		col = vec3(0.79, 0.785, 0.77) * (0.93 + 0.12 * g0.r);
		col = mix(col, vec3(0.43, 0.42, 0.4), streak * 0.5);
		col *= 1.0 - 0.6 * seam;
		h = -0.004 * seam;
		rough = 0.36 + 0.2 * streak;
	} else if (k == 1) {
		col = vec3(0.63, 0.56, 0.49) * (0.85 + 0.25 * g1.r);
		metal = 0.65;
		rough = 0.34 + 0.2 * g0.r;
	} else if (k == 2 || k == 12) {
		// glass: broken out of it in shards as the building goes
		if (cu.z > 0.0) {
			vec2 c = uv * vec2(1.6, 1.3) + s * 17.0;
			vec2 ip = floor(c);
			float best = 9.0;
			float id = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = ip + vec2(float(x), float(y));
					vec2 at = o + vec2(hash(o), hash(o + 7.7)) - c;
					float dd = dot(at, at);
					if (dd < best) { best = dd; id = hash(o + 3.1); }
				}
			}
			if (id < cu.z) { discard; }
		}
		vec3 rd = normalize(lp - eye);
		float fres = pow(1.0 - clamp(abs(dot(rd, ln)), 0.0, 1.0), 4.0);
		col = vec3(0.3, 0.34, 0.36);
		metal = 0.42;
		rough = 0.045 + 0.05 * g0.r;
		spec = 0.7;
		if (k == 2) {
			glow = inside(lp, rd, s, lamps, lay.y) * (1.0 - fres) * 0.8;
		} else {
			col = vec3(0.4, 0.46, 0.46);
			metal = 0.3;
		}
		// rain standing and running on it
		float bead = smoothstep(0.62, 0.8, texture(grain, vec2(uv.x * 3.1, uv.y * 0.35 + s)).g);
		h = 0.0016 * bead * wet;
	} else if (k == 4) {
		col = paint(lp.y, s, lay.y) * (0.82 + 0.3 * g0.r);
		float stain = smoothstep(0.52, 0.76, texture(grain, vec2(uv.x * 0.4 + s, uv.y * 0.05)).r);
		col = mix(col, vec3(0.3, 0.26, 0.22), stain * 0.45);
		rough = 0.7;
	} else if (k == 5) {
		col = mix(vec3(0.44, 0.48, 0.5), vec3(0.6, 0.62, 0.62), step(0.5, g2.g) * 0.35) * (0.8 + 0.35 * g0.r);
		rough = 0.4;
	} else if (k == 6) {
		vec2 e = abs(fract(uv / 0.6) - 0.5) * 2.0;
		float bar = smoothstep(0.93, 0.96, max(e.x, e.y));
		float lost = step(0.86, hash(floor(uv / 0.6) + floor(s * 50.0)));
		col = mix(vec3(0.68, 0.68, 0.66) * (0.8 + 0.3 * g2.g), vec3(0.8), bar);
		col = mix(col, vec3(0.06), lost * (1.0 - bar));
		h = -0.01 * lost * (1.0 - bar);
		rough = 0.9;
	} else if (k == 7) {
		col = vec3(0.7, 0.72, 0.74);
		metal = 0.55;
		rough = 0.28;
	} else if (k == 8) {
		col = lay.y > 0.7 ? mix(vec3(0.5, 0.62, 0.72), vec3(0.76, 0.5, 0.52), step(0.5, fract(s * 4.4))) : vec3(0.82, 0.82, 0.8);
		col *= 0.8 + 0.35 * g1.r;
		h = 0.02 * g1.r;
		rough = 0.95;
	} else if (k == 9) {
		col = mix(vec3(0.6, 0.38, 0.41), vec3(0.34, 0.47, 0.55), step(0.5, fract(s * 2.9))) * (0.8 + 0.3 * g1.r);
		rough = 0.92;
	} else if (k == 10) {
		col = vec3(0.075, 0.075, 0.082);
		metal = 0.6;
		rough = 0.4;
	} else if (k == 11) {
		float pool = smoothstep(0.52, 0.6, g0.r);
		col = mix(vec3(0.16, 0.16, 0.17) * (0.7 + 0.6 * g2.g), vec3(0.05, 0.055, 0.06), pool);
		rough = mix(0.9, 0.06, pool);
	} else if (k == 13) {
		col = vec3(0.17, 0.085, 0.05) * (0.6 + 0.8 * g2.r);
		metal = 0.4;
		rough = 0.75;
	} else if (k == 14) {
		vec3 warm = fract(s * 3.1) < 0.3 ? vec3(1.0, 0.8, 0.58) : vec3(0.86, 0.95, 1.0);
		col = vec3(0.7);
		glow = warm * lamps * 2.6;
	} else if (k == 15) {
		vec3 ply = vec3(0.5, 0.37, 0.26) * (0.75 + 0.5 * texture(grain, vec2(uv.x * 2.2, uv.y * 0.16) + s).r);
		col = ply;
		rough = 0.45;
	} else if (k == 18) {
		col = vec3(0.1, 0.1, 0.11) * (0.7 + 0.8 * g2.g);
		rough = 0.24 + 0.2 * g0.r;
#ifndef SHARDS
	} else if (k == 19) {
		// the hospital going on, out past these walls: seen, never reached
		vec2 side = normalize(vec2(-wn.z, wn.x) + vec2(1e-5));
		vec2 q = vec2(dot(wp.xz, side), wp.y) / vec2(3.4, 4.0);
		vec2 f = fract(q);
		float band = step(0.3, f.y) * step(f.y, 0.8) * step(0.06, f.x);
		float on = step(0.9, hash(floor(q) + floor(s * 90.0))) * power;
		col = mix(vec3(0.5, 0.5, 0.5), vec3(0.09, 0.1, 0.12), band * (1.0 - float(flat_on)));
		if (beyond > 0.0) {
			// broken off, a room at a time, and shot through with holes
			float bay = floor(q.x);
			float line = texture(grain, vec2(bay * 0.043 + s * 9.0, s * 3.1)).r * 0.8 + hash(vec2(bay, s * 77.0)) * 0.28;
			float left = tall * mix(1.0, 0.2 + 0.72 * line, beyond);
			float lost = floor(q.y) * 4.0 + 2.0 + 1.6 * (g1.r - 0.5) - left;
			if (flat_on || lost > 0.0) { discard; }
			float hole = step(0.8, texture(grain, (floor(q / vec2(2.0, 1.0)) + floor(s * 50.0)) * vec2(0.137, 0.091)).g + 0.22 * hash(floor(q) + s)) * beyond;
			col = mix(col, vec3(0.035, 0.035, 0.04) + vec3(0.12) * step(0.78, f.y), hole);
			// (raw where it broke, and all of it filthy with rain and dust)
			col = mix(col, vec3(0.27, 0.26, 0.25) * (0.5 + 0.9 * g2.r), smoothstep(-5.0, -0.5, lost) * 0.8 * beyond);
			col *= mix(1.0, 0.34 + 0.5 * g0.r, beyond);
		}
		glow = vec3(0.8, 0.84, 0.9) * band * on * 0.55 * (1.0 - float(flat_on));
		rough = 0.5;
#endif
	} else {
		// broken concrete: the slabs' insides, the heaps (3, 16, and whatever has no colour of its own)
#ifdef SHARDS
		vec3 p = lp * 0.42;
		vec3 w = pow(abs(ln), vec3(4.0));
#else
		vec3 p = wp * 0.35;
		vec3 w = pow(abs(wn), vec3(4.0));
#endif
		w /= w.x + w.y + w.z;
		vec2 o = vec2(s * 5.0);
		if (k == 3) { p = lp * 0.42; }
		vec3 r1 = texture(grain, p.zy + o).rgb * w.x + texture(grain, p.xz + o).rgb * w.y + texture(grain, p.xy + o).rgb * w.z;
		vec3 r2 = texture(grain, p.zy * 4.3).rgb * w.x + texture(grain, p.xz * 4.3).rgb * w.y + texture(grain, p.xy * 4.3).rgb * w.z;
		col = vec3(0.47, 0.455, 0.435) * (0.5 + 0.75 * r1.r) * (0.75 + 0.5 * r2.g);
		if (k >= 20) {
			// a heap is every colour the place was: its white, its rose tile, its paint
			float bit = hash(floor(wp.xz * 2.3) + floor(wp.y * 2.0) * 7.0);
			vec3 was = bit < 0.16 ? vec3(0.72, 0.7, 0.67) : (bit < 0.24 ? vec3(0.62, 0.36, 0.38) : (bit < 0.3 ? vec3(0.36, 0.47, 0.45) : col));
			col = mix(col, was * (0.5 + 0.7 * r2.r), smoothstep(0.45, 0.62, r1.g) * 0.8);
		}
#ifdef SHARDS
		if (what > 0.5 && what < 1.5) {
			// a building broken through: a floor every four metres, and between
			// them, where it held, whatever the walls were painted
			float y = mod(lp.y + 0.5 * (r1.g - 0.5), 4.0);
			float slab = smoothstep(0.5, 0.42, y);
			float skin = smoothstep(0.5, 0.56, r1.b + 0.3 * (r2.g - 0.5)) * (1.0 - slab);
			col = mix(col, paint(y, fract(floor(lp.y / 4.0) * 0.37 + 0.11), 0.0) * (0.35 + 0.6 * r2.r), skin * 0.7);
			col *= 1.0 + 0.35 * slab;
		}
#endif
#ifdef SHARDS
		h = 0.03 * r1.r + 0.012 * r2.r;
#else
		h = 0.05 * r1.r + 0.02 * r2.r;
#endif
		rough = 0.93;
	}

	// the raw edge of a break: dust and concrete over whatever it was
	if (k != 2 && k != 12) {
		col = mix(col, vec3(0.4, 0.385, 0.365) * (0.6 + 0.7 * g1.r), raw * 0.85);
		metal *= 1.0 - raw;
		rough = mix(rough, 0.92, raw);
	}
	// the rain on it: darker, and shining where it lies
	float up = clamp(wn.y, 0.0, 1.0);
	float film = wet * (0.35 + 0.65 * up);
	if (k != 2 && k != 14 && k != 17) {
		col *= 1.0 - 0.34 * film;
		rough = mix(rough, 0.16, film * (0.45 + 0.4 * g0.g));
	}
#ifdef SHARDS
	if (k != 17) {
		// the sides it had against its neighbours, lit from in among them, and a
		// line of it round the edge of the front
		float on;
		float burn;
		if (what > 0.5) {
			on = (0.05 + 0.4 * smoothstep(0.16, 0.0, dep) + 1.7 * smoothstep(0.1, 1.9, dep)) * (0.45 + 1.1 * g0.r);
			on *= smoothstep(0.4, 0.95, lay.x);              // (the back of it, seen where what was beside it has gone)
			burn = smoothstep(0.4, 0.0, dep) * (0.55 + 0.6 * g0.g);
			if (what == 3.0) { on = 0.12 + 0.4 * g1.r; }
			if (what == 2.0) { on = 0.0; burn = 0.025; col *= 0.55; }
		} else {
			on = pow(1.0 - smoothstep(0.0, 0.22, er), 2.0) * 0.45 + split * 0.6;
			burn = max(smoothstep(0.3, 0.0, er), split);
		}
		// (it comes and goes through the whole of it, slowly, from the foot up)
		float tide = 0.8 + 0.2 * sin(wp.y * 0.21 + (wp.x + wp.z) * 0.07 - TIME * 1.15);
		vec3 lit = mix(joint_col, wrath * (1.1 + 0.5 * sin(TIME * 31.0 + num * 40.0)), hot);
		glow += lit * on * tide * min(loose, 1.5) * lamp_on;
		// out of the wall it has only what heat he left in it, along its breaks
		burn *= hot * (1.0 - lamp_on) * (0.8 + 0.2 * sin(TIME * 19.0 + num * 40.0));
		glow += mix(wrath * 1.4, vec3(1.0, 0.45, 0.16) * 3.6, burn * burn) * burn;
	}
#endif
	ALBEDO = col * shade;
	EMISSION = glow;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = shade;
	vec3 a = cross(dFdy(VERTEX), NORMAL);
	vec3 b = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	NORMAL = normalize(NORMAL - sign(det) * (a * dFdx(h) + b * dFdy(h)) / max(1e-7, abs(det)));
}
