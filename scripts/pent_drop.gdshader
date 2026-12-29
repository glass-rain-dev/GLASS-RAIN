shader_type spatial;
render_mode specular_schlick_ggx;
// The glass drops hung in the round hall (pent_rain.gd): each swings a little on
// its own thread (INSTANCE_CUSTOM: its number, how far down the thread it is,
// where across the hall), lights up with the lightning, and shows what is behind
// it upside down.
#include "pent.gdshaderinc"
uniform float sway = 0.012;
uniform float gust = 0.0;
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

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 back = round_about(v_world, normalize(vec3(-wn.x, -wn.y * 1.4, -wn.z)));
	vec4 front = round_about(v_world, wn);
	float core = smoothstep(0.10, 0.75, nv);
	vec3 c = back.rgb * (0.25 + 1.25 * core * core) + front.rgb * 0.12;
	// the rim: dark, but for a thread of light along it
	c *= mix(0.35, 1.0, smoothstep(0.0, 0.35, nv));
	c += (sky_col * 0.10 + vec3(0.30, 0.20, 0.11) * power * 0.35) * smoothstep(0.42, 0.20, nv) * smoothstep(0.02, 0.14, nv);
	c += vec3(0.55, 0.68, 1.0) * flash * (0.30 + 1.4 * pow(core, 3.0) * h11(own * 91.0));
	ALBEDO = vec3(0.012, 0.014, 0.016);
	METALLIC = 0.0;
	ROUGHNESS = 0.045;
	SPECULAR = 0.9;
	EMISSION = c;
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	v_soft = vec3(0.0, 0.0, 1.0);
}
