shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D base : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color;
uniform float metal;
uniform float matte;
uniform float grain;
uniform float tooth;
uniform bool timber;
uniform bool ferrous;
varying vec3 p;
varying vec3 object_n;
#include "res://scripts/rifle_aperture.gdshaderinc"

void vertex() {
	p = VERTEX;
	object_n = NORMAL;
	if (ocular.y > 0.0) {
		eye = inverse(MODELVIEW_MATRIX)[3].xyz;
	}
}

vec3 wear_at(vec3 at, vec3 weights) {
	return texture(patina, at.zy).rgb * weights.x
		+ texture(patina, at.zx).rgb * weights.y
		+ texture(patina, at.xy).rgb * weights.z;
}

void fragment() {
	if (through_prism(p)) {
		discard;
	}
	vec3 w = pow(abs(object_n), vec3(5.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	vec3 coord = p * grain * (ferrous ? 0.23 : 0.76);
	vec3 dye = pigment.rgb * (texture(base, coord.zy).rgb * w.x
		+ texture(base, coord.zx).rgb * w.y + texture(base, coord.xy).rgb * w.z);
	float rough = texture(gloss, coord.zy).r * w.x
		+ texture(gloss, coord.zx).r * w.y + texture(gloss, coord.xy).r * w.z;
	vec3 rub = wear_at(p * 4.2, w);
	float oil = smoothstep(0.23, 0.79, rub.r);
	float exposed = 0.0;
	float strength = 0.25;

	if (ferrous) {
		// A subdued blue-black oxide. Let grazing highlights from the scene
		// describe the steel. Longitudinal grain breaks up the reflection.
		vec3 fine = wear_at(p * vec3(33.0, 33.0, 1.8), w);
		float brush = fine.g - 0.5;
		float value = dot(dye, vec3(0.24, 0.68, 0.08));
		float ridge = UV2.x * smoothstep(0.38, 0.78, rub.r + 0.12 * brush);
		float scratches = (rub.b + fine.b * 0.21) * (0.15 + 0.31 * ridge);
		exposed = clamp(0.39 * ridge + scratches, 0.0, 0.64);
		dye = vec3(0.94, 0.985, 1.055) * (value * 1.52 + 0.007);
		dye *= 0.90 + 0.16 * oil + 0.09 * rub.g + 0.15 * brush;
		dye = mix(dye, vec3(0.235, 0.25, 0.26), exposed);
		dye *= UV2.y > 0.0 ? UV2.y : 1.0;
		METALLIC = clamp(0.35 + 0.54 * metal + 0.19 * exposed, 0.0, 0.91);
		ROUGHNESS = clamp(matte * rough + 0.115 - 0.085 * oil + 0.095 * brush - 0.19 * exposed, 0.26, 0.68);
	} else if (timber) {
		// Dark oil-finished walnut. Grain follows the local length of each form.
		vec3 wood = UV2.y < 0.5 ? p.xzy : p;
		vec2 uv = vec2(wood.x + wood.y * 0.67, wood.z);
		float warp = texture(patina, uv * vec2(2.9, 2.1)).r;
		vec2 q = vec2(uv.x + 0.012 * warp + 0.005 * sin(uv.y * 36.0), uv.y);
		float curl = texture(patina, q * vec2(17.0, 1.3)).r;
		float pores = texture(patina, q * vec2(5.2, 0.45)).g;
		vec3 heart = mix(vec3(0.044, 0.015, 0.006), vec3(0.192, 0.074, 0.026), smoothstep(0.16, 0.85, curl));
		dye = mix(dye, heart, 0.84) * (0.78 + 0.42 * pores);
		METALLIC = 0.0;
		ROUGHNESS = 0.48 + 0.12 * pores - 0.06 * oil;
		strength = 0.056;
	} else {
		// Fabric, rubber and the remaining original small coloured details.
		dye *= 0.91 + 0.14 * oil + 0.09 * rub.g;
		METALLIC = metal;
		ROUGHNESS = clamp(matte * mix(0.85, 1.10, rough) + 0.045 - 0.04 * oil, 0.28, 0.98);
	}
	ALBEDO = dye;
	vec2 nx = texture(relief, coord.zy).rg * 2.0 - 1.0;
	vec2 ny = texture(relief, coord.zx).rg * 2.0 - 1.0;
	vec2 nz = texture(relief, coord.xy).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.y, 0.0, ny.x) * w.y + vec3(nz, 0.0) * w.z;
	vec3 local = object_n + bump * tooth * strength;
	NORMAL = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local);
	// Interiors without a sky have almost no specular environment. Blend in
	// a dim reflection, broadest on the upper planes, through the steel BRDF.
	vec3 reflected = reflect(-VIEW, NORMAL);
	float bounce = smoothstep(-0.58, 0.82, dot(reflected, vec3(-0.49, 0.82, -0.28)));
	RADIANCE = vec4(vec3(0.48, 0.53, 0.62) * (0.35 + 0.65 * bounce), ferrous ? 0.22 : 0.0);
}
