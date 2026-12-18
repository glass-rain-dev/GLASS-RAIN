shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// The outside edge always shows the full extent. A thinner ring lands
// on the centre as the projectile does. Time is driven by its own tween.
uniform float left : hint_range(0, 1) = 1.0;
uniform vec3 rim : source_color = vec3(1.0,0.23,0.08);
uniform vec3 centre : source_color = vec3(1.0,0.67,0.38);
uniform bool burning = false;
void fragment() {
	float r = length(UV*2.0-1.0);
	float aa = clamp(fwidth(r),0.002,0.05);
	float edge = 1.0-smoothstep(0.011,0.011+aa,abs(r-0.972));
	float fall = 1.0-smoothstep(0.01,0.01+aa,abs(r-0.93*left));
	float inside = 1.0-smoothstep(0.972,0.972+aa,r);
	float warn = 1.0-smoothstep(0.0,0.34,left);
	ALBEDO = mix(rim,centre,0.67*fall+warn*0.24);
	ALPHA = inside*min(0.92,0.13+0.16*warn+edge*0.71+fall*0.50);
	if (burning) {
		float hot = 1.0-smoothstep(0.09,0.88,r);
		ALBEDO = mix(centre,vec3(3.5,1.45,0.38),hot);
		ALPHA = inside*(hot*0.85+edge*0.44+0.09);
	}
}
