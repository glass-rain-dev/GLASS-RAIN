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

float billow(vec2 p) {
	return texture(cloud_noise, p).r * 0.6 + texture(cloud_noise, p * 2.6 + 0.37).r * 0.28 + texture(cloud_noise, p * 6.3).r * 0.12;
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
	col = mix(col, ground, smoothstep(0.0, -0.1, up));
	COLOR = col;
}
