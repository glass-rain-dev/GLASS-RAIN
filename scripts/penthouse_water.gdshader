shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec3 stain = texture(grain,p*0.21).rgb;
	vec3 grit = texture(grain,p*0.89).rgb;
	float rim = length(UV*2.-1.) + 0.69*(stain.r-0.5)+0.19*(grit.r-0.5);
	float patch = (1.-smoothstep(0.771,0.814,rim))*(1.-smoothstep(0.9,1.,length(UV*2.-1.)));
	vec2 grid = p*1.8;
	vec2 id = floor(grid);
	float seed = fract(52.982*fract(dot(id,vec2(0.06711,0.005837))));
	float age = fract(TIME*1.7+seed);
	vec2 q = fract(grid)-0.5+0.26*(fract(seed*vec2(3.,13.))-0.5);
	float r = length(q)-age*0.31;
	float ring = sin(r*127.)*exp(-abs(r)*37.)*(1.-age);
	float shine = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	vec2 slope = ring*q/(0.008+length(q))*0.18 + (grit.rg-0.5)*0.037;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(slope.x,0.,slope.y,0.)).xyz);
	ALBEDO = vec3(0.021,0.037,0.049)+vec3(0.128,0.148,0.183)*shine*shine;
	ROUGHNESS = 0.073;
	SPECULAR = 0.94;
	ALPHA = patch*(0.43+0.33*shine);
	EMISSION = vec3(0.21,0.24,0.29)*abs(ring);
}
