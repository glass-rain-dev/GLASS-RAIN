shader_type sky;

// Weather drives these colours, sun visibility and the amount of overcast.
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color;
uniform vec3 ground : source_color;
uniform vec3 cloud_lit : source_color;
uniform vec3 cloud_dark : source_color;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float coverage;
uniform float sun_amt;

void sky() {
	vec3 d = EYEDIR;
	float sun = clamp(dot(d,LIGHT0_DIRECTION),0.,1.);
	vec3 air = mix(horizon,zenith,pow(smoothstep(-0.02,0.63,d.y),0.6));
	air += sun_amt * glow * (pow(sun,7.)*0.5+pow(sun,48.)*0.65);
	air += sun_amt * vec3(6.,5.4,4.1) * smoothstep(0.9993,0.99973,sun);

	// A tilted shelf catching the low light beneath thinner wind streaks.
	if (d.y > 0.) {
		float gale = smoothstep(0.45,0.96,coverage);
		vec2 p = d.xz * vec2(0.019,0.033)/(d.y+0.07);
		p.x += TIME * (0.00045+0.0014*gale);
		vec2 shear = texture(cloud_noise, p*2.41).rr*0.012;
		float density = texture(cloud_noise,p+shear).r * 0.61
			+ texture(cloud_noise,p*3.67+0.371).r * 0.27
			+ texture(cloud_noise,p*9.1).r * 0.12;
		float edge = density - mix(0.514,0.339,coverage);
		float mask = smoothstep(-0.051,0.082,edge)*smoothstep(0.,0.17,d.y);
		float light = 0.63-1.87*edge + pow(sun,3.)*0.74*sun_amt;
		vec3 cloud = mix(cloud_dark,cloud_lit,clamp(light,0.03,1.));
		cloud += glow*sun_amt*(1.-smoothstep(0.012,0.11,abs(edge)))*0.31;
		air = mix(air,cloud,mask*0.92);
	}
	COLOR = mix(ground,air,smoothstep(-0.12,0.,d.y));
}
