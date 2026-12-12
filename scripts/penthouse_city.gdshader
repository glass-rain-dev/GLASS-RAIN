shader_type spatial;
render_mode unshaded;

uniform float style;
varying vec3 world;
varying vec3 face;

void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

float random_cell(vec2 id) {
	vec3 q = fract(vec3(id.xyx)*vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yxz+19.19);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	// Same floor heights all around each tower. Lit rooms run a few bays
	// at a time, each with its own blinds. Fade the far blocks into haze.
	vec2 p = vec2(abs(face.x)>0.6?world.z:world.x,world.y);
	vec2 q = p / vec2(1.53+style*0.54,3.15+style*0.32);
	vec2 aa = clamp(fwidth(q)*0.38,vec2(0.001),vec2(0.4));
	vec2 d = abs(fract(q)-0.5);
	vec2 id = floor(q);
	float bay = random_cell(id);
	float suite = random_cell(vec2(floor(id.x/(2.+style)),id.y));
	float storey = random_cell(vec2(id.y,style));
	float blind = 0.36-smoothstep(0.76,1.,bay)*0.27;
	vec2 pane = 1.-smoothstep(vec2(0.396,blind)-aa,vec2(0.41,blind)+aa,d);
	float occupied = step(0.76-style*0.042,suite+0.21*(storey-0.5));
	float light = pane.x*pane.y*occupied*(1.-abs(face.y));
	vec3 tint = mix(vec3(0.98,0.562,0.212),vec3(0.362,0.59,0.98),smoothstep(0.5,0.85,storey));
	vec3 wall = vec3(0.008,0.013,0.027)*(0.65+pane.x*pane.y+0.45*face.x);
	vec3 block = wall+tint*light*(0.165+bay*0.752);
	float veil = smoothstep(82.,493.,length(world.xz));
	ALBEDO = mix(block,vec3(0.089,0.069,0.086),veil*0.85);
}
