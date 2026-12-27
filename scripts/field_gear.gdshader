shader_type spatial;

// UV2 is baked in the bind pose. Height stays with the fabric when a
// knee bends. The other channel weights equipment from its fixed end.
instance uniform vec4 exposure : instance_index(0) = vec4(0.0); // rain, snow, soil, waterline
instance uniform vec3 load_shift : instance_index(1) = vec3(0.0);
instance uniform vec3 loose_end : instance_index(2) = vec3(0.0);
instance uniform vec3 sling : instance_index(3) = vec3(0.0);
// xyz in the unposed uniform. Negative radius is powder scorching.
// The second vector carries projection normal and body region.
instance uniform vec4 scar0 : instance_index(4) = vec4(0.0);
instance uniform vec4 plane0 : instance_index(5) = vec4(0.0);
instance uniform vec4 scar1 : instance_index(6) = vec4(0.0);
instance uniform vec4 plane1 : instance_index(7) = vec4(0.0);
instance uniform vec4 scar2 : instance_index(8) = vec4(0.0);
instance uniform vec4 plane2 : instance_index(9) = vec4(0.0);
instance uniform vec4 scar3 : instance_index(10) = vec4(0.0);
instance uniform vec4 plane3 : instance_index(11) = vec4(0.0);
instance uniform vec4 scar4 : instance_index(12) = vec4(0.0);
instance uniform vec4 plane4 : instance_index(13) = vec4(0.0);
instance uniform vec4 scar5 : instance_index(14) = vec4(0.0);
instance uniform vec4 plane5 : instance_index(15) = vec4(0.0);

uniform sampler2D weave : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nap : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather_map : filter_linear_mipmap, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0);
uniform vec4 finish; // UV scale, normal scale, roughness, metal
uniform float absorbency;
uniform float retention;
uniform bool use_color;
uniform bool undersuit;
varying float upward;
varying float height;
varying float stillness;
varying vec4 rest;

void vertex() {
	height = abs(UV2.x);
	rest = vec4(CUSTOM0.x - 128.0/255.0, height, CUSTOM0.y - 128.0/255.0, CUSTOM0.z * 255.0);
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

// Project through the thin layers of the carrier without marking the
// opposite face, the weapon, or an arm folded across the same spot.
void imprint(vec4 mark, vec4 plane, inout vec4 closest) {
	if (abs(rest.w - plane.w) < 0.55 && mark.w != 0.0) {
		vec3 delta = rest.xyz - mark.xyz;
		float depth = dot(delta, plane.xyz);
		vec3 offset = delta - plane.xyz * depth;
		float d2 = dot(offset, offset);
		float r2 = mark.w * mark.w;
		// The large rucksack extends well past the back of the carrier.
		float reach = plane.w == 1.0 && plane.z > 0.55 && depth > 0.0 ? 0.29 : 0.105;
		if (abs(depth) < reach && d2 < closest.z * r2) {
			vec3 u = normalize(cross(plane.xyz, abs(plane.y) > 0.9 ? vec3(1,0,0) : vec3(0,1,0)));
			closest = vec4(dot(offset,u)/mark.w, dot(offset,cross(plane.xyz,u))/mark.w, d2/r2, mark.w);
		}
	}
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
	if (scar0.w != 0.0 && -VERTEX.z < 35.0) {
		vec4 hit = vec4(0.,0.,1.,0.);
		imprint(scar0, plane0, hit);
		imprint(scar1, plane1, hit);
		imprint(scar2, plane2, hit);
		imprint(scar3, plane3, hit);
		imprint(scar4, plane4, hit);
		imprint(scar5, plane5, hit);
		if (hit.w != 0.0) {
			// The chipped lip and the weave tear share a centre but react
			// differently to light. Snow and surface water still settle over it.
			vec2 p = hit.xy;
			float lod = max(log2(max(1., -VERTEX.z * 0.45)), 0.);
			float grit = textureLod(weather_map, uv * 4.8, lod + 1.0).a;
			float tooth = textureLod(weather_map, uv * 0.83, lod).a;
			float r = sqrt(hit.z) + (tooth - 0.5) * 0.34 + (grit - 0.5) * 0.17;
			float edge = 1.0 - smoothstep(0.49, 1.0, hit.z);
			float soot = (1.0 - smoothstep(0.04, 0.96, r)) * edge;
			if (hit.w < 0.0) {
				surface *= 1.0 - soot * 0.82;
				rough = mix(rough, 0.95, soot);
				metal *= 1.0 - soot;
			} else {
				float hole = 1.0 - smoothstep(0.10, 0.20, r);
				float lip = 1.0 - smoothstep(0.0, 0.15, abs(r - 0.28));
				if (absorbency < 0.3) {
					float gouge = lip * smoothstep(0.22, 0.67, grit + 0.22 * p.y);
					surface = mix(surface * (1.0 - 0.61 * soot), vec3(0.23,0.225,0.21), gouge);
					metal = mix(metal, 0.73, gouge);
					rough = mix(rough, 0.43, gouge);
					bump -= p * (1.0 - smoothstep(0.23, 0.55, r)) * 1.85;
				} else {
					// Fabric pulls apart along a narrow split. Only a layer
					// against the body wicks a small dark stain into the yarn.
					float slit = abs(p.x + 0.46 * p.y + 0.17 * (tooth - 0.5));
					float torn = slit * 1.64 + abs(p.y) * 0.33;
					hole = max(hole, (1.0 - smoothstep(0.07,0.15,torn)) * edge);
					float fray = (1.0 - smoothstep(0.03,0.14,abs(torn - 0.17))) * edge;
					fray = max(fray,lip*0.45) * smoothstep(0.38,0.68,grit);
					vec3 stain = undersuit ? vec3(0.014,0.002,0.001) : vec3(0.);
					surface = mix(surface, surface * 0.24 + stain, soot);
					surface += vec3(0.097,0.081,0.064) * fray;
					rough = mix(rough, 0.94, soot);
				}
				surface *= 1.0 - 0.96 * hole;
				metal *= 1.0 - hole;
				rough = mix(rough, 0.97, hole);
			}
		}
	}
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
