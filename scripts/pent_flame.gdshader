shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Flames in the Penthouse, each a card turned to you about its upright. Custom
// data: its own number; 0 a candle's, 1 the hearth's.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
#include "pent_murk.gdshaderinc"
varying flat vec2 own;
varying flat float dim;

void vertex() {
	own = INSTANCE_CUSTOM.xy;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - o;
	dim = comes(length(to));
	to.y = 0.0;
	to = normalize(to + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(to.z, 0.0, -to.x);
	float w = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 p = o + side * VERTEX.x * w + vec3(0.0, VERTEX.y * h, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 u = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME + own.x * 37.0;
	vec3 c;
	if (own.y < 0.5) {
		float sway = (sin(t * 2.3) * 0.5 + sin(t * 5.1 + 1.0) * 0.3 + sin(t * 0.7) * 0.6) * 0.07;
		u.x += sway * u.y * u.y;
		float w = 0.17 * pow(max(sin(3.1416 * pow(clamp(u.y / 0.92, 0.0, 1.0), 0.55)), 0.0), 0.9);
		float in_ = 1.0 - smoothstep(w * 0.45, w + 0.02, abs(u.x));
		in_ *= smoothstep(0.0, 0.05, u.y) * smoothstep(0.95, 0.75, u.y);
		float root = smoothstep(0.25, 0.02, u.y);
		c = mix(vec3(1.0, 0.62, 0.22) * 2.6, vec3(0.16, 0.25, 0.9) * 0.8, root) * in_;
		float r = length((UV - vec2(0.5, 0.55)) * vec2(1.0, 1.0));
		c += vec3(1.0, 0.48, 0.16) * 0.22 * pow(max(1.0 - r * 2.0, 0.0), 2.0) * (0.9 + 0.1 * sin(t * 9.0));
	} else {
		float n = texture(grain, vec2(u.x * 0.55 + own.x * 5.0, u.y * 0.34 - t * 0.42)).r;
		float m = texture(grain, vec2(u.x * 1.2 + own.x * 3.0, u.y * 0.75 - t * 0.78)).g;
		float lick = n * 0.65 + m * 0.35;
		float w = 0.40 * (1.0 - pow(u.y, 1.25)) + (lick - 0.5) * 0.34 * u.y;
		float x = abs(u.x + (n - 0.5) * 0.30 * u.y);
		float in_ = 1.0 - smoothstep(w * 0.35, max(w, 0.01), x);
		in_ *= smoothstep(0.0, 0.10, u.y) * smoothstep(u.y - 0.10, u.y + 0.16, lick * 1.55 - 0.18);
		c = mix(vec3(1.0, 0.20, 0.03), vec3(1.0, 0.66, 0.24), in_ * (1.0 - u.y * 0.7)) * in_ * 1.7;
	}
	ALBEDO = c * dim;
}
