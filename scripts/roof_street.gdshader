shader_type spatial;
// The streets, sixty metres down in the mist: black tar shining a little, the
// pale of the pavements, what is left of the lamps along them (their pools far
// wider than the lamps), cars left where they stopped. Laid on one flat sheet;
// `lines` are the streets' middles, east-west and north-south, repeated.
uniform float power = 1.0;
uniform float rain = 0.0;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D grain : filter_linear_mipmap;
uniform float waterline = -100.0;
varying vec3 at;

float h21(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 4096);
	uint n = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 16777215u) / 16777215.0;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The lamps along one line of street: `u` along it, `v` off its middle.
vec3 lamps(float u, float v, float key) {
	float c = floor(u / 21.0);
	vec3 sum = vec3(0.0);
	for (float q = -1.0; q <= 1.0; q += 1.0) {
		float i = c + q;
		float h = h21(vec2(i, key));
		if (h < 0.42) { continue; }
		float side = h21(vec2(i, key + 7.0)) < 0.5 ? -1.0 : 1.0;
		vec2 d = vec2(u - (i + 0.5) * 21.0, v - side * 5.4);
		float r2 = dot(d, d);
		vec3 warm = mix(vec3(1.0, 0.47, 0.13), vec3(0.72, 0.86, 1.0), step(0.86, h));
		sum += warm * (0.55 / (1.0 + r2 * 0.055) * exp(-r2 * 0.006) + 7.0 * smoothstep(0.9, 0.3, sqrt(r2)));
	}
	return sum;
}

void fragment() {
	vec2 p = at.xz;
	float g = texture(grain, p * 0.05).r;
	vec3 col = mix(vec3(0.018, 0.019, 0.022), vec3(0.060, 0.060, 0.060), smoothstep(0.4, 0.8, g));
	vec3 glow = vec3(0.0);
	// the block's own streets, then the city's
	vec2 q = vec2(p.x + 22.0, p.y + 28.0);
	vec2 c = floor(q / 44.0 + 0.5);
	vec2 d = q - c * 44.0;
	glow += lamps(p.y, d.x, c.x * 3.0 + 1.0) * step(0.25, h21(vec2(c.x, 3.0)));
	glow += lamps(p.x, d.y, c.y * 3.0 + 200.0) * step(0.25, h21(vec2(c.y, 9.0)));
	// cars left standing
	vec2 e = vec2(p.y, d.x);
	vec2 cc = floor(vec2(e.x / 6.2, 0.0));
	float h = h21(vec2(cc.x, c.x + 60.0));
	vec2 b = abs(vec2(fract(e.x / 6.2) * 6.2 - 3.1, abs(e.y) - 2.7)) - vec2(2.1, 0.85);
	float car = step(max(b.x, b.y), 0.0) * step(0.55, h);
	col = mix(col, mix(vec3(0.05, 0.055, 0.07), vec3(0.17, 0.16, 0.15), fract(h * 13.0)), car);
	ALBEDO = col;
	ROUGHNESS = mix(0.55, 0.22, rain);
	SPECULAR = 0.5;
	EMISSION = glow * power * mix(2.6, 1.1, rain) * (0.7 + 0.5 * g);
}
