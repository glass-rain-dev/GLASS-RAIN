shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
// The towers round the Penthouse, each a box or a few set back one on another
// (pent_city.gd), its windows worked out here: how each is glazed, who is still
// up, the rooms behind the nearest of them, the haze between. INSTANCE_CUSTOM:
// its number, how it is built, how much of it is lit, what lights its crown.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.0;
uniform vec3 bolt = vec3(0.5, 0.35, -0.7);
uniform float storm = 0.0;
#include "pent_murk.gdshaderinc"
varying flat vec4 own;
varying flat vec3 size;
varying flat vec3 nrm;
varying vec3 at;
varying vec3 world;

float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 h23(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }

void vertex() {
	own = INSTANCE_CUSTOM;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = (VERTEX + vec3(0.5)) * size;
	nrm = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 lamp_col(float h) {
	return h < 0.62 ? mix(vec3(1.0, 0.62, 0.30), vec3(1.0, 0.76, 0.48), h * 1.6) : (h < 0.90 ? vec3(0.80, 0.90, 1.0) : (h < 0.96 ? vec3(0.55, 0.80, 1.0) : vec3(1.0, 0.45, 0.35)));
}

void fragment() {
	float far = length(world - CAMERA_POSITION_WORLD);
	vec3 col = vec3(0.0);
	float seed = own.x * 97.0;
	float dark = step(h11(floor(world.x / 176.0) * 7.0 + floor(world.z / 144.0) * 13.0 + 3.0), 0.42 * smoothstep(0.7, 1.0, storm));      // (whole districts out, in the gale)
	if (abs(nrm.y) < 0.5) {
		bool xs = abs(nrm.x) > 0.5;
		float wide = xs ? size.z : size.x;
		vec2 p = vec2(xs ? at.z : at.x, size.y - at.y);
		int how = int(own.y * 5.0);
		vec2 cell = vec2(how == 1 ? 6.4 : (how == 3 ? 2.2 : 3.2), how == 2 ? 3.4 : 3.8);
		cell.x = wide / max(floor(wide / cell.x), 1.0);
		vec2 half_ = how == 0 ? vec2(0.27, 0.30) : (how == 1 ? vec2(0.48, 0.24) : (how == 2 ? vec2(0.45, 0.42) : (how == 3 ? vec2(0.27, 0.46) : vec2(0.36, 0.34))));
		vec2 q = p / cell;
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5;
		vec2 px = max(fwidth(q), vec2(1e-4));
		float side = float(xs) + 2.0 * step(0.0, nrm.x + nrm.z);
		vec3 h = h23(id + vec2(seed + side * 31.0, seed * 0.37));
		// an office floor is lit all along or not at all; a flat by itself
		float floor_ = h21(vec2(id.y * 1.7 + seed, side));
		float group = h21(vec2(floor(id.x / 3.0) + side * 17.0, id.y + seed * 1.3));
		float lit = own.z * (1.0 - dark);
		float on = how == 1 || how == 2 ? max(step(floor_, lit * 0.55) * step(h.x, 0.86), step(group, lit * 0.45)) : step(h.x, lit);
		vec2 w = smoothstep(half_ + px * 0.5, half_ - px * 0.5, abs(f));
		float pane = w.x * w.y;
		vec3 lc = lamp_col(how == 1 || how == 2 ? floor_ * 0.7 + 0.28 : h.y);
		float power = mix(0.35, 1.5, h.z * h.z) * (0.75 + 0.5 * h21(vec2(id.y, seed)));
		// the room: its lamp up by the ceiling, what stands in it dark along the bottom
		float inside = mix(1.25, 0.55, smoothstep(-half_.y, half_.y, f.y));
		float stuff = step(h21(floor(vec2(p.x * 1.3, 0.0)) + h.xy * 9.0), 0.55) * smoothstep(half_.y * (0.1 + 0.6 * h.y), half_.y * (0.25 + 0.6 * h.y), f.y);
		float near = 1.0 - smoothstep(90.0, 260.0, far);
		inside *= 1.0 - 0.65 * stuff * near;
		float blind = step(h.y, 0.3) * step(f.y, -half_.y + half_.y * 1.6 * h.z);
		inside = mix(inside, 0.55, blind * near);
		vec3 one = lc * on * pane * power * inside * 0.85;
		// what it all comes to when a window is less than a dot
		vec3 all_ = mix(vec3(1.0, 0.72, 0.44), vec3(0.8, 0.86, 1.0), how == 1 || how == 2 ? 0.55 : 0.15) * lit * 0.62 * (how == 1 || how == 2 ? 0.55 : 1.0) * half_.x * half_.y * 4.0 * 0.62;
		all_ *= 0.55 + 0.9 * h21(vec2(floor(id.y / 4.0) + seed, side));
		col += mix(one, all_, smoothstep(0.35, 0.95, max(px.x, px.y)));
		// the wall itself, and the glass: next to nothing, but the city under it
		vec3 wall = mix(vec3(0.010, 0.0095, 0.0105), vec3(0.022, 0.017, 0.014), h11(seed + 5.0));
		float under = exp(-max(world.y + 300.0, 0.0) / 80.0);
		wall += vec3(0.060, 0.033, 0.016) * under * h11(seed + 2.0);
		col += wall * (1.0 - pane * 0.7) * (0.8 + 0.4 * texture(grain, p * 0.02 + own.x).r);
		// its crown, lit from the ledge under it
		if (own.w > 0.02) {
			float d = p.y;
			vec3 cc = own.w < 0.5 ? vec3(1.0, 0.66, 0.34) : (own.w < 0.75 ? vec3(0.65, 0.80, 1.0) : vec3(1.0, 0.86, 0.66));
			float rib = 0.6 + 0.4 * smoothstep(0.5, 0.2, abs(fract(p.x / 3.0) - 0.5));
			col += cc * exp(-max(17.0 - d, 0.0) / 7.0) * step(d, 17.0) * 0.55 * rib * (1.0 - dark);
			col += cc * smoothstep(0.35, 0.0, abs(d - 17.3)) * 0.9 * (1.0 - dark);
		}
		// the lightning down its face
		float face = max(dot(nrm, normalize(bolt)), 0.0) * 0.8 + 0.12;
		col += vec3(0.42, 0.52, 0.86) * flash * face * (0.05 + 0.10 * pane);
	} else {
		col = vec3(0.007, 0.0065, 0.0075) + vec3(0.42, 0.52, 0.86) * flash * 0.05;
	}
	// the air between: thicker lower down, where the streets light it
	float low = smoothstep(40.0, -300.0, world.y);
	float thick = mix(0.00135, 0.0052, low) * mix(1.0, 2.6, storm);
	float air = 1.0 - exp(-max(far - 30.0, 0.0) * thick);
	vec3 haze = mix(vec3(0.026, 0.021, 0.022), vec3(0.120, 0.066, 0.034), low * low) * mix(1.0, 0.72, storm);
	haze += vec3(0.42, 0.52, 0.86) * flash * 0.10;
	ALBEDO = mix(col, haze, air) * out_there(world, CAMERA_POSITION_WORLD);
}
