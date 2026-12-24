shader_type canvas_item;
// The world through REMEMBRANCE (remembrance.gd): cold, its colour going out of
// it, dragged long toward the edges of your sight as if through deep water; and
// at the moment it takes hold, one ring of it going out from you.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float k = 0.0;         // how far in
uniform float ring = 1.0;      // the ring, going out 0 to 1
uniform float clock = 0.0;     // your own, not the world's
uniform float still = 0.0;     // the world all but stopped (THE RAIN's own)
uniform float aspect = 1.6;

void fragment() {
	vec2 c = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float r = length(c);
	vec2 way = c / max(r, 1e-4) / vec2(aspect, 1.0);
	float edge = smoothstep(0.24, 0.95, r) * k;
	float w = exp(-pow((r - ring * 1.25) * 8.0, 2.0)) * (1.0 - ring);
	vec2 wob = (texture(grain, SCREEN_UV * vec2(aspect, 1.0) * 0.7 + vec2(clock * 0.02, -clock * 0.05)).rr - 0.5) * vec2(0.012, 0.02) * edge;
	vec2 at = SCREEN_UV - way * w * 0.06 + wob;
	vec3 col = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec2 q = at - way * edge * (0.052 * float(i) / 5.0);
		vec2 split = way * edge * 0.0035;
		col += vec3(texture(screen, q + split).r, texture(screen, q).g, texture(screen, q - split).b) / 6.0;
	}
	float luma = dot(col, vec3(0.3, 0.55, 0.15));
	// (what burns keeps some of its colour: fires, eyes, tracers)
	float hot = smoothstep(0.55, 1.0, max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b)) + 0.2);
	vec3 cold = vec3(luma) * mix(vec3(0.86, 1.1, 1.36), vec3(1.06, 1.18, 1.32), still);
	col = mix(col, cold, k * mix(0.62, 0.86, still) * (1.0 - 0.55 * hot));
	col *= 1.0 - 0.32 * edge * edge;
	col += vec3(0.25, 0.42, 0.55) * w * 0.35;
	COLOR = vec4(col, 1.0);
}
