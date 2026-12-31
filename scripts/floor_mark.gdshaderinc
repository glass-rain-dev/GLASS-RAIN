// What is marked on the ground (2026-12-31, asked for: "make the impact circles
// for artillery, artillerists, etc hug the floor more"): a flat disc hung over
// the floor cut into every rise and floated over every dip. A mark is a shallow
// box now, and what is seen through each dot of it is looked up in the picture's
// depth: the mark is drawn where that lies, so it lies on the steps, the rubble,
// the slope or the water, whatever is there. fx.gd `floor_frame` lays the box
// (its Y out of the ground), fx.gd `floor_box` makes it; a shader that includes
// this is `cull_front, depth_test_disabled`, and draws at `floor_mark(...)`:
// xy where it is across the box, -1 to 1 each way, z how much of it to draw.
uniform sampler2D floor_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 floor_half = vec3(1.0);        // half the box, in its own units

vec3 floor_mark(vec2 suv, mat4 inv_proj, mat4 inv_view, mat4 model, vec3 eye) {
	float d = textureLod(floor_depth, suv, 0.0).r;
	vec4 v = inv_proj * vec4(suv * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	vec3 w = (inv_view * vec4(v.xyz, 1.0)).xyz - model[3].xyz;
	vec3 l = vec3(dot(w, model[0].xyz) / dot(model[0].xyz, model[0].xyz),
		dot(w, model[1].xyz) / dot(model[1].xyz, model[1].xyz),
		dot(w, model[2].xyz) / dot(model[2].xyz, model[2].xyz)) / floor_half;
	vec3 up = normalize(model[1].xyz);
	// only what faces up out of the ground takes it: never a wall, a riser, a man's side
	vec3 n = normalize(cross(dFdx(w), dFdy(w)));
	float lies = smoothstep(0.3, 0.6, abs(dot(n, up)));
	float k = lies * (1.0 - smoothstep(0.8, 1.0, abs(l.y)));
	// nor what is in your hands, over the floor it would have reached
	float over = dot(w, up);
	float eye_up = dot(eye - model[3].xyz, up);
	if (length(v.xyz) < 1.9 && over > 0.2 * abs(eye_up) + 0.02) { k = 0.0; }
	if (max(abs(l.x), abs(l.z)) > 1.0) { k = 0.0; }
	return vec3(l.xz, k);
}
