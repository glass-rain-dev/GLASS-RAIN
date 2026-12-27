shader_type spatial;

// UV2 is baked in the bind pose. Height stays with the fabric when a
// knee bends. The other channel weights equipment from its fixed end.
instance uniform vec4 exposure : instance_index(0) = vec4(0.0); // rain, snow, soil, waterline
instance uniform vec3 load_shift : instance_index(1) = vec3(0.0);
instance uniform vec3 loose_end : instance_index(2) = vec3(0.0);
instance uniform vec3 sling : instance_index(3) = vec3(0.0);

uniform sampler2D weave : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nap : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather_map : filter_linear_mipmap, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0);
uniform vec4 finish; // UV scale, normal scale, roughness, metal
uniform float absorbency;
uniform float retention;
uniform bool use_color;
varying float upward;
varying float height;
varying float stillness;

void vertex() {
	height = abs(UV2.x);
	stillness = UV2.x < 0.0 ? 0.14 : 1.0;
	float w = UV2.y;
	if (w < 0.0) {
		VERTEX -= sling * w;
	} else if (w <= 1.0) {
		VERTEX += load_shift * w;
	} else if (w < 3.5) {
		// Scarf ends, pinned where they cross the shoulders.
		VERTEX += loose_end * (w - 2.0);
	} else if (w < 5.5) {
		// Loose webbing is carried by the bag as well as swinging free.
		VERTEX += load_shift + loose_end * (w - 4.0) * 0.48;
	} else {
		// The spring steel whip bends most near its tip.
		VERTEX += loose_end * (w - 6.0) * vec3(0.59, 0.07, 0.59);
	}
	upward = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 uv = UV * finish.x;
	vec3 surface = texture(weave, uv).rgb * dye.rgb;
	if (use_color) {
		surface *= COLOR.rgb;
	}
	float rough = texture(nap, uv).r * finish.z;
	float metal = finish.w;
	vec2 bump = (texture(grain, uv).rg * 2.0 - 1.0) * finish.y;
	if (dot(exposure, vec4(1.0)) > 0.001) {
		// The same tile supplies droplet curvature, irregular edges and grit.
		vec4 drops = texture(weather_map, UV * 6.2);
		float fleck = drops.a - 0.5;
		float stain = texture(weather_map, UV * 1.47).a - 0.5;
		float noise = 0.58 * fleck + 0.42 * stain;
		float line = exposure.w + 0.13 * noise;
		float wade = smoothstep(0.0, 0.13, exposure.w) * (1.0 - smoothstep(line - 0.045, line + 0.085, height));
		float wet = max(wade, exposure.x * clamp(0.91 + noise * 0.56 + 0.13 * upward, 0.45, 1.0));
		// Water sinks into canvas, and beads up on enamel and hard leather.
		float beads = drops.b * wet * (1.0 - 0.87 * absorbency);
		surface *= 1.0 - wet * (0.13 + 0.4 * absorbency);
		rough = mix(rough, min(rough, 0.245 + 0.45 * absorbency), wet);
		rough = mix(rough, 0.105, beads);
		bump = bump * (1.0 - 0.32 * wet) + (2.0 * drops.rg - 1.0) * beads * 0.77;

		// Mud dries above the waterline, but washes off under water.
		float soil = exposure.z * (1.0 - smoothstep(0.06, 0.59, height - noise * 0.83));
		soil *= (0.25 + 0.65 * smoothstep(-0.09, 0.15, noise + 0.07)) * (1.0 - 0.68 * wade);
		soil += exposure.z * drops.b * (1.0 - smoothstep(0.15, 0.73, height)) * (1.0 - soil);
		surface = mix(surface, vec3(0.065, 0.046, 0.03) * (1.0 + noise) * (1.0 - wet * 0.51), soil);
		rough = mix(rough, 0.94 - 0.42 * wet, soil);
		metal *= 1.0 - soil;

		// Flakes collect on upward-facing ledges. Keep the lower body
		// comparatively clear so the drift reads on shoulders and crown.
		float top = smoothstep(0.40, 0.95, upward + 0.49 * noise);
		float snow = exposure.y * top * mix(0.08, 0.85, smoothstep(1.05, 1.52, height));
		snow *= smoothstep(-0.15, 0.16, noise + 0.095 * exposure.y) * (1.0 - wade) * stillness * retention;
		surface = mix(surface, vec3(0.33, 0.39, 0.45) * (1.0 + fleck * 0.57), snow);
		rough = mix(rough, 0.92, snow);
		metal *= 1.0 - snow;
	}
	ALBEDO = surface;
	NORMAL_MAP = vec3(bump * 0.5 + 0.5, 1.0);
	ROUGHNESS = rough;
	METALLIC = metal;
}
