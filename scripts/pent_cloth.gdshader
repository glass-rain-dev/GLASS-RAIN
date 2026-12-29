shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// Curtains (pent_kit.gd `curtain`): heavy stuff hung in folds. UV metres along
// the cloth and down it, UV2.x what it is (0 velvet, 1 silk, 2 a figured
// brocade; 4 more: one blown in and streaming), COLOR its colour, and in alpha
// how freely each place moves.
#include "pent.gdshaderinc"
varying flat vec2 own;
varying vec3 paint;
uniform float blow = 0.0;                // the wind that is let in

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float a = COLOR.a * (0.012 + blow);
	float k = w.x * 0.9 + w.z * 0.9;
	if (UV2.x > 3.5) {
		// (waves of it running down the cloth to its hem)
		float v = COLOR.a;
		VERTEX += NORMAL * v * (0.20 * sin(t * 7.3 - UV.y * 2.1 + UV.x * 0.9) + 0.11 * sin(t * 12.1 - UV.y * 3.7 - UV.x * 1.7) + 0.16 * sin(t * 1.9 + UV2.y * 9.0));
		VERTEX.y += v * v * 0.22 * sin(t * 2.6 + UV2.y * 5.0);
	} else {
		VERTEX += NORMAL * a * (sin(t * 1.1 + k) + 0.5 * sin(t * 2.7 + k * 2.3 + w.y * 1.3));
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = vec2(mod(UV2.x + 0.01, 4.0) - 0.01, UV2.y);
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	int k = int(own.x + 0.5);
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	vec2 p = UV;
	float nap = texture(relief, p * vec2(0.9, 0.22) + own.y).a;
	float g = texture(grain, p * 1.3).g;
	vec3 col = paint * mix(0.70, 1.15, nap) * (0.9 + 0.2 * g);
	float rough = 0.95;
	float spec = 0.06;
	float sheen = 1.5;
	float wrap = 0.35;
	if (k == 1) {
		rough = 0.42 + 0.15 * g;
		spec = 0.35;
		sheen = 0.3;
	} else if (k == 2) {
		vec2 q = p / vec2(0.44, 0.44);
		vec2 id = floor(q);
		vec2 l = fract(q) - 0.5;
		float r = length(l);
		float a = atan(l.y, l.x);
		float leaf = smoothstep(0.02, 0.0, r - 0.30 - 0.10 * cos(a * 8.0)) - smoothstep(0.02, 0.0, r - 0.16 - 0.05 * cos(a * 8.0));
		float fine = 1.0 - smoothstep(0.004, 0.02, fwidth(p.x));
		leaf = mix(0.3, leaf, fine);
		col = mix(col, vec3(0.42, 0.28, 0.10) * (0.7 + 0.5 * nap), leaf * 0.75);
		rough = mix(0.8, 0.45, leaf);
		spec = 0.25;
	}
	// a band of darker stuff at its foot, a line of gold along the top of it
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 amb = round_about(v_world, wn);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = n;
	AO = mix(0.5, 1.0, amb.a);
	AO_LIGHT_AFFECT = 0.25;
	IRRADIANCE = vec4(amb.rgb * (1.0 + sheen * 0.8 * pow(1.0 - nv, 3.0)), 1.0);
	v_soft = vec3(wrap, sheen, 1.0);
}
