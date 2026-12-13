shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 axis;
void vertex() {
	p = VERTEX;
	axis = abs(NORMAL);
}
void fragment() {
	vec2 uv = axis.x>max(axis.y,axis.z)?p.zy:(axis.y>axis.z?p.zx:p.xy);
	vec3 rub = texture(patina, uv*7.4).rgb;
	float worn = clamp(rub.b*1.7+smoothstep(.69,.79,rub.r+.08*rub.g),0.,1.);
	vec3 enamel = COLOR.rgb*(.58+.46*rub.r+.37*rub.g);
	vec3 surface = mix(enamel,vec3(.165,.153,.135),worn*.48);
	float gold = smoothstep(.09,.5,COLOR.r-COLOR.b);
	ALBEDO = surface;
	METALLIC = .37 + .33*gold + .24*worn;
	ROUGHNESS = .38 + .24*rub.g - .14*gold - .13*worn;
	EMISSION = surface * (.086 + .078*gold + .052*max(0.,NORMAL.y));
}
