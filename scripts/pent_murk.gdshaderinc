// The Bad Man's dark on what takes no fog (pent_art.gd `shroud`): how much of a
// thing comes through it. What is outside is behind only as much of it as lies
// between you and the glass, so a window goes dark as the wall round it does.
uniform float murk = 0.0;

float comes(float far) { return exp(-far * murk); }

float out_there(vec3 at, vec3 eye) {
	if (murk <= 0.0) { return 1.0; }
	vec3 d = normalize(at - eye);
	vec2 t = (vec2(50.0, 35.0) - eye.xz * sign(d.xz)) / max(abs(d.xz), vec2(1e-3));
	return comes(clamp(min(t.x, t.y), 0.0, distance(at, eye)));
}
