shader_type spatial;
// What you walk on up here. UV is metres east and south; UV2.x which roofing it
// is (0 ballast: stones over felt, 1 felt in rolls, grit on it, 2 paving slabs,
// 3 a pale membrane, welded), UV2.y its own chance; COLOR.rgb which of the
// billboards can be seen from this roof, COLOR.a how badly it drains. It has
// rained: water stands wherever a roof has sagged, and the ads lie in it.
#include "roof.gdshaderinc"
#include "roof_mirror.gdshaderinc"
uniform sampler2D standing : filter_linear, repeat_disable;     // how near something stands
uniform sampler2D covered : filter_linear, repeat_disable;      // what is under a roof
uniform vec3 pad = vec3(74.0, 22.0, 5.6);                       // the round tower's landing pad: its middle, how wide
uniform vec4 extent = vec4(-70.0, -75.0, 170.0, 150.0);         // where those lie: x, z, across, along
varying vec3 world;
varying flat vec2 what;                                        // (flat: a chance blended across a face jitters in its last digits, and everything drawn from it with it)

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	what = UV2;
}

void fragment() {
	int k = int(what.x + 0.5);
	float own = what.y;
	vec2 p = UV;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(7.0, 20.0, far);
	vec3 n = normalize(NORMAL);
	float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
	vec2 mv = (world.xz - extent.xy) / extent.zw;
	float by = texture(standing, mv).r;
	float roofed = texture(covered, mv).r;
	vec4 big = texture(relief, p * 0.021 + own * 3.0);
	vec4 mid = texture(relief, p * 0.083 + own * 5.0);
	vec4 small = texture(relief, p * 0.41 + own);
	vec3 g = texture(grain, p * 0.62).rgb;
	float fine = texture(grain, p * 2.7).g;
	vec3 col;
	float rough = 0.92;
	vec2 lean = (small.rg * 2.0 - 1.0) * 0.17;
	float height = 0.0;                                         // how proud it stands, for the water to lie round
	if (k == 0) {
		// round stones the size of a thumb, kicked thin in places over the felt
		float thin = smoothstep(0.50, 0.70, mid.a);
		vec3 stone = mix(vec3(0.092, 0.090, 0.087), vec3(0.142, 0.135, 0.124), 0.35 * small.a + 0.65 * g.r);
		float lay = 1.0 - 0.45 * thin;
		vec2 tip = vec2(0.0);
		if (near > 0.01) {
			vec2 q = p * 15.0;
			vec2 i = floor(q);
			vec2 f = q - i;
			float d1 = 9.0;
			vec2 o1 = vec2(0.0);
			vec3 h1 = vec3(0.5);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 c = vec2(float(x), float(y));
					vec3 h = h23(i + c);
					vec2 o = c + 0.15 + 0.7 * h.xy - f;
					float d = dot(o, o) * mix(0.8, 1.5, h.z);
					if (d < d1) { d1 = d; o1 = o; h1 = h; }
				}
			}
			float r = sqrt(d1);
			float round_ = 1.0 - smoothstep(0.30, 0.62, r);
			float there = step(thin * 0.62, h1.y);
			vec3 one = mix(vec3(0.075, 0.074, 0.074), vec3(0.215, 0.198, 0.170), h1.z * h1.z) * (0.85 + 0.3 * fine);
			one = mix(one, vec3(0.155, 0.112, 0.085), step(0.82, h1.x) * 0.8);
			vec3 close = mix(vec3(0.030, 0.030, 0.032), one, there * mix(0.12, 1.0, round_));
			stone = mix(stone, close * 1.12, near);
			tip = -o1 / max(r, 0.05) * smoothstep(0.12, 0.55, r) * round_ * there * near;
			lay = mix(lay, there * round_, near);
		}
		col = mix(vec3(0.036, 0.036, 0.038), stone, mix(0.55 + 0.45 * (1.0 - thin), 1.0, near));
		lean = lean * 0.7 + tip * 0.75;
		height = lay;
	} else if (k == 1) {
		// rolls a metre wide, each lapped over the last and sealed with tar
		float roll = floor(p.y + own * 9.0);
		float f = fract(p.y + own * 9.0);
		float h = h11(roll * 1.3 + own * 40.0);
		float end = fract((p.x + h * 8.0) / 8.0) * 8.0;
		float wob = (texture(grain, vec2(p.x * 0.35, roll * 0.21)).r - 0.5) * 0.05;
		float lap = smoothstep(0.075 + px, 0.03, abs(f - 0.5 + wob) * 1.0 + 0.0 - 0.0) * 0.0 + smoothstep(0.055 + px, 0.012, f + wob * 0.6) + smoothstep(0.06 + px, 0.012, end);
		lap = clamp(lap, 0.0, 1.0);
		col = mix(vec3(0.098, 0.099, 0.102), vec3(0.158, 0.154, 0.149), 0.5 * h + 0.5 * mid.a) * (0.72 + 0.40 * g.r) * (0.86 + 0.28 * fine * near);
		col = mix(col, vec3(0.014, 0.014, 0.015), lap * 0.88);
		rough = mix(0.94, 0.42, lap);
		// patches, squared off and swabbed on
		vec2 c = floor(p / vec2(3.7, 2.9) + own * 3.0);
		vec3 hc = h23(c + own * 20.0);
		vec2 q = (fract(p / vec2(3.7, 2.9) + own * 3.0) - 0.3 - 0.4 * hc.xy) * vec2(3.7, 2.9);
		q = q * mat2(vec2(cos(hc.x * 0.5), sin(hc.x * 0.5)), vec2(-sin(hc.x * 0.5), cos(hc.x * 0.5)));
		float pd = max(abs(q.x) - 0.35 - 0.5 * hc.y, abs(q.y) - 0.3 - 0.35 * hc.x) + (g.r - 0.5) * 0.07;
		float patch_ = step(0.68, hc.z) * smoothstep(0.03, -0.03, pd);
		float swab = step(0.68, hc.z) * smoothstep(0.14, 0.02, abs(pd));
		col = mix(col, vec3(0.062, 0.063, 0.066) * (0.8 + 0.5 * fine), patch_ * 0.75);
		col = mix(col, vec3(0.013, 0.013, 0.014), swab * 0.7);
		rough = mix(rough, 0.45, swab * 0.8);
		lean = lean * 0.8 + vec2(0.0, (smoothstep(0.0, 0.03, f) - smoothstep(0.03, 0.09, f)) * 0.5) * near;
		// blistered
		lean += (texture(relief, p * 0.23).rg * 2.0 - 1.0) * 0.20;
		height = 0.35 + 0.3 * small.a;
	} else if (k == 2) {
		vec2 sz = vec2(0.75, 0.75);
		vec2 c = floor(p / sz);
		vec2 f = fract(p / sz);
		vec3 h = h23(c + own * 60.0);
		vec2 d = (0.5 - abs(f - 0.5)) * sz;
		float w = max(0.014, px * 0.8);
		float joint = (1.0 - smoothstep(w * 0.5, w * 1.2, min(d.x, d.y))) * clamp(0.016 / px, 0.0, 1.0);
		col = mix(vec3(0.150, 0.148, 0.143), vec3(0.222, 0.215, 0.200), h.x) * (0.78 + 0.34 * g.r) * (0.86 + 0.26 * fine);
		float crack = (1.0 - smoothstep(0.010, 0.035, texture(relief, p * 0.19 + h.yz).b)) * step(0.80, h.y) * near;
		col *= 1.0 - 0.6 * crack;
		col = mix(col, vec3(0.040, 0.047, 0.030) * (0.7 + 0.6 * g.g), joint * 0.92);
		col = mix(col, vec3(0.060, 0.068, 0.045), smoothstep(0.10, 0.0, min(d.x, d.y)) * smoothstep(0.45, 0.65, mid.a) * 0.6);
		lean = lean * 0.6 + (h.xz - 0.5) * 0.075;
		height = 0.5 * (1.0 - joint) + 0.25 * (h.z - 0.3);
		rough = 0.86;
	} else {
		float seam = fract(p.y / 1.6 + own);
		float e = abs(seam - 0.5) * 1.6;
		float weld = smoothstep(0.045 + px, 0.035, abs(e - 0.74));
		float h = h11(floor(p.y / 1.6 + own));
		col = mix(vec3(0.120, 0.122, 0.123), vec3(0.160, 0.157, 0.150), h) * (0.86 + 0.22 * g.r);
		float grime = smoothstep(0.35, 0.75, mid.a * 0.6 + small.a * 0.4);
		col = mix(col, vec3(0.058, 0.055, 0.050) * (0.8 + 0.4 * fine), grime * 0.75);
		col = mix(col, vec3(0.20, 0.20, 0.20), weld * 0.6);
		// trodden: the scuffs of boots, dirt off them
		float scuff = smoothstep(0.60, 0.78, texture(grain, p * vec2(0.8, 1.7) + 0.5).r) * smoothstep(0.4, 0.7, big.a);
		col = mix(col, vec3(0.075, 0.072, 0.068), scuff * 0.6 * near);
		rough = 0.55 + 0.3 * grime;
		lean = lean * 0.30 + (texture(relief, p * 0.13).rg * 2.0 - 1.0) * 0.28;
		height = 0.3;
	}
	vec2 dp = abs(world.xz - pad.xy);
	if (k == 2 && max(dp.x, dp.y) < pad.z + 1.0) {
		float r = length(dp);
		float w = max(px, 0.004);
		float ink = max(smoothstep(0.17 + w, 0.17 - w, abs(r - pad.z + 0.17)), smoothstep(0.04 + w, 0.04 - w, abs(r - pad.z - 0.38)));
		vec2 bar = vec2(abs(dp.x - 1.35) - 0.31, dp.y - 2.2);
		ink = max(ink, smoothstep(w, -w, max(bar.x, bar.y)));
		ink = max(ink, smoothstep(w, -w, max(dp.x - 1.1, dp.y - 0.31)));
		ink *= smoothstep(0.24, 0.42, g.r * 0.6 + small.a * 0.4) * (0.55 + 0.45 * smoothstep(0.35, 0.6, mid.a));
		col = mix(col, vec3(0.62, 0.60, 0.53) * (0.7 + 0.4 * fine), ink * 0.85);
		rough = mix(rough, 0.6, ink);
	}
	// years of dirt: soot, what has washed up against things
	col *= 0.80 + 0.40 * big.a;
	col = mix(col, vec3(0.050, 0.046, 0.041) * (0.7 + 0.6 * g.r), smoothstep(0.25, 0.95, by) * 0.55 + smoothstep(0.62, 0.85, mid.a * 0.7 + g.r * 0.3) * 0.25);
	// the water: where the roof has sagged, deeper in the rain; none under a roof
	float sag = big.a * 0.62 + mid.a * 0.38 + 0.05 * (small.a - 0.5);
	float level_ = mix(0.715, 0.41, clamp(COLOR.a * 0.55 + rain * 0.62, 0.0, 1.0));
	float depth = (sag - level_) * 9.0 - height * mix(0.30, 0.12, rain) - roofed * 3.0;
	float pool = smoothstep(-0.02, 0.10, depth);
	float edge = smoothstep(-1.5, 0.0, depth);
	float damp = clamp(edge * edge * 0.9 + rain * (1.0 - roofed) * 0.8 + smoothstep(0.35, 0.6, sag) * 0.25 * (1.0 - roofed), 0.0, 1.0);
	col = mix(col, vec3(0.115, 0.105, 0.090) * (0.7 + 0.6 * fine), smoothstep(-0.45, -0.06, depth) * (1.0 - pool) * 0.35);    // (the silt it left as it dried back)
	col *= 1.0 - 0.46 * damp;
	rough = mix(rough, mix(0.50, 0.30, rain), damp * 0.8);
	lean *= 1.0 - 0.55 * damp;
	col = mix(col, col * 0.42 + vec3(0.004, 0.005, 0.006), pool);
	rough = mix(rough, 0.045, pool);
	vec2 stir = (texture(relief, p * 0.55 + TIME * 0.011).rg + texture(relief, p * 0.47 - TIME * 0.014).rg - 1.0) * mix(0.016, 0.07, rain);
	if (rain > 0.02 && far < 34.0) {
		stir += rings(p * 0.62, rain * 0.9) * 0.16 * (1.0 - smoothstep(16.0, 34.0, far)) * (1.0 - roofed);
	}
	lean = mix(lean, stir, pool);
	float calm = 1.0 - smoothstep(18.0, 48.0, far);
	vec3 wn = normalize(vec3(-lean.x * mix(calm, 1.0, pool), 1.0, -lean.y * mix(calm, 1.0, pool)));
	vec3 vn_ = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// the ads in it
	vec3 rd = normalize(world - CAMERA_POSITION_WORLD);
	float gloss = max(pool, damp * 0.62);
	if (gloss > 0.02) {
		vec3 rn = normalize(mix(vec3(0.0, 1.0, 0.0), wn, mix(0.35, 1.0, pool)));
		float face = clamp(-dot(rd, rn), 0.0, 1.0);
		float f = 0.02 + 0.98 * pow(1.0 - face, 5.0);
		vec3 m;
		if (pool > 0.5) {
			m = mirrored(world, reflect(rd, rn), 0.006 + 0.02 * rain, COLOR.rgb);
		} else {
			// on what is only wet it is drawn out long, toward you
			m = vec3(0.0);
			for (int q = 0; q < 3; q++) {
				vec3 r = reflect(rd, normalize(rn + vec3(rd.x, 0.0, rd.z) * (float(q) - 1.0) * 0.085));
				m += mirrored(world, r, 0.085, COLOR.rgb) * 0.333;
			}
		}
		EMISSION = m * f * gloss * mix(0.55, 1.0, pool) * (1.0 - by * 0.5);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.5, pool);
	AO = (1.0 - 0.55 * by) * (1.0 - 0.35 * roofed);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize(mix(n, vn_, 1.0 - smoothstep(60.0, 110.0, far)));
}
