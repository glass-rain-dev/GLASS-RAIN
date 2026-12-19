shader_type spatial;
render_mode cull_disabled;
// UV.x selects the lake, deck or falling curtain. UV.y is the surge
// that carries away this sector. All three use the same moving front.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float height;
uniform float head;
uniform float strength;
uniform float lost;
varying vec3 world;
varying vec2 flow;
varying float crest;
varying float wet;

void vertex() {
	vec2 offset = VERTEX.xz - vec2(0.0,34.0);
	float radius = length(offset);
	float angle = atan(offset.x,-offset.y);
	vec2 outward = offset / radius;
	float edge = UV.y <= lost ? 27.8 : 25.0;
	float d = 43.0-radius;
	float noise = textureLod(grain,VERTEX.xz*0.08+vec2(clock*0.05,-clock*0.13),0.0).r;
	crest = 0.0;
	wet = 1.0;
	if (UV.x < 0.5) {
		float chop = sin(offset.x*0.7+offset.y*1.2+clock*2.9)+sin(offset.y*0.93+clock*2.2);
		VERTEX.y = height + (0.11*chop+0.36*(noise-0.5))*smoothstep(42.8,48.0,radius);
		flow = offset;
	} else {
		float fall = max(0.0,25.0-radius);
		if (UV.x > 1.5) {
			VERTEX.xz += outward * (edge-25.0);
			// The top of the curtain follows the mouth of the breach,
			// then the jet fans outward and falls clear of the sluices.
			float away = smoothstep(0.,2.6,fall);
			VERTEX.xz -= outward*away*(edge-25.0+0.77);
			d = 43.0-edge+fall*1.45;
		} else if (edge > 25.0) {
			// Stretch the remaining sheet to the new edge after a break.
			d *= 15.2/18.0;
			VERTEX.xz = vec2(0.,34.) + outward*(43.0-d);
		}
		flow = vec2(angle*32.0,d);
		float front = head-d+0.32*sin(angle*47.0)+0.6*(noise-0.5);
		wet = smoothstep(-0.36,0.44,front)*strength;
		crest = (1.0-smoothstep(0.0,1.7,abs(front-0.75))) + smoothstep(14.0,19.0,d)*0.47;
		float ridge = 0.055*sin(4.8*d-18.5*clock+angle*12.0+noise*3.2);
		float depth = 0.77+0.37*crest+ridge+(noise-0.5)*0.38;
		depth = mix(depth,1.32,1.0-smoothstep(0.2,2.35,d));
		VERTEX.y += depth * wet;
	}
	world = VERTEX;
}

void fragment() {
	if (UV.x > 0.5 && wet < 0.025) { discard; }
	vec2 q = world.xz-vec2(0.,34.);
	float r = length(q);
	vec3 col;
	float white;
	vec3 norm;
	if (UV.x < 0.5) {
		vec2 a = texture(grain,flow*vec2(0.05,0.19)+vec2(0.02,0.14)*clock).rg;
		vec2 b = texture(grain,flow*vec2(0.12,0.058)+vec2(0.04,0.082)*clock).rg;
		float rim = 1.0-smoothstep(43.0,45.0,r);
		white = smoothstep(1.19,1.57,a.x+b.x+rim*0.5);
		norm = normalize(vec3((a.x+b.x-1.0)*0.62,1.,(a.y+b.y-1.)*0.72));
		col = vec3(0.013,0.048,0.058);
	} else {
		vec2 run = vec2(flow.x,flow.y-clock*8.8);
		vec2 eddy = texture(grain,run*vec2(0.052,0.031)+vec2(0.0,clock*0.063)).rg-0.5;
		vec3 a = texture(grain,run*vec2(0.19,0.083)+eddy*0.08).rgb;
		vec3 b = texture(grain,run*vec2(0.42,0.17)+vec2(a.r*0.074,clock*0.21)).rgb;
		float lace = 1.0-smoothstep(0.0,0.089,b.b);
		float bubbles = texture(grain,run*vec2(1.7,0.81)+eddy*0.1).g;
		float wake = smoothstep(1.1,1.62,a.r+b.r+0.22*lace+0.38*crest+eddy.r*0.45);
		white = clamp(wake+0.31*crest+0.09*lace+0.13*(1.0-wet),0.,1.)*(0.47+bubbles);
		vec3 tangent = vec3(-q.y,0.,q.x)/r;
		vec3 into = vec3(-q.x,0.,-q.y)/r;
		vec3 base = UV.x > 1.5 ? normalize(into+vec3(0.,0.2,0.)) : vec3(0.,1.,0.);
		norm = normalize(base + tangent*(a.r-0.5)*0.7 + into*(b.g-0.5)*0.72);
		col = vec3(0.036,0.102,0.128)*(0.62+a.r*0.62);
		if (UV.x > 1.5) {
			white *= 0.75+0.16*eddy.x;
			// Accelerating flow, streaks breaking up into spray.
			white = mix(white,0.57+0.21*bubbles,smoothstep(6.0,72.0,-world.y));
		}
	}
	NORMAL = (VIEW_MATRIX * vec4(norm,0.0)).xyz;
	ALBEDO = mix(col,vec3(0.54,0.64,0.68),white);
	ROUGHNESS = mix(0.24,0.69,white);
	EMISSION = ALBEDO * (0.024+white*0.12);
}
