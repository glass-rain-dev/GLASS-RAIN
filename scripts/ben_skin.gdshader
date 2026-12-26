shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// BEN (ben.gd), drawn as the console he came off drew things: every corner
// lands on a coarse grid of the screen, his sheet is never smoothed, he has one
// lamp of his own that nothing on the map can turn off, and five bits a channel,
// dithered. Water runs down him in the sheet's own pixels.

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float bright = 0.62;
uniform float glitch = 0.0;      // how far the model has come apart, 0 to 1

const float LINES = 130.0;       // the grid, in half screens

float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3679) + 0.137);
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x * 7.31);
}

void vertex() {
	vec3 v = VERTEX;
	if (glitch > 0.0) {
		// slices of him thrown sideways, others the next beat
		float beat = floor(TIME * 15.0);
		float slice = floor(v.y * 7.0);
		float gone = step(1.0 - 0.55 * glitch, hash(vec2(slice, beat)));
		v.x += gone * (hash(vec2(beat, slice + 3.0)) - 0.5) * 0.85 * glitch;
		v.z += gone * (hash(vec2(beat + 9.0, slice)) - 0.5) * 0.4 * glitch;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(v, 1.0));
	if (clip.w > 0.12) {
		vec2 grid = vec2(LINES * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, LINES);
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec2 uv = UV;
	if (glitch > 0.0) {
		// ...and patches of him wearing the wrong part of the sheet
		vec2 block = floor(UV * 20.0);
		if (hash(block + floor(TIME * 12.0)) > 1.0 - 0.3 * glitch) {
			uv = fract(uv + vec2(0.75, 0.75));
		}
	}
	vec3 c = texture(sheet, uv).rgb;
	float lamp = dot(normalize(NORMAL), normalize(vec3(-0.42, 0.62, 0.66)));
	c *= 0.34 + 0.66 * clamp(lamp * 0.62 + 0.42, 0.0, 1.0);
	vec2 px = floor(UV * 128.0);
	float run = fract(px.y / 30.0 - TIME * (0.3 + 0.6 * hash(vec2(px.x, 2.0))) + hash(vec2(px.x, 5.0)));
	c += step(0.94, run) * step(0.62, hash(vec2(px.x, 8.0))) * (c * 0.5 + vec3(0.004, 0.016, 0.016));
	ivec2 q = ivec2(FRAGCOORD.xy * 0.5) % 4;
	int b[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	float d = (float(b[q.y * 4 + q.x]) + 0.5) / 16.0 - 0.5;
	c = pow(max(c * bright, vec3(0.0)), vec3(1.0 / 2.2));
	c = clamp(floor(c * 31.0 + 0.5 + d) / 31.0, 0.0, 1.0);
	ALBEDO = pow(c, vec3(2.2));
}
