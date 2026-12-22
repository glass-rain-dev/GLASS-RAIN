shader_type spatial;
render_mode cull_back, depth_draw_always, shadows_disabled;

// The sea THE RAIN's arm becomes (rain_claw.gd). One shader for the three parts
// of it: the arm, five ropes of water twisted together along a bent line from
// his wrist (p0, by way of p1) to the palm (p2), drawn in the world; a talon,
// up its own +y and hooked over toward +z, most of all at its end; and the palm
// they grow out of.
#include "res://scripts/rain_water.gdshaderinc"
uniform int part = 0;
uniform vec3 p0;
uniform vec3 p1;
uniform vec3 p2;
uniform vec2 girth = vec2(0.1, 0.95);
uniform float whole : hint_range(0, 1) = 1.0;       // 0: it has all fallen as rain
instance uniform float curl = 0.4;
varying vec2 on;
varying float along;
varying float crest;                                // how far out of the rest of it this is

// how far over a talon has bent, s of the way up it
float hook(float s) {
	return curl * (0.26 * s + 0.74 * s * s * s);
}

void vertex() {
	along = UV.y;
	float a = UV.x * TAU;
	if (part == 0) {
		float u = UV.y;
		vec3 m0 = mix(p0, p1, u);
		vec3 m1 = mix(p1, p2, u);
		vec3 c = mix(m0, m1, u);
		vec3 dir = normalize(m1 - m0 + vec3(0.0001, 0.0, 0.0));
		vec3 side = normalize(cross(dir, abs(dir.y) > 0.96 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(side, dir);
		float len = distance(p0, p2);
		float run = u * len;
		// the ropes of it, and swells of it racing down to the hand
		float r = mix(girth.x, girth.y, pow(u, 0.8));
		float rope = 0.5 + 0.5 * cos(a * 5.0 - run * 1.25 + TIME * 5.0);
		float swell = sin(run * 0.95 - TIME * 21.0);
		r *= 0.74 + 0.36 * sqrt(rope) + 0.16 * swell + 0.05 * sin(a * 9.0 + run * 4.0 - TIME * 31.0);
		vec3 o = side * cos(a) + up * sin(a);
		VERTEX = c + o * r * (0.35 + 0.65 * whole);
		// (leant round each rope, so they stand apart)
		NORMAL = normalize(o + (side * -sin(a) + up * cos(a)) * sin(a * 5.0 - run * 1.25 + TIME * 5.0) * 0.75);
		crest = rope * (0.55 + 0.45 * swell);
		on = vec2(UV.x * 5.0 + run * 0.16, run);
	} else if (part == 1) {
		float u = UV.y;
		vec3 c = vec3(0.0);
		for (int i = 0; i < 10; i++) {
			float th = hook((float(i) + 0.5) * 0.1 * u);
			c += vec3(0.0, cos(th), sin(th)) * u * 0.1;
		}
		float t = hook(u);
		vec3 dir = vec3(0.0, cos(t), sin(t));
		vec3 back = vec3(0.0, -sin(t), cos(t));
		// two knuckles in it, and a point
		float r = 0.098 * pow(1.0 - u, 0.62) + 0.022 * exp(-pow((u - 0.34) * 11.0, 2.0)) + 0.014 * exp(-pow((u - 0.64) * 12.0, 2.0));
		r *= 1.0 + 0.10 * sin(a * 3.0 + u * 12.0 - TIME * 14.0);
		vec3 o = vec3(cos(a) * mix(1.0, 0.55, u), 0.0, 0.0) + back * sin(a) * mix(1.0, 1.25, u);
		VERTEX = c + o * r * (0.3 + 0.7 * whole);
		NORMAL = normalize(o + dir * 0.2);
		crest = smoothstep(0.15, 1.0, -sin(a)) * 0.6 + smoothstep(0.6, 1.0, u) * 0.7;
		on = vec2(UV.x * 1.9, u * 3.0);
	} else {
		VERTEX += NORMAL * 0.05 * (sin(VERTEX.x * 6.0 + TIME * 11.0) + sin(VERTEX.y * 7.0 - TIME * 13.0));
		VERTEX *= 0.3 + 0.7 * whole;
		crest = 0.25 + 0.25 * sin(a * 5.0 + TIME * 6.0);
		on = UV * vec2(4.0, 2.0);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 c;
	float r;
	float torn = texture(grain, on * 0.31 - vec2(0.0, TIME * 1.3)).r;
	if (torn < 1.05 * (1.0 - whole)) { discard; }
	water_look(on, vec2(0.0, 5.0), VIEW, SCREEN_UV, n, 0.12 + crest * 0.42 + 0.6 * (1.0 - whole), c, r);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	NORMAL = n;
	ROUGHNESS = r;
	SPECULAR = 0.7;
	ALPHA = smoothstep(0.3, 0.85, length(VERTEX));       // (its talons stand a metre off your eyes while it has you)
}
