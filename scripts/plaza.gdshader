shader_type spatial;

// The hospital's plaza: rose tile under water. The mesh is the water's surface
// (`level` over the tiles); the tiles are drawn through it, bent as water bends
// them, so there is one surface to reflect the sky and the walls in. At first
// it is a film, still, with the rain's rings and your own footfalls going out
// over it; in the gale it is a brown chop driven down the wind.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float level = 0.05;
uniform float storm : hint_range(0, 1) = 0.0;
uniform float rain : hint_range(0, 2) = 0.5;      // how thick the drops fall on it
uniform float rise = 0.0;                          // 1: they leave it instead
uniform float silt : hint_range(0, 1) = 0.0;       // what has come down into it
uniform vec2 wind = vec2(0.8, 0.6);
uniform vec2 half_size = vec2(32.0, 28.0);
uniform sampler2D four : filter_linear, repeat_disable, hint_default_black;       // how much of it is under each of the four parts of the sky, 80 m of it (rain_sky.gd)
uniform vec4 frost = vec4(0.0);                    // that part of the sky has come down (+x+z, -x+z, -x-z, +x-z)
uniform float now = 0.0;
uniform vec4 rings[12];                            // [x, z, when, how hard]: feet, and whatever else falls in it

varying vec3 wp;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 w = normalize(wind);
	float a = dot(wp.xz, w);
	float b = dot(wp.xz, vec2(-w.y, w.x));
	float swell = sin(a * 0.9 - TIME * 3.4 + sin(b * 0.35) * 1.3) * 0.6 + sin(a * 2.1 - TIME * 5.1 + b * 0.5) * 0.4;
	VERTEX.y += storm * swell * 0.045;
	wp.y += storm * swell * 0.045;
}

// The tiles: rings of them laid round the statue, then square ones out to the
// walls, a paler band crossing the plaza both ways through its middle.
vec3 tiles(vec2 p, out float height, out float gloss) {
	float r = length(p);
	vec2 q;
	vec2 cell;
	if (r < 9.3) {
		float ring = floor(r / 0.62);
		float n = max(6.0, floor(6.2832 * (ring + 0.5) * 0.62 / 0.66));
		float a = (atan(p.y, p.x) / 6.2832 + 0.5) * n + mod(ring, 2.0) * 0.5;
		q = vec2(fract(a), fract(r / 0.62));
		cell = vec2(floor(a), ring + 300.0);
	} else {
		vec2 g = p / 0.6;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		q = fract(g);
		cell = floor(g);
	}
	float id = hash(cell);
	float id2 = hash(cell + 41.3);
	vec3 rose = mix(vec3(0.70, 0.36, 0.38), vec3(0.80, 0.49, 0.50), id);
	vec3 pale = mix(vec3(0.84, 0.66, 0.64), vec3(0.88, 0.75, 0.72), id);
	vec3 deep = mix(vec3(0.50, 0.21, 0.25), vec3(0.58, 0.28, 0.31), id);
	float arm = min(abs(p.x), abs(p.y));
	float cross_band = 1.0 - smoothstep(1.76, 1.8, arm);
	vec3 col = mix(rose, pale, max(cross_band, step(0.93, id2)) * 0.85);
	if (r < 9.3) {
		float m = mod(cell.y - 300.0, 5.0);
		col = m < 0.5 ? deep : (m > 3.5 ? pale : rose);
	}
	// a darker course where the walls meet it, and the drain round the statue
	vec2 edge = half_size - abs(p);
	float rim = min(min(edge.x, edge.y), (edge.x + edge.y - 12.0) * 0.7071);
	col = mix(col, deep, (1.0 - smoothstep(1.18, 1.2, rim)) * 0.85);
	vec2 e = min(q, 1.0 - q);
	float line = 1.0 - smoothstep(0.012, 0.03, min(e.x, e.y));
	vec3 g = texture(grain, p * 0.31).rgb;
	vec3 broad = texture(grain, p * 0.021).rgb;
	float crack = smoothstep(0.055, 0.02, texture(grain, p * 0.047 + id2 * 0.003).b) * smoothstep(0.55, 0.72, broad.r + silt * 0.25) * smoothstep(0.05, 0.8, storm * 0.8 + silt);
	col *= 0.86 + 0.22 * g.r;
	col = mix(col, vec3(0.42, 0.33, 0.32), line * 0.75);
	col = mix(col, vec3(0.16, 0.12, 0.12), crack * 0.8);
	col = mix(col, vec3(0.33, 0.29, 0.27), smoothstep(0.52, 0.8, broad.g * 0.5 + broad.r * 0.5) * 0.35);
	float slot = smoothstep(9.24, 9.27, r) * (1.0 - smoothstep(9.4, 9.43, r));
	col = mix(col, vec3(0.03), slot * step(0.3, fract(atan(p.y, p.x) * 30.0)));
	height = -0.5 * line - crack;
	gloss = 1.0 - line;
	return col;
}

// Rings where drops land: a grid of them, each going out from a place of its
// own in its own time. What comes back is the slope of the water.
vec2 drops(vec2 p, float size, float rate) {
	vec2 c = p / size;
	vec2 i = floor(c);
	float seed = hash(i);
	float t = TIME * rate + seed * 17.0;
	float beat = floor(t);
	float u = fract(t);
	vec2 at = vec2(hash(i + beat * 1.7), hash(i + beat * 2.3 + 9.0)) * 0.5 + 0.25;
	vec2 d = fract(c) - at;
	float r = length(d) + 1e-4;
	float front = u * 0.42;
	float x = (r - front) * 26.0;
	float amp = exp(-x * x * 0.6) * (1.0 - u) * step(hash(i + beat + 3.3), rain);
	return d / r * cos(x * 2.4) * amp;
}

void fragment() {
	vec2 p = wp.xz;
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	float far = length(wp - CAMERA_POSITION_WORLD);
	vec2 w = normalize(wind);

	// ---- the surface
	vec2 slope = vec2(0.0);
	float near = 1.0 - smoothstep(14.0, 34.0, far);
	slope += (drops(p, 0.55, 1.5) + drops(p + 3.7, 0.36, 1.9) * 0.7 + drops(p * 1.07 + 9.1, 0.8, 1.2)) * 0.24 * near;
	for (int k = 0; k < 12; k++) {
		vec4 g = rings[k];
		float age = now - g.z;
		if (g.w <= 0.0 || age < 0.0 || age > 2.6) { continue; }
		vec2 d = p - g.xy;
		float r = length(d) + 1e-4;
		float front = age * 2.1;
		float x = (r - front) * 5.0;
		float amp = g.w * exp(-x * x * 0.5) * pow(1.0 - age / 2.6, 1.6);
		slope += d / r * cos(x * 2.2) * amp * 0.3;
	}
	float e = 0.06;
	vec2 q = p * 0.23 + TIME * 0.02;
	float a0 = vnoise(q);
	slope += vec2(a0 - vnoise(q + vec2(e, 0.0)), a0 - vnoise(q + vec2(0.0, e))) * 0.22;
	float chop = 0.0;
	if (storm > 0.01) {
		vec2 c = p * 0.8 - w * TIME * 2.0;
		chop = fbm(c);
		vec2 r = p * 0.21 - w * TIME * 0.5;
		float s0 = fbm(r);
		slope += storm * (vec2(chop - fbm(c + vec2(e, 0.0)), chop - fbm(c + vec2(0.0, e))) * 1.1
			+ vec2(s0 - fbm(r + vec2(0.05, 0.0)), s0 - fbm(r + vec2(0.0, 0.05))) * 0.6);
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

	// ---- the tiles under it
	vec3 bent = refract(ray, n, 0.752);
	float deep = max(level, 0.004);
	vec2 at = p + bent.xz / max(-bent.y, 0.2) * deep;
	float th;
	float gloss;
	vec3 tile = tiles(at, th, gloss);
	float way = deep / max(-bent.y, 0.25);
	float murk = clamp(silt + storm * 0.55, 0.0, 1.0);
	vec3 water = mix(vec3(0.17, 0.2, 0.22), vec3(0.2, 0.165, 0.15), murk);
	float hide = 1.0 - exp(-way * mix(1.6, 5.2, murk));
	vec3 col = mix(tile * mix(0.6, 0.55, storm), water * 0.55, hide);
	// light gathered on the tiles by the ripples over them
	col += tile * clamp(slope.x + slope.y, -0.1, 0.35) * 0.55 * (1.0 - hide);

	// ---- foam, drawn out in streaks before the wind
	float foam = 0.0;
	if (storm > 0.01) {
		vec2 f = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
		foam = smoothstep(0.6, 0.8, fbm(vec2(f.x * 0.3 - TIME * 1.5, f.y * 1.7))) * storm;
		foam = max(foam, smoothstep(0.66, 0.82, chop) * storm * 0.7);
	}
	col = mix(col, vec3(0.62, 0.6, 0.58), foam * 0.42);
	float cold = 0.0;
	if (dot(frost, vec4(1.0)) > 0.001) {
		// (each fourth goes white and thaws in its own time, and runs a little way over into the next)
		vec2 over = p + (vec2(texture(grain, p * 0.031).r, texture(grain, p.yx * 0.029 + 0.4).r) - 0.5) * 9.0 + (vec2(vnoise(p * 0.8), vnoise(p * 0.8 + 37.0)) - 0.5) * 2.5;
		cold = dot(frost, texture(four, over / 80.0 + 0.5));
	}
	if (cold > 0.001) {
		float fern = texture(grain, p * 0.13).r * 0.45 + texture(grain, p * 0.41 + 0.3).g * 0.3 + fbm(p * 1.3) * 0.45;
		float on = smoothstep(1.02 - cold, 1.16 - cold * 0.9, fern + 0.1);
		col = mix(col, vec3(0.66, 0.76, 0.84) * (0.75 + 0.4 * fern), on * 0.9);
		foam = max(foam, on);
	}
	// (rising: beads drawn up out of it, bright where each leaves)
	if (rise > 0.01) {
		vec2 c = p / 0.42;
		vec2 i = floor(c);
		float t = fract(TIME * (0.7 + hash(i)) + hash(i + 5.0));
		vec2 d = fract(c) - 0.3 - 0.4 * vec2(hash(i + 1.0), hash(i + 2.0));
		float bead = (1.0 - smoothstep(0.03, 0.07, length(d) * (1.0 + t))) * (1.0 - t) * near;
		col += vec3(0.5, 0.6, 0.7) * bead * rise * 0.6;
	}
	// what the water sends back off its face never reaches the tiles: near you it
	// is glass, across the plaza a mirror
	float off = 0.02 + 0.98 * pow(1.0 - clamp(dot(-ray, n), 0.0, 1.0), 5.0);
	col *= 1.0 - off * mix(1.0, 0.7, foam);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(mix(0.03, 0.1, storm), 0.5, foam);
	SPECULAR = 0.55;
}
