shader_type spatial;

// Mineral cap sheet on hot tar. Joint shadows, rivets, patches and water
// live in the same metre grid, including on the small cabin above E.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool rain;
uniform bool stripe;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec3 wash = texture(grain, p * 0.064).rgb;
	vec3 fine = texture(grain, p * 0.58).rgb;
	vec2 q = p + 0.009 * (fine.rg - 0.5);
	float row = floor(q.x / 1.18);
	q.y += 2.8 * fract(row * 0.618);
	vec2 id = floor(q / vec2(1.18, 4.6));
	float roll = fract(dot(id, vec2(0.382,0.147)));
	vec2 local = mod(q, vec2(1.18, 4.6));
	vec2 end = min(local, vec2(1.18, 4.6) - local);
	float dist = min(end.x, end.y);
	float aa = min(0.2, length(fwidth(p)) * 0.45);
	float lap = 1. - smoothstep(0.025-aa,0.048+aa,dist);
	float join = 1. - smoothstep(0.002-aa,0.008+aa,dist);
	float bolt = length(vec2(local.x - 0.035, mod(q.y,0.43) - 0.215));
	float stud = 1. - smoothstep(0.009-aa,0.014+aa,bolt);
	// Rectangles of torch-on repair felt with a black bitumen bleed.
	vec2 patch = abs(local - vec2(0.55,2.1)) - vec2(0.26,0.56);
	float edge = max(patch.x,patch.y) + 0.025 * (fine.r-0.5);
	float mend = step(0.91,roll) * (1.-smoothstep(-aa,0.012+aa,edge));
	float value = 0.053 + 0.045*roll + 0.12*(wash.r-0.5) + 0.034*(fine.g-0.5);
	vec3 felt = vec3(0.88,0.94,1.) * max(0.022,value);
	felt *= 1. - (0.24*lap + 0.56*join + 0.54*mend*smoothstep(-0.05,0.0,edge));
	felt = mix(felt,vec3(0.032,0.039,0.049),0.67*mend);
	felt += 0.19*stud;
	if (stripe) {
		float wear = smoothstep(0.285,0.5,fine.r*0.6+wash.r*0.4+0.20*(fine.g-0.5));
		felt = mix(felt,vec3(0.68,0.41,0.11),wear*0.87);
	}
	float wet = smoothstep(rain ? 0.34 : 0.51, rain ? 0.46 : 0.59, wash.r + fine.r*0.08 - lap*0.055);
	ALBEDO = felt * (1. - 0.39*wet);
	ROUGHNESS = mix(0.86,0.17,wet);
	float h = mix(0.002*fine.g+0.003*fine.r+0.005*(lap-join+mend)+0.002*stud,0.,wet);
	vec3 n = NORMAL;
	vec3 a = cross(dFdy(VERTEX),n);
	vec3 b = cross(n,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(n - sign(det)*(a*dFdx(h) + b*dFdy(h))/max(0.0000001,abs(det)));
}
