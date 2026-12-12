shader_type fog;

// In the valley only. Wind across the slope pushes shallow banks through
// hollows while the higher tree crowns still silhouette against the sky.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float thickness = 0.059;
uniform vec3 glow = vec3(0.065, 0.086, 0.092);
uniform vec2 storm_wind = vec2(0.0);
void fog() {
	vec3 p = WORLD_POSITION;
	float flank = 7.0 * smoothstep(22.0, 160.0, -p.z);
	float bank = textureLod(grain, (p.xz + vec2(0.52, 0.09) * TIME) * vec2(0.006, 0.012), 1.0).r;
	float floor_mist = 1.0 - smoothstep(0.2, 5.0, p.y - flank + (bank - 0.5) * 5.0);
	float ceiling = 1.0 - smoothstep(7.0, 33.0, p.y - flank);
	float entrance = smoothstep(0.0, 30.0, -p.z);
	float depth = thickness * (0.65 + bank * 0.52 + floor_mist * 0.33);
	// Under the gale a low second bank blows across the higher mist.
	// Keep the flooded approach open at eye level. The outer valley
	// stays dense even when the wind has cleared the near bank.
	bool gale = dot(storm_wind, storm_wind) > 0.5;
	float spray = 0.0;
	if (gale) {
		vec2 gust = p.xz - storm_wind * TIME * 3.8;
		vec2 front = vec2(dot(gust, storm_wind), dot(gust, vec2(-storm_wind.y, storm_wind.x)));
		float drift = textureLod(grain, front * vec2(0.021, 0.046), 2.0).r;
		float low = 1.0 - smoothstep(0.35, 2.5, p.y - flank + (0.5 - drift) * 3.0);
		depth *= 0.85 + 0.28 * drift + low * 0.45;
		entrance = smoothstep(9.0, 43.0, -p.z);
		float shelf = (1.0 - smoothstep(11.0, 24.0, abs(p.x))) * (1.0 - smoothstep(2.0, 8.0, p.y));
		entrance = mix(smoothstep(0.0, 20.0, -p.z), entrance, shelf);
		spray = (1.0 - smoothstep(0.0, 4.0, p.y)) * smoothstep(9.0, 16.0, abs(p.x))
			* (1.0 - smoothstep(4.0, 16.0, -p.z)) * drift;
	}
	DENSITY = depth * entrance * (0.27 + 0.73 * ceiling);
	DENSITY += 0.11 * spray;
	ALBEDO = vec3(0.55, 0.655, 0.68);
	EMISSION = glow * (0.92 + 0.16 * bank + 0.6 * spray);
}
