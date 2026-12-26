shader_type spatial;
render_mode specular_disabled;
// The slums further off (slum_far.gd): one box is a stack of a dozen shacks,
// each with its own paint, its own window, its own rust. INSTANCE_CUSTOM.w 1: a
// tower, a long way away.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float bulbs = 1.0;
varying flat vec4 v_own;
varying vec3 v_loc;
varying flat vec3 v_size;
varying vec3 v_n;

void vertex() {
	v_own = INSTANCE_CUSTOM;
	v_size = vec3(length(MODEL_MATRIX[0]), length(MODEL_MATRIX[1]), length(MODEL_MATRIX[2]));
	v_loc = (VERTEX + 0.5) * v_size;
	v_n = NORMAL;
	NORMAL = normalize(NORMAL / (v_size * v_size));
}

float h2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	float seed = floor(v_own.x * 97.0) + floor(v_own.y * 89.0) * 101.0;
	vec3 an = abs(v_n);
	float far = length(VERTEX);
	vec3 col;
	vec3 glow = vec3(0.0);
	if (an.y > 0.5) {
		// the roof: sheets of iron, and what holds them down
		vec2 p = v_loc.xz;
		vec2 id = floor(p / vec2(2.9, 2.6));
		float h = h2(id + seed);
		vec3 rust = mix(vec3(0.15, 0.065, 0.03), vec3(0.27, 0.13, 0.06), h2(id + seed + 7.0));
		vec3 zinc = vec3(0.33, 0.335, 0.33) * (0.7 + 0.5 * h2(id + seed + 3.0));
		float r = texture(grain, p * 0.17 + v_own.xy * 5.0).r;
		col = mix(zinc, rust, smoothstep(0.42, 0.6, r * 0.6 + h * 0.4));
		col *= 0.84 + 0.16 * cos(p.x * 60.0) * smoothstep(60.0, 20.0, far);
		vec2 q = fract(p / vec2(1.7, 1.9)) - 0.5;
		col = mix(col, vec3(0.03), step(length(q), 0.16) * step(0.72, h2(floor(p / vec2(1.7, 1.9)) + seed)));
	} else {
		vec2 p = vec2(an.z > 0.5 ? v_loc.x : v_loc.z + 40.0, v_size.y - v_loc.y);
		float wide = an.z > 0.5 ? v_size.x : v_size.z;
		vec2 cell = v_own.w > 0.5 ? vec2(3.4, 3.1) : vec2(max(wide / max(1.0, floor(wide / 2.9)), 2.0), 2.75);
		vec2 id = floor(p / cell);
		vec2 q = fract(p / cell);
		float h = h2(id + seed);
		float g = h2(id + seed + 31.0);
		if (v_own.w > 0.5) {
			col = vec3(0.2, 0.215, 0.24) * (0.8 + 0.3 * v_own.y);
			float pane = step(0.18, q.x) * step(q.x, 0.86) * step(0.25, q.y) * step(q.y, 0.8);
			col = mix(col, vec3(0.075, 0.09, 0.11), pane);
			glow = pane * step(0.93, h) * vec3(1.0, 0.78, 0.5) * 0.7;
		} else {
			vec3 a = vec3(0.17, 0.29, 0.3);
			vec3 b = vec3(0.36, 0.17, 0.1);
			col = mix(a, b, step(0.4, h));
			col = mix(col, vec3(0.42, 0.35, 0.22), step(0.6, h));
			col = mix(col, vec3(0.33, 0.33, 0.3), step(0.74, h));
			col = mix(col, vec3(0.17, 0.13, 0.095), step(0.86, h));
			col *= 0.7 + 0.5 * g;
			float r = texture(grain, vec2(p.x * 0.3, p.y * 0.09) + v_own.xy * 3.0).r * 0.6 + texture(grain, p * 0.16 + h).r * 0.4;
			float run = texture(grain, vec2(p.x * 0.42 + h * 3.0, p.y * 0.035)).r;
			col = mix(col, vec3(0.17, 0.078, 0.04), smoothstep(0.34, 0.8, r * 0.45 + run * 0.55 + 0.1 * (g - 0.5)) * 0.85);
			// ribs or boards
			float near = smoothstep(75.0, 25.0, far);
			col *= 1.0 - near * 0.2 * (h > 0.86 ? step(0.86, fract(p.y * 5.0)) * 2.0 : 0.5 + 0.5 * cos(p.x * 62.0));
			// joints between them, darker under each floor
			col *= 0.55 + 0.45 * smoothstep(0.0, 0.05, q.y) * smoothstep(0.0, 0.025, min(q.x, 1.0 - q.x));
			vec2 w = abs(q - vec2(0.5 + 0.2 * (g - 0.5), 0.46));
			float pane = step(w.x, 0.14 + 0.05 * h) * step(w.y, 0.13 + 0.05 * g) * step(0.3, g);
			float lit = step(0.8, h2(id + seed + 77.0)) * bulbs;
			col = mix(col, vec3(0.022), pane);
			glow = pane * lit * mix(vec3(1.0, 0.56, 0.24), vec3(0.75, 0.86, 1.0), step(0.85, g)) * 1.5;
		}
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 0.95;
}
