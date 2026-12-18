shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// A shallow wave with a broken lip and streaks of foam travelling
// outwards. Its lifetime is local so pausing freezes the whole wave.
uniform float age = 0.0;
uniform vec4 tint : source_color;
uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	vec2 ray = p/max(.04,r);
	float curl = texture(foam,ray*1.7+.12*age).r;
	float wave = texture(foam,ray*4.25+p*1.7-.21*age).r;
	float h = r-.87+.085*(curl-.5)+.04*wave;
	float aa = min(.05,fwidth(r));
	float lip = 1.-smoothstep(.004,.024+aa,abs(h));
	float wake = smoothstep(-.32,-.01,h)*(1.-smoothstep(-.01,.028,h));
	float spray = texture(foam,p*6.-.8*age*ray).r;
	float foam_k = clamp(lip*(.42+.82*wave)+wake*(.13+.7*spray),0.,1.);
	ALBEDO = tint.rgb * (.55+.55*lip);
	ALPHA = tint.a * foam_k * (1.-smoothstep(.13,1.,age));
}
