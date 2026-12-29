// What the Rooftops' surfaces share (roof_kit.gd lays the faces): what a wall
// is made of, to be asked for by the walls with windows (roof_facade), by
// everything else of stone, brick and wood (roof_solid) and by the decks.
#include "causeway.gdshaderinc"

struct Skin {
	vec3 col;
	float rough;
	float spec;
	float metal;
	vec2 lean;       // how it leans, along the face and down it, as a normal map's
};

// A wall laid in courses, p metres along it and down it, each piece `sz`: which
// one this is (x, its chance), how far into the joint (y), and the way the
// joint's edge leans (zw).
vec4 courses(vec2 p, vec2 sz, float joint, float stagger, float px) {
	float row = floor(p.y / sz.y);
	float x = p.x / sz.x + stagger * mod(row, 2.0);
	vec2 f = vec2(fract(x), fract(p.y / sz.y));
	vec2 d = (0.5 - abs(f - 0.5)) * sz;
	float w = max(joint, px * 0.8);
	vec2 e = 1.0 - smoothstep(vec2(w * 0.35), vec2(w * 1.1), d);
	float m = max(e.x, e.y) * clamp(joint / px * 1.4, 0.0, 1.0);
	vec2 lean = vec2(f.x < 0.5 ? -e.x : e.x, f.y < 0.5 ? -e.y : e.y) * clamp(joint / px, 0.0, 1.0);
	return vec4(h21(vec2(floor(x), row)), m, lean);
}

// What it is made of, p metres along it and down from its top edge; `paint` its
// colour, `own` its chance, `far` how far off, `up` how flat it lies (1: its top).
//   0 brick   1 dressed stone   2 concrete   3 render   4 glazed brick   5 a coated panel
//   6 felt and tar   7 boards laid along it   8 corrugated iron, its ribs down it   9 sacking
//   10 boards standing on end   11 a panel of solar cells   12 wired glass, filthy
Skin skin(int k, vec2 p, vec3 paint, float own, float far, float up) {
	Skin s;
	bool stood = k == 10;
	if (stood) {
		p = p.yx;
		k = 7;
	}
	vec4 big = texture(relief, p * 0.031 + own * 3.1);
	vec4 mid = texture(relief, p * 0.23 + own * 7.7);
	vec3 g = texture(grain, p * 0.62 + own).rgb;
	float fine = texture(grain, p * 2.6).g;
	float near = 1.0 - smoothstep(7.0, 22.0, far);
	float blot = big.a * 0.6 + mid.a * 0.4;
	float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
	float wall = 1.0 - smoothstep(0.35, 0.8, up);
	s.metal = 0.0;
	s.spec = 0.4;
	s.rough = 0.9;
	s.lean = (mid.rg * 2.0 - 1.0) * 0.3;
	vec3 col = paint;
	if (k == 0) {
		vec4 b = courses(p, vec2(0.225, 0.075), 0.011, 0.5, px);
		float t = b.x;
		col = paint * mix(0.62, 1.22, t) * (0.82 + 0.36 * g.r);
		col = mix(col, paint * vec3(0.42, 0.40, 0.46), step(0.93, fract(t * 7.3)) * near);
		vec3 mortar = mix(vec3(0.20, 0.19, 0.175), vec3(0.32, 0.305, 0.28), g.r) * (0.55 + 0.7 * blot);
		col = mix(col, mortar, b.y * 0.8);
		s.lean = s.lean * 0.5 + b.zw * 0.55 * near;
		// repointed here and there, and a face or two gone
		col = mix(col, paint * 0.45, step(0.985, t) * near);
	} else if (k == 1) {
		vec4 b = courses(p, vec2(0.94, 0.46), 0.008, 0.5, px);
		col = paint * mix(0.82, 1.10, b.x) * (0.84 + 0.30 * g.r) * (0.94 + 0.12 * fine);
		col *= 1.0 - 0.45 * b.y;
		s.lean = s.lean * 0.7 + b.zw * 0.35 * near;
		s.rough = 0.86;
	} else if (k == 2) {
		vec4 b = courses(p, vec2(2.4, 1.2), 0.012, 0.0, px);
		col = paint * mix(0.88, 1.08, b.x) * (0.80 + 0.36 * g.r) * (0.93 + 0.14 * fine);
		vec2 tie = abs(fract(p / vec2(1.2, 0.6) + 0.5) - 0.5) * vec2(1.2, 0.6);
		col *= 1.0 - 0.55 * (1.0 - smoothstep(0.014, 0.022, length(tie))) * near * wall;
		col *= 1.0 - 0.5 * b.y;
		s.lean = s.lean * 0.9 + b.zw * 0.3 * near;
		s.rough = 0.88;
	} else if (k == 3) {
		col = paint * (0.86 + 0.24 * g.r) * (0.95 + 0.1 * fine);
		float crack = (1.0 - smoothstep(0.012, 0.04, texture(relief, p * 0.17 + own).b)) * smoothstep(0.5, 0.65, blot) * near;
		col *= 1.0 - 0.45 * crack;
		// come away from what is under it
		float gone = smoothstep(0.66, 0.68, big.a * 0.7 + mid.a * 0.3 + (g.r - 0.5) * 0.1) * wall;
		vec4 b = courses(p, vec2(0.225, 0.075), 0.011, 0.5, px);
		col = mix(col, vec3(0.24, 0.14, 0.105) * mix(0.7, 1.2, b.x) * (1.0 - 0.4 * b.y), gone);
		s.lean = s.lean * 0.6 + b.zw * 0.5 * near * gone;
	} else if (k == 4) {
		vec4 b = courses(p, vec2(0.215, 0.105), 0.007, 0.0, px);
		col = paint * mix(0.80, 1.16, b.x) * (0.90 + 0.16 * g.r);
		float lost = step(0.975, fract(b.x * 5.7)) * near;
		col = mix(col, vec3(0.17, 0.155, 0.14) * (0.6 + 0.8 * g.r), max(b.y * 0.75, lost));
		s.rough = mix(0.24 + 0.2 * blot, 0.9, max(b.y, lost));
		s.spec = 0.55;
		s.lean = s.lean * 0.12 + (vec2(h11(b.x * 71.0), h11(b.x * 37.0)) - 0.5) * 0.05 + b.zw * 0.3 * near;
	} else if (k == 5) {
		col = paint * (0.88 + 0.2 * blot);
		s.rough = 0.36 + 0.24 * mid.a;
		s.spec = 0.5;
		s.lean *= 0.10;
	} else if (k == 6) {
		// rolls lapped a metre apart, tarred at the laps, grit on it
		float lap = line(fract(p.y + 0.02 * (mid.a - 0.5)) - 0.5, 0.03);
		col = paint * (0.75 + 0.35 * g.r) * (0.80 + 0.4 * fine) * (0.85 + 0.3 * blot);
		col = mix(col, vec3(0.012), lap * 0.75);
		s.rough = mix(0.93, 0.35, lap);
		s.lean *= 1.3;
	} else if (k == 7) {
		float w = 0.215;
		float i = floor(p.y / w);
		float f = fract(p.y / w);
		float h = h11(i * 1.7 + own * 53.0);
		float at = p.x + h * 7.0;
		float butt = line((fract(at / 3.6) - 0.5) * 3.6, 0.014);
		float grainy = texture(grain, vec2(at * 0.10, (p.y + h * 3.0) * 1.35)).r;
		float streak = texture(grain, vec2(at * 0.55, (p.y + h * 5.0) * 7.0)).g;
		col = mix(paint * 0.55, paint * 1.25, grainy) * (0.86 + 0.30 * streak) * mix(0.72, 1.18, h);
		col = mix(col, vec3(dot(col, vec3(0.34))) * vec3(0.98, 1.0, 1.03), 0.45 * smoothstep(0.35, 0.7, blot));       // silvered by the weather
		float pf = max(fwidth(p.y / w), 1e-5);                     // (of the whole, not of its fraction: that jumps at the very edge the line is on)
		float hw = max(0.012 / w, pf) * 0.5;
		float gap = (1.0 - smoothstep(hw - pf * 0.5, hw + pf * 0.5, abs(fract(p.y / w + 0.5) - 0.5))) * min(1.0, 0.012 / w / pf);
		float knot = smoothstep(0.075, 0.03, length(vec2(fract(at * 0.41) - 0.5, (f - 0.3 - 0.4 * h) * 0.5) * vec2(2.4, 1.0)));
		col *= 1.0 - 0.5 * knot * near;
		vec2 nail = vec2(abs(fract(at / 1.2) - 0.5) * 1.2, (abs(f - 0.5) - 0.27) * w);
		col = mix(col, vec3(0.13, 0.055, 0.03), (1.0 - smoothstep(0.006, 0.011, length(nail))) * near);
		col = mix(col, vec3(0.012, 0.011, 0.010), clamp(max(gap, butt), 0.0, 1.0) * 0.92);
		s.lean = vec2(s.lean.x * 0.15, s.lean.y * 0.5 + (streak - 0.5) * 0.22 * near + (smoothstep(0.86, 1.0, f) - smoothstep(0.14, 0.0, f)) * 0.55 * near);
		s.rough = 0.86;
	} else if (k == 8) {
		float a = p.x * 6.28318 / 0.076;
		float vis = clamp(1.4 - px / 0.03, 0.0, 1.0);
		float sheet = floor(p.x / 0.86);
		float h = h11(sheet + own * 91.0);
		vec3 rust = mix(vec3(0.074, 0.036, 0.024), vec3(0.185, 0.094, 0.054), g.r) * (0.75 + 0.5 * fine);
		float gone = smoothstep(0.56 - own * 0.25, 0.70 - own * 0.2, blot * 0.65 + g.r * 0.2 + (h - 0.5) * 0.35 + 0.1);
		gone = max(gone, runs(p + h * 3.0, 3.0, 1.8) * 0.8);
		col = mix(paint * (0.8 + 0.3 * h) * (0.85 + 0.3 * mid.a), rust, gone);
		col *= 0.90 + 0.20 * sin(a) * vis;
		float lap = line((fract(p.x / 0.86) - 0.5) * 0.86 + 0.42, 0.014) + line((fract(p.y / 2.4) - 0.5) * 2.4, 0.012);
		col *= 1.0 - 0.6 * clamp(lap, 0.0, 1.0);
		s.lean = s.lean * 0.4 + vec2(cos(a) * 0.62 * vis, 0.0);
		s.metal = 0.22 * (1.0 - gone);
		s.rough = mix(0.52, 0.93, gone);
	} else if (k == 11) {
		vec2 c = p / 0.158 + 0.5;
		vec2 d = (0.5 - abs(fract(c) - 0.5)) * 0.158;
		float h = h21(floor(c));
		col = paint * mix(0.55, 1.1, h) * (0.8 + 0.5 * texture(grain, p * 3.0).b);
		col = mix(col, vec3(0.30, 0.31, 0.33), (line(min(d.x, d.y), 0.006) + 0.4 * line(abs(fract(c.x) - 0.5) - 0.2, 0.012)) * 0.7 * near);
		s.rough = 0.12 + 0.3 * smoothstep(0.4, 0.8, blot);
		s.spec = 0.6;
		s.lean *= 0.04;
	} else if (k == 12) {
		vec2 c = (vec2(p.x + p.y, p.x - p.y) * 0.7071) / 0.030;
		vec2 d = (0.5 - abs(fract(c) - 0.5)) * 0.030;
		col = paint * (0.5 + 0.7 * blot);
		float dirt = clamp(0.35 + 0.35 * smoothstep(0.30, 0.80, blot) + runs(p + own * 5.0, 2.6, 1.4) * 0.35, 0.0, 1.0);
		col = mix(col, vec3(0.072, 0.070, 0.064) * (0.8 + 0.3 * g.r), dirt * 0.8);
		col = mix(col, vec3(0.17, 0.17, 0.165), line(min(d.x, d.y), 0.0016) * 0.5 * near * (1.0 - far / 14.0 * step(far, 14.0)));
		float crack = (1.0 - smoothstep(0.012, 0.030, texture(relief, p * 0.23 + own * 9.0).b)) * step(0.62, own) * near;
		col = mix(col, vec3(0.30, 0.31, 0.32), crack * 0.6);
		s.rough = mix(0.09, 0.70, dirt);
		s.spec = 0.6;
		s.lean *= 0.05;
	} else {
		vec2 w = abs(fract(p * 95.0) - 0.5);
		col = paint * (0.72 + 0.5 * g.r) * (0.86 + 0.28 * max(w.x, w.y) * near);
		s.rough = 0.97;
		s.spec = 0.2;
		s.lean *= 1.2;
	}
	if (stood) { s.lean = s.lean.yx; }
	s.col = col;
	return s;
}

// What years of a city's weather have done to it: soot in the lee, run down
// from every edge, moss and damp on what lies flat, all of it wet in the rain.
void weathered(inout Skin s, vec2 p, float own, float far, float up, float open) {
	vec4 big = texture(relief, p * 0.027 + own * 1.9 + 0.4);
	vec3 g = texture(grain, p * 0.9 + 0.3).rgb;
	float wall = 1.0 - smoothstep(0.35, 0.8, up);
	float r = runs(p + own * 9.0, 1.4, 2.8) * 0.7 + runs(p + 3.3, 4.1, 1.3) * 0.55 + runs(p + 7.1, 9.0, 0.6) * 0.35;
	r = clamp(r * (0.35 + 1.1 * big.a), 0.0, 1.0) * wall;
	s.col *= 1.0 - 0.58 * r;
	float soot = smoothstep(0.42, 0.75, big.a) * 0.42 * wall;
	s.col = mix(s.col, vec3(0.040, 0.038, 0.040), soot * (0.6 + 0.5 * g.r));
	float moss = smoothstep(0.5, 0.95, up) * smoothstep(0.50, 0.72, big.a * 0.6 + g.r * 0.4);
	s.col = mix(s.col, vec3(0.048, 0.056, 0.036) * (0.7 + 0.6 * g.g), moss * 0.55);
	// a city's grit lying on whatever is flat
	float grit = smoothstep(0.6, 0.95, up) * (0.30 + 0.30 * smoothstep(0.35, 0.70, g.r) + 0.18 * big.a);
	s.col = mix(s.col, vec3(0.074, 0.073, 0.076) * (0.55 + 0.9 * g.g), grit);
	float wet = clamp(smoothstep(0.45, 0.8, big.a) * 0.35 + rain * (0.45 + 0.5 * smoothstep(0.2, 0.9, up)), 0.0, 1.0);
	s.col *= 1.0 - 0.34 * wet;
	s.rough = mix(s.rough, 0.24, wet * 0.75);
	s.lean *= 1.0 - 0.4 * wet;
}
