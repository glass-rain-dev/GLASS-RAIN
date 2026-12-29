shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// The plants (pent_kit.gd `blade`): UV metres across a leaf from its midrib and
// up it; UV2.x 0 a whole leaf, 1 a palm's fingers, 2 a dead one; COLOR its
// green, and in alpha how freely it moves.
#include "pent.gdshaderinc"
varying flat vec2 own;
varying vec3 paint;
uniform float blow = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = COLOR.a * (0.006 + blow * 0.7);
	VERTEX += vec3(sin(TIME * 1.3 + w.z * 2.0 + UV2.y * 9.0), 0.4 * sin(TIME * 1.9 + w.x * 3.0), cos(TIME * 1.1 + w.x * 2.0)) * a;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	int k = int(own.x + 0.5);
	vec3 n = normalize(NORMAL);
	float rib = 1.0 - smoothstep(0.002, 0.007, abs(UV.x));
	float vein_ = abs(fract((UV.y - abs(UV.x) * 0.9) * 26.0) - 0.5);
	float g = texture(grain, UV * 2.0 + own.y).r;
	vec3 col = paint * (0.75 + 0.5 * g) * (0.88 + 0.24 * smoothstep(0.1, 0.3, vein_));
	col = mix(col, paint * 1.6 + vec3(0.02, 0.03, 0.0), rib * 0.5);
	if (k == 2) { col = mix(col, vec3(0.10, 0.065, 0.03), 0.85); }
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 amb = round_about(v_world, wn);
	vec4 back = round_about(v_world, -wn);
	ALBEDO = col;
	ROUGHNESS = 0.34 + 0.2 * g;
	SPECULAR = 0.45;
	NORMAL = n;
	AO = mix(0.5, 1.0, amb.a);
	IRRADIANCE = vec4(amb.rgb * 0.8 + back.rgb * vec3(0.35, 0.42, 0.12), 1.0);
	v_soft = vec3(0.30, 0.1, 1.0);
}
