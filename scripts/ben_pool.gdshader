shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// What runs off BEN (ben.gd), standing round his feet: his shadow too, as the
// old games did one, a flat dark round in pixels with rings going out over it.

uniform float wet = 1.0;         // 1 full, 0 dried up
uniform float bright = 0.62;

void fragment() {
	vec2 p = (floor(UV * 26.0) + 0.5) / 26.0 * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float edge = wet * (0.8 + 0.09 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0));
	float r = length(p);
	if (r > edge) {
		discard;
	}
	float ring = step(0.8, fract(r * 3.2 - floor(TIME * 9.0) / 9.0 * 0.9));
	ALBEDO = mix(vec3(0.004, 0.012, 0.016), vec3(0.05, 0.13, 0.14), ring) * bright;
	ALPHA = 0.78;
}
