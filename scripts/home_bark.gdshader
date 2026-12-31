shader_type spatial;
// A spruce's bark: small scales, grey over red-brown, lichen on it, snow driven
// into it on the side the wind came from and banked round its foot. UV metres
// round it and up it.
#include "causeway.gdshaderinc"
#include "home_snow.gdshaderinc"
varying vec3 world;
varying vec3 way;
varying flat float own;
varying flat float laid;                             // (a length of one, on the ground: no snow banked round its foot)

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = h21(floor(MODEL_MATRIX[3].xz * 3.0));
	laid = step(0.001, UV2.y);
}

void fragment() {
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(6.0, 22.0, far);
	vec3 n = normalize(NORMAL);
	vec2 p = UV + own * vec2(3.0, 7.0);
	vec4 b = texture(relief, p * vec2(0.55, 0.16));
	vec2 q = p + (b.rg - 0.5) * 0.09;
	float scale_ = texture(grain, q * vec2(2.6, 1.25)).b;                     // how far in from the edge of a scale
	float rough_ = texture(grain, q * vec2(3.1, 1.1) + 0.4).r;
	float edge = 1.0 - smoothstep(0.02, 0.16, scale_);
	vec3 col = mix(vec3(0.054, 0.043, 0.037), vec3(0.150, 0.128, 0.112), rough_ * 0.6 + b.a * 0.4);
	col = mix(col, vec3(0.118, 0.072, 0.048), smoothstep(0.55, 0.75, texture(relief, p * 0.9 + 0.2).a) * 0.55);
	col *= 1.0 - 0.62 * edge * mix(0.5, 1.0, near);
	float lich = smoothstep(0.58, 0.70, b.a * 0.5 + texture(relief, p * 0.47 + 0.6).a * 0.5);
	col = mix(col, vec3(0.170, 0.185, 0.165) * (0.6 + 0.6 * rough_), lich * 0.5);
	vec2 lean = (texture(relief, q * vec2(1.7, 0.7)).rg * 2.0 - 1.0) * 1.1 + (texture(relief, q * 3.3).rg * 2.0 - 1.0) * 0.6 * near;
	// (the wind's side of it)
	float side = dot(normalize(way.xz + 1e-4), -blown);
	float stuck = smoothstep(0.80, 1.02, side * 0.52 + texture(relief, p * vec2(1.6, 0.42) + 0.1).a * 0.62 + (rough_ - 0.5) * 0.30 + (laden - 1.0) * 0.40);
	float foot = (1.0 - smoothstep(0.02, 0.30 + 0.25 * b.a, UV.y)) * (1.0 - laid);
	float white = clamp(max(stuck, foot) + smoothstep(0.45, 0.75, way.y), 0.0, 1.0) * smoothstep(0.50, 0.75, COLOR.a);
	col = mix(col, snow_plain(b.a * 0.6 + rough_ * 0.4), white);
	ALBEDO = col * mix(0.55, 1.0, COLOR.a);
	ROUGHNESS = mix(0.93, 0.80, white);
	SPECULAR = 0.25;
	AO = COLOR.a;
	NORMAL = leant(n, VERTEX, UV, -lean * (1.0 - 0.8 * white) * (1.0 - smoothstep(16.0, 46.0, far)));
}
