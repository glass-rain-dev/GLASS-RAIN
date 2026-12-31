// The Redoubt's canvas (fort_cloth.gdshader, the Stronghold's, is this as it
// stands; home_cloth.gdshader has snow lying on it: SNOWED). UV2.x what it is, UV2.y its own
// chance; UV metres along and down it (a banner: 0 to 1 across and down);
// COLOR its dye, in alpha how open to the light.
//   0 canvas, stretched   1 a camouflage net   3 a banner, stirring   4 the
//   felt of a wire bin, its mesh over it
uniform float gale = 0.0;
varying vec3 world;
varying flat vec2 own;
varying vec3 paint;
#ifdef SNOWED
varying vec3 way;
#endif

void vertex() {
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef SNOWED
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
#endif
	if (int(UV2.x + 0.5) == 3) {
		float d = UV.y * UV.y;
		float t = TIME * mix(0.8, 4.0, gale);
		VERTEX.z += d * mix(0.22, 1.3, gale) * (0.55 + 0.45 * sin(t + UV.y * 5.0)) + 0.05 * sin(UV.x * 11.0 + t * 0.6) * UV.y;
		VERTEX.x += d * mix(0.08, 0.5, gale) * sin(t * 0.7 + 1.0);
	}
}

void fragment() {
	int k = int(own.x + 0.5);
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(5.0, 16.0, far);
	vec3 n = normalize(NORMAL);
	vec2 p = UV + own.y * 7.0;
	vec3 g = texture(grain, p * 0.45).rgb;
	vec4 b = texture(relief, p * 0.21);
	vec4 c = texture(relief, p * vec2(0.62, 0.30) + 0.4);
	vec3 col = paint * (0.80 + 0.35 * b.a);
	vec2 lean = (c.rg * 2.0 - 1.0) * 0.55 + (b.rg * 2.0 - 1.0) * 0.4;
	float rough = 0.94;
	vec3 thru = vec3(0.0);
	if (k == 0) {
		// seams, a paler wear along the folds, damp low down
		float seam = line(fract(UV.x / 1.5) * 1.5 - 0.75, 0.035);
		col *= 1.0 - 0.28 * seam;
		col = mix(col, col * 1.5 + 0.01, smoothstep(0.62, 0.82, c.a) * 0.35);
		col = mix(col, vec3(0.040, 0.032, 0.022), smoothstep(0.52, 0.80, g.r * 0.5 + b.a * 0.5) * 0.4);
		float weave = (0.5 + 0.5 * sin(UV.x * 620.0)) * (0.5 + 0.5 * sin(UV.y * 620.0)) * (1.0 - smoothstep(0.8, 2.6, far));
		col *= 1.0 - 0.2 * weave;
		thru = col * 1.5;
	} else if (k == 1) {
		// knotted cord, and strips of rag worked through it in patches
		vec2 q = UV * 7.0;
		float cord = max(line((fract(q.x) - 0.5) / 7.0, 0.010), line((fract(q.y) - 0.5) / 7.0, 0.010));
		float rag = texture(relief, UV * 0.72 + own.y).a * 0.55 + texture(grain, UV * 1.15 + own.y * 2.0).r * 0.45;
		float leaf = smoothstep(0.46, 0.50, rag + 0.05 * sin(UV.x * 31.0) * sin(UV.y * 27.0));
		float mask = max(leaf, cord * 0.9);
		float t = texture(relief, UV * 0.27 + 0.6).a;
		col = mix(paint * 0.62, mix(paint * 1.25, vec3(0.085, 0.066, 0.038), smoothstep(0.45, 0.6, t)), leaf);
		ALPHA = mask;
		ALPHA_SCISSOR_THRESHOLD = 0.45;
		thru = col * 0.7;
	} else if (k == 3) {
		// the lozenge they wear, in bone white on near black
		vec2 q = vec2((UV.x - 0.5) / 0.36, (UV.y - 0.40) / 0.165);
		float d = abs(q.x) + abs(q.y);
		float mark = smoothstep(1.03, 0.99, d) * smoothstep(0.66, 0.70, d);
		mark = max(mark, smoothstep(0.31, 0.27, d));
		col = mix(paint * (0.8 + 0.4 * b.a), vec3(0.50, 0.47, 0.39) * (0.8 + 0.3 * g.r), mark * (0.86 + 0.14 * step(0.4, g.g)));
		float hem = max(step(UV.x, 0.035), step(0.965, UV.x));
		col = mix(col, vec3(0.30, 0.20, 0.06), hem * 0.6);
		float ragged = UV.y + 0.05 * texture(grain, vec2(UV.x * 0.9, 0.3)).r * 1.6;
		ALPHA = step(ragged, 1.03);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		float fold = sin(UV.x * 23.0 + UV.y * 3.0);
		lean += vec2(cos(UV.x * 23.0 + UV.y * 3.0) * 0.5, 0.0);
		col *= 0.88 + 0.12 * fold;
		thru = col * 0.5;
	} else {
		vec2 q = UV / 0.076;
		float mesh = max(line((fract(q.x) - 0.5) * 0.076, 0.006), line((fract(q.y) - 0.5) * 0.076, 0.006));
		col = mix(col, vec3(0.036, 0.028, 0.019), smoothstep(0.42, 0.72, b.a * 0.55 + UV.y * 0.26));
		float sag = 0.5 + 0.5 * sin(UV.y * 9.0 + b.a * 7.0 + UV.x * 1.3);
		col *= 0.72 + 0.34 * sag;
		col = mix(col, vec3(0.115, 0.115, 0.112), max(mesh * 0.85, 0.16));
		float post = line(UV.x, 0.05) + line(UV.x - 1.08, 0.05);
		col = mix(col, vec3(0.05), clamp(post, 0.0, 1.0) * 0.7);
		lean = lean * 1.4 + vec2(0.0, cos(UV.y * 9.0 + b.a * 7.0 + UV.x * 1.3) * 0.35);
	}
#ifdef SNOWED
	Snow sn = snow(world.xz + world.y * 0.37, far);
	float lie = held(abs(way.y), COLOR.a, b.a * 0.6 + g.r * 0.4);
	float rime = smoothstep(0.38, 0.75, c.a * 0.6 + g.g * 0.4) * smoothstep(0.5, 0.8, COLOR.a) * 0.30;
	col = mix(mix(col, vec3(0.36, 0.41, 0.48), rime), sn.col, lie);
	rough = mix(rough, sn.rough, lie);
	thru *= 1.0 - 0.8 * lie;
	lean = mix(lean, sn.lean, lie);
#endif
	float wet = rain * 0.8;
	ALBEDO = col * (1.0 - 0.42 * wet) * mix(0.5, 1.0, COLOR.a);
	ROUGHNESS = mix(rough, 0.42, wet);
	SPECULAR = 0.25;
	BACKLIGHT = thru;
	NORMAL = leant(FRONT_FACING ? n : -n, VERTEX, UV, -lean * (1.0 - smoothstep(10.0, 30.0, far)));
}
