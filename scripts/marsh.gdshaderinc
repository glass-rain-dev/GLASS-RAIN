// What everything growing or standing in the Causeway's marsh knows of it: the
// marsh seen from over it (marsh_kit.gd `ground`), and the wind.
uniform sampler2D ground : repeat_disable, filter_linear;   // r how far to what stands in the water (to 4 m), g how much sky is over it, b how shallow, a how still
uniform vec4 ground_at = vec4(0.0, 0.0, 1.0, 1.0);          // its corner, its size
uniform vec4 wind = vec4(0.8, 0.6, 0.15, 0.0);              // the way it blows (x, z), how hard (0 to 1)

vec4 marsh_at(vec2 p) {
	return textureLod(ground, (p - ground_at.xy) / ground_at.zw, 0.0);
}

// The gusts crossing it: 0 to 1, long slow fronts with a flutter on them.
float gust(vec2 p) {
	float a = dot(p, wind.xy);
	float s = TIME * (0.7 + 2.4 * wind.z);
	return 0.5 + 0.28 * sin(a * 0.19 - s) + 0.16 * sin(a * 0.43 + p.x * 0.17 - s * 1.7) + 0.06 * sin(a * 1.3 - s * 3.1);
}
