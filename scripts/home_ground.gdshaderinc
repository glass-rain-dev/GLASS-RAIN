// The Homestead's snow underfoot: combed by the wind, trodden where they have
// walked, needles and twigs on it under the trees, mud where it is worn
// through. `plan` (home_land.gd `_plan`) says which is where: r mud, g trodden,
// b what the trees have dropped. The ground is drawn with it, and the road's
// banks where they run out. (After home_snow.gdshaderinc.)
uniform sampler2D plan : filter_linear_mipmap, repeat_disable;
uniform vec4 plan_at;

// At p, `high` up, lying as `flat_` says, `far` off.
void underfoot(vec2 p, float high, float flat_, float far, out vec3 col, out float rough, out float spec, out vec2 lean) {
	float near = 1.0 - smoothstep(9.0, 26.0, far);
	vec4 low = texture(relief, p * 0.33 + 0.7);
	vec4 mid = texture(relief, p * 0.071 + 0.3);
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	vec3 f = textureGrad(grain, p * 2.3, px * 2.3, py * 2.3).rgb;
	vec2 uv = (p - plan_at.xy) * plan_at.zw;
	vec3 m = texture(plan, uv + (low.rg - 0.5) * 0.9 * plan_at.zw).rgb;
	m *= step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	Snow s = snow(p, far);
	col = s.col;
	rough = s.rough;
	spec = s.spec;
	lean = s.lean;
	// trodden: packed, greyer, full of boots
	float fresh = 1.0 - 0.55 * clamp((laden - 1.0) * 1.6, 0.0, 1.0);
	float trod = clamp(m.g * 1.25 - 0.15, 0.0, 1.0) * fresh;
	col = mix(col, vec3(0.47, 0.525, 0.60) * (0.82 + 0.36 * low.a), trod * 0.72);
	if (near > 0.0 && m.g > 0.02) {
		vec3 b = boots(p + (mid.rg - 0.5) * 0.4, clamp(m.g * 1.1 * fresh, 0.0, 0.95));
		col *= 1.0 - 0.40 * b.x * near;
		lean = mix(lean, lean * 0.5, b.x * near) - b.yz * 0.95 * near;
	}
	// needles and twigs, thickest close in under a tree
	if (m.b > 0.02) {
		float bits = f.r * 0.45 + textureGrad(grain, vec2(p.x * 9.0 - p.y * 5.0, p.y * 2.2 + p.x * 1.3), px * 7.0, py * 7.0).g * 0.55;
		float duff = m.b * smoothstep(0.74 - 0.30 * m.b, 0.80 - 0.22 * m.b, bits + (low.a - 0.5) * 0.35) * (1.0 - 0.7 * clamp(laden - 1.0, 0.0, 1.0));
		col = mix(col, mix(vec3(0.060, 0.044, 0.028), vec3(0.110, 0.084, 0.050), f.r), duff * 0.85);
		col *= 1.0 - 0.20 * m.b;
		rough = mix(rough, 0.95, duff);
	}
	// mud, worn through to
	if (m.r > 0.02) {
		float hgt = textureGrad(grain, p * 0.61, px * 0.61, py * 0.61).r * 0.5 + low.a * 0.5;
		float mud = smoothstep(0.42, 0.66, m.r + (hgt - 0.5) * 0.7) * fresh;
		vec3 earth = mix(vec3(0.070, 0.052, 0.036), vec3(0.180, 0.142, 0.102), hgt) * (0.8 + 0.4 * f.g);
		earth = mix(earth, vec3(0.30, 0.295, 0.29), smoothstep(0.55, 0.75, low.a + (f.r - 0.5) * 0.3) * 0.55);      // (slush)
		col = mix(col, earth, mud);
		rough = mix(rough, 0.55, mud);
		lean = mix(lean, (low.rg * 2.0 - 1.0) * 1.3 + (textureGrad(relief, p * 1.1, px * 1.1, py * 1.1).rg * 2.0 - 1.0) * 0.8 * near, mud);
		float pool = smoothstep(0.42, 0.34, hgt) * mud * smoothstep(0.97, 0.995, flat_);
		col = mix(col, vec3(0.020, 0.019, 0.019), pool * 0.8);
		rough = mix(rough, 0.07, pool);
		lean *= 1.0 - 0.95 * pool;
		spec = mix(spec, 0.55, pool);
	}
	// a long way off: the wood on the hills, bare rock where they are steep
	float off = smoothstep(210.0, 330.0, length(p));
	if (off > 0.0) {
		vec4 w1 = texture(relief, p * 0.0047);
		vec4 w2 = texture(relief, p * 0.021);
		float tall = high + (w1.a - 0.5) * 90.0;
		float wooded = smoothstep(0.34, 0.52, w1.a * 0.6 + w2.a * 0.4 + 0.12) * smoothstep(165.0, 95.0, tall);
		col = mix(col, vec3(0.034, 0.046, 0.050) * (0.6 + 0.9 * texture(grain, p * 0.045).r), wooded * 0.86 * off);
		float steep = smoothstep(0.86, 0.66, flat_ + (w2.a - 0.5) * 0.36);
		col = mix(col, vec3(0.085, 0.090, 0.100) * (0.5 + 1.0 * w2.a), steep * off * 0.85);
	}
}
