shader_type spatial;
// Everything on the Rooftops of brick, stone, concrete, felt, wood and tin that
// is not a tower's own wall. UV is metres along a face and down it from its top
// edge; UV2.x what it is (roof.gdshaderinc `skin`), UV2.y its own chance; COLOR
// its colour, and in alpha how open to the sky it is.
#include "roof.gdshaderinc"
varying vec3 way;
varying flat vec2 own;
varying vec3 paint;

void vertex() {
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = UV2;
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	int k = int(own.x + 0.5);
	float far = length(VERTEX);
	vec3 n = normalize(NORMAL);
	float open = COLOR.a;
	Skin s = skin(k, UV, paint, own.y, far, way.y);
	weathered(s, UV, own.y, far, way.y, open);
	// its edges rubbed pale
	float chip = smoothstep(9.0, 26.0, turning(n, VERTEX)) * smoothstep(0.34, 0.62, texture(grain, UV * 0.9).r) * (1.0 - smoothstep(8.0, 20.0, far));
	s.col = mix(s.col, s.col * 1.5 + 0.03, chip * 0.55);
	ALBEDO = s.col * mix(0.5, 1.0, open);
	ROUGHNESS = s.rough;
	METALLIC = s.metal;
	SPECULAR = s.spec * mix(0.3, 1.0, open);
	AO = mix(0.35, 1.0, open);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = leant(n, VERTEX, UV, -s.lean * (1.0 - smoothstep(20.0, 55.0, far)));
}
