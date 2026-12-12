shader_type spatial;

// One wet, stratified outcrop from the rim to the back of the cave. Rock and
// moss are placed in world metres, including on the separate pieces of scree.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool soil = false;
uniform bool flooded = false;
varying vec3 xyz;
varying vec3 slope;

void vertex() {
	xyz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
}

vec3 trigrain(vec3 p, vec3 w) {
	return texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z;
}

void fragment() {
	vec3 p = xyz;
	vec3 n = normalize(slope);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	float sunward = 1.0 - smoothstep(0.0, 15.0, p.z);
	vec3 large = trigrain(p * 0.025, w);
	vec3 medium = trigrain(p * 0.114, w);
	vec3 fine = trigrain(p * 0.77, w);
	float wet = smoothstep(0.42, 0.79, large.r + (medium.r - 0.5) * 0.54);
	float cracks = 1.0 - smoothstep(0.005, 0.048, medium.b);
	float graininess = (fine.r - 0.5) * 0.24 + (fine.g - 0.5) * 0.19;
	vec3 col;
	float relief;
	if (soil) {
		// A worn path from the cave, feathered out into moss, exposed
		// aggregate and wet leaves. Match the valley bend in _fb_c.
		float path = 26.0 * smoothstep(60.0, 140.0, -p.z) + 2.7 * sin(p.z * 0.123) - 1.6 * sin(p.z * 0.21);
		float trails = abs(p.x - path + (medium.r - 0.5) * 2.8);
		float verge = smoothstep(0.68, 5.25, trails + (large.g - 0.5) * 3.1 + (fine.r - 0.5) * 1.8);
		vec3 shingle = texture(gravel, p.xz * 0.42).rgb;
		float green = smoothstep(0.32, 0.69, 0.6 * large.r + 0.25 * fine.r + 0.15 * medium.r + (verge - 0.8) * 0.36);
		vec3 humus = mix(vec3(0.065, 0.044, 0.026), vec3(0.175, 0.126, 0.072), medium.g);
		vec3 turf = mix(vec3(0.026, 0.044, 0.021), vec3(0.142, 0.166, 0.061), fine.r);
		col = mix(humus, turf, green);
		col = mix(col, shingle * vec3(1.18, 1.07, 0.91), (1.0 - green) * (0.77 - 0.46 * verge));
		col = mix(shingle * vec3(0.7, 0.75, 0.81), col, sunward);
		col *= 0.81 + 0.34 * medium.r + 0.09 * fine.g;
		float needles = smoothstep(0.685, 0.85, fine.g + 0.36 * (medium.r - 0.5));
		col = mix(col, vec3(0.238, 0.115, 0.037), needles * verge * 0.71);
		wet = max(wet, 1.0 - smoothstep(0.22, 0.38, medium.r + 0.15 * verge));
		relief = shingle.g * 0.025 + fine.r * 0.008 + medium.r * 0.038 + needles * 0.002;
		ROUGHNESS = mix(0.94, 0.51, wet);
	} else {
		// Broken beds of shale with finer striations, quartz inclusions,
		// vertical seepage and lichen confined to the light.
		float y = p.y + 0.14 * p.x + 0.064 * p.z + large.r * 2.75 + 0.32 * medium.r + fine.r * 0.063;
		float band = y * 0.63 + 0.30 * sin(y * 0.89);
		float split = 1.0 - smoothstep(0.004, 0.093, abs(fract(band) - 0.5));
		float layer = trigrain(vec3(p.x * 0.06, y * 0.63, p.z * 0.06), w).r;
		float seam = smoothstep(0.72, 0.85, layer + (medium.g - 0.5) * 0.21);
		float hollow = max(split * (0.27 + 0.54 * medium.r), cracks * (0.24 + large.r * 0.61));
		vec3 seep = trigrain(p * vec3(0.25, 0.012, 0.25), w);
		float moss = smoothstep(0.48, 0.81, n.y * 0.31 + large.r * 0.4 + medium.r * 0.36 + fine.r * 0.24);
		moss *= sunward * smoothstep(-0.45, 0.28, n.y);
		wet = max(wet * 0.63, smoothstep(0.50, 0.77, seep.r + 0.19 * (medium.g - 0.5)));
		col = mix(vec3(0.048, 0.061, 0.071), vec3(0.19, 0.162, 0.122), medium.r * 0.6 + large.g * 0.4);
		col *= 0.63 + layer * 0.78 + seam * 0.35;
		col *= 1.0 - hollow * 0.68;
		col = mix(col, mix(vec3(0.026, 0.049, 0.021), vec3(0.153, 0.178, 0.065), fine.r), moss);
		relief = medium.r * 0.075 + layer * 0.018 + fine.r * 0.009 - hollow * 0.061;
		ROUGHNESS = mix(0.91, 0.49, wet) + moss * 0.09;
	}
	col *= (1.0 + graininess) * (0.85 + 0.34 * large.r) * (1.0 - wet * 0.22);
	if (flooded) {
		col *= 0.83;
		ROUGHNESS *= 0.78;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 t = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(t, dx);
	vec3 g = (dFdx(relief) * t + dFdy(relief) * b) * sign(det) / max(0.0000001, abs(det));
	NORMAL = normalize(NORMAL - g / max(1.0, length(g) * 1.2));
	ALBEDO = col;
	SPECULAR = 0.24 + 0.22 * wet;
}
