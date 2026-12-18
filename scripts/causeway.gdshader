shader_type spatial;

// The Causeway's highway (2026-12-17): its concrete, world-laid on every face
// (kind 0), and its asphalt on the deck's top (kind 1), whose UV is (across the
// deck from its middle, metres along it), so the lane paint follows the road
// round its bends and down every fallen span.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind;
uniform float waterline = 0.45;
uniform float rain = 0.0;
uniform float value = 1.0;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

// a line of paint `w` wide at `at` across, broken into dashes `on` long every `every` (every 0: solid)
float paint(float x, float s, float at, float w, float on, float every) {
	float line = 1.0 - smoothstep(w * 0.5 - 0.012, w * 0.5 + 0.012, abs(abs(x) - at));
	if (every > 0.0) {
		line *= step(fract(s / every), on / every);
	}
	return line;
}

void fragment() {
	vec2 side = axis.x > axis.z ? world.zy : world.xy;
	bool up = axis.y > max(axis.x, axis.z);
	vec2 p = up ? world.xz : side;
	vec3 patch = texture(grain, p * 0.0091).rgb;
	vec3 coarse = texture(grain, p * 0.087).rgb;
	vec3 fine = texture(grain, p * 0.41).rgb;
	float h = 0.0;
	vec3 col;
	float rough;
	float pool = smoothstep(0.36, 0.74, patch.r * 0.55 + coarse.r * 0.45);
	float wetness = clamp(0.1 + pool * (0.25 + rain * 0.55) + rain * 0.25, 0.0, 1.0);
	if (kind == 1) {
		// asphalt: dark aggregate, cracks, patching, ruts worn pale in each lane
		float x = UV.x;
		float s = UV.y;
		float agg = fine.r * 0.6 + texture(grain, p * 1.7).g * 0.4;
		col = mix(vec3(0.052, 0.056, 0.062), vec3(0.13, 0.135, 0.14), agg);
		float lane = fract((abs(x) - 0.6) / 2.75);
		float rut = smoothstep(0.08, 0.3, lane) * (1.0 - smoothstep(0.3, 0.5, lane)) + smoothstep(0.55, 0.72, lane) * (1.0 - smoothstep(0.72, 0.92, lane));
		col *= 1.0 + 0.18 * rut * (0.6 + patch.g * 0.8);
		float repair = smoothstep(0.62, 0.66, texture(grain, vec2(x * 0.06, s * 0.021)).b);
		col = mix(col, vec3(0.035, 0.037, 0.04), repair * 0.85);
		// (the cracks: the cell borders of a warped, coarser grain, only where a
		// broad mask lets them through, so they wander and stop; whole, they read as paving)
		vec2 wp = p * 0.052 + (texture(grain, p * 0.019).rg - 0.5) * 0.45;
		float crack = (1.0 - smoothstep(0.012, 0.035, texture(grain, wp).b + fine.g * 0.02))
			* smoothstep(0.58, 0.74, patch.r * 0.55 + texture(grain, p * 0.027 + 0.37).g * 0.45);
		col *= 1.0 - 0.6 * crack;
		h += agg * 0.006 - crack * 0.01 - repair * 0.002;
		// the paint: the edge lines, the lanes' dashes, the lines either side of the median
		float pt = max(paint(x, s, 5.85, 0.16, 0.0, 0.0), paint(x, s, 0.55, 0.12, 0.0, 0.0));
		pt = max(pt, paint(x, s, 3.2, 0.13, 3.0, 9.0));
		pt *= smoothstep(0.28, 0.5, fine.b * 0.6 + coarse.g * 0.4) * (1.0 - crack);
		col = mix(col, vec3(0.5, 0.51, 0.5) * (0.75 + 0.35 * coarse.r), pt * 0.9);
		h += pt * 0.002;
		rough = mix(0.9, 0.55, pt * 0.6);
	} else {
		// concrete: board-marked pours, grime run down from every edge, rust
		// bled out of the steel, and the marsh's stain up from its foot
		vec3 base = mix(vec3(0.23, 0.245, 0.26), vec3(0.42, 0.435, 0.45), patch.r * 0.7 + coarse.r * 0.3);
		float board = 0.0;
		if (!up) {
			float b = fract(world.y / 0.6 + coarse.g * 0.04);
			board = smoothstep(0.92, 0.985, b) * 0.6 + smoothstep(0.0, 0.03, b) * (1.0 - smoothstep(0.03, 0.08, b)) * 0.25;
		}
		float run = texture(grain, vec2(p.x * 0.31, world.y * 0.021)).r;
		float streak = smoothstep(0.52, 0.78, run) * (0.55 + 0.45 * fine.r);
		float bleed = smoothstep(0.7, 0.86, texture(grain, vec2(p.x * 0.19 + 3.1, world.y * 0.014)).g) * smoothstep(0.4, 0.7, coarse.b);
		col = base * (1.0 - 0.32 * streak) * (1.0 - 0.22 * board);
		col = mix(col, vec3(0.2, 0.11, 0.06), bleed * 0.55);
		vec2 wq = p * 0.06 + (texture(grain, p * 0.021).rg - 0.5) * 0.45;
		float crack = (1.0 - smoothstep(0.01, 0.03, texture(grain, wq).b + fine.g * 0.02))
			* smoothstep(0.6, 0.76, patch.r * 0.5 + texture(grain, p * 0.033 + 0.61).g * 0.5);
		float spall = max(smoothstep(0.7, 0.8, coarse.g * 0.65 + fine.r * 0.35) * smoothstep(0.45, 0.65, patch.g), crack);
		col = mix(col, vec3(0.16, 0.165, 0.17), spall * 0.7);
		h += coarse.r * 0.012 + fine.r * 0.004 - spall * 0.016 - board * 0.004;
		// the waterline: algae and silt under it, a pale tide mark over it
		float wl = waterline + 0.35 * (patch.r - 0.5);
		float wet = 1.0 - smoothstep(wl - 0.05, wl + 0.45, world.y);
		float tide = smoothstep(wl + 0.35, wl + 0.55, world.y) * (1.0 - smoothstep(wl + 0.6, wl + 0.95, world.y));
		col = mix(col, vec3(0.32, 0.36, 0.38) * (0.8 + 0.4 * fine.r), tide * 0.55);
		col = mix(col, mix(vec3(0.03, 0.05, 0.055), vec3(0.05, 0.09, 0.085), coarse.g), wet * 0.85);
		wetness = max(wetness, wet);
		rough = 0.9;
	}
	ALBEDO = col * (1.0 - 0.3 * wetness) * value;
	ROUGHNESS = mix(rough, 0.18, wetness * (kind == 1 ? 0.95 : 0.6));
	vec3 a = cross(dFdy(VERTEX), NORMAL);
	vec3 b = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	NORMAL = normalize(NORMAL - sign(det) * (a * dFdx(h) + b * dFdy(h)) / max(0.0000001, abs(det)));
}
