shader_type spatial;
render_mode unshaded, shadows_disabled;
// A lamp's lens and a neon tube: its colour, as bright as the current it gets,
// dark glass without.
uniform vec3 glow : source_color = vec3(1.0, 0.3, 0.15);
uniform float gain = 3.0;
uniform float power = 1.0;

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 core = mix(glow, vec3(1.0), 0.35 * pow(face, 3.0));
	ALBEDO = mix(vec3(0.045, 0.047, 0.05) + 0.05 * pow(1.0 - face, 3.0), core * gain * (0.55 + 0.45 * face), power);
}
