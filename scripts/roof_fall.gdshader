shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Water going over the edge of a flooded roof and down into the street. UV.x is
// metres across it and UV.y the seconds since it left the roof, so all of it
// runs at the pace it falls; COLOR.r is how far across, 0 to 1, COLOR.a how much
// of it there is. It goes over as a sheet, tears into ropes, and is mist before
// it is down.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
instance uniform float run = 20.0;           // how far down the first of it has got, in seconds

void fragment() {
	float t = UV.y - TIME;
	float rope = texture(relief, vec2(UV.x * 0.35, t * 0.26)).a;
	float strand = texture(grain, vec2(UV.x * 1.7, t * 0.70)).r;
	float bead = texture(grain, vec2(UV.x * 4.7 + 0.3, t * 2.1)).g;
	float torn = smoothstep(0.10, 1.35, UV.y);
	float whole = 0.55 + 0.45 * strand;
	float ropes = smoothstep(0.36, 0.70, rope * 0.42 + strand * 0.34 + bead * 0.24);
	float ragged = 0.10 + 0.22 * torn;
	float in_ = COLOR.r + (rope - 0.5) * 0.24;
	float across = smoothstep(0.0, ragged, in_) * smoothstep(1.0, 1.0 - ragged, in_);
	float gone = 1.0 - smoothstep(1.3, 2.65, UV.y);
	ALPHA = clamp(mix(whole, ropes, torn) * across * COLOR.a * mix(0.80, 0.62, torn) * gone * smoothstep(run, run - 0.2, UV.y), 0.0, 1.0);
	ALBEDO = mix(vec3(0.10, 0.12, 0.14), vec3(0.78, 0.84, 0.90), clamp(torn * 0.9 + (strand - 0.35) * 0.6, 0.0, 1.0));
	ROUGHNESS = mix(0.12, 0.8, torn);
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (vec3(strand, bead, 0.5) - 0.5) * 0.5);
}
