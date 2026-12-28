shader_type spatial;
// The cypress's bark: flat strips of fibre a hand wide run into one another,
// split down their length and peeling, and the logs and roots. UV is metres round it and up it; UV2.x how bare it is of bark, UV2.y its
// own chance; COLOR.a how open to the light.
#include "causeway.gdshaderinc"
#include "marsh.gdshaderinc"
varying vec3 world;
varying float shut;
varying float own;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shut = mix(marsh_at(world.xz).g, 1.0, smoothstep(2.0, 6.0, world.y));
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271)));
}

void fragment() {
	vec2 p = UV + own * vec2(3.0, 7.0);
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 26.0, far);
	float close = 1.0 - smoothstep(3.5, 11.0, far);
	vec3 n = normalize(NORMAL);
	float warp = (texture(grain, p * vec2(0.4, 0.09)).r - 0.5) * 0.22;
	vec2 q = vec2(p.x + warp, p.y);
	float ridge = texture(grain, q * vec2(1.15, 0.13)).r;
	float fibre = texture(grain, q * vec2(4.6, 0.33) + 0.3).r;
	// (near to, each strip is threads, frayed and broken off, with finer splits between)
	float thread = texture(grain, q * vec2(13.0, 1.5) + 0.1).r * 0.6 + texture(grain, q * vec2(29.0, 2.6) + 0.5).g * 0.4;
	fibre = mix(fibre, fibre * 0.45 + thread * 0.55, close);
	float split = smoothstep(0.02, 0.13, texture(relief, q * vec2(0.95, 0.12) + 0.6).b);
	split *= mix(1.0, 0.45 + 0.55 * smoothstep(0.015, 0.1 + 0.1 * thread, texture(relief, q * vec2(2.1, 0.34) + 0.15).b), close);
	vec4 b = texture(relief, world.xz * 0.09 + world.y * vec2(0.05, 0.03));
	float hgt = ridge * mix(0.6, 0.34, close) + fibre * mix(0.3, 0.56, close);
	vec3 col = mix(vec3(0.045, 0.042, 0.04), vec3(0.2, 0.188, 0.172), smoothstep(0.3, 0.75, hgt));
	col *= 0.45 + 0.55 * split;
	// (bare: the wood under it, silvered)
	col = mix(col, vec3(0.235, 0.232, 0.222) * (0.6 + 0.7 * fibre), UV2.x * 0.85);
	// lichen on it, pale, in plates
	float lich = smoothstep(0.56, 0.72, b.a * 0.45 + texture(relief, p * 0.31).a * 0.3 + ridge * 0.25) * (1.0 - UV2.x);
	col = mix(col, vec3(0.2, 0.212, 0.205) * (0.5 + 0.7 * fibre) * (0.5 + 0.5 * split), lich * 0.6);
	// the marsh's mark: slime at its line, black where it has stood higher
	float wl = waterline + 0.1 * (ridge - 0.5);
	float flood = 1.0 - smoothstep(wl + 0.55, wl + 1.25 + 0.4 * b.a, world.y);
	float under = 1.0 - smoothstep(wl, wl + 0.18, world.y);
	col = mix(col, col * 0.4 + vec3(0.006, 0.008, 0.007), flood * 0.8);
	col = mix(col, vec3(0.028, 0.034, 0.032), under * 0.8);
	float wet = clamp(under + flood * 0.4 + rain * 0.45, 0.0, 1.0);
	float open = COLOR.a * mix(0.35, 1.0, shut);
	ALBEDO = col * (1.0 - 0.35 * wet) * mix(0.55, 1.0, open);
	ROUGHNESS = mix(0.95, 0.42, wet);
	SPECULAR = 0.35 * open;
	AO = open;
	vec2 t = (texture(relief, q * vec2(0.9, 0.16)).rg * 2.0 - 1.0) * vec2(1.5 - 0.7 * close, 0.35) + (texture(relief, q * vec2(3.4, 0.55)).rg * 2.0 - 1.0) * vec2(0.9, 0.3) * near
		+ (texture(relief, q * vec2(9.0, 1.4)).rg * 2.0 - 1.0) * vec2(0.9, 0.35) * close;
	NORMAL = leant(n, VERTEX, UV, -t * (1.0 - 0.5 * UV2.x) * (1.0 - smoothstep(20.0, 60.0, far)));
}
