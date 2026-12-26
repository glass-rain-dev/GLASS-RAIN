// One piece of the slums, drawn: slum_piece.gdshader and slum_sheet.gdshader are
// this, one side or both.
#include "slum.gdshaderinc"

void vertex() {
	v_own = INSTANCE_CUSTOM;
	mat3 m = mat3(MODEL_MATRIX);
	v_size = vec3(length(m[0]), length(m[1]), length(m[2]));
	v_loc = VERTEX * v_size;
	v_nloc = NORMAL;
	// (an instance's own stretch is not taken out of its normals: do it here)
	NORMAL = normalize(NORMAL / (v_size * v_size));
	mat3 r = mat3(m[0] / v_size.x, m[1] / v_size.y, m[2] / v_size.z);
	v_ax = mat3(VIEW_MATRIX) * r[0];
	v_ay = mat3(VIEW_MATRIX) * r[1];
	v_az = mat3(VIEW_MATRIX) * r[2];
	v_lie = step(0.6, abs(r[0].y));
	if (COLOR.a > 1.5) {
		// afloat: every piece of the thing goes the same way at once
		float ph = (COLOR.a - 2.0) * TAU;
		vec3 off = vec3(sin(TIME * 0.37 + ph) * 0.16, sin(TIME * 1.15 + ph * 2.0) * 0.035, cos(TIME * 0.31 + ph * 1.7) * 0.16);
		VERTEX += (off * r) / v_size;
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	int kind = int(v_own.y + 0.5);
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 tx;
	vec3 ty;
	vec2 p;
	vec2 size;
#ifdef SHEET
	p = vec2(v_loc.x + v_size.x * 0.5, v_loc.y);
	size = v_size.xy;
	tx = v_ax;
	ty = v_ay;
#else
	vec3 an = abs(v_nloc);
	if (an.z >= an.x && an.z >= an.y) {
		p = v_loc.xy + v_size.xy * 0.5;
		size = v_size.xy;
		tx = v_ax;
		ty = v_ay;
	} else if (an.x >= an.y) {
		p = v_loc.zy + v_size.zy * 0.5;
		size = v_size.zy;
		tx = v_az;
		ty = v_ay;
	} else {
		p = v_loc.xz + v_size.xz * 0.5;
		size = v_size.xz;
		tx = v_ax;
		ty = v_az;
	}
	if (kind == STUCCO || kind == LINO || kind == CEILING || kind == CONCRETE) {
		vec3 w = v_world;
		vec3 aw = abs((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		p = aw.y > max(aw.x, aw.z) ? w.xz : (aw.z > aw.x ? w.xy : w.zy);
	}
#endif
	Look k = look_of(kind, p, size, v_paint, v_own.x, v_own.z, v_own.w, far);
#ifdef SHEET
	if (kind <= ZINC) {
		// ten waves a sheet: the light runs down each, until they are too fine to see
		float ph = (v_loc.x / v_size.x + 0.5) * 10.0 * TAU;
		float fine = smoothstep(2.6, 0.9, fwidth(ph));
		n = normalize(n - tx * sin(ph) * (FRONT_FACING ? -0.62 : 0.62) * fine);
		k.col *= mix(1.0, 0.86 + 0.14 * cos(ph), fine);
		// its nails, a wave apart in three rows
		if (far < 11.0) {
			float row = min(min(abs(p.y - 0.07), abs(p.y - size.y + 0.07)), abs(p.y - size.y * 0.5));
			float at = (fract(v_loc.x / v_size.x * 5.0 + 0.25) - 0.5) * v_size.x * 0.2;
			float d = length(vec2(at, row));
			k.col = mix(k.col, vec3(0.03, 0.018, 0.012), smoothstep(0.014, 0.009, d) * 0.9);
		}
	}
	if (!FRONT_FACING) {
		k.col *= 0.82;      // (its normal has been turned to face us already)
	}
#endif
	n = normalize(n - (tx * k.bump.x + ty * k.bump.y));
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 lit = lit_by(v_world, wn);
	float drip = wet * smoothstep(0.4, 0.85, lit.r) * (0.45 + 0.55 * clamp(wn.y, 0.0, 1.0));
	ALBEDO = k.col * (1.0 - k.soak * drip);
	ROUGHNESS = mix(k.rough, 0.16, drip * 0.75);
	METALLIC = k.metal;
	NORMAL = n;
	AO = lit.r;
	EMISSION = k.glow + k.col * (bulb_col * lit.g * bulbs + tube_col * lit.b);
}
