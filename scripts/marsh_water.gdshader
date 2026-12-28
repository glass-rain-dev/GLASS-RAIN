shader_type spatial;
render_mode cull_disabled;
// The marsh's water, all but black in itself: what you see on it is the sky and
// what stands over it. It is opaque, so the screen's reflections work on it.
// They take METALLIC for how much of the sky's they stand in front of: that is
// all it is for here (all of it where the water is a mirror, along the level;
// little of it at your feet), and with an ALBEDO of water's own 0.02 the sky
// comes out by Fresnel whatever METALLIC is. RADIANCE is what is reflected
// where no sky is: under the deck.
#include "causeway.gdshaderinc"
#include "marsh.gdshaderinc"
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap_anisotropic;   // the lean of its surface
uniform vec3 deep = vec3(0.0095, 0.0138, 0.0175);
uniform vec3 silt = vec3(0.034, 0.036, 0.035);
uniform vec3 weed = vec3(0.07, 0.08, 0.071);
uniform vec3 under = vec3(0.03, 0.036, 0.045);   // the dark of the deck's underside in it
uniform float gale = 0.0;
varying vec3 world;
varying float dull;                 // how much of it here is weed and scum, not water
varying float bare;                 // whether it lies out under the sky

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	vec4 m = marsh_at(p);
	float edge = m.r * 4.0;
	float open = m.g;
	float t = TIME;
	vec2 w = wind.xy;
	// where the wind has got down to it: cat's paws between sheets as still as glass
	float paw = texture(relief, p * 0.0135 - w * t * 0.0035).a * 0.65 + texture(relief, p.yx * 0.037 - w * t * 0.006).a * 0.35;
	float ruffle = mix(smoothstep(0.47, 0.62, paw) * mix(0.35, 1.0, open), 1.0, gale);
	ruffle *= mix(0.3, 1.0, smoothstep(0.1, 1.6, edge));
	vec2 a = texture(ripple, p * 0.085 - w * t * 0.011).rg * 2.0 - 1.0;
	vec2 b = texture(ripple, p.yx * 0.27 + vec2(w.y, w.x) * t * 0.03).gr * 2.0 - 1.0;
	vec2 c = texture(ripple, p * 0.93 - w * t * 0.09).rg * 2.0 - 1.0;
	float near = 1.0 - smoothstep(12.0, 34.0, far);
	float dot_ = length(fwidth(p));     // (how much of the water a dot of the screen covers: nothing finer is drawn)
	float fine = 1.0 - smoothstep(0.014, 0.05, dot_);
	vec2 lean = a * (0.05 + 0.1 * gale) + b * (0.018 + 0.15 * ruffle * (0.45 + 0.9 * gale)) + c * near * ruffle * (0.13 + 0.16 * gale);
	// the ring it makes round whatever stands in it, coming off it
	vec2 out_of = vec2(marsh_at(p + vec2(0.4, 0.0)).r - marsh_at(p - vec2(0.4, 0.0)).r, marsh_at(p + vec2(0.0, 0.4)).r - marsh_at(p - vec2(0.0, 0.4)).r);
	float lap = sin(edge * 13.0 - t * 1.9 + a.x * 3.0) * exp(-edge * 2.2) * (1.0 - smoothstep(0.0, 14.0, far) * 0.7);
	lean += out_of * lap * 0.35;
	if (rain > 0.05 && far < 30.0) {
		lean += rings(p, rain) * 0.3 * open * (1.0 - far / 30.0);
	}
	// the weed on it, small as lentils, thick where it is still, drawn out in skeins where it is not
	vec2 q = p - w * t * 0.012 + a * 0.35;
	float field = texture(relief, q * 0.043).a * 0.55 + texture(relief, q * 0.117 + 0.4).a * 0.3 + texture(grain, q * 0.21).r * 0.15;
	float gather = 0.17 * m.a + 0.13 * (1.0 - smoothstep(0.0, 1.3, edge)) + 0.06 * m.b;
	float leaf = smoothstep(0.1, 0.22, texture(grain, q * 4.3).b);
	float raft = smoothstep(0.6, 0.655, field + gather + (leaf - 0.6) * 0.05 * fine) * (1.0 - gale);
	float skein = (1.0 - smoothstep(0.0, 0.012 + 0.012 * near, abs(field - 0.52))) * smoothstep(0.45, 0.7, texture(grain, q * 0.9).r) * 0.45 * (1.0 - gale);
	float hem = (1.0 - smoothstep(0.02, 0.13, abs(edge - 0.08 - a.x * 0.06))) * smoothstep(0.35, 0.6, texture(grain, p * 0.8).r) * 0.6;
	// (the gale: lines of foam drawn out down the wind)
	float foam = 0.0;
	if (gale > 0.01) {
		vec2 along = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
		float here = smoothstep(0.38, 0.68, texture(relief, vec2(along.x * 0.021 - t * 0.016, along.y * 0.04 + 0.3)).a);
		along.y += 0.14 * sin(along.x * 0.9 + 3.0 * here) * here;
		float long_ = smoothstep(0.66 - 0.06 * here, 0.8 - 0.04 * here, texture(grain, vec2(along.x * 0.052 - t * 0.09, along.y * 0.83)).r);
		float short_ = smoothstep(0.68 - 0.06 * here, 0.81 - 0.04 * here, texture(grain, vec2(along.x * 0.17 - t * 0.33, along.y * 2.3)).r);
		// (each of it lace, torn along its length, never a band)
		float torn = smoothstep(0.36, 0.62, texture(grain, vec2(along.x * 0.61 - t * 0.7, along.y * 2.9)).r);
		float froth = mix(0.45, torn * smoothstep(0.38, 0.62, texture(grain, p * 2.7 - w * t * 0.5).g), fine);
		foam = gale * max(long_, short_ * 0.8) * froth * (0.3 + 0.7 * here);
	}
	// (needles off the trees, lying on it where it is still and against whatever stands in it)
	float lying = (0.35 * m.a + 0.5 * (1.0 - smoothstep(0.1, 1.8, edge)) + 0.18 * m.b) * (1.0 - smoothstep(0.02, 0.09, dot_)) * (1.0 - gale);
	float needle = smoothstep(0.82 - lying * 0.36, 0.85 - lying * 0.33, texture(grain, vec2(q.x * 3.1 + q.y * 1.7, q.y * 4.7 - q.x * 1.3)).r) * step(0.02, lying);
	float on = clamp(max(max(raft, max(skein, hem)), max(foam * 0.8, needle * 0.9)), 0.0, 1.0);
	lean *= 1.0 - 0.85 * raft;
	// (seen along the level only the backs of its ripples show, and it lies all
	// but flat: laid on in full there, half of what it mirrors went into the mud)
	lean *= clamp(0.16 + 2.6 * dot((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
	vec3 n = normalize(vec3(-lean.x, 1.0, -lean.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = 0.02 + 0.98 * pow(1.0 - face, 5.0);
	vec3 body = mix(deep, silt, clamp(m.b * 0.85 + (1.0 - smoothstep(0.0, 0.9, edge)) * 0.35 + gale * 0.22, 0.0, 1.0));
	vec3 green = weed * (0.7 + 0.6 * texture(grain, q * 0.7).r) * mix(1.0, mix(0.4, 1.12, leaf), fine * raft);
	green = mix(green, vec3(0.2, 0.212, 0.218) * (1.0 + 1.1 * gale), clamp(foam + (hem * 0.6 + skein) * (1.0 - raft), 0.0, 1.0));
	green = mix(green, vec3(0.13, 0.078, 0.045) * (0.6 + 0.8 * texture(grain, q * 9.0).r), needle * 0.85);
	dull = on;
	bare = smoothstep(0.8, 1.0, open);
	float wet = 1.0 - on;
	float lit = mix(0.4, 1.0, open) * mix(0.55, 1.0, smoothstep(0.0, 0.5, edge));
	ALBEDO = mix(vec3(0.02), green, on);
	METALLIC = clamp(mirror * 2.4, 0.0, 1.0) * wet;
	SPECULAR = 0.35 * wet;
	// (all but none, wind or no: the screen's reflections are blurred by it in
	// steps of four dots, and came out woven like cloth. Its ripples break them up)
	ROUGHNESS = mix(0.008 + 0.012 * ruffle, 0.9, on);
	RADIANCE = vec4(under, (1.0 - lit) * wet);
	EMISSION = body * (1.0 - mirror) * wet * lit;
	AO = mix(0.45, 1.0, open);
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI * dull;
	vec3 h = normalize(VIEW + LIGHT);
	float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	// (the sun is behind the cloud: no disc of it, a sheen laid down the water)
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, h), 0.0, 1.0), 55.0) * 0.9 * f * bare * ATTENUATION * LIGHT_COLOR * (1.0 - dull) * SPECULAR_AMOUNT;
}
