shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 colour : source_color;
uniform int kind;
varying vec3 pos;
varying vec3 norm;

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
}

void fragment() {
	vec2 p = norm.x>norm.z ? pos.zy : pos.xy;
	if (norm.y > max(norm.x,norm.z)) p = pos.xz;
	vec3 broad = texture(grain,p*0.0121).rgb;
	vec3 chip = texture(grain,p*0.13).rgb;
	vec3 lint = texture(grain,p*0.464).rgb;
	vec3 col = colour;
	float h = lint.r*0.001;
	float rough = 0.734;
	float metal = 0.;
	float dirt = smoothstep(0.49,0.723,0.56*broad.r+0.32*chip.r+0.12*lint.r);
	if (kind<=2) {
		// Wheel marks and broken sealant. Green enamel survives in the machine hall.
		vec2 q = p*(kind==0 ? 0.375 : (kind==1 ? 0.5 : 2.));
		q += (chip.rg-0.5)*(kind==2 ? 0.002 : 0.011);
		vec2 ab = abs(fract(q)-0.5);
		float edge = max(ab.x,ab.y);
		float seam = smoothstep(0.489,0.499,edge);
		float wear = smoothstep(0.446,0.5,edge);
		float scar = (1.-smoothstep(0.,0.048,broad.b+chip.r*0.086-0.039))*smoothstep(0.419,0.621,chip.r);
		float mark = smoothstep(0.76,0.89,cos((pos.x+0.67*sin(pos.z*0.158))*3.09));
		float value = texture(grain,floor(q)*0.133).r;
		col = mix(col,vec3(0.214,0.183,0.147),dirt*(kind==1 ? 0.84 : 0.48));
		col *= (0.58+0.48*value+0.41*chip.r)*(1.-seam*0.591-wear*0.12);
		col *= 1.-mark*0.152*chip.r-scar*0.6;
		h += chip.r*0.004-0.009*seam-0.006*scar;
		rough = mix(0.651,0.344,dirt);
	} else if (kind==3) {
		vec2 q = p*vec2(1.91,3.74);
		q.x += 0.5*mod(floor(q.y),2.);
		vec2 d = abs(fract(q+(chip.rg-0.5)*0.034)-0.5);
		float mortar = smoothstep(0.442,0.492,max(d.x*0.965,d.y));
		float course = texture(grain,floor(q)*0.147).r;
		col *= (0.536+0.49*chip.r+course*0.44)*(1.-dirt*0.51);
		col *= 1.-mortar*0.43;
		h += 0.005*chip.r-0.009*mortar;
	} else if (kind==4 || kind==5) {
		float joint = abs(fract((p.x+0.079)*0.773)-0.5);
		float raised = smoothstep(0.293,0.414,abs(fract((p.x+0.079)*3.865)-0.5));
		float seam = smoothstep(0.477,0.5,joint);
		float drip = texture(grain,p*vec2(0.21,0.011)).r;
		float rust = smoothstep(0.51,0.726,drip*0.53+chip.r*0.28+broad.r*0.19+0.043*seam);
		vec2 d = abs(fract(p*vec2(1.546,0.642))-0.5);
		float bolt = 1.-smoothstep(0.011,0.042,length(d*vec2(0.71,1.5)));
		col = mix(col,vec3(0.149,0.066,0.038),rust*0.88);
		col *= (0.716+0.49*drip)*(1.-0.379*seam-0.226*raised-0.24*bolt);
		h += raised*0.014-seam*0.008+bolt*0.009;
		metal = 0.37;
		rough = (kind==5 ? 0.295 : 0.566)+rust*0.26;
	} else if (kind==6 || kind==7) {
		float scale = smoothstep(0.56,0.691,0.56*chip.r+0.32*broad.r+0.12*lint.r);
		col = mix(col,vec3(0.189,0.069,0.023),scale*0.69);
		col *= (0.71+0.58*chip.r)*(1.-dirt*0.31);
		h += scale*0.0013+chip.r*0.0021;
		metal = kind==6 ? 0.376 : 0.64;
		rough = 0.354+dirt*0.228;
	} else if (kind==8 || kind==9) {
		// Quilted ticking and striped wool catch the light between the folds.
		vec2 q = (p+chip.r*0.008)*vec2(5.,6.);
		float seam = smoothstep(0.901,0.988,abs(cos((q.x+q.y)*3.14159)));
		seam = max(seam,smoothstep(0.901,0.988,abs(cos((q.x-q.y)*3.14159))));
		float thread = texture(grain,p*1.67).g;
		if (kind==8) {
			col *= 1.-seam*0.23;
			h -= 0.004*seam;
		} else {
			vec2 plaid = smoothstep(vec2(0.293),vec2(0.325),abs(fract(q*0.57)-0.5));
			col = mix(col,vec3(0.571,0.457,0.27),0.117*(plaid.x+plaid.y));
			h += chip.r*0.013;
		}
		col *= (0.47+0.59*thread+0.35*chip.r)*(1.-dirt*0.47);
		rough = 0.99;
	} else {
		float pleat = texture(grain,p*vec2(0.042,0.58)).r;
		col *= 0.41+0.54*pleat+0.48*chip.r;
		h += 0.005*pleat;
		rough = 0.245+pleat*0.31;
	}
	ALBEDO = col*(0.85+lint.g*0.296);
	METALLIC = metal;
	ROUGHNESS = rough;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(0.0000001,abs(det)));
}
