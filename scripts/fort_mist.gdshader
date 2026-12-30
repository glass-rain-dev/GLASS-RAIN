shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_back, fog_disabled;
// Mist lying in the valleys: how much of it you look down through is how far
// the ground is behind its top. Gold toward the sun, blue away from it.
uniform sampler2D deep : hint_depth_texture, filter_nearest;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec3 lit : source_color = vec3(0.93, 0.70, 0.52);
uniform vec3 shade : source_color = vec3(0.40, 0.49, 0.64);
uniform vec3 sunward = vec3(0.76, 0.26, 0.60);
uniform float much = 1.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = texture(deep, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float through = max(length(v.xyz / v.w) - length(VERTEX), 0.0);
	vec3 look = normalize(world - CAMERA_POSITION_WORLD);
	float down = through * max(-look.y, 0.02);
	float n = texture(relief, world.xz * 0.0043 + TIME * vec2(0.00025, 0.00015)).a * 0.6 + texture(relief, world.xz * 0.013 - TIME * vec2(0.0004, 0.0)).a * 0.4;
	float a = 1.0 - exp(-down * mix(0.03, 0.24, smoothstep(0.28, 0.72, n)));
	a *= smoothstep(0.0, 0.05, -look.y) * (1.0 - smoothstep(330.0, 380.0, length(world.xz)));
	float toward = pow(clamp(0.5 + 0.5 * dot(normalize(look.xz), normalize(sunward.xz)), 0.0, 1.0), 3.0);
	ALBEDO = mix(shade, lit, clamp(toward * 0.85 + (n - 0.5) * 0.5, 0.0, 1.0));
	ALPHA = clamp(a * much * 0.92, 0.0, 1.0);
}
