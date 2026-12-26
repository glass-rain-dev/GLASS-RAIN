// What everything in the slums is made of (slum_kit.gd puts it up). Every piece
// is an instance of a few shapes, and says what it is in INSTANCE_CUSTOM:
//   x its own number (no two sheets rust alike)   y what it is (the kinds below)
//   z how worn, 0 to 1                            w one thing more, by kind
// and its paint in COLOR. It is laid out in its own metres (v_loc), so a board
// has its grain along it whatever its length.
#define TIN 0            // painted corrugated iron, rusting
#define ZINC 1           // bare galvanised iron
#define PLATE 2          // flat painted steel
#define BOARD 3          // a sawn plank: w how much paint it still has
#define PLY 4            // a sheet of ply or chipboard: w its paint
#define STUCCO 5         // the shops' plaster, bleached by the sun
#define BLOCK 6          // breeze block
#define PLASTIC 7        // moulded, smooth
#define RUBBER 8
#define CARD 9           // cardboard
#define LINO 10          // the shops' floors: w the second colour's weight
#define CEILING 11       // the shops' ceiling tiles
#define ENAMEL 12        // clean painted metal: machines, cabinets, fridges
#define GLOW 13          // a light: w how bright
#define EARTH 14         // a cut bank
#define CLOTH 15         // a mattress, a sack, upholstery
#define CONCRETE 16

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;   // Tex.masonry_grain: broken stone, sand, distance to a crack
uniform sampler3D light_map : filter_linear, repeat_disable;                  // the sky's light, the bulbs', the tubes' (slum_light.gd)
uniform vec3 light_at = vec3(0.0);
uniform vec3 light_size = vec3(1.0);
uniform vec3 bulb_col = vec3(1.0, 0.62, 0.3);
uniform vec3 tube_col = vec3(0.72, 0.9, 1.0);
uniform float bulbs = 1.0;
uniform float wet = 0.0;      // how wet the storm has it, out from under a roof

varying flat vec4 v_own;
varying flat vec3 v_size;
varying flat vec3 v_ax;       // its axes, in view
varying flat vec3 v_ay;
varying flat vec3 v_az;
varying vec3 v_loc;
varying vec3 v_nloc;
varying vec3 v_world;
varying flat vec3 v_paint;
varying flat float v_lie;      // a sheet laid along, not up

vec3 lit_by(vec3 world, vec3 n) {
	return texture(light_map, (world + n * 0.75 - light_at) / light_size).rgb * vec3(1.0, 2.0, 2.0);     // (slum_light.gd FULL)
}

// The relief of a height at p, from three looks at it (dFdx of a height comes
// out in blocks of two pixels).
vec2 slope(vec2 p, float scale, float channel) {
	const float e = 0.006;
	vec4 k = channel < 0.5 ? vec4(1.0, 0.0, 0.0, 0.0) : vec4(0.0, 1.0, 0.0, 0.0);
	float h = dot(texture(grain, p * scale), k);
	return (vec2(dot(texture(grain, (p + vec2(e, 0.0)) * scale), k), dot(texture(grain, (p + vec2(0.0, e)) * scale), k)) - h) / e;
}

vec3 c_of(vec2 p, float scale) {
	return texture(grain, p * scale).rgb;
}

struct Look {
	vec3 col;
	float rough;
	float metal;
	vec2 bump;        // along the face's two ways
	vec3 glow;
	float soak;       // how much darker the wet turns it
};

vec3 rust_of(float m, float f) {
	vec3 c = mix(vec3(0.028, 0.012, 0.007), vec3(0.14, 0.05, 0.017), smoothstep(0.3, 0.62, m));
	return mix(c, vec3(0.26, 0.105, 0.03), smoothstep(0.55, 0.8, f) * 0.7);
}

Look look_of(int kind, vec2 p, vec2 size, vec3 paint, float s, float worn, float more, float far) {
	Look k;
	k.col = paint;
	k.rough = 0.8;
	k.metal = 0.0;
	k.bump = vec2(0.0);
	k.glow = vec3(0.0);
	k.soak = 0.5;
	vec2 o = vec2(s * 0.371, s * 0.713);
	vec3 a = texture(grain, p * 0.21 + o).rgb;
	vec3 b = texture(grain, p * 1.05 + o.yx).rgb;
	if (kind <= PLATE) {
		// Rust starts where the water sits, at a sheet's ends and laps, and runs
		// down it from there; the paint browns before it goes, and goes in specks.
		vec2 q = v_lie > 0.5 ? p.yx : p;           // across the fall, and down it
		float end = min(p.y, size.y - p.y);
		float side = min(p.x, size.x - p.x);
		float run = texture(grain, vec2(q.x * 0.55, q.y * 0.085) + o).r;
		float thread = texture(grain, vec2(q.x * 2.7, q.y * 0.3) + o.yx).r;
		float r = run * 0.42 + a.r * 0.33 + thread * 0.25 + 0.17 * smoothstep(min(0.5, size.y * 0.3), 0.0, end) * min(1.0, size.y) + 0.06 * smoothstep(0.07, 0.0, side) * min(1.0, size.x * 2.0);
		float cut = mix(0.79, 0.49, worn);
		float speck = (b.g - 0.5) * 0.17;
		float rust = smoothstep(cut - 0.015, cut + 0.045, r + speck);
		float deep = smoothstep(cut + 0.03, cut + 0.16, r + speck * 0.6);
		float brown = smoothstep(cut - 0.15, cut + 0.01, r + speck * 0.3);
		vec3 skin = paint;
		if (kind == ZINC) {
			// the crystals it was dipped in, dulled
			float leaf = texture(grain, p * 1.3 + o).b;
			skin = mix(vec3(0.3, 0.315, 0.325), vec3(0.43, 0.445, 0.455), smoothstep(0.05, 0.5, leaf)) * (0.8 + 0.35 * a.r);
			k.metal = 0.55;
			k.rough = 0.42 + 0.16 * b.g;
		} else {
			float chalk = smoothstep(0.38, 0.7, a.r * 0.6 + run * 0.4);
			vec3 grey = mix(vec3(dot(skin, vec3(0.3, 0.6, 0.1))), vec3(0.6, 0.58, 0.53), 0.4);
			skin = mix(skin * 0.92, grey, 0.12 + 0.34 * chalk);
			k.rough = 0.6 + 0.14 * b.g;
		}
		skin = mix(skin, skin * vec3(0.62, 0.42, 0.29), brown * 0.75);
		vec3 rim = mix(vec3(0.25, 0.105, 0.036), vec3(0.34, 0.165, 0.062), b.g);
		k.col = mix(skin, mix(rim, rust_of(thread, b.g), deep), rust);
		// dirt off the ground, dust off the air
		k.col *= 0.86 + 0.24 * b.g;
		k.col *= 1.0 - 0.3 * smoothstep(0.45, 0.68, thread * 0.5 + a.r * 0.5) * (0.4 + 0.6 * worn);
		k.rough = mix(k.rough, 0.94, max(rust, brown * 0.5));
		k.metal *= 1.0 - max(rust, brown * 0.4);
		k.soak = mix(0.25, 0.5, rust);
		if (far < 14.0) {
			k.bump = slope(p + o, 2.3, 1.0) * mix(0.0005, 0.0026, rust);
		}
	} else if (kind == BOARD || kind == PLY) {
		bool turn = size.x > size.y;
		vec2 q = turn ? p.yx : p;          // across, along
		vec2 sz = turn ? size.yx : size;
		float streak;
		float fine;
		if (kind == BOARD) {
			streak = texture(grain, vec2(q.x * 1.9 + o.x, q.y * 0.1 + o.y)).r;
			fine = texture(grain, vec2(q.x * 5.5 + o.y, q.y * 0.22 + o.x)).g;
		} else {
			streak = texture(grain, vec2(q.x * 0.8, q.y * 0.17) + o).r;
			fine = texture(grain, vec2(q.x * 7.0, q.y * 0.5) + o.yx).r;
		}
		// bare wood goes silver where the weather reaches it, and stays brown out of it
		vec3 bare = mix(vec3(0.115, 0.075, 0.045), vec3(0.3, 0.255, 0.2), smoothstep(0.3, 0.7, streak));
		bare = mix(bare, vec3(0.27, 0.262, 0.245), worn * 0.7);
		bare *= 0.72 + 0.5 * fine;
		vec3 own = paint * (0.75 + 0.4 * streak);
		float keep = more > 0.01 ? smoothstep(-0.06, 0.06, more * 1.15 - (a.r * 0.6 + streak * 0.4) - 0.12) : 0.0;
		k.col = mix(bare * (more > 0.01 ? vec3(1.0) : mix(vec3(1.0), paint * 3.0, 0.75)), own, keep);
		// split and dirty at its ends
		float end = min(q.y, sz.y - q.y);
		k.col *= mix(0.55, 1.0, smoothstep(0.0, 0.09, end + 0.05 * (fine - 0.5)));
		float side = min(q.x, sz.x - q.x);
		k.col *= mix(0.6, 1.0, smoothstep(0.0, 0.012, side));
		float split = smoothstep(0.3, 0.2, fine) * (kind == BOARD ? 0.8 : 0.15);
		k.col *= 1.0 - 0.55 * split * (1.0 - keep);
		k.rough = mix(0.92, 0.7, keep);
		k.soak = 0.55;
		if (far < 12.0) {
			vec2 e = slope(vec2(q.x * 5.5, q.y * 0.22) + o.yx, 1.0, 1.0) * 0.0022;
			k.bump = turn ? e.yx : e;
		}
	} else if (kind == STUCCO) {
		// years of sun: all but white, a ghost of its colour left, and what the
		// rain has carried down it. In the world's own metres, so that no two
		// blocks of one front show where they meet. w: 1 out in it, 0 indoors.
		float blot = texture(grain, p * 0.055 + 0.13).r;
		vec3 pale = mix(paint, vec3(0.76, 0.74, 0.69), more * (0.4 + 0.3 * smoothstep(0.35, 0.7, blot)));
		k.col = pale * (0.92 + 0.12 * b.g) * (0.94 + 0.12 * a.r);
		float lane = texture(grain, vec2(p.x * 0.42, 0.7)).r * 0.55 + texture(grain, vec2(p.x * 1.9, 0.2)).r * 0.45;
		float down = texture(grain, vec2(p.x * 0.3 + 0.2, p.y * 0.07)).r;
		float run = smoothstep(0.55, 0.78, lane) * smoothstep(0.42, 0.66, down);
		k.col = mix(k.col, vec3(0.27, 0.235, 0.19), run * (0.12 + 0.42 * worn) * (0.35 + 0.65 * more));
		// the splash of the street along its foot; scuffs, indoors
		float foot = smoothstep(1.1, 0.0, p.y + 0.9 * (a.r - 0.5) + 0.4 * (b.r - 0.5));
		k.col = mix(k.col, vec3(0.2, 0.155, 0.11), foot * (0.2 + 0.5 * worn) * (0.45 + 0.55 * more));
		float crack = smoothstep(0.034, 0.008, texture(grain, p * 0.105 + 0.41 + 0.012 * (b.rg - 0.5)).b) * smoothstep(0.56, 0.68, blot);
		k.col *= 1.0 - 0.5 * crack;
		// where it has let go of the block behind it
		float gone = a.r * 0.45 + blot * 0.3 + b.r * 0.2 + c_of(p, 3.7).r * 0.05 + 0.075 * foot + 0.05 * worn;
		float edge = 0.735 - 0.035 * more;
		float off = smoothstep(edge, edge + 0.008, gone) * step(0.02, more + worn * 0.4);
		if (off > 0.0) {
			vec2 bk = p / vec2(0.4, 0.2);
			bk.x += 0.5 * mod(floor(bk.y), 2.0);
			vec2 j = abs(fract(bk) - 0.5);
			float joint = max(smoothstep(0.455, 0.48, j.x), smoothstep(0.41, 0.46, j.y));
			vec3 back = mix(vec3(0.36, 0.335, 0.3), vec3(0.22, 0.205, 0.19), joint) * (0.72 + 0.45 * b.g);
			back *= mix(0.55, 1.0, smoothstep(edge + 0.004, edge + 0.03, gone));
			k.col = mix(k.col, back, off);
		} else {
			k.col = mix(k.col, vec3(0.7, 0.68, 0.63), smoothstep(edge - 0.014, edge, gone) * more * 0.6);
		}
		k.rough = mix(0.8, 0.93, more);
		k.soak = 0.4;
		if (far < 14.0) {
			k.bump = slope(p, 1.9, 1.0) * mix(0.0008, 0.003, more);
		}
	} else if (kind == BLOCK) {
		vec2 bk = p / vec2(0.4, 0.2);
		bk.x += 0.5 * mod(floor(bk.y), 2.0) + o.x;
		vec2 id = floor(bk);
		vec2 j = abs(fract(bk) - 0.5);
		float joint = max(smoothstep(0.45, 0.48, j.x), smoothstep(0.4, 0.46, j.y));
		float tint = fract(sin(dot(mod(id, 61.0), vec2(12.99, 78.23))) * 437.5);
		k.col = paint * (0.72 + 0.3 * tint) * (0.75 + 0.45 * b.g);
		k.col = mix(k.col, vec3(0.24, 0.225, 0.2) * (0.7 + 0.5 * b.r), joint * 0.8);
		k.col = mix(k.col, k.col * vec3(0.5, 0.48, 0.42), smoothstep(0.5, 0.75, a.r) * (0.3 + 0.6 * worn));
		k.rough = 0.95;
		if (far < 14.0) {
			k.bump = slope(p, 1.7, 1.0) * 0.004;
		}
	} else if (kind == LINO) {
		vec2 t = p / 0.32;
		vec2 id = floor(t);
		vec2 j = abs(fract(t) - 0.5);
		float check = mod(id.x + id.y, 2.0);
		k.col = mix(paint, paint * vec3(0.62, 0.66, 0.68), check * more);
		k.col *= 0.9 + 0.2 * fract(sin(dot(mod(id, 53.0), vec2(9.1, 47.7))) * 831.1);
		float joint = max(smoothstep(0.475, 0.495, j.x), smoothstep(0.475, 0.495, j.y)) * smoothstep(0.02, 0.006, fwidth(t.x));
		k.col *= 1.0 - 0.45 * joint;
		// walked grey down the middle, and here and there a tile gone
		float dirt = smoothstep(0.38, 0.72, texture(grain, p * 0.045 + 0.3).r * 0.6 + a.r * 0.25 + b.r * 0.15);
		k.col = mix(k.col, vec3(0.15, 0.13, 0.105), dirt * (0.2 + 0.55 * worn));
		k.col *= 1.0 - 0.35 * smoothstep(0.6, 0.8, b.r * 0.6 + a.r * 0.4) * (0.4 + worn);
		float lost = step(1.0 - 0.012 - 0.05 * worn * worn, fract(sin(dot(mod(id, 71.0), vec2(31.7, 17.3))) * 1731.7));
		k.col = mix(k.col, vec3(0.17, 0.155, 0.135) * (0.7 + 0.5 * b.g), lost);
		k.rough = mix(0.3 + 0.45 * dirt, 0.95, lost);
		k.soak = 0.2;
	} else if (kind == CEILING) {
		vec2 t = p / vec2(0.61, 0.61);
		vec2 j = abs(fract(t) - 0.5);
		float bar = max(step(0.478, j.x), step(0.478, j.y));
		float pit = smoothstep(0.62, 0.78, texture(grain, p * 3.1).g);
		k.col = paint * (1.0 - 0.35 * pit);
		float wetted = texture(grain, p * 0.06 + 0.6).r * 0.62 + a.r * 0.26 + b.r * 0.12;
		float stain = smoothstep(0.585, 0.64, wetted) * 0.5 + smoothstep(0.585, 0.595, wetted) * smoothstep(0.62, 0.6, wetted) * 0.5;
		k.col = mix(k.col, vec3(0.36, 0.25, 0.13), stain * (0.25 + worn * 0.6));
		k.col *= 0.9 + 0.12 * a.r;
		k.col = mix(k.col, vec3(0.62, 0.62, 0.6), bar);
		k.rough = 0.95;
	} else if (kind == PLASTIC) {
		float dull = smoothstep(0.42, 0.78, a.r * 0.5 + b.r * 0.3 + c_of(p, 3.1).r * 0.2);
		k.col = paint * (0.9 + 0.16 * a.r);
		k.col = mix(k.col, mix(paint, vec3(0.23, 0.2, 0.16), 0.75), dull * (0.12 + 0.45 * worn));
		k.rough = 0.36 + 0.3 * dull + 0.2 * worn;
		k.soak = 0.12;
	} else if (kind == RUBBER) {
		k.col = mix(vec3(0.016, 0.016, 0.017), vec3(0.085, 0.07, 0.052), smoothstep(0.35, 0.75, a.r) * (0.4 + 0.6 * worn));
		k.rough = 0.86;
		k.soak = 0.2;
	} else if (kind == CARD) {
		k.col = mix(paint, paint * vec3(0.55, 0.5, 0.45), smoothstep(0.4, 0.75, a.r) * worn);
		k.col *= 0.88 + 0.2 * texture(grain, vec2(p.x * 6.0, p.y * 0.3) + o).g;
		k.rough = 0.95;
		k.soak = 0.6;
	} else if (kind == ENAMEL) {
		k.col = paint * (0.93 + 0.1 * b.r);
		float grime = smoothstep(0.44, 0.76, a.r * 0.45 + b.r * 0.25 + texture(grain, vec2(p.x * 1.4, p.y * 0.16) + o).r * 0.3 + 0.12 * smoothstep(0.3, 0.0, p.y));
		k.col = mix(k.col, k.col * vec3(0.5, 0.42, 0.33), grime * (0.1 + 0.7 * worn));
		k.rough = 0.32 + 0.35 * grime;
		k.metal = 0.05;
		k.soak = 0.1;
	} else if (kind == GLOW) {
		k.col = paint * 0.4;
		k.glow = paint * more * (1.0 - 0.35 * worn * a.r);
		k.rough = 0.4;
		k.soak = 0.0;
	} else if (kind == EARTH) {
		float st = texture(grain, p * 0.42 + o).b;
		k.col = paint * (0.55 + 0.6 * a.r) * (0.75 + 0.5 * b.g);
		k.col = mix(k.col, vec3(0.2, 0.19, 0.175) * (0.6 + 0.6 * b.r), smoothstep(0.42, 0.52, st) * smoothstep(0.4, 0.6, a.b));
		k.rough = 0.97;
		k.soak = 0.55;
		if (far < 14.0) {
			k.bump = slope(p + o, 0.8, 0.0) * 0.02 + slope(p, 2.7, 1.0) * 0.004;
		}
	} else if (kind == CLOTH) {
		float weave = texture(grain, p * 4.0 + o).g;
		k.col = paint * (0.78 + 0.35 * weave);
		k.col = mix(k.col, vec3(0.12, 0.09, 0.06), smoothstep(0.48, 0.75, a.r + 0.15 * (b.r - 0.5)) * (0.25 + 0.65 * worn));
		k.rough = 0.95;
		if (far < 10.0) {
			k.bump = slope(p + o, 0.7, 0.0) * 0.03;
		}
	} else {      // CONCRETE
		k.col = paint * (0.7 + 0.45 * a.r) * (0.8 + 0.35 * b.g);
		float crack = smoothstep(0.05, 0.012, texture(grain, p * 0.19 + o).b) * smoothstep(0.42, 0.6, a.r);
		k.col *= 1.0 - 0.65 * crack;
		k.col = mix(k.col, vec3(0.14, 0.11, 0.08), smoothstep(0.55, 0.8, b.r) * worn * 0.6);
		k.rough = 0.93;
		if (far < 14.0) {
			k.bump = slope(p + o, 1.6, 1.0) * 0.005;
		}
	}
	return k;
}
