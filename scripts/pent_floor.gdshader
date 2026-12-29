shader_type spatial;
render_mode specular_schlick_ggx;
// The Penthouse's floors, each laid out on the plan itself (metres east and
// south), so a pattern runs true through a doorway. UV2.x which floor:
//   0 black marble in great slabs, brass between them (the foyer)
//   1 the same with rings let into it, as rain makes on water (the round hall)
//   2 oak, herringbone      3 oak stained near black, chevrons      4 black and white tiles
//   5 a carpet, wall to wall   6 the pool's: pale stone, tiled at its edge   7 limestone (the gallery)
//   8 terrazzo in brass-edged fans (the corridors)   9 a dance floor, laid in squares
//   10 a rug: UV is where on it, in metres from its middle; UV2.y which one; COLOR its ground
//   11 the pool's own floor and sides, mosaic
// COLOR its colour, and in alpha how open to the light. `wet_map` is what water
// the storm has let in, seen from over the place.
#include "pent.gdshaderinc"
varying flat vec2 own;
varying vec3 paint;
uniform sampler2D wet_map : repeat_disable, filter_linear, hint_default_black;
uniform float gone = 0.0;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

float strip(float d, float w) {
	float px = max(fwidth(d), 1e-5);
	return clamp((w * 0.5 - abs(d)) / px + 0.5, 0.0, 1.0) * clamp(w / px, 0.0, 1.0);
}

const vec3 BRASS = vec3(0.62, 0.40, 0.14);

void brass(inout Stuff s, float m, float smear) {
	s.col = mix(s.col, BRASS * (0.75 + 0.4 * smear), m);
	s.metal = mix(s.metal, 1.0, m);
	s.rough = mix(s.rough, 0.26 + 0.15 * smear, m);
}

// A board laid in a pattern: q along it (x) and across it (y), its own number.
vec3 board(vec2 q, float id, vec3 c, float wide, float far, out float gloss, out float gap) {
	vec3 h = h13(id * 1.37 + 3.0);
	vec2 e = vec2(q.x, min(q.y, wide - q.y));
	float streak = texture(grain, vec2(q.x * 0.16 + h.x * 7.0, q.y * 2.3 + h.y * 5.0)).r;
	float fine = texture(grain, vec2(q.x * 0.7 + h.z * 3.0, q.y * 9.0)).g;
	float flame = texture(relief, vec2(q.x * 0.30 + h.y * 9.0, q.y * 0.8 + h.x * 9.0)).a;
	vec3 col = c * mix(0.62, 1.28, streak) * mix(0.78, 1.20, h.x) * (0.86 + 0.28 * mix(fine, 0.5, smoothstep(4.0, 11.0, far)));
	col *= 0.86 + 0.28 * flame;
	gap = strip(e.y, 0.0036) * 0.9;
	gloss = 0.20 + 0.10 * (1.0 - streak) + 0.06 * h.z;
	return col;
}

void fragment() {
	int k = int(own.x + 0.5);
	vec2 p = v_world.xz;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(7.0, 20.0, far);
	vec3 n = normalize(NORMAL);
	vec3 g = texture(grain, p * 0.6).rgb;
	vec4 m = texture(relief, p * 0.21);
	float smear = texture(relief, p * 0.31 + 0.5).a;
	vec2 uv = p;
	Stuff s;
	s.metal = 0.0;
	s.spec = 0.5;
	s.lean = vec2(0.0);
	s.wrap = 0.0;
	s.sheen = 0.0;
	s.glow = vec3(0.0);
	s.rough = 0.3;
	s.col = paint;
	if (k == 0) {
		vec2 sz = vec2(2.42, 2.42);
		vec2 q = (p + vec2(1.21, -30.0)) / sz;
		vec2 id = floor(q);
		vec2 l = (fract(q) - 0.5) * sz;
		vec2 f = mod(id, 2.0) * 2.0 - 1.0;
		s = marble(l * f + floor(id * 0.5) * 7.1, paint, vec3(0.42, 0.36, 0.28), vec3(0.10, 0.09, 0.08), 0.2, 0.9);
		vec2 e = sz * 0.5 - abs(l);
		brass(s, strip(min(e.x, e.y), 0.022), smear);
		float corner = abs(e.x) + abs(e.y);
		float dia = 1.0 - smoothstep(0.24, 0.24 + fwidth(corner), corner);
		s.col = mix(s.col, vec3(0.42, 0.39, 0.34) * (0.8 + 0.4 * g.r), dia);
		brass(s, strip(corner - 0.25, 0.018), smear);
		s.rough += 0.05 * smear;
	} else if (k == 1) {
		s = marble(p, paint, vec3(0.34, 0.30, 0.24), vec3(0.08, 0.075, 0.07), 0.7, 0.6);
		// a drop has fallen in the middle, and seven more about it, long ago
		float ring = 0.0;
		float pale = 0.0;
		float r = length(p);
		float x = r - 2.5;
		float w = sqrt(max(x, 0.0) * 5.2);
		float d = (fract(w) - 0.5) * 2.0 * w / 5.2;
		ring = max(ring, strip(d, 0.045) * step(0.0, x) * step(r, 8.45));
		float band = fract(w * 0.5);
		pale = max(pale, smoothstep(0.5, 0.52, band) * step(r, 8.3) * step(0.0, x));
		for (int i = 0; i < 7; i++) {
			float a = float(i) * 0.8976 + 0.31 + 0.23 * sin(float(i) * 2.3);
			float rr = 4.6 + 1.6 * sin(float(i) * 4.1);
			vec2 o = p - vec2(cos(a), sin(a)) * rr;
			float l = length(o);
			float big = 0.75 + 0.55 * fract(float(i) * 0.618);
			float ww = l * 4.4;
			ring = max(ring, strip((fract(ww) - 0.5) / 4.4, 0.022) * step(l, big));
		}
		s.col = mix(s.col, vec3(0.105, 0.100, 0.092) * (0.7 + 0.6 * g.r), pale * 0.85);
		brass(s, clamp(ring, 0.0, 1.0), smear);
		s.rough += 0.04 * smear;
	} else if (k == 2 || k == 3) {
		float gloss;
		float gap;
		if (k == 2) {
			// herringbone: boards 0.72 by 0.12, laid across one another
			float w = 0.12;
			float n6 = 6.0;
			vec2 q = vec2(p.x + p.y, p.y - p.x) * 0.70711 / w;
			vec2 c = floor(q);
			float t = mod(c.x - c.y, n6 * 2.0);
			bool lie = t < n6;
			vec2 b;
			float id;
			if (lie) {
				float x0 = c.x - t;
				b = vec2((q.x - x0) * w, fract(q.y) * w);
				id = c.y * 57.0 + x0 * 3.0;
			} else {
				float t2 = mod(c.y - c.x - 1.0, n6 * 2.0);
				float y0 = c.y - t2;
				b = vec2((q.y - y0) * w, fract(q.x) * w);
				id = c.x * 91.0 + y0 * 7.0 + 0.5;
			}
			s.col = board(b, id, paint, w, far, gloss, gap);
			gap = max(gap, strip(min(b.x, n6 * w - b.x), 0.0036) * 0.9);
			float turned = lie ? 1.0 : 0.80;            // (light runs along a board, not across it)
			s.col *= turned;
		} else {
			// chevrons: each row of boards cut on the slant to meet the next
			float wide = 1.05;
			float i = floor(p.x / wide);
			float x = p.x - i * wide;
			if (mod(i, 2.0) > 0.5) { x = wide - x; }
			float y = p.y + x * 0.95;
			float b = 0.13;
			float j = floor(y / b);
			s.col = board(vec2(x * 1.38, (y - j * b) * 0.725), j * 13.0 + i * 71.0, paint, b * 0.725, far, gloss, gap);
			gap = max(gap, strip(min(x, wide - x), 0.004) * 0.9);
			s.col *= mod(i, 2.0) > 0.5 ? 0.82 : 1.0;
			gloss *= 0.62;
		}
		s.col *= 1.0 - 0.75 * gap * near;
		s.rough = gloss + 0.05 * smear;
		s.lean = (texture(relief, p * 0.10).rg - 0.5) * 0.018;
	} else if (k == 4) {
		float sz = 0.62;
		vec2 q = vec2(p.x + p.y, p.y - p.x) * 0.70711 / sz;
		vec2 id = floor(q);
		float ch = mod(id.x + id.y, 2.0);
		vec3 h = h23(id + 11.0);
		if (ch > 0.5) {
			s = marble(p + h.xy * 7.0, vec3(0.012, 0.012, 0.013), vec3(0.22, 0.21, 0.20), vec3(0.06), h.z, 0.6);
		} else {
			s = marble(p + h.xy * 7.0, vec3(0.56, 0.55, 0.52), vec3(0.24, 0.24, 0.25), vec3(0.42), h.z, 0.5);
		}
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float joint = strip(min(e.x, e.y), 0.005);
		s.col *= 1.0 - 0.7 * joint * near;
		s.col *= 1.0 - 0.18 * smoothstep(0.45, 0.75, m.a);
		s.rough = 0.13 + 0.16 * smear + 0.5 * joint;
		s.lean = (h.xy - 0.5) * 0.008;
	} else if (k == 5 || k == 10) {
		vec2 u = k == 10 ? UV : p;
		uv = u;
		float pile = texture(grain, u * 3.3).g;
		float nap = texture(relief, u * 0.16 + own.y).a;
		s.col = paint;
		if (k == 10) {
			int which = int(own.y * 8.0 + 0.5);
			vec3 line_ = vec3(0.33, 0.25, 0.145);
			float mk = 0.0;
			float dark = 0.0;
			if (which == 0) {
				// round: rings going out, and lobes between them
				float r = length(u);
				float a = atan(u.y, u.x);
				mk = max(strip(r - 5.05, 0.05), strip(r - 4.82, 0.12));
				float lobe = 3.55 + 0.62 * abs(sin(a * 6.0));
				mk = max(mk, strip(r - lobe, 0.07));
				mk = max(mk, strip(r - lobe * 0.90, 0.028));
				mk = max(mk, strip(r - 1.42, 0.06));
				float ray = abs(fract(a * 12.0 / TAU) - 0.5) * r * TAU / 12.0;
				mk = max(mk, strip(ray, 0.04) * step(1.42, r) * step(r, lobe * 0.90));
				dark = smoothstep(0.0, 0.03, r - lobe) * 0.55 + (1.0 - smoothstep(1.38, 1.42, r)) * 0.5;
			} else if (which == 1) {
				// a runner: chevrons down it between two lines (UV.y along it, UV.x across, 1.2 either way)
				float x = abs(u.x);
				mk = max(strip(x - 1.04, 0.05), strip(x - 0.92, 0.02));
				float v = fract((u.y + x * 0.85) / 1.3) * 1.3;
				mk = max(mk, max(strip(v - 0.65, 0.05), strip(v - 0.80, 0.02)) * step(x, 0.92));
				dark = step(1.06, x) * 0.5;
			} else if (which == 2) {
				// a great plain one with stepped corners
				vec2 e = vec2(4.7, 3.3) - abs(u);
				float st = min(min(max(e.x, e.y - 1.2), max(e.y, e.x - 1.2)), max(e.x - 0.6, e.y - 0.6));
				mk = max(strip(st - 0.42, 0.06), strip(st - 0.62, 0.025));
				dark = (1.0 - smoothstep(0.38, 0.40, st)) * 0.45;
				float dots = length(abs(fract(vec2(u.x + u.y, u.y - u.x) * 0.62) - 0.5));
				mk = max(mk, (1.0 - smoothstep(0.045, 0.06, dots)) * step(0.7, st) * 0.7);
			} else {
				// overlapping fans
				vec2 q = u / vec2(1.3, 0.65);
				float best = 9.0;
				for (int i = 0; i < 2; i++) {
					vec2 f = q + vec2(0.5 * float(i), float(i));
					vec2 l = vec2(fract(f.x) - 0.5, fract(f.y * 0.5) - 1.0);
					float r = length(l * vec2(1.3, 1.3));
					best = min(best, r < 0.65 ? r : 9.0);
				}
				mk = best > 8.0 ? 0.0 : max(strip(best - 0.60, 0.03), max(strip(best - 0.46, 0.018), strip(best - 0.30, 0.018)));
				dark = best > 8.0 ? 0.4 : 0.0;
			}
			s.col = mix(s.col, s.col * 0.42, dark);
			s.col = mix(s.col, line_, mk * 0.85);
		} else {
			float x = strip((fract((p.x + p.y) * 0.9) - 0.5) / 0.9, 0.03) + strip((fract((p.x - p.y) * 0.9) - 0.5) / 0.9, 0.03);
			s.col *= 1.0 - 0.18 * clamp(x, 0.0, 1.0);
		}
		s.col *= mix(1.0, 0.62 + 0.75 * pile, near) * (0.80 + 0.38 * nap);
		s.rough = 0.96;
		s.spec = 0.10;
		s.wrap = 0.30;
		s.sheen = 0.45;
		s.lean = (texture(relief, u * 0.55).rg - 0.5) * 0.35 + (texture(relief, u * 2.7).rg - 0.5) * 0.35 * near;
	} else if (k == 6) {
		vec2 sz = vec2(0.96, 0.96);
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec3 h = h23(id + 5.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float band = texture(grain, vec2(p.x * 0.07 + h.x, p.y * 0.55 + h.y * 3.0)).r;
		s.col = paint * mix(0.74, 1.16, band) * mix(0.90, 1.08, h.z) * (0.92 + 0.14 * g.g);
		float joint = strip(min(e.x, e.y), 0.006);
		s.col *= 1.0 - 0.5 * joint * near;
		// kept wet by the water beside it
		float splash = smoothstep(0.50, 0.78, m.a * 0.55 + g.r * 0.2 + 0.42 * smoothstep(3.4, 0.2, max(abs(p.x - 39.0) - 7.0, abs(p.y + 15.5) - 4.0)));
		s.col *= 1.0 - 0.40 * splash;
		s.rough = mix(0.30 + 0.15 * smear, 0.05, splash) + 0.4 * joint;
		s.lean = (h.xy - 0.5) * 0.010;
	} else if (k == 11) {
		float sz = 0.045;
		uv = UV;
		vec2 q = UV / sz;
		vec3 h = h23(floor(q) + 2.0);
		float px = fwidth(UV.x) + fwidth(UV.y);
		float hold = 1.0 - smoothstep(0.012, 0.030, px);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float joint = (1.0 - smoothstep(0.0016, 0.0040, min(e.x, e.y))) * hold;
		s.col = paint * mix(1.0, mix(0.55, 1.45, h.x), hold) * (1.0 - 0.55 * joint);
		// a great sun in the floor of it, its rays let in gold and white
		if (n.y * 0.0 + abs(NORMAL.y) >= 0.0 && own.y > 0.5) {
			vec2 c = p - vec2(39.0, -15.5);
			float r = length(c * vec2(1.0, 1.25));
			float a = atan(c.y * 1.25, c.x);
			float ray = abs(fract(a * 16.0 / TAU) - 0.5) * 2.0;
			float long_ = mix(4.6, 6.4, step(0.5, fract(a * 8.0 / TAU + 0.25)));
			float sun = step(ray, 1.0 - r / long_) * step(1.3, r) + step(r, 1.05);
			sun = max(sun, strip(r - 1.18, 0.09));
			s.col = mix(s.col, (h.y > 0.4 ? vec3(0.52, 0.36, 0.11) : vec3(0.60, 0.62, 0.55)) * (0.7 + 0.5 * h.x), clamp(sun, 0.0, 1.0));
		}
		s.rough = 0.14 + 0.3 * joint;
	} else if (k == 7) {
		vec2 sz = vec2(2.5, 1.55);
		vec2 q = p / sz;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q);
		vec3 h = h23(id + 1.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		s.col = paint * mix(0.90, 1.07, h.x) * (0.90 + 0.16 * m.a) * (0.95 + 0.10 * g.g);
		float shell = smoothstep(0.62, 0.70, texture(grain, p * 1.7 + h.xy * 5.0).r);
		s.col *= 1.0 - 0.20 * shell * near;
		s.col *= 1.0 - 0.60 * strip(min(e.x, e.y), 0.006) * near;
		s.rough = 0.17 + 0.14 * smear;
		s.lean = (h.yz - 0.5) * 0.006;
	} else if (k == 8) {
		// chips of stone in a dark ground, brass between the panels
		vec2 q = p + vec2(0.0, 0.0);
		bool ns = abs(p.x) < 3.6;
		vec2 a = ns ? p.yx : p;                    // along the corridor, across it
		float cell = 2.6;
		float i = floor(a.x / cell);
		vec2 l = vec2(a.x - (i + 0.5) * cell, a.y);
		float side = mod(i, 2.0) > 0.5 ? 1.0 : -1.0;
		vec2 fc = l - vec2(0.0, side * 3.4);
		float r = length(fc);
		float brass_ = max(strip(cell * 0.5 - abs(l.x), 0.014), strip(abs(a.y) - 2.92, 0.014));
		float fan = 0.0;
		for (int j = 1; j < 6; j++) {
			fan = max(fan, strip(r - float(j) * 1.05, 0.012));
		}
		brass_ = max(brass_, fan * step(abs(a.y), 2.92));
		float ringid = floor(r / 1.05);
		float tone = mod(ringid + i, 2.0);
		vec3 ground = mix(paint, paint * 0.38, tone * step(abs(a.y), 2.92));
		ground = mix(ground, vec3(0.012, 0.012, 0.012), step(2.92, abs(a.y)));
		float c1 = texture(relief, p * 3.1).b;
		float c2 = texture(relief, p * 6.7 + 0.37).b;
		float pickc = texture(grain, p * 2.3 + 0.2).r;
		float chip = max(smoothstep(0.30, 0.36, c1), smoothstep(0.34, 0.40, c2) * 0.8) * (1.0 - smoothstep(5.0, 15.0, far));
		vec3 stone = pickc < 0.42 ? vec3(0.34, 0.31, 0.26) : (pickc < 0.52 ? vec3(0.10, 0.125, 0.105) : (pickc < 0.60 ? vec3(0.26, 0.12, 0.07) : vec3(0.48, 0.45, 0.40)));
		s.col = mix(ground, mix(ground, stone, 0.42), chip);
		s.col = mix(s.col, mix(ground, vec3(0.20, 0.18, 0.15), 0.22), smoothstep(5.0, 15.0, far));
		brass(s, clamp(brass_, 0.0, 1.0), smear);
		s.rough = mix(0.13 + 0.10 * smear, s.rough, brass_);
	} else {
		// squares of parquet, turn about, waxed for dancing
		float sz = 0.84;
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec2 l = fract(q) * sz;
		float t = mod(id.x + id.y, 2.0);
		if (t > 0.5) { l = l.yx; }
		float w = sz / 6.0;
		float j = floor(l.y / w);
		float gloss;
		float gap;
		s.col = board(vec2(l.x, l.y - j * w), j + id.x * 17.0 + id.y * 131.0, paint, w, far, gloss, gap);
		gap = max(gap, strip(min(l.x, sz - l.x), 0.004) * 0.9);
		s.col *= (t > 0.5 ? 0.80 : 1.0) * (1.0 - 0.75 * gap * near);
		s.rough = gloss * 0.55 + 0.04 * smear;
		s.lean = (texture(relief, p * 0.10).rg - 0.5) * 0.014;
	}
	// ---- what the storm has let in ----
	float deep = texture(wet_map, (p + vec2(50.0, 35.0)) / vec2(100.0, 70.0)).r;
	vec3 wetn = vec3(0.0);
	if (deep > 0.01 && n.y >= -2.0) {
		float edge = m.a * 0.55 + g.r * 0.45;
		float water = smoothstep(edge * 0.72, edge * 0.72 + 0.10, deep);
		float soft = step(0.9, s.rough);
		s.col *= 1.0 - (0.35 + 0.3 * soft) * max(water, deep * 0.6);
		s.rough = mix(s.rough, mix(0.03, 0.42, soft), water);
		s.metal *= 1.0 - water;
		s.lean *= 1.0 - water;
		vec2 rg = rings(p * 1.3, 0.55) * 0.05 + (texture(relief, p * 0.35 + TIME * vec2(0.03, 0.02)).rg - 0.5) * 0.05;
		wetn = vec3(rg.x, 0.0, rg.y) * water * (1.0 - soft) * near;
	}
	vec3 nn = leant(n, VERTEX, uv, -s.lean * (1.0 - smoothstep(14.0, 40.0, far)));
	nn = normalize(nn + mat3(VIEW_MATRIX) * wetn);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	vec4 amb = round_about(v_world, wn);
	float open = COLOR.a * mix(0.55, 1.0, amb.a);
	ALBEDO = s.col;
	ROUGHNESS = clamp(s.rough, 0.02, 1.0);
	float nv = clamp(dot(nn, VIEW), 0.0, 1.0);
	float shine = (0.045 + 0.955 * pow(1.0 - nv, 5.0)) * (1.0 - smoothstep(0.17, 0.46, s.rough));
	METALLIC = max(s.metal, min(shine * 1.25, 0.92));     // (what the engine weighs a reflection on the screen by)
	SPECULAR = s.spec;
	NORMAL = nn;
	AO = open;
	AO_LIGHT_AFFECT = 0.25;
	IRRADIANCE = vec4(amb.rgb, 1.0);
	v_soft = vec3(s.wrap, s.sheen, open);
}
