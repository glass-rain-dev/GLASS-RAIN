shader_type spatial;
// A tower's wall, windows and all, on one flat face: UV is metres along it (a
// whole number of bays to a side) and down it from its top. Each opening is cut
// back into the wall by eye: the line of sight is followed in, onto the side of
// the reveal if that is nearer, else to the sash, and past the glass into a
// room with its own walls, floor and lamp. The power is out: hardly one is lit.
#include "roof.gdshaderinc"
uniform int wall_kind = 0;
uniform vec3 wall_col : source_color = vec3(0.4, 0.25, 0.2);
uniform int trim_kind = 1;
uniform vec3 trim_col : source_color = vec3(0.6, 0.57, 0.5);
uniform int span_kind = -1;             // what fills between one storey's windows and the next's (-1 the wall)
uniform vec3 span_col : source_color = vec3(0.1);
uniform vec3 frame_col : source_color = vec3(0.2);
uniform vec2 cell = vec2(2.5, 3.3);     // a bay and a storey
uniform float head = 1.7;               // from the wall's top down to where the storeys begin
uniform vec4 win = vec4(0.56, 0.92, 0.0, 0.1);   // half an opening's width and height, and where its middle is off its bay's
uniform float reveal = 0.2;
uniform int sash = 0;                   // 0 two sashes, 1 an iron grid of small panes, 2 plate glass, 3 a pair of casements under a light, 4 a run of fixed lights
uniform float arch = 0.0;               // how much of its height the top storey's heads take to come round
uniform float surround = 0.13;
uniform float blank = 0.0;              // the share of bays with no window in them
uniform float boarded = 0.02;
uniform float broken = 0.05;
uniform float lit = 0.03;
uniform float seed = 1.0;
uniform float power = 1.0;
varying vec3 world;
varying vec3 way;
varying float open;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	open = COLOR.a;
}

// How far p is outside an opening (under 0: in it), its head rounded by `a`.
float opening(vec2 p, float a) {
	float d = max(abs(p.x) - win.x, abs(p.y) - win.y);
	if (a > 0.001) {
		float y = -p.y - (win.y - a);
		if (y > 0.0) {
			d = max(d, (length(vec2(p.x / win.x, y / a)) - 1.0) * min(win.x, a));
		}
	}
	return d;
}

float bar(float x, float w, float px) {
	return 1.0 - smoothstep(w * 0.5 - px * 0.5, w * 0.5 + px * 0.5, abs(x));
}

void fragment() {
	vec2 p = UV;
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 wn = normalize(way);
	vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), wn));
	vec3 rd = normalize(world - CAMERA_POSITION_WORLD);
	vec2 k = vec2(dot(rd, T), -rd.y) / max(-dot(rd, wn), 0.04);         // sideways and down, a metre in
	k += vec2(k.x < 0.0 ? -1e-4 : 1e-4, k.y < 0.0 ? -1e-4 : 1e-4);
	float px = max(fwidth(p.x), fwidth(p.y));
	vec2 at = vec2(p.x / cell.x, (p.y - head) / cell.y);
	vec2 id = floor(at);
	vec2 q = (at - id - 0.5) * cell - win.zw;
	vec3 h = h23(id + seed * 17.0);
	vec3 h2 = h23(id * 1.7 + seed * 5.0 + 40.0);
	float a = id.y < 0.5 ? arch : 0.0;
	float d = opening(q, a);
	bool there = p.y > head && h2.z >= blank;
	float inside = there ? 1.0 - smoothstep(-px * 0.5, px * 0.5, d) : 0.0;

	// ---- the wall itself ----
	float depth_down = clamp(p.y / 46.0, 0.0, 1.0);
	Skin s;
	bool between = span_kind >= 0 && abs(q.x) < win.x + 0.02 && p.y > head - (cell.y * 0.5 - win.y);
	if (between) {
		s = skin(span_kind, p, span_col, seed, far, 0.0);
		// pressed into a flat rib or two
		float rib = abs(fract(q.x / (win.x * 0.5)) - 0.5);
		s.col *= 0.82 + 0.25 * smoothstep(0.30, 0.36, rib);
	} else {
		s = skin(wall_kind, p, wall_col, seed, far, 0.0);
	}
	if (there) {
		// the dressings round it: jambs and head, a sill standing out, its shadow and what has run off its ends
		float jamb = smoothstep(surround + px, surround - px, d) * step(0.001, surround);
		if (jamb > 0.0) {
			Skin t = skin(trim_kind, p + 0.37, trim_col, seed + 0.3, far, 0.0);
			s.col = mix(s.col, t.col, jamb);
			s.rough = mix(s.rough, t.rough, jamb);
			s.lean = mix(s.lean, t.lean + vec2(sign(q.x), sign(q.y)) * 0.4 * smoothstep(surround - 0.03 - px, surround - 0.01, d), jamb);
		}
		float sy = q.y - win.y;
		float sx = abs(q.x) - win.x - surround - 0.05;
		float sill = smoothstep(px, -px, sx) * smoothstep(-px, px, sy) * smoothstep(0.13 + px, 0.13 - px, sy) * step(0.001, surround);
		s.col = mix(s.col, trim_col * 1.12, sill);
		s.lean = mix(s.lean, vec2(0.0, -0.5), sill * 0.6);
		float under = smoothstep(px, -px, sx) * smoothstep(0.12, 0.14, sy) * (1.0 - smoothstep(0.14, 0.42, sy)) * step(0.001, surround);
		s.col *= 1.0 - 0.55 * under;
		float streak = runs(vec2(q.x + h.x * 9.0, max(sy, 0.0)), 5.0, 1.5) * smoothstep(0.1, 0.16, sy) * smoothstep(px, -px, sx);
		s.col *= 1.0 - 0.5 * streak;
	}
	weathered(s, p, seed, far, 0.0, 1.0);
	s.col *= mix(1.0, 0.35, depth_down);
	vec3 col = s.col;
	float rough = s.rough;
	float metal = s.metal;
	float spec = s.spec;
	vec3 lamp = vec3(0.0);
	float ao = mix(1.0, 0.3, depth_down);
	vec3 nn = leant(n, VERTEX, p, -s.lean * (1.0 - smoothstep(25.0, 60.0, far)));

	// ---- the opening ----
	if (inside > 0.002) {
		vec2 lim = win.xy * vec2(k.x < 0.0 ? -1.0 : 1.0, k.y < 0.0 ? -1.0 : 1.0);
		vec2 tt = (lim - q) / k;
		float t = min(abs(tt.x), abs(tt.y));
		vec3 ic;
		float ir = 0.85;
		float im = 0.0;
		float is = 0.4;
		vec3 il = vec3(0.0);
		vec3 in_ = n;
		float iao = 1.0;
		vec2 g = q + k * reveal;
		bool boards = h2.y < boarded;
		if (boards) {
			// planks nailed over it
			float tilt = (h.x - 0.5) * 0.12;
			Skin w = skin(7, vec2(q.x + q.y * tilt, q.y - q.x * tilt) + h.xy * 9.0, vec3(0.20, 0.15, 0.105), h.z, far, 0.0);
			ic = w.col;
			ir = w.rough;
			iao = 0.8;
		} else if (t < reveal || opening(g, a) > 0.0) {
			// the side of the reveal
			bool sideways = abs(tt.x) < abs(tt.y);
			vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			vec3 t_v = normalize((VIEW_MATRIX * vec4(T, 0.0)).xyz);
			in_ = sideways ? t_v * -sign(k.x) : up_v * sign(k.y);
			float in_deep = clamp(t / reveal, 0.0, 1.0);
			ic = mix(wall_col, trim_col, step(0.001, surround)) * (sideways ? 0.62 : (k.y > 0.0 ? 0.9 : 0.35)) * mix(1.0, 0.45, in_deep);
			iao = mix(0.9, 0.4, in_deep);
		} else {
			// the sash
			float fr = max(bar(abs(g.x) - win.x + 0.03, 0.09, px), bar(abs(g.y) - win.y + 0.03, 0.09, px));
			vec2 pane = vec2(0.0);
			if (sash == 0) {
				fr = max(fr, bar(g.y + 0.02, 0.055, px));
				pane.y = step(0.0, g.y);
			} else if (sash == 1) {
				vec2 m = vec2(win.x * 2.0 / 4.0, win.y * 2.0 / 5.0);
				vec2 c = g / m + vec2(0.0, 0.5);
				pane = floor(c);
				vec2 e = (0.5 - abs(fract(c) - 0.5)) * m;
				fr = max(fr, max(bar(e.x, 0.032, px), bar(e.y, 0.032, px)));
			} else if (sash == 3) {
				fr = max(fr, bar(g.y + win.y * 0.42, 0.06, px));
				fr = max(fr, bar(g.x, 0.05, px) * step(-win.y * 0.42, g.y));
				pane = vec2(step(0.0, g.x), step(-win.y * 0.42, g.y));
			} else if (sash == 4) {
				float m = 1.25;
				float c = p.x / m;
				pane.x = floor(c + k.x * reveal / m);
				fr = max(fr, bar((fract(c + k.x * reveal / m) - 0.5) * m - m * 0.5 + m * step(0.5, 1.0 - fract(c + k.x * reveal / m)), 0.05, px));
				fr = max(fr, bar(g.y - win.y * 0.45, 0.045, px));
			}
			if (a > 0.0) {
				fr = max(fr, smoothstep(-0.075 - px, -0.075 + px, opening(g, a)));
			}
			vec3 hp = h23(id * 7.0 + pane * 3.0 + seed);
			// the room behind it
			vec2 hw = cell * 0.5;
			vec2 r0 = g + win.zw;
			vec2 to = (vec2(k.x < 0.0 ? -hw.x : hw.x, k.y < 0.0 ? -hw.y : hw.y) - r0) / k;
			const float DEEP = 4.4;
			float r = min(min(abs(to.x), abs(to.y)), DEEP);
			vec3 e = vec3(r0 + k * r, r);
			vec3 paper = mix(vec3(0.62, 0.50, 0.34), mix(vec3(0.34, 0.42, 0.36), vec3(0.55, 0.53, 0.50), h2.x), step(0.5, h.x));
			if (r >= DEEP - 0.001) {
				vec2 f = e.xy - vec2((h.y - 0.5) * hw.x, hw.y * 0.45);
				paper *= 1.0 - 0.75 * step(abs(f.x), 0.35 + 0.3 * h.z) * step(-0.4 - 0.5 * h.y, f.y);      // something stood against the wall
				vec2 pic = abs(e.xy - vec2(-(h.y - 0.5) * hw.x, -hw.y * 0.12)) - vec2(0.28, 0.2);
				paper *= 1.0 - 0.6 * step(max(pic.x, pic.y), 0.0);
			} else if (abs(to.y) < abs(to.x)) {
				paper = k.y > 0.0 ? vec3(0.13, 0.085, 0.055) : vec3(0.62, 0.58, 0.50);
			}
			vec3 off = e - vec3(0.0, -hw.y + 0.55, 1.9);
			float glow = 1.0 / (0.22 + dot(off, off) * 0.55);
			float storey_on = h11(id.y * 3.1 + seed * 11.0);
			float on = step(h.z, lit * mix(0.3, 2.4, storey_on)) * power;
			vec3 bulb = mix(vec3(1.0, 0.66, 0.32), vec3(0.72, 0.86, 1.0), step(0.78, h2.x));
			vec3 inner = paper * 0.030;
			vec3 shine = paper * bulb * glow * on * 1.15;
			// a blind part way down, or curtains
			float down = h.x > 0.42 ? fract(h.x * 13.7) * 1.1 : 0.0;
			float blind = step(g.y + win.y, down * 2.0 * win.y);
			float drape = step(0.62, h.y) * step(win.x * (0.95 - 0.55 * fract(h.y * 9.1)), abs(g.x));
			float slat = 0.80 + 0.20 * sin(g.y * 125.0) * (1.0 - smoothstep(6.0, 16.0, far));
			float fold = 0.72 + 0.28 * sin(g.x * 62.0 + h.x * 9.0);
			vec3 cloth = mix(vec3(0.24, 0.23, 0.20), mix(vec3(0.21, 0.10, 0.09), vec3(0.12, 0.16, 0.19), h2.z), step(0.5, h2.y) * (1.0 - blind));
			float cover = max(blind, drape);
			cloth *= blind > 0.5 ? slat : fold;
			inner = mix(inner, cloth * 0.42, cover);
			shine = mix(shine, cloth * bulb * on * 1.6, cover);
			// the glass over it: dirty, each pane sat a hair out of true
			float dirt = smoothstep(0.35, 0.8, texture(relief, p * 0.31 + h.xy).a) * 0.6 + 0.5 * smoothstep(-0.16, 0.0, max(abs(g.x) - win.x, abs(g.y) - win.y));
			ic = inner * (1.0 - 0.5 * dirt) + vec3(0.050, 0.050, 0.048) * dirt;
			il = shine * (1.0 - 0.5 * dirt);
			ir = 0.05 + 0.32 * dirt;
			is = 0.95;
			vec2 lie = (hp.xy - 0.5) * 0.030 + (texture(relief, p * 0.09 + hp.xy * 3.0).rg - 0.5) * 0.022;
			in_ = leant(n, VERTEX, p, lie);
			// put in, some of it
			if (hp.z < broken) {
				vec2 c = g - (hp.xy - 0.5) * win.xy;
				float th = atan(c.y, c.x);
				float star = (0.16 + 0.34 * hp.x) * (0.55 + 0.9 * abs(fract(th * 1.75 + hp.y) - 0.5) + 0.5 * abs(fract(th * 0.8) - 0.5));
				float hole = 1.0 - smoothstep(-px, px, length(c) - star);
				float ray = line((fract(th * 1.75 + hp.y) - 0.5) * length(c) * 0.57, 0.006) * (1.0 - smoothstep(star, star * 3.2, length(c)));
				ic = mix(ic, vec3(0.20, 0.21, 0.21), ray * 0.6);
				ic = mix(ic, inner * 0.6, hole);
				ir = mix(ir, 1.0, max(hole, ray));
				is = mix(is, 0.0, hole);
			}
			vec3 fc = frame_col * (0.55 + 0.6 * texture(grain, p * 1.7).r);
			ic = mix(ic, fc, fr);
			il *= 1.0 - fr;
			ir = mix(ir, 0.6, fr);
			is = mix(is, 0.4, fr);
			in_ = normalize(mix(in_, n, fr));
			// the wall's shadow on it
			float shade = smoothstep(0.0, reveal * 1.3, q.y + win.y + 0.05) * smoothstep(0.0, reveal * 0.7, win.x - abs(q.x) + 0.03);
			iao = mix(0.35, 1.0, shade);
			ic *= mix(0.5, 1.0, shade);
		}
		ic *= mix(1.0, 0.45, depth_down);
		col = mix(col, ic, inside);
		rough = mix(rough, ir, inside);
		metal = mix(metal, im, inside);
		spec = mix(spec, is, inside);
		lamp = il * inside;
		ao *= mix(1.0, iao, inside);
		nn = normalize(mix(nn, in_, inside));
	}
	ALBEDO = col * mix(0.55, 1.0, open);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = lamp;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = nn;
}
