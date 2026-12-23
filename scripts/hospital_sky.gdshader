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
// (rain_sky.gd), and what is up there is space. It comes back from the horizon in.
uniform float air : hint_range(0, 1) = 1.0;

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

vec3 space(vec3 d, vec3 to_sun_dir) {
	vec3 col = vec3(0.0012, 0.0016, 0.0032);
	// the river of it, across the top
	vec3 pole = normalize(vec3(0.52, 0.30, -0.80));
	float off = dot(d, pole);
	vec3 u = normalize(vec3(0.0, 1.0, 0.0) - pole * pole.y);          // (where it is highest: it is joined to itself under the ground)
	vec2 q = vec2(atan(dot(d, cross(pole, u)), dot(d, u)) * 0.34, off * 0.62);
	float n = texture(cloud_noise, q).r * 0.6 + texture(cloud_noise, q * 3.1 + 0.2).r * 0.4;
	float band = exp(-off * off * 11.0);
	float lane = smoothstep(0.42, 0.62, texture(cloud_noise, q * 1.7 + 0.61).r) * exp(-off * off * 60.0);
	col += mix(vec3(0.10, 0.12, 0.19), vec3(0.24, 0.19, 0.17), exp(-off * off * 40.0)) * band * smoothstep(0.30, 0.78, n) * (1.0 - 0.8 * lane) * 0.62;
	col += stars(d, 24.0, 0.0015, 9.0) * 6.0;
	col += stars(d, 64.0, 0.0010, 8.0) * 2.4;
	col += stars(d, 140.0, 0.0009, 4.0) * 0.8 * (0.2 + band);
	// and the sun, with nothing in front of it
	float s = dot(d, to_sun_dir);
	col += vec3(1.0, 0.97, 0.92) * (smoothstep(0.99988, 0.99992, s) * 30.0 + pow(max(s, 0.0), 2600.0) * 1.8 + pow(max(s, 0.0), 160.0) * 0.12);
	return col;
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
		float hole = mix(2.1, -0.3, air);
		float ragged = z + (billow(vec2(az * 2.0 + spin * 2.0, 0.7 + z * 0.12)) - 0.5) * 0.55 * smoothstep(0.0, 0.5, air);
		float bare = 1.0 - smoothstep(hole - 0.13, hole + 0.02, ragged);
		vec3 out_there = AT_CUBEMAP_PASS ? vec3(0.004, 0.005, 0.009) : space(d, LIGHT0_DIRECTION);
		// (its edge, where there is just enough of it to be blue)
		float rim = exp(-pow((ragged - hole + 0.02) / 0.085, 2.0)) * smoothstep(0.0, 0.12, air);
		col = mix(col * mix(0.35, 1.0, air), out_there, bare) + vec3(0.16, 0.40, 0.85) * rim * 0.75;
	}
	col = mix(col, ground, smoothstep(0.0, -0.1, up));
	COLOR = col;
}
