shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D pane : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;

// Rolled glass varies in thickness even within a single piece.
void fragment() {
	vec2 st = UV * vec2(textureSize(pane, 0)) / 256.0;
	float wave = texture(ripple, st * vec2(3.5, 1.2)).r;
	float bubbles = texture(ripple, st.yx * 8.0).r;
	vec2 bend = (vec2(wave, bubbles) - 0.92) * 0.006;
	vec4 glass = texture(pane, UV + bend);
	if (glass.a < 0.45) { discard; }
	float sun = 1.0 - 0.86 * dot(UV - 0.5, UV - 0.5);
	float value = 1.0 + 2.9 * (wave - 0.91) + 2.0 * (bubbles - 0.91);
	ALBEDO = glass.rgb * (sun * clamp(value, 0.48, 1.53) * 1.48);
}
