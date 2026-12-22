shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

// THE RAIN's flash flood (rain_flood.gd): a sheet lying along its way, -z the
// way it goes, its front at z = 0 and what comes behind it at z > 0. Low wall
// of water first, torn white along its lip, then the run of it.
#include "res://scripts/rain_water.gdshaderinc"
uniform float high = 1.6;
uniform float wide = 8.0;
uniform float grow : hint_range(0, 1) = 0.0;
uniform float gone = 0.0;                     // how far it has come (m), so its noise lies still in the world
varying float depth;
varying vec2 on;

float bump(vec2 p) {
	return textureLod(grain, p, 2.0).r - 0.5;
}

// how high it stands at x across it and d behind its front
float stand(float x, float d) {
	float lip = 1.6 * sin(x * 0.55 + gone * 0.13) + 2.4 * bump(vec2(x * 0.045, gone * 0.012));
	d -= 0.8 + lip * 0.6;
	if (d < 0.0) { return 0.0; }
	float wall = smoothstep(0.0, 1.5, d);
	float back = exp(-max(d - 1.5, 0.0) / 4.6) * 0.78 + 0.22;
	float tail = 1.0 - smoothstep(13.0, 21.0, d);
	float side = 1.0 - smoothstep(wide - 2.6, wide + 0.6, abs(x) + 1.2 * bump(vec2(d * 0.05, x * 0.02 + gone * 0.02)));
	float chop = 1.0 + 0.55 * bump(vec2(x * 0.11, d * 0.07 + gone * 0.05)) + 0.16 * sin(x * 1.9 + d * 1.1 - gone * 0.9);
	return high * wall * back * tail * side * chop * grow;
}

void vertex() {
	float x = VERTEX.x;
	float d = VERTEX.z;
	float h = stand(x, d);
	float e = 0.35;
	NORMAL = normalize(vec3(stand(x - e, d) - stand(x + e, d), 2.0 * e, stand(x, d - e) - stand(x, d + e)));
	// the lip of it leans out over its own foot
	VERTEX.z -= 0.55 * h * smoothstep(3.6, 1.6, d);
	VERTEX.y = h;
	depth = h;
	on = vec2(x, d);
}

void fragment() {
	if (depth < 0.015) { discard; }
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c;
	float r;
	float crest = smoothstep(5.0, 1.2, on.y) * smoothstep(0.25, 0.9, depth / high);
	float streak = texture(grain, vec2(on.x * 0.32, (on.y - gone) * 0.035)).r;
	// (torn the length of its lip, and in long rags of foam lying back from it)
	water_look(vec2(on.x, on.y - gone * 0.35), vec2(0.0, 2.4), VIEW, SCREEN_UV, n, crest * 0.7 + 0.5 * (streak - 0.42), c, r);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	NORMAL = n;
	ROUGHNESS = r;
	SPECULAR = 0.6;
	ALPHA = smoothstep(0.015, 0.2, depth) * clear_of_eye(length(VERTEX));
}
