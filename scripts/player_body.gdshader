shader_type spatial;
render_mode specular_schlick_ggx;

// The texture stays in the suit's sewn UVs as the knee and ankle flex.
// Use the same worn plate finish and soft sky reflection as the gauntlets.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform vec4 dye : source_color;
uniform float scale_uv;
uniform float rough;
uniform float metal;

void fragment() {
	vec2 p = UV * scale_uv;
	float shade = dot(texture(grain,p).rgb,vec3(0.26,0.63,0.11));
	vec3 rub = texture(wear,p*1.74).rgb;
	float shell = step(0.1,metal);
	float scuff = shell * (rub.b + 0.23 * rub.g);
	ALBEDO = dye.rgb * (0.68 + shade * 0.78 + scuff * 0.49);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (0.5-shade)*0.15 - scuff*0.21,0.32,0.96);
	NORMAL_MAP = texture(relief,p).rgb;
	NORMAL_MAP_DEPTH = mix(0.65,0.31,shell);
	float sky = smoothstep(-0.85,0.8,dot(reflect(-VIEW,NORMAL),vec3(-0.56,0.76,0.32)));
	RADIANCE = vec4(vec3(0.40,0.43,0.47)*(0.23+0.77*sky),mix(0.12,0.34,shell));
	float fill = smoothstep(-0.65,0.95,dot(NORMAL,vec3(-0.5,0.75,0.43)));
	IRRADIANCE = vec4(vec3(0.11+0.26*fill),0.23);
}
