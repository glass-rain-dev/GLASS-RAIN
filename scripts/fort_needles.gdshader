shader_type spatial;
render_mode cull_disabled;
// The wood's needles: near black under the boughs, blue-green out at their
// ends, brown here and there; COLOR how much light reaches them.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform float waterline = -100.0;
uniform float rain = 0.0;
uniform float gale = 0.0;
varying vec3 world;
varying flat float own;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = fract(sin(dot(floor(root.xz), vec2(1.37, 2.71))) * 91.7);
	float up = max(world.y - root.y, 0.0);
	float sway = sin(TIME * mix(0.6, 1.9, gale) + own * 6.0 + up * 0.08) * up * up * mix(0.00008, 0.0011, gale);
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	float g = texture(grain, vec2(world.x + world.z, world.y) * 0.55).r;
	vec3 col = mix(vec3(0.014, 0.024, 0.017), vec3(0.054, 0.078, 0.044), COLOR.r * (0.4 + 0.9 * g));
	col = mix(col, vec3(0.088, 0.070, 0.030), 0.35 * step(0.82, own) + 0.12 * g);
	ALBEDO = col * (1.0 - 0.25 * rain);
	ROUGHNESS = 0.86;
	SPECULAR = 0.2;
	BACKLIGHT = col * 0.5;
}
