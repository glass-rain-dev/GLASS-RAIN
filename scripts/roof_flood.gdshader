shader_type spatial;
render_mode cull_disabled;
// The water standing on the low roofs in the typhoon, a hand deep over the felt.
// The gale runs over it in cat's paws, the rain beats it, and what light there is
// lies in it: the sky's, and the billboards' (roof_mirror.gdshaderinc).
#include "roof.gdshaderinc"
#include "roof_mirror.gdshaderinc"
uniform vec2 wind = vec2(1.0, 0.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	vec2 side = vec2(-wind.y, wind.x);
	vec2 q = vec2(dot(p, wind), dot(p, side));
	float near = 1.0 - smoothstep(12.0, 46.0, far);
	// where the gust is on it, and the chop it raises there
	float paw = smoothstep(0.38, 0.68, texture(relief, vec2(q.x * 0.019 - TIME * 0.060, q.y * 0.036 + 0.7)).a);
	vec2 a = texture(relief, vec2(q.x * 0.33 - TIME * 0.50, q.y * 0.17)).rg - 0.5;
	vec2 b = texture(relief, vec2(q.x * 0.91 - TIME * 0.95, q.y * 0.46 + 0.31)).rg - 0.5;
	vec2 c = texture(relief, vec2(q.x * 0.050 - TIME * 0.050, q.y * 0.066)).rg - 0.5;
	vec2 w = a * mix(0.035, 0.13, paw) + b * mix(0.02, 0.12, paw) * near + c * 0.05;
	vec2 lean = wind * w.x + side * w.y;
	if (far < 34.0) {
		lean += rings(p * 0.62, 0.95) * 0.15 * (1.0 - smoothstep(16.0, 34.0, far));
	}
	vec3 wn = normalize(vec3(-lean.x, 1.0, -lean.y));
	vec3 rd = normalize(world - CAMERA_POSITION_WORLD);
	float face = clamp(-dot(rd, wn), 0.0, 1.0);
	float f = 0.02 + 0.98 * pow(1.0 - face, 5.0);
	vec3 ads = mirrored(world, reflect(rd, wn), 0.022 + 0.03 * paw, vec3(1.0));
	// the felt seen down through it beside you
	float down = (1.0 - f) * (1.0 - smoothstep(3.0, 13.0, far));
	vec3 felt = vec3(0.034, 0.034, 0.036) * (0.45 + texture(relief, p * 0.23 + lean * 0.12).a);
	vec3 col = mix(vec3(0.010, 0.012, 0.015), felt, down);
	ALBEDO = col;
	EMISSION = ads * f;
	ROUGHNESS = 0.045 + 0.08 * paw;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
