shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, fog_disabled;
// Smoke standing over the city a long way off: a column that has been going up
// all night, leaning with what wind there is, lit along the side toward the
// dawn. A sheet turned to face you about the upright. UV.y is down it.
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec3 shade : source_color = vec3(0.10, 0.125, 0.18);
uniform vec3 lit : source_color = vec3(0.62, 0.36, 0.27);
uniform float lit_side = 1.0;
uniform float thick = 0.8;
uniform float own = 0.0;
uniform float lean = 0.35;

void vertex() {
	vec3 mid = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - mid;
	vec3 z = normalize(vec3(to.x, 0.0, to.z));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	float up = 1.0 - UV.y;
	vec3 w = mid + x * (VERTEX.x + lean * up * up * 60.0) + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}

void fragment() {
	float up = 1.0 - UV.y;
	float wide = mix(0.09, 0.44, pow(up, 0.75));
	float x = (UV.x - 0.5);
	vec2 q = vec2(x * 1.1 / (0.35 + up), UV.y * 1.25);
	float t = TIME * 0.006;
	vec2 warp = textureLod(relief, q * 0.30 + vec2(own, t), 3.0).rg - 0.5;
	float n = textureLod(relief, q * 0.42 + warp * 0.30 + vec2(own * 3.0, t * 1.6), 2.0).a * 0.62 + textureLod(relief, q * 1.05 + warp * 0.55 + vec2(own, t * 2.6), 2.0).a * 0.38;
	n = smoothstep(0.22, 0.78, n);
	float edge = 1.0 - abs(x) / wide;
	float body = smoothstep(0.0, 0.85, edge * 1.25 + (n - 0.6) * 0.9);
	float a = body * smoothstep(0.0, 0.10, up) * (1.0 - smoothstep(0.45, 1.0, up)) * (0.45 + 0.65 * n);
	float side = clamp(x / wide * lit_side * 0.55 + 0.35 + (n - 0.5) * 0.7, 0.0, 1.0);
	ALBEDO = mix(shade, lit, side * side * (0.35 + 0.65 * up));
	ALPHA = clamp(a * thick, 0.0, 1.0) * smoothstep(0.5, 0.40, abs(x));
}
