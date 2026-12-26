shader_type spatial;
render_mode specular_disabled;
// The hills under the far slums (slum_far.gd): earth, rubbish, and scrub where
// nobody has built yet.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float a = texture(grain, p * 0.011).r;
	float b = texture(grain, p * 0.063 + 0.3).r;
	vec3 earth = mix(vec3(0.1, 0.072, 0.047), vec3(0.2, 0.15, 0.1), b);
	vec3 scrub = mix(vec3(0.045, 0.058, 0.03), vec3(0.09, 0.1, 0.05), b);
	ALBEDO = mix(earth, scrub, smoothstep(0.44, 0.6, a * 0.65 + b * 0.35));
	ROUGHNESS = 1.0;
}
