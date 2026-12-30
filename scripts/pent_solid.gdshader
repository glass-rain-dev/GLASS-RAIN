shader_type spatial;
render_mode specular_schlick_ggx;
// Everything in the Penthouse that is not its floors, its glass, its curtains or
// its plants. UV is metres along a face and down it from its top edge; UV2.x
// what it is (pent_kit.gd SOLID's kinds, in that order), UV2.y its own chance;
// COLOR its colour, and in alpha how open it is to the light.
#include "pent.gdshaderinc"
varying flat vec2 own;
varying vec3 paint;
varying vec3 way;
uniform sampler2D star_map : repeat_disable, filter_linear_mipmap, hint_default_black;     // the study's ceiling

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void plain(inout Stuff s, vec3 col, float rough) {
	s.col = col;
	s.rough = rough;
	s.metal = 0.0;
	s.spec = 0.5;
	s.lean = vec2(0.0);
	s.wrap = 0.0;
	s.sheen = 0.0;
	s.glow = vec3(0.0);
}

Stuff stuff(int k, vec2 p, vec3 c, float o, float far, float up, float turn) {
	Stuff s;
	plain(s, c, 0.6);
	vec2 at = vec2(o * 3.17, o * 7.43);
	float near = 1.0 - smoothstep(6.0, 16.0, far);
	vec3 g = texture(grain, p * 0.7 + at).rgb;
	vec4 m = texture(relief, p * 0.33 + at.yx);
	if (k == 0) {                                   // plaster, polished on with a trowel
		vec4 b = texture(relief, p * 0.11 + at);
		s.col = c * (0.93 + 0.10 * b.a) * (0.97 + 0.06 * g.r);
		s.rough = 0.62 + 0.18 * m.a;
		s.lean = (b.rg - 0.5) * 0.010 + (m.rg - 0.5) * 0.016;
		s.spec = 0.35;
	} else if (k == 1) {                            // black marble, gold and white in it
		s = marble(p, c, vec3(0.52, 0.44, 0.33), vec3(0.16, 0.14, 0.12), o, 0.8);
	} else if (k == 2) {                            // green marble, in slabs that mirror one another
		vec3 q = matched(p, 1.55, 2.6);
		s = marble(q.xy * 1.15, c, vec3(0.30, 0.40, 0.32), vec3(0.055, 0.115, 0.085), 0.31, 1.3);
		s.col *= 1.0 - 0.75 * (1.0 - smoothstep(0.0015, 0.004, q.z)) * near;
	} else if (k == 3) {                            // white marble
		s = marble(p, c, vec3(0.26, 0.26, 0.27), vec3(0.46, 0.45, 0.44), o, 0.7);
	} else if (k == 4) {                            // travertine, honed: laid down in bands, and pitted along them
		vec2 sz = vec2(1.9, 0.95);
		vec2 q = p / sz;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q);
		float h = h21(id + o * 31.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float joint = 1.0 - smoothstep(0.0016, 0.0045 + fwidth(p.x), min(e.x, e.y));
		vec2 b = p + vec2(h * 9.0, h * 5.0);
		float wave = (texture(relief, b * vec2(0.05, 0.07)).a - 0.5) * 0.10;
		float band = texture(grain, vec2(b.x * 0.022, (b.y + wave) * 0.85)).r;
		float fine = texture(grain, vec2(b.x * 0.16, (b.y + wave) * 3.3)).g;
		float cloud = texture(relief, b * 0.21).a;
		s.col = c * mix(0.86, 1.08, smoothstep(0.2, 0.8, band)) * (0.93 + 0.12 * fine) * mix(0.95, 1.04, h) * (0.93 + 0.14 * cloud);
		float pit = smoothstep(0.655, 0.72, texture(grain, vec2(b.x * 1.3, (b.y + wave) * 5.2)).r * 0.75 + band * 0.25);
		s.col *= 1.0 - 0.55 * pit * near;
		s.col *= 1.0 - 0.55 * joint * near;
		s.rough = mix(0.40 + 0.12 * fine, 0.9, max(pit, joint));
		s.lean = vec2(0.0, (fine - 0.5) * 0.05 * near) + (m.rg - 0.5) * 0.02;
		s.spec = 0.45;
	} else if (k == 5) {                            // veneer, laid leaf by leaf and polished
		float gloss;
		s.col = veneer(p, c, o, 0.46, far, gloss);
		s.rough = gloss;
		s.lean = (texture(relief, p * 0.06).rg - 0.5) * 0.016;
	} else if (k == 6) {                            // solid wood, its grain along it
		float gloss;
		s.col = veneer(p.yx * vec2(1.0, 1.0) + at, c, o, 3.0, far, gloss);
		s.rough = gloss + 0.12;
		s.col = mix(s.col, c * 1.7, smoothstep(14.0, 40.0, turn) * 0.25 * g.r);
	} else if (k == 7) {                            // lacquer, twenty coats of it
		s.col = c * (0.94 + 0.10 * m.a);
		s.rough = 0.07 + 0.05 * g.r;
		s.lean = (texture(relief, p * 0.9 + at).rg - 0.5) * 0.010 + (texture(relief, p * 0.07).rg - 0.5) * 0.014;
		s.spec = 0.55;
	} else if (k == 8 || k == 18 || k == 26) {      // brass, copper, bronze: rubbed where it is handled, brown where it is not
		float dull = smoothstep(0.30, 0.80, m.a * 0.7 + g.r * 0.3);
		s.col = c * mix(1.12, 0.62, dull) * mix(vec3(1.0), vec3(0.95, 0.80, 0.68), dull);
		s.metal = 1.0;
		s.rough = mix(0.20, 0.46, dull) + 0.05 * g.g;
		s.lean = (m.rg - 0.5) * 0.02;
		if (o > 0.99) {                             // (a whole sheet of it, beaten: too rough for the screen's reflections, which come back without its colour)
			s.rough = 0.62 + 0.08 * dull;
			s.lean = (texture(relief, p * 1.15).rg - 0.5) * 0.10;
		}
	} else if (k == 9) {                            // steel, brushed along
		float b = texture(grain, vec2(p.x * 0.12, p.y * 6.0) + at).g;
		s.col = c * (0.86 + 0.24 * b);
		s.metal = 1.0;
		s.rough = 0.24 + 0.20 * b + 0.10 * m.a;
		s.lean = vec2(0.0, (b - 0.5) * 0.09 * near);
	} else if (k == 10) {                           // leather
		float crease = 1.0 - smoothstep(0.0, 0.10, texture(relief, p * 1.9 + at).b);
		float big = 1.0 - smoothstep(0.0, 0.07, texture(relief, p * 0.55 + at).b);
		s.col = c * (0.80 + 0.34 * m.a) * (1.0 - 0.35 * crease * near) * (1.0 - 0.25 * big);
		s.col = mix(s.col, c * 1.75 + 0.01, smoothstep(3.0, 14.0, turn) * 0.30 * smoothstep(0.35, 0.6, g.r));
		s.rough = 0.36 + 0.18 * m.a + 0.10 * crease;
		s.lean = (texture(relief, p * 1.9 + at).rg - 0.5) * 0.16 * near + (m.rg - 0.5) * 0.10;
		s.spec = 0.42;
	} else if (k == 11 || k == 25) {                // velvet; (25) the same, stitched into channels
		float nap = texture(relief, p * 0.62 + at).a;
		vec2 brush = texture(relief, p * 0.42 + at).rg - 0.5;
		s.col = c * mix(0.62, 1.15, nap) * (0.88 + 0.24 * g.g);
		s.rough = 0.95;
		s.spec = 0.06;
		s.wrap = 0.35;
		s.sheen = 1.4;
		s.lean = brush * 0.45;
		if (k == 25) {
			float x = fract(p.x / 0.235) - 0.5;
			float fine = 1.0 - smoothstep(0.02, 0.09, fwidth(p.x));
			s.lean.x += x * 2.6 * fine;
			s.col *= mix(1.0, 1.0 - 0.75 * smoothstep(0.36, 0.5, abs(x)), fine);
		}
	} else if (k == 12) {                           // silk on the wall: fans over fans, in one colour
		vec2 q = p / vec2(0.62, 0.31);
		float best = 9.0;
		float ring = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 f = q + vec2(0.5 * float(i), float(i));
			vec2 id = vec2(floor(f.x), floor(f.y * 0.5));
			vec2 l = vec2(fract(f.x) - 0.5, (fract(f.y * 0.5) - 1.0) * 1.0);
			float r = length(l * vec2(1.0, 1.0));
			if (r < 0.5 && r < best) { best = r; ring = r; }
		}
		float fan = best > 8.0 ? 0.0 : smoothstep(0.40, 0.60, abs(fract(ring * 9.0) - 0.5) * 2.0);
		fan = mix(fan, 0.4, smoothstep(0.004, 0.016, fwidth(p.x)));
		float slub = texture(grain, vec2(p.x * 0.3, p.y * 7.0) + at).g;
		s.col = c * mix(0.86, 1.14, fan) * (0.92 + 0.16 * slub);
		s.rough = mix(0.62, 0.40, fan);
		s.spec = 0.40;
		s.sheen = 0.25;
		s.lean = vec2(0.0, (slub - 0.5) * 0.06 * near);
	} else if (k == 13) {                           // linen, cotton
		vec2 w = abs(fract(p * 210.0) - 0.5);
		s.col = c * (0.90 + 0.12 * g.r) * mix(1.0, 0.82 + 0.5 * max(w.x, w.y), near * step(far, 5.0));
		s.rough = 0.93;
		s.spec = 0.12;
		s.wrap = 0.30;
		s.sheen = 0.25;
		s.lean = (m.rg - 0.5) * 0.30;
	} else if (k == 14) {                           // glazed tiles, no two of them flat
		float sz = 0.125;
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec3 h = h23(id + o * 17.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float px = fwidth(p.x) + fwidth(p.y);
		float joint = (1.0 - smoothstep(0.0018, 0.0032 + px, min(e.x, e.y))) * clamp(0.02 / px, 0.0, 1.0);
		s.col = c * mix(0.80, 1.08, h.x) * (0.94 + 0.10 * m.a);
		s.col = mix(s.col, vec3(0.20, 0.19, 0.175), joint * 0.8);
		s.rough = mix(0.09 + 0.08 * h.y, 0.85, joint);
		float hold = 1.0 - smoothstep(0.02, 0.05, px);
		s.lean = ((h.yz - 0.5) * 0.07 + (fract(q) - 0.5) * 0.05) * hold;
		s.spec = 0.55;
	} else if (k == 15) {                           // mosaic
		float sz = 0.034;
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec3 h = h23(id + 3.0);
		float px = fwidth(p.x) + fwidth(p.y);
		float hold = 1.0 - smoothstep(0.008, 0.022, px);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float joint = (1.0 - smoothstep(0.0012, 0.0030, min(e.x, e.y))) * hold;
		s.col = c * mix(1.0, mix(0.55, 1.45, h.x), hold);
		s.col = mix(s.col, vec3(0.75, 0.52, 0.20), step(0.95, h.y) * hold);
		s.col *= 1.0 - 0.6 * joint;
		s.rough = 0.16 + 0.25 * joint;
		s.lean = (h.yz - 0.5) * 0.18 * hold;
	} else if (k == 16) {                           // old looking-glass, in squares, going at its edges
		vec2 sz = vec2(0.92, 0.92);
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec3 h = h23(id + o * 7.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		vec2 side = sign(fract(q) - 0.5);
		float bev = 1.0 - smoothstep(0.016, 0.020, min(e.x, e.y));
		float fox = smoothstep(0.60, 0.86, texture(relief, p * 0.7 + at).a * 0.55 + g.r * 0.25 + 0.30 * exp(-min(e.x, e.y) * 11.0));
		s.col = c * mix(1.0, 0.22, fox) * mix(vec3(1.0), vec3(1.05, 0.95, 0.80), smoothstep(0.4, 0.7, m.a));
		s.metal = mix(1.0, 0.35, fox);
		s.rough = mix(0.035, 0.45, fox);
		s.lean = (h.xy - 0.5) * 0.020 + bev * (e.x < e.y ? vec2(side.x, 0.0) : vec2(0.0, side.y)) * 0.16;
		s.col *= 1.0 - 0.9 * (1.0 - smoothstep(0.0012, 0.0030, min(e.x, e.y))) * near;
	} else if (k == 17) {                           // books on a shelf, their backs to you
		float w = 0.052;
		float x = p.x + o * 7.0;
		float i = floor(x / w);
		float jog = (h11(i * 1.31) - 0.5) * 0.6;
		float jog2 = (h11((i + 1.0) * 1.31) - 0.5) * 0.6;
		float f = x / w - i;
		if (f < 0.5 + jog * 0.5 - 0.30) { i -= 1.0; }
		vec3 h = h13(i * 3.7 + floor(o * 97.0));
		vec3 h2 = h13(i * 9.1 + 5.0);
		vec3 cloth = h.x < 0.26 ? vec3(0.150, 0.022, 0.018) : (h.x < 0.46 ? vec3(0.018, 0.050, 0.032) : (h.x < 0.62 ? vec3(0.020, 0.032, 0.072)
			: (h.x < 0.80 ? vec3(0.130, 0.062, 0.022) : (h.x < 0.92 ? vec3(0.012, 0.011, 0.011) : vec3(0.42, 0.36, 0.25)))));
		cloth *= mix(0.65, 1.35, h.y);
		float edge = abs(f - (0.5 + jog * 0.5 - 0.30));
		float gap = 1.0 - smoothstep(0.03, 0.13, min(edge, 1.0 - edge));
		float bands = 0.0;
		float fine = 1.0 - smoothstep(3.0, 9.0, far);
		for (int b = 0; b < 3; b++) {
			float yb = mix(0.03, 0.30, fract(h2.x * 7.0 + float(b) * 0.31));
			bands = max(bands, 1.0 - smoothstep(0.0022, 0.0045, abs(p.y - yb)));
		}
		float title = step(abs(p.y - 0.095), 0.024) * step(0.35, h2.y);
		s.col = cloth * (0.75 + 0.4 * texture(grain, p * 3.0).r);
		s.col = mix(s.col, vec3(0.55, 0.36, 0.12), clamp(bands * 0.8 + title * 0.30, 0.0, 1.0) * step(0.30, h.z) * mix(0.35, 1.0, fine));
		s.col *= 1.0 - 0.80 * gap;
		s.rough = mix(0.62, 0.36, step(h.x, 0.6));
		s.lean = vec2((f - 0.5) * 0.9 * fine, 0.0);
	} else if (k == 19) {                           // iron, blacked
		s.col = c * (0.75 + 0.5 * g.r);
		s.metal = 0.75;
		s.rough = 0.44 + 0.22 * m.a;
		s.lean = (m.rg - 0.5) * 0.10;
	} else if (k == 20 || k == 30) {                // glazed ware; (30) a bath's enamel
		s.col = c * (0.96 + 0.06 * m.a);
		s.rough = 0.08 + 0.05 * g.r;
		s.spec = 0.6;
	} else if (k == 21) {                           // bronze left to go green
		float green = smoothstep(0.38, 0.68, m.a * 0.55 + g.r * 0.35 + 0.18 * up);
		s.col = mix(c * (0.7 + 0.5 * g.r), vec3(0.075, 0.165, 0.130) * (0.7 + 0.7 * g.g), green * 0.75);
		s.metal = mix(0.9, 0.15, green);
		s.rough = mix(0.34, 0.82, green);
		s.lean = (m.rg - 0.5) * 0.55 + (texture(relief, p * 1.3 + at).rg - 0.5) * 0.35 * near;
		s.col = mix(s.col, c * 2.0, smoothstep(6.0, 24.0, turn) * 0.35);
	} else if (k == 22) {                           // gold leaf, laid by the square
		float sz = 0.19;
		vec2 q = p / sz;
		vec2 id = floor(q);
		vec3 h = h23(id + o * 5.0);
		vec2 e = (0.5 - abs(fract(q) - 0.5)) * sz;
		float px = fwidth(p.x) + fwidth(p.y);
		float hold = 1.0 - smoothstep(0.03, 0.10, px);
		float lap = (1.0 - smoothstep(0.0, 0.010, min(e.x, e.y))) * hold;
		float worn = smoothstep(0.60, 0.72, g.r * 0.6 + m.a * 0.4 + lap * 0.12);
		s.col = c * mix(1.0, mix(0.74, 1.20, h.x), hold) * (1.0 - 0.18 * lap);
		s.col = mix(s.col, vec3(0.16, 0.035, 0.020), worn * 0.6);
		s.metal = mix(0.95, 0.1, worn);
		s.rough = 0.34 + 0.18 * h.y + 0.25 * worn;
		s.lean = (h.yz - 0.5) * 0.09 * hold + (m.rg - 0.5) * 0.10;
	} else if (k == 23) {                           // earth, bark
		s.col = c * (0.55 + 0.8 * g.r) * (0.8 + 0.4 * g.g);
		s.rough = 0.95;
		s.lean = (texture(relief, p * 2.1 + at).rg - 0.5) * 0.8;
		s.spec = 0.2;
	} else if (k == 24) {                           // paper
		s.col = c * (0.92 + 0.12 * g.r);
		s.rough = 0.9;
		s.spec = 0.25;
	} else if (k == 27) {                           // raw concrete, broken plaster
		s.col = c * (0.60 + 0.6 * g.r) * (0.8 + 0.4 * m.a);
		s.rough = 0.95;
		s.lean = (texture(relief, p * 0.9 + at).rg - 0.5) * 0.7;
		s.spec = 0.25;
	} else if (k == 28) {                           // the night painted on the study's ceiling, its stars let into it in gold
		float blot = texture(relief, v_world.xz * 0.055).a;
		s.col = c * mix(0.55, 1.35, blot);
		s.rough = 0.55;
		vec4 st = texture(star_map, (v_world.xz - vec2(14.9, 14.25)) / 18.0 + 0.5);
		s.col = mix(s.col, vec3(0.78, 0.52, 0.18), max(st.r, st.g));
		s.metal = max(st.r, st.g) * 0.9;
		s.rough = mix(s.rough, 0.30, max(st.r, st.g));
		s.glow = vec3(1.0, 0.72, 0.36) * (st.r * 0.55 + st.g * 0.06) * power;
	} else if (k == 29) {                           // onyx with a lamp behind it
		float w = (texture(relief, p * vec2(0.17, 0.30) + at).a - 0.5) * 1.6;
		float b = texture(grain, vec2(p.x * 0.10 + w * 0.12, p.y * 0.55 + w)).r;
		float b2 = texture(grain, vec2(p.x * 0.35, p.y * 2.3 + w * 2.0)).r;
		float t = smoothstep(0.25, 0.75, b * 0.7 + b2 * 0.3);
		s.col = c * mix(0.35, 1.0, t);
		s.rough = 0.08;
		s.glow = c * vec3(1.0, 0.62, 0.26) * mix(0.10, 1.25, t * t) * power * (0.75 + 0.5 * m.a);
	} else if (k == 32) {                           // a picture (p across it and down it, 0 to 1), eight of them
		int w = int(o * 8.0);
		float cloth = texture(grain, p * 2.7).g;
		float b1 = texture(relief, p * vec2(0.55, 0.40) + at).a;
		float b2 = texture(relief, p * vec2(1.9, 0.6) + at.yx).a;
		vec2 q = p + (vec2(b2, b1) - 0.5) * 0.045;
		if (w == 0) {                              // two fields of red, a dark one between
			float e = min(min(q.x - 0.06, 0.94 - q.x), min(q.y - 0.05, 0.95 - q.y));
			float in_ = smoothstep(0.0, 0.03, e);
			vec3 f = q.y < 0.40 ? vec3(0.34, 0.035, 0.018) : (q.y < 0.55 ? vec3(0.055, 0.008, 0.012) : vec3(0.42, 0.10, 0.018));
			float gap = min(abs(q.y - 0.40), abs(q.y - 0.55));
			s.col = mix(vec3(0.12, 0.014, 0.012), f, in_ * smoothstep(0.004, 0.030, gap)) * (0.72 + 0.6 * b1);
		} else if (w == 1) {                       // a gold sun over black water
			vec2 d = (p - vec2(0.5, 0.40)) * vec2(1.0, 1.25);
			float r = length(d);
			float sun = smoothstep(0.255, 0.250, r);
			float bars = step(0.5, fract(p.y * 15.0 - 0.3 * p.y * p.y)) * step(0.62, p.y);
			float refl = smoothstep(0.24, 0.20, abs(p.x - 0.5 + (b2 - 0.5) * 0.25)) * bars;
			s.col = mix(vec3(0.010, 0.012, 0.018) * (0.7 + 0.8 * b1), vec3(0.78, 0.50, 0.15) * (0.75 + 0.45 * b2), max(sun, refl * 0.85));
			s.metal = max(sun, refl) * 0.85;
		} else if (w == 2) {                       // black strokes on bone
			float a_ = texture(relief, vec2(p.x * 0.30 + p.y * 0.22, p.y * 0.55 - p.x * 0.10) + 0.21).a;
			float c_ = texture(relief, vec2(p.x * 0.24 - p.y * 0.30, p.y * 0.20 + p.x * 0.45) + 0.67).a;
			float st = max(smoothstep(0.060, 0.045, abs(a_ - 0.5)), smoothstep(0.045, 0.032, abs(c_ - 0.52)) * 0.95);
			st *= smoothstep(0.25, 0.45, texture(grain, vec2(p.x * 0.6 + p.y, p.y * 5.0)).r + 0.15);
			s.col = mix(vec3(0.62, 0.57, 0.47) * (0.88 + 0.2 * b1), vec3(0.012), st);
		} else if (w == 3) {                       // rings and quarters, blue and ochre
			vec2 c1 = p - vec2(0.36, 0.58);
			vec2 c2 = p - vec2(0.66, 0.36);
			float r1 = length(c1 * vec2(1.0, 1.3));
			float r2 = length(c2 * vec2(1.0, 1.3));
			float t1 = mod(floor(r1 * 13.0), 2.0) * step(r1, 0.42);
			float t2 = mod(floor(r2 * 17.0) + step(0.0, c2.x), 2.0) * step(r2, 0.30);
			s.col = mix(vec3(0.58, 0.50, 0.36), vec3(0.018, 0.055, 0.115), t1);
			s.col = mix(s.col, r2 < 0.30 ? mix(vec3(0.42, 0.055, 0.025), vec3(0.62, 0.36, 0.07), t2) : s.col, step(r2, 0.30));
			s.col = mix(s.col, vec3(0.012), step(abs(p.x - 0.52 - p.y * 0.12), 0.006));
			s.col *= 0.85 + 0.25 * b1;
		} else if (w == 4) {                       // rain, all in greys and one red line
			float x = p.x * 46.0;
			float i = floor(x);
			float len = h11(i * 1.7);
			float on = step(fract(p.y * (1.3 + h11(i)) + len), 0.62);
			float ln = smoothstep(0.45, 0.25, abs(fract(x) - 0.5)) * on;
			s.col = mix(vec3(0.19, 0.205, 0.22), vec3(0.030, 0.036, 0.045), b1 * 1.1);
			s.col = mix(s.col, vec3(0.42, 0.45, 0.47) * (0.5 + 0.7 * h11(i * 3.1)), ln * 0.55);
			s.col = mix(s.col, vec3(0.45, 0.02, 0.012), step(abs(p.x - 0.705), 0.006));
		} else if (w == 5) {                       // a tall figure, hardly there
			float body = abs(p.x - 0.5 - (b2 - 0.5) * 0.06) / mix(0.035, 0.115, smoothstep(0.16, 0.9, p.y)) ;
			float head = length((p - vec2(0.5, 0.19)) * vec2(1.0, 0.75)) / 0.045;
			float m_ = max(smoothstep(1.25, 0.65, body) * step(0.215, p.y), smoothstep(1.2, 0.8, head));
			s.col = mix(vec3(0.25, 0.165, 0.075), vec3(0.075, 0.050, 0.032), b1) * (0.7 + 0.7 * b2);
			s.col = mix(s.col, vec3(0.52, 0.46, 0.36) * (0.5 + 0.7 * b2), m_ * 0.8);
		} else if (w == 6) {                       // green on green, a horizon
			float hz = 0.57 + (b2 - 0.5) * 0.03;
			s.col = p.y < hz ? mix(vec3(0.10, 0.19, 0.17), vec3(0.42, 0.44, 0.32), smoothstep(0.1, hz, p.y) * (0.5 + b1)) : mix(vec3(0.018, 0.050, 0.038), vec3(0.055, 0.085, 0.040), b2);
			s.col += vec3(0.5, 0.33, 0.12) * smoothstep(0.012, 0.0, abs(p.y - hz)) * 0.7;
		} else {                                   // nothing but black, and the way it was put on
			s.col = vec3(0.011) * (0.6 + 0.8 * b2);
			s.lean = vec2(0.0, (texture(grain, vec2(p.x * 0.3, p.y * 9.0)).r - 0.5) * 0.5);
			s.rough = 0.35;
		}
		if (w != 7) {
			s.rough = 0.62 - 0.2 * s.metal;
			s.lean = (texture(relief, p * vec2(1.3, 3.0) + at).rg - 0.5) * 0.10;
		}
		s.col *= 0.92 + 0.14 * cloth;
	} else if (k == 33) {                           // a globe, varnished: old seas, older coasts
		float land = texture(relief, p * 0.42 + 0.17).a * 0.72 + texture(grain, p * 0.8).r * 0.28;
		float px = fwidth(land);
		float in_ = smoothstep(0.53, 0.53 + px + 0.004, land);
		float shore = 1.0 - smoothstep(0.004, 0.010 + px, abs(land - 0.53));
		vec2 l = abs(fract(p / vec2(0.32, 0.24)) - 0.5);
		float net = max(smoothstep(0.492, 0.498, l.x), smoothstep(0.490, 0.497, l.y)) * near;
		s.col = mix(vec3(0.075, 0.115, 0.105), mix(vec3(0.42, 0.29, 0.13), vec3(0.27, 0.24, 0.11), g.g), in_);
		s.col = mix(s.col, vec3(0.06, 0.035, 0.02), max(shore * 0.8, net * 0.4));
		s.rough = 0.18;
	} else {
		plain(s, vec3(0.004), 1.0);
		s.spec = 0.0;
	}
	return s;
}

void fragment() {
	int k = int(own.x + 0.5);
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	float turn = turning(n, VERTEX) * (1.0 - smoothstep(5.0, 12.0, far));
	Stuff s = stuff(k, UV, paint, own.y, far, way.y, turn);
	vec3 nn = leant(n, VERTEX, UV, -s.lean * (1.0 - smoothstep(14.0, 40.0, far)));
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	vec4 amb = round_about(v_world, wn);
	float open = COLOR.a * mix(0.55, 1.0, amb.a);
	float nv = clamp(dot(nn, VIEW), 0.0, 1.0);
	ALBEDO = s.col;
	ROUGHNESS = s.rough;
	METALLIC = max(s.metal, min((0.045 + 0.955 * pow(1.0 - nv, 5.0)) * (1.0 - smoothstep(0.14, 0.34, s.rough)), 0.9));
	SPECULAR = s.spec * mix(0.4, 1.0, open);
	EMISSION = s.glow;
	NORMAL = nn;
	AO = open;
	AO_LIGHT_AFFECT = 0.25;
	IRRADIANCE = vec4(amb.rgb * (1.0 + s.sheen * 0.8 * pow(1.0 - nv, 3.0)), 1.0);
	v_soft = vec3(s.wrap, s.sheen, open);
}
