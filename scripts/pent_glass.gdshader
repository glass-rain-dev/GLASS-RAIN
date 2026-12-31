shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, fog_disabled;
// Glass. UV2.x 0 the panes all round the place, UV metres across their bay and
// up: what is beyond them is seen through the rain on them, soft in the film of
// it and sharp in each drop and in the track a drop has just run down; and the
// room behind you stands in it. 1 fluted screens; 2 plain clear glass indoors.
#include "pent.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float streaks = 0.0;             // drops running down, 0 to 1
uniform float beads = 0.0;               // drops standing
uniform float lean = 0.0;                // the wind on them
varying flat vec2 own;
varying vec3 paint;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

// Drops that stand on the glass: xy how each leans the sight, z that there is one.
vec3 standing(vec2 p, float size, float much) {
	vec2 q = p / size;
	vec2 id = floor(q);
	vec3 h = h23(id + size * 311.0);
	vec2 c = (h.xy - 0.5) * 0.62;
	vec2 d = fract(q) - 0.5 - c;
	d.x *= 1.0 + 0.25 * sin(h.z * 40.0);
	float r = 0.08 + 0.20 * h.z * h.z;
	float life = fract(h.x * 7.0 + TIME * 0.03 * (0.4 + h.y));
	r *= smoothstep(0.0, 0.25, life) * step(h11(h.z * 57.0 + floor(h.x * 7.0 + TIME * 0.03 * (0.4 + h.y))), much);
	float l = length(d);
	float in_ = 1.0 - smoothstep(r * 0.78, r, l);
	return vec3(d / max(r, 1e-3) * in_, in_);
}

// Drops that run: one to a column's length at a time, sticking and letting go,
// a clear track over each with what it has left behind it.
vec4 running_(vec2 p, float wide, float speed, float much) {
	float x = p.x / wide;
	float i = floor(x);
	float h0 = h11(i * 1.73 + wide * 91.0);
	float tall = wide * 11.0;
	float y = p.y / tall + TIME * speed * (0.55 + 0.9 * h0) + h0 * 17.0;
	float j = floor(y);
	vec3 h = h23(vec2(i, j) + wide * 53.0);
	float wob = sin(p.y * (7.0 + 5.0 * h.x) + h.y * 20.0) * 0.10 + sin(p.y * 23.0 + h.x * 9.0) * 0.03;
	float t = TIME * (0.45 + 0.5 * h.y) + h.z * 6.2832;
	float slip = (sin(t + sin(t + sin(t) * 0.5)) * 0.42);
	vec2 at = vec2((h.x - 0.5) * 0.55 + wob, 0.5 + slip * 0.7);
	vec2 d = vec2(fract(x) - 0.5 - at.x, (fract(y) - at.y) * tall / wide);
	float r = 0.13 + 0.10 * h.z;
	float on = step(h11(h.y * 31.0 + 2.0), much);
	float body = 1.0 - smoothstep(r * 0.75, r, length(d * vec2(1.0, d.y > 0.0 ? 0.62 : 0.95)));
	float len = tall / wide * (0.35 + 0.3 * h.x);
	float up = d.y / len;
	float w = r * 0.62 * (1.0 - 0.5 * clamp(up, 0.0, 1.0));
	float track = (1.0 - smoothstep(w * 0.55, w, abs(d.x))) * smoothstep(0.0, 0.06, up) * (1.0 - smoothstep(0.55, 1.0, up));
	// beads left along it
	float bx = d.x;
	float by = fract(d.y * 1.7) - 0.5;
	float bd = 1.0 - smoothstep(0.05, 0.10, length(vec2(bx, by / 1.7)));
	vec2 n = d / r * body + vec2(d.x / max(w, 1e-3) * track * 0.55, 0.0) + vec2(bx, by / 1.7) / 0.10 * bd * track * 0.7;
	return vec4(n * on, max(body, bd * track) * on, track * on);
}

void fragment() {
	int k = int(own.x + 0.5);
	vec3 n = normalize(NORMAL);
	float far = length(VERTEX);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	vec2 off = vec2(0.0);
	float blur = 0.0;
	float shade = 1.0;
	float rough = 0.03;
	vec3 tint = vec3(0.90, 0.96, 0.95);
	vec3 bump = vec3(0.0);
	if (k == 0) {
		vec2 p = UV + own.y * 37.0;
		p.x += p.y * lean;
		float px = max(fwidth(UV.x), fwidth(UV.y));
		float fine = 1.0 - smoothstep(0.004, 0.018, px);
		float mid = 1.0 - smoothstep(0.010, 0.045, px);
		vec3 a = standing(p, 0.021, beads * 0.75);
		vec3 b = standing(p * 1.0 + 3.7, 0.047, beads * 0.60);
		vec4 c = running_(p, 0.085, 0.10, streaks * 0.9);
		vec4 e = running_(p + 9.1, 0.145, 0.16, streaks * 0.75);
		vec2 lens = a.xy * fine + b.xy * mix(fine, 1.0, 0.3) + c.xy * mid + e.xy * mid;
		float drop = clamp(a.z * fine + b.z * mid + c.z * mid + e.z * mid, 0.0, 1.0);
		float track = clamp(c.w + e.w, 0.0, 1.0) * mid;
		// the sheet of water over it all, wrinkling as it goes down
		vec2 q = vec2(p.x * 0.55, p.y * 0.085 + TIME * 0.055);
		vec4 s1 = texture(relief, q);
		vec4 s2 = texture(relief, vec2(p.x * 1.3 + 0.4, p.y * 0.16 + TIME * 0.13));
		vec2 film = ((s1.rg - 0.5) + (s2.rg - 0.5) * 0.6) * vec2(1.0, 0.35);
		float wet = max(streaks, beads * 0.35);
		off = lens * 0.055 + film * 0.050 * streaks;
		blur = mix(0.0, 2.6, wet) * (1.0 - max(drop, track * 0.85));
		shade = 1.0 - 0.20 * drop * (1.0 - clamp(lens.y * 0.5 + 0.5, 0.0, 1.0));
		bump = vec3(lens * 0.9 + film * 0.12 * streaks, 0.0);
		rough = mix(0.03, 0.10, wet * (1.0 - drop));
	} else if (k == 1) {
		float w = 0.038;
		float f = fract(UV.x / w) - 0.5;
		float px = fwidth(UV.x / w);
		float hold = 1.0 - smoothstep(0.25, 0.8, px);
		off = vec2(f * 0.075 * hold, 0.0) / max(1.0, far * 0.12);
		blur = 2.2 + 1.2 * (1.0 - hold);
		shade = mix(0.80, 0.62 + 0.38 * smoothstep(0.5, 0.2, abs(f)), hold);
		tint = paint;
		bump = vec3(f * 1.5 * hold, 0.0, 0.0);
		rough = 0.10;
	} else {
		tint = paint;
	}
	vec3 vt = normalize(dFdx(VERTEX) * dFdy(UV.y) - dFdy(VERTEX) * dFdx(UV.y));
	vec3 nn = leant(n, VERTEX, UV, bump.xy * 0.8);
	vec2 at = SCREEN_UV + vec2(off.x, off.y) * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, -1.0) * clamp(3.5 / far, 0.12, 1.4);
	vec3 beyond = textureLod(screen, clamp(at, vec2(0.002), vec2(0.998)), blur).rgb;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	NORMAL = nn;
	EMISSION = beyond * tint * shade * (1.0 - fres) + sky_col * flash * 0.5 * clamp(length(bump.xy), 0.0, 1.0) * float(k == 0);
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	v_soft = vec3(0.0, 0.0, 1.0);
	ALPHA = comes(length(VERTEX));      // (in his dark, only what is behind it, which has gone dark already)
}
