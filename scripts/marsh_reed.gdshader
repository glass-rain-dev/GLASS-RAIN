shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Reeds, sedge and cattails, blade by blade. UV.y runs from the foot to the tip,
// UV.x across; UV2.x is 1 on a cattail's head. COLOR the clump's own colour.
#include "marsh.gdshaderinc"
uniform float waterline = 0.45;
varying float open;
varying float up;
varying float head;
varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float g = gust(foot.xz);
	float ph = foot.x * 2.1 + foot.z * 1.3 + UV2.y * 6.0;
	float bend = h * h * ((0.03 + 1.05 * wind.z) * g + 0.03 * sin(TIME * (1.7 + 4.0 * wind.z) + ph));
	VERTEX.xz += wind.xy * bend;
	VERTEX.y -= bend * bend * 0.45;
	open = marsh_at(foot.xz).g;
	up = h;
	head = UV2.x;
	tint = COLOR.rgb;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.55));
}

void fragment() {
	// green-black at the foot, last year's straw over it, split and bleached at the tip
	vec3 foot = vec3(0.022, 0.027, 0.022);
	vec3 straw = vec3(0.225, 0.2, 0.142) * tint;
	vec3 col = mix(foot, straw, smoothstep(0.02, 0.62, up));
	col = mix(col, vec3(0.36, 0.335, 0.27) * tint, smoothstep(0.78, 1.0, up) * 0.7);
	col *= 0.72 + 0.5 * abs(UV.x - 0.5) * 2.0;
	col = mix(col, vec3(0.05, 0.033, 0.022), head);
	float o = mix(0.35, 1.0, open) * mix(0.45, 1.0, smoothstep(0.0, 0.5, up));
	ALBEDO = col * mix(0.6, 1.0, o);
	AO = o;
	BACKLIGHT = col * 0.7 * (1.0 - head) * o;
	ROUGHNESS = 0.86;
	SPECULAR = 0.25 * o;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
