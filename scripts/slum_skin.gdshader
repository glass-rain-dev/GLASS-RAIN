shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Behind the boards and the iron (slum.gd `_quad`): the dark of a shack through
// the cracks, or the cut side of the hill.
#include "slum.gdshaderinc"
uniform float earth = 0.0;       // 1 the cut bank, 0.5 the underside of a floor, 0 what shows between boards
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = NORMAL;
}

void fragment() {
	vec3 an = abs(v_n);
	vec2 p = an.y > max(an.x, an.z) ? v_world.xz : (an.x > an.z ? v_world.zy : v_world.xy);
	vec3 n = normalize(NORMAL);
	vec3 lit = lit_by(v_world, v_n);
	vec3 a = texture(grain, p * 0.3).rgb;
	vec3 b = texture(grain, p * 1.4).rgb;
	if (earth > 0.5) {
		vec3 col = mix(vec3(0.115, 0.075, 0.045), vec3(0.2, 0.135, 0.085), a.r) * (0.7 + 0.6 * b.g);
		float stone = smoothstep(0.36, 0.5, texture(grain, p * 0.55).b) * smoothstep(0.42, 0.6, a.b);
		ALBEDO = mix(col, vec3(0.2, 0.185, 0.165) * (0.6 + 0.7 * b.r), stone);
		vec2 e = slope(p, 0.9, 0.0) * 0.03 + slope(p, 2.6, 1.0) * 0.004;
		vec3 t = normalize(cross(n, vec3(0.0, 1.0, 0.02)));
		NORMAL = normalize(n - t * e.x - cross(t, n) * e.y);
	} else if (earth > 0.25) {
		// boards laid side by side, a hand and a half to each, no two alike
		vec2 q = p * vec2(1.0, 5.2);
		float id = floor(q.y);
		float h = fract(sin(id * 91.7 + floor(q.x * 0.31 + fract(sin(id * 13.1) * 71.3)) * 17.3) * 437.5);
		float across = abs(fract(q.y) - 0.5);
		float streak = texture(grain, vec2(p.x * 0.12 + h * 7.0, p.y * 1.9)).r;
		vec3 col = mix(vec3(0.1, 0.068, 0.042), vec3(0.235, 0.18, 0.125), streak) * (0.62 + 0.7 * h) * (0.8 + 0.35 * b.g);
		col = mix(col, vec3(0.16, 0.2, 0.21), step(0.86, h) * 0.6);
		col *= 1.0 - 0.75 * smoothstep(0.44, 0.49, across);
		col *= 1.0 - 0.4 * smoothstep(0.52, 0.72, a.r);
		ALBEDO = col;
	} else {
		ALBEDO = vec3(0.05, 0.04, 0.031) * (0.6 + 0.8 * a.r);
	}
	ROUGHNESS = 0.97;
	AO = lit.r;
	EMISSION = ALBEDO * (bulb_col * lit.g * bulbs + tube_col * lit.b);
}
