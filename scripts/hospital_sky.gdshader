shader_type sky;

// The sky over the hospital: the eye of the typhoon. Overhead it is open, pale
// and quiet; all round, the wall of the storm stands up off the horizon and
// goes slowly round. `eye` 1 is that; at 0 the wall has closed over the top.
// (The names the weather greys a sky by are the maps' own: weather.gd _apply_sky.)
uniform vec3 zenith : source_color = vec3(0.60, 0.65, 0.73);
uniform vec3 horizon : source_color = vec3(0.30, 0.32, 0.37);
uniform vec3 glow : source_color = vec3(0.90, 0.80, 0.79);
uniform vec3 ground : source_color = vec3(0.16, 0.16, 0.18);
uniform vec3 cloud_lit : source_color = vec3(0.74, 0.72, 0.75);
uniform vec3 cloud_dark : source_color = vec3(0.15, 0.16, 0.21);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float coverage = 0.5;
uniform float sun_amt = 1.0;
uniform float eye : hint_range(0, 1) = 1.0;
uniform float spin = 0.0;            // how far round it has gone (hospital.gd turns it, quicker as it shuts)
// ...and at 0 there is no air over it at all: he froze that and dropped it
// (rain_sky.gd), and what is up there is space, through a hole with the lit
// edge of the air all round it, as it is from up there. It comes back from that in.
uniform float air : hint_range(0, 1) = 1.0;
uniform float drift = 0.0;           // how far round the stars have gone (about the sun, which stays where the light is)

vec3 hash3(vec3 p) {
	vec3 q = fract(p * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yxx) * q.zyx);
}

// One to a cell of a cube round you, most of them too faint to see.
vec3 stars(vec3 d, float n, float size, float rare) {
	vec3 a = abs(d);
	vec2 uv;
	float face;
	if (a.x > a.y && a.x > a.z) { uv = d.zy / a.x; face = d.x > 0.0 ? 1.0 : 2.0; }
	else if (a.y > a.z) { uv = d.xz / a.y; face = d.y > 0.0 ? 3.0 : 4.0; }
	else { uv = d.xy / a.z; face = d.z > 0.0 ? 5.0 : 6.0; }
	uv = (uv * 0.5 + 0.5) * n;
	vec3 h = hash3(vec3(floor(uv), face * 17.0 + n));
	vec3 k = hash3(vec3(floor(uv) + 71.0, face * 31.0 + n));
	float r = length(fract(uv) - (0.2 + 0.6 * h.xy)) * 2.0 / n;
	float b = pow(h.z, rare);
	float core = exp(-r * r / (size * size));
	return mix(vec3(0.70, 0.83, 1.0), vec3(1.0, 0.84, 0.66), k.x * k.x) * core * b;
}

float billow(vec2 p) {
	return texture(cloud_noise, p).r * 0.6 + texture(cloud_noise, p * 2.6 + 0.37).r * 0.28 + texture(cloud_noise, p * 6.3).r * 0.12;
}

// The few that are near: a hard point, with the glare of it drawn out in a cross.
vec3 bright(vec3 d, float n) {
	vec3 a = abs(d);
	vec2 uv;
	float face;
	if (a.x > a.y && a.x > a.z) { uv = d.zy / a.x; face = d.x > 0.0 ? 1.0 : 2.0; }
	else if (a.y > a.z) { uv = d.xz / a.y; face = d.y > 0.0 ? 3.0 : 4.0; }
	else { uv = d.xy / a.z; face = d.z > 0.0 ? 5.0 : 6.0; }
	uv = (uv * 0.5 + 0.5) * n;
	vec3 h = hash3(vec3(floor(uv) + 13.0, face * 23.0 + n));
	vec2 v = abs(fract(uv) - (0.25 + 0.5 * h.xy)) * 2.0 / n;
	float b = 0.25 + 1.6 * h.z * h.z * h.z;
	float r = length(v);
	vec3 tint = mix(vec3(0.55, 0.74, 1.0), vec3(1.0, 0.72, 0.46), step(0.72, fract(h.x * 9.1)));
	float cross_ = exp(-v.x / 0.0007) * exp(-v.y / (0.010 * b)) + exp(-v.y / 0.0007) * exp(-v.x / (0.010 * b));
	return (vec3(1.0) * exp(-r * r / 4.4e-6) * 5.0 + tint * (cross_ * 0.9 + 0.10 * exp(-r / 0.005))) * b;
}

// The lie of the ground on it: which way it slopes, in pits, `n` of them across.
vec2 pits(vec2 at, float n, float rare) {
	vec2 p = at * n;
	vec2 c = floor(p);
	vec2 slope = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = c + vec2(float(x), float(y));
		vec3 h = hash3(vec3(o + 40.0, n));
		vec2 to = p - (o + 0.2 + 0.6 * h.xy);
		float wide = mix(0.10, 0.62, pow(h.z, rare));
		float r = length(to) / wide;
		if (r < 1.9) {
			slope += to / (length(to) + 1e-4) * (r < 1.0 ? smoothstep(0.35, 0.92, r) * 1.5 : -0.8 * exp((1.0 - r) * 5.0) * (1.9 - r));
		}
	}
	return slope;
}

// The moon, close: hung in the gap between the tower and the west wing, half of
// it lit and half of it only by what comes back off the world.
const vec3 MOON = vec3(-0.473, 0.743, -0.473);
const float MOON_R = 0.205;
vec4 moon(vec3 d, vec3 to_sun_dir) {
	vec3 m = normalize(MOON);
	float b = dot(d, m);
	if (b < 0.95) return vec4(0.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), m));
	vec3 up = cross(m, right);
	vec2 p = vec2(dot(d, right), dot(d, up)) / sin(MOON_R);
	float r = length(p);
	float on = 1.0 - smoothstep(0.994, 1.002, r);
	if (on <= 0.0) return vec4(0.0);
	float z = sqrt(max(1.0 - r * r, 0.0));
	vec3 n = right * p.x + up * p.y - m * z;
	vec2 at = vec2(atan(p.x, z + 0.02), asin(clamp(p.y, -1.0, 1.0)));
	float seas = smoothstep(0.42, 0.66, texture(cloud_noise, at * 0.13 + vec2(0.31, 0.12)).r * 0.75 + texture(cloud_noise, at * 0.5 + 0.7).r * 0.25);
	float grain = texture(cloud_noise, at * 1.9).r;
	vec2 slope = pits(at, 2.6, 2.0) * 0.55 + pits(at + 3.7, 7.0, 2.6) * 0.5 * (1.0 - 0.55 * seas) + pits(at + 9.1, 19.0, 2.2) * 0.4 * (1.0 - 0.6 * seas);
	vec3 bent = normalize(n - (right * slope.x + up * slope.y) * 0.5);
	float day = smoothstep(-0.04, 0.10, dot(n, to_sun_dir));
	float lit = clamp(dot(bent, to_sun_dir), 0.0, 1.0) * day;
	vec3 stuff = mix(vec3(0.80, 0.78, 0.74), vec3(0.37, 0.37, 0.40), seas) * (0.72 + 0.56 * grain);
	vec3 col = stuff * (lit * 1.25 + vec3(0.010, 0.017, 0.030) * (0.35 + 0.65 * z));
	return vec4(col, on);
}

vec3 space(vec3 d, vec3 to_sun_dir) {
	vec4 near = moon(d, to_sun_dir);
	float s = dot(d, to_sun_dir);
	vec3 col = vec3(0.0);
	if (near.a < 1.0) {
		// (round the sun they go, slowly)
		vec3 e = d * cos(drift) + cross(to_sun_dir, d) * sin(drift) + to_sun_dir * s * (1.0 - cos(drift));
		// the river of it, across the top, and the heart of that, where it is thick with them
		vec3 pole = normalize(vec3(0.62, 0.28, -0.73));
		float off = dot(e, pole);
		vec3 u = normalize(vec3(0.0, 1.0, 0.0) - pole * pole.y);          // (where it is highest: it is joined to itself under the ground)
		float along = atan(dot(e, cross(pole, u)), dot(e, u));
		vec2 q = vec2(along * 0.34, off * 0.62);
		vec2 bend = vec2(texture(cloud_noise, q * 0.9 + 0.13).r, texture(cloud_noise, q * 0.9 + 0.57).r) - 0.5;
		float n = texture(cloud_noise, q * 0.8 + bend * 0.05).r * 0.55 + texture(cloud_noise, q * 2.3 + bend * 0.12 + 0.2).r * 0.45;
		float fine = texture(cloud_noise, q * 5.3 + bend * 0.2).r;
		float band = exp(-off * off * 9.0);
		float heart = exp(-off * off * 30.0) * exp(-(along - 0.25) * (along - 0.25) * 1.6);
		float lane = smoothstep(0.40, 0.78, texture(cloud_noise, q * vec2(1.2, 2.1) + bend * 0.08 + 0.61).r * 0.62 + fine * 0.38) * exp(-off * off * 60.0);
		float thick = smoothstep(0.25, 0.85, n);
		col = mix(vec3(0.05, 0.08, 0.19), vec3(0.26, 0.23, 0.25), exp(-off * off * 30.0)) * band * thick * 0.62;
		col += vec3(1.0, 0.74, 0.48) * heart * thick * 0.40;
		col *= 1.0 - 0.88 * lane;
		// clouds of it alight, a few, wide and faint, in the colours those burn
		float red = smoothstep(0.50, 0.92, texture(cloud_noise, q * 0.55 + bend * 0.07 + vec2(0.83, 0.29)).r) * exp(-off * off * 6.0);
		float blue = smoothstep(0.48, 0.95, texture(cloud_noise, q * 0.48 + bend * 0.07 + vec2(0.18, 0.66)).r) * exp(-off * off * 3.5);
		col += (vec3(0.80, 0.16, 0.34) * red + vec3(0.06, 0.32, 0.55) * blue) * (0.25 + 0.75 * n * fine * 2.0) * (1.0 - 0.6 * lane) * 0.55;
		// and the stars
		col += stars(e, 26.0, 0.0017, 7.0) * 7.0;
		col += stars(e, 70.0, 0.0012, 6.0) * 3.4;
		col += stars(e, 150.0, 0.0010, 3.0) * 1.2 * (0.25 + 1.3 * band) * (1.0 - 0.7 * lane);
		col += bright(e, 5.0);
		// the sun, with nothing in front of it: a hard white hole, and its own fire standing off it
		vec3 sr = normalize(cross(vec3(0.0, 1.0, 0.0), to_sun_dir));
		vec2 sp = vec2(dot(d, sr), dot(d, cross(to_sun_dir, sr)));
		float away = acos(clamp(s, -1.0, 1.0));
		float round_ = atan(sp.y, sp.x);
		float fire = texture(cloud_noise, vec2(round_ / 6.28318 * 2.0, away * 0.5)).r;
		float ray = pow(abs(cos(round_ * 3.0 + 0.4)), 90.0) * exp(-away / 0.085) + pow(abs(cos(round_ * 2.0 - 0.5)), 300.0) * exp(-away / 0.05) * 0.6;
		col += s > 0.0 ? vec3(1.0, 0.98, 0.95) * (smoothstep(0.0200, 0.0186, away) * 40.0 + exp(-max(away - 0.019, 0.0) / 0.010) * 2.6 + ray * 0.9)
				+ vec3(0.80, 0.88, 1.0) * exp(-max(away - 0.019, 0.0) / 0.065) * (0.15 + 0.5 * fire) : vec3(0.0);
	}
	return mix(col, near.rgb, near.a);
}

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	float el = asin(up);                                  // 0 the horizon, 1.57 overhead
	float az = atan(d.z, d.x) / 6.28318;
	// the open sky in the eye, a high thin cloud over it
	vec3 open = mix(glow, zenith, smoothstep(0.75, 1.45, el));
	vec2 hp = d.xz / (up + 0.25) * 0.16 + spin * 0.05;
	float thin = smoothstep(0.42, 0.8, billow(hp));
	open = mix(open, cloud_lit * 1.12, thin * 0.5);
	float to_sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
	open += glow * pow(to_sun, 9.0) * 0.35 * sun_amt;
	// the wall of the storm: tier over tier of it, sheared round as it climbs
	vec2 q = vec2(az * 3.0 + spin + el * 0.22, el * 0.62);
	float n = billow(q);
	float n2 = billow(q * vec2(2.0, 1.7) + vec2(spin * 0.7, 0.4));
	float over = billow(q + vec2(0.004, 0.035));
	float lit = clamp((over - n) * 5.0 + 0.42, 0.0, 1.0);
	float top = mix(1.95, 0.72, eye) + (billow(vec2(az * 2.0 + spin, 0.3)) - 0.5) * 0.5;
	float edge = el + (n2 - 0.5) * 0.34;
	float wall = 1.0 - smoothstep(top - 0.10, top + 0.13, edge);
	float lip = smoothstep(top - 0.42, top + 0.04, edge) * eye;          // (its rim catches the light from the eye)
	vec3 body = mix(cloud_dark, cloud_lit, clamp(lit * 0.5 * smoothstep(-0.1, 0.9, el) + lip * 0.55 + (n - 0.5) * 0.25, 0.0, 1.0));
	body = mix(horizon, body, smoothstep(0.0, 0.34, el));
	vec3 col = mix(open, body, wall);
	if (air < 0.999) {
		float z = acos(up);
		float hole = mix(1.12, -0.3, air);                // (at its widest it is down to the roofs)
		float ragged = z + (billow(vec2(az * 2.0 + spin * 2.0, 0.7 + z * 0.12)) - 0.5) * mix(0.10, 0.55, smoothstep(0.0, 0.5, air));
		float bare = 1.0 - smoothstep(hole - 0.05, hole + 0.02, ragged);
		vec3 out_there = AT_CUBEMAP_PASS ? vec3(0.004, 0.005, 0.009) : space(d, LIGHT0_DIRECTION);
		// (its edge, where there is just enough of it to be blue: thin, and lit from one side; and over that the faint green the top of it gives off)
		float h = hole - ragged;
		float side = 0.55 + 0.45 * dot(normalize(d.xz + vec2(1e-4)), normalize(LIGHT0_DIRECTION.xz));
		vec3 rim = h > 0.0 ? vec3(0.10, 0.36, 1.0) * exp(-h / 0.075) * 0.9 + vec3(0.62, 0.84, 1.0) * exp(-h / 0.018) * 0.9 + vec3(0.08, 0.30, 0.18) * exp(-pow((h - 0.15) / 0.012, 2.0)) * 0.13
				: (vec3(0.30, 0.58, 1.0) * 0.5 + vec3(0.62, 0.84, 1.0) * 0.6) * exp(h / 0.07);
		col = mix(col * mix(0.30, 1.0, air), out_there, bare) + rim * mix(0.45, 1.0, side) * (1.0 - smoothstep(0.75, 1.0, air));
	}
	col = mix(col, ground, smoothstep(0.0, -0.1, up));
	COLOR = col;
}
