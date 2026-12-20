shader_type spatial;
render_mode unshaded;
#include "res://scripts/rifle_aperture.gdshaderinc"

uniform vec4 lining : source_color;
varying vec3 p;

void vertex() {
	p = VERTEX;
	eye = inverse(MODELVIEW_MATRIX)[3].xyz;
}

void fragment() {
	if (through_prism(p)) {
		discard;
	}
	ALBEDO = lining.rgb;
}
