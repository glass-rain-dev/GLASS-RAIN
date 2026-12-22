shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;

// The veneer of water THE RAIN draws over a hunk of the hospital (wreck.gd): it
// climbs it from the floor (`cover`), holds it, runs down it, and shivers. The
// mesh is the hunk's own shape, rounded, a hand's breadth out from it.
#include "res://scripts/rain_water.gdshaderinc"
uniform float cover : hint_range(0, 1) = 1.0;
uniform vec3 half_size = vec3(1.0);
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	float w = sin(VERTEX.x * 4.1 + TIME * 7.3) + sin(VERTEX.y * 5.7 - TIME * 8.7) + sin(VERTEX.z * 4.9 + TIME * 6.9);
	VERTEX += NORMAL * w * 0.022;
}

void fragment() {
	float a = atan(lp.z / half_size.z, lp.x / half_size.x);
	float edge = lp.y / half_size.y * 0.42 + 0.5 + 0.05 * sin(a * 5.0 + TIME * 4.0) + 0.04 * sin(a * 11.0 - TIME * 6.0);
	float over = cover * 1.25 - edge;
	if (over < 0.0) { discard; }
	vec3 n = NORMAL;
	vec3 c;
	float r;
	// (laid flat on whichever side of it this is, and down its sides: wrapped
	// round it, every streak met in a star underneath)
	vec3 side = abs(ln);
	vec2 p = side.y > max(side.x, side.z) ? lp.xz : vec2(side.x > side.z ? lp.z : lp.x, -lp.y);
	vec2 run = side.y > max(side.x, side.z) ? vec2(0.7, 0.5) : vec2(0.0, 1.9);
	water_look(p, run, VIEW, SCREEN_UV, n, 1.0 - smoothstep(0.0, 0.14, over), c, r);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	NORMAL = n;
	ROUGHNESS = r;
	SPECULAR = 0.8;
	ALPHA = clear_of_eye(length(VERTEX));
}
