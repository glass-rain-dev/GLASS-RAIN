shader_type spatial;
render_mode cull_back, depth_draw_always, specular_schlick_ggx;
// The typhoon's water in the slums (slum_storm.gd): brown, chest deep, going
// slowly round the houses with everything it has picked up. It takes its light
// where it stands (slum_light.gd): the sky's in the street, a bulb's under a
// floor. Foam where it meets anything, rings where the rain gets to it.
#include "slum.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float gale = 1.0;
uniform vec3 wind = vec3(-0.6, 0.0, 0.8);
uniform float rain = 1.0;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

// The height of the water: broad, soft waves run before the wind, and smaller ones across them.
float heave(vec2 p, vec2 w, float t, float open) {
	vec2 along = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
	float h = textureLod(grain, along * vec2(0.075, 0.034) - vec2(t * 0.045, 0.0), 3.0).r * 0.55;
	h += textureLod(grain, (p + w.yx * t * 0.3) * 0.055, 3.0).r * 0.4;
	h += textureLod(grain, along * vec2(0.23, 0.11) - vec2(t * 0.16, t * 0.02), 2.6).r * (0.05 + 0.2 * open);
	return h;
}

void fragment() {
	vec2 p = v_world.xz;
	float far = length(VERTEX);
	vec3 at = (v_world - light_at) / light_size;
	float beyond = step(0.497, max(abs(at.x - 0.5), abs(at.z - 0.5)));
	vec3 lit = mix(lit_by(v_world, vec3(0.0, 0.6, 0.0)), vec3(1.0, 0.0, 0.0), beyond);
	float open = smoothstep(0.18, 0.65, lit.r);
	vec2 w = normalize(wind.xz);
	float t = TIME;
	// how much of it is in the way of what is behind it, along the look
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float through = max(0.0, (-back.z / back.w + VERTEX.z) * far / max(-VERTEX.z, 0.001));
	// its colour: silt turning over in it as it goes by
	vec2 drift = w * t * 0.16;
	float a = textureLod(grain, (p - drift) * 0.031, 2.5).r;
	float b = textureLod(grain, (p - drift * 1.7) * 0.11 + 0.37, 2.0).r;
	vec3 col = mix(vec3(0.058, 0.044, 0.029), vec3(0.15, 0.112, 0.071), smoothstep(0.3, 0.74, a * 0.7 + b * 0.3));
	// chop before the wind where the wind gets to it, a slow heave everywhere
	float d = 0.05 + 0.006 * far;
	float h0 = heave(p, w, t, open);
	vec2 e = (vec2(heave(p + vec2(d, 0.0), w, t, open), heave(p + vec2(0.0, d), w, t, open)) - h0) / d;
	e *= mix(0.16, 0.34, open * gale);
	vec3 wn = vec3(-e.x, 1.0, -e.y);
	if (far < 16.0 && rain * open > 0.02) {
		float u = t * 1.6;
		wn.xz += (ring(p * 2.7, u) + ring(p * 3.9 + 5.2, u * 1.13 + 0.4) + ring(p * 1.9 + 9.7, u * 0.87)) * 0.3 * rain * open * smoothstep(16.0, 8.0, far);
	}
	vec3 n = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
	// scum: it gathers along the walls, and is drawn out down the wind in the open
	float edge = smoothstep(0.34, 0.02, through) * smoothstep(0.3, 0.55, b + 0.25);
	vec2 q = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
	float froth = texture(grain, vec2(q.x * 0.028 - t * 0.02, q.y * 0.16)).r * 0.66 + texture(grain, (p - drift) * 0.31).r * 0.34;
	float foam = clamp(edge * 0.75 + smoothstep(0.62, 0.8, froth + 0.06 * (h0 - 0.5)) * (0.2 + 0.5 * open), 0.0, 1.0);
	col = mix(col, vec3(0.34, 0.3, 0.235), foam * 0.7);
	// scraps going round on it
	vec2 s = (p - drift * 2.2) * 2.3;
	vec2 cell = floor(s);
	float h = fract(sin(dot(mod(cell, 113.0), vec2(41.3, 289.1))) * 5131.7);
	vec2 k = fract(s) - 0.5;
	k = mat2(vec2(cos(h * 40.0), sin(h * 40.0)), vec2(-sin(h * 40.0), cos(h * 40.0))) * k;
	float bit = step(0.93, h) * step(abs(k.x), 0.08 + 0.16 * fract(h * 91.0)) * step(abs(k.y), 0.05 + 0.08 * fract(h * 37.0)) * smoothstep(24.0, 12.0, far);
	col = mix(col, mix(vec3(0.42, 0.4, 0.36), vec3(0.16, 0.23, 0.29), step(0.5, fract(h * 13.0))), bit * 0.9);
	ALBEDO = col;
	ROUGHNESS = mix(0.09, 0.6, max(foam, bit));
	SPECULAR = 0.5 * mix(0.22, 1.0, open);
	NORMAL = n;
	AO = max(lit.r, 0.05);
	EMISSION = col * (bulb_col * lit.g * bulbs + tube_col * lit.b);
	ALPHA = clamp(1.0 - exp(-through * 6.5), 0.3, 1.0);
}
