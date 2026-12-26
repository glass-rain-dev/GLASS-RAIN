shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
// The shops' glass (slum_row.gd `commit`): years of dust on it, wiped in arcs,
// rained on; clean, it is only what it reflects.
#include "slum.gdshaderinc"

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 a = texture(grain, UV * 0.16).rgb;
	vec3 b = texture(grain, UV * 0.9).rgb;
	float run = texture(grain, vec2(UV.x * 1.3, UV.y * 0.06)).r;
	float dust = smoothstep(0.3, 0.75, a.r * 0.5 + b.r * 0.2 + run * 0.3) * 0.34 + 0.05;
	vec3 lit = lit_by(v_world, n);
	float fr = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = vec3(0.42, 0.39, 0.33);
	ALPHA = clamp(dust + fr * 0.5, 0.0, 0.9);
	ROUGHNESS = mix(0.06, 0.6, dust);
	SPECULAR = 0.6;
	NORMAL = n;
	AO = max(lit.r, 0.2);
	EMISSION = ALBEDO * (bulb_col * lit.g * bulbs + tube_col * lit.b);
}
