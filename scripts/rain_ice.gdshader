shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_prepass_alpha;

// The sky over THE RAIN's last stage, freezing (rain_sky.gd): a dome of panes,
// jagged as broken glass, in four parts that broke jagged from each other
// (rain_sky.gd _break_up), and every pane starred from its own middle. It comes in from the rim (`front`), the cracks
// running ahead of the ice. Each fourth of it is a mesh of its own, and when he
// lets that go (`drop`, seconds) its panes come down and turn as they come.
//   UV    how far in from its edge a pane this is (0..1), which face (0 under, 1 side, 2 top)
//   UV2   the metres from the pane's middle to this edge of it, a number for this facet
//   COLOR which corner of the facet: r, g the edge's two ends, b the pane's middle; a: this edge is where two of the four part
//   CUSTOM0 the pane's middle, its number
//   CUSTOM1 where it lands, how late it goes, and which way in is from this edge (x, z)
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float front = 1.3;
uniform float solid : hint_range(0, 1) = 0.0;
uniform float pulse = -1.0;                       // a light run in along the cracks as it shuts
uniform float melt : hint_range(0, 1) = 0.0;
uniform float day = 1.0;                          // the light behind it
uniform vec3 sun_dir = vec3(0.33, 0.81, 0.49);
uniform vec3 wrath_col : source_color = vec3(1.0, 0.16, 0.07);
instance uniform float drop = -1.0;
instance uniform float lurch = 0.0;
instance uniform float wrath = 0.0;

const float G = 158.0;
const float ACROSS = 107.0;
const float THICK = 1.6;                          // (rain_sky.gd's)

varying vec3 rest;
varying vec3 wp;
varying vec3 wn;
varying vec3 bary;
varying flat vec2 inward;
varying flat float parts;
varying flat vec4 pane;                           // its number, the metres to this edge, which face, the facet's number

void vertex() {
	rest = VERTEX;
	bary = COLOR.rgb;
	parts = COLOR.a;
	vec3 c = CUSTOM0.xyz;
	float n = CUSTOM0.w;
	pane = vec4(n, UV2.x, UV.y, UV2.y);
	inward = CUSTOM1.zw;
	vec3 r = fract(vec3(n) * vec3(7.13, 13.71, 23.97)) - 0.5;
	float t = max(drop - CUSTOM1.y, 0.0);
	float land = CUSTOM1.x;
	float y = c.y - lurch * (0.8 + 1.8 * (r.x + 0.5)) - 0.5 * G * t * t;
	float gone = smoothstep(land + 2.0, land - 1.5, y);
	vec3 v = (VERTEX - c) * (1.0 - 0.022 * lurch - 0.09 * min(t, 1.0)) * (1.0 - gone);
	vec3 ax = normalize(vec3(r.y, r.z * 0.4, r.x) + vec3(1e-3));
	float a = r.z * 0.07 * lurch + (r.x + r.y) * 0.95 * t * t;
	float s = sin(a);
	float k = cos(a);
	VERTEX = vec3(c.x, max(y, land - 1.5), c.z) + v * k + cross(ax, v) * s + ax * dot(ax, v) * (1.0 - k);
	NORMAL = NORMAL * k + cross(ax, NORMAL) * s + ax * dot(ax, NORMAL) * (1.0 - k);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (pane.z > 0.5 && solid < 0.5) { discard; }          // (until it is whole there is nothing between the panes)
	vec2 p = rest.xz;
	float broad = texture(noise, p / 151.0).r;
	float fine = texture(noise, p / 37.0 + 0.31).r;
	float hair = texture(noise, p / 9.0 + 0.7).r;
	// how far behind the edge of it this is
	float deep = length(p) / ACROSS + (broad - 0.5) * 0.42 + (fine - 0.5) * 0.16 + (hair - 0.5) * 0.05 + (pane.x - 0.5) * 0.06 - front;
	float ice = smoothstep(0.0, 0.022, deep);
	float thick = smoothstep(0.0, 0.40, deep);

	// ---- the cracks: between the panes, wider between the fourths of it
	float edge = UV.x * pane.y;
	float aa = fwidth(edge) * 1.2 + 0.015;
	float w = mix(0.015 + 0.15 * smoothstep(0.35, 0.7, fine), 0.24, parts);
	float line = 1.0 - smoothstep(w, w + aa, edge);
	// and in each, from its middle: spokes, and the threads across them
	float astray = (texture(noise, p / 14.0 + pane.x).r - 0.5) * 0.30 * (1.0 - bary.b);
	float sp = abs(min(bary.r, bary.g) - astray * astray * 4.0);
	float spoke = 1.0 - smoothstep(0.0, 1.0, sp / (fwidth(sp) * 1.1 + 0.004));
	float ring = UV.x * 3.4 + (hair - 0.5) * 0.5 + (fine - 0.5) * 0.7 + pane.x * 0.6;
	float rd = abs(fract(ring) - 0.5);
	float thread = 1.0 - smoothstep(0.0, 1.0, rd / (fwidth(ring) * 1.3 + 0.012));
	float starred = smoothstep(0.30, 0.75, fract(pane.x * 5.37)) * smoothstep(0.36, 0.58, fine);
	float web = max(spoke, thread * 0.75) * (0.10 + 0.90 * starred) * mix(0.25, 1.0, smoothstep(0.0, 0.55, UV.x)) * step(pane.z, 0.5);

	// ---- the ice: the light comes through it, more by the sun, and no two panes alike
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	float sun = max(dot(ray, sun_dir), 0.0);
	// (looked at aslant you see up into the crack, the side of the pane beyond it)
	float into = -THICK / 1.31 * dot(ray.xz, inward) / max(ray.y, 0.16);
	float cleft = pane.z < 0.5 && into > 0.05 ? 1.0 - smoothstep(into - aa, into + aa, edge) : 0.0;
	float body = 0.12 + 0.62 * broad + 0.5 * (fine - 0.5) + 0.3 * (hair - 0.5) + (pane.x - 0.5) * 0.24 + (pane.w - 0.5) * 0.15;
	vec3 col = mix(vec3(0.075, 0.125, 0.185), vec3(0.47, 0.61, 0.73), clamp(body, 0.0, 1.0));
	col *= 0.66 + 0.34 * smoothstep(0.0, 2.6, edge);
	col = mix(col, mix(vec3(0.60, 0.75, 0.86), vec3(0.20, 0.31, 0.42), clamp(edge / max(into, 0.05), 0.0, 1.0)) * (0.55 + 0.75 * hair), cleft * 0.62);
	col += vec3(0.62, 0.60, 0.54) * (pow(sun, 24.0) * 0.55 + pow(sun, 5.0) * 0.16);
	if (pane.z > 0.5) {
		col = mix(vec3(0.16, 0.25, 0.34), vec3(0.86, 0.94, 1.0), clamp(0.18 + 0.8 * dot(wn, sun_dir), 0.0, 1.0)) * (0.7 + 0.5 * hair);
	}
	col *= day;
	float glint = 0.72 + 0.5 * hair;
	vec3 crack = vec3(0.74, 0.90, 1.0) * glint * (0.45 + 0.55 * day);
	float run = exp(-pow((length(p) / ACROSS - pulse) / 0.09, 2.0));
	crack *= 1.0 + 3.2 * run;
	crack = mix(crack, vec3(0.30, 0.10, 0.09), wrath * 0.8);
	col = mix(col, crack, web * 0.5);
	col = mix(col, crack * 1.2, line * (0.55 + 0.45 * smoothstep(0.35, 0.6, fine)));
	// he has hold of this part of it
	float beat = 0.75 + 0.35 * sin(TIME * 34.0 + pane.x * 30.0);
	float red = wrath * (line * 2.3 + web * 0.9 + exp(-edge * 0.8) * 0.75 + cleft * 0.5 + 0.05) * beat;
	col = mix(col, col * vec3(0.50, 0.24, 0.26), wrath * 0.85) + wrath_col * red;

	// ---- where there is any of it yet
	float ahead = smoothstep(-0.34, -0.05, deep + (pane.w - 0.5) * 0.16);
	float a = ice * mix(0.42, 0.975, thick);
	a = max(a, line * ahead * 0.8);
	a = max(a, web * smoothstep(-0.13, 0.02, deep) * 0.6);
	a = mix(a, 1.0, solid);
	a *= 1.0 - smoothstep(fine - 0.18, fine + 0.18, melt * 1.36 - 0.18);
	ALBEDO = col;
	ALPHA = a;
}
