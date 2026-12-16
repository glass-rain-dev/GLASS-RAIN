shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;

// All coordinates stay with the glove when its owner or a joint moves.
// 0 cloth, 1 leather, 2 hard shell, 3 sleeve, 4 finger.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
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
		light *= UV2.x * (0.78 + 0.20*rub.r + 0.24*rub.g);
		gloss += 0.19 * (1.-UV2.x) + 0.21*(rub.r-0.5) - 0.16*rub.b;
		col = mix(col,vec3(0.076,0.079,0.08),rim*(0.10+0.48*rub.r)+0.26*rub.b);
	} else if (surface==3 || surface==4 || surface==1) {
		// The length coordinate runs continuously over each sewn piece.
		float a = UV.x * 6.2831853;
		float along = UV.y;
		float side = abs(sin(a+0.12*sin(along*64.)+0.45));
		float aa = max(0.02,fwidth(side));
		float welt = 1.-smoothstep(0.02,0.085+aa,side);
		float line = (1.-smoothstep(0.01,0.032+aa,abs(side-0.125))) * max(0.,1.-aa*3.);
		float stitch = smoothstep(-0.1,0.35,cos(along*1550.)) * (1.-smoothstep(0.001,0.003,fwidth(along)));
		light *= 1.0 - 0.38 * welt + line * (0.55+0.94*stitch);
		if (surface==1) {
			float join = 1.-smoothstep(0.001,0.002,abs(along-0.003));
			light *= 1.-join*0.52;
		}
		if (surface==4) {
			float pad = smoothstep(0.46,0.87,sin(a)) * smoothstep(0.08,0.23,UV2.y) * (1.-smoothstep(0.69,0.92,UV2.y));
			light *= 1.-0.15*pad;
			gloss -= 0.20*pad;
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
	RADIANCE = vec4(vec3(0.48)*sky,0.23);
	float fill = smoothstep(-0.65,0.92,dot(n,vec3(-0.50,0.75,0.43)));
	IRRADIANCE = vec4(vec3(0.08+0.27*fill),0.20);
}
