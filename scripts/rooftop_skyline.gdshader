shader_type spatial;
render_mode unshaded;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 grid = vec2(abs(face.x)>0.7 ? world.z : world.x, world.y) / vec2(1.64,3.4);
	vec2 cell = floor(grid);
	vec2 pane = abs(fract(grid)-0.5);
	vec2 aa = min(vec2(0.45),fwidth(grid)*0.4);
	vec2 window = 1. - smoothstep(vec2(0.37,0.29)-aa,vec2(0.41,0.33)+aa,pane);
	float light = fract(52.982 * fract(dot(cell,vec2(0.06711,0.005837)) + dot(floor(world.xz*0.05),vec2(0.11,0.33))));
	float glass = window.x*window.y*(1.-abs(face.y));
	float reflected = smoothstep(0.,60.,world.y) * (0.5 + 0.5*sin(cell.x*0.82));
	vec3 steel = vec3(0.011,0.017,0.036) * (1.15+face.x*0.37+face.z*0.14);
	ALBEDO = steel * (1. + glass * (0.3+reflected*2.4)) + glass * step(0.978,light) * vec3(0.29,0.175,0.085);
}
