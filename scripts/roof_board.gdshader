shader_type spatial;
// The face of a billboard: a picture (tools/make_boards.gd) printed on sheets
// and pasted up edge to edge, lit from under by a row of lamps on arms, their
// pools running up it. `power` is the current it gets: 0 and it is only a
// picture in the dark. UV is across it and down it.
#include "causeway.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 size = vec2(14.0, 7.0);
uniform float lamps = 5.0;
uniform float power = 1.0;
uniform float own = 0.3;
uniform float gain = 1.0;
uniform float murk = 0.0;      // how much of it the weather would swallow: it burns brighter the further off you stand
varying vec3 way;

void vertex() {
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = UV * size;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(10.0, 32.0, far);
	vec4 big = texture(relief, p * 0.045 + own * 3.0);
	vec3 g = texture(grain, p * 0.5 + own).rgb;
	vec3 pic = texture(picture, UV).rgb;
	// the sheets: a hair out of line and each its own shade
	float w = size.x / round(size.x / 1.55);
	float i = floor(p.x / w);
	float x = fract(p.x / w) * w;
	pic *= mix(0.95, 1.04, h11(i + own * 40.0));
	float seam = line(min(x, w - x), 0.012);
	pic *= 1.0 - 0.42 * seam * near;
	float cross_ = line((fract(p.y / 3.5) - 0.5) * 3.5 + 1.75 * step(0.5, fract(p.y / 3.5)) - 1.75 * step(fract(p.y / 3.5), 0.5), 0.010);
	pic *= 1.0 - 0.25 * cross_ * near;
	// weather down it off the top edge, grime along its foot
	float r = runs(p + own * 11.0, 1.1, 2.4) * 0.5 + runs(p + 4.0, 3.3, 1.2) * 0.4;
	pic *= 1.0 - 0.32 * r * smoothstep(0.35, 0.7, big.a);
	pic = mix(pic, pic * vec3(0.52, 0.50, 0.47), smoothstep(0.55, 0.0, size.y - p.y) * 0.5 * (0.5 + g.r));
	// a corner or two lifted, the board bare behind
	vec2 c = min(p, size - p);
	float peel = c.x + c.y * 1.4 + (g.r - 0.5) * 0.35;
	float lift = step(0.55, h11(own * 7.0 + step(size.x * 0.5, p.x) + 2.0 * step(size.y * 0.5, p.y))) * smoothstep(0.62, 0.58, peel);
	pic = mix(pic, vec3(0.20, 0.165, 0.125) * (0.6 + 0.7 * g.r), lift);
	// the lamps along its foot
	float up = size.y - p.y;
	float pool = 0.0;
	for (float q = 0.0; q < lamps; q += 1.0) {
		float d = p.x - (q + 0.5) / lamps * size.x;
		float spread = 0.55 + up * 0.42;
		pool += exp(-d * d / (2.0 * spread * spread)) * (0.62 / spread + 0.34) ;
	}
	pool = mix(0.55, 1.0, clamp(pool * 0.62, 0.0, 1.25)) * mix(1.10, 0.80, smoothstep(0.0, size.y, up));
	vec2 wrinkle = (texture(relief, p * vec2(0.09, 0.05) + own).rg - 0.5) * 0.14 + vec2(sign(x - w * 0.5) * smoothstep(0.05, 0.0, min(x, w - x)) * 0.10, 0.0) * near;
	ALBEDO = pic * 0.62;
	EMISSION = pic * pool * power * gain * (1.0 + murk * (0.25 + 3.6 * smoothstep(8.0, 64.0, far)));
	ROUGHNESS = mix(0.62, 0.34, rain);
	SPECULAR = 0.35;
	NORMAL = leant(normalize(NORMAL), VERTEX, p, wrinkle);
}
