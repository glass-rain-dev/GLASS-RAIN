shader_type spatial;
// An icicle.
#include "causeway.gdshaderinc"
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.0);
	float run = texture(grain, vec2(world.x * 9.0 + world.z * 7.0, world.y * 2.0)).r;
	ALBEDO = mix(vec3(0.16, 0.21, 0.26), vec3(0.46, 0.53, 0.60), rim * 0.7 + run * 0.3);
	ROUGHNESS = 0.10 + 0.15 * run;
	SPECULAR = 0.7;
	BACKLIGHT = vec3(0.12, 0.16, 0.20);
}
