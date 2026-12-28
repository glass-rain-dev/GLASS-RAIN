shader_type spatial;
// The road on it. UV is (across it from its middle, metres along it), so the
// lanes follow it round its bends and down every fallen span. COLOR.r is paint
// laid over it (the arrows), COLOR.g rubber (a skid), COLOR.a its openness.
#include "causeway.gdshaderinc"
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The paint's lines at x across and s along: how much of one is under here.
float lanes(float x, float s) {
	float ax = abs(x);
	float m = max(line(ax - 5.82, 0.15), line(ax - 0.62, 0.12));
	float d = fract(s / 9.0) * 9.0;
	float px = fwidth(s);
	float on = smoothstep(0.0, px + 0.01, d) * (1.0 - smoothstep(3.0, 3.0 + px + 0.01, d));
	return max(m, line(ax - 3.22, 0.13) * on);
}

void fragment() {
	float x = UV.x;
	float s = UV.y;
	float ax = abs(x);
	vec2 p = UV;
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	vec4 big = texture(relief, p * vec2(0.045, 0.031) + 0.13);
	vec4 mid = texture(relief, p * 0.19);
	vec3 g = texture(grain, p * 0.55).rgb;
	vec3 c = texture(grain, p * 2.9 + 0.4).rgb;
	float near = 1.0 - smoothstep(7.0, 22.0, far);
	// the asphalt: stones in tar, each lane laid on its own day
	float lane = floor((x + 6.0) / 2.62);
	float laid = h11(lane + floor(s / 118.0) * 7.0 + 3.0);
	float stone = smoothstep(0.42, 0.62, c.g) * near;
	vec3 col = mix(vec3(0.058, 0.06, 0.063), vec3(0.098, 0.1, 0.102), big.a * 0.75 + laid * 0.45 - 0.1);
	col *= 0.8 + 0.4 * g.r;
	col = mix(col, vec3(0.2, 0.2, 0.195), stone * 0.55 * (0.5 + 0.5 * g.r));
	float rough = 0.86;
	float depth = 0.65;
	// where the wheels ran: rubbed smooth, a little hollow, darker down the middle with what dripped
	float c0 = ax - (ax < 3.22 ? 1.92 : 4.52);
	float rut = exp(-pow((abs(c0) - 0.78) * 3.4, 2.0));
	float oil = exp(-pow(c0 * 2.6, 2.0)) * smoothstep(0.35, 0.75, texture(relief, vec2(x * 0.3, s * 0.035)).a);
	col *= 1.0 - 0.16 * rut - 0.34 * oil;
	rough -= 0.12 * rut + 0.16 * oil;
	depth *= 1.0 - 0.45 * rut;
	// squares of it dug up and filled, sealed round their edges
	vec2 cell = vec2(lane, floor(s / 13.0));
	vec3 h = h23(cell + 5.0);
	vec2 q = vec2((fract((x + 6.0) / 2.62) - 0.5) * 2.62, (fract(s / 13.0) - 0.5) * 13.0);
	vec2 half_size = vec2(mix(0.45, 1.2, h.y), mix(0.5, 3.4, h.z * h.z));
	vec2 e = abs(q - vec2((h.z - 0.5) * 0.5, (h.y - 0.5) * 5.0)) - half_size;
	float inside = max(e.x, e.y) + (g.r - 0.5) * 0.05;
	float filled = step(h.x, 0.3) * (1.0 - smoothstep(-0.01, 0.01, inside));
	float seal = step(h.x, 0.3) * line(inside, 0.05);
	col = mix(col, vec3(0.047, 0.048, 0.05) * (0.8 + 0.5 * c.g), filled * 0.85);
	// cracks: crooked ones across a tired stretch, long ones along a seam, tar poured into some
	float tired = smoothstep(0.5, 0.64, big.a);
	float craze = 1.0 - smoothstep(0.012, 0.046, texture(relief, p * 0.23 + 0.41).b);
	float seam = line(x - 3.22 * sign(x) + (texture(grain, vec2(0.21, s * 0.013)).r - 0.5) * 0.5, 0.02) * smoothstep(0.45, 0.6, texture(grain, vec2(0.7, s * 0.006)).r);
	float iso = texture(relief, p * vec2(0.031, 0.047) + 0.77).a;
	float snake = line((iso - 0.5) * 9.0, 0.09) * smoothstep(0.45, 0.6, texture(grain, p * 0.017 + 0.2).r);
	float crack = max(craze * tired, seam) * (1.0 - filled) * (1.0 - smoothstep(22.0, 44.0, far));
	col *= 1.0 - 0.72 * crack;
	float tar = max(snake, seal);
	col = mix(col, vec3(0.02, 0.021, 0.023), tar * 0.85);
	rough = mix(rough, 0.34, tar);
	// holes in it, down to the stones
	float pit = smoothstep(0.74, 0.77, mid.a * 0.6 + big.a * 0.5 + (g.r - 0.5) * 0.12);
	float stones = min(texture(grain, p * 4.7).b, texture(grain, p * 2.9 + 0.3).b * 1.4);
	col = mix(col, vec3(0.1, 0.096, 0.091) * (0.6 + 0.65 * mix(0.5, smoothstep(0.06, 0.36, stones), near)) * (0.7 + 0.6 * g.r), pit);
	depth += pit * 1.6;
	// the joint over each bent: two steel lips with teeth, a dark gap between
	float j = (fract((s - 6.0) / 24.0 + 0.5) - 0.5) * 24.0;
	float lip = 1.0 - smoothstep(0.13, 0.14, abs(j));
	float u = x * 11.0;
	float teeth = max(line(j + (step(0.5, fract(u)) - 0.5) * 0.09, 0.013), (1.0 - smoothstep(0.035, 0.05, abs(j))) * line((fract(u * 2.0 + 0.5) - 0.5) / 22.0, 0.011));
	col = mix(col, vec3(0.105, 0.088, 0.075) * (0.55 + 0.8 * g.r), lip);
	col = mix(col, vec3(0.008), teeth * lip);
	rough = mix(rough, 0.5, lip);
	// the drains along its edges, a grating each
	vec2 dr = vec2(ax - 6.02, (fract((s - 1.0) / 12.0 + 0.5) - 0.5) * 12.0);
	float grate = (1.0 - smoothstep(0.13, 0.14, abs(dr.x))) * (1.0 - smoothstep(0.24, 0.25, abs(dr.y)));
	col = mix(col, mix(vec3(0.008), vec3(0.15, 0.125, 0.105), step(0.45, fract(dr.y * 18.0))), grate);
	// rubber
	col *= 1.0 - 0.6 * COLOR.g * (0.6 + 0.6 * g.r);
	// the paint, rubbed off where wheels crossed it and where the road has gone
	float pt = max(lanes(x, s), COLOR.r);
	float worn = smoothstep(0.34, 0.56, g.r * 0.5 + c.g * 0.18 + mid.a * 0.42 - rut * 0.08);
	pt *= worn * (1.0 - crack) * (1.0 - pit) * (1.0 - 0.85 * filled) * (1.0 - lip) * (1.0 - tar);
	col = mix(col, vec3(0.52, 0.52, 0.5) * (0.72 + 0.4 * g.r), pt * 0.88);
	rough = mix(rough, 0.6, pt);
	depth *= 1.0 - 0.5 * pt;
	// dirt drifted against the barriers and the median, where nothing drives
	float gut = smoothstep(5.55, 6.25, ax + (g.r - 0.5) * 0.7) + (1.0 - smoothstep(0.35, 0.75, ax + (g.r - 0.5) * 0.4)) * 0.8;
	col = mix(col, mix(vec3(0.075, 0.068, 0.058), vec3(0.15, 0.137, 0.118), c.g), clamp(gut, 0.0, 1.0) * 0.8);
	// and the cypress's needles, come down on it and blown in with the dirt
	float drift = smoothstep(0.45, 0.75, texture(relief, p * vec2(0.37, 0.13) + 0.6).a);
	float blown = clamp(clamp(gut, 0.0, 1.0) * (0.12 + 0.8 * drift) + smoothstep(0.58, 0.85, mid.a) * 0.35 * (1.0 - rut), 0.0, 1.0) * near;
	float needle = smoothstep(0.78 - blown * 0.26, 0.81 - blown * 0.22, texture(grain, vec2(p.x * 3.7 + p.y * 1.9, p.y * 5.1 - p.x * 1.4)).r) * step(0.02, blown);
	col = mix(col, mix(vec3(0.045, 0.032, 0.024), vec3(0.135, 0.09, 0.058), c.r), needle * 0.75);
	// near the water: silt left on it, slime at its edge
	float wl = waterline + 0.25 * (big.a - 0.5);
	float silt = 1.0 - smoothstep(wl + 0.25, wl + 1.7 + big.a, world.y);
	float under = 1.0 - smoothstep(wl + 0.0, wl + 0.35, world.y);
	col = mix(col, mix(vec3(0.075, 0.072, 0.068), vec3(0.14, 0.135, 0.125), g.r), silt * smoothstep(0.3, 0.65, mid.a + silt * 0.35) * 0.8);
	col = mix(col, vec3(0.03, 0.036, 0.037) * (0.7 + 0.7 * g.r), under * 0.8);
	// the water standing on it: in the ruts, along the gutters, in every hollow
	float low = mid.a * 0.38 + big.a * 0.5 + rut * 0.085 + smoothstep(4.9, 6.1, ax) * 0.1 + pit * 0.2;
	float level = 0.62 - 0.2 * rain;
	float flat_road = smoothstep(0.9965, 0.9995, (INV_VIEW_MATRIX * vec4(n, 0.0)).y);
	float pool = smoothstep(level, level + 0.045, low) * mix(0.25, 1.0, flat_road) * (1.0 - 0.7 * gut);
	pool = max(pool, under);
	float damp = clamp(smoothstep(level - 0.24, level, low) * 0.75 + 0.18 + rain * 0.4, 0.0, 1.0);
	col *= 1.0 - 0.42 * damp;
	rough = mix(rough, 0.42, damp * 0.8);
	rough = mix(rough, 0.05, pool);
	col = mix(col, col * 0.35 + vec3(0.004, 0.006, 0.009), pool);
	float open = COLOR.a;
	// (as the marsh's water: METALLIC only for what stands over it to show in it)
	float edge_on = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 5.0);
	ALBEDO = col * mix(0.62, 1.0, open);
	METALLIC = pool * clamp(edge_on * 2.4, 0.0, 1.0) * open;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.35, pool) * open;
	AO = open;
	float fade = 1.0 - smoothstep(16.0, 46.0, far);
	vec2 t = (mid.rg * 2.0 - 1.0) * 0.35 + (texture(relief, p * 1.9).rg * 2.0 - 1.0) * 0.7 * near;
	t = t * depth * fade * (1.0 - pool);
	if (rain > 0.05 && pool > 0.01 && far < 26.0) {
		t += rings(p, rain) * pool * 0.35 * (1.0 - far / 26.0);
	}
	NORMAL = leant(n, VERTEX, p, -t);
}
