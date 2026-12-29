shader_type spatial;
// The highway's concrete. UV is metres along a face and down it from its top
// edge; UV2.x says which it is: 0 the deck, u along the road, 1 its barriers,
// 2 a cast block, 3 a lump broken out of it (laid by the world; COLOR.r a fresh
// break), 4 a column (u round it), 5 what is ground small. UV2.y its own chance.
#include "causeway.gdshaderinc"
varying vec3 world;
varying vec3 way;
varying flat vec2 own;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
}

void fragment() {
	int k = int(own.x + 0.5);
	vec3 aw = abs(way);
	bool loose = k == 3 || k == 5;
	vec2 p = UV;
	if (loose) {
		p = aw.y > max(aw.x, aw.z) ? world.xz : (aw.x > aw.z ? world.zy : world.xy);
	}
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	float up = way.y;
	float open = COLOR.a;
	vec2 wp = world.xz + world.y * vec2(0.71, -0.53);
	vec4 big = texture(relief, wp * 0.031);
	vec4 mid = texture(relief, p * 0.23 + own.y * 3.7);
	vec4 near = texture(relief, p * 1.35 + 0.31);
	vec3 g = texture(grain, p * 0.62 + own.y).rgb;
	float fine = texture(grain, p * 2.6).g;
	float blot = big.a * 0.6 + mid.a * 0.4;
	// the pours: each a shade of its own, a joint between
	float joint = 0.0;
	float gap = 0.0;
	float tone = h11(own.y * 91.7) - 0.5;
	if (k == 0) {
		float seg = p.x / 3.0;
		tone = h11(floor(seg) + 40.0) - 0.5;
		joint = line((fract(seg + 0.5) - 0.5) * 3.0, 0.014);
		gap = line((fract((p.x - 6.0) / 24.0 + 0.5) - 0.5) * 24.0, 0.05);
		joint = max(joint, line((fract(p.y / 1.2 + 0.5) - 0.5) * 1.2, 0.006) * 0.5);
	} else if (k == 1) {
		float seg = p.x / 4.0;
		tone = h11(floor(seg) + 7.0) - 0.5;
		gap = line((fract(seg + 0.5) - 0.5) * 4.0, 0.022);
	} else if (k == 4) {
		float seg = p.y / 1.4;
		tone = (h11(floor(seg) + own.y * 50.0) - 0.5) * 0.7;
		joint = line((fract(seg + 0.5) - 0.5) * 1.4, 0.018);
		joint = max(joint, line((fract(p.x / 2.513 + 0.5) - 0.5) * 2.513, 0.01) * 0.6);
	}
	vec3 pale = vec3(0.345, 0.337, 0.322);
	vec3 dull = vec3(0.205, 0.208, 0.207);
	vec3 col = mix(pale, dull, smoothstep(0.28, 0.72, blot + tone * 0.35));
	col *= 0.86 + 0.28 * g.r;
	col *= 0.93 + 0.14 * fine;
	float rough = 0.88;
	float depth = 0.55;                      // (how far its relief leans)
	float broke = loose ? COLOR.r : 0.0;
	float wall = 1.0 - smoothstep(0.35, 0.8, up);
	if (!loose) {
		// what the weather has run down it, off its top edge and out of its joints
		float r = runs(p, 1.3, 2.6) * 0.75 + runs(p + 3.3, 3.7, 1.5) * 0.6 + runs(p + 7.1, 9.0, 0.7) * 0.4;
		r = clamp(r * (0.5 + 0.9 * mid.a), 0.0, 1.0) * wall;
		col *= 1.0 - 0.62 * r;
		float lime = runs(p + 21.7, 0.55, 1.3) * wall * smoothstep(0.45, 0.7, g.r);
		col = mix(col, vec3(0.5, 0.5, 0.48), lime * 0.45);
		// board and panel, tie holes
		if (k == 2 || k == 4 || k == 0) {
			vec2 tie = abs(fract(p / vec2(1.2, 0.7) + 0.5) - 0.5) * vec2(1.2, 0.7);
			float hole = (1.0 - smoothstep(0.012, 0.02, length(tie))) * wall * (1.0 - smoothstep(9.0, 16.0, far));
			col *= 1.0 - 0.6 * hole;
		}
		col *= 1.0 - 0.5 * joint;
		// spalled off its steel: the skin gone, stones and rusted bars in the hole, and rust run down out of it
		float where = big.a * 0.5 + texture(relief, p * 0.085 + own.y * 5.3).a * 0.5;
		float over = big.a * 0.5 + texture(relief, (p - vec2(0.0, 0.45)) * 0.085 + own.y * 5.3).a * 0.5;
		float lip = (g.r - 0.5) * 0.09;
		float spall = smoothstep(0.645, 0.66, where + lip) * smoothstep(-0.2, 0.3, wall);
		float bled = smoothstep(0.625, 0.68, over) * (1.0 - spall) * wall;
		vec2 bar = abs(fract(p / vec2(0.19, 0.26) + 0.5) - 0.5) * vec2(0.19, 0.26);
		float steel = max(1.0 - smoothstep(0.009, 0.014, bar.x), 1.0 - smoothstep(0.007, 0.011, bar.y)) * spall * (1.0 - smoothstep(14.0, 26.0, far));
		float stones = min(texture(grain, p * 5.3).b, texture(grain, p * 3.1 + 0.3).b * 1.4);
		vec3 inside = mix(vec3(0.165, 0.16, 0.152), vec3(0.265, 0.26, 0.25), mix(0.5, smoothstep(0.05, 0.36, stones), 1.0 - smoothstep(4.0, 12.0, far))) * (0.65 + 0.4 * fine + 0.35 * g.r);
		col = mix(col, inside, spall * 0.9);
		col = mix(col, vec3(0.19, 0.075, 0.032) * (0.6 + 0.8 * g.r), steel);
		col = mix(col, vec3(0.23, 0.115, 0.06), bled * runs(p + 11.0, 5.0, 40.0) * 0.6);
		depth += spall * 1.1;
		// cracks, where a broad patch of it is going
		float crack = (1.0 - smoothstep(0.012, 0.045, texture(relief, p * 0.15 + 0.7).b)) * smoothstep(0.54, 0.68, big.a * 0.6 + texture(relief, p * 0.055 + 0.3).a * 0.4) * (1.0 - smoothstep(12.0, 26.0, far));
		col *= 1.0 - 0.5 * crack;
		// its edges, knocked and rubbed pale
		float chip = smoothstep(9.0, 26.0, turning(n, VERTEX)) * smoothstep(0.32, 0.62, g.r) * (1.0 - smoothstep(10.0, 22.0, far));
		col = mix(col, vec3(0.42, 0.415, 0.4), chip * 0.7);
	} else if (k == 3) {
		// broken: the stones in it, pale dust on what lies flat
		float stone = mix(0.6, smoothstep(0.08, 0.34, texture(grain, p * 4.3 + own.y * 7.0).b), 1.0 - smoothstep(5.0, 14.0, far));
		vec3 fresh = mix(vec3(0.24, 0.234, 0.224), vec3(0.38, 0.375, 0.362), stone * (0.35 + 0.65 * g.r));
		fresh = mix(fresh, vec3(0.2, 0.19, 0.18), smoothstep(0.55, 0.8, g.r) * stone * 0.6);
		col = mix(col * (0.66 + 0.4 * own.y), fresh * (0.62 + 0.42 * own.y), 0.35 + 0.65 * broke);
		col = mix(col, vec3(0.32, 0.312, 0.298), smoothstep(0.55, 0.95, up) * smoothstep(0.35, 0.65, mid.a) * 0.4);
		// (and the road's dirt in its hollows)
		col = mix(col, vec3(0.085, 0.078, 0.07), smoothstep(0.52, 0.3, mid.a * 0.6 + g.r * 0.4) * 0.6);
		depth = mix(1.0, 1.6, broke);
	} else {
		// ground small: stones of every size in their own dust and the marsh's silt
		float a = texture(grain, p * 0.8).b;
		float b = texture(grain, p * 2.3 + 0.37).b;
		float s = max(smoothstep(0.1, 0.35, a) * step(0.42, texture(grain, p * 0.23).r), smoothstep(0.12, 0.35, b) * 0.8);
		col = mix(vec3(0.085, 0.083, 0.08), mix(vec3(0.2, 0.195, 0.19), vec3(0.4, 0.395, 0.38), g.r), s);
		depth = 1.7;
	}
	// the marsh: slime under its line, silt dried pale over it
	float wl = waterline + 0.3 * (big.a - 0.5) + 0.12 * (g.r - 0.5);
	float under = 1.0 - smoothstep(wl - 0.02, wl + 0.3, world.y);
	float tide = smoothstep(wl + 0.12, wl + 0.36, world.y) * (1.0 - smoothstep(wl + 0.5, wl + 1.0 + 0.5 * mid.a, world.y));
	col = mix(col, vec3(0.27, 0.275, 0.27) * (0.75 + 0.5 * g.r), tide * 0.5);
	col = mix(col, mix(vec3(0.028, 0.038, 0.04), vec3(0.055, 0.075, 0.07), g.r), under * 0.92);
	// damp
	float wet = clamp(under + smoothstep(0.42, 0.75, blot) * (0.12 + 0.6 * rain) + rain * 0.3 * smoothstep(0.2, 0.9, up), 0.0, 1.0);
	col *= 1.0 - 0.38 * wet;
	rough = mix(rough, 0.26, wet * 0.85);
	depth *= 1.0 - 0.5 * under;
	col = mix(col, vec3(0.012), gap);
	ALBEDO = col * mix(0.62, 1.0, open);
	ROUGHNESS = rough;
	SPECULAR = 0.42 * mix(0.25, 1.0, open);
	AO = open;
	AO_LIGHT_AFFECT = 0.35;
	float fade = 1.0 - smoothstep(24.0, 60.0, far);
	vec2 t = (mid.rg * 2.0 - 1.0) * 0.55 + (near.rg * 2.0 - 1.0) * 0.6 * (1.0 - smoothstep(8.0, 20.0, far));
	NORMAL = leant(n, VERTEX, p, -t * depth * fade);
}
