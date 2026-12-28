shader_type spatial;
// The marsh's mud, where it stands out of the water: its banks, its islands.
// COLOR.r how thick the dead grass lies on it, COLOR.a its openness.
#include "causeway.gdshaderinc"
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 aw = abs(way);
	vec2 p = aw.y > 0.55 ? world.xz : (aw.x > aw.z ? world.zy : world.xy);
	vec4 big = texture(relief, world.xz * 0.043 + world.y * 0.03);
	vec4 mid = texture(relief, p * 0.27);
	vec3 g = texture(grain, p * 0.8).rgb;
	vec3 c = texture(grain, p * 2.7).rgb;
	float near = 1.0 - smoothstep(8.0, 24.0, far);
	vec3 col = mix(vec3(0.052, 0.05, 0.048), vec3(0.125, 0.115, 0.1), g.r * 0.55 + mid.a * 0.45);
	col *= 0.85 + 0.3 * c.g;
	float crack = (1.0 - smoothstep(0.03, 0.1, texture(relief, p * 0.6 + 0.3).b)) * smoothstep(0.45, 0.62, big.a) * near;
	col *= 1.0 - 0.45 * crack;
	// roots and the thatch of last year's reeds
	float straw = texture(grain, vec2(p.x * 0.35 + p.y * 1.9, p.y * 5.3 - p.x * 0.8)).r;
	float cover = smoothstep(0.42, 0.62, COLOR.r + (g.r - 0.5) * 0.7);
	col = mix(col, mix(vec3(0.062, 0.058, 0.045), vec3(0.24, 0.22, 0.165), smoothstep(0.35, 0.8, straw)), cover);
	float wl = waterline + 0.15 * (big.a - 0.5);
	float under = 1.0 - smoothstep(wl, wl + 0.22, world.y);
	float wet = clamp(1.0 - smoothstep(wl + 0.1, wl + 0.8, world.y) + rain * 0.5 + smoothstep(0.5, 0.75, mid.a) * 0.35, 0.0, 1.0) * (1.0 - 0.6 * cover);
	col = mix(col, vec3(0.03, 0.034, 0.034), under * 0.8);
	col *= 1.0 - 0.4 * wet;
	float open = COLOR.a;
	ALBEDO = col * mix(0.6, 1.0, open);
	ROUGHNESS = mix(0.95, 0.24, wet * 0.85);
	SPECULAR = 0.45 * open;
	AO = open;
	vec2 t = (mid.rg * 2.0 - 1.0) * 0.9 + (texture(relief, p * 1.3).rg * 2.0 - 1.0) * 1.1 * near;
	NORMAL = leant(n, VERTEX, p, -t * (1.0 - 0.4 * wet) * (1.0 - smoothstep(20.0, 50.0, far)));
}
