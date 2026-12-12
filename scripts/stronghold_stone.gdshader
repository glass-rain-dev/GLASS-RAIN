shader_type spatial;
// The battlements, dressings, field and cobbles share a damp line and
// one set of mineral, grit and fissure textures. All distances in metres.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind : hint_enum("Curtain", "Keep", "Limestone", "Setts", "Turf", "Fieldstone") = 0;
uniform bool gale = false;
varying vec3 pos;
varying vec3 side;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = MODEL_NORMAL_MATRIX * NORMAL;
}
vec3 quarry(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.1173,0.0973));
	q += dot(q, q.yzx + 31.32);
	return fract((q.xxy + q.yxx) * q.zyx);
}
void fragment() {
	vec3 n = normalize(side);
	// Project onto the nearest of eight planes. A continuously varying
	// tangent would stretch the blocks around a cylinder far from origin.
	float axis = floor(atan(n.x + 0.00001,n.z + 0.00001) / (PI * 0.25) + 0.5) * (PI * 0.25);
	vec2 uv = abs(n.y) > 0.70 ? pos.xz : vec2(dot(pos.xz, vec2(cos(axis),-sin(axis))), pos.y);
	if (abs(n.y) < 0.45 && kind == 0) {
		bool gate = pos.z > 70.0;
		vec2 centre = gate ? vec2(10.0,93.0) : vec2(abs(pos.x)<50.0 ? 24.0 : 76.0,35.5);
		vec2 offset = vec2(abs(pos.x),pos.z) - centre;
		float r = gate ? 5.2 : 4.6;
		if (abs(length(offset) - r) < 0.74) uv.x = atan(offset.x,offset.y) * r;
	}
	vec3 mass = texture(grain, uv * 0.028).rgb;
	vec3 bedrock = texture(grain, uv * 0.186).rgb;
	vec3 grit = texture(grain, uv * 1.26).rgb;
	vec2 warp = (grit.rg - 0.5) * 0.012 + (bedrock.rg - 0.5) * 0.032;
	vec3 scour = texture(grain, (uv + warp) * vec2(0.105,0.018)).rgb;
	vec3 flake = texture(grain, (uv + warp) * 0.45).rgb;
	float pixel = max(length(dFdx(uv)), length(dFdy(uv)));
	float detail = 1.0 - smoothstep(0.009,0.065,pixel);
	float pits = smoothstep(0.65,0.93,grit.g + 0.32 * (flake.r - 0.5));
	float wet = smoothstep(0.46,0.72, mass.r * 0.46 + scour.r * 0.38 + bedrock.g * 0.16);
	float verdure = 0.0;
	float pool = 0.0;
	float h = 0.0;
	vec3 col;
	if (kind == 4) {
		// Flattened lanes in the grass between the bailey openings.
		float track = mix(28.0,32.0,smoothstep(68.0,92.0,pos.z));
		track *= 1.0 - smoothstep(103.0,146.0,pos.z);
		float path = abs(abs(pos.x) - track);
		float trampled = 1.0 - smoothstep(0.8,4.0,path + (bedrock.r - 0.5) * 2.0);
		trampled *= smoothstep(45.0,63.0,pos.z) * (1.0 - smoothstep(141.0,148.0,pos.z));
		float turf = mass.g * 0.28 + bedrock.r * 0.36 + flake.r * 0.18 + grit.r * 0.18;
		verdure = smoothstep(0.37,0.6, turf - 0.22 * trampled);
		vec3 peat = mix(vec3(0.035,0.026,0.018),vec3(0.121,0.081,0.043),flake.r);
		col = mix(peat, mix(vec3(0.025,0.044,0.017),vec3(0.122,0.148,0.049),grit.g),verdure);
		float gravel = smoothstep(0.52,0.69,flake.g + grit.r * 0.25) * smoothstep(0.04,0.16,grit.b);
		col = mix(col,vec3(0.16,0.145,0.116) * (0.48 + grit.g),gravel * (1.0 - verdure));
		h = bedrock.r * 0.064 + flake.g * 0.014 + grit.r * 0.01 + gravel * 0.007;
		pool = (1.0 - smoothstep(0.30,0.36, bedrock.r * 0.52 + mass.r * 0.4 + grit.r * 0.08 - (gale ? 0.112 : 0.0))) * (1.0 - verdure);
	} else {
		bool pave = kind == 3;
		bool trim = kind == 2;
		vec2 dims = pave ? vec2(0.33,0.24) : vec2(1.06,0.515);
		vec2 p = (uv + warp * (pave ? 0.52 : 1.0)) / dims;
		p.y += sin(p.y * 1.31) * 0.085;
		float row = floor(p.y);
		vec3 run = quarry(vec2(row,5.0));
		p.x = p.x * (0.88 + run.r * 0.25) + 0.5 * mod(row,2.0) + run.g * 0.6;
		p.x += 0.089 * cos(p.x * 2.2 + run.b * 4.0);
		vec3 stone = quarry(floor(p));
		vec2 inset = (0.5 - abs(fract(p) - 0.5)) * dims;
		float rad = (pave ? 0.039 : 0.054) * (0.67 + stone.r);
		float edge = max(min(inset.x,inset.y) - rad,0.0) + rad - length(max(vec2(rad) - inset,vec2(0)));
		float fissure = 1.0 - smoothstep(0.005,0.041,flake.b);
		edge -= (fissure * 0.023 + pits * 0.008) * detail;
		float joint = pave ? 0.007 : 0.014;
		float face = smoothstep(joint * 0.42, joint * 1.28 + min(pixel,0.013),edge);
		float roundness = smoothstep(joint, joint + (pave ? 0.028 : 0.038),edge);
		if (trim || kind == 5) {
			face = 1.0;
			roundness = 1.0;
			stone = mass;
		}
		vec3 ash = mix(vec3(0.085,0.105,0.112),vec3(0.215,0.19,0.144),stone.b);
		if (trim) ash = vec3(0.32,0.286,0.22);
		if (kind == 1) ash *= vec3(0.68,0.73,0.76);
		float open = fissure * smoothstep(0.49,0.76,bedrock.g + 0.13 * grit.g);
		ash *= (0.7 + 0.56 * stone.g) * (0.7 + 0.54 * flake.r) * (1.0 - open * 0.48);
		ash += (1.0 - roundness) * 0.033;
		col = mix(vec3(0.039,0.035,0.026) * (0.62 + grit.r),ash,face);
		h = (0.009 * face + roundness * (pave ? 0.017 : 0.024) + stone.g * face * 0.007) * detail;
		h += bedrock.r * 0.027 + flake.r * 0.012 + grit.r * 0.006 - open * 0.006;
		float foot = 1.0 - smoothstep(0.15,2.5,pos.y);
		float streak = smoothstep(0.43,0.78,scour.r + 0.17 * (flake.r - 0.5));
		if (!pave) {
			col *= 1.0 - 0.32 * streak - 0.17 * foot;
			wet = max(wet,streak);
		}
		float growth = 0.43 * mass.r + 0.24 * bedrock.r + 0.18 * flake.g + 0.15 * grit.r;
		growth += n.y * 0.063 + foot * 0.074 + 0.054 * (1.0 - face) + 0.09 * streak;
		verdure = smoothstep(0.66,0.789,growth - (pave ? 0.12 : 0.0));
		vec3 moss = mix(vec3(0.022,0.046,0.012),vec3(0.132,0.155,0.04),grit.g);
		col = mix(col,moss,verdure * 0.91);
		float lichen = smoothstep(0.71,0.79,0.6 * bedrock.g + 0.4 * grit.r + 0.12 * flake.g);
		col = mix(col,vec3(0.296,0.315,0.197),lichen * 0.42);
		if (pave) pool = 1.0 - smoothstep(0.32,0.374,bedrock.r * 0.56 + mass.r * 0.39 + grit.r * 0.05);
	}
	wet = clamp(wet + (gale ? 0.24 : 0.0),0.0,1.0);
	col *= (0.72 + 0.52 * mass.g) * (0.72 + grit.g * 0.42 + 0.14 * grit.r - pits * 0.28);
	ALBEDO = col * (1.0 - wet * 0.22 - pool * 0.29);
	ROUGHNESS = mix(mix(0.92,0.46,wet) + 0.06 * verdure,0.145,pool);
	SPECULAR = 0.29 + 0.16 * wet;
	if (gale && (kind == 4 || kind == 3)) {
		float ripple = texture(grain, uv*vec2(0.32,0.76) - TIME * vec2(0.075,0.36)).r;
		EMISSION = vec3(0.042,0.06,0.089) * pool * (0.35 + ripple) * (1.0 - abs(dot(VIEW,NORMAL)));
		h = mix(h,0.025 + ripple * 0.003,pool);
	} else { h = mix(h,0.025,pool); }
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 a = cross(dy,NORMAL), b = cross(NORMAL,dx);
	float det = dot(dx,a);
	vec3 g = (dFdx(h) * a + dFdy(h) * b) * sign(det) / max(0.0000001,abs(det));
	NORMAL = normalize(NORMAL - g / max(1.0,length(g)));
}
