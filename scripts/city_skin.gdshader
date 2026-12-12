shader_type spatial;
// The cold light on the boulevard. Surfaces use metres and a common noise tile.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int mode;
uniform float storm;
uniform vec3 tint : source_color = vec3(1.);
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float line(float v, float r) {
	float w = max(0.006,fwidth(v)*0.53);
	return 1.-smoothstep(r-w,r+w,abs(v));
}

void fragment() {
	vec3 axis = abs(wn);
	vec2 p = axis.x>axis.z ? wp.zy : wp.xy;
	if (axis.y>max(axis.x,axis.z)) p = wp.xz;
	vec3 patchy = texture(grain,p*0.0123).rgb;
	vec3 grit = texture(grain,p*0.121).rgb;
	vec3 sand = texture(grain,p*0.553).rgb;
	float wet = smoothstep(0.43,0.7,patchy.r*0.78+grit.r*0.22+storm*0.21);
	vec3 col;
	float rough = 0.81;
	float h = 0.00095*sand.g;
	if (mode==0) {
		// Tar, aggregate, ruts and patches cut back round the tram tracks.
		float x = abs(wp.x);
		float z = abs(wp.z);
		float open = smoothstep(4.73,5.4,min(z,abs(z-38.)));
		float stripe = line(x-2.04,0.058)*open;
		float lane = line(x-4.7,0.06)*step(1.02,mod(wp.z,3.42))*open;
		float gutter = line(x-7.2,0.05)*open;
		float rail = line(x-0.72,0.182);
		float side = abs(x-56.);
		float cross_z = min(z,abs(z-38.));
		lane += line(side,0.061)*open*step(1.8,mod(wp.z,3.9));
		lane += line(cross_z,0.061)*step(12.,x)*step(6.,side)*step(1.5,mod(x,3.8));
		float wear = smoothstep(0.27,0.47,grit.r*0.4+patchy.r*0.32+sand.r*0.28);
		float scab = (1.-smoothstep(0.011,0.053,patchy.b+grit.r*0.097-0.053))*smoothstep(0.36,0.58,grit.r);
		float wheels = line(abs(x-4.)-0.86,0.24)*open;
		col = vec3(0.113,0.133,0.158)*(0.29+0.59*sand.r+0.52*grit.r+0.38*patchy.r);
		col *= (1.-0.24*wheels-0.49*rail)*(1.-scab*0.61);
		col = mix(col,vec3(0.76,0.49,0.13),clamp(stripe+gutter,0.,1.)*wear);
		col = mix(col,vec3(0.712,0.75,0.765),min(lane,1.)*wear);
		col *= 1.-0.41*wet;
		h += (0.005*sand.r+0.005*grit.r-0.009*scab)*(1.-0.82*wet);
		rough = mix(0.91,0.254,wet);
	} else if (mode<3) {
		vec2 q = p*vec2(2.86,6.73);
		float course = floor(q.y);
		q.x += 0.5*mod(course,2.);
		float id = texture(grain,floor(q)*0.077).r;
		vec2 uv = abs(fract(q+(grit.rg-0.5)*0.039)-0.5);
		float fade = 1.-smoothstep(0.28,1.1,length(fwidth(q)));
		float mortar = mix(0.134,smoothstep(0.441,0.49,max(uv.x*0.967,uv.y)),fade);
		vec3 brick = (mode==1 ? vec3(0.286,0.106,0.071) : vec3(0.072,0.107,0.161));
		float scuff = 0.51*patchy.r+grit.r*0.36+sand.r*0.13;
		col = brick*(0.42+id*0.95)*(0.51+scuff);
		col = mix(col,vec3(0.283,0.301,0.31)*(0.52+grit.r),mortar*0.85);
		col *= 1.-0.3*(1.-smoothstep(0.,1.75,wp.y))-storm*0.19;
		rough = 0.82-wet*0.38;
		h += (grit.r*0.002+sand.r*0.0015-0.005*mortar)*fade;
	} else {
		// Stray window light, slatted blinds and the opposite roof line.
		vec3 eye = normalize(CAMERA_POSITION_WORLD-wp);
		vec3 ray = reflect(-eye,normalize(wn));
		float along = axis.x>axis.z ? ray.z : ray.x;
		float a = along*5.+(grit.r-0.5)*0.042;
		float roof = texture(grain,vec2(floor(a)*0.1,0.39)).r*0.72-0.14;
		float sky = smoothstep(roof-0.031,roof+0.032,ray.y);
		float edge = pow(1.-abs(dot(eye,normalize(wn))),2.);
		vec2 cell = floor(vec2(p.x/3.4,p.y/3.6));
		float room = texture(grain,cell*0.077+0.762).r;
		float slats = 0.5+0.5*sin(p.y*76.)*(1.-smoothstep(0.017,0.07,fwidth(p.y)));
		col = mix(vec3(0.012,0.026,0.054),vec3(0.184,0.321,0.478),sky*0.55+0.36*edge);
		col += vec3(0.047,0.062,0.076)*smoothstep(0.42,0.649,room)*slats;
		float curtain = smoothstep(0.3,0.52,grit.r*0.31+patchy.r*0.69);
		float light = smoothstep(0.682+0.057*storm,0.747+0.057*storm,room);
		if (mode==3) {
			EMISSION = vec3(0.78,0.435,0.196)*light*curtain*(0.6+0.37*slats);
			col *= tint;
		} else {
			col = mix(vec3(0.016,0.04,0.063),vec3(0.168,0.316,0.45),0.19+sky*0.46+edge*0.33);
		}
		col *= (0.62+0.75*patchy.r);
		rough = 0.198+0.191*grit.r;
		h *= 0.054;
	}
	ALBEDO = col*(0.877+sand.g*0.238);
	ROUGHNESS = rough;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(0.0000001,abs(det)));
}
