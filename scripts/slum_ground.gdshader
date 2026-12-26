shader_type spatial;
render_mode specular_schlick_ggx;
// What is underfoot in the slums: trodden earth, the street's last asphalt,
// rubbish pressed into both, and the water that never drains (`rain` stirs it).
// COLOR: r how much of the street's surface is left, g how low it lies.
#include "slum.gdshaderinc"
uniform float rain = 0.0;
uniform float pools = 0.5;
varying vec3 v_c;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_c = COLOR.rgb;
}

vec2 ring(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 q = fract(p) - 0.5;
	float h = fract(sin(dot(mod(cell, 91.0), vec2(127.1, 311.7))) * 4375.5);
	vec2 c = vec2(h - 0.5, fract(h * 17.3) - 0.5) * 0.6;
	float age = fract(t + h * 7.0);
	float d = length(q - c);
	float w = sin((d - age * 0.45) * 60.0) * smoothstep(0.06, 0.0, abs(d - age * 0.45)) * (1.0 - age);
	return (q - c) / max(d, 0.01) * w;
}

void fragment() {
	vec2 p = v_world.xz;
	float far = length(VERTEX);
	vec3 g = texture(grain, p * 0.019 + 0.37).rgb;       // six metres
	vec3 a = texture(grain, p * 0.075).rgb;              // a stride
	vec3 b = texture(grain, p * 0.36 + 0.17).rgb;        // a hand
	vec3 c = texture(grain, p * 1.9).rgb;                // gravel
	vec3 n = normalize(NORMAL);
	vec3 lit = lit_by(v_world, vec3(0.0, 1.0, 0.0));
	// trodden earth, stones in it
	vec3 mud = mix(vec3(0.125, 0.086, 0.055), vec3(0.225, 0.165, 0.112), smoothstep(0.34, 0.68, a.r * 0.5 + b.r * 0.5)) * (0.78 + 0.42 * c.g);
	float stone = smoothstep(0.3, 0.42, texture(grain, p * 0.8 + 0.4).b) * smoothstep(0.5, 0.62, b.r);
	mud = mix(mud, vec3(0.27, 0.25, 0.22) * (0.65 + 0.6 * c.r), stone * 0.8);
	// the street: asphalt gone to pieces, worn through along two lines of wheels
	float rut = v_c.r * max(smoothstep(0.75, 0.15, abs(p.y - 28.9 - 0.8 * (a.r - 0.5))), smoothstep(0.75, 0.15, abs(p.y - 33.3 - 0.9 * (a.r - 0.5))));
	float whole = g.r * 0.5 + a.r * 0.32 + b.r * 0.18 + 0.055 - 0.05 * rut;
	float left = smoothstep(0.495, 0.515, whole + 0.02 * (c.g - 0.5)) * step(0.5, v_c.r);
	float rim = left * smoothstep(0.56, 0.505, whole);
	vec3 tar = vec3(0.092, 0.09, 0.089) * (0.68 + 0.7 * c.g);
	tar = mix(tar, vec3(0.2, 0.168, 0.13), smoothstep(0.4, 0.75, a.r * 0.6 + g.g * 0.4) * 0.6);     // dust trodden into it
	vec2 bent = p + 0.5 * (a.rg - 0.5) + 0.12 * (b.rg - 0.5);
	float crack = smoothstep(0.03, 0.008, texture(grain, bent * 0.085 + 0.3).b) * smoothstep(0.42, 0.58, g.g + 0.3 * (a.r - 0.5)) + smoothstep(0.035, 0.01, texture(grain, bent * 0.29).b) * smoothstep(0.545, 0.51, whole);
	tar *= 1.0 - 0.5 * min(crack, 1.0);
	vec3 col = mix(mud, tar, left);
	col = mix(col, vec3(0.185, 0.175, 0.16) * (0.6 + 0.8 * c.r), rim * 0.6);
	// rubbish: scraps of paper, plastic and tin, trodden flat
	vec2 cell = floor(p * 4.0);
	float h = fract(sin(dot(mod(cell, 113.0), vec2(41.3, 289.1))) * 5131.7);
	vec2 q = fract(p * 4.0) - 0.5;
	float turn = h * 40.0;
	q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	float bit = step(0.9, h) * step(abs(q.x), 0.1 + 0.2 * fract(h * 91.0)) * step(abs(q.y), 0.05 + 0.1 * fract(h * 37.0));
	vec3 scrap = mix(vec3(0.36, 0.345, 0.31), vec3(0.13, 0.2, 0.27), step(0.6, fract(h * 13.0)));
	scrap = mix(scrap, vec3(0.32, 0.1, 0.075), step(0.85, fract(h * 29.0)));
	col = mix(col, scrap * (0.6 + 0.5 * c.g), bit * smoothstep(22.0, 9.0, far) * step(0.45, a.r) * 0.85);
	// water: in the low places, more of it as it rains, and a wet margin round it
	float hgt = a.r * 0.6 + g.r * 0.4 - 0.05 * rut - 0.06 * (v_c.g - 0.4) + 0.012 * (c.r - 0.5);
	float line = 0.335 + 0.05 * pools + 0.075 * wet * smoothstep(0.35, 0.75, lit.r);
	float pool = smoothstep(line + 0.012, line - 0.004, hgt);
	float damp = max(smoothstep(line + 0.1, line, hgt), wet * 0.85 * smoothstep(0.3, 0.8, lit.r));
	col *= mix(1.0, 0.48, damp);
	if (far < 18.0) {
		vec2 e = (slope(p, 0.75, 0.0) * 0.02 + slope(p, 2.3, 1.0) * 0.006) * (1.0 - pool);
		vec3 wn = vec3(-e.x, 1.0, -e.y);
		if (pool > 0.01 && rain > 0.01) {
			float t = TIME * 1.6;
			vec2 r = ring(p * 3.1, t) + ring(p * 4.3 + 5.2, t * 1.13 + 0.4) + ring(p * 2.2 + 9.7, t * 0.87);
			wn.xz += r * 0.35 * pool * rain * smoothstep(0.45, 0.8, lit.r);
		}
		n = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz + (n - (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) * (1.0 - pool));
	}
	col = mix(col, vec3(0.03, 0.026, 0.02), pool * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.5, damp), 0.05, pool);
	SPECULAR = mix(0.4, 0.5, pool) * mix(0.35, 1.0, smoothstep(0.0, 0.5, lit.r));   // (no sky in a puddle with a floor over it)
	NORMAL = n;
	AO = lit.r;
	EMISSION = col * (bulb_col * lit.g * bulbs + tube_col * lit.b);
}
