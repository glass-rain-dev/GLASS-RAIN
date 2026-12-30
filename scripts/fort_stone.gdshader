shader_type spatial;
// The Stronghold's own stone, brick, rubble and slate: pale limestone laid in
// foot-high courses, laced every ninth with three of thin brick, seven hundred
// years of weather on it. UV is metres along a face and down it from its top;
// the courses go by the height of the place itself, so they run level all round
// the castle; UV2.x what it is, UV2.y its own chance; COLOR its tint, and in
// alpha how open to the sky it lies.
//   0 the wall   1 dressed stone, a piece at a time   2 brick, the same
//   3 the rubble a wall is filled with (UV2.y over a half: broken today)
//   4 flagstones   5 slates   6 the smooth face of a wall's foot, by its own UV
//   7 the dark inside of it   8 a stair's worn treads   9 the hill's own rock
#include "causeway.gdshaderinc"
varying vec3 world;
varying vec3 way;
varying flat vec2 own;
varying vec3 paint;
const float COURSE = 0.30;
const float PAIR = 1.2;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

// The stone at p (along, up): its own chance, how far into the joint, and which
// way the joint's edge leans. The same stones fort_kit.gd `_blocks` takes out.
vec4 laid(vec2 p, float px, out vec2 id) {
	float row = floor(p.y / COURSE);
	float x = p.x / PAIR - fract(row * 0.618034);
	float i = floor(x);
	float mid = 0.5 + (h21(vec2(i, row)) - 0.5) * 0.34;
	float f = x - i;
	bool second = f > mid;
	float left = (second ? f - mid : f) * PAIR;
	float right = (second ? 1.0 - f : mid - f) * PAIR;
	float fy = p.y - row * COURSE;
	id = vec2(i * 2.0 + (second ? 1.0 : 0.0), row);
	float sx = left < right ? -1.0 : 1.0;
	float dx = min(left, right);
	float sy = fy < COURSE * 0.5 ? 1.0 : -1.0;
	float dy = min(fy, COURSE - fy);
	float w = max(0.013, px * 0.7);
	vec2 e = 1.0 - smoothstep(vec2(w * 0.4), vec2(w * 1.5 + 0.01), vec2(dx, dy));
	float vis = clamp(0.013 / px * 1.5, 0.0, 1.0);
	return vec4(h21(id + 3.7), max(e.x, e.y) * vis, vec2(e.x * sx, e.y * sy) * vis);
}

void fragment() {
	int k = int(own.x + 0.5);
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 30.0, far);
	vec3 n = normalize(NORMAL);
	float up = way.y;
	float open = COLOR.a;
	bool standing = abs(up) < 0.5;
	vec2 p = UV;
	vec2 at = k == 0 || k == 3 ? vec2(UV.x + (own.y - 0.5) * 74.0 * float(k == 0), world.y) : UV;
	if (k == 4) { at = world.xz; p = at; }
	if (k == 3 && !standing) { at = world.xz; }
	float px = max(max(fwidth(at.x), fwidth(at.y)), 1e-5);
	// (where the weather lies on it: along the face itself, as half the walls here stand
	// cornerwise to the world, where x + z does not change from one end to the other)
	vec2 w2 = standing ? vec2(k == 3 || k == 9 ? world.x + world.z : UV.x + own.y * 37.0, world.y) : world.xz;
	vec4 big = texture(relief, w2 * vec2(0.021, 0.027));
	vec4 mid = texture(relief, w2 * 0.17 + 0.31);
	vec3 g = texture(grain, w2 * 0.43).rgb;
	vec3 fine = texture(grain, w2 * 2.3).rgb;
	float blot = big.a * 0.6 + mid.a * 0.4;
	vec2 lean = (mid.rg * 2.0 - 1.0) * 0.28;
	float rough = 0.93;
	float spec = 0.32;
	float joint = 0.0;
	vec3 col;
	vec3 lime = mix(vec3(0.150, 0.128, 0.098), vec3(0.262, 0.232, 0.180), g.r * 0.6 + mid.a * 0.4);
	vec3 mortar = mix(vec3(0.150, 0.136, 0.112), vec3(0.235, 0.215, 0.178), g.r) * (0.75 + 0.4 * fine.g);
	vec3 baked = mix(vec3(0.110, 0.044, 0.028), vec3(0.232, 0.098, 0.060), g.r * 0.5 + fine.r * 0.5);
	if (k == 0) {
		float row = floor(at.y / COURSE);
		float lace = 1.0 - step(0.5, abs(mod(row, 9.0) - 6.0));
		vec2 id;
		vec4 b = laid(at, px, id);
		float t = b.x;
		col = lime * mix(0.80, 1.14, t);
		col = mix(col, vec3(dot(col, vec3(0.34))) * vec3(0.95, 0.985, 1.02), 0.45 * step(0.66, fract(t * 7.1)));      // (the greyer beds of the quarry)
		col = mix(col, col * vec3(0.66, 0.63, 0.61), step(0.955, fract(t * 13.7)));
		vec2 tilt = vec2(fract(t * 31.0), fract(t * 57.0)) - 0.5;
		lean = lean * 0.8 + tilt * 0.34 * clamp(0.3 / px * 0.02, 0.0, 1.0) + b.zw * 0.75;
		// a few that have weathered back, or lost a corner
		float hollow = step(0.86, fract(t * 23.0)) * smoothstep(0.30, 0.62, g.r + 0.2 * mid.a);
		col *= 1.0 - 0.34 * hollow;
		joint = b.y;
		if (lace > 0.5) {
			float fy = fract(at.y / COURSE) * 3.0;
			float r3 = floor(fy);
			float x = at.x / 0.37 + r3 * 0.5 + row * 0.31;
			float hb = h21(vec2(floor(x), row * 3.0 + r3));
			float dy = abs(fract(fy) - 0.5) * 2.0;
			float dx = abs(fract(x) - 0.5) * 2.0;
			float vis = clamp(0.03 / px, 0.0, 1.0);
			float bed = max(smoothstep(0.62, 0.78, dy), smoothstep(0.94, 0.98, dx)) * vis + 0.33 * (1.0 - vis);
			col = mix(baked * mix(0.72, 1.25, hb), mortar, bed);
			joint = 0.0;
			lean = lean * 0.9 + vec2(0.0, (fract(fy) < 0.5 ? 1.0 : -1.0) * smoothstep(0.45, 0.8, dy)) * 0.5 * vis;
		}
		col = mix(col, mortar * mix(0.42, 0.85, smoothstep(0.3, 0.7, blot)), joint * 0.85);
	} else if (k == 1 || k == 8) {
		col = lime * mix(1.0, 1.30, own.y) * 1.06;
		float tool = sin((p.x + p.y * 0.35 + own.y * 9.0) * 190.0) * clamp(1.0 - px * 120.0, 0.0, 1.0);
		col *= 1.0 + 0.05 * tool;
		lean = lean * 0.75 + vec2(tool * 0.05, 0.0);
		rough = 0.88;
	} else if (k == 2) {
		float r3 = p.x / 0.082 + own.y * 5.0;
		float e3 = p.y / 0.29 + 0.5 * mod(floor(r3), 2.0);
		float vis = clamp(0.03 / px, 0.0, 1.0);
		vec2 q3 = abs(fract(vec2(r3, e3)) - 0.5) * 2.0;
		float bed = max(smoothstep(0.66, 0.84, q3.x), smoothstep(0.90, 0.95, q3.y)) * vis + 0.28 * (1.0 - vis);
		float hb = h21(vec2(floor(r3), floor(e3)) + own.y * 71.0);
		col = mix(baked * mix(0.68, 1.22, hb), mortar * 0.8, bed);
		lean = lean * 0.7 + (vec2(fract(hb * 31.0), fract(hb * 57.0)) - 0.5) * 0.2 * vis + vec2((fract(r3) < 0.5 ? -1.0 : 1.0) * bed * 0.4, 0.0) * vis;
	} else if (k == 3) {
		// what was shovelled in between its faces: field stones and mortar, and the lacing going through
		float fresh = step(0.5, own.y);
		vec3 q = texture(grain, at * 0.52 + 0.13).rgb;
		float lump = smoothstep(0.03, 0.17, q.b);
		float tone = texture(relief, at * 0.9).a;
		vec3 stone = mix(vec3(0.115, 0.108, 0.098), vec3(0.235, 0.205, 0.155), tone) * (0.72 + 0.5 * fine.g);
		col = mix(mortar * 0.92, stone, lump * 0.85);
		float row = floor(at.y / COURSE);
		float lace = 1.0 - step(0.5, abs(mod(row, 9.0) - 6.0));
		float fy = fract(at.y / COURSE) * 3.0;
		lace *= step(abs(own.y - 0.3), 0.02);          // (in a wall broken through, never in what has fallen out of it)
		col = mix(col, baked * (0.8 + 0.4 * tone), lace * step(abs(fract(fy) - 0.5), 0.32) * 0.85);
		col *= mix(0.62, 1.32, fresh) * (0.62 + 0.55 * lump);
		vec4 rr = texture(relief, at * 0.75);
		lean = (rr.rg * 2.0 - 1.0) * 1.7 + (mid.rg * 2.0 - 1.0) * 0.5;
		blot = mix(blot, 0.1, fresh);
	} else if (k == 4) {
		vec2 q = at;
		float row = floor(q.y / 0.62);
		float x = q.x / 0.84 + fract(row * 0.618) + 0.07 * sin(q.y * 2.1);
		vec2 id = vec2(floor(x), row);
		float t = h21(id + 1.7);
		vec2 d = vec2(0.5 - abs(fract(x) - 0.5), 0.5 - abs(fract(q.y / 0.62) - 0.5)) * vec2(0.84, 0.62);
		float w = max(0.016, px * 0.7);
		vec2 e = 1.0 - smoothstep(vec2(w * 0.4), vec2(w * 1.6 + 0.012), d);
		float vis = clamp(0.016 / px * 1.5, 0.0, 1.0);
		joint = max(e.x, e.y) * vis;
		col = lime * mix(0.55, 1.02, t) * vec3(0.94, 0.97, 1.0);
		float worn = smoothstep(0.35, 0.75, mid.a);
		col *= 0.86 + 0.22 * worn;
		lean = lean * 0.8 + (vec2(fract(t * 31.0), fract(t * 57.0)) - 0.5) * 0.16 * vis + vec2(fract(x) < 0.5 ? -e.x : e.x, fract(q.y / 0.62) < 0.5 ? -e.y : e.y) * 0.5 * vis;
		col = mix(col, mix(vec3(0.030, 0.030, 0.022), vec3(0.045, 0.062, 0.022), step(0.45, mid.a)), joint * 0.9);
	} else if (k == 5) {
		float row = floor(p.y / 0.23);
		float x = p.x / 0.26 + 0.5 * mod(row, 2.0);
		float t = h21(vec2(floor(x), row) + own.y * 31.0);
		float fy = fract(p.y / 0.23);
		float vis = clamp(0.05 / px, 0.0, 1.0);
		float gap = line((fract(x) - 0.5) * 0.26 + 0.13, 0.012) + line((fract(x) - 0.5) * 0.26 - 0.13, 0.012);
		col = mix(vec3(0.034, 0.040, 0.050), vec3(0.078, 0.086, 0.098), t) * (0.8 + 0.4 * g.r);
		col = mix(col, vec3(0.092, 0.066, 0.056), step(0.88, fract(t * 7.0)) * 0.8);
		col *= 1.0 - 0.5 * clamp(gap, 0.0, 1.0) * vis;
		col *= mix(1.0, mix(0.35, 1.0, smoothstep(0.0, 0.16, fy)), vis);
		// slipped: the laths and the dark under them
		float gone = step(0.955 - 0.10 * smoothstep(0.5, 0.75, big.a), h21(vec2(floor(x), row) * 1.7 + 5.0));
		col = mix(col, mix(vec3(0.010), vec3(0.050, 0.038, 0.028), step(0.62, fy)), gone * (0.35 + 0.65 * vis));
		lean = lean * 0.4 + (vec2(fract(t * 13.0), fract(t * 29.0)) - 0.5) * vec2(0.14, 0.24) * vis;
		rough = mix(0.62, 0.85, g.r);
		spec = 0.45;
	} else if (k == 6) {
		vec2 q = vec2(p.x, p.y);
		float row = floor(q.y / 0.52);
		float x = q.x / 1.06 + fract(row * 0.618);
		float t = h21(vec2(floor(x), row));
		vec2 d = vec2(0.5 - abs(fract(x) - 0.5), 0.5 - abs(fract(q.y / 0.52) - 0.5)) * vec2(1.06, 0.52);
		float w = max(0.009, px * 0.7);
		vec2 e = 1.0 - smoothstep(vec2(w * 0.4), vec2(w * 1.6 + 0.006), d);
		float vis = clamp(0.009 / px * 1.6, 0.0, 1.0);
		joint = max(e.x, e.y) * vis;
		col = lime * mix(0.80, 1.12, t);
		lean = lean * 0.75 + (vec2(fract(t * 31.0), fract(t * 57.0)) - 0.5) * 0.14 * vis + vec2(fract(x) < 0.5 ? -e.x : e.x, fract(q.y / 0.52) < 0.5 ? -e.y : e.y) * 0.45 * vis;
		// a stone out of it here and there, stopped with whatever came
		float out_ = step(0.955, fract(t * 17.3)) * (1.0 - joint);
		col = mix(col, mix(vec3(0.050, 0.046, 0.038), vec3(0.16, 0.145, 0.118), g.r), out_ * 0.8);
		col = mix(col, mortar * 0.6, joint * 0.7);
	} else if (k == 9) {
		vec4 split = texture(relief, vec2(w2.x * 0.21, world.y * 0.47) + own.y);
		float bed = texture(grain, vec2(w2.x * 0.03, world.y * 0.31 + own.y * 3.0 + mid.a * 0.4)).r;
		col = mix(vec3(0.098, 0.092, 0.082), vec3(0.250, 0.232, 0.195), bed * 0.6 + split.a * 0.4) * (0.72 + 0.45 * fine.g);
		col *= 1.0 - 0.5 * (1.0 - smoothstep(0.02, 0.12, split.b));
		lean = (split.rg * 2.0 - 1.0) * 1.3 + (mid.rg * 2.0 - 1.0) * 0.5;
	} else {
		col = vec3(0.006, 0.006, 0.007);
		spec = 0.1;
	}
	if (k != 7) {
		float wall = 1.0 - smoothstep(0.3, 0.75, up);
		float fresh = k == 3 ? step(0.5, own.y) : 0.0;
		// the black that comes down from every ledge, and the pale the rain keeps clean between
		float r = runs(vec2(p.x, UV.y) + own.y * 3.0, 0.9, 7.0) * 0.8 + runs(vec2(p.x, UV.y) + 3.3, 2.3, 3.4) * 0.6 + runs(vec2(p.x, UV.y) + 7.7, 5.2, 1.3) * 0.4;
		r = clamp(r * (0.3 + 1.15 * big.a), 0.0, 1.0) * wall * (1.0 - fresh);
		col *= 1.0 - 0.52 * r;
		float crust = smoothstep(0.50, 0.80, big.a + (g.r - 0.5) * 0.25 + 0.16 * exp(-UV.y * 0.45)) * wall * (1.0 - fresh);
		col = mix(col, col * vec3(0.56, 0.57, 0.60), crust * 0.55);
		// lichen in rounds, grey and a little orange; moss where it lies flat or stays wet
		float lich = smoothstep(0.60, 0.70, mid.a * 0.55 + fine.r * 0.25 + g.g * 0.25) * (1.0 - fresh) * (1.0 - joint);
		col = mix(col, vec3(0.215, 0.222, 0.180), lich * 0.42);
		float rust = smoothstep(0.70, 0.78, texture(relief, w2 * 0.31 + 0.7).a * 0.7 + fine.g * 0.35) * smoothstep(4.0, 12.0, world.y) * (1.0 - fresh);
		col = mix(col, vec3(0.225, 0.150, 0.062), rust * 0.28);
		float foot = (1.0 - smoothstep(0.1, 2.6, world.y + (mid.a - 0.5) * 2.4)) * wall * step(-1.0, world.y);
		float moss = clamp(smoothstep(0.35, 0.95, up) * smoothstep(0.42, 0.66, blot + (g.r - 0.5) * 0.35) + foot * smoothstep(0.36, 0.62, blot) + r * 0.35 * smoothstep(0.5, 0.7, mid.a), 0.0, 1.0) * (1.0 - fresh);
		col = mix(col, mix(vec3(0.022, 0.034, 0.010), vec3(0.070, 0.088, 0.024), fine.g), moss * 0.72);
		col *= 1.0 - 0.30 * foot;
		// worn pale along its edges
		float chip = smoothstep(7.0, 22.0, turning(n, VERTEX)) * near * smoothstep(0.30, 0.6, g.r);
		col = mix(col, col * 1.35 + 0.02, chip * 0.6);
		float wet = clamp(smoothstep(0.5, 0.85, big.a) * 0.25 + foot * 0.35 + r * 0.3 + rain * (0.45 + 0.5 * smoothstep(0.2, 0.9, up)), 0.0, 1.0);
		col *= 1.0 - 0.36 * wet;
		rough = mix(rough, 0.30, wet * (up > 0.6 ? 0.85 : 0.6));
		lean *= 1.0 - 0.35 * wet;
	}
	ALBEDO = col * paint * mix(0.45, 1.0, open);
	ROUGHNESS = rough;
	SPECULAR = spec * mix(0.25, 1.0, open);
	AO = mix(0.3, 1.0, open) * (1.0 - 0.35 * joint);
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = leant(n, VERTEX, k == 0 || k == 3 ? UV : (k == 4 ? world.xz : UV), -lean * (1.0 - smoothstep(26.0, 80.0, far)));
}
