shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled, fog_disabled;
// The water in the Penthouse: UV2.x 0 the pool's, lit from under; 1 the black
// basin's in the round hall, with now and then a drop into it. What is under it
// is seen through it, bent, and less of it the deeper.
#include "pent.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float rough_water = 0.0;         // the gale in at the windows
varying flat vec2 own;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = UV2;
}

float behind(vec2 uv, mat4 inv) {
	float d = textureLod(depth, uv, 0.0).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	float far = length(VERTEX);
	float calm = 1.0 - smoothstep(10.0, 34.0, far);
	vec2 a = texture(relief, p * 0.10 + vec2(t * 0.011, t * 0.007)).rg - 0.5;
	vec2 b = texture(relief, p * 0.23 + vec2(-t * 0.016, t * 0.012) + 0.4).rg - 0.5;
	vec2 c = texture(relief, p * 0.61 + vec2(t * 0.03, -t * 0.022) + 0.7).rg - 0.5;
	vec2 slope;
	if (own.x < 0.5) {
		slope = (a * 0.55 + b * 0.40 + c * 0.16 * calm) * (0.16 + 0.55 * rough_water);
	} else {
		slope = (a + b) * 0.018 + rings(p * 0.9, 0.12) * 0.055 + rings(p * 1.9 + 4.0, 0.05 + 0.4 * rough_water) * 0.03;
	}
	vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (!FRONT_FACING) { wn = -wn; }
	vec3 n = normalize(mat3(VIEW_MATRIX) * wn);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	float z0 = -VERTEX.z;
	float thick = max(behind(SCREEN_UV, INV_PROJECTION_MATRIX) - z0, 0.0);
	vec2 off = slope * vec2(0.55, -0.55) * clamp(thick, 0.0, 1.2) / max(z0, 1.0) * 1.6;
	vec2 uv = clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998));
	float z1 = behind(uv, INV_PROJECTION_MATRIX);
	if (z1 < z0) { uv = SCREEN_UV; z1 = z0 + thick; }
	float deep = (z1 - z0) / max(z0, 0.01) * far;           // how far through the water the look goes
	vec3 under = textureLod(screen, uv, 0.0).rgb;
	vec3 col;
	if (own.x < 0.5) {
		vec3 keep = exp(-deep * vec3(0.62, 0.115, 0.10));
		col = under * keep + vec3(0.012, 0.085, 0.085) * (1.0 - keep) * pool_on * power * 1.6 + vec3(0.002, 0.006, 0.008);
	} else {
		col = under * 0.55 * exp(-deep * 1.2);
	}
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = 0.035;
	NORMAL = n;
	EMISSION = col * (1.0 - fres);
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	v_soft = vec3(0.0, 0.0, 1.0);
	ALPHA = comes(length(VERTEX));      // (in his dark, only what is behind it, which has gone dark already)
}
