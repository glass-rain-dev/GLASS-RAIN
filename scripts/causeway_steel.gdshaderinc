// Everything on the Causeway that is not concrete or earth: the wrecks, the
// rails, lamps and signs, the steel out of the breaks. COLOR is its paint and
// (alpha) how open to the light it lies; UV2.x what it is, UV2.y how far gone.
//   0 paint   1 galvanised   2 rust   3 rubber   4 glass   5 bright metal
//   6 burnt out   7 a sign's sheeting   8 a lamp's lens (UV2.y: how lit; 2 and
//   3: blinking, turn about)   9 plastic trim   10 cloth
// (causeway_steel.gdshader is this as it stands; home_steel.gdshader has snow
// lying on it: SNOWED, home_snow.gdshaderinc.)
uniform vec2 blink = vec2(0.0);     // the hazard lamps (main.gd _cw_tick)
varying vec3 world;
varying vec3 way;
varying flat vec2 own;
varying vec3 paint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	int k = int(own.x + 0.5);
	float gone = own.y;
	float open = COLOR.a;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(8.0, 22.0, far);
	vec3 n = normalize(NORMAL);
	vec3 aw = abs(way);
	vec2 w2 = aw.y > max(aw.x, aw.z) ? world.xz : (aw.x > aw.z ? world.zy : world.xy);
	vec3 g = texture(grain, w2 * 0.7).rgb;
	vec3 c = texture(grain, w2 * 3.1 + 0.2).rgb;
	vec4 b = texture(relief, w2 * 0.33 + 0.17);
	float edge = smoothstep(14.0, 40.0, turning(n, VERTEX)) * near;
	vec3 col = paint;
	float rough = 0.5;
	float metal = 0.0;
	float spec = 0.5;
	float depth = 0.0;
	vec3 rust = mix(vec3(0.085, 0.036, 0.018), vec3(0.27, 0.125, 0.055), g.r) * (0.75 + 0.5 * c.g);
	vec3 lit = vec3(0.0);
	float up = way.y;
	if (k == 0) {
		// paint: dulled where it lies flat, filmed with the road from its foot up, knocked to bare metal at its edges
		rough = 0.3 + 0.18 * b.a;
		col *= 0.88 + 0.24 * b.a;
		float film = clamp((1.0 - open) * 1.5 + smoothstep(0.42, 0.8, b.a) * 0.4 + smoothstep(0.6, 1.0, up) * 0.18, 0.0, 1.0) * (0.55 + 0.6 * g.r);
		col = mix(col, vec3(0.1, 0.094, 0.085), film * 0.62);
		rough = mix(rough, 0.8, film * 0.8);
		float bare = clamp(edge * smoothstep(0.62 - gone * 0.5, 0.8 - gone * 0.45, g.r) + smoothstep(0.92 - gone * 0.42, 0.95 - gone * 0.42, g.r * 0.6 + b.a * 0.4), 0.0, 1.0);
		float halo = clamp(smoothstep(0.86 - gone * 0.42, 0.95 - gone * 0.42, g.r * 0.6 + b.a * 0.4), 0.0, 1.0);
		col = mix(col, col * 0.55 + rust * 0.4, halo * 0.7);
		col = mix(col, rust, bare);
		rough = mix(rough, 0.9, bare);
		depth = bare * 0.9;
		float scratch = line((texture(grain, vec2(w2.x * 0.11 + w2.y * 0.4, w2.y * 0.03)).r - 0.55) * 1.3, 0.006) * near * smoothstep(0.5, 0.7, b.a);
		col = mix(col, vec3(0.36), scratch * 0.5);
	} else if (k == 1) {
		// galvanised: a dull spangle, white with age, rust where it is cut or bolted
		float sp = texture(grain, w2 * 1.9).b;
		col = paint * (0.72 + 0.4 * smoothstep(0.05, 0.5, sp) * near + 0.25 * b.a);
		metal = 0.55;
		rough = 0.52 + 0.2 * b.a;
		float r = clamp(smoothstep(0.86 - gone * 0.6, 0.97 - gone * 0.55, g.r * 0.55 + b.a * 0.45) + edge * gone * 0.6, 0.0, 1.0);
		float run = runs(UV + 5.0, 4.0, 1.4) * gone * 0.5;
		col = mix(col, rust, clamp(r + run, 0.0, 1.0));
		metal *= 1.0 - r;
		rough = mix(rough, 0.92, r);
		depth = 0.15 + r * 0.8;
	} else if (k == 2) {
		col = rust * (0.7 + 0.7 * paint.r);
		rough = 0.93;
		spec = 0.25;
		depth = 1.0;
	} else if (k == 3) {
		col = vec3(0.021, 0.021, 0.022) * (0.8 + 0.6 * g.r);
		col = mix(col, vec3(0.085, 0.08, 0.072), smoothstep(0.45, 0.8, b.a) * 0.5);
		rough = 0.86;
		spec = 0.3;
		float tread = smoothstep(0.3, 0.45, abs(fract(UV.x * 16.0) - 0.5)) * near;
		col *= 1.0 - 0.35 * tread;
		depth = 0.3;
	} else if (k == 4) {
		// glass: dark behind, crazed white where it was struck
		col = vec3(0.012, 0.016, 0.02);
		rough = 0.06 + 0.25 * smoothstep(0.4, 0.8, b.a);
		// (gone to crumbs in patches, hanging in its frame; a few long cracks across the rest)
		float crumb = 1.0 - smoothstep(0.02, 0.12, texture(grain, w2 * 4.4).b);
		float crossed = 1.0 - smoothstep(0.006, 0.026, texture(relief, w2 * 0.5 + own.y * 3.0).b);
		float gave = smoothstep(0.8 - gone * 0.75, 0.9 - gone * 0.7, texture(relief, w2 * 0.8 + own.y * 5.0).a * 0.75 + g.r * 0.25);
		float craze = max(gave * mix(0.4, 0.2 + 0.7 * crumb, 1.0 - smoothstep(3.0, 11.0, far)), crossed * 0.6 * step(0.08, gone)) * near;
		col = mix(col, vec3(0.3, 0.33, 0.34), craze * 0.85);
		col = mix(col, vec3(0.09, 0.086, 0.078), smoothstep(0.45, 0.85, g.r) * 0.35);
		rough = mix(rough, 0.7, craze);
	} else if (k == 5) {
		col = paint * (0.8 + 0.3 * b.a);
		metal = 0.85;
		rough = 0.28 + 0.3 * g.r;
		float r = smoothstep(0.8 - gone * 0.45, 0.92 - gone * 0.4, g.r * 0.6 + b.a * 0.4);
		col = mix(col, rust, r);
		metal *= 1.0 - r;
		rough = mix(rough, 0.9, r);
	} else if (k == 6) {
		// burnt: soot in the hollows, the bare steel flashed over with rust where it was hottest, ash lying on what is flat
		float hot = smoothstep(0.25, 0.85, texture(relief, w2 * 0.16 + own.y * 3.0).a + (g.r - 0.5) * 0.3);
		col = mix(vec3(0.02, 0.019, 0.019), vec3(0.135, 0.066, 0.036), hot);
		col *= 0.65 + 0.5 * g.r + 0.3 * c.g * near;
		col = mix(col, vec3(0.2, 0.19, 0.18), smoothstep(0.55, 0.95, up) * smoothstep(0.35, 0.75, b.a) * 0.4 + edge * 0.12);
		rough = 0.95;
		spec = 0.2;
		depth = 0.9;
	} else if (k == 7) {
		// a sign: sheeting gone chalky, streaked, holed
		col = paint * (0.75 + 0.35 * b.a);
		float dirt = runs(UV, 3.0, 1.6) * 0.5 + smoothstep(0.45, 0.8, b.a) * 0.3;
		col = mix(col, vec3(0.09, 0.085, 0.078), dirt * 0.7);
		rough = 0.55 + 0.3 * dirt;
		vec2 cell = floor(UV / 0.42);
		vec3 h = h23(cell + gone * 40.0);
		float d = length(fract(UV / 0.42) - 0.25 - 0.5 * h.yz) * 0.42;
		float shot = step(h.x, 0.16) * near;
		col = mix(col, vec3(0.42), shot * (1.0 - smoothstep(0.022, 0.03, d)));
		col = mix(col, vec3(0.006), shot * (1.0 - smoothstep(0.008, 0.012, d)));
	} else if (k == 8) {
		col = paint * 0.5;
		rough = 0.18;
		float on = gone > 2.5 ? blink.y : (gone > 1.5 ? blink.x : gone);
		lit = paint * on * 5.0;
	} else if (k == 9) {
		col = paint * (0.75 + 0.4 * b.a);
		col = mix(col, vec3(0.1, 0.094, 0.085), smoothstep(0.45, 0.9, g.r * 0.5 + b.a * 0.5) * 0.45);
		rough = 0.62;
		depth = 0.2;
	} else {
		col = paint * (0.6 + 0.6 * g.r);
		rough = 0.97;
		spec = 0.2;
		depth = 0.8;
	}
	// the marsh: what stands in it is slimed to its line and silted over it
	float wl = waterline + 0.12 * (g.r - 0.5);
	float under = 1.0 - smoothstep(wl, wl + 0.16, world.y);
	float silt = (1.0 - smoothstep(wl + 0.15, wl + 0.8, world.y)) * smoothstep(0.3, 0.6, b.a);
	col = mix(col, vec3(0.13, 0.126, 0.117) * (0.7 + 0.5 * g.r), silt * 0.7);
	col = mix(col, vec3(0.026, 0.032, 0.033), under * 0.9);
	metal *= 1.0 - max(under, silt * 0.7);
	float wet = clamp(rain * (0.35 + 0.5 * smoothstep(0.2, 0.9, up)) + under, 0.0, 1.0);
	col *= 1.0 - 0.22 * wet;
	rough = mix(rough, 0.16, wet * (k == 2 || k == 6 || k == 10 ? 0.45 : 0.75));
#ifdef SNOWED
	Snow sn = snow(world.xz + world.y * 0.37, far);
	float lie = held(way.y, open, b.a * 0.6 + g.r * 0.4) * (k == 8 ? 1.0 - clamp(gone, 0.0, 1.0) : 1.0);
	// rime, thin over whatever is cold and lies back a little
	float rime = smoothstep(-0.2, 0.7, way.y) * smoothstep(0.35, 0.8, b.a * 0.5 + c.g * 0.5) * smoothstep(0.5, 0.8, open) * 0.34 * (k == 8 ? 0.0 : 1.0);
	if (k == 4) { rime = max(rime, smoothstep(0.36, 0.62, b.a * 0.6 + g.r * 0.4) * 0.75); }
	col = mix(col, vec3(0.40, 0.45, 0.52), rime);
	rough = mix(rough, 0.85, rime);
	col = mix(col, sn.col, lie);
	rough = mix(rough, sn.rough, lie);
	spec = mix(spec, sn.spec, lie);
	metal *= 1.0 - lie;
#endif
	ALBEDO = col * mix(0.55, 1.0, open);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec * mix(0.3, 1.0, open);
	EMISSION = lit;
	AO = mix(0.4, 1.0, open);
	AO_LIGHT_AFFECT = 0.3;
#ifdef SNOWED
	depth = max(depth, lie);
#endif
	if (depth > 0.01) {
		vec2 t = (b.rg * 2.0 - 1.0) * 0.6 + (texture(relief, w2 * 1.7).rg * 2.0 - 1.0) * near;
		t *= depth;
#ifdef SNOWED
		t = mix(t, sn.lean, lie);
#endif
		NORMAL = leant(n, VERTEX, w2, -t * (1.0 - smoothstep(14.0, 32.0, far)));
	}
}
