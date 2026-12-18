shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

// A thin hot jet with exhaust sliding down its length. Correct for the
// viewing angle so the outer falloff stays soft along the line of fire.
varying vec3 axis;
void vertex() {
	axis = normalize(MODELVIEW_MATRIX[1].xyz);
}
void fragment() {
	float angle = max(0.06, length(cross(VIEW, axis)));
	float facing = clamp(dot(NORMAL, VIEW) / angle, 0.0, 1.0);
	float radius = sqrt(max(0.0, 1.0-facing*facing));
	float flow = UV.y*57.0 - TIME*23.0;
	float ripple = sin(flow + 1.6*sin(18.85*UV.x + TIME*7.0));
	float heat = 1.0 - smoothstep(0.01, 0.84 + 0.08*ripple, radius);
	ALBEDO = mix(vec3(1.4,0.14,0.018), vec3(3.2,1.19,0.24), heat*heat);
	ALPHA = heat*heat * (0.82 + 0.09*ripple);
}
