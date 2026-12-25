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
uniform bool ferrous;
varying vec3 p;
varying vec3 object_n;

void vertex() {
	p = VERTEX;
	object_n = NORMAL;
}

vec3 wear_at(vec3 at, vec3 weights) {
	return texture(patina, at.zy).rgb * weights.x
		+ texture(patina, at.zx).rgb * weights.y
		+ texture(patina, at.xy).rgb * weights.z;
}

void fragment() {
	vec3 w = pow(abs(object_n), vec3(5.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	vec3 coord = p * grain * (ferrous ? 0.23 : 0.76);
	vec3 dye = pigment.rgb * (texture(base, coord.zy).rgb * w.x
		+ texture(base, coord.zx).rgb * w.y + texture(base, coord.xy).rgb * w.z);
	float rough = texture(gloss, coord.zy).r * w.x
		+ texture(gloss, coord.zx).r * w.y + texture(gloss, coord.xy).r * w.z;
	vec3 rub = wear_at(p * 4.2, w);
	float oil = smoothstep(0.23, 0.79, rub.r);
	float exposed = 0.0;
	float strength = 0.25;

	if (ferrous) {
		// A subdued blue-black oxide. Let grazing highlights from the scene
		// describe the steel. Longitudinal grain breaks up the reflection.
		vec3 fine = wear_at(p * vec3(33.0, 33.0, 1.8), w);
		// Milling marks run with the parts, with finer cross-grain on end caps.
		float brush = fine.g - 0.5;
		float draw = fine.r - 0.5;
		float burnish = smoothstep(0.32,0.81,rub.g*0.45 + fine.r*0.55);
		float value = dot(dye, vec3(0.24, 0.68, 0.08));
		float ridge = UV2.x * smoothstep(0.38, 0.78, rub.r + 0.12 * brush);
		float scratches = (rub.b + fine.b * 0.16) * (0.12 + 0.41 * ridge);
		exposed = clamp((0.32 + 0.22 * burnish) * ridge + scratches, 0.0, 0.62);
		dye = vec3(0.94, 0.99, 1.045) * (value * 1.60 + 0.009);
		dye *= 0.80 + 0.24 * oil + 0.17 * rub.g + 0.15 * brush + 0.21 * draw;
		dye = mix(dye, vec3(0.245, 0.255, 0.26), exposed);
		dye *= UV2.y > 0.0 ? UV2.y : 1.0;
		METALLIC = clamp(0.35 + 0.54 * metal + 0.19 * exposed, 0.0, 0.91);
		ROUGHNESS = clamp(matte*rough + 0.16 - 0.105*oil + 0.09*brush - 0.14*draw - 0.19*exposed, 0.25, 0.72);
		strength = 0.21;
	} else if (timber) {
		// Dark oil-finished walnut. Grain follows the local length of each form.
		vec3 wood = UV2.y < 0.5 ? p.xzy : p;
		vec2 uv = vec2(wood.x + wood.y * 0.67, wood.z);
		float warp = texture(patina, uv * vec2(2.9, 2.1)).r;
		vec2 q = vec2(uv.x + 0.012 * warp + 0.005 * sin(uv.y * 36.0), uv.y);
		float curl = texture(patina, q * vec2(17.0, 1.3)).r;
		vec2 fibres = texture(patina,q*vec2(35.,1.15)).rg;
		float pores = smoothstep(0.2,0.78,fibres.y);
		float rings = smoothstep(0.20,0.78,curl*0.73 + fibres.x*0.27);
		vec3 heart = mix(vec3(0.026,0.008,0.003), vec3(0.225,0.086,0.03), rings);
		dye = mix(dye,heart,0.89)*(0.74 + 0.42*pores + 0.15*oil);
		METALLIC = 0.0;
		ROUGHNESS = 0.48 + 0.12 * pores - 0.06 * oil;
		strength = 0.056;
	} else {
		// Fabric, rubber and the remaining original small coloured details.
		float scuff = UV2.x * (0.14 + 0.42*oil);
		dye *= 0.78 + 0.19*oil + 0.22*rub.g + scuff;
		dye += vec3(0.004,0.004,0.0045) * (1.0-metal) * (1.0+scuff);
		METALLIC = metal;
		ROUGHNESS = clamp(matte * mix(0.85, 1.10, rough) + 0.045 - 0.04 * oil, 0.28, 0.98);
	}
	ALBEDO = dye;
	vec2 nx = texture(relief, coord.zy).rg * 2.0 - 1.0;
	vec2 ny = texture(relief, coord.zx).rg * 2.0 - 1.0;
	vec2 nz = texture(relief, coord.xy).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.y, 0.0, ny.x) * w.y + vec3(nz, 0.0) * w.z;
	vec3 local = object_n + bump * tooth * strength;
	NORMAL = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local);
	// Interiors without a sky have almost no specular environment. Blend in
	// a dim reflection, broadest on the upper planes, through the steel BRDF.
	vec3 reflected = reflect(-VIEW, NORMAL);
	float bounce = smoothstep(-0.58, 0.82, dot(reflected, vec3(-0.49, 0.82, -0.28)));
	float softbox = smoothstep(0.44,0.96,dot(reflected,normalize(vec3(0.65,0.50,0.62))));
	vec3 light = vec3(0.46,0.50,0.56)*(0.36+0.73*bounce+0.27*softbox);
	RADIANCE = vec4(light,ferrous ? 0.31 : 0.065);
	IRRADIANCE = vec4(vec3(0.19+0.20*max(NORMAL.y,0.0)),ferrous ? 0.16 : 0.08);
}
