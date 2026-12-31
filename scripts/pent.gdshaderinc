// What everything in the Penthouse shares (pent_kit.gd lays it): how it is lit.
// The lamps you see light it as lamps do. What they throw round corners, and
// what comes in at the glass off the storm and the city, was worked out once
// (tools/bake_penthouse.gd) and is kept in three small pictures of the whole
// place, a voxel each half metre, that every surface looks itself up in. And
// the light off the sky comes in through the wet glass, so the water running
// down the panes runs down the floors and the walls as well (`through`).
#include "causeway.gdshaderinc"
#include "pent_murk.gdshaderinc"

uniform sampler3D lamp_map : filter_linear, repeat_disable;     // the lamps' light, round every corner
uniform sampler3D way_map : filter_linear, repeat_disable;      // which way most of it comes from; how open the place is
uniform sampler3D pane_map : filter_linear, repeat_disable;     // what comes in at the glass: off the sky, off the streets, and the way across it comes
uniform vec3 map_at = vec3(-52.0, -1.75, -37.0);
uniform vec3 map_size = vec3(104.0, 13.5, 74.0);
uniform float left = 1.0;                                        // what the Bad Man has left of all of it
uniform float power = 1.0;                                       // the lamps', 0 to 1
uniform vec3 sky_col = vec3(0.30, 0.40, 0.62);                   // the storm's light at the glass
uniform vec3 street_col = vec3(0.95, 0.50, 0.20);                // the city's, from under
uniform float flash = 0.0;                                       // lightning
uniform float running = 0.0;                                     // how much water is coming down the glass
uniform float seen = 1.0;                                        // how much of all this there is (a bench with no pictures yet: 0)
uniform vec3 base_light = vec3(0.034, 0.032, 0.033);
uniform float bounce = 2.1;                                     // the lamps' light round the corners, against what it truly is
uniform float pool_on = 1.0;                                     // the lamps under the pool
uniform float ball_on = 1.0;                                     // the club's ball of looking-glass...
uniform vec3 ball_at = vec3(36.0, 5.5, 18.5);                    // ...where it hangs (or lies)...
uniform float ball_turn = 1.0;                                   // ...and whether it still goes round

varying vec3 v_world;
varying vec3 v_soft;          // x how far light wraps round it, y its sheen, z how open

const vec2 GLASS = vec2(50.0, 35.0);      // the panes: x and z either way

// Irradiance on a face looking along n, from an average and which way it leans.
float leaning(vec3 d, vec3 n) {
	float r = clamp(length(d), 0.0, 0.98);
	float q = 0.5 + 0.5 * dot(d / max(r, 1e-4), n);
	float p = 1.0 + 2.0 * r;
	float a = (1.0 - r) / (1.0 + r);
	return a + (1.0 - a) * (p + 1.0) * pow(max(q, 0.0), p);
}

// What the pool's water throws on the walls and the ceiling round it, and the
// club's ball on everything it can see.
vec3 thrown(vec3 w, vec3 n) {
	if (w.x < 26.2) { return vec3(0.0); }
	if (w.z < -4.0 && w.z > -26.5 && pool_on > 0.0) {
		vec3 at = vec3(clamp(w.x, 32.5, 45.5), -0.15, clamp(w.z, -19.0, -12.0));
		vec3 to = at - w;
		float d = length(to * vec3(1.0, 0.62, 1.0));
		float t = TIME * 0.022;
		vec2 q = w.xz * 0.115 + vec2(w.y, -w.y * 0.7) * 0.085;
		float a = 1.0 - abs(texture(relief, q + vec2(t, t * 0.6)).a * 2.0 - 1.0);
		float b = 1.0 - abs(texture(relief, q * 1.31 + vec2(-t * 0.9, t * 0.7) + 0.31).a * 2.0 - 1.0);
		float net = pow(a * b, 5.0) * 2.6;
		if (w.y < -0.14) {
			return vec3(0.30, 0.88, 0.88) * (0.30 + 0.85 * net) * pool_on * power;
		}
		float face = 0.22 + 0.78 * max(dot(n, normalize(to + vec3(0.0, -1.2, 0.0))), 0.0);
		return vec3(0.26, 0.80, 0.80) * (0.055 + 0.34 * net) * face / (1.0 + d * d * 0.045) * pool_on * power;
	}
	if (w.z > 4.0 && w.z < 24.6 && ball_on > 0.0 && (w.x < 43.95 || w.z < 14.95)) {
		vec3 d = w - ball_at;
		float l = length(d);
		d /= l;
		float lat = asin(clamp(d.y, -1.0, 1.0)) * 5.4;
		float row = floor(lat);
		float many = max(4.0, floor(34.0 * cos((row + 0.5) / 5.4)));
		float lon = (atan(d.z, d.x) / 6.2831853 + 0.5 + TIME * 0.011 * ball_turn + h11(row + 40.0)) * many;
		float cell = floor(lon);
		vec2 f = vec2((fract(lon) - 0.5) * 6.2831853 / many * cos(lat / 5.4), (fract(lat) - 0.5) / 5.4);
		float h = h11(mod(cell, many) * 3.7 + row * 17.0);
		float r = length(f) / 0.021;
		float spot = (1.0 - smoothstep(0.55, 1.0, r)) * step(0.35, h);
		vec3 c = h > 0.72 ? vec3(1.0, 0.34, 0.26) : vec3(1.0, 0.78, 0.55);
		return c * spot * max(dot(n, -d), 0.0) * 3.0 / (1.0 + l * l * 0.03) * ball_on * power;
	}
	return vec3(0.0);
}

// rgb the light a place gets that no lamp here throws straight at it; a how open it is.
vec4 round_about(vec3 w, vec3 n) {
	vec3 q = (w + n * 0.42 - map_at) / map_size;
	vec3 lamp = texture(lamp_map, q).rgb;
	vec4 way = texture(way_map, q);
	vec4 pane = texture(pane_map, q);
	vec3 ld = way.xyz * 2.0 - 1.0;
	vec2 pd = pane.zw * 2.0 - 1.0;
	vec3 c = lamp * leaning(ld, n) * power * bounce;
	float cool = pane.x * pane.x * leaning(vec3(pd.x, 0.30, pd.y) * 0.85, n);
	float warm = pane.y * pane.y * leaning(vec3(pd.x, -0.42, pd.y) * 0.85, n);
	c += sky_col * cool * (1.0 + flash * 9.0) + street_col * warm;
	return vec4((c * seen + base_light * (0.30 + 0.70 * way.a) * (0.72 + 0.28 * n.y) + thrown(w, n)) * left, mix(1.0, way.a, seen));
}

// The storm's light through the glass: what the water on it does to it by the
// time it gets here. w where, l the way to the light.
float through(vec3 w, vec3 l) {
	if (running < 0.01) { return 1.0; }
	vec2 g = vec2(l.x > 0.0 ? GLASS.x : -GLASS.x, l.z > 0.0 ? GLASS.y : -GLASS.y);
	vec2 t = (g - w.xz) / vec2(abs(l.x) < 1e-3 ? 1e-3 : l.x, abs(l.z) < 1e-3 ? 1e-3 : l.z);
	float s = min(t.x, t.y);
	vec3 h = w + l * s;
	vec2 p = vec2(t.x < t.y ? h.z : h.x, h.y);
	// thick and thin in the water going down the glass, each a lens: a bright line
	// down the middle of a run of it, the dark it took that from either side
	float t0 = TIME;
	float wob = (texture(relief, vec2(p.x * 0.13, p.y * 0.05 + t0 * 0.017)).a - 0.5) * 0.35;
	float a = texture(relief, vec2(p.x * 0.31 + wob, p.y * 0.035 + t0 * 0.050)).a;
	float b = texture(relief, vec2(p.x * 0.83 - wob * 0.7, p.y * 0.060 + t0 * 0.115) + 0.37).a;
	float ra = 1.0 - abs(a * 2.0 - 1.0);
	float rb = 1.0 - abs(b * 2.0 - 1.0);
	float bright = ra * ra * ra * 0.75 + rb * rb * rb * 0.55;
	float soft = 1.0 / (1.0 + s * 0.045);
	return max(0.0, 1.0 + running * soft * (bright - 0.50) * 1.15);
}

// (the kits' own way of lighting, as the engine's, but for the water on the
// glass and the nap of a cloth)
void light() {
	float a = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL && a > 0.002) {
		a *= through(v_world, normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz));
	}
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 1e-3);
	float wrap = v_soft.x;
	float d = max(nl + wrap, 0.0) / ((1.0 + wrap) * (1.0 + wrap));
	float sheen = v_soft.y * pow(1.0 - nv, 3.0) * max(nl * 0.7 + 0.3, 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * a * (d + sheen) / PI * (1.0 - METALLIC);
	if (nl > 0.0 && a > 1e-4) {                // (most lamps, at most places, are out of reach)
		vec3 h = normalize(LIGHT + VIEW);
		float nh = max(dot(NORMAL, h), 0.0);
		float lh = max(dot(LIGHT, h), 0.0);
		float r = max(ROUGHNESS * ROUGHNESS, 0.0035);
		float r2 = r * r;
		float k = nh * nh * (r2 - 1.0) + 1.0;
		float D = r2 / (PI * k * k);
		float V = 0.25 / (mix(nl, 1.0, r * 0.5) * mix(nv, 1.0, r * 0.5));
		float f = pow(1.0 - lh, 5.0);
		vec3 f0 = mix(vec3(0.04 * (1.0 - 0.75 * wrap)), ALBEDO, METALLIC);
		vec3 F = f0 + (vec3(1.0) - f0) * f * (1.0 - 0.8 * step(0.01, wrap));
		// (no brighter than a lamp itself: past that a thin edge of brass blazed and went out as you moved)
		SPECULAR_LIGHT += min(LIGHT_COLOR * a * min(D * V, 60.0) * F * nl * SPECULAR_AMOUNT, vec3(5.0));
	}
}

// ---- what things are made of ----

struct Stuff {
	vec3 col;
	float rough;
	float metal;
	float spec;
	vec2 lean;         // how it leans, along the face and down it
	float wrap;        // cloth: how far light goes round it
	float sheen;       // ...and its nap against the light
	vec3 glow;
};

// A vein: a long wandering line where a noise drawn out along `way` passes
// through its middle, never thinner than a pixel, only fainter.
float vein(vec2 p, float way_, float scale, float w, float off) {
	vec2 a = vec2(cos(way_), sin(way_));
	vec2 q = vec2(dot(p, a) * 0.27, dot(p, vec2(-a.y, a.x))) * scale + off;
	vec2 wob = (texture(relief, p * scale * 0.8 + 0.3).ba - 0.5) * vec2(0.05, 0.16);
	float n = texture(relief, q + wob).a + (texture(grain, p * scale * 1.9 + off).r - 0.5) * 0.07;
	float px = fwidth(n);
	float d = abs(n - 0.5);
	return (1.0 - smoothstep(w * 0.25, w + px, d)) * clamp(w * 1.6 / (w + px), 0.0, 1.0);
}

// Slabs laid edge to edge, each the mirror of the next: where on its slab this
// is, and (z) how far from its edge.
vec3 matched(vec2 p, float wide, float tall) {
	float i = floor(p.x / wide);
	float x = p.x - i * wide;
	float j = floor(p.y / tall);
	float y = p.y - j * tall;
	float e = min(min(x, wide - x), min(y, tall - y));
	if (mod(i, 2.0) > 0.5) { x = wide - x; }
	if (mod(j, 2.0) > 0.5) { y = tall - y; }
	return vec3(x + floor(i * 0.5) * 3.7, y + floor(j * 0.5) * 5.3, e);
}

Stuff marble(vec2 p, vec3 base, vec3 line_a, vec3 line_b, float own, float busy) {
	Stuff s;
	vec2 o = vec2(own * 7.3, own * 3.1);
	float cloud = texture(relief, p * 0.10 + o).a;
	float cloud2 = texture(relief, p * 0.37 + o.yx).a;
	float fine = texture(grain, p * 0.9 + o).r;
	float way_ = 0.75 + (texture(relief, p * 0.03 + o).a - 0.5) * 1.6;
	vec3 col = base * mix(0.74, 1.28, smoothstep(0.25, 0.75, cloud * 0.55 + cloud2 * 0.30 + fine * 0.15));
	float a = vein(p, way_, 0.23, 0.010, own) * smoothstep(0.30, 0.62, cloud2);
	float b = vein(p, way_ + 0.9, 0.41, 0.008, own + 0.4) * smoothstep(0.46, 0.66, cloud);
	float c = vein(p, way_ - 0.35, 0.80, 0.009, own + 0.7) * smoothstep(0.42, 0.70, cloud2) * busy;
	col = mix(col, line_b, clamp(c * 0.5 + b * 0.45, 0.0, 1.0));
	col = mix(col, line_a, a * (0.35 + 0.65 * fine));
	// (what lies just under the skin, either side of a vein)
	col = mix(col, line_b, vein(p, way_, 0.23, 0.055, own) * 0.13 * busy);
	s.col = col;
	s.rough = 0.085 + 0.05 * cloud2;
	s.metal = 0.0;
	s.spec = 0.55;
	s.lean = (texture(relief, p * 0.045).rg - 0.5) * 0.012;
	s.wrap = 0.0;
	s.sheen = 0.0;
	s.glow = vec3(0.0);
	return s;
}

// A leaf of veneer: x across the grain, y along it. The rings come out as arches
// one over another up the middle of each leaf, and each leaf is its neighbour's mirror.
vec3 veneer(vec2 p, vec3 paint, float own, float leaf, float far, out float gloss) {
	float i = floor(p.x / leaf);
	float x = p.x - i * leaf;
	if (mod(i, 2.0) > 0.5) { x = leaf - x; }
	float pair = floor(i * 0.5);
	vec2 q = vec2(x, p.y + pair * 1.7 + own * 13.0);
	float slow = texture(relief, vec2(q.x * 0.30, q.y * 0.055) + own).a;
	float mid = texture(grain, vec2(q.x * 0.8, q.y * 0.05) + own * 0.7).r;
	float k = q.x / leaf;
	float v = q.y * 0.16 + (k - 0.12) * (k - 0.12) * 1.9 + (slow - 0.5) * 1.3 + (mid - 0.5) * 0.22;
	float ring = fract(v * 11.0);
	float px = fwidth(v * 11.0);
	float line_ = smoothstep(0.0, 0.65, ring) * (1.0 - smoothstep(0.80, 1.0, ring));
	line_ = mix(line_, 0.62, smoothstep(0.15, 0.7, px));
	float pore = texture(grain, vec2(q.x * 6.0, q.y * 0.36) + own).g;
	float streak = texture(grain, vec2(q.x * 2.6, q.y * 0.11) + own * 1.9).r;
	float ribbon = texture(relief, vec2(q.x * 0.5, q.y * 0.35) + own * 3.0).a;
	vec3 col = paint * mix(vec3(0.66, 0.60, 0.57), vec3(1.10), line_ * 0.55 + streak * 0.45);
	col *= 0.86 + 0.28 * mix(pore, 0.5, smoothstep(4.0, 12.0, far));
	col *= 0.84 + 0.34 * ribbon;
	gloss = 0.17 + 0.10 * (1.0 - line_) + 0.05 * ribbon;
	return col;
}
