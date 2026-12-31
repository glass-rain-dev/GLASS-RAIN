shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The aurora: a folded ribbon hung over the wood (home_art.gd `_aurora`), green
// along its foot, thinning through teal to violet, in rays that slide along it.
// UV hundreds of metres along it, and up it. `much`: weather.gd dims it.
uniform float much = 1.0;
uniform float own = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;

void fragment() {
	float t = TIME * 0.011;
	float x = UV.x + own;
	float slow = texture(relief, vec2(x * 0.045 + t * 0.35, 0.21 + own)).a;
	float ray = texture(relief, vec2(x * 0.62 + t * 1.6, 0.13 + own + UV.y * 0.018)).a;
	float fine = texture(grain, vec2(x * 1.25 - t * 2.3, 0.4 + own + UV.y * 0.006)).g;
	float top = 0.30 + 0.70 * smoothstep(0.32, 0.70, slow * 0.6 + ray * 0.4);
	float v = UV.y / top;
	float foot = smoothstep(0.0, 0.035 + 0.05 * ray, UV.y);
	float body = foot * exp(-v * 3.0) * (1.0 - smoothstep(0.75, 1.15, v));
	float rays = mix(0.70, 1.30, smoothstep(0.25, 0.75, ray)) * mix(0.86, 1.14, fine);
	float here = smoothstep(0.34, 0.60, slow);
	vec3 c = mix(vec3(0.16, 1.0, 0.46), vec3(0.10, 0.72, 0.62), smoothstep(0.04, 0.34, v));
	c = mix(c, vec3(0.38, 0.24, 0.80), smoothstep(0.30, 0.95, v));
	c += vec3(0.20, 0.9, 0.42) * exp(-UV.y * 26.0) * 0.8;
	float ends = smoothstep(0.0, 0.16, COLOR.r) * smoothstep(1.0, 0.84, COLOR.r);
	ALBEDO = c * body * rays * (0.22 + 0.95 * here) * ends * much * 0.62;
}
