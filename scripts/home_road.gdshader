shader_type spatial;
// The Homestead's road, wheel ruts and all (home_land.gd `_track`): UV where it
// is (the world's x) and metres across it from its middle, COLOR.r how far a rut has gone down
// (0.5 level). Mud and slush between the banks, skinned with ice where water has
// stood in the ruts, the snow that has come down since lying on what is not
// driven on; the banks dirty with what was thrown up on them.
#include "causeway.gdshaderinc"
#include "home_snow.gdshaderinc"
#include "home_ground.gdshaderinc"
uniform float head_x = -84.5;                   // west of this nothing has been along it
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 28.0, far);
	vec3 n = normalize(NORMAL);
	vec4 low = texture(relief, p * 0.37 + 0.2);
	vec4 mid = texture(relief, p * 0.083 + 0.3);
	vec3 g = texture(grain, p * 0.57).rgb;
	vec3 f = texture(grain, p * 2.1).rgb;
	float a = abs(UV.y);
	float down = (0.5 - COLOR.r) * 0.6;                // metres under the bed
	Snow s = snow(p, far);
	float head = smoothstep(head_x - 1.0, head_x + 5.0, UV.x + (mid.a - 0.5) * 5.0);
	float hgt = g.r * 0.45 + low.a * 0.55;
	float wear = (1.0 - smoothstep(3.1, 4.7, a + (mid.a - 0.5) * 1.9)) * head;
	float rut = smoothstep(0.015, 0.075, down);
	// what has come down since they stopped: on the crown, and along the edges
	float drawn = texture(relief, vec2(UV.x * 0.045, UV.y * 0.36) + 0.3).a * 0.5 + texture(relief, vec2(UV.x * 0.16, UV.y * 0.83) + 0.7).a * 0.5;     // (dragged along it by the wheels)
	float crown = exp(-a * a * 2.2) + smoothstep(3.2, 4.2, a);
	float lain = smoothstep(0.54, 0.72, drawn * 0.72 + low.a * 0.18 + crown * 0.12 - rut * 0.20 + (laden - 1.0) * 0.55);
	float mud = clamp(max(wear * (1.0 - 0.86 * lain), rut * head * (1.0 - 0.8 * clamp(laden - 1.0, 0.0, 1.0))), 0.0, 1.0);
	mud = smoothstep(0.22, 0.60, mud + (hgt - 0.5) * 0.40);
	vec3 earth = mix(vec3(0.070, 0.050, 0.034), vec3(0.205, 0.158, 0.110), hgt) * (0.78 + 0.44 * f.g);
	float stone = smoothstep(0.12, 0.24, f.b) * step(0.80, h21(floor(p * 3.3)));
	earth = mix(earth, vec3(0.17, 0.165, 0.16) * (0.7 + 0.5 * f.r), stone * 0.6 * near);
	float slush = smoothstep(0.52, 0.72, low.a * 0.7 + f.r * 0.3 + (1.0 - wear) * 0.25);
	earth = mix(earth, vec3(0.27, 0.262, 0.255) * (0.75 + 0.4 * f.g), slush * 0.50);
	// the banks: snow with the road in it
	float thrown = smoothstep(2.6, 4.4, a) * (1.0 - smoothstep(5.4, 7.4, a + (low.a - 0.5) * 1.6)) * head;
	vec3 white = mix(s.col, vec3(0.235, 0.205, 0.170) * (0.7 + 0.7 * f.r), thrown * smoothstep(0.42, 0.66, g.r * 0.6 + low.a * 0.4) * 0.72);
	white = mix(white, vec3(0.36, 0.345, 0.33) * (0.75 + 0.5 * low.a), clamp(thrown * 0.45 + wear * 0.70, 0.0, 1.0));
	vec3 col = mix(white, earth, mud);
	float rough = mix(s.rough, 0.62, mud);
	vec2 lean = mix(s.lean, (low.rg * 2.0 - 1.0) * 1.4 + (texture(relief, p * 1.3).rg * 2.0 - 1.0) * 0.9 * near, max(mud, thrown * 0.6));
	// the bottoms of the ruts: ice over brown water, broken where a wheel has been through it since
	float ice = smoothstep(0.055, 0.105, down + (mid.a - 0.55) * 0.10) * smoothstep(0.93, 0.985, way.y) * head * step(laden, 1.3);
	float broke = 1.0 - smoothstep(0.015, 0.06, texture(relief, p * 0.55 + 0.4).b);
	col = mix(col, mix(vec3(0.030, 0.028, 0.026), vec3(0.17, 0.18, 0.19), broke * 0.7), ice * 0.9);
	rough = mix(rough, 0.05 + 0.4 * broke, ice);
	lean *= 1.0 - 0.94 * ice;
	float damp = mud * (1.0 - ice) * smoothstep(0.0, 0.05, down + 0.01);
	col *= 1.0 - 0.30 * damp;
	rough = mix(rough, 0.34, damp * 0.7);
	float shiny = mix(s.spec, 0.5, max(ice, damp));
	// its banks run out into the snow beside it
	float edge = smoothstep(4.9, 6.3, a + (low.a - 0.5) * 1.6);
	if (edge > 0.0) {
		vec3 c2;
		float r2;
		float s2;
		vec2 l2;
		underfoot(p, world.y, way.y, far, c2, r2, s2, l2);
		col = mix(col, c2, edge);
		rough = mix(rough, r2, edge);
		shiny = mix(shiny, s2, edge);
		lean = mix(lean, l2, edge);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = shiny;
	AO = 1.0 - 0.45 * rut;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = leant(n, VERTEX, p, -lean * (1.0 - smoothstep(24.0, 80.0, far)) * 0.62);
}
