shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, ambient_light_disabled;

// The water on the drowned (drowned.gd, ACT II): a film laid over the whole of a
// man, a Mangler or a drone, a little out from him, running down him all the
// time and lit coldly along its edge, so he is told from the living across a
// map. On a drone it is thick, it heaves, and it is all that moves it: `warn`
// lights its edge as it is about to fire, the drone having no lights of its own.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;     // Tex.masonry_grain: r cloud
uniform vec3 lit : source_color = vec3(0.5, 0.7, 0.82);
uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.13);
uniform float out_by = 0.012;        // how far off him it lies
uniform float heave = 0.0;           // how much it moves (m)
uniform float body = 0.3;            // how much of him it hides
uniform float edge = 0.5;            // the light in its edge
uniform float warn : hint_range(0, 1) = 0.0;
uniform float size = 1.0;            // the pattern's, for something scaled up
varying vec3 wp;
varying vec3 wn;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(at.x * 5.1 + TIME * 5.3) + sin(at.y * 6.7 - TIME * 7.7) + sin(at.z * 5.9 + TIME * 4.9);
	VERTEX += NORMAL * (out_by + heave * (0.5 + 0.17 * w) * (1.0 + warn));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 side = abs(wn);
	// (laid down whichever side of him this is, and running down it)
	vec2 p = (side.x > side.z ? wp.zy : wp.xy) / size;
	bool top = side.y > 0.8;
	if (top) { p = wp.xz / size; }
	float run = top ? TIME * 0.05 : TIME * 0.5;
	float wander = (texture(grain, p * vec2(0.6, 0.35)).r - 0.5) * 0.16;
	vec2 q = vec2(p.x + wander, p.y);
	// rivulets: long down him, narrow across, one lot over another
	float a = texture(grain, q * vec2(1.7, top ? 1.7 : 0.26) + vec2(0.0, run * 0.26)).r;
	float b = texture(grain, q * vec2(3.3, top ? 3.3 : 0.5) + vec2(0.37, run * 0.6)).r;
	float h = a * 0.62 + b * 0.38;
	float runs = smoothstep(0.47, 0.66, h);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.0);
	vec3 hot = mix(lit, vec3(0.55, 0.86, 1.0), warn);
	float w = 1.0 + 1.7 * warn;
	float far = mix(0.5, 1.2, smoothstep(4.0, 20.0, -VERTEX.z));       // (quiet beside you, told across a map)
	EMISSION = hot * edge * far * w * (rim * mix(0.4, 1.15, runs) + runs * 0.2);
	ALBEDO = mix(deep, lit * 0.4, runs * 0.5);
	ROUGHNESS = mix(0.5, 0.2, runs);
	SPECULAR = 0.5;
	ALPHA = clamp(body * mix(0.45, 1.15, runs) + rim * mix(0.25, 0.7, runs) + warn * 0.2, 0.0, 0.94);
}
