shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Tarpaulins, tents, curtains and washing (slum_kit.gd TARP and HANG): thin
// enough for the sun to come through, and never still. INSTANCE_CUSTOM: x its
// own number, y how far it sags in the middle (a tarp) or 0 (hung), z how
// worn, w how free it is to blow about.
#define SHEET
#include "slum.gdshaderinc"
uniform float gale = 0.25;           // how hard it blows (slum.gd, by the storm)
uniform vec3 wind = vec3(0.8, 0.0, 0.3);

// How far off its flat a point of it is, in metres.
float lift(vec2 uv, float t) {
	vec2 at = uv * v_size.xz;
	if (v_own.y > 0.001) {
		// pinned by its corners, slack between them, lifting as the wind gets under it
		float puff = sin(t + at.x * 0.9 + at.y * 0.7) * 0.6 + sin(t * 2.3 + at.x * 2.1 - at.y * 1.7) * 0.3;
		vec2 q = uv * 2.0 - 1.0;
		float edge = 1.0 - q.x * q.x * q.y * q.y;
		float slack = (1.0 - q.x * q.x * 0.75) * (1.0 - q.y * q.y * 0.75) * edge;
		return -v_own.y * slack + puff * gale * v_own.w * 0.3 * slack + (textureLod(grain, uv * 0.35 + v_own.x * 0.37, 2.0).r - 0.5) * 0.12 * edge;
	}
	// hung by its top edge: folds run down it
	float down = uv.y;
	float x = uv.x * v_size.x;
	return (sin(x * 11.0 + v_own.x * 5.0) * 0.022 + sin(x * 4.7 - v_own.x * 3.0) * 0.03 + (textureLod(grain, vec2(uv.x * 0.4 + v_own.x, 0.3), 2.0).r - 0.5) * 0.1) * (0.45 + down)
		+ sin(t + x * 1.3 + down * 2.4) * gale * v_own.w * down * 0.09;
}

void vertex() {
	v_own = INSTANCE_CUSTOM;
	mat3 m = mat3(MODEL_MATRIX);
	v_size = vec3(length(m[0]), length(m[1]), length(m[2]));
	v_paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float t = TIME * (1.4 + gale * 2.6) + v_own.x * 7.3;
	const float e = 0.04;
	float h = lift(UV, t);
	float hx = (lift(UV + vec2(e, 0.0), t) - h) / e;
	float hy = (lift(UV + vec2(0.0, e), t) - h) / e;
	vec3 n;
	if (v_own.y > 0.001) {
		VERTEX.y += h / v_size.y;
		n = normalize(vec3(-hx / v_size.x, 1.0, -hy / v_size.z));
	} else {
		VERTEX.z += h / v_size.z;
		float puff = sin(t) * 0.6 + sin(t * 2.3 + v_own.x) * 0.4;
		vec3 push = vec3(wind.x, 0.0, wind.z) * (0.35 + 0.65 * puff) * gale * v_own.w * UV.y * UV.y * v_size.y * 0.7;
		VERTEX += vec3(dot(push, m[0]) / dot(m[0], m[0]), dot(push, m[1]) / dot(m[1], m[1]), dot(push, m[2]) / dot(m[2], m[2]));
		n = normalize(vec3(-hx / v_size.x, hy / v_size.y, 1.0));
	}
	v_loc = vec3(UV.x * v_size.x, UV.y * (v_own.y > 0.001 ? v_size.z : v_size.y), 0.0);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(n / v_size);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec2 p = v_loc.xy;
	vec2 sz = vec2(v_size.x, v_own.y > 0.001 ? v_size.z : v_size.y);
	vec2 o = vec2(v_own.x * 0.371, v_own.x * 0.713);
	vec3 a = texture(grain, p * 0.13 + o).rgb;
	vec3 b = texture(grain, p * 0.8 + o.yx).rgb;
	float far = length(VERTEX);
	vec3 col = v_paint * (0.88 + 0.16 * a.r);
	// the weave of it, up close
	float near = smoothstep(5.0, 1.5, far);
	col *= 1.0 - near * 0.12 * (0.5 + 0.5 * sin(p.x * 900.0)) * (0.5 + 0.5 * sin(p.y * 900.0));
	// faded evenly, more where it stands up to the sun; dirt in the low of it
	vec3 pale = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), vec3(0.42, 0.42, 0.4), 0.35);
	col = mix(col, pale, v_own.z * (0.22 + 0.22 * smoothstep(0.35, 0.7, a.r)));
	col = mix(col, vec3(0.12, 0.092, 0.065), smoothstep(0.5, 0.8, b.r * 0.55 + a.r * 0.45) * v_own.z * 0.55);
	// a hem
	float hem = min(min(p.x, sz.x - p.x), min(p.y, sz.y - p.y));
	col *= mix(0.72, 1.0, smoothstep(0.012, 0.02, abs(hem - 0.028)));
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 lit = lit_by(v_world, wn);
	vec3 thru = lit_by(v_world, -wn);
	float drip = wet * smoothstep(0.4, 0.85, max(lit.r, thru.r));
	ALBEDO = col * (1.0 - 0.45 * drip);
	ROUGHNESS = mix(0.82, 0.3, drip);
	NORMAL = n;
	AO = max(lit.r, thru.r * 0.6);
	BACKLIGHT = col * 0.75;
	EMISSION = col * (bulb_col * max(lit.g, thru.g * 0.7) * bulbs + tube_col * lit.b);
}
