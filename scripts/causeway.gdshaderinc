// What the Causeway's surfaces share (causeway_kit.gd lays the faces): the
// grain of things, where the water stands and how hard it is raining, the
// stains that run down from an edge, the rings rain makes.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;    // r broken stone, g fine aggregate, b how far inside a cell
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;   // rg the lean of a rough face, b crooked cracks, a soft blotches
uniform float waterline = 0.45;
uniform float rain = 0.0;          // 0 dry, 1 the gale

float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 h13(float p) { vec3 q = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
vec3 h23(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }

// A line `w` wide about x = 0, never thinner than the pixel it falls on (only fainter).
float line(float x, float w) {
	float px = fwidth(x);
	float half_w = max(w, px) * 0.5;
	return (1.0 - smoothstep(half_w - px * 0.5, half_w + px * 0.5, abs(x))) * min(1.0, w / max(px, 1e-5));
}

// Runs of dirt down a face from its top edge (p metres along it and down it),
// `n` places a metre one may start, the longest `far` metres.
float runs(vec2 p, float n, float far) {
	float x = p.x * n;
	float i = floor(x);
	vec3 h = h13(i + n * 131.0);
	float len = far * mix(0.12, 1.0, h.x * h.x);
	float wob = (texture(grain, vec2(i * 0.137, p.y * 0.09)).r - 0.5) * 0.35;
	float w = mix(0.1, 0.42, h.y) * (1.0 - 0.55 * clamp(p.y / len, 0.0, 1.0));
	float d = abs(fract(x) - 0.5 + wob + (h.z - 0.5) * 0.4);
	float m = 1.0 - smoothstep(w * 0.35, w, d);
	m *= 1.0 - smoothstep(len * 0.45, len, p.y);
	return m * (1.0 - smoothstep(0.35, 0.9, fwidth(x)));
}

// The lean rain's rings give still water at p, `much` of the places struck.
vec2 rings(vec2 p, float much) {
	vec2 sum = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 2.1 : 3.4) + float(k) * 17.3;
		vec2 c = floor(q);
		vec3 h = h23(c);
		float t = TIME * (0.8 + 0.5 * h.z) + h.x * 9.0;
		float n = floor(t);
		t = fract(t);
		vec2 at = 0.3 + 0.4 * vec2(h11(h.y * 91.0 + n), h11(h.z * 57.0 + n * 1.7));
		vec2 d = fract(q) - at;
		float r = length(d);
		float w = r - t * 0.3;
		float ring = sin(w * 70.0) * (1.0 - smoothstep(0.0, 0.07, abs(w))) * (1.0 - t);
		sum += d / max(r, 0.001) * ring * step(h11(h.x * 33.0 + n), much);
	}
	return sum;
}

// Lay the lean `t` of a map mapped by `uv` onto the normal n at p (view space).
vec3 leant(vec3 n, vec3 p, vec2 uv, vec2 t) {
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 T = a * ux.x + b * uy.x;
	vec3 B = a * ux.y + b * uy.y;
	float m = max(dot(T, T), dot(B, B));
	if (!(m > 0.0)) { return n; }      // (a face mapped to one point: it has no way for the lean to go)
	return normalize(n + (T * t.x + B * t.y) * inversesqrt(m));
}

// How sharply the face turns here: a rounded edge, where paint and skin go first.
float turning(vec3 n, vec3 p) {
	return length(fwidth(n)) / max(length(fwidth(p)), 1e-5);
}
