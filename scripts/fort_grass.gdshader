shader_type spatial;
render_mode cull_disabled;
// The hill's grass, a blade at a time: dark at the foot, straw at the tip,
// stirring; in the typhoon flat down the wind. UV.x which blade, UV.y how far up
// it. It sinks into the ground as it comes to `gone` metres off.
uniform sampler2D grain : repeat_enable;
uniform sampler2D relief : repeat_enable;
uniform float waterline = -100.0;
uniform float rain = 0.0;
uniform float gone = 58.0;
uniform float gale = 0.0;
uniform vec2 wind = vec2(0.8, 0.6);
varying vec3 tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float k = 1.0 - smoothstep(gone * 0.66, gone, distance(root, CAMERA_POSITION_WORLD));
	float t = TIME;
	float gust = sin(t * mix(0.9, 3.1, gale) - dot(root.xz, wind) * 0.21) * 0.5 + sin(t * mix(1.7, 6.3, gale) + root.x * 0.7 + UV.x * 5.0) * 0.3;
	float bend = UV.y * UV.y * (mix(0.05, 0.42, gale) + gust * mix(0.045, 0.16, gale));
	w.xz += wind * bend;
	w.y -= bend * mix(0.2, 0.62, gale);
	w.y = mix(root.y - 0.02, w.y, k);
	vec4 big = textureLod(relief, root.xz * 0.0113, 1.0);
	vec4 mid = textureLod(relief, root.xz * 0.071 + 0.3, 1.0);
	float tone = big.a * 0.5 + mid.a * 0.5;
	vec3 body = mix(vec3(0.052, 0.074, 0.022), vec3(0.185, 0.150, 0.066), smoothstep(0.30, 0.72, tone + (fract(UV.x * 7.3) - 0.5) * 0.5));
	tint = body * COLOR.rgb * mix(0.34, 1.55, UV.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.45));
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = tint * (1.0 - 0.3 * rain);
	ROUGHNESS = mix(0.8, 0.5, rain);
	SPECULAR = 0.22;
	BACKLIGHT = tint * 0.9;
}
