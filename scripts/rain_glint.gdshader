shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// What is left of the sky once it is down and there is nothing for it to fall
// through (rain_sky.gd _hang): crumbs of ice, hanging, each going its own slow
// way, and catching the sun as it turns over.
uniform float amount = 0.0;
varying float shine;

void vertex() {
	float n = float(INSTANCE_ID);
	float a = fract(n * 0.61803);
	float b = fract(n * 0.75488);
	float c = fract(n * 0.56984);
	vec3 sway = vec3(sin(TIME * 0.10 + a * 40.0), 0.7 * sin(TIME * 0.13 + b * 40.0), sin(TIME * 0.09 + c * 40.0)) * 1.4;
	vec3 at = MODEL_MATRIX[3].xyz + sway;
	float far = distance(at, CAMERA_POSITION_WORLD);
	// (a flash as a face of it comes round to you, and next to nothing between)
	float turn = sin(TIME * (0.5 + 1.6 * b) + a * 60.0);
	float flash = pow(max(turn, 0.0), 9.0);
	shine = (0.55 + flash * 2.0) * smoothstep(0.7, 2.2, far) * step(a, amount);
	float size = max(mix(0.030, 0.13, c * c * c), far * 0.0042) * (1.0 + 3.0 * flash);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	VERTEX = sway + (right * VERTEX.x + up * VERTEX.y) * size;
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float star = max(1.0 - (p.x + p.y), 0.0);
	float glare = exp(-p.x * 14.0) * (1.0 - p.y) + exp(-p.y * 14.0) * (1.0 - p.x);
	ALBEDO = vec3(0.80, 0.92, 1.0) * (star * star + 0.5 * glare);
	ALPHA = clamp(shine * 0.6, 0.0, 1.0);
}
