shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform bool spill;
uniform vec4 radii;
uniform float aperture = 1.0;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 q = p.xz-vec2(0.0,radii.x);
	float r = length(q);
	if (spill) {
		if (aperture < 0.025 || -p.y-6.4 > 162.0*aperture*aperture) { discard; }
		vec2 jet = vec2(atan(q.x,-q.y)*68.,sqrt(max(0.0,-p.y-6.4))*3.0);
		float spray = texture(noise_tex,jet*vec2(.44,.06)-vec2(0,TIME*.52)).r;
		float foam = texture(noise_tex,jet*vec2(.14,.09)-vec2(0,TIME*.7)).r;
		float white = smoothstep(0.31,0.83,foam*.5+spray*.5+0.12-r*.0033);
		ALBEDO = mix(vec3(.04,.09,.11),vec3(.56,.69,.74),white);
		EMISSION = ALBEDO * .32;
		ROUGHNESS = .52;
	} else {
		vec2 a = p.xz*vec2(.024,.12);
		vec2 ripples = texture(noise_tex,a-vec2(TIME*.014,TIME*.055)).rg;
		ripples += texture(noise_tex,a*vec2(.4,.24)+vec2(-TIME*.021,TIME*.019)).rg;
		ripples -= vec2(1.0);
		vec3 norm = normalize(vec3(ripples.x*.38,1.0,ripples.y*.27));
		NORMAL = (VIEW_MATRIX * vec4(norm,0.)).xyz;
		float edge = p.y < -30.0 ? (1.0-smoothstep(47.,66.,r)) : (1.0-smoothstep(radii.w-1.,radii.w+2.,r));
		float froth = smoothstep(.59,1.18,edge + ripples.y);
		ALBEDO = mix(vec3(.017,.05,.063),vec3(.42,.56,.61),froth);
		ROUGHNESS = .26 + froth*.47;
		SPECULAR = .42;
	}
}
