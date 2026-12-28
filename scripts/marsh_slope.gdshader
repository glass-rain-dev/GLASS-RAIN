shader_type spatial;
// The mountains either side of the marsh: leaf mould and rock, wood standing on
// them (marsh_art.gd stands the trees themselves), scree and bare faces where
// they are steep. COLOR.r the height it is of its slope, 0 to 1.
#include "causeway.gdshaderinc"
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float far = length(VERTEX);
	vec2 p = world.xz;
	vec4 big = texture(relief, p * 0.011);
	vec4 mid = texture(relief, p * 0.047 + world.y * 0.02);
	vec2 face = vec2(p.x + p.y * 0.6, world.y);
	vec4 crag = texture(relief, face * vec2(0.035, 0.06));
	float lay = texture(grain, vec2(face.x * 0.012, world.y * 0.11 + mid.a * 0.4)).r;
	float steep = smoothstep(0.78, 0.6, way.y + (mid.a - 0.5) * 0.25);
	vec3 mould = mix(vec3(0.03, 0.031, 0.029), vec3(0.075, 0.07, 0.058), mid.a * 0.6 + big.a * 0.4);
	vec3 rock = mix(vec3(0.055, 0.06, 0.066), vec3(0.2, 0.21, 0.22), lay * 0.7 + crag.a * 0.3);
	rock *= 1.0 - 0.32 * (1.0 - smoothstep(0.02, 0.17, texture(relief, face * vec2(0.052, 0.017) + 0.2).b));   // (split, up and down)
	float bare = clamp(steep + smoothstep(0.55, 0.9, COLOR.r + (big.a - 0.5) * 0.5), 0.0, 1.0);
	vec3 col = mix(mould, rock, bare);
	// (near to: leaves lying on it, twigs, the black between)
	float near = 1.0 - smoothstep(14.0, 46.0, far);
	vec3 g = texture(grain, p * 0.9).rgb;
	float leaves = texture(grain, vec2(p.x * 2.1 + p.y * 1.1, p.y * 3.3 - p.x)).r;
	col *= mix(1.0, (0.55 + 0.75 * g.r) * (0.7 + 0.7 * smoothstep(0.3, 0.75, leaves)), near);
	col = mix(col, vec3(0.105, 0.075, 0.05) * (0.6 + 0.8 * leaves), near * (1.0 - bare) * smoothstep(0.5, 0.75, g.r * 0.5 + leaves * 0.5) * 0.7);
	ALBEDO = col * (1.0 - 0.3 * rain);
	ROUGHNESS = 0.95 - 0.3 * rain;
	SPECULAR = 0.25;
	vec2 t = (mid.rg * 2.0 - 1.0) * 1.2 + (texture(relief, p * 0.21).rg * 2.0 - 1.0) * 0.8 * (1.0 - smoothstep(30.0, 90.0, far)) + (texture(relief, p * 0.9).rg * 2.0 - 1.0) * 0.9 * near;
	NORMAL = leant(n, VERTEX, p, -t);
}
