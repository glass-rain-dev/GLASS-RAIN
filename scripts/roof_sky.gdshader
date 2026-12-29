shader_type sky;
// The Rooftops' sky, an hour short of sunrise: ink blue overhead with the last
// of the stars, an ember laid along the east, broken cloud lit from under on
// that side. Nothing in it moves (TIME here would have the sky's reflection
// made again every frame). The storm dims it (weather.gd); `gale` is the
// typhoon's own: shut over, the ember all but out.
uniform float gale = 0.0;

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
	float side = clamp(0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), normalize(east.xz + vec2(1e-5))), 0.0, 1.0);
	float toward = pow(side, 2.2);
	// clear air: ink to slate, then the ember
	vec3 col = mix(vec3(0.030, 0.052, 0.118), vec3(0.012, 0.021, 0.058), smoothstep(0.08, 0.75, h));
	col = mix(col, mix(vec3(0.062, 0.098, 0.180), vec3(0.150, 0.195, 0.290), toward), exp(-h * 5.5));
	vec3 rose = mix(vec3(0.38, 0.245, 0.29), vec3(0.62, 0.34, 0.255), toward);
	col = mix(col, rose, exp(-h * 9.0) * pow(side, 3.5) * 0.80);
	col = mix(col, vec3(1.02, 0.43, 0.255), exp(-h * 21.0) * pow(side, 9.0) * 0.85);
	if (!AT_CUBEMAP_PASS) {
		vec3 s = d * 190.0;
		vec2 c = vec2(atan(d.x, d.z) * 95.0, d.y * 190.0);
		vec2 id = floor(c);
		float star = h21(id);
		vec2 at = fract(c) - 0.3 - 0.4 * vec2(h21(id + 7.0), h21(id + 19.0));
		col += vec3(0.75, 0.84, 1.0) * step(0.986, star) * smoothstep(0.16, 0.02, length(at)) * smoothstep(0.22, 0.6, h) * (0.25 + 0.75 * h21(id + 3.0)) * (1.0 - toward) * 0.55;
	}
	// broken cloud in long rafts, blown up out of the west
	vec2 c = d.xz / (h + 0.12);
	vec2 ax = normalize(east.xz + vec2(1e-5));
	vec2 q = vec2(dot(c, ax), dot(c, vec2(-ax.y, ax.x))) * mix(vec2(0.62, 0.95), vec2(0.7, 0.62), gale) + 11.7;
	vec2 warp = vec2(fbm(q * 0.8 + 1.3, 3), fbm(q * 0.8 + 8.1, 3)) - 0.47;
	int oct = AT_CUBEMAP_PASS ? 3 : 6;
	float n = fbm(q + warp * mix(0.8, 1.6, gale), oct);
	float thick = smoothstep(mix(0.44, 0.27, gale), mix(0.70, 0.52, gale), n);
	// (a step toward the light: thinner there and it is lit)
	float n2 = fbm(q + vec2(0.16, 0.0) + warp * mix(0.8, 1.6, gale), oct);
	float rim = clamp((n - n2) * 5.0 + 0.35, 0.0, 1.0);
	vec3 dark = mix(vec3(0.021, 0.029, 0.055), vec3(0.060, 0.060, 0.088), toward);
	vec3 under = mix(vec3(0.046, 0.066, 0.118), mix(vec3(0.42, 0.225, 0.195), vec3(0.92, 0.415, 0.235), pow(side, 7.0)), pow(side, 2.6) * (1.0 - smoothstep(0.05, 0.55, h)));
	vec3 cloud = mix(dark, under, rim * (1.0 - 0.55 * thick));
	col = mix(col, cloud, thick * smoothstep(0.02, 0.14, h + (n - 0.5) * 0.1) * mix(0.93, 1.0, gale));
	col = mix(col, vec3(0.050, 0.064, 0.090) * (0.75 + 0.6 * n), gale * 0.62);
	// the haze over the city
	col = mix(col, mix(vec3(0.052, 0.078, 0.138), vec3(0.44, 0.255, 0.185), pow(side, 5.0)) * mix(1.0, 0.45, gale), exp(-h * 26.0) * 0.55);
	if (d.y < 0.0) {
		col = mix(col, vec3(0.020, 0.030, 0.055), smoothstep(0.0, -0.18, d.y));
	}
	if (AT_CUBEMAP_PASS) {
		// (what glass and water have of it: the city stands up all round)
		float a = atan(d.x, d.z);
		float tops = 0.10 + 0.10 * h21(vec2(floor(a * 9.0), 3.0)) + 0.07 * step(0.7, h21(vec2(floor(a * 21.0), 5.0)));
		vec3 city = mix(vec3(0.018, 0.026, 0.046), vec3(0.075, 0.056, 0.060), pow(side, 5.0)) * mix(1.0, 0.6, gale);
		col = mix(city, col, smoothstep(tops - 0.02, tops + 0.03, d.y));
	}
	COLOR = col;
}
