shader_type spatial;
render_mode cull_disabled;
// Dead grass through the snow, a stem at a time, rimed: UV.x which, UV.y how far
// up it. It sinks as it comes to `gone` metres off.
uniform sampler2D grain : repeat_enable;
uniform sampler2D relief : repeat_enable;
uniform float waterline = -100.0;
uniform float rain = 0.0;
uniform float gone = 34.0;
uniform float gale = 0.0;
uniform vec2 wind = vec2(0.8, 0.6);
varying vec3 tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float k = 1.0 - smoothstep(gone * 0.6, gone, distance(root, CAMERA_POSITION_WORLD));
	float t = TIME;
	float gust = sin(t * mix(0.8, 3.7, gale) - dot(root.xz, wind) * 0.3) * 0.5 + sin(t * mix(1.5, 7.0, gale) + root.x + UV.x * 5.0) * 0.3;
	float bend = UV.y * UV.y * (mix(0.03, 0.34, gale) + gust * mix(0.02, 0.13, gale));
	w.xz += wind * bend;
	w.y = mix(root.y - 0.04, w.y - bend * 0.4, k);
	tint = mix(vec3(0.105, 0.080, 0.050), vec3(0.255, 0.205, 0.140), UV.y) * COLOR.rgb;
	tint = mix(tint, vec3(0.50, 0.55, 0.62), smoothstep(0.45, 1.0, UV.y + 0.25 * fract(UV.x * 7.7)) * 0.55);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.4));
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = tint * 0.6;
}
