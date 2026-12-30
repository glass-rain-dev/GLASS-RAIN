shader_type spatial;
render_mode specular_schlick_ggx;
// The glass drops hung in the round hall (pent_rain.gd): each swings a little on
// its own thread (INSTANCE_CUSTOM: its number, how far down the thread it is,
// where across the hall), lights up with the lightning, and shows what is behind
// it upside down: not the screen's own picture of it, which would keep the drops
// out of every reflection, but the hall as it is known to be (`hall`).
#include "pent.gdshaderinc"
uniform float sway = 0.012;
uniform float gust = 0.0;
uniform float lit = 1.0;             // how many of the lamps round the wall are
varying flat float own;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float t = TIME;
	float len = INSTANCE_CUSTOM.y * 12.0;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = INSTANCE_CUSTOM.z * 40.0;
	vec2 s = vec2(sin(t * 0.9 + ph + o.x * 0.4), cos(t * 0.77 + ph * 1.3 + o.z * 0.4)) * sway * len;
	s += vec2(0.8, 0.35) * gust * len * (0.10 + 0.07 * sin(t * 1.9 + ph * 0.3 + o.x * 0.5) + 0.05 * sin(t * 3.7 + ph));
	w.xz += s;
	w.y += dot(s, s) / max(len, 0.5) * 0.5;
	v_world = w.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
}

// What there is to see from `w` looking along `d`, in the round hall: its black
// floor, its green walls and the lamps on them, the white drum over them, the
// gold steps, and the night through the lantern.
vec3 hall(vec3 w, vec3 d) {
	float a = max(dot(d.xz, d.xz), 1e-4);
	float b = dot(w.xz, d.xz);
	float s = (-b + sqrt(max(b * b - a * (dot(w.xz, w.xz) - 73.9), 0.0))) / a;
	vec3 h = w + d * s;
	if (h.y < 0.0) {
		return vec3(0.010, 0.010, 0.012);
	}
	if (h.y > 9.8) {
		vec2 q = w.xz + d.xz * (10.4 - w.y) / max(d.y, 0.01);
		return dot(q, q) < 32.5 ? sky_col * (0.10 + 2.0 * flash) : vec3(0.42, 0.31, 0.17) * (0.12 + 0.55 * power);
	}
	vec3 face = normalize(vec3(-h.x, 0.0, -h.z));
	vec3 l = round_about(vec3(h.x * 0.94, h.y, h.z * 0.94), face).rgb;
	float t = atan(h.z, h.x);
	if (h.y > 5.4) {
		float x = (h.y - 5.4) / 0.95;
		return vec3(0.80, 0.74, 0.64) * (l + vec3(1.0, 0.70, 0.42) * 0.55 * power / (1.0 + x * x * 0.8 + x * 0.5)) * (0.72 + 0.28 * cos(t * 96.0));
	}
	if (h.y > 4.7) {
		return vec3(0.008);
	}
	float q = abs(mod(t + 0.785398, 1.570796) - 0.785398);
	vec3 c = q < 0.40 ? vec3(0.20, 0.13, 0.08) * power * lit : vec3(0.03, 0.11, 0.07) * l * 2.0;
	float leaf = (q - 0.541) / 0.034;
	return c + vec3(1.0, 0.80, 0.56) * 2.6 * power * lit * exp(-leaf * leaf) * smoothstep(2.1, 2.4, h.y) * (1.0 - smoothstep(3.0, 3.3, h.y));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 go = -normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float edge = 1.0 - nv;
	// through it, turned over; off the front of it, a little, and all of it at the rim
	vec3 c = hall(v_world, normalize(go * 0.45 - wn * 0.9)) * mix(0.30, 1.0, smoothstep(0.04, 0.42, nv));
	c = mix(c * vec3(0.94, 0.98, 1.0), hall(v_world, reflect(go, wn)), 0.04 + 0.96 * edge * edge * edge * edge * edge);
	c += vec3(0.55, 0.68, 1.0) * flash * (0.10 + 0.9 * nv * nv * nv * h11(own * 91.0));
	ALBEDO = vec3(0.012, 0.014, 0.016);
	METALLIC = 0.0;
	ROUGHNESS = 0.045;
	SPECULAR = 0.9;
	EMISSION = c;
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	v_soft = vec3(0.0, 0.0, 1.0);
}
