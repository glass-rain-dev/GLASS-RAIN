// THE RAIN's water, standing where water does not: the skin round what he
// holds, the arm he reaches with, the flood. What is behind it is seen through
// it, bent; it is drawn out into streaks the way it runs, lit coldly along its
// edges, and torn white only where it breaks.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;     // Tex.masonry_grain: r cloud, g sand, b a net of cells
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 lit : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 deep : source_color = vec3(0.09, 0.17, 0.22);
uniform float thick : hint_range(0, 1) = 0.0;      // a film, or the sea
uniform float fierce : hint_range(0, 2) = 1.0;     // how much light is in it

float run_of(vec2 q) {
	return texture(grain, q).r * 0.62 + texture(grain, q * vec2(2.7, 2.3) + 0.37).r * 0.38;
}

// p: where on it, in its own metres; run: which way it is running, and how fast
// (m/s); white: how broken it is there.
void water_look(vec2 p, vec2 run, vec3 view, vec2 screen, inout vec3 n, float white, out vec3 colour, out float shine) {
	float v = max(length(run), 0.001);
	vec2 along = run / v;
	// (every mark in it four times as long as it is wide, and going)
	vec2 q = vec2(p.x * along.y - p.y * along.x, dot(p, along) * 0.24 - v * TIME * 0.24) * 0.42;
	vec2 s = vec2(q.x * 1.6 + 0.13 * sin(q.y * 5.0), q.y * 1.35 - v * TIME * 0.05);
	float h = run_of(q);
	float e = 0.014;
	vec2 bend = vec2(h - run_of(q + vec2(e, 0.0)), h - run_of(q + vec2(0.0, e))) * mix(1.1, 5.0, thick);
	vec3 smooth_n = n;
	n = normalize(n + vec3(bend, 0.0));
	// (a film has one clean edge to it; the sea has a hundred)
	float face = clamp(dot(normalize(mix(smooth_n, smooth_n * 0.6 + n * 0.4, thick)), view), 0.0, 1.0);
	float rim = pow(1.0 - face, mix(4.5, 3.0, thick));
	vec3 seen = textureLod(behind, screen - n.xy * mix(0.007, 0.05, thick) - bend * mix(0.007, 0.03, thick), thick * 2.5 + rim * thick).rgb;
	// threads of light in it: two nets of cells sliding over each other
	float net = min(texture(grain, s * 1.3).b, texture(grain, s * 1.9 + vec2(0.4, v * TIME * 0.02)).b);
	float thread = pow(1.0 - clamp(net * 2.6, 0.0, 1.0), 5.0);
	float torn = smoothstep(mix(0.98, 0.72, thick), mix(1.22, 0.98, thick), run_of(q * vec2(3.1, 1.7)) * 0.85 + white * 0.62);
	colour = seen * mix(vec3(1.12, 1.2, 1.24), vec3(0.42, 0.58, 0.66), max(thick * 0.8, rim * 0.35));
	colour = mix(colour, deep * (0.35 + 0.9 * h), thick * 0.62);
	// (what is on the film is the running of it: thin, and let through between)
	float runs = smoothstep(0.58, 0.86, h) * (1.0 - thick);
	colour += lit * (0.03 * thick + rim * mix(0.6, 0.85, thick) + runs * 0.022 + thread * mix(0.028, 0.16, thick)) * fierce;
	colour = mix(colour, vec3(0.66, 0.75, 0.82) * (0.3 + 0.45 * fierce) * mix(0.55, 1.0, thick), torn * mix(0.55, 0.8, thick));
	shine = 0.04 + 0.5 * torn;
}

// Nothing of it right in front of your eye.
float clear_of_eye(float dist) {
	return smoothstep(0.55, 1.7, dist);
}
