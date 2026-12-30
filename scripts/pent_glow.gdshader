shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// What gives light in the Penthouse, and what is lit from close by where no lamp
// is seen. UV2.x which: 0 a bare bulb or a tube; 1 a shade (glass, silk,
// alabaster) with the light inside it; 2 plaster beside a hidden line of light,
// UV.y metres from it; 3 a pane of opal glass with lamps over it; 4 wax; 5 the
// club's screen; 6 a fire's bed; 7 as 2, but UV.y down from its top and COLOR.a
// how tall it is, in tens of metres. UV2.y how bright, 0 out.
#include "pent.gdshaderinc"
varying flat vec2 own;
varying vec3 paint;
varying float tall;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	tall = COLOR.a * 10.0;
}

const vec3 LAMP = vec3(1.0, 0.70, 0.42);

void fragment() {
	int k = int(own.x + 0.5);
	float on = own.y * power;
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 col = paint;
	vec3 glow = vec3(0.0);
	float rough = 0.6;
	if (k == 0) {
		glow = paint * on * (0.55 + 0.45 * nv);
		col = vec3(0.04);
		rough = 0.2;
	} else if (k == 1 && own.y < 0.02) {
		// out: only glass. Dark, what is behind it coming through a little, its edges catching what there is
		vec3 w = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		float cloud = texture(relief, UV * 1.3 + fract(v_world.x * 0.37 + v_world.z * 0.71)).a;
		glow = round_about(v_world, -w).rgb * paint * (0.05 + 0.16 * nv) * (0.6 + 0.8 * cloud)
			+ round_about(v_world, w).rgb * 0.30 * pow(1.0 - nv, 3.0);
		col = paint * 0.055;
		rough = 0.08;
	} else if (k == 1) {
		// brighter where you look straight through to the bulb, darker at its edge
		float cloud = texture(relief, UV * 1.3 + own.y).a;
		float g = texture(grain, UV * 2.7).r;
		vec3 through_ = mix(paint * vec3(1.0, 0.62, 0.34), paint, nv);
		glow = through_ * on * mix(0.26, 1.0, nv * nv) * (0.72 + 0.42 * cloud) * (0.94 + 0.12 * g);
		col = paint * 0.55;
		rough = 0.35;
	} else if (k == 2 || k == 7) {
		float d = k == 2 ? UV.y : max(tall - UV.y, 0.0);
		float reach = k == 2 ? 0.42 : 0.95;
		float x = (d + 0.03) / reach;
		float e = 1.0 / (1.0 + x * x * 0.8 + x * 0.5);
		vec4 b = texture(relief, vec2(v_world.x + v_world.z, v_world.y) * 0.11);
		// (its lamps stand in a row: the light swells a little at each)
		float along = k == 2 ? UV.x : v_world.x * 0.7 + v_world.z * 0.7;
		e *= 0.90 + 0.10 * cos(along * 6.2832 / 0.52) * exp(-d * 3.0);
		vec3 lean = normalize((VIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
		float graze = k == 7 ? 0.55 + 0.45 * clamp(1.0 - 0.6 * abs(dot(n, normalize((VIEW_MATRIX * vec4(-v_world.x, 0.0, -v_world.z, 0.0)).xyz)) - 1.0) * 3.0, 0.0, 1.0) : 1.0;
		glow = paint * LAMP * on * e * graze * (0.94 + 0.12 * b.a);
		col = paint * (0.93 + 0.10 * b.a);
		rough = 0.75;
	} else if (k == 3) {
		vec2 q = UV * vec2(1.0, 1.0);
		float cloud = texture(relief, q * 0.23).a;
		vec2 l = abs(fract(q / 1.5) - 0.5);
		float bulb = exp(-dot(l, l) * 7.0);
		glow = paint * on * (0.42 + 0.75 * bulb) * (0.75 + 0.5 * cloud);
		col = paint * 0.4;
		rough = 0.25;
	} else if (k == 4) {
		glow = vec3(1.0, 0.46, 0.14) * on * exp(-UV.y * 22.0) * (0.5 + 0.5 * nv);
		col = paint;
		rough = 0.45;
	} else if (k == 5) {
		// a film with nobody watching it: what is on it is only light and dark, and scratches
		float t = floor(TIME * 18.0);
		float cut = floor(TIME * 0.23);
		vec2 q = UV * 0.35 + vec2(h11(cut) * 7.0, h11(cut + 3.0) * 9.0) + vec2(TIME * 0.02 * (h11(cut + 5.0) - 0.5), 0.0);
		float pic = smoothstep(0.30, 0.72, texture(relief, q).a * 0.8 + texture(grain, q * 0.7).r * 0.3);
		float gr = texture(grain, UV * 3.0 + vec2(h11(t), h11(t + 1.0)) * 5.0).g;
		float scratch = 1.0 - smoothstep(0.0, 0.006, abs(fract(UV.x * 0.37 + h11(t * 0.31)) - 0.5));
		float flick = 0.82 + 0.18 * h11(t);
		glow = paint * on * (0.06 + pic * 0.9 + scratch * 0.25) * flick * (0.75 + 0.5 * gr);
		col = vec3(0.4);
		rough = 0.9;
	} else {
		float g = texture(grain, UV * 1.7 + vec2(0.0, TIME * 0.01)).r;
		float c = texture(relief, UV * 1.1).b;
		float beat = 0.75 + 0.25 * sin(TIME * 1.7 + g * 9.0) * sin(TIME * 0.6 + c * 7.0);
		glow = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.45, 0.10), g) * on * smoothstep(0.30, 0.62, g + (0.2 - c) * 0.6) * beat;
		col = vec3(0.012);
		rough = 0.9;
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 amb = round_about(v_world, wn);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = rough < 0.1 ? 0.95 : 0.4;
	METALLIC = 0.0;
	EMISSION = glow;
	NORMAL = n;
	AO = mix(0.6, 1.0, amb.a);
	IRRADIANCE = vec4(amb.rgb, 1.0);
	v_soft = vec3(0.2, 0.0, 1.0);
}
