shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

// A torn sheet of water thrown off something (rain_fx.gd), one to a particle:
// drawn out the way it is going (the particle's own y), turned to you about
// that, and coming to pieces as its colour fades.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 seed;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 way = MODEL_MATRIX[1].xyz;
	float s = max(length(way), 0.0001);
	way /= s;
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - c) + vec3(0.0001, 0.0, 0.0));
	VERTEX = c + (side * (UV.x - 0.5) * 0.8 + way * (0.5 - UV.y) * 1.25) * s;
	seed = fract(vec2(float(INSTANCE_ID) * 0.618, float(INSTANCE_ID) * 0.377));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// (a ragged leading edge, a long tail behind it)
	float body = 1.0 - dot(p * vec2(1.0, p.y > 0.0 ? 0.95 : 1.15), p * vec2(1.0, p.y > 0.0 ? 0.95 : 1.15));
	vec2 q = vec2(p.x * 0.30, p.y * 0.085) + seed;
	float h = texture(grain, q).r * 0.55 + texture(grain, q * 3.3).r * 0.45;
	float fine = texture(grain, q * 8.0).g;
	float k = body * 0.95 + (h - 0.5) * 3.2 + (fine - 0.5) * 0.7 - 0.42 - (1.0 - COLOR.a) * 1.35;
	if (k < 0.0) { discard; }
	ALBEDO = COLOR.rgb * (0.62 + 0.75 * h);
	ALPHA = smoothstep(0.0, 1.15, k) * 0.62 * smoothstep(0.4, 1.6, length(VERTEX));
}
