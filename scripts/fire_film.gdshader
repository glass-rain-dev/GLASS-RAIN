shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

// The fire on what DRAGON'S BREATH has lit (burning.gd): a thin film of flame
// over the whole of him, him to be seen through it, that clings along his
// outline and to whatever of him faces up. Drawn again a few times (`shell`),
// each time the whole of him lifted a little higher, less and less of it left:
// what shows of those over his head, his shoulders and his arms are the licks
// coming up off him, and behind him as he runs. (Lifted by its own facing, his
// kit came apart into spikes.) No smoke, and none of him is tinted by it.
uniform float heat : hint_range(0, 1) = 0.0;     // how well it has taken (burning.gd)
uniform float shell = 0.0;                       // 0 on him; to 1, the last of it over him
uniform float tall = 2.4;                        // his height, foot to crown: it thickens up him (0: the same all over)
uniform float size = 1.0;                        // the flames', for something bigger
uniform vec3 wind = vec3(0.0);                   // which way it streams, over the ground
uniform float seed = 0.0;
varying vec3 at;
varying vec3 wn;

float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 off = n * 0.007 * size * (1.0 - shell) + (vec3(0.0, 1.0, 0.0) + wind) * shell * 0.19 * size * heat;
	at = w + off - MODEL_MATRIX[3].xyz;
	wn = n;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * off / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 p = at / size;
	float t = TIME;
	// licks: long up him and narrow across, a finer lot running through them
	float sway = vn(vec3(p.x * 3.0, p.y * 1.7 - t * 1.9, p.z * 3.0) + seed) - 0.5;
	vec3 q = vec3(p.x + sway * 0.14, p.y, p.z + sway * 0.14);
	float a = vn(vec3(q.x * 12.0, q.y * 2.9 - t * 3.8, q.z * 12.0) + seed);
	float b = vn(vec3(q.x * 27.0, q.y * 7.0 - t * 8.0, q.z * 27.0) - seed);
	float n = a * 0.62 + b * 0.38;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = shell > 0.0 ? 0.0 : pow(1.0 - face, 1.8);
	float high = tall > 0.0 ? smoothstep(0.05, 0.95, at.y / tall) : 0.6;
	float up = smoothstep(-0.2, 0.8, wn.y);
	float takes = 0.13 * high + 0.12 * up + 0.16 * rim;      // how well it burns there
	float f = smoothstep(0.6, 1.02, n + takes * mix(0.3, 1.0, heat) + (shell > 0.0 ? 0.06 : 0.0) - shell * 0.15) * heat;
	// (each of the licks' drawings fades out at its own edge, or they stand over him as so many outlines)
	if (shell > 0.0) { f *= smoothstep(0.02, 0.6, face) * smoothstep(-0.25, 0.4, wn.y) * mix(1.1, 0.75, shell); }
	vec3 col = mix(vec3(0.75, 0.05, 0.002), vec3(1.0, 0.24, 0.018), smoothstep(0.02, 0.4, f));
	col = mix(col, vec3(1.0, 0.55, 0.15), smoothstep(0.45, 1.0, f));
	ALBEDO = col * (shell > 0.0 ? 1.2 : 1.35);
	ALPHA = f * (shell > 0.0 ? 0.5 : 0.56);
}
