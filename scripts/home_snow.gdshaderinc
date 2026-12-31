// What the Homestead's snow is wherever it lies: on the ground, on the ruin, on
// the lorries, on a bough. (After causeway.gdshaderinc, whose `grain` and
// `relief` it reads.)
uniform float laden = 1.0;                          // how much of it there is: 1 a night's, more in the blizzard
uniform vec2 blown = vec2(0.80, 0.60);              // the way the wind combs it

struct Snow {
	vec3 col;
	float rough;
	float spec;
	vec2 lean;
};

// (its colour alone, for what there is a great deal of: `n` any slow noise)
vec3 snow_plain(float n) {
	return mix(vec3(0.50, 0.575, 0.69), vec3(0.72, 0.775, 0.845), smoothstep(0.30, 0.66, n));
}

// The snow at p, metres over whatever plane it lies in, `far` off.
Snow snow(vec2 p, float far) {
	Snow s;
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	vec4 a = texture(relief, p * 0.041);
	float close = 1.0 - smoothstep(4.0, 17.0, far);
	vec2 q = vec2(dot(p, blown), dot(p, vec2(-blown.y, blown.x)));
	vec4 comb = texture(relief, q * vec2(0.075, 0.43) + 0.6);
	s.col = snow_plain(a.a * 0.5 + comb.a * 0.5);
	s.lean = (a.rg * 2.0 - 1.0) * 0.34 + (comb.rg * 2.0 - 1.0) * vec2(0.16, 0.36);
	if (close > 0.0) {
		s.col *= 1.0 + (textureGrad(grain, p * 2.7, px * 2.7, py * 2.7).g - 0.5) * 0.10 * close;
		s.lean += (textureGrad(relief, p * 1.9 + 0.1, px * 1.9, py * 1.9).rg * 2.0 - 1.0) * 0.20 * close;
	}
	s.rough = 0.80;
	s.spec = 0.30;
	// (a flake lying flat to the light here and there)
	float glitter = 1.0 - smoothstep(3.0, 13.0, far);
	if (glitter > 0.0) {
		vec2 c = floor(p * 130.0);
		vec3 h = h23(c);
		float on = step(0.972, h.x) * glitter * (1.0 - smoothstep(0.35, 0.9, max(length(px), length(py)) * 130.0));
		s.lean += (h.yz - 0.5) * 2.6 * on;
		s.rough = mix(s.rough, 0.10, on);
		s.spec = mix(s.spec, 1.0, on);
	}
	return s;
}

// How much of it holds on a face: `up` how it lies (1 flat), `open` how open to the sky, n its own chance there.
float held(float up, float open, float n) {
	return smoothstep(0.50, 0.66, up + (n - 0.5) * 0.55 + (laden - 1.0) * 0.30) * smoothstep(0.55, 0.74, open + (n - 0.5) * 0.22);
}

// Boots gone into it, at p: how deep (x), and which way the edge of one leans; `much` of the places trodden.
vec3 boots(vec2 p, float much) {
	vec3 o = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		vec2 q = p * 1.62 + float(k) * vec2(3.73, 9.17);
		vec2 c = floor(q);
		vec3 h = h23(c + float(k) * 31.0);
		float a = h.x * 6.2832;
		vec2 d = (fract(q) - 0.5 - (h.yz - 0.5) * 0.34) / 1.62;
		vec2 r = vec2(d.x * cos(a) + d.y * sin(a), d.y * cos(a) - d.x * sin(a));
		float e = min(length(vec2(r.x / 0.066, (r.y - 0.058) / 0.112)), length(vec2(r.x / 0.052, (r.y + 0.118) / 0.052)));
		float on = step(h11(h.y * 71.0 + h.z * 13.0), much);
		o.x = max(o.x, (1.0 - smoothstep(0.70, 1.05, e)) * on);
		o.yz += normalize(d + 1e-4) * smoothstep(0.55, 0.92, e) * (1.0 - smoothstep(1.0, 1.55, e)) * on;
	}
	return o;
}
