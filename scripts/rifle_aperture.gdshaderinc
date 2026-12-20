// The prism presents a short optical path when seen obliquely. Cut a
// matching opening through the tube lining and the far side of the casting.
// Aligned with the optic, the eye looks through the original baffles.
instance uniform vec2 ocular = vec2(0.0); // local lens plane and clear radius
varying vec3 eye;

bool through_prism(vec3 point) {
	if (ocular.y <= 0.0 || point.z >= ocular.x || eye.z <= ocular.x) {
		return false;
	}
	vec2 slope = (point.xy - eye.xy) / (eye.z - point.z);
	vec2 lens = eye.xy + slope * (eye.z - ocular.x);
	float off_axis = length(eye.xy) / (eye.z - ocular.x);
	float stop = smoothstep(0.04, 0.22, off_axis) * ocular.y * 1.12;
	return length(lens) < ocular.y && length(lens + slope * 0.021) < stop;
}
