shader_type spatial;
render_mode cull_back;

// What is left of a fourth of the sky on the tiles under it (rain_sky.gd):
// lumps of ice, thrown up as it lands, lying there, and going into the water.
// The instance says how fast it hops (x), when (y), and which way it turns (zw).
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float life = 9.0;
instance uniform float since = -1.0;

varying vec3 lp;

void vertex() {
	float t = max(since - INSTANCE_CUSTOM.y, 0.0);
	float up = INSTANCE_CUSTOM.x;
	float rest = up / 11.0;                             // (it is down again after this long)
	float a = min(t, rest);
	float go = clamp((life - since + INSTANCE_CUSTOM.y) / 2.5, 0.0, 1.0);
	lp = VERTEX;
	vec3 v = VERTEX * smoothstep(0.0, 0.06, t) * (0.25 + 0.75 * go) * step(0.001, go);
	float s = sin((a - rest) * 6.0 * (INSTANCE_CUSTOM.z - 0.5));
	float k = cos((a - rest) * 6.0 * (INSTANCE_CUSTOM.z - 0.5));
	v.xy = vec2(v.x * k - v.y * s, v.x * s + v.y * k);
	VERTEX = v + (inverse(mat3(MODEL_MATRIX)) * vec3((INSTANCE_CUSTOM.z - 0.5) * 3.0 * a, up * a - 11.0 * a * a - (1.0 - go) * 0.35, (INSTANCE_CUSTOM.w - 0.5) * 3.0 * a));
}

void fragment() {
	float n = texture(noise, lp.xy * 0.7 + lp.zz * 0.31).r;
	ALBEDO = mix(vec3(0.34, 0.47, 0.57), vec3(0.80, 0.90, 0.96), n);
	ROUGHNESS = mix(0.10, 0.45, n);
	SPECULAR = 0.6;
	EMISSION = vec3(0.10, 0.16, 0.20) * (0.4 + 0.6 * n);
}
