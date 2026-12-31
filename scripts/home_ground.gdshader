shader_type spatial;
// The Homestead's ground (home_ground.gdshaderinc).
#include "causeway.gdshaderinc"
#include "home_snow.gdshaderinc"
#include "home_ground.gdshaderinc"
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float far = length(VERTEX);
	vec3 col;
	float rough;
	float spec;
	vec2 lean;
	underfoot(world.xz, world.y, way.y, far, col, rough, spec, lean);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = leant(normalize(NORMAL), VERTEX, world.xz, -lean * (1.0 - smoothstep(26.0, 95.0, far)) * 0.62);
}
