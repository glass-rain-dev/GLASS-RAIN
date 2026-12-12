shader_type spatial;

// The warren is assembled from many overlapping, sometimes oblique walls.
// Lay the bond in world metres so adjacent pieces share their bed joints.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int course : hint_enum("Ashlar", "Brick", "Flags") = 0;
uniform bool rain = false;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

// Orient the courses along the eight principal directions of the warren.
// Blending two projections on the octagon would superimpose two sets of joints.
vec2 plane(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > 0.71) {
		return p.xz;
	}
	if (min(a.x, a.z) > max(a.x, a.z) * 0.4142) {
		return vec2((p.x - sign(n.x * n.z) * p.z) * 0.707107, p.y);
	}
	return vec2(a.x > a.z ? p.z : p.x, p.y);
}

vec3 kiln(vec2 id) {
	vec3 p = fract(id.xyx * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yxz + 19.19);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Recover the surface gradient of the same relief used to colour the joints.
// The merged geometry needs no tangent data. Bound the slope at grazing angles.
vec3 raised_normal(vec3 n, vec3 p, float height) {
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 a = cross(dy, n);
	vec3 b = cross(n, dx);
	float det = dot(dx, a);
	vec3 g = (a * dFdx(height) + b * dFdy(height)) * sign(det) / max(abs(det), 0.0000001);
	return normalize(n - g / max(1.0, length(g) * 0.65));
}

void fragment() {
	bool brick = course == 1;
	bool paving = course == 2;
	vec2 uv = plane(world, normalize(face));
	float footprint = max(length(dFdx(uv)), length(dFdy(uv)));
	float near_detail = 1.0 - smoothstep(0.006, 0.047, footprint);
	vec3 wash = texture(grain, uv * 0.063).rgb;
	vec3 runs = texture(grain, uv * vec2(0.81, 0.066) + 0.45).rgb;
	vec3 rock = texture(grain, uv * 0.644).rgb;
	vec3 grit = texture(grain, uv * 2.47).rgb;
	vec3 fine = texture(grain, uv * 0.208 + (rock.rg - 0.5) * 0.011 + (grit.rg - 0.5) * 0.004).rgb;
	vec2 warp = (rock.rg - 0.5) * 0.012 + (grit.rg - 0.5) * 0.005;
	vec2 q = uv + warp + (fine.rg - 0.5) * (brick ? 0.012 : 0.028);

	// Staggered stretchers with intermittent courses of short headers.
	// Undulating beds and variable head joints keep the older blocks irregular.
	float bed = brick ? 0.169 : (paving ? 0.77 : 0.478);
	float course_y = q.y / bed;
	course_y += (brick ? 0.055 : 0.115) * sin(course_y * 1.62 + 2.1);
	float row = floor(course_y);
	vec3 batch = kiln(vec2(row, 71.0));
	bool header = brick && mod(row, 6.0) == 2.0;
	float span = brick ? (header ? 0.216 : 0.432) : (paving ? 1.06 : 0.83);
	span *= 1.0 + (batch.x - 0.5) * (brick ? 0.025 : 0.32);
	float course_x = q.x / span + 0.5 * mod(row, 2.0) + batch.y * (brick ? 0.08 : 0.55);
	course_x += (brick ? 0.047 : 0.11) * sin(2.31 * course_x + batch.z * 6.28);
	vec2 cell = vec2(course_x, course_y);
	vec3 piece = kiln(floor(cell) + vec2(15.0, 63.0));
	vec2 f = fract(cell);
	vec2 d = min(f, 1.0 - f) * vec2(span, bed);
	float radius = (brick ? 0.013 : 0.027) * (0.55 + piece.z);
	float edge = radius - length(max(vec2(radius) - d, vec2(0.0))) + max(min(d.x, d.y) - radius, 0.0);
	float chip = smoothstep(0.54, 0.85, rock.r + (grit.g - 0.5) * 0.5 + (fine.r - 0.5) * 0.41);
	edge -= chip * (brick ? 0.015 : 0.035);
	float gap = brick ? 0.005 : (paving ? 0.007 : 0.006);
	float bevel = brick ? 0.009 : 0.018;
	float aa = min(footprint * 0.45, bed * 0.16);
	float skin = smoothstep(gap - aa, gap + bevel * 0.6 + aa, edge);
	float lip = smoothstep(gap - 0.002 - aa, gap + bevel + aa, edge);
	float border = 1.0 - smoothstep(gap, gap + bevel * 2.6 + aa, edge);
	float contact = 1.0 - smoothstep(-aa, gap + bevel * 0.95 + aa, edge);
	// A joint narrower than a pixel should lose contrast, not grow wider.
	float visible_joint = 1.0 - smoothstep(0.55 * bevel, 0.44 * bed, footprint);
	contact *= visible_joint;
	skin = mix(1.0, skin, visible_joint);

	// Kiln variation, iron inclusions, chalk bloom and sand in the mortar.
	// Colours here are artist's swatches in sRGB, converted once below.
	vec3 tint;
	if (brick) {
		tint = mix(vec3(0.331, 0.217, 0.178), vec3(0.547, 0.354, 0.263), piece.r);
		tint += vec3(0.018, 0.049, 0.057) * piece.b;
		tint *= header ? 0.86 : 1.0;
	} else {
		tint = mix(vec3(0.387, 0.38, 0.365), vec3(0.57, 0.516, 0.429), piece.g);
		tint += (piece.r - 0.5) * vec3(0.062, 0.07, 0.083);
		if (paving) {
			tint *= vec3(0.79, 0.80, 0.84);
		}
	}
	vec3 mortar = paving ? vec3(0.24, 0.225, 0.20) : vec3(0.386, 0.36, 0.316);
	mortar *= 0.94 + (grit.r - 0.5) * 0.72 + (rock.g - 0.5) * 0.54;
	float aggregate = (grit.g - 0.5) * 0.29 + (rock.g - 0.5) * 0.27;
	float sand = smoothstep(0.73, 0.93, grit.g + (rock.r - 0.5) * 0.29);
	float pore = 1.0 - smoothstep(0.13, 0.32, grit.r + (rock.g - 0.5) * 0.57);
	float fissure = (1.0 - smoothstep(0.002, 0.027 + aa, fine.b)) * smoothstep(0.49, 0.71, rock.r + 0.31 * (fine.g - 0.5));
	float layer = texture(grain, uv * vec2(0.23, 1.73) + rock.rr * 0.022).r;
	float grain_value = 1.0 + (fine.r - 0.5) * 0.43 + (rock.r - 0.5) * 0.35;
	grain_value += aggregate + (layer - 0.5) * (brick ? 0.17 : 0.35);
	tint *= grain_value + 0.105 * border - 0.27 * pore - 0.53 * fissure + 0.17 * sand;
	float lime = smoothstep(0.65, 0.9, 0.5 * wash.g + 0.5 * fine.r + (rock.r - 0.5) * 0.38 + aggregate + border * 0.11);
	tint = mix(tint, vec3(0.655, 0.607, 0.51), lime * (brick ? 0.7 : 0.45));
	vec3 col = mix(mortar, tint, skin);
	col *= 1.0 - contact * (paving ? 0.27 : 0.29) + 0.105 * border * lip * visible_joint;

	// Water follows irregular vertical paths. Rising damp leaves a salt tide
	// above the dark base of the walls. Wet flags in the yard catch the sky.
	float drip = smoothstep(0.47, 0.78, 0.43 * runs.r + 0.57 * wash.r + 0.12 * (runs.g - 0.5));
	float level = world.y + (wash.r - 0.5) * 0.51 + (rock.r - 0.5) * 0.07 + (fine.r - 0.5) * 0.2;
	float tide = (1.0 - smoothstep(0.12, 0.68, level)) * (1.0 - abs(face.y));
	float damp = clamp(drip * 0.74 + tide * 0.89 + (rain ? 0.81 : 0.0), 0.0, 1.0);
	if (paving) {
		damp = smoothstep(0.4, 0.79, wash.r + fine.r * 0.25) * (rain ? 0.5 : 0.54) + (rain ? 0.5 : 0.0);
	}
	col *= mix(vec3(1.0), vec3(0.64, 0.712, 0.70), damp);
	col *= 0.94 + 0.24 * (wash.r - 0.5) - 0.1 * drip;
	col += vec3(0.076, 0.073, 0.057) * smoothstep(0.55, 0.79, grit.r) * tide * (1.0 - tide) * 4.0;
	float relief = lip * visible_joint * (brick ? 0.009 : (paving ? 0.012 : 0.017));
	relief += skin * (piece.b - 0.5) * 0.005 + (fine.r - 0.5) * 0.009 + (rock.r - 0.5) * 0.0045;
	relief += (aggregate * 0.0025 + (layer - 0.5) * 0.0018 - pore * 0.0013 - fissure * 0.003) * near_detail;
	NORMAL = raised_normal(NORMAL, VERTEX, relief);
	ALBEDO = pow(max(col, vec3(0.0)), vec3(2.2));
	ROUGHNESS = clamp((paving ? 0.705 : 0.87) + aggregate * 0.43 + contact * 0.13 - damp * (rain ? 0.53 : 0.31), 0.17, 0.99);
	SPECULAR = mix(0.25, 0.52, damp);
}
