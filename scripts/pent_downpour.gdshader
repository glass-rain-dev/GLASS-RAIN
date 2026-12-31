shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Rain falling past the glass, a sheet of it at each of a few distances out: UV
// in metres across and down. It is seen by what is behind it.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float much = 0.0;
uniform float slant = 0.0;
uniform float fast = 24.0;
uniform float size = 1.0;
uniform float flash = 0.0;
#include "pent_murk.gdshaderinc"
varying float edge;

void vertex() { edge = COLOR.a; }

void fragment() {
	vec2 p = UV / size;
	p.x += p.y * slant;
	float v = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 q = vec2(p.x * (7.0 + 5.0 * float(k)) + float(k) * 13.0, p.y * 0.42 - TIME * fast * 0.42 / size * (1.0 + 0.23 * float(k)));
		float i = floor(q.x);
		float h = fract(sin(i * 12.9898 + float(k) * 7.7) * 43758.5453);
		q.y += h * 91.0;
		float j = floor(q.y);
		float r = fract(sin(i * 78.233 + j * 37.719 + float(k)) * 43758.5453);
		float f = fract(q.y);
		float px = fwidth(q.x);
		float line_ = (1.0 - smoothstep(0.05, 0.16 + px, abs(fract(q.x) - 0.5))) * clamp(0.16 / (0.08 + px), 0.0, 1.0);
		v += line_ * step(r, 0.42) * smoothstep(0.0, 0.25, f) * (1.0 - smoothstep(0.55, 1.0, f));
	}
	float veil = texture(grain, vec2(p.x * 0.011, p.y * 0.006 - TIME * fast * 0.004)).r;
	ALBEDO = vec3(0.34, 0.40, 0.52) * (v * 0.085 + veil * 0.004) * much * (1.0 + flash * 9.0) * edge * comes(length(VERTEX));
}
