shader_type spatial;

// Wet cypress, rough-sawn timber, lichen limestone and painted siding.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind;
uniform float waterline;
uniform float rain;
uniform float value = 1.;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
}

void fragment() {
	vec2 side = axis.x>axis.z ? world.zy : world.xy;
	vec2 p = axis.y>max(axis.x,axis.z) ? world.xz : side;
	if (kind==0) {
		// Direction and offset are constant on each plank, even round bends.
		p = vec2(dot(world.xz,UV),dot(world.xz,vec2(-UV.y,UV.x))+world.y*0.64)+UV2;
	}
	vec3 patch = texture(grain,p*0.0081).rgb;
	vec3 coarse = texture(grain,p*0.083).rgb;
	vec3 dust = texture(grain,p*0.38).rgb;
	float wet = 1.-smoothstep(waterline-0.05,waterline+0.57,world.y+0.35*(patch.r-0.46));
	float pool = smoothstep(0.32,0.74,patch.r*0.53+coarse.r*0.47);
	float damp = max(wet,clamp(0.12+pool*(0.29+rain*0.48)+rain*0.16,0.,1.));
	float lichen = smoothstep(0.48,0.66,0.43*patch.r+0.42*coarse.r+0.15*dust.r+0.088*axis.y);
	vec3 moss = mix(vec3(0.034,0.065,0.021),vec3(0.19,0.232,0.052),dust.r);
	vec3 col;
	float h = dust.r*0.002;
	if (kind==1 || kind==2) {
		vec2 q = p;
		float joint = 0.;
		if (kind==2) {
			q *= vec2(1.1,1.67);
			q.x += 0.5*floor(q.y);
			q += (coarse.rg-0.5)*0.039;
			vec2 edge = abs(fract(q)-0.5);
			joint = smoothstep(0.455,0.496,max(edge.x,edge.y));
		}
		float scar = (1.-smoothstep(0.017,0.071,coarse.b+dust.r*0.082-0.045))*smoothstep(0.28,0.5,patch.r);
		float vein = smoothstep(0.44,0.71,coarse.r+dust.g*0.11);
		col = mix(vec3(0.062,0.083,0.084),vec3(0.355,0.337,0.256),0.24*vein+patch.r*0.69);
		col *= (1.-scar*0.68)*(0.6+coarse.r*0.85);
		col = mix(col,moss,lichen*0.88)*(1.-joint*0.79);
		h += 0.018*coarse.r+0.005*vein-0.012*scar+0.008*lichen-0.018*joint;
	} else {
		if (kind==3 || kind==4) p = side.yx;
		vec2 q = p*vec2(0.042,0.427);
		q.y += (coarse.r-0.5)*0.021+(patch.r-0.5)*0.043;
		vec3 cut = texture(grain,q).rgb;
		float fibre = texture(grain,q*vec2(2.8,4.7)).r;
		float cracks = (1.-smoothstep(0.009,0.076,cut.b))*smoothstep(0.37,0.61,coarse.r);
		float light = clamp(cut.r*0.88+fibre*0.47+coarse.r*0.26-0.28,0.,1.);
		col = mix(vec3(0.052,0.032,0.019),vec3(0.368,0.267,0.158),light);
		if (kind==3) {
			float ridge = smoothstep(0.29,0.58,cut.r*0.81+coarse.r*0.19);
			col = mix(vec3(0.022,0.018,0.016),vec3(0.146,0.108,0.079),ridge*fibre+coarse.r*0.33);
			col = mix(col,moss,lichen*0.84);
			h += ridge*0.019+coarse.r*0.017;
		}
		if (kind==4) {
			float paint = smoothstep(0.38,0.49,0.54*coarse.r+0.27*patch.r+0.19*dust.r);
			col = mix(col,vec3(0.059,0.202,0.197)*(0.46+light),paint);
			h += paint*0.0025;
		}
		col *= (1.-0.73*cracks);
		h += 0.004*fibre+0.005*cut.r-0.005*cracks;
	}
	col = mix(col,vec3(0.033,0.077,0.041)*coarse.r,wet*0.51);
	ALBEDO = col*(1.-0.27*damp)*value*(0.78+0.41*dust.g);
	ROUGHNESS = mix(0.86,0.21,damp);
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(0.0000001,abs(det)));
}
