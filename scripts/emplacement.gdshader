shader_type spatial;

// THE EMPLACEMENT's surfaces: snow trodden to mud, the trenches' frozen earth
// and floors, poured concrete, the gun's plate, timber, sacking and corrugated
// iron. All are read from where they are in the world, but for the parts of the
// gun that move, which are read from their own space (own_space).
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int finish : hint_enum("Snow", "Trench floor", "Earth", "Concrete", "Plate", "Timber", "Sacking", "Corrugated", "Iron") = 0;
uniform vec3 tint : source_color = vec3(0.3, 0.31, 0.27);
uniform float snow_k = 1.0;
uniform bool own_space = false;
uniform bool fresh = false;         // snow nobody has trodden (a drift: its mesh carries no wear)
uniform vec3 own_up = vec3(0.0, 1.0, 0.0);
varying vec3 world;
varying vec3 face;
varying float up;

void vertex() {
	if (own_space) {
		world = VERTEX;
		face = NORMAL;
		up = dot(NORMAL, own_up);
	} else {
		world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
		up = face.y;
	}
}

float hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 n = abs(face);
	vec2 p = n.y > 0.7 ? world.xz : vec2(n.x > n.z ? world.z : world.x, world.y);
	vec3 broad = texture(grain, p * 0.037).rgb;
	vec3 mid = texture(grain, p * 0.21).rgb;
	vec3 fine = texture(grain, p * 1.13).rgb;
	float grit = texture(grain, p * 3.7).g;
	vec3 white = mix(vec3(0.42, 0.51, 0.66), vec3(0.86, 0.905, 0.97), clamp(0.35 * broad.r + 0.5 * mid.r + 0.3 * fine.r, 0.0, 1.0));
	vec3 base = tint;
	float rough = 0.9;
	float metal = 0.0;
	float height = fine.r * 0.004 + grit * 0.0012;
	float lie = smoothstep(0.62, 0.86, up + (mid.r - 0.5) * 0.34 + (fine.r - 0.5) * 0.16) * snow_k;
	if (finish == 0) {
		// wind-crusted snow, trodden through to frozen mud where they walk
		float worn = fresh ? 0.0 : clamp(COLOR.r, 0.0, 1.0);
		float crust = texture(grain, world.xz * vec2(0.09, 0.31)).r;
		vec3 snow = white * (0.9 + 0.16 * crust);
		vec3 slush = mix(vec3(0.23, 0.26, 0.31), vec3(0.45, 0.5, 0.57), fine.r);
		vec3 mud = mix(vec3(0.052, 0.046, 0.042), vec3(0.14, 0.125, 0.115), fine.r * 0.7 + grit * 0.3);
		float k = worn * 1.25 + (mid.r - 0.5) * 0.75 + (broad.r - 0.5) * 0.4 + (fine.r - 0.5) * 0.3 - (1.0 - snow_k) * 0.1;
		base = mix(snow, slush, smoothstep(0.33, 0.5, k));
		base = mix(base, mud, smoothstep(0.58, 0.8, k));
		float ice = smoothstep(0.74, 0.8, k) * smoothstep(0.58, 0.42, mid.g * 0.4 + broad.r * 0.6);
		rough = mix(mix(0.82, 0.62, smoothstep(0.4, 0.8, k)), 0.16, ice);
		height = (crust * 0.02 + mid.r * 0.02) * (1.0 - smoothstep(0.4, 0.7, k) * 0.4) + fine.r * mix(0.005, 0.02, smoothstep(0.4, 0.7, k)) * (1.0 - ice);
	} else if (finish == 1) {
		// the trenches' floors: churned mud frozen in its ruts, skins of ice, snow blown in
		vec3 mud = mix(vec3(0.034, 0.03, 0.028), vec3(0.125, 0.11, 0.1), mid.r * 0.5 + fine.r * 0.5);
		float ice = smoothstep(0.54, 0.6, broad.r * 0.55 + mid.g * 0.1 + mid.r * 0.35);
		float drift = smoothstep(0.5, 0.63, texture(grain, p * 0.093 + 0.37).r * 0.6 + mid.r * 0.25 + fine.r * 0.15) * snow_k;
		base = mix(mud, vec3(0.06, 0.075, 0.095), ice * 0.8);
		rough = mix(0.8, 0.12, ice);
		base = mix(base, white * 0.82, drift);
		rough = mix(rough, 0.86, drift);
		height = fine.r * 0.018 * (1.0 - ice) + mid.r * 0.024 * (1.0 - ice) + drift * 0.02;
	} else if (finish == 2) {
		// the cut earth: topsoil, clay and gravel in beds, stones in it, frost on it
		float bed = p.y + (broad.r - 0.5) * 0.9 + (mid.r - 0.5) * 0.22;
		vec3 soil = mix(vec3(0.05, 0.041, 0.036), vec3(0.17, 0.135, 0.11), smoothstep(-2.7, 0.2, bed) * 0.4 + fine.r * 0.5);
		float gravel = smoothstep(0.16, 0.0, abs(bed + 1.45)) + smoothstep(0.1, 0.0, abs(bed + 0.5)) * 0.6;
		vec3 stones = texture(grain, p * 0.74 + 0.2).rgb;
		float stone = smoothstep(0.34, 0.5, stones.b) * gravel;
		base = mix(soil, vec3(0.21, 0.215, 0.225) * (0.7 + 0.6 * stones.r), stone);
		base = mix(base, white * 0.75, smoothstep(0.62, 0.9, fine.r * 0.5 + mid.g * 0.22 + mid.r * 0.5) * 0.45 * snow_k);
		rough = 0.92;
		height = fine.r * 0.026 + mid.r * 0.06 + stone * 0.025;
	} else if (finish == 3) {
		// poured behind boards: their joints, the lifts, the tie holes, what has run down it
		vec2 q = n.y > 0.7 ? p / vec2(2.4, 2.4) : vec2(p.x / 2.4, p.y / 0.19);
		float seam = n.y > 0.7 ? 1.0 : smoothstep(0.0, 0.1, 0.5 - abs(fract(q.y) - 0.5));
		float board = n.y > 0.7 ? 0.5 : hash(vec2(floor(q.y), floor(q.x + hash(vec2(floor(q.y), 3.0)))));
		vec2 tie = vec2(fract(p.x / 1.2) - 0.5, fract(p.y / 1.14) - 0.5) * vec2(1.2, 1.14);
		float hole = n.y > 0.7 ? 0.0 : smoothstep(0.032, 0.022, length(tie));
		float run = texture(grain, p * vec2(0.71, 0.045)).r;
		base = tint * (0.74 + 0.22 * board + 0.3 * mid.r + 0.16 * fine.r);
		base *= 1.0 - 0.5 * smoothstep(0.5, 0.72, run * 0.75 + mid.r * 0.25) * step(n.y, 0.7);
		base *= mix(0.66, 1.0, seam) * (1.0 - 0.75 * hole);
		rough = 0.86;
		height = -0.005 * (1.0 - seam) + fine.r * 0.004 + board * 0.003 - hole * 0.02 + smoothstep(0.7, 0.76, mid.r) * -0.01;
	} else if (finish == 4) {
		// the gun's plate: olive paint gone chalky, chipped to primer and rust, soot and grease in the low places
		vec3 worn = texture(grain, p * 0.47 + 0.13).rgb;
		float run = texture(grain, p * vec2(0.9, 0.06) + 0.5).r;
		float wear = worn.r * 0.5 + fine.r * 0.3 + mid.r * 0.2;
		base = tint * (0.78 + 0.5 * mid.r * 0.6 + 0.16 * fine.g);
		base *= 1.0 - 0.42 * smoothstep(0.5, 0.76, run);
		float rust = smoothstep(0.66, 0.73, wear + 0.07 * run);
		base = mix(base, mix(vec3(0.105, 0.048, 0.026), vec3(0.21, 0.1, 0.05), fine.r), rust);
		rough = mix(0.5 + 0.22 * fine.r, 0.88, rust);
		metal = mix(0.35, 0.15, rust);
		height = fine.r * 0.0012 - rust * 0.0016;
	} else if (finish == 5) {
		// rough sawn timber, grey with weather, its grain along the length
		vec2 g = n.y > 0.7 ? p : p.yx * vec2(1.0, 1.0);
		float line = texture(grain, vec2(p.x * 0.21, p.y * 2.9)).r;
		float streak = texture(grain, vec2(p.x * 0.9, p.y * 9.0)).g;
		base = tint * (0.5 + 0.75 * line + 0.3 * streak) * (0.85 + 0.3 * hash(floor(g * 0.7)));
		rough = 0.86;
		height = line * 0.006 + streak * 0.0015;
	} else if (finish == 6) {
		// sacking: the weave, the damp, frost in it
		vec2 w = p * 190.0;
		float weave = (sin(w.x) * 0.5 + 0.5) * (sin(w.y) * 0.5 + 0.5);
		float far = smoothstep(0.25, 1.2, max(fwidth(w.x), fwidth(w.y)) * 0.3);
		base = tint * (0.66 + 0.5 * mid.r + 0.2 * fine.r) * mix(0.75 + 0.5 * weave, 1.0, far);
		rough = 0.95;
		height = fine.r * 0.008 + weave * 0.0007 * (1.0 - far);
	} else if (finish == 7) {
		// corrugated iron: the zinc gone, rust down from the nail lines
		float wave = sin(p.x * 78.0);
		float far = smoothstep(0.5, 2.5, fwidth(p.x * 78.0));
		float run = texture(grain, p * vec2(1.4, 0.08)).r;
		float rust = smoothstep(0.42, 0.66, run * 0.6 + mid.r * 0.4);
		base = mix(vec3(0.17, 0.185, 0.2), mix(vec3(0.085, 0.036, 0.019), vec3(0.2, 0.092, 0.045), fine.r), rust);
		base *= mix(0.78 + 0.22 * wave, 0.85, far);
		rough = mix(0.5, 0.9, rust);
		metal = mix(0.5, 0.1, rust);
		height = wave * 0.0085 * (1.0 - far) + fine.r * 0.001;
	} else {
		// bare machined iron, greased and cold
		base = tint * (0.7 + 0.4 * mid.r + 0.2 * fine.r);
		rough = 0.36 + 0.3 * fine.r;
		metal = 0.7;
		height = fine.r * 0.0008;
	}
	if (finish > 1) {
		float cap = lie;
		if (finish == 4 || finish == 8) cap *= 0.85;
		base = mix(base, white * 0.95, cap);
		rough = mix(rough, 0.85, cap);
		metal *= 1.0 - cap;
		height += cap * 0.012;
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	vec3 a = cross(dFdy(VERTEX), NORMAL);
	vec3 b = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	NORMAL = normalize(NORMAL - sign(det) * (a * dFdx(height) + b * dFdy(height)) / max(0.0000001, abs(det)));
}
