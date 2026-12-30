shader_type spatial;
// The Stronghold's hill underfoot: autumn grass, the earth it is worn or driven
// to, old setts coming up through it, the stone fallen at the foot of the
// walls, bare rock where it is steep. `plan` (fort_land.gd `_plan`) says which
// is where (r earth, g setts, b fallen stone), `burn` where something has gone off.
#include "causeway.gdshaderinc"
uniform sampler2D plan : filter_linear_mipmap, repeat_disable;
uniform sampler2D burn : filter_linear_mipmap, repeat_disable;
uniform vec4 plan_at;
uniform float dew = 1.0;
varying vec3 world;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// A sett's face at p: how high it stands (0 in the joint), and which way it leans.
vec3 sett(vec2 p, float px, out float own) {
	vec2 q = p / vec2(0.235, 0.165);
	float row = floor(q.y);
	q.x += fract(row * 0.618) + 0.25 * sin(p.y * 0.8);
	vec2 id = vec2(floor(q.x), row);
	own = h21(id);
	vec2 f = fract(q) - 0.5;
	f.x *= 1.0 + 0.18 * (own - 0.5);
	vec2 e = abs(f) * 2.0;
	float edge = max(e.x, e.y);
	float dome = 1.0 - smoothstep(0.55, 0.98, edge);
	float vis = clamp(0.05 / px, 0.0, 1.0);
	return vec3(dome * vis + 0.62 * (1.0 - vis), sign(f) * smoothstep(0.45, 0.95, e) * vis);
}

void fragment() {
	vec2 p = world.xz;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(8.0, 34.0, far);
	float px = max(max(fwidth(p.x), fwidth(p.y)), 1e-5);
	vec3 n = normalize(NORMAL);
	vec4 big = texture(relief, p * 0.0113);
	vec4 mid = texture(relief, p * 0.071 + 0.3);
	vec4 low = texture(relief, p * 0.33 + 0.7);
	vec3 g = texture(grain, p * 0.41).rgb;
	vec3 f = texture(grain, p * 1.7).rgb;
	vec2 uv = (p - plan_at.xy) * plan_at.zw;
	vec2 wob = (low.rg - 0.5) * 1.5 + (mid.rg - 0.5) * 1.6;
	vec3 m = texture(plan, uv + wob * plan_at.zw).rgb;
	float ash = texture(burn, uv + wob * 0.7 * plan_at.zw).r;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	m *= inside;
	ash *= inside;
	float tone = big.a * 0.5 + mid.a * 0.5;
	// the grass: green where it is wet, straw where it is not, lying every way
	float blade = texture(grain, vec2(p.x * 2.9 + p.y * 1.1, p.y * 2.1 - p.x * 0.8)).r;
	float lie = texture(grain, vec2(p.x * 0.7 - p.y * 0.4, p.y * 1.1)).r;
	vec3 turf = mix(vec3(0.036, 0.052, 0.016), vec3(0.128, 0.108, 0.046), smoothstep(0.30, 0.72, tone + (lie - 0.5) * 0.35));
	turf = mix(turf, vec3(0.062, 0.078, 0.022), smoothstep(0.55, 0.75, big.b) * 0.4);
	turf *= mix(0.92, 0.50 + 0.95 * blade, near * 0.8 + 0.2);
	vec2 lean = (low.rg * 2.0 - 1.0) * 0.9 + (texture(relief, p * 1.3).rg * 2.0 - 1.0) * 0.8 * near;
	float rough = 0.94;
	// the earth: clods, and small stones in it
	vec3 mud = mix(vec3(0.046, 0.038, 0.028), vec3(0.122, 0.103, 0.076), g.r * 0.55 + low.a * 0.45);
	float pebble = smoothstep(0.11, 0.22, f.b) * step(0.72, h21(floor(p * 3.1)));
	mud = mix(mud, vec3(0.19, 0.17, 0.14) * (0.7 + 0.5 * f.g), pebble * 0.45 * near);
	float up_mud = 0.35 + 0.65 * (g.r * 0.5 + low.a * 0.5);
	// the setts
	float own;
	vec3 st = sett(p + (mid.rg - 0.5) * 0.3, px, own);
	vec3 stone = mix(vec3(0.105, 0.098, 0.090), vec3(0.225, 0.205, 0.175), own * 0.6 + g.r * 0.4) * (0.72 + 0.42 * f.g);
	stone = mix(vec3(0.036, 0.034, 0.022), stone, smoothstep(0.05, 0.45, st.x));
	// fallen stone, broken small
	vec2 pr = p + (low.rg - 0.5) * 0.8;
	float lump = max(smoothstep(0.03, 0.20, texture(grain, pr * 0.83 + 0.2).b) * step(0.42, texture(relief, pr * 0.29).a), smoothstep(0.03, 0.22, texture(grain, pr * 2.1 + 0.6).b) * 0.7);
	vec3 rub = mix(vec3(0.070, 0.060, 0.046), mix(vec3(0.138, 0.124, 0.100), vec3(0.262, 0.236, 0.190), texture(relief, pr * 0.61).a), lump) * (0.72 + 0.5 * f.g);
	// one over the other by how high each stands
	float w_mud = smoothstep(0.28, 0.62, m.r + (up_mud - 0.6) * 0.5);
	float w_set = smoothstep(0.34, 0.62, m.g + (st.x - 0.62) * 0.55 - (up_mud - 0.6) * 0.45);
	float w_rub = smoothstep(0.35, 0.7, m.b + (lump - 0.6) * 0.5);
	vec3 col = mix(turf, mud, w_mud);
	col = mix(col, stone, w_set);
	col = mix(col, rub, w_rub);
	float green = (1.0 - w_mud) * (1.0 - w_set) * (1.0 - w_rub);
	lean = mix(lean, (low.rg * 2.0 - 1.0) * 1.5 + (texture(relief, p * 0.9).rg * 2.0 - 1.0) * 0.9 * near, w_mud);
	lean = mix(lean, st.yz * 0.8 + (vec2(fract(own * 31.0), fract(own * 57.0)) - 0.5) * 0.3, w_set);
	vec4 r2 = texture(relief, p * 0.8);
	lean = mix(lean, (r2.rg * 2.0 - 1.0) * 1.9, w_rub);
	rough = mix(rough, 0.86, w_set);
	// rock, where it is too steep to hold any of it
	float steep = smoothstep(0.80, 0.66, way.y + (mid.a - 0.5) * 0.22) * step(1.0, abs(world.y) + 1.0);
	vec2 face = vec2(p.x * 0.7 + p.y * 0.7, world.y);
	float bed = texture(grain, vec2(face.x * 0.02, world.y * 0.23 + mid.a * 0.7)).r;
	vec4 crag = texture(relief, face * vec2(0.13, 0.31));
	vec3 rock = mix(vec3(0.105, 0.100, 0.090), vec3(0.265, 0.245, 0.205), bed * 0.6 + crag.a * 0.4) * (0.7 + 0.45 * g.g);
	rock *= 1.0 - 0.5 * (1.0 - smoothstep(0.02, 0.13, crag.b));
	col = mix(col, rock, steep);
	lean = mix(lean, (crag.rg * 2.0 - 1.0) * 1.6, steep);
	// where something has gone off
	float black = clamp(ash * 1.15 - 0.10 * g.r, 0.0, 1.0);
	col = mix(col, vec3(0.013, 0.012, 0.012) * (0.7 + 0.9 * f.g), black * 0.90);
	col = mix(col, vec3(0.105, 0.098, 0.090) * (0.6 + 0.6 * f.r), smoothstep(0.72, 0.95, ash) * 0.45);
	// wet: standing in the ruts and the hollows of what is not grass, dew on what is
	float flat_ = smoothstep(0.93, 0.985, way.y);
	float hollow = texture(relief, p * 0.113 + 0.55).a * 0.62 + (1.0 - up_mud) * 0.38 + (1.0 - st.x) * 0.06 * w_set;
	float line_ = mix(0.655, 0.525, rain);
	float pool = smoothstep(line_, line_ + 0.05, hollow) * flat_ * smoothstep(0.35, 0.7, max(max(m.r, m.g), rain * 0.62)) * (1.0 - steep);
	float damp = clamp(smoothstep(line_ - 0.16, line_ + 0.02, hollow) * 0.6 * flat_ + rain * 0.7, 0.0, 1.0);
	col *= 1.0 - 0.38 * damp;
	rough = mix(rough, 0.55, damp * 0.6);
	col = mix(col, vec3(0.018, 0.016, 0.013), pool * 0.88);
	rough = mix(rough, 0.045, pool);
	lean *= 1.0 - 0.97 * pool;
	if (rain > 0.2) {
		lean += rings(p, rain * 0.8) * 0.10 * pool * near;
	}
	float wet_grass = green * dew * (1.0 - rain) * smoothstep(0.35, 0.65, big.a);
	col = mix(col, col * 1.1 + vec3(0.010, 0.013, 0.016), wet_grass * 0.7);
	rough = mix(rough, 0.72, wet_grass);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.28, 0.6, pool);
	AO = mix(1.0, 0.72 + 0.28 * mix(blade, up_mud, w_mud), near);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = leant(n, VERTEX, p, -lean * (1.0 - smoothstep(22.0, 85.0, far)) * 0.62);
}
