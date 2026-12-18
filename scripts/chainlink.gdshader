shader_type spatial;
render_mode cull_disabled, shadows_disabled;

// A fence of woven wire: UV is in metres. Close to, the wires; further off,
// only how much of the view they stop.
uniform vec3 tint : source_color = vec3(0.3, 0.32, 0.35);
uniform float pitch = 0.075;
uniform float wire = 0.0045;
uniform float frost = 0.3;

float strand(float u, float aa) {
	float d = abs(fract(u) - 0.5) * pitch;
	return (1.0 - smoothstep(wire - aa, wire + aa, d)) * min(1.0, wire / aa + 0.15);
}

void fragment() {
	vec2 p = UV / pitch * 0.707;
	float aa = max(0.0006, length(fwidth(UV)) * 0.6);
	float w = max(strand(p.x + p.y, aa), strand(p.x - p.y, aa));
	ALBEDO = mix(tint, vec3(0.8, 0.86, 0.95), frost * smoothstep(0.35, 0.8, fract(p.y * 0.5)));
	ROUGHNESS = 0.6;
	METALLIC = 0.5;
	ALPHA = clamp(w, 0.0, 1.0) * 0.9;
}
