shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// The light in among the shards of the hospital in THE RAIN's last stage
// (hospital_shards.gd): a sheet of it behind each, seen only through the cracks.
// It stays where it is, and goes out as the shard is taken from before it.
uniform sampler2D shards : filter_nearest, repeat_disable;     // (hospital.gdshaderinc: the third texel of each)
uniform vec3 seam : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 wrath : source_color = vec3(1.0, 0.16, 0.07);
uniform float light = 0.0;

varying vec3 wp;
varying flat float hot;
varying flat float there;
varying flat float near;        // how near to where the wall was struck: the light is strongest there
varying float edge;             // 0 at the edge of the sheet, where the next one's takes over

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float cloud(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec4 how = texelFetch(shards, ivec2(2, int(CUSTOM0.x + 0.5)), 0);
	hot = how.x;
	there = how.w;
	near = CUSTOM0.y;
	edge = CUSTOM0.z;
	if (there < 0.01) { VERTEX = vec3(0.0); }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float tide = 0.8 + 0.2 * sin(wp.y * 0.21 + (wp.x + wp.z) * 0.07 - TIME * 1.15);
	// not a wall of it but a depth: three veils of it, one behind another, each
	// slower and brighter than the last, so that it shifts as you go by
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 up = vec3(0.0, -TIME, 0.0);
	float n = cloud(wp * 1.5 + up * 0.55) * 0.34 + cloud((wp + v * 1.6) * 0.8 + up * 0.32 + 7.0) * 0.36 + cloud((wp + v * 4.0) * 0.36 + up * 0.17 + 19.0) * 0.5;
	float much = (0.42 + 1.5 * smoothstep(0.28, 0.95, n) + 0.7 * near * near) * tide;
	// (deep in it is white; where it is thin, amber)
	vec3 col = mix(seam * vec3(1.0, 0.7, 0.44), seam, smoothstep(0.2, 1.2, much));
	ALBEDO = mix(col, wrath * 1.3, hot) * much * light * there * 1.7;
	ALPHA = clamp(edge, 0.0, 1.0);
}
