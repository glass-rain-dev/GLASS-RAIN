shader_type spatial;
// The mountains round the Stronghold: forest black at their feet, scree and
// bare ribbed rock up their flanks, the first snow lying along the tops.
#include "causeway.gdshaderinc"
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec2 p = world.xz;
	vec4 big = texture(relief, p * 0.0017);
	vec4 mid = texture(relief, p * 0.0071 + 0.4);
	vec4 low = texture(relief, p * 0.031 + 0.1);
	float h = world.y + (mid.a - 0.5) * 60.0 + (low.a - 0.5) * 24.0;
	float steep = smoothstep(0.80, 0.52, way.y + (low.a - 0.5) * 0.3);
	float tree = texture(grain, p * 0.055).b;
	vec3 wood = mix(vec3(0.012, 0.020, 0.016), vec3(0.040, 0.052, 0.032), smoothstep(0.05, 0.35, tree) * (0.5 + 0.7 * low.a));
	vec3 grass = mix(vec3(0.060, 0.062, 0.032), vec3(0.115, 0.098, 0.052), mid.a);
	vec3 rock = mix(vec3(0.085, 0.086, 0.090), vec3(0.215, 0.205, 0.190), texture(grain, vec2((p.x + p.y) * 0.006, world.y * 0.021 + low.a * 0.3)).r);
	rock *= 1.0 - 0.45 * (1.0 - smoothstep(0.03, 0.2, texture(relief, vec2(p.x + p.y, world.y * 0.6) * 0.011).b));
	vec3 col = mix(wood, grass, smoothstep(70.0, 120.0, h) * (1.0 - steep * 0.5));
	col = mix(col, rock, clamp(steep * smoothstep(-10.0, 60.0, h) + smoothstep(140.0, 210.0, h), 0.0, 1.0));
	float snow = smoothstep(190.0, 265.0, h + (way.y - 0.7) * 110.0) * smoothstep(0.42, 0.66, way.y + (low.a - 0.5) * 0.25);
	col = mix(col, vec3(0.62, 0.66, 0.72), snow);
	ALBEDO = col * (1.0 - 0.25 * rain);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	vec2 t = (mid.rg * 2.0 - 1.0) * 1.1 + (low.rg * 2.0 - 1.0) * 0.8 + (texture(relief, p * 0.0031).rg * 2.0 - 1.0) * 0.9;
	NORMAL = leant(n, VERTEX, p, -t * mix(1.0, 0.45, snow));
}
