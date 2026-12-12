shader_type fog;

// In the valley only. Wind across the slope pushes shallow banks through
// hollows while the higher tree crowns still silhouette against the sky.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float thickness = 0.059;
uniform vec3 glow = vec3(0.065, 0.086, 0.092);
void fog() {
	vec3 p = WORLD_POSITION;
	float flank = 7.0 * smoothstep(22.0, 160.0, -p.z);
	float bank = textureLod(grain, (p.xz + vec2(0.52, 0.09) * TIME) * vec2(0.006, 0.012), 1.0).r;
	float floor_mist = 1.0 - smoothstep(0.2, 5.0, p.y - flank + (bank - 0.5) * 5.0);
	float ceiling = 1.0 - smoothstep(7.0, 33.0, p.y - flank);
	float entrance = smoothstep(0.0, 30.0, -p.z);
	float depth = thickness * (0.65 + bank * 0.52 + floor_mist * 0.33);
	DENSITY = depth * entrance * (0.27 + 0.73 * ceiling);
	ALBEDO = vec3(0.55, 0.655, 0.68);
	EMISSION = glow * (0.92 + 0.16 * bank);
}
