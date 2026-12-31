shader_type spatial;
render_mode cull_disabled;
// A spruce's boughs, cut out of one sheet (home_wood.gd `bough_sheet`: r how
// light a needle is, g how well snow holds there, a what is there), and the
// pads of snow on them. COLOR r how much light gets in to it, g how far it
// swings, b its own chance, a 1 needles 0 snow.
#include "causeway.gdshaderinc"
#include "home_snow.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap;
uniform float gale = 0.0;
uniform vec2 wind = vec2(0.8, 0.6);
varying vec3 world;
varying flat float own;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = h21(floor(root.xz * 3.0));
	float up = max(w.y - root.y, 0.0);
	float t = TIME * mix(0.7, 2.3, gale) + own * 6.28;
	float lean = up * up * mix(0.00005, 0.0011, gale) * (0.6 + 0.6 * sin(t + up * 0.05));
	float shake = COLOR.g * (mix(0.05, 0.55, gale) * sin(t * 1.9 + w.x * 0.9 + w.z * 1.3) + 0.9 * gale);
	w.xz += wind * (lean + shake);
	w.y -= shake * shake * 0.4;
	world = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	float top = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;      // (the way it was laid to face, whichever side is seen)
	float patchy = texture(grain, world.xz * 0.45 + world.y * 0.27 + COLOR.b).r;
	vec3 white = snow_plain(patchy);
	vec3 col;
	float rough = 0.88;
	float spec = 0.25;
	vec3 thru = vec3(0.0);
	if (COLOR.a < 0.5) {
		// (broken at its edges; and from under it, only the bough it lies on)
		float rim = min((1.0 - abs(UV.y)) * 0.8, min(UV.x, 1.0 - UV.x) * 2.0) + (texture(relief, world.xz * 0.9 + world.y * 0.4).a - 0.5) * 0.9;
		ALPHA = FRONT_FACING ? smoothstep(0.02, 0.16, rim) : 0.0;
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		col = white * mix(0.42, 1.0, COLOR.r) * mix(0.72, 1.0, smoothstep(0.05, 0.40, rim));
		thru = white * 0.10;
		rough = 0.80;
		spec = 0.30;
	} else {
		// (its cover out of the one picture and nothing else: it is asked for twice, and in every layer of the wood)
		vec4 c = texture(sheet, UV);
		float lod = log2(max(far * 0.20, 1.0));
		ALPHA = c.a * (1.0 + lod * 0.30);
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		patchy = patchy * 0.45 + texture(relief, UV * vec2(1.9, 1.1) + COLOR.b * 5.0).a * 0.55;
		float deep = c.g * smoothstep(0.30, 0.62, patchy + (laden - 1.0) * 0.40 + 0.10 * COLOR.r);
		float lie = smoothstep(0.24, 0.40, deep);
		lie = mix(lie, smoothstep(0.05, 0.60, deep * 1.5) * 0.75, clamp(lod * 0.45 - 0.5, 0.0, 1.0));
		float below = FRONT_FACING ? 0.0 : 1.0;
		vec3 leaf = mix(vec3(0.010, 0.019, 0.015), vec3(0.042, 0.066, 0.046), c.r * (0.35 + 0.8 * COLOR.r));
		leaf = mix(leaf, vec3(0.060, 0.050, 0.026), 0.30 * step(0.86, fract(own * 7.0 + COLOR.b * 0.3)));
		leaf = mix(leaf, vec3(0.20, 0.24, 0.29), 0.16 * c.r * COLOR.r);      // (rime)
		float round_ = mix(0.60, 1.06, smoothstep(0.24, 0.80, deep));             // (heaped: its edges are in its own shade)
		col = mix(leaf, white * round_ * mix(0.36, 1.0, COLOR.r), lie * mix(1.0, 0.22, below));
		thru = mix(leaf, vec3(0.06, 0.07, 0.08), lie) * 0.6;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec * COLOR.r;
	BACKLIGHT = thru;
	AO = mix(0.30, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.35;
}
