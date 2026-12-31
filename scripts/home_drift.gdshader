shader_type spatial;
// Snow with a shape of its own: a pillow on a lorry's bonnet, along a wall's
// head, a drift in a corner. COLOR.a how open to the light.
#include "causeway.gdshaderinc"
#include "home_snow.gdshaderinc"
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float far = length(VERTEX);
	vec3 aw = abs(way);
	vec2 p = aw.y > max(aw.x, aw.z) * 0.8 ? world.xz : (aw.x > aw.z ? world.zy : world.xy);
	Snow s = snow(p, far);
	float under = smoothstep(0.35, -0.35, way.y);
	ALBEDO = s.col * mix(1.0, 0.62, under) * mix(0.5, 1.0, COLOR.a);
	ROUGHNESS = s.rough;
	SPECULAR = s.spec * COLOR.a;
	BACKLIGHT = vec3(0.035, 0.045, 0.060);
	AO = mix(1.0, 0.6, under) * COLOR.a;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = leant(normalize(NORMAL), VERTEX, p, -s.lean * 0.55 * (1.0 - smoothstep(18.0, 60.0, far)));
}
