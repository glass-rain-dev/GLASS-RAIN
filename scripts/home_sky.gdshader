shader_type sky;
// The Homestead's sky: a clear, bitter night near its end, the moon low in the
// south-west, stars, a few long thin rafts of cloud, the first grey-rose of
// morning behind the wood to the east. Nothing in it moves (TIME here would have
// its reflection made again every frame; the aurora is hung before it, home_aurora).
// weather.gd whitens it by these names as the snow comes on.
uniform vec3 zenith : source_color = vec3(0.045, 0.085, 0.165);
uniform vec3 horizon : source_color = vec3(0.155, 0.225, 0.335);
uniform vec3 glow : source_color = vec3(0.52, 0.36, 0.34);
uniform vec3 ground : source_color = vec3(0.10, 0.14, 0.20);
uniform vec3 cloud_lit : source_color = vec3(0.36, 0.44, 0.56);
uniform vec3 cloud_dark : source_color = vec3(0.085, 0.125, 0.195);
uniform float coverage = 0.35;
uniform float sun_amt = 1.0;

float h21(vec2 p) {
	uvec2 q = uvec2(ivec2(p + 4096.0));
	uint n = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 16777215u) / 16777215.0;
}
// Cloud: the blotches everything here is stained with (marsh_kit.gd `relief`), a few sizes of them.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
float fbm(vec2 p, int n) {
	float s = texture(relief, p * 0.071).a * 0.56 + texture(relief, p * 0.193 + 0.37).a * 0.29;
	return n < 4 ? s + 0.075 : s + texture(relief, p * 0.61 + 0.71).a * 0.15;
}
// Stars, `n` cells to a face: a point in some of them.
float stars(vec3 d, float n, float share) {
	vec3 a = abs(d);
	float m = max(a.x, max(a.y, a.z));
	float f = m == a.x ? 1.0 : (m == a.y ? 2.0 : 3.0);
	vec2 q = (m == a.x ? d.yz : (m == a.y ? d.xz : d.xy)) / m * n;
	vec2 c = floor(q);
	float h = h21(c + f * 311.0 + (d.x + d.y * 2.0 > 0.0 ? 77.0 : 0.0));
	vec2 at = 0.25 + 0.5 * vec2(h21(c * 1.7 + 9.0), h21(c * 2.3 + 41.0));
	return step(1.0 - share, h) * smoothstep(0.13, 0.03, length(q - c - at)) * mix(0.3, 1.0, fract(h * 97.0));
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 moon = LIGHT0_DIRECTION;
	float c = max(dot(d, moon), 0.0);
	vec3 col = mix(horizon, zenith, 1.0 - exp(-h * 3.1));
	// morning, a long way off yet
	float east = clamp(0.5 + 0.5 * dot(normalize(d.xz + 1e-5), vec2(0.94, 0.34)), 0.0, 1.0);
	col = mix(col, glow, exp(-h * 8.5) * pow(east, 5.0) * 0.55 * sun_amt);
	col = mix(col, mix(horizon, glow, 0.35), exp(-h * 3.6) * pow(east, 3.0) * 0.32 * sun_amt);
	vec2 at = d.xz / (h + 0.16);
	vec2 q = vec2(dot(at, vec2(0.80, 0.60)), dot(at, vec2(-0.60, 0.80))) * vec2(0.42, 1.25) + 3.3;
	vec2 warp = vec2(fbm(q * 0.8 + 1.3, 3), fbm(q * 0.8 + 8.1, 3)) - 0.47;
	int oct = AT_CUBEMAP_PASS ? 3 : 6;
	float n = fbm(q + warp * 1.1, oct);
	float lo = mix(0.70, 0.30, coverage);
	float thick = smoothstep(lo, lo + 0.26, n) * smoothstep(0.015, 0.12, h);
	if (!AT_CUBEMAP_PASS) {
		float s = stars(d, 170.0, 0.055) * 0.55 + stars(d, 74.0, 0.045);
		col += vec3(0.80, 0.88, 1.0) * s * (1.0 - thick) * smoothstep(0.02, 0.30, h) * sun_amt * 0.8;
		// the moon, three parts full
		float r = length(d - moon * dot(d, moon)) / 0.0148;
		if (c > 0.9 && r < 1.05) {
			vec3 up = normalize(cross(moon, vec3(0.3, 1.0, 0.1)));
			vec2 f = vec2(dot(d, up), dot(d, cross(moon, up))) / 0.0148;
			float sea = fbm(f * 2.3 + 7.0, 4);
			float lit = smoothstep(-0.55, -0.15, f.x * 0.9 + 0.35 * sqrt(max(1.0 - f.y * f.y, 0.0)));
			col = mix(col, vec3(0.93, 0.96, 1.0) * mix(0.75, 1.35, smoothstep(0.30, 0.62, sea)) * (0.06 + 1.5 * lit), smoothstep(1.02, 0.96, r) * (1.0 - 0.75 * thick) * sun_amt);
		}
	}
	col += vec3(0.62, 0.74, 1.0) * (pow(c, 22.0) * 0.11 + pow(c, 420.0) * 0.55) * sun_amt;
	vec3 cloud = mix(cloud_dark, cloud_lit, clamp(0.28 + pow(c, 5.0) * 1.3 * sun_amt + (1.0 - thick) * 0.35, 0.0, 1.0));
	cloud = mix(cloud, glow * 0.8, exp(-h * 5.0) * pow(east, 4.0) * 0.5 * sun_amt);
	col = mix(col, cloud, thick * 0.80);
	if (d.y < 0.0) {
		col = mix(col, ground, smoothstep(0.0, -0.10, d.y));
	}
	COLOR = col;
}
