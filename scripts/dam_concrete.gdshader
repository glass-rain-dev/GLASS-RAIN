shader_type spatial;
// World-space formwork, aggregate and drainage. The road is unwrapped in
// metres along the centreline so every stripe follows the same bend.
uniform vec4 radii; // centreline, lip, break line, lake edge
uniform int kind; // 0 cast concrete, 1 road, 2 valley walls
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = MODEL_NORMAL_MATRIX * NORMAL;
}
float seam(float x, float w) {
	float aa = max(0.001, fwidth(x) * 0.6);
	return 1.0 - smoothstep(w-aa, w+aa, abs(x));
}
float grime(vec2 pos) {
	return clamp((1.0 - texture(stain, pos).r) * 4.54, 0.0, 1.0);
}
void fragment() {
	vec2 uv = abs(n.y) > 0.7 ? p.xz : vec2(abs(n.z) > abs(n.x) ? p.x : p.z, p.y);
	vec2 arc = vec2(atan(p.x, radii.x-p.z)*radii.x, length(p.xz-vec2(0.,radii.x)));
	vec3 g = texture(grain, uv * 0.23).rgb;
	float sand = texture(grain, uv * 0.53).g;
	float weather = grime(uv * 0.104);
	float damp = grime(uv*0.22 + g.r * 0.023);
	float pores = smoothstep(0.61,0.8,sand);
	float value = (g.r - 0.5) * 0.35 + (sand - 0.5) * 0.7 + (g.g - 0.5) * 0.55;
	float bump = value * 0.006;
	vec3 col;
	float rough;
	if (kind == 0) {
		vec2 form = vec2(2.45, 1.18);
		vec2 cell = mod(uv + vec2(0.3,0.015),form);
		vec2 joint = min(cell, form-cell) - (g.g-0.5)*0.016;
		float gap = min(joint.x, joint.y);
		float line = seam(gap,0.009);
		float bevel = seam(gap-0.016,0.006);
		float tie = length(joint-vec2(0.24,0.22));
		float hole = seam(tie,0.025);
		float board = texture(grain, uv*vec2(0.06,0.9)).r;
		float run = grime(uv * vec2(0.72,0.046) + 0.015 * g.r);
		float streak = texture(grain,uv * vec2(0.68,0.026)).r;
		float dirty = smoothstep(0.53,0.97,run*0.44+streak*0.44+weather*0.38);
		float foot = 1.0-smoothstep(0.0,0.58+0.45*run, p.y);
		float cast = 0.88 + value + (board-0.5)*0.21 + bevel*0.27 - pores*0.42;
		cast *= 1.0 - line*0.48 - hole*0.78;
		cast *= 1.0 - dirty*0.51 - foot*0.19 - damp*0.13;
		col = mix(vec3(0.139,0.143,0.145),vec3(0.084,0.097,0.104),weather) * cast;
		col = mix(col,vec3(0.085,0.051,0.029),smoothstep(0.69,1.0,dirty) * 0.58);
		col *= mix(1.0,0.37,smoothstep(1.0,9.0,-p.y));
		rough = 0.87 - damp*0.16 - dirty*0.26;
		bump -= line*0.009 + hole*0.014 + pores*0.002;
	} else if (kind == 1) {
		// Two lanes each way, broad shoulders and tyre paths spaced for trucks.
		float kerb = min(arc.y - radii.y, radii.w - arc.y);
		float across = abs(arc.y - radii.x);
		float lane = abs(across - 4.6);
		float track = abs(abs(lane - 2.3) - 1.02);
		float tar = smoothstep(0.015,0.04,g.b) * 0.26;
		float joint = seam(mod(arc.x+3.56,7.121)-3.56,0.026);
		float wet = smoothstep(0.54,0.67,weather*0.43+damp*0.4+g.r*0.35);
		float verge = smoothstep(10.9,11.0,across);
		float edge = max(seam(across-9.35,0.095), seam(across-0.19,0.075));
		float dash = seam(across-4.6,0.095) * (1.0-smoothstep(1.6,1.68,abs(mod(arc.x,9.0)-4.5)));
		float wear = smoothstep(0.34,0.67,g.r*0.52+g.g*0.36+weather*0.3);
		float paint = max(edge,dash) * wear;
		float shade = 0.68 + value*1.8 + tar - joint*0.42;
		shade *= smoothstep(0.0,1.65,kerb)*0.44+0.56;
		shade *= 1.0-0.22*seam(track,0.26) - wet*0.25;
		col = mix(vec3(0.054,0.059,0.064),vec3(0.098,0.106,0.107),verge);
		col = mix(col, mix(vec3(0.33,0.252,0.125),vec3(0.38),dash), paint) * shade;
		rough = mix(0.8-sand*0.14,0.22,wet);
		bump = (bump + tar*0.014 - joint*0.013) * (1.0-0.92*wet);
	} else {
		vec3 crag = texture(grain,uv*vec2(0.014,0.021)).rgb;
		float strata = texture(grain,uv*vec2(0.048,0.19)).r;
		float bed = texture(grain, vec2(uv.x*0.005,uv.y*0.036+uv.x*0.008)).r;
		col = mix(vec3(0.012,0.017,0.02),vec3(0.074,0.08,0.082),crag.r*bed+0.27*n.y);
		col *= 0.03+smoothstep(0.0,0.09,crag.b)*0.19+value*0.4+1.29*strata;
		bump = crag.r*1.25 + bed*0.9 + strata*0.38;
		rough = 0.94;
	}
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy,NORMAL), r2 = cross(NORMAL,dx);
	float det = dot(dx,r1);
	vec3 grad = (r1*dFdx(bump)+r2*dFdy(bump))*sign(det)/max(abs(det),0.000001);
	NORMAL = normalize(NORMAL - grad / max(1.0, length(grad)*1.6));
	ALBEDO = max(col,vec3(0.004));
	ROUGHNESS = rough;
}
