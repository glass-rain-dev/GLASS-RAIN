shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The threads the glass in the round hall hangs by, never thinner than a dot of
// the screen, only fainter. INSTANCE_CUSTOM as pent_drop.gdshader's; the thread
// is y 0 at its top to 1 at its foot, that many twelfths of its custom y long.
uniform float sway = 0.012;
uniform float gust = 0.0;
uniform float flash = 0.0;
uniform float left = 1.0;                // what the Bad Man has left of the light
varying float keep;

void vertex() {
	float len = INSTANCE_CUSTOM.y * 12.0;
	float d = -VERTEX.y * len;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = INSTANCE_CUSTOM.z * 40.0;
	float t = TIME;
	vec2 s = vec2(sin(t * 0.9 + ph + o.x * 0.4), cos(t * 0.77 + ph * 1.3 + o.z * 0.4)) * sway * d;
	s += vec2(0.8, 0.35) * gust * d * (0.10 + 0.07 * sin(t * 1.9 + ph * 0.3 + o.x * 0.5) + 0.05 * sin(t * 3.7 + ph));
	vec3 w = o + vec3(s.x, -d, s.y);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	float px = -v.z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);
	float real = 0.0030;
	float half_ = max(real, px * 1.1) * 0.5;
	keep = clamp(real / (px * 1.1), 0.0, 1.0);
	v.x += VERTEX.x * 2.0 * half_;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = vec3(0.34, 0.33, 0.31) * 0.42 + vec3(0.5, 0.65, 1.0) * flash;
	ALBEDO *= left;
	ALPHA = keep * 0.62;
}
