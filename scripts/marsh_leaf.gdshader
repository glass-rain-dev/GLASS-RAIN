shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// The cypress's sprays and the moss that hangs off it, both cut out of one
// sheet (marsh_kit.gd `leaf_sheet`). COLOR its colour, COLOR.a how far it swings.
#include "marsh.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying float lum;

void vertex() {
	float g = gust(VERTEX.xz * 0.8 + VERTEX.y * 0.3);
	float ph = VERTEX.x * 1.7 + VERTEX.z * 2.3;
	float push = COLOR.a * (0.04 + 0.95 * wind.z) * (g + 0.12 * sin(TIME * (2.1 + wind.z * 5.0) + ph));
	VERTEX.xz += wind.xy * push;
	VERTEX.y += push * push * 0.25;
	lum = 0.75 + 0.5 * fract(dot(MODEL_MATRIX[3].xz, vec2(0.317, 0.219)));
}

void fragment() {
	vec4 s = texture(sheet, UV);
	float lod = textureQueryLod(sheet, UV).x;
	float hair = 1.0;
	if (UV.x > 0.5) {
		// (the moss up close is threads: each strand split down its length)
		hair = texture(grain, vec2(UV.x * 1.9 + sin(UV.y * 37.0) * 0.004, UV.y * 0.11)).g * 0.7 + texture(grain, vec2(UV.x * 3.7 + 0.3, UV.y * 0.19)).g * 0.3;
		float close = clamp(0.6 - lod, 0.0, 1.0);
		s.a *= mix(1.0, smoothstep(0.3, 0.5, hair), close);
		hair = mix(1.0, 0.45 + 1.1 * hair, close);
	}
	ALPHA = s.a * (1.0 + max(lod, 0.0) * (UV.x > 0.5 ? 0.04 : 0.28));       // (the leaves kept from thinning away; the moss let to)
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 col = COLOR.rgb * COLOR.rgb * s.rgb * 1.5 * lum * hair;
	ALBEDO = col;
	BACKLIGHT = col * 0.5;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
