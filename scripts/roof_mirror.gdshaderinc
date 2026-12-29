// The three billboards seen in what is wet on the roofs. Each is a rectangle in
// the world (its middle, half its width and half its height); a line of sight
// thrown up off a puddle is followed to it and the picture read there, softer
// the rougher the water and the further it goes.
uniform sampler2D board_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D board_b : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D board_c : source_color, filter_linear_mipmap, repeat_disable;
uniform mat3 at_a;      // [middle, half across, half up]
uniform mat3 at_b;
uniform mat3 at_c;
uniform vec3 board_power = vec3(1.0);

float upon(mat3 b, vec3 from, vec3 dir, float soft, out vec2 uv, out float lod) {
	vec3 n = normalize(cross(b[1], b[2]));
	float dn = dot(dir, n);
	uv = vec2(0.5);
	lod = 9.0;
	if (dn > -0.03) { return 0.0; }
	float t = dot(b[0] - from, n) / dn;
	if (t < 0.0) { return 0.0; }
	vec3 h = from + dir * t - b[0];
	vec2 e = vec2(dot(h, b[1]) / dot(b[1], b[1]), dot(h, b[2]) / dot(b[2], b[2]));
	float blur = soft * t;
	vec2 m = blur / vec2(length(b[1]), length(b[2])) + 0.01;
	uv = vec2(e.x, -e.y) * 0.5 + 0.5;
	lod = clamp(log2(max(blur / length(b[1]) * 512.0, 1.0)), 0.0, 9.0);
	vec2 in_ = smoothstep(1.0 + m, 1.0 - m, abs(e));
	return in_.x * in_.y;
}

vec3 mirrored(vec3 from, vec3 dir, float soft, vec3 seen) {
	vec3 sum = vec3(0.0);
	vec2 uv;
	float lod;
	if (seen.x > 0.01) {
		float k = upon(at_a, from, dir, soft, uv, lod);
		if (k > 0.0) { sum += textureLod(board_a, uv, lod).rgb * k * seen.x * board_power.x; }
	}
	if (seen.y > 0.01) {
		float k = upon(at_b, from, dir, soft, uv, lod);
		if (k > 0.0) { sum += textureLod(board_b, uv, lod).rgb * k * seen.y * board_power.y; }
	}
	if (seen.z > 0.01) {
		float k = upon(at_c, from, dir, soft, uv, lod);
		if (k > 0.0) { sum += textureLod(board_c, uv, lod).rgb * k * seen.z * board_power.z; }
	}
	return sum;
}
