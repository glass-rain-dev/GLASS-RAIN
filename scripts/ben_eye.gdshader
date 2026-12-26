shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
// BEN's eyes (ben.gd), in chunky pixels: wide open, no lids to them, the white
// showing all the way round a pinprick of a pupil that never moves. One is on
// you; the other is on something just past you (it is the one drawn from 2 up in
// UV.x). They have water standing in them, slopping about: the less of him there
// is left the higher it is, and from half of it it is black, with a red light on
// the bottom. They burn through the fog, as the Bad Man's face does.

uniform float glow = 1.0;
uniform float level = -0.45;     // where the water stands, -1 to 1
uniform float slop = 0.0;        // how far it leans
uniform float gone = 0.0;        // 0 white, 1 black

const float PX = 12.0;

void fragment() {
	float past = step(1.5, UV.x);
	vec2 p = (floor(vec2(UV.x - 2.0 * past, UV.y) * PX) + 0.5) / PX * 2.0 - 1.0;
	p.y = -p.y;
	if (pow(abs(p.x), 2.6) + pow(abs(p.y), 2.6) > 1.02) {
		discard;
	}
	float beat = floor(TIME * 7.0);
	float top = level + slop * p.x + 0.06 * sin(p.x * 4.5 + beat * 0.8);
	vec3 c = mix(vec3(0.84, 1.0, 0.9), vec3(0.035, 0.05, 0.05), gone);
	if (length(p) > 0.86) {
		c *= 0.45;                    // sunk at the edges
	}
	if (p.y < top) {
		c = mix(vec3(0.05, 0.22, 0.2), vec3(0.16, 0.5, 0.44), smoothstep(-1.0, top, p.y));
		c = mix(c, vec3(0.02, 0.035, 0.04), gone);
	} else if (p.y < top + 0.16) {
		c = mix(vec3(1.0), vec3(0.2, 0.32, 0.32), gone);
	}
	vec2 q = p - mix(vec2(0.0), vec2(0.18, 0.1), past);
	if (max(abs(q.x), abs(q.y)) < 0.18) {
		c = mix(vec3(0.0), vec3(1.0, 0.03, 0.02) * 1.25, gone);
	}
	ALBEDO = c * c * glow;
}
