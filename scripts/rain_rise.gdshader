shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

// The rain going up, all over the plaza and all the way to the sky (rain_sky.gd;
// the rain close round you is downpour.gd's). Every drop is drawn from its own
// number and `run`; there is nothing to move but that.
uniform float run = 0.0;
uniform float amount : hint_range(0, 1) = 0.0;
uniform float top = 74.0;

varying float fade;

float h(float n) {
	vec3 q = fract(vec3(n, n + 7.31, n + 19.7) * vec3(0.1031, 0.1130, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	float quick = 0.75 + 0.6 * h(id * 1.7);
	vec3 at = vec3((h(id) - 0.5) * 92.0, fract(h(id * 3.1) + run * quick) * top, (h(id * 5.3) - 0.5) * 84.0);
	vec3 to = CAMERA_POSITION_WORLD - at;
	float far = length(to);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float wide = max(0.013, far * 0.00062);
	float tall = 1.4 + 2.6 * h(id * 9.7);
	VERTEX = at + side * VERTEX.x * wide + vec3(0.0, VERTEX.y * tall, 0.0);
	fade = smoothstep(3.0, 9.0, length(to.xz)) * step(h(id * 11.1), amount) * smoothstep(0.0, 3.0, at.y) * (1.0 - smoothstep(top - 12.0, top, at.y));
}

void fragment() {
	// (held to the quad: under antialiasing the UV of a streak thinner than a pixel
	// runs out past its edge, and what came of it was a black speck)
	float u = clamp(UV.x * 2.0 - 1.0, -1.0, 1.0);
	float v = clamp(UV.y * 2.0 - 1.0, -1.0, 1.0);
	ALBEDO = vec3(0.62, 0.72, 0.86);
	ALPHA = (1.0 - u * u) * (1.0 - v * v) * fade * 0.42;
}
