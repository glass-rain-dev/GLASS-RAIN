shader_type fog;
// The mist lying on the marsh: thick on the water, thinning by `top` metres over
// it, in banks that drift with the air.
uniform float density = 0.08;
uniform vec3 albedo : source_color = vec3(0.6, 0.66, 0.74);
uniform float floor_y = 0.3;
uniform float top = 5.0;
uniform vec2 drift = vec2(0.2, 0.13);

float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fog() {
	vec3 w = WORLD_POSITION;
	vec3 q = vec3(w.x - drift.x * TIME, w.y * 1.6, w.z - drift.y * TIME) * 0.062;
	float n = n3(q) * 0.62 + n3(q * 2.4 + 4.1) * 0.38;
	float h = clamp(1.0 - (w.y - floor_y) / top, 0.0, 1.0);
	DENSITY = density * h * h * smoothstep(0.32, 0.78, n + h * 0.18) * 1.5;
	ALBEDO = albedo;
}
