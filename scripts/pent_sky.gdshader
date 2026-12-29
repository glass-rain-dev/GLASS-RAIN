shader_type sky;
// The night over the city: low cloud, lit from under by the streets for as far
// as they go, dark overhead; and the lightning in it. Nothing in here may use
// TIME, or its light is made anew each frame.
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float flash = 0.0;
uniform vec3 bolt = vec3(0.5, 0.35, -0.7);        // which way the last of it was
uniform float storm = 0.0;                         // 0 a clear dry night, 1 the gale

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec2 p = d.xz / (up + 0.16);
	float a = texture(clouds, p * 0.045).a;
	float b = texture(clouds, p * 0.13 + 0.37).a;
	float c = texture(clouds, p * 0.41 + 0.11).a;
	float body = a * 0.55 + b * 0.30 + c * 0.15;
	float thick = smoothstep(0.34, 0.66, body + storm * 0.12);
	vec3 night = mix(vec3(0.010, 0.014, 0.030), vec3(0.0045, 0.0065, 0.016), smoothstep(0.0, 0.8, up));
	vec3 under = mix(vec3(0.040, 0.027, 0.021), vec3(0.013, 0.0125, 0.018), smoothstep(0.02, 0.55, up));
	under *= mix(0.55, 1.25, smoothstep(0.3, 0.7, b * 0.6 + c * 0.4));
	vec3 col = mix(night, under, mix(0.35 + 0.55 * thick, 0.95, storm * 0.6));
	// stars, where there is a gap for them
	if (storm < 0.2) {
		vec3 q = floor(d * 190.0);
		float s = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		col += vec3(0.65, 0.72, 0.9) * step(0.9985, s) * (1.0 - thick) * smoothstep(0.12, 0.4, up) * 0.35;
	}
	float haze = exp(-max(d.y, 0.0) * 9.0);
	col = mix(col, vec3(0.050, 0.034, 0.028), haze * 0.75);
	if (d.y < 0.0) { col = mix(vec3(0.040, 0.028, 0.024), vec3(0.008, 0.0075, 0.010), smoothstep(0.0, -0.25, d.y)); }
	float near = pow(max(dot(d, normalize(bolt)), 0.0), 5.0);
	col += vec3(0.42, 0.52, 0.86) * flash * (0.10 + 1.5 * near) * mix(0.4, 1.5, thick) * smoothstep(-0.06, 0.12, d.y);
	COLOR = col;
}
