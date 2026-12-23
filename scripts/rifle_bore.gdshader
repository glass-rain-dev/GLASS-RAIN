shader_type spatial;
render_mode unshaded;
// The inside of the optic's tube: matt black baffles, and a little of the day
// coming down it from the objective, so at the hip the eyepiece looks into a
// tube with a far end. It goes out as the eye comes onto the optic.

uniform vec4 lining : source_color;
uniform float aim : hint_range(0.0, 1.0) = 0.0;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float hip = 1.0 - smoothstep(0.35, 0.9, aim);
	float down = smoothstep(0.045, -0.085, p.z);        // from the lens to the hood
	float turn = abs(fract(p.z * 95.0) - 0.5) * 2.0;    // the baffles, seen edge on
	float lip = smoothstep(0.62, 0.9, turn);
	vec3 day = vec3(0.050, 0.064, 0.076) * down * down * (0.35 + 0.65 * lip);
	ALBEDO = lining.rgb * mix(1.0, 0.45 + 0.75 * lip, hip) + day * hip;
}
