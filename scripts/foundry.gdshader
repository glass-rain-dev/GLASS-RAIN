shader_type spatial;
// Cast concrete, wet hardstand, chequer plate, steel and split basalt.
// All detail is in metres so adjoining pieces of a pour share their seams.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind = 0;
uniform float rain = 0.;
uniform vec3 paint : source_color = vec3(0.16,0.34,0.36);
varying vec3 pos;
varying vec3 axis;

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
}

void fragment() {
	bool top = axis.y>max(axis.x,axis.z);
	vec2 p = top ? pos.xz : (axis.x>axis.z ? pos.zy : pos.xy);
	vec3 sheet = texture(grain,p*0.012).rgb;
	vec3 grit = texture(grain,p*0.115).rgb;
	vec3 flecks = texture(grain,p*0.52).rgb;
	float film = smoothstep(0.39,0.73,sheet.r*0.73+grit.r*0.27);
	float grime = texture(grain,p*vec2(0.11,0.008)+sheet.r*0.012).r;
	float pool = clamp(film+rain*0.36,0.,1.);
	float h = flecks.g*0.0006;
	vec3 col;
	float rough = 0.78;
	float metal = 0.;
	if (kind==0 || kind==1) {
		vec2 q = (p+vec2(0.31,0.15))*vec2(0.472,0.775);
		if (kind==1) q = p*0.55+0.5;
		vec2 cell = fract(q);
		float batch = texture(grain,floor(q)*0.205).r;
		vec2 l = min(cell,1.-cell)+0.009*(grit.r-0.5);
		float edge = min(l.x,l.y);
		float joint = 1.-smoothstep(0.002,0.012,edge);
		float lip = 1.-smoothstep(0.008,0.029,edge);
		float crack = (1.-smoothstep(0.0,0.042,sheet.b+grit.r*0.102-0.043))*smoothstep(0.46,0.59,grime);
		vec2 d = (l-vec2(0.074,0.118))*vec2(2.1,1.3);
		float hole = (1.-smoothstep(0.016,0.034,length(d)))*(kind==0 ? 1.:0.);
		col = mix(vec3(0.066,0.072,0.08),vec3(0.268,0.256,0.237),0.44*batch+sheet.r*0.56);
		float runoff = smoothstep(0.46,0.76,grime+0.093*grit.r) * (1.-cell.y*0.55);
		if (!top) {
			float line = mod(pos.y+0.17,6.)+0.036*(grit.r-0.5);
			float stripe = (1.-smoothstep(1.54,1.58,line))+step(1.68,line)*(1.-step(1.76,line));
			float peel = smoothstep(0.282,0.474,0.53*sheet.r+0.38*grit.r+0.09*flecks.r);
			col = mix(col,paint,peel*stripe*0.95);
			col *= (1.-0.51*runoff)*(1.-0.47*(1.-smoothstep(0.,1.63,pos.y)));
			h += peel*0.0016-grime*0.0013;
		}
		col *= (1.-0.64*joint-0.17*lip)*(1.-0.72*hole)*(1.-0.68*crack)*(0.68+0.65*grit.r);
		h += 0.004*grit.r-0.009*joint-0.004*lip-0.014*hole-0.008*crack;
		if (kind==1) col *= 0.48;
		rough = mix(0.812,0.194,pool*(kind==1 ? 1.:0.28+0.54*rain));
	} else if (kind==2 || kind==3 || kind==6) {
		float oxide = smoothstep(0.52,0.715,0.54*sheet.r+0.33*grit.r+0.13*flecks.r);
		col = vec3(0.106,0.124,0.141)*(0.52+0.83*sheet.r);
		if (kind==2) {
			vec2 q = mat2(vec2(5.4,5.4),vec2(-5.4,5.4))*p;
			vec2 st = abs(fract(q)-0.5);
			if (mod(floor(q.x)+floor(q.y),2.)>0.5) st = st.yx;
			float fade = 1.-smoothstep(0.17,0.55,length(fwidth(q)));
			float tread = (1.-smoothstep(0.073,0.154,st.x+st.y*st.y*0.88))*fade;
			col *= 0.73+tread*0.79;
			h += 0.0027*tread;
		}
		if (kind==6) {
			col = vec3(0.31,0.083,0.028);
			oxide = max(oxide,1.-smoothstep(0.3,0.58,grit.r));
		}
		col = mix(col,vec3(0.256,0.085,0.033)*(0.4+grit.r),oxide);
		h += 0.003*grit.r+oxide*0.003;
		metal = mix(0.67,0.12,oxide);
		rough = mix(0.48,0.23,pool)+oxide*0.28;
	} else {
		float seam = 1.-smoothstep(0.01,0.073,sheet.b+0.085*grit.r-0.039);
		float bed = smoothstep(0.357,0.618,texture(grain,vec2(p.x*0.017,p.y*0.069+0.069*sheet.r)).r);
		col = mix(vec3(0.018,0.023,0.03),vec3(0.146,0.134,0.126),0.48*bed+0.4*sheet.r);
		col *= (0.51+grit.r)*(1.-seam*0.62);
		h += bed*0.022+grit.r*0.025-seam*0.043;
		if (kind==5) {
			// Tarmac, crushed aggregate, expansion cuts and tyre grooves.
			vec2 edge = abs(fract(p*vec2(0.222,0.29)+0.5+grit.r*0.002)-0.5);
			float cut = 1.-smoothstep(0.001,0.006,min(edge.x,edge.y));
			float track = 1.-smoothstep(0.122,0.24,abs(abs(p.x+sin(p.y*0.34)*0.095)-1.14));
			track *= step(17.,p.y)*(0.6+0.4*sin(p.y*32.+abs(p.x)*12.));
			float flood = smoothstep(0.569,0.614,sheet.r*0.67+grit.r*0.22+flecks.r*0.11+rain*0.074);
			float swell = texture(grain,p*0.34+TIME*vec2(0.017,0.09)).r;
			col = vec3(0.063,0.067,0.075)*(0.43+grit.r*0.66+flecks.r*0.61);
			col *= (1.-track*0.46)*(1.-seam*0.53)*(1.-cut*0.73)*(1.-flood*0.66);
			rough = mix(0.89-0.25*rain,0.112,flood);
			h = mix(0.004*flecks.r+grit.r*0.006-cut*0.012-0.008*seam,0.00085*swell,flood);
		}
	}
	ALBEDO = col*(0.78+flecks.g*0.45)*(1.-rain*0.16);
	ROUGHNESS = rough;
	METALLIC = metal;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(0.0000001,abs(det)));
}
