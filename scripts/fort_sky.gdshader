shader_type sky;
// The Stronghold's sky: the sun an hour up under a lid of broken cloud, its
// light run in low along the underside of it; the far side still blue. Nothing
// in it moves (TIME here would have its reflection made again every frame).
// weather.gd greys it by these names as the storm comes on (`coverage`).
uniform vec3 zenith : source_color = vec3(0.30, 0.40, 0.55);
uniform vec3 horizon : source_color = vec3(0.66, 0.69, 0.73);
uniform vec3 glow : source_color = vec3(1.0, 0.78, 0.55);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.80, 0.64);
uniform vec3 cloud_dark : source_color = vec3(0.36, 0.40, 0.49);
uniform float coverage = 0.5;
uniform float sun_amt = 1.0;

float h21(vec2 p) {
	uvec2 q = uvec2(ivec2(p + 4096.0));
	uint n = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 16777215u) / 16777215.0;
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p, int n) {
	float s = 0.0;
	float a = 0.5;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int k = 0; k < n; k++) {
		s += a * vn(p);
		p = r * p * 2.07 + 13.1;
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 east = LIGHT0_DIRECTION;
	vec2 ax = normalize(east.xz + vec2(1e-5));
	float side = clamp(0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), ax), 0.0, 1.0);
	float c = max(dot(d, east), 0.0);
	vec3 col = mix(horizon, zenith, 1.0 - exp(-h * 3.4));
	col = mix(col, vec3(0.255, 0.225, 0.300), exp(-h * 5.0) * pow(1.0 - side, 1.5) * 0.55 * sun_amt);
	col = mix(col, glow, clamp((exp(-h * 5.5) * pow(side, 5.0) * 0.9 + exp(-h * 12.0) * pow(side, 1.6) * 0.35) * sun_amt, 0.0, 1.0));
	col += glow * (pow(c, 14.0) * 0.28 + pow(c, 160.0) * 0.8) * sun_amt;
	if (!AT_CUBEMAP_PASS) {
		col += vec3(1.0, 0.86, 0.66) * smoothstep(0.99950, 0.99985, c) * 7.0 * sun_amt;
	}
	// the lid: long rafts of it, thin toward the sun, heavy behind the castle
	vec2 at = d.xz / (h + 0.15);
	vec2 q = vec2(dot(at, ax), dot(at, vec2(-ax.y, ax.x))) * vec2(0.92, 0.56) + 4.7;
	vec2 warp = vec2(fbm(q * 0.9 + 1.3, 3), fbm(q * 0.9 + 8.1, 3)) - 0.47;
	int oct = AT_CUBEMAP_PASS ? 3 : 6;
	float n = fbm(q + warp * 0.95, oct);
	float lo = mix(0.62, 0.22, coverage);
	float thick = smoothstep(lo, lo + 0.24, n);
	float n2 = fbm(q + vec2(0.14, 0.0) + warp * 0.95, oct);
	float rim = clamp((n - n2) * 5.5 + 0.42, 0.0, 1.0);
	float low = 1.0 - smoothstep(0.10, 0.75, h);
	vec3 lit = mix(mix(cloud_dark, cloud_lit, 0.42), cloud_lit * 1.08, pow(side, 2.4));
	vec3 cloud = mix(cloud_dark * mix(1.12, 0.74, thick), lit, rim * (1.0 - 0.45 * thick) * mix(0.35, 1.0, low) * mix(0.45, 1.0, sun_amt));
	float show = thick * smoothstep(0.015, 0.13, h + (n - 0.5) * 0.08);
	col = mix(col, cloud, show * 0.94);
	// high over it, combed thin by the wind
	float comb = fbm(vec2(dot(at, ax) * 0.35, dot(at, vec2(-ax.y, ax.x)) * 2.3) + warp * 0.5 + 21.0, oct);
	col = mix(col, cloud_lit, smoothstep(0.52, 0.78, comb) * (1.0 - show) * 0.35 * smoothstep(0.08, 0.35, h) * sun_amt);
	// haze over the mountains' feet, and what is under them
	col = mix(col, mix(horizon * 0.86, glow, pow(side, 3.0) * 0.7 * sun_amt), exp(-h * 22.0) * 0.6);
	if (d.y < 0.0) {
		col = mix(col, mix(horizon * 0.62, glow * 0.6, pow(side, 3.0) * 0.6 * sun_amt), smoothstep(0.0, -0.12, d.y));
	}
	COLOR = col;
}
