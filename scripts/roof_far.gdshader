shader_type spatial;
render_mode specular_schlick_ggx;
// The city past the block, seen over a street or a mile of roofs. UV is metres
// along a wall and down from its top; UV2.x how it is glazed (0 a wall with
// windows in it, 1 ribbons, 2 all glass, 3 nothing: a tank, a stair head, a
// spire), UV2.y its own chance; COLOR its stone. The windows are painted on, and
// go to one even tone where they are smaller than the screen's dots. The power
// is out: a lamp here and there.
uniform float power = 1.0;
uniform float rain = 0.0;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D grain : filter_linear_mipmap;
uniform float waterline = -100.0;
varying vec3 n_;
varying flat vec2 what;

float h21(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 4096);
	uint n = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 16777215u) / 16777215.0;
}

void vertex() {
	what = UV2;
	n_ = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	int k = int(what.x + 0.5);
	float own = what.y;
	vec2 p = UV;
	vec2 px = fwidth(p) + 1e-5;
	vec3 stone = COLOR.rgb;
	float blot = texture(grain, p * 0.021 + own).r;
	vec3 col = stone * (0.72 + 0.45 * blot);
	float rough = 0.92;
	vec3 glow = vec3(0.0);
	if (n_.y > 0.5) {
		col = stone * 0.42 + 0.02;
	} else if (k < 3) {
		vec2 cell = vec2(k == 1 ? 5.4 : mix(1.9, 3.1, fract(own * 7.0)), mix(3.1, 3.8, fract(own * 13.0)));
		vec2 c = p / cell;
		vec2 f = abs(fract(c) - 0.5) * cell;
		vec2 w = (k == 0 ? vec2(0.27, 0.27) : k == 1 ? vec2(0.47, 0.23) : vec2(0.465, 0.44)) * cell;
		vec2 e = clamp((w - f) / px + 0.5, 0.0, 1.0);
		vec2 flat_ = clamp(px / cell * 2.6 - 0.7, 0.0, 1.0);
		vec2 share = 2.0 * w / cell;
		float pane = mix(e.x, share.x, flat_.x) * mix(e.y, share.y, flat_.y);
		pane *= smoothstep(0.8, 1.6, p.y);
		float h = h21(c + own * 97.0);
		col = mix(col, vec3(0.012, 0.015, 0.021) * (0.6 + 0.9 * h), pane);
		rough = mix(rough, 0.20, pane * step(0.35, h));
		// one lamp in forty, on the floors that have any
		float floor_ = h21(vec2(own * 511.0, floor(c.y)));
		float on = step(1.0 - 0.055 * step(0.45, floor_), h21(c + own * 31.0 + 5.0));
		vec3 warm = mix(vec3(1.0, 0.56, 0.24), vec3(0.75, 0.86, 1.0), step(0.78, h21(c + 41.0)));
		glow = warm * on * pane * (0.35 + 0.65 * h) * 1.15 * power;
		// a string course every few floors
		float band = fract(p.y / (cell.y * 5.0));
		col *= 1.0 + 0.25 * (1.0 - smoothstep(0.0, 0.03 + px.y / 16.0, band)) * clamp(1.0 - px.y, 0.0, 1.0);
	}
	col *= mix(1.0, 0.62, smoothstep(0.0, 60.0, p.y) * 0.7) * (1.0 - 0.25 * rain);
	ALBEDO = col;
	ROUGHNESS = mix(rough, rough * 0.7, rain);
	SPECULAR = 0.4;
	EMISSION = glow;
}
