shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;

// All coordinates stay with the glove when its owner or a joint moves.
// 0 cloth, 1 leather, 2 hard shell, 3 sleeve, 4 finger.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stencil : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 dye : source_color;
uniform float scale;
uniform float rough;
uniform float depth;
uniform int surface;
varying vec3 pos;
varying vec3 axis;

void vertex() {
	pos = VERTEX;
	axis = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(axis), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	vec3 p = pos * scale;
	vec3 tex = texture(grain, p.zy).rgb * w.x + texture(grain, p.zx).rgb * w.y + texture(grain, p.xy).rgb * w.z;
	vec2 nx = texture(relief,p.zy).rg * 2.0 - 1.0;
	vec2 ny = texture(relief,p.zx).rg * 2.0 - 1.0;
	vec2 nz = texture(relief,p.xy).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.,nx.y,nx.x)*w.x + vec3(ny.y,0.,ny.x)*w.y + vec3(nz,0.)*w.z;
	float value = dot(tex,vec3(0.27,0.62,0.11));
	float light = clamp(0.55 + 0.74 * value,0.48,1.24);
	float gloss = rough + (0.54-value)*0.18;
	vec3 col = dye.rgb;
	if (surface==2) {
		// Pressure-polished lip and a dark return where the shell meets cloth.
		float rim = max(UV2.x-1.,0.);
		vec3 q = pos*6.6;
		vec3 rub = texture(wear,q.zy).rgb*w.x + texture(wear,q.zx).rgb*w.y + texture(wear,q.xy).rgb*w.z;
		light *= UV2.x * (0.72 + 0.30*rub.r + 0.29*rub.g);
		gloss += 0.21 * (1.-UV2.x) + 0.23*(rub.r-0.5) - 0.19*rub.b;
		col = mix(col,vec3(0.094,0.099,0.105),clamp(rim*(0.12+0.48*rub.r)+0.24*rub.b,0.,1.));
		if (UV2.y < -0.5) {
			float ink = texture(stencil, UV).a * (0.75 - 0.46 * rub.b);
			col = mix(col, vec3(0.075,0.083,0.092), ink);
			gloss += 0.13 * ink;
		}
	} else if (surface==3 || surface==4 || surface==1) {
		// The length coordinate runs continuously over each sewn piece.
		float a = UV.x * 6.2831853;
		float along = UV.y;
		float side = abs(sin(a+0.12*sin(along*64.)+0.45));
		float aa = max(0.02,fwidth(side));
		float welt = 1.-smoothstep(0.02,0.085+aa,side);
		float line = (1.-smoothstep(0.01,0.032+aa,abs(side-0.125))) * max(0.,1.-aa*3.);
		float stitch = smoothstep(-0.1,0.35,cos(along*1550.)) * (1.-smoothstep(0.001,0.003,fwidth(along)));
		float second = 1.-smoothstep(0.015,0.038+aa,abs(side-0.214));
		light *= 1.0 - 0.46 * welt + (line+second*0.55) * (0.38+0.92*stitch);
		gloss += 0.11*welt - 0.08*line;
		if (surface==1) {
			// The leather turns over into a sewn edge at the fingertips.
			float join = 1.-smoothstep(0.0005,0.0016,abs(along-0.003));
			float welt_stitch = smoothstep(-0.3,0.4,cos(19.*a))*(1.-smoothstep(0.08,0.22,fwidth(a)));
			float thread = 1.-smoothstep(0.0003,0.0009,abs(along-0.005));
			light *= 1.-join*0.56+thread*welt_stitch*1.3;
			gloss -= 0.11*smoothstep(0.28,0.85,UV2.y);
		} else if (surface==3) {
			// Diagonal twill at the cuff and sleeve, fading before it shimmers.
			float repeat = a*48.0 + along*1820.;
			float rib = sin(repeat)*(1.-smoothstep(0.7,3.0,fwidth(repeat)));
			float binding = 1.-smoothstep(0.002,0.0035,min(along,abs(along-0.023)));
			light *= 0.96+0.19*rib-0.18*binding;
			gloss -= 0.09*binding;
		} else {
			float pad = smoothstep(0.43,0.84,sin(a)) * smoothstep(0.08,0.23,UV2.y) * (1.-smoothstep(0.69,0.92,UV2.y));
			float pleat = 0.5+0.5*cos(along*1040.+1.9*sin(a));
			float flex = (1.-smoothstep(0.06,0.20,abs(UV2.y-0.69))) * (1.-smoothstep(0.001,0.004,fwidth(along)));
			light *= 1.-0.20*pad-0.36*flex*pleat;
			gloss -= 0.18*pad-0.08*flex*pleat;
		}
	}
	ALBEDO = col*light;
	ROUGHNESS = clamp(gloss,0.28,0.96);
	METALLIC = surface==2 ? 0.22 : 0.0;
	SPECULAR = surface==2 || surface==1 ? 0.45 : 0.28;
	vec3 n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * (axis + bump * depth));
	NORMAL = FRONT_FACING ? n : -n;
	// Keep the folds legible on maps with no sky reflections.
	float sky = 0.45 + 0.55 * smoothstep(-0.8,0.85,dot(reflect(-VIEW,n),vec3(-0.6,0.74,0.29)));
	RADIANCE = vec4(vec3(0.46,0.48,0.5)*sky,surface==2 ? 0.32 : 0.21);
	float fill = smoothstep(-0.65,0.92,dot(n,vec3(-0.50,0.75,0.43)));
	IRRADIANCE = vec4(vec3(0.08+0.27*fill),0.20);
}
