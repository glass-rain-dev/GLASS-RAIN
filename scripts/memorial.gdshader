shader_type spatial;

// The plaza's middle: the bronze of the mother and her children (kind 0), the
// dark stone it stands on and the two slabs either side, split rough at the
// back and polished in front (1, 2).
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind = 0;
uniform float wet : hint_range(0, 1) = 0.45;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 tri(vec3 p, vec3 w) {
	return texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 a = tri(wp * 0.23, w);
	vec3 b = tri(wp * 1.7, w);
	vec3 fine = tri(wp * 6.1, w);
	float up = clamp(wn.y, 0.0, 1.0);
	// what runs down it: thin, and only where there is a down to run (on a top it
	// came out as stripes)
	vec2 across = abs(wn.x) > abs(wn.z) ? vec2(wp.z, wp.x) : vec2(wp.x, wp.z);
	float run = texture(grain, vec2(across.x * 1.7 + 0.04 * a.g, wp.y * 0.07 + across.y * 0.3)).r * (1.0 - smoothstep(0.5, 0.85, up));
	vec3 col;
	float rough;
	float metal = 0.0;
	float h;
	if (kind == 0) {
		// old bronze, near black, worn to its own colour where it stands proud, and
		// gone green only where water lies on it or has always run
		float lies = smoothstep(0.35, 0.95, up) * smoothstep(0.38, 0.62, b.r);
		float green = clamp(lies * 0.75 + smoothstep(0.6, 0.78, run) * 0.5, 0.0, 1.0);
		vec3 dark = mix(vec3(0.075, 0.053, 0.038), vec3(0.17, 0.112, 0.066), smoothstep(0.35, 0.75, b.g * 0.6 + a.r * 0.4));
		col = mix(dark, vec3(0.105, 0.165, 0.145) * (0.75 + 0.5 * fine.r), green * 0.7);
		metal = mix(0.85, 0.4, green);
		rough = mix(0.36 + 0.12 * fine.g, 0.62, green);
		h = 0.0014 * b.r + 0.0007 * fine.g;
	} else {
		float split = kind == 2 ? 1.0 : 0.0;
		col = vec3(0.115, 0.112, 0.122) * (0.6 + 0.65 * a.r) * (0.8 + 0.45 * fine.g);
		col += vec3(0.09) * smoothstep(0.71, 0.8, fine.g);                     // (its mica)
		col = mix(col, vec3(0.24, 0.23, 0.225), smoothstep(0.55, 0.8, run) * 0.22);
		rough = mix(0.2 + 0.16 * b.r, 0.85, split);
		h = mix(0.0006 * fine.r, 0.016 * a.r + 0.012 * b.r + 0.004 * fine.r, split);
	}
	float film = wet * (0.4 + 0.6 * up);
	col *= 1.0 - 0.3 * film * (1.0 - metal);
	rough = mix(rough, 0.13, film * 0.6);
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	vec3 ta = cross(dFdy(VERTEX), NORMAL);
	vec3 tb = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), ta);
	NORMAL = normalize(NORMAL - sign(det) * (ta * dFdx(h) + tb * dFdy(h)) / max(1e-7, abs(det)));
}
