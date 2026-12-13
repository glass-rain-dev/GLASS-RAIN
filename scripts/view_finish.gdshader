shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D base : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color;
uniform float metal;
uniform float matte;
uniform float grain;
uniform float tooth;
uniform bool timber;
varying vec3 p;
varying vec3 object_n;

void vertex() {
	p = VERTEX;
	object_n = NORMAL;
}

void fragment() {
	// Project along the local long axis, including on curved surfaces.
	vec3 w = pow(abs(object_n), vec3(5.0));
	w /= max(dot(w,vec3(1.0)),0.001);
	vec2 a = p.zy, b = p.zx, c = p.xy;
	float steel = smoothstep(0.15,0.65,metal);
	float scale = grain * mix(0.77,0.21,steel);
	vec3 paint = texture(base,a*scale).rgb*w.x + texture(base,b*scale).rgb*w.y + texture(base,c*scale).rgb*w.z;
	float rough = texture(gloss,a*scale).r*w.x + texture(gloss,b*scale).r*w.y + texture(gloss,c*scale).r*w.z;
	vec3 rub = texture(patina,a*5.7).rgb*w.x + texture(patina,b*5.7).rgb*w.y + texture(patina,c*5.7).rgb*w.z;
	vec3 fine = texture(patina,a*vec2(2.,28.)).rgb*w.x + texture(patina,b*vec2(2.,28.)).rgb*w.y + texture(patina,c*vec2(2.,28.)).rgb*w.z;
	float oil = smoothstep(0.31,0.69,rub.r);
	float wear = UV2.x * (0.13+0.80*oil) * (0.45+rub.g);
	float scrape = min(1.0,rub.b*1.2 + fine.b*0.37);
	float clean = clamp(wear+scrape*0.67,0.,1.);
	float grainline = fine.g-0.5;
	vec3 dye = pigment.rgb * paint;
	if (timber) {
		// Elongated pores under amber varnish. The fine figure runs
		// down local Y on turned forms, local Z on the flat panels.
		vec3 wood = UV2.y < 0.5 ? p.xzy : p;
		vec2 uv = vec2(wood.x+wood.y*.67,wood.z);
		float warp = texture(patina,uv*vec2(2.9,2.1)).r;
		vec2 q = vec2(uv.x+0.018*warp+0.009*sin(uv.y*36.),uv.y);
		float curl = texture(patina,q*vec2(17.,1.3)).r;
		float pores = texture(patina,q*vec2(5.2,0.45)).g;
		vec3 heart = mix(vec3(.073,.016,.006),vec3(.38,.134,.041),smoothstep(.17,.85,curl));
		dye = mix(dye,heart,.72)*(.77+.42*pores);
		rough = .86+.12*pores;
	}
	dye *= mix(1.03,1.76,steel) * (0.64 + oil*0.5 + rub.g*0.22 + steel*grainline*0.29);
	dye += (0.002+0.006*steel)*vec3(0.8,0.94,1.16);
	vec3 nickel = mix(vec3(0.29,0.31,0.33),vec3(0.56,0.38,0.14),smoothstep(0.15,0.5,pigment.r-pigment.b));
	dye = mix(dye,nickel,clean*mix(0.045,0.53,steel));
	ALBEDO = dye;
	METALLIC = clamp(metal*0.85+0.12*steel*clean,0.,1.);
	ROUGHNESS = clamp(matte*mix(0.66,1.1,rough)+0.08*(1.0-oil)+0.07*grainline-0.15*clean,0.25,0.96);

	// Use the normal textures in the three projection planes. The original
	// wood has a very deep relief, so keep its grain below the varnish.
	vec2 nx = texture(relief,a*scale).rg*2.-1.;
	vec2 ny = texture(relief,b*scale).rg*2.-1.;
	vec2 nz = texture(relief,c*scale).rg*2.-1.;
	vec3 bump = vec3(0.,nx.y,nx.x)*w.x + vec3(ny.y,0.,ny.x)*w.y + vec3(nz,0.)*w.z;
	vec3 local = object_n + bump * tooth * (timber ? .07 : .28);
	NORMAL = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local);
	// Broad cool bounce on the upper planes, with a narrow warm grazing
	// reflection. Keep the blacks intact in rooms without any light.
	float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float up = max(0.,dot(NORMAL,normalize(vec3(-0.46,0.78,0.32))));
	EMISSION = (dye*0.06+vec3(0.008,0.009,0.011)*steel)*(0.11+up*0.88)
		+ vec3(0.035,0.031,0.026)*rim*(steel+0.1)*(0.36+clean);
}
