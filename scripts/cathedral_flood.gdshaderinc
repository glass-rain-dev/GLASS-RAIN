// Ankle-deep water over the paving. The room is sealed apart from the
// breaches. Reflect the great east window and the open roof in their actual
// planes without a second camera or a screen-space reflection pass.
uniform sampler2D east_pane : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paving : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D velvet : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 east_plane; // z, centre height, width, height
uniform vec4 aisle; // centre z, width, length, repeats
uniform vec4 broken_roof; // centre xz, half size
uniform float lightning = 1.0;

float ringlet(vec2 p, float t) {
	vec2 cell = floor(p);
	float seed = hash(cell);
	float age = fract(t + seed * 11.0);
	vec2 xy = fract(p) - 0.5 + (vec2(seed, hash(cell.yx + 3.0)) - 0.5) * 0.29;
	float d = length(xy) - age * 0.31;
	return (1.0 - age) * (1.0 - smoothstep(0.002, 0.03, abs(d)));
}

vec3 flood_light(vec3 at, vec3 n, vec3 ray, float fres, float chop, float swell, float eye_distance) {
	vec3 r = reflect(ray, n);
	vec2 p = at.xz;
	float hall = (1.0 - smoothstep(10.0, 16.0, abs(at.x))) * (1.0 - smoothstep(62.0, 69.0, abs(at.z)));
	vec3 reflected = vec3(0.0);
	if (hall > 0.0 && r.z > 0.08) {
		vec2 hit = at.xy + r.xy * ((east_plane.x - p.y) / r.z);
		vec2 uv = vec2(0.5) - (hit - vec2(0.0, east_plane.y)) / east_plane.zw;
		if (min(uv.x, uv.y) > 0.0 && max(uv.x, uv.y) < 1.0) {
			vec4 image = textureLod(east_pane, uv, 4.8 + 1.8 * chop);
			reflected += image.rgb * image.a * (0.26 + fres * 0.72);
		}
	}
	vec2 overhead = p + r.xz * (58.0 / max(0.05, r.y));
	vec2 aperture = abs(overhead - broken_roof.xy) / broken_roof.zw;
	float light = 1.0 - smoothstep(0.8, 1.45, max(aperture.x, aperture.y));
	reflected += vec3(0.12, 0.17, 0.24) * light * (0.26 + fres);
	float breach = 1.0 - smoothstep(3.5, 9.5, abs(p.y + 31.2));
	float spill = smoothstep(12.0, 26.0, -p.x) * breach;
	vec2 drip = abs((p - broken_roof.xy) / broken_roof.zw);
	float rain = max(spill, 1.0 - smoothstep(0.75, 1.6, max(drip.x, drip.y)));
	float ripples = ringlet(p * 1.53, TIME * 1.75) + ringlet(p.yx * 1.15, TIME * 1.31);
	float near = 1.0 - smoothstep(8.0, 25.0, eye_distance);
	reflected += vec3(0.09, 0.14, 0.21) * (ripples * (0.058 + rain * 0.54) * near + spill * (0.12 + 0.4 * swell));
	return reflected * lightning;
}

vec3 inundated_floor(vec2 p, vec3 n, float down, vec3 water) {
	vec2 q = p + n.xz * 1.16;
	vec3 tile = texture(paving, q * 0.25).rgb;
	vec2 uv = vec2(q.x / aisle.y, (q.y - aisle.x) / aisle.z);
	vec3 cloth = texture(velvet, uv * vec2(1.0, aisle.w) + 0.5).rgb;
	float red = 1.0 - smoothstep(0.488, 0.505, max(abs(uv.x), abs(uv.y)));
	float indoors = 1.0 - smoothstep(25.0, 26.0, abs(q.x));
	indoors = max(indoors, (1.0 - smoothstep(15.0, 15.6, abs(q.y - 7.8))) * (1.0 - smoothstep(58.8, 59.6, abs(q.x))));
	indoors *= 1.0 - smoothstep(67.9, 68.9, abs(q.y));
	vec3 below = mix(tile, cloth, red) * vec3(0.68, 0.82, 0.92);
	return mix(water, below, indoors * smoothstep(0.02, 0.8, down) * 0.42);
}
