shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_opaque;
// Paper and paint in the slums (slum_signs.gd): a piece of the one sheet they
// were all painted on, as the sun, the rain and people picking at it have left
// it. COLOR: r how faded, g how torn, b how bright it shines (x10), a its own
// number. UV2: metres from its top left corner.
#include "slum.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 v_c;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = NORMAL;
	v_c = COLOR;
}

void fragment() {
	vec4 t = texture(sheet, UV);
	float shine = v_c.b * 10.0;
	vec2 p = UV2 + v_c.a * 7.3;
	vec3 a = texture(grain, p * 0.12).rgb;
	vec3 b = texture(grain, p * 0.7).rgb;
	vec3 c = texture(grain, p * 3.1).rgb;
	// torn: from the edges in, and in strips down it
	float strip = texture(grain, vec2(p.x * 0.35, p.y * 0.07)).r;
	float gone = a.r * 0.4 + b.r * 0.25 + strip * 0.35;
	float keep = smoothstep(0.0, 0.02, (1.02 - 0.62 * v_c.g) - gone - 0.02);
	if (shine < 0.05 && keep < 0.5) {
		discard;
	}
	if (t.a < (shine > 0.05 ? 0.02 : 0.4)) {
		discard;
	}
	vec3 col = t.rgb;
	// the reds go first, then everything goes to the colour of old paper
	float fade = clamp(v_c.r * (0.75 + 0.5 * a.g), 0.0, 1.0);
	float grey = dot(col, vec3(0.25, 0.6, 0.15));
	vec3 pale = mix(vec3(grey) * vec3(0.92, 1.0, 1.04), vec3(0.6, 0.58, 0.52), 0.42);
	col = mix(col, mix(col * vec3(0.9, 1.0, 1.0), pale, 0.8), fade);
	// damp, dust, and where the glue has let go
	float edge = smoothstep(0.05, 0.0, (1.02 - 0.62 * v_c.g) - gone - 0.02);
	col = mix(col, vec3(0.55, 0.52, 0.45), edge * v_c.g * 0.8);
	float run = smoothstep(0.52, 0.72, texture(grain, vec2(p.x * 0.9, 0.4)).r) * smoothstep(0.35, 0.6, texture(grain, vec2(p.x * 0.5, p.y * 0.09)).r);
	col *= 1.0 - (0.45 * run + 0.25 * smoothstep(0.5, 0.75, b.r)) * (0.25 + v_c.g);
	col *= 0.86 + 0.2 * c.g;
	vec3 lit = lit_by(v_world, v_n);
	ALBEDO = col * (shine > 0.05 ? 0.35 : 1.0);
	ROUGHNESS = 0.82;
	AO = lit.r;
	EMISSION = col * (bulb_col * lit.g * bulbs + tube_col * lit.b);
	if (shine > 0.05) {
		EMISSION += t.rgb * t.a * shine;
	}
}
