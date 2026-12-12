shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;
void vertex() { p = VERTEX.xz; }

float stripe(float v, float radius) {
	float aa = max(0.001,fwidth(v)*0.52);
	return 1.-smoothstep(radius-aa,radius+aa,abs(v));
}

void fragment() {
	vec3 grit = texture(grain,p*0.254).rgb;
	vec3 steel = texture(grain,p*0.0214).rgb;
	// Eight removable deck plates, indexed to the faces of the cabin.
	float angle = atan(p.x,-p.y+0.00001);
	float sector = mod(angle+0.392699,0.785398)-0.392699;
	float r = length(p);
	vec2 q = vec2(sin(sector),cos(sector))*r;
	float joints = stripe(abs(q.x)-0.414214*q.y,0.008)*step(1.013,r);
	joints = max(joints,stripe(r-1.013,0.013));
	joints = max(joints,stripe(q.y-2.836,0.009));
	vec2 grip = abs(fract(q*vec2(7.,14.))-0.5);
	float tread = (1.-smoothstep(0.16,0.31,grip.y+grip.x*grip.x*2.));
	tread *= smoothstep(1.28,1.41,r)*(1.-smoothstep(2.689,2.71,q.y));
	float inset = max(stripe(r-0.91,0.087),stripe(q.y-2.912,0.045));
	float stud = length(vec2(abs(q.x)-0.874,q.y-2.588));
	float fastener = 1.-smoothstep(0.034,0.043,stud);
	float slot = stripe(r-1.216,0.017)*step(0.018,abs(q.x));
	float paint = max(stripe(r-0.68,0.023),stripe(r-1.109,0.022));
	paint = max(paint,stripe(q.y-2.706,0.047)*step(0.43,fract(q.x*5.+q.y*3.6)));
	paint *= smoothstep(0.22,0.414,grit.r);
	vec3 col = mix(vec3(0.042,0.062,0.084),vec3(0.145,0.177,0.205),steel.r);
	col *= (0.78+0.44*grit.g)*(1.-inset*0.59)*(1.+0.22*tread);
	col = mix(col,vec3(0.395,0.447,0.473),fastener);
	col = mix(col,vec3(0.834,0.444,0.063),paint);
	ALBEDO = col*(1.-0.88*joints);
	METALLIC = 0.561-0.469*paint;
	ROUGHNESS = 0.351+0.266*grit.r;
	EMISSION = mix(vec3(0.096,0.32,0.436),vec3(0.93,0.348,0.078),1.-step(0.3927,abs(angle)))*slot;
	float h = 0.003*tread-0.008*joints-0.003*inset+0.0007*grit.g+0.0023*fastener;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(h)+b*dFdy(h))/max(abs(det),0.0000001));
}
