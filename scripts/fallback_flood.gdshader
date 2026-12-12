shader_type spatial;
render_mode cull_disabled;

// The shallow pool at the cave mouth. Sample the same world-space swells
// from both sides of the entrance. No screen copy or reflection viewport.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 wind;
uniform vec4 lamps[5];
uniform vec2 falls[2];
uniform float lightning = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Two displaced fields of expanding rings. Fade a wave before it reaches
// the edge of its cell and before the crests are smaller than a pixel.
float drops(vec2 p, float t) {
	vec3 a = fract(floor(p).xyx * vec3(0.1031, 0.11369, 0.13787));
	a += dot(a, a.yzx + 19.19);
	vec3 seed = fract((a.xxy + a.yzz) * a.zyx);
	float age = fract(t + seed.z);
	float d = length(fract(p) - 0.5 + (seed.xy - 0.5) * 0.36) - 0.29 * age;
	float ring = 1.0 - smoothstep(0.004, 0.026, abs(d));
	return (ring - 0.5 * (1.0 - smoothstep(0.0, 0.03, abs(d + 0.035)))) * (1.0 - age);
}

// Reflect each actual light in the pool. A rough wave stretches its image
// along the line of sight and breaks the streak into moving highlights.
float reflection(vec3 lamp, vec3 ray, vec2 facet, float height) {
	vec3 diff = lamp - at;
	float dist = length(diff);
	vec3 to_lamp = diff / max(dist, 0.001);
	vec3 mirrored = vec3(ray.x, -ray.y, ray.z);
	vec3 err = to_lamp - mirrored;
	vec2 across = normalize(vec2(-ray.z, ray.x) + vec2(0.00001, 0.0));
	float x = dot(across, err.xz) + dot(across, facet) * 0.23;
	float y = err.y + height * 0.48;
	float span = 0.026 + 0.22 / (dist + 1.0);
	float spot = x * x / (span * span) + y * y * 21.0;
	float facing = smoothstep(0.56, 0.97, dot(mirrored, to_lamp));
	return facing * (exp2(-spot * 2.7) + 0.15 * exp2(-spot * 0.23)) / (1.0 + 0.013 * dist * dist);
}

void fragment() {
	vec2 p = at.xz;
	vec3 ray = normalize(at - CAMERA_POSITION_WORLD);
	float exposed = 1.0 - smoothstep(-1.0, 5.0, p.y);
	vec2 sideways = vec2(-wind.y, wind.x);
	vec2 uv = vec2(dot(p, wind), dot(p, sideways));
	float t = TIME;
	vec3 swell = texture(grain, (uv - vec2(t * 1.15, 0.0)) * vec2(0.027, 0.012)).rgb;
	vec3 chop = texture(grain, (uv + vec2(-t * 0.49, t * 0.078)) * vec2(0.096, 0.039)).rgb;
	vec3 ripples = texture(grain, (p - wind * t * 0.23) * 0.146).rgb;
	float pixel = length(fwidth(p));
	float ring = 0.0;
	float near_rain = exposed * (1.0 - smoothstep(0.014, 0.08, pixel));
	if (near_rain > 0.0) {
		vec2 drift = p + (ripples.rg - 0.5) * 0.019 + (chop.rg - 0.5) * 0.028;
		vec2 crosswind = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * drift;
		ring = near_rain * (drops(drift * 2.18, t * 1.58) + drops(crosswind * 3.05, t * 1.93));
	}
	float height = (swell.r - 0.5) * 0.7 + (chop.r - 0.5) + 0.4 * (ripples.r - 0.5);
	vec2 facet = vec2(chop.r + swell.r - 1.0, ripples.r + swell.g - 1.0);
	float relief = (0.012 * height + 0.0012 * ring) * (0.28 + 0.72 * exposed);
	vec3 surface = vec3(p.x, relief, p.y);
	vec3 n = normalize(cross(dFdx(surface), dFdy(surface)));
	if (n.y < 0.0) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(n, -ray), 0.0, 1.0), 3.0);
	float lee = smoothstep(0.39, 0.76, swell.r + 0.48 * (chop.r - 0.5));
	float white = smoothstep(0.66, 0.91, chop.r * 0.57 + ripples.g * 0.43);
	float churn = min(length(p - falls[0]), length(p - falls[1]));
	float froth = 1.0 - smoothstep(0.8, 5.0, churn + height * 4.0);
	float foam = exposed * (0.35 * white * lee + froth * (0.29 + 0.68 * ripples.g));
	float glitter = 0.0;
	for (int i = 0; i < 5; ++i) {
		glitter += reflection(lamps[i].xyz, ray, facet, height) * lamps[i].w;
	}
	glitter *= 0.12 + 1.55 * smoothstep(0.26, 0.75, ripples.r + 0.27 * (chop.g - 0.5));
	vec3 clay = mix(vec3(0.024, 0.028, 0.025), vec3(0.08, 0.065, 0.043), swell.g);
	ALBEDO = mix(clay, vec3(0.39, 0.48, 0.53), foam);
	ROUGHNESS = 0.225 + foam * 0.45;
	SPECULAR = 0.34;
	vec3 cloud = mix(vec3(0.046, 0.080, 0.102), vec3(0.114, 0.194, 0.234), lee);
	float open_sky = mix(0.11, 1.0, exposed) * (0.3 + 0.7 * smoothstep(-0.5, 0.72, -ray.z));
	EMISSION = cloud * lightning * (open_sky * (0.13 + 0.59 * fres) + max(ring, 0.0) * 0.38 + foam * 0.32);
	EMISSION += vec3(1.0, 0.305, 0.052) * glitter * 2.25;
}
