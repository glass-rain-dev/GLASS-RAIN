shader_type spatial;
render_mode unshaded, fog_disabled;
// The streets, three hundred metres under the Penthouse: lamps down either side
// of them, traffic in both directions, all of it doubled in the wet, and the
// haze it lights. Laid out as pent_city.gd lays its blocks (`BLOCK`, `WIDE`).
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec2 block = vec2(88.0, 72.0);
uniform vec2 wide = vec2(22.0, 15.0);
uniform float flash = 0.0;
uniform float storm = 0.0;
#include "pent_murk.gdshaderinc"
varying vec3 world;
float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec3 road(float along, float across, float w, float id) {
	float px = fwidth(along) + fwidth(across);
	float in_ = smoothstep(w * 0.5 + px, w * 0.5 - px, abs(across));
	vec3 c = vec3(0.050, 0.030, 0.017) * in_;
	// lamps
	float l = fract(along / 26.0) - 0.5;
	vec2 d = vec2(l * 26.0, abs(across) - w * 0.42);
	c += vec3(1.0, 0.60, 0.26) * exp(-dot(d, d) / (5.0 + px * px)) * 0.9;
	c += vec3(1.0, 0.55, 0.22) * exp(-dot(d, d) / 90.0) * 0.16;
	// cars: four lanes, two each way
	for (int k = 0; k < 4; k++) {
		float lane = (float(k) - 1.5) * w * 0.2;
		float way = k < 2 ? -1.0 : 1.0;
		float t = along * way - TIME * (9.0 + 4.0 * h11(id + float(k))) + h11(id * 3.0 + float(k)) * 900.0;
		float cell = floor(t / 19.0);
		float on = step(h11(cell * 1.31 + id * 7.0 + float(k) * 3.0), 0.52);
		vec2 e = vec2((fract(t / 19.0) - 0.5) * 19.0, across - lane);
		float blob = exp(-(e.x * e.x / (10.0 + px * px) + e.y * e.y / (1.6 + px * px * 0.5)));
		c += (way * sign(dot(vec2(1.0), vec2(1.0))) > 0.0 ? vec3(1.0, 0.92, 0.80) * 0.95 : vec3(1.0, 0.08, 0.04) * 0.75) * blob * on;
	}
	return c;
}

void fragment() {
	float far = length(world - CAMERA_POSITION_WORLD);
	vec2 q = world.xz / block;
	vec2 id = floor(q + 0.5);
	vec2 d = (q - id) * block;
	vec3 c = vec3(0.010, 0.0085, 0.0085);
	c = max(c, road(world.z, d.x, wide.x, id.x));
	c = max(c, road(world.x + 13.0, d.y, wide.y, id.y + 40.0));
	c *= 0.75 + 0.5 * texture(relief, world.xz * 0.004).a;
	float air = 1.0 - exp(-far * 0.0029 * mix(1.0, 2.2, storm));
	c = mix(c, vec3(0.120, 0.066, 0.034) * mix(1.0, 0.72, storm) + vec3(0.42, 0.52, 0.86) * flash * 0.08, air);
	ALBEDO = c * out_there(world, CAMERA_POSITION_WORLD);
}
