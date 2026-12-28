shader_type sky;
// The Causeway's sky: the sun gone behind the mountains at the marsh's north
// end, the last of its light a pale band low there under a lid of cloud, slate
// blue overhead. Nothing in it moves (TIME here would have the sky's reflection
// made again every frame). The storm dims it (weather.gd); `gale` is the
// typhoon's own: the lid torn into rags and the band all but shut.
uniform float gale = 0.0;

// (in whole numbers: one made with fract rounded a corner two ways from the two
// cells it stands between, and there was a crack across the sky)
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
	vec3 to_sun = LIGHT0_DIRECTION;
	float side = clamp(0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), normalize(to_sun.xz + vec2(1e-5))), 0.0, 1.0);   // 1 toward where it went down
	float toward = pow(side, 3.0);
	// the clear air under the lid
	vec3 low = mix(vec3(0.2, 0.265, 0.36), vec3(0.66, 0.7, 0.735), toward);
	low = mix(low, vec3(0.8, 0.68, 0.57), pow(side, 14.0) * (1.0 - smoothstep(0.02, 0.2, h)) * 0.55 * (1.0 - gale));
	vec3 high = mix(vec3(0.05, 0.078, 0.135), vec3(0.115, 0.165, 0.255), toward);
	vec3 col = mix(low, high, smoothstep(0.0, 0.42, h));
	// the lid: long banks lying across the way the light comes
	vec2 c = d.xz / (h + 0.13);
	vec2 ax = normalize(to_sun.xz + vec2(1e-5));
	vec2 q = vec2(dot(c, ax), dot(c, vec2(-ax.y, ax.x)));
	q = q * mix(vec2(0.85, 0.4), vec2(0.75, 0.62), gale) + 3.7;
	vec2 warp = vec2(fbm(q * 0.9 + 1.3, 3), fbm(q * 0.9 + 8.1, 3)) - 0.47;
	float n = fbm(q + warp * mix(0.9, 1.7, gale), AT_CUBEMAP_PASS ? 3 : 6);
	float thick = smoothstep(mix(0.3, 0.26, gale), mix(0.6, 0.52, gale), n);
	float m = fbm(q * 2.3 + warp * 2.0 + 5.0, AT_CUBEMAP_PASS ? 2 : 4);
	float lid = thick * smoothstep(0.015, 0.16, h + (n - 0.5) * 0.12);
	// its belly lit from under where it is thin and nearest the light
	vec3 dark = mix(vec3(0.052, 0.07, 0.105), vec3(0.105, 0.135, 0.185), toward);
	vec3 lit = mix(vec3(0.12, 0.155, 0.215), vec3(0.47, 0.5, 0.535), toward * (1.0 - smoothstep(0.1, 0.62, h)));
	vec3 cloud = mix(lit, dark, smoothstep(0.25, 0.85, thick * 0.75 + (m - 0.45) * 0.9));
	col = mix(col, cloud, lid * mix(0.94, 1.0, gale));
	col = mix(col, vec3(0.085, 0.105, 0.135) * (0.8 + 0.5 * m), gale * 0.55);
	// the haze it all goes down into
	col = mix(col, mix(vec3(0.17, 0.22, 0.295), vec3(0.47, 0.515, 0.56), toward) * mix(1.0, 0.5, gale), exp(-h * 17.0) * 0.85);
	if (d.y < 0.0) {
		col = mix(col, vec3(0.045, 0.055, 0.07), smoothstep(0.0, -0.25, d.y));
	}
	if (AT_CUBEMAP_PASS) {
		// (what the water has of it: the wood and the mountains stand up all round,
		// low only where the marsh runs on up the light and back behind you)
		float axis = pow(abs(2.0 * side - 1.0), 5.0);
		float tops = mix(0.5, 0.17, axis) + 0.05 * sin(atan(d.x, d.z) * 23.0) + 0.03 * sin(atan(d.x, d.z) * 61.0);
		vec3 wood = mix(vec3(0.075, 0.098, 0.13), vec3(0.2, 0.235, 0.275), axis * toward) * mix(1.0, 0.6, gale);
		col = mix(wood, col, smoothstep(tops - 0.08, tops + 0.05, d.y));
	}
	COLOR = col;
}
