shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float aim : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 glass = UV * 2.0 - 1.0;
	float radius = length(glass);
	if (radius > 1.0) {
		discard;
	}
	// At the hip the coating holds the sky and the glass is dark: you see down
	// into the tube (rifle_bore), never out of the far end. It clears as the eye
	// comes onto the optic.
	float sighted = smoothstep(0.65, 0.99, aim);
	float rim = smoothstep(0.58, 1.0, radius);
	// A curved reflection drifts across the coating as the rifle turns.
	vec2 tilt = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
	float band = glass.y + 0.48 + 0.28 * tilt.y + 0.18 * glass.x * glass.x + 0.35 * tilt.x * glass.x;
	float glint = 1.0 - smoothstep(0.0, 0.13, abs(band));
	float sky = 1.0 - smoothstep(-0.16, 0.40, band);
	vec3 reflection = vec3(0.014, 0.030, 0.039) + vec3(0.13, 0.21, 0.25)
		* (0.36 * sky + 0.60 * glint);
	vec3 color = mix(reflection, vec3(0.007, 0.013, 0.018), sighted);
	float opacity = mix(0.34 + 0.16 * sky + 0.16 * glint, 0.018, sighted) + rim * rim * 0.21;

	// Etched in lens space, so the cross translates and rolls with the eyepiece.
	// Convert distance to each axis to pixels to keep the lines thin at any zoom.
	vec2 pitch = sqrt(dFdx(glass) * dFdx(glass) + dFdy(glass) * dFdy(glass));
	vec2 delta = abs(glass) / max(pitch, vec2(0.00001));
	float line = min(delta.x, delta.y);
	float half_width = clamp(VIEWPORT_SIZE.y * 0.00072, 0.85, 1.75);
	float ink = 1.0 - smoothstep(half_width - 0.45, half_width + 0.45, line);
	float edge = 1.0 - smoothstep(half_width, half_width + 1.42, line);
	float reveal = smoothstep(0.78, 0.96, aim);
	float outline = (1.0 - ink) * edge * 0.28;
	float stroke = (ink + outline) * reveal;
	// Composite the fine pale keyline separately from the dark hairline.
	ALPHA = opacity + stroke * (1.0 - opacity);
	ALBEDO = (color * opacity * (1.0 - stroke) + vec3(0.48) * outline * reveal) / ALPHA;
}
