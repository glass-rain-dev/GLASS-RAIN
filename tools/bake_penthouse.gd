extends SceneTree
# The Penthouse's light (scripts/pent_art.gd), worked out once and kept: what
# gets round corners from its lamps, what comes in at the glass off the sky and
# off the streets, how open each place is, and which rooms can be seen from
# where. It builds the place, fills a grid of quarter-metre blocks with what is
# there, and follows light through it on the graphics card.
#   tools/quiet.sh --script res://tools/bake_penthouse.gd
# (TY=1 the typhoon's; RAYS=n, 768 unless set, how many from each half metre.)
# It writes models/pent_light.res or pent_light_gale.res. Run both again
# whenever a wall, a lamp, or anything big in there is moved.
const Art = preload("res://scripts/pent_art.gd")
const Kit = preload("res://scripts/pent_kit.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const AT := Vector3(-52.0, -1.75, -37.0)
const V := Vector3i(416, 54, 296)          # blocks, a quarter of a metre
const C := Vector3i(208, 27, 148)          # places the light is kept at, half a metre
const S := Vector2i(52, 37)                # places it is known what can be seen from, two metres

const COMMON := """
#version 450
const ivec3 V = ivec3(416, 54, 296);
const ivec3 C = ivec3(208, 27, 148);
"""

# What is laid in the bins, a block at a time.
const FILL := """
layout(local_size_x = 32) in;
layout(set = 0, binding = 0, rgba8) uniform image3D vox;
layout(set = 0, binding = 1, rgba16f) uniform image3D emi;
layout(set = 0, binding = 2, std430) readonly buffer B0 { float v[]; };
layout(set = 0, binding = 3, std430) readonly buffer B1 { float t[]; };
layout(set = 0, binding = 4, std430) readonly buffer B2 { float u[]; };
layout(set = 0, binding = 5, std430) readonly buffer B3 { float c[]; };
layout(set = 0, binding = 6, std430) readonly buffer B4 { int ix[]; };
layout(push_constant) uniform P { int mat; int count; int from; int pad; };
vec3 vert(int i) { return vec3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]); }
vec2 uv(int i) { return vec2(t[i * 2], t[i * 2 + 1]); }
void main() {
	int q = from + int(gl_GlobalInvocationID.x);
	if (q >= count) return;
	int a = ix[q * 3], b = ix[q * 3 + 1], d = ix[q * 3 + 2];
	vec3 pa = vert(a), e1 = vert(b) - pa, e2 = vert(d) - pa;
	vec2 ua = uv(a), u1 = uv(b) - ua, u2 = uv(d) - ua;
	int kind = int(u[a * 2] + 0.5);
	float own = u[a * 2 + 1];
	vec4 col = vec4(c[a * 4], c[a * 4 + 1], c[a * 4 + 2], c[a * 4 + 3]);
	vec3 paint = pow(max(col.rgb, vec3(0.0)), vec3(2.2));
	vec3 alb = paint;
	if (mat == 30) {                                    // SOLID
		if (kind == 8 || kind == 9 || kind == 16 || kind == 18 || kind == 22 || kind == 26) alb *= 0.62;
		if (kind == 17) alb = vec3(0.07, 0.045, 0.03);
	} else if (mat == 31) {                             // FLOOR
		if (kind == 4) alb = vec3(0.27);
		if (kind <= 1) alb = vec3(0.03);
	}
	if (mat == 32 && (kind == 0 || kind == 1 || kind == 4)) return;     // (bulbs, shades and candles: the lamps stand for them)
	vec3 in_ = cross(e1, e2);                           // (a hair into what the face is the skin of: a ceiling laid just where two blocks meet)
	in_ = dot(in_, in_) > 1e-12 ? normalize(in_) * 0.03 : vec3(0.0);
	ivec2 n = ivec2(clamp(ceil(vec2(length(e1), length(e2)) / 0.10), vec2(1.0), vec2(1600.0)));
	for (int i = 0; i <= n.x; i++) for (int j = 0; j <= n.y; j++) {
		vec2 w = vec2(i, j) / vec2(n);
		if (w.x + w.y > 1.0001) break;
		vec3 p = pa + e1 * w.x + e2 * w.y + in_;
		ivec3 g = ivec3(floor((p - vec3(-52.0, -1.75, -37.0)) * 4.0));
		if (any(lessThan(g, ivec3(0))) || any(greaterThanEqual(g, V))) continue;
		vec3 glow = vec3(0.0);
		vec2 m = ua + u1 * w.x + u2 * w.y;
		if (mat == 32) {
			if (kind == 2 || kind == 7) {
				float d_ = kind == 2 ? m.y : max(col.a * 10.0 - m.y, 0.0);
				float x = (d_ + 0.03) / (kind == 2 ? 0.42 : 0.95);
				glow = paint * vec3(1.0, 0.56, 0.24) * own / (1.0 + x * x * 0.8 + x * 0.5);
			} else if (kind == 3) glow = paint * own * 0.62;
			else if (kind == 5) glow = paint * own * 0.40;
			else if (kind == 6) glow = vec3(1.0, 0.30, 0.06) * own * 0.35;
		} else if (mat == 30 && kind == 29) glow = paint * vec3(1.0, 0.62, 0.26) * 0.6;
		imageStore(vox, g, vec4(min(alb, vec3(0.92)), 1.0));
		if (dot(glow, vec3(1.0)) > 0.0) imageStore(emi, g, vec4(glow, 1.0));
		else if (mat != 32) imageStore(emi, g, vec4(0.0));
	}
}
"""

# The insides of the walls (nobody looks from in there).
const BLOCKS := """
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0, rgba8) uniform image3D vox;
layout(set = 0, binding = 1, std430) readonly buffer B0 { vec4 box[]; };
layout(push_constant) uniform P { int count; int a; int b; int c; };
void main() {
	ivec3 g = ivec3(gl_GlobalInvocationID);
	if (any(greaterThanEqual(g, V))) return;
	if (imageLoad(vox, g).a > 0.9) return;
	vec4 p = vec4(vec3(-52.0, -1.75, -37.0) + (vec3(g) + 0.5) * 0.25, 1.0);
	for (int i = 0; i < count; i++) {
		vec3 q = abs(vec3(dot(box[i * 4], p), dot(box[i * 4 + 1], p), dot(box[i * 4 + 2], p)));
		if (all(lessThan(q, box[i * 4 + 3].xyz))) { imageStore(vox, g, vec4(0.0, 0.0, 0.0, 0.6)); return; }
	}
}
"""

const MARCH := """
uint rs;
uint pcg() { rs = rs * 747796405u + 2891336453u; uint w = ((rs >> ((rs >> 28u) + 4u)) ^ rs) * 277803737u; return (w >> 22u) ^ w; }
float rnd() { return float(pcg() >> 8u) / 16777216.0; }
vec3 ball() { float z = rnd() * 2.0 - 1.0; float a = rnd() * 6.2831853; float r = sqrt(max(0.0, 1.0 - z * z)); return vec3(r * cos(a), z, r * sin(a)); }
// 0 nothing within `far`, 1 something, 2 out of the place altogether
int march(vec3 o, vec3 d, float far, out ivec3 c, out vec3 n, out float t) {
	c = ivec3(floor(o));
	ivec3 st = ivec3(sign(d));
	vec3 inv = 1.0 / max(abs(d), vec3(1e-6));
	vec3 fr = o - vec3(c);
	vec3 tm = vec3(d.x > 0.0 ? 1.0 - fr.x : fr.x, d.y > 0.0 ? 1.0 - fr.y : fr.y, d.z > 0.0 ? 1.0 - fr.z : fr.z) * inv;
	n = vec3(0.0);
	t = 0.0;
	for (int i = 0; i < 1000; i++) {
		if (tm.x < tm.y && tm.x < tm.z) { t = tm.x; c.x += st.x; tm.x += inv.x; n = vec3(-st.x, 0.0, 0.0); }
		else if (tm.y < tm.z) { t = tm.y; c.y += st.y; tm.y += inv.y; n = vec3(0.0, -st.y, 0.0); }
		else { t = tm.z; c.z += st.z; tm.z += inv.z; n = vec3(0.0, 0.0, -st.z); }
		if (t > far) return 0;
		if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, V))) return 2;
		STEP
		if (texelFetch(vox, c, 0).a > 0.9) return 1;
	}
	return 0;
}
"""

const TRACE := """
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0) uniform sampler3D vox;
layout(set = 0, binding = 1) uniform sampler3D emi;
layout(set = 0, binding = 2, std430) readonly buffer B0 { vec4 lamp[]; };        // where, reach; colour, its room (under 0: it is no light of the engine's); way, cone
layout(set = 0, binding = 3, std430) readonly buffer B1 { vec4 plan[]; };        // each half metre of the floor: its room, how low and how high it goes
layout(set = 0, binding = 4, std430) buffer B2 { vec4 acc[]; };
layout(push_constant) uniform P { ivec4 from; vec4 sun; int lamps; int rays; uint seed; int pad; };
MARCH_

vec3 gives(int i, vec3 p, vec3 n, out vec3 d, out float far) {
	vec4 a = lamp[i * 3], b = lamp[i * 3 + 1], w = lamp[i * 3 + 2];
	d = a.xyz - p;
	far = length(d);
	if (far > a.w) return vec3(0.0);
	d /= max(far, 1e-4);
	float nd = far / a.w;
	nd *= nd; nd *= nd;
	float at = (1.0 - nd) * (1.0 - nd) / max(far, 0.15);
	if (w.w > 0.0) {
		float s = max(dot(-d, w.xyz), w.w);
		at *= 1.0 - pow(max(1e-4, (1.0 - s) / (1.0 - w.w)), 0.8);
	}
	return b.rgb * at * (dot(n, n) > 0.5 ? max(dot(n, d), 0.0) : 1.0);
}

void main() {
	ivec3 g = ivec3(gl_GlobalInvocationID) + from.xyz;
	if (any(greaterThanEqual(g, C))) return;
	int k = (g.z * C.y + g.y) * C.x + g.x;
	rs = uint(k) * 2654435761u + seed * 977u + 1u;
	vec4 room = plan[g.z * C.x + g.x];
	float y = -1.75 + (float(g.y) + 0.5) * 0.5;
	if (room.x > 18.5 || y < room.y || y > room.z) return;
	// where in it there is nothing
	int free_ = 0;
	for (int i = 0; i < 8; i++) if (texelFetch(vox, g * 2 + ivec3(i & 1, (i >> 1) & 1, i >> 2), 0).a < 0.3) free_++;
	if (free_ == 0) return;
	vec3 light = vec3(0.0), way = vec3(0.0);
	float sky = 0.0, street = 0.0, open_ = 0.0;
	vec2 across = vec2(0.0);
	for (int r = 0; r < rays; r++) {
		ivec3 s = g * 2;
		for (int q = 0; q < 12; q++) { s = g * 2 + ivec3(pcg() >> 31, pcg() >> 31, pcg() >> 31); if (texelFetch(vox, s, 0).a < 0.3) break; }
		vec3 o = vec3(s) + vec3(rnd(), rnd(), rnd());
		vec3 d0 = ball(), d = d0;
		vec3 thr = vec3(1.0), L = vec3(0.0);
		float up = 0.0, dn = 0.0;
		for (int b = 0; b < 7; b++) {
			ivec3 c; vec3 n; float t;
			int what = march(o, d, 1e5, c, n, t);
			if (b == 0) open_ += what == 2 ? 1.0 : smoothstep(0.5, 7.0, t);
			if (what != 1) {
				float lum = dot(thr, vec3(0.3, 0.5, 0.2));
				if (d.y > 0.0) up += lum * mix(1.15, 0.6, d.y);
				else dn += lum * smoothstep(0.0, -0.25, d.y);
				break;
			}
			vec3 p = o + d * t + n * 0.04;
			L += thr * texelFetch(emi, c, 0).rgb;
			vec3 a = texelFetch(vox, c, 0).rgb;
			// the lamps: one of them, picked by how much it gives here
			float sum = 0.0; vec3 got = vec3(0.0), gd = vec3(0.0); float gf = 0.0, gw = 0.0;
			vec3 wp = vec3(-52.0, -1.75, -37.0) + p * 0.25;
			for (int i = 0; i < lamps; i++) {
				vec3 dd; float ff;
				vec3 e = gives(i, wp, n, dd, ff);
				float w = e.r + e.g + e.b;
				if (w <= 0.0) continue;
				sum += w;
				if (rnd() * sum < w) { got = e; gd = dd; gf = ff; gw = w; }
			}
			if (sum > 0.0) {
				ivec3 c2; vec3 n2; float t2;
				if (march(p, gd, max(gf * 4.0 - 2.2, 0.0), c2, n2, t2) == 0) L += thr * a * got * (sum / gw);
			}
			// and what light there is off the storm straight
			float ns = dot(n, sun.xyz);
			if (ns > 0.0) {
				ivec3 c2; vec3 n2; float t2;
				if (march(p, sun.xyz, 1e5, c2, n2, t2) == 2) up += dot(thr * a, vec3(0.3, 0.5, 0.2)) * sun.w * ns;
			}
			thr *= a;
			float keep = clamp(max(thr.r, max(thr.g, thr.b)) * 1.6, 0.05, 1.0);
			if (rnd() > keep) break;
			thr /= keep;
			o = p;
			d = normalize(n + ball() * 0.999);
		}
		float l = dot(L, vec3(0.3, 0.5, 0.2));
		light += L;
		way += d0 * l;
		sky += up;
		street += dn;
		across += d0.xz * (up + dn);
	}
	// what lamps throw here straight that the engine will not: other rooms', and those that are no lights of its
	vec3 more = vec3(0.0), mway = vec3(0.0);
	vec3 wp = vec3(-52.0, -1.75, -37.0) + (vec3(g) + 0.5) * 0.5;
	for (int i = 0; i < lamps; i++) {
		if (abs(lamp[i * 3 + 1].w - room.x) < 0.5) continue;
		for (int q = 0; q < 4; q++) {
			vec3 o = wp + (vec3(rnd(), rnd(), rnd()) - 0.5) * 0.44;
			vec3 dd; float ff;
			vec3 e = gives(i, o, vec3(0.0), dd, ff);
			if (e.r + e.g + e.b <= 0.0) continue;
			ivec3 c2; vec3 n2; float t2;
			if (march((o - vec3(-52.0, -1.75, -37.0)) * 4.0, dd, max(ff * 4.0 - 2.2, 0.0), c2, n2, t2) != 0) continue;
			more += e * 0.25 * 0.25;
			mway += dd * dot(e, vec3(0.3, 0.5, 0.2)) * 0.25 * 0.25;
		}
	}
	float N = float(rays);
	acc[k * 3] += vec4(light + more * N, open_);
	acc[k * 3 + 1] += vec4(way + mway * N, N);
	acc[k * 3 + 2] += vec4(sky, street, across);
}
"""

# Kept small: places inside things take after what is round them.
const PACK := """
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0, std430) buffer B0 { vec4 acc[]; };
layout(set = 0, binding = 1, std430) buffer B1 { uint res[]; };
layout(push_constant) uniform P { int pass_; int a; int b; int c; };
int at(ivec3 g) { return (g.z * C.y + g.y) * C.x + g.x; }
uint rgbe(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(60000.0));
	float m = max(max(c.r, c.g), max(c.b, 1.0e-6));
	float e = max(-16.0, floor(log2(m))) + 16.0;
	float s = pow(2.0, e - 24.0);
	if (floor(m / s + 0.5) == 512.0) { s *= 2.0; e += 1.0; }
	uvec3 q = uvec3(floor(c / s + 0.5));
	return q.r | (q.g << 9) | (q.b << 18) | (uint(e) << 27);
}
void main() {
	ivec3 g = ivec3(gl_GlobalInvocationID);
	if (any(greaterThanEqual(g, C))) return;
	int k = at(g);
	if (pass_ < 4) {
		if (acc[k * 3 + 1].w > 0.0) return;
		vec4 s0 = vec4(0.0), s1 = vec4(0.0), s2 = vec4(0.0);
		float n = 0.0;
		for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			ivec3 q = g + ivec3(x, y, z);
			if (any(lessThan(q, ivec3(0))) || any(greaterThanEqual(q, C))) continue;
			int j = at(q);
			float w = acc[j * 3 + 1].w;
			if (w <= 0.0) continue;
			float f = 1.0 / float(x * x + y * y + z * z);
			s0 += acc[j * 3] / w * f; s1 += acc[j * 3 + 1] / w * f; s2 += acc[j * 3 + 2] / w * f; n += f;
		}
		// (set down as a place filled in this round, to be counted from the next)
		if (n > 0.0) { acc[k * 3] = s0 / n; acc[k * 3 + 1] = vec4(s1.xyz / n, -1.0); acc[k * 3 + 2] = s2 / n; }
		return;
	}
	if (pass_ == 4) { if (acc[k * 3 + 1].w < 0.0) acc[k * 3 + 1].w = 1.0; return; }
	float w = max(acc[k * 3 + 1].w, 1e-6);
	vec4 a = acc[k * 3] / w, d = acc[k * 3 + 1] / w, p = acc[k * 3 + 2] / w;
	float l = max(dot(a.rgb, vec3(0.3, 0.5, 0.2)), 1e-6);
	vec3 way = clamp(d.xyz / l, vec3(-1.0), vec3(1.0));
	vec2 ac = clamp(p.zw / max(p.x + p.y, 1e-6), vec2(-1.0), vec2(1.0));
	res[k * 3] = rgbe(a.rgb);
	res[k * 3 + 1] = packUnorm4x8(vec4(way * 0.5 + 0.5, clamp(a.w, 0.0, 1.0)));
	res[k * 3 + 2] = packUnorm4x8(vec4(sqrt(clamp(p.xy, vec2(0.0), vec2(1.0))), ac * 0.5 + 0.5));
}
"""

# Which rooms can be seen from each two metres of the floor.
const LOOK := """
layout(local_size_x = 4, local_size_y = 4) in;
layout(set = 0, binding = 0) uniform sampler3D vox;
layout(set = 0, binding = 1, std430) readonly buffer B0 { vec4 plan[]; };
layout(set = 0, binding = 2, std430) buffer B1 { uint seen[]; };
layout(push_constant) uniform P { uint seed; int a; int b; int c; };
uint found = 0u;
MARCH_
void main() {
	ivec2 g = ivec2(gl_GlobalInvocationID.xy);
	if (g.x >= 52 || g.y >= 37) return;
	rs = uint(g.y * 52 + g.x) * 2654435761u + seed * 7919u + 1u;
	for (int q = 0; q < 1500; q++) {
		vec3 o = vec3((float(g.x) + rnd()) * 8.0, (1.75 + mix(0.5, 5.6, rnd() * rnd())) * 4.0, (float(g.y) + rnd()) * 8.0);
		if (texelFetch(vox, ivec3(o), 0).a > 0.3) continue;
		vec4 r = plan[int(o.z * 0.5) * C.x + int(o.x * 0.5)];
		if (r.x > 18.5) continue;
		found |= 1u << uint(r.x);
		for (int k = 0; k < 6; k++) {
			vec3 d = ball();
			d.y *= 0.45;
			ivec3 c; vec3 n; float t;
			march(o, normalize(d), 1e5, c, n, t);
		}
	}
	atomicOr(seen[g.y * 52 + g.x], found);
}
"""

class Stage extends Node3D:
	var _storm_light: DirectionalLight3D
	var _pent_sky: ShaderMaterial
	var _flood_y := 0.0
	var _flood_rects: Array = []

var _rd: RenderingDevice
var _ty := false

func _shader(src: String) -> RID:
	var s := RDShaderSource.new()
	s.source_compute = COMMON.strip_edges() + "\n" + src
	var spv := _rd.shader_compile_spirv_from_source(s)
	if spv.compile_error_compute != "":
		push_error(spv.compile_error_compute)
	return _rd.shader_create_from_spirv(spv)

func _tex(size: Vector3i, fmt: int) -> RID:
	var f := RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = size.x
	f.height = size.y
	f.depth = size.z
	f.format = fmt
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var t := _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t

func _uni(kind: int, at: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = kind
	u.binding = at
	for i: RID in ids:
		u.add_id(i)
	return u

func _buf(b: PackedByteArray) -> RID:
	if b.is_empty():
		b.resize(16)
	return _rd.storage_buffer_create(b.size(), b)

func _go(pipe: RID, uset: RID, push: PackedByteArray, x: int, y := 1, z := 1) -> void:
	while push.size() % 16 != 0:
		push.append(0)
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, pipe)
	_rd.compute_list_bind_uniform_set(l, uset, 0)
	_rd.compute_list_set_push_constant(l, push, push.size())
	_rd.compute_list_dispatch(l, x, y, z)
	_rd.compute_list_end()
	_rd.submit()
	_rd.sync()

func _initialize() -> void:
	_ty = OS.get_environment("TY") == "1"
	var rays := int(OS.get_environment("RAYS")) if OS.get_environment("RAYS") != "" else 768
	var t0 := Time.get_ticks_msec()
	var stage := Stage.new()
	root.add_child(stage)
	var nav := Node3D.new()
	stage.add_child(nav)
	Kit.watching = true
	var fk := FortKit.new(nav)
	var art := Art.new(stage, nav, fk, _ty)
	art.air()
	art.place()
	art.done()
	Kit.watching = false
	_rd = RenderingServer.create_local_rendering_device()
	print("BAKE built in %d ms, %d lamps" % [Time.get_ticks_msec() - t0, art.lamps.size()])
	var vox := _tex(V, RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	var emi := _tex(V, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	const IMG := RenderingDevice.UNIFORM_TYPE_IMAGE
	const BUF := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	const SMP := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	# what is there
	var fill := _shader(FILL)
	var pf := _rd.compute_pipeline_create(fill)
	var tris := 0
	for round_ in 2:                      # (what glows last, over what it is laid on)
		for bins: Dictionary in Kit.watch:
			for key: Vector3i in bins:
				var b: Kit.Bin = bins[key]
				if not key.x in [Kit.SOLID, Kit.FLOOR, Kit.GLOW, Kit.CLOTH, Kit.LEAF] or b.i.is_empty() or (key.x == Kit.GLOW) != (round_ == 1):
					continue
				var bufs := [_buf(b.v.to_byte_array()), _buf(b.t.to_byte_array()), _buf(b.u.to_byte_array()), _buf(b.c.to_byte_array()), _buf(b.i.to_byte_array())]
				var us := _rd.uniform_set_create([_uni(IMG, 0, [vox]), _uni(IMG, 1, [emi]), _uni(BUF, 2, [bufs[0]]), _uni(BUF, 3, [bufs[1]]), _uni(BUF, 4, [bufs[2]]), _uni(BUF, 5, [bufs[3]]), _uni(BUF, 6, [bufs[4]])], fill, 0)
				var n := b.i.size() / 3
				tris += n
				for from in range(0, n, 32 * 2000):
					_go(pf, us, PackedInt32Array([key.x, n, from, 0]).to_byte_array(), mini(2000, ceili(float(n - from) / 32.0)))
				_rd.free_rid(us)
				for q: RID in bufs:
					_rd.free_rid(q)
	# the insides of the walls
	var boxes := PackedFloat32Array()
	var count := 0
	for bd: Node in [fk.body]:
		for cs: Node in bd.get_children():
			if not cs is CollisionShape3D:
				continue
			var xf: Transform3D = (cs as CollisionShape3D).transform
			var h := Vector3.ZERO
			var sh := (cs as CollisionShape3D).shape
			if sh is BoxShape3D:
				h = (sh as BoxShape3D).size * 0.5
			elif sh is ConvexPolygonShape3D:
				var pts := (sh as ConvexPolygonShape3D).points
				var mid := Vector3.ZERO
				for p in pts:
					mid += p / float(pts.size())
				var bs := Basis(Vector3.UP, -atan2(mid.z, mid.x))
				var lo := Vector3.INF
				var hi := -Vector3.INF
				for p in pts:
					var q := bs.inverse() * p
					lo = lo.min(q)
					hi = hi.max(q)
				xf = xf * Transform3D(bs, bs * ((lo + hi) * 0.5))
				h = (hi - lo) * 0.5
			if minf(h.x, minf(h.y, h.z)) < 0.17 or h.y < 1.0:
				continue
			var inv := xf.affine_inverse()
			for r in 3:
				boxes.append_array([inv.basis.x[r], inv.basis.y[r], inv.basis.z[r], inv.origin[r]])
			boxes.append_array([h.x - 0.06, h.y, h.z - 0.06, 0.0])
			count += 1
	var blocks := _shader(BLOCKS)
	var bb := _buf(boxes.to_byte_array())
	_go(_rd.compute_pipeline_create(blocks), _rd.uniform_set_create([_uni(IMG, 0, [vox]), _uni(BUF, 1, [bb])], blocks, 0), PackedInt32Array([count, 0, 0, 0]).to_byte_array(), V.x / 4, ceili(V.y / 4.0), V.z / 4)
	print("BAKE %dk triangles laid, %d solids (%d ms)" % [tris / 1000, count, Time.get_ticks_msec() - t0])
	# which room each half metre of the floor is
	var plan := PackedFloat32Array()
	for z in C.z:
		for x in C.x:
			var p := Vector2(AT.x + (float(x) + 0.5) * 0.5, AT.z + (float(z) + 0.5) * 0.5)
			var s: Vector2 = Art.tall_at(p)
			plan.append_array([float(Art.room_at(p)) if absf(p.x) < Art.W and absf(p.y) < Art.D else 19.0, s.x, s.y, 0.0])
	var pb := _buf(plan.to_byte_array())
	var lamps := PackedFloat32Array()
	for l: Array in art.lamps:
		var at: Vector3 = l[0]
		var c := (l[1] as Color).srgb_to_linear()
		var e := float(l[2])
		var w: Vector3 = l[5]
		lamps.append_array([at.x, at.y, at.z, float(l[3]), c.r * e, c.g * e, c.b * e, float(Art.room_at(Vector2(at.x, at.z))) if l[4] else -9.0])
		w = w.normalized() if float(l[6]) > 0.0 else Vector3.ZERO
		lamps.append_array([w.x, w.y, w.z, cos(deg_to_rad(float(l[6]))) if float(l[6]) > 0.0 else 0.0])
	var lb := _buf(lamps.to_byte_array())
	var smp := _rd.sampler_create(RDSamplerState.new())
	var acc := PackedByteArray()
	acc.resize(C.x * C.y * C.z * 48)
	var ab := _buf(acc)
	var trace := _shader(TRACE.replace("MARCH_", MARCH.replace("STEP", "")))
	var pt := _rd.compute_pipeline_create(trace)
	var ut := _rd.uniform_set_create([_uni(SMP, 0, [smp, vox]), _uni(SMP, 1, [smp, emi]), _uni(BUF, 2, [lb]), _uni(BUF, 3, [pb]), _uni(BUF, 4, [ab])], trace, 0)
	var sun: Vector3 = art.sun_way()
	var each := 16
	for q in ceili(float(rays) / float(each)):
		for z in range(0, C.z, 40):
			var push := PackedInt32Array([0, 0, z, 0]).to_byte_array()
			push.append_array(PackedFloat32Array([sun.x, sun.y, sun.z, art.SUN_TO_SKY]).to_byte_array())
			push.append_array(PackedInt32Array([art.lamps.size(), each, q * 131 + 7, 0]).to_byte_array())
			_go(pt, ut, push, C.x / 4, ceili(C.y / 4.0), 10)
		if q % 12 == 0:
			print("BAKE light %d of %d (%d ms)" % [q * each, rays, Time.get_ticks_msec() - t0])
	var pack := _shader(PACK)
	var pp := _rd.compute_pipeline_create(pack)
	var out := PackedByteArray()
	out.resize(C.x * C.y * C.z * 12)
	var ob := _buf(out)
	var up := _rd.uniform_set_create([_uni(BUF, 0, [ab]), _uni(BUF, 1, [ob])], pack, 0)
	for q: int in [0, 4, 1, 4, 2, 4, 3, 4, 5]:
		_go(pp, up, PackedInt32Array([q, 0, 0, 0]).to_byte_array(), C.x / 4, ceili(C.y / 4.0), C.z / 4)
	out = _rd.buffer_get_data(ob)
	# what can be seen
	var look := _shader(LOOK.replace("MARCH_", MARCH.replace("STEP", "found |= 1u << min(uint(plan[(c.z >> 1) * C.x + (c.x >> 1)].x + 0.5), 31u);")))
	var sb := PackedByteArray()
	sb.resize(S.x * S.y * 4)
	var see := _buf(sb)
	var ul := _rd.uniform_set_create([_uni(SMP, 0, [smp, vox]), _uni(BUF, 1, [pb]), _uni(BUF, 2, [see])], look, 0)
	var pl := _rd.compute_pipeline_create(look)
	for q in 6:
		_go(pl, ul, PackedInt32Array([q, 0, 0, 0]).to_byte_array(), S.x / 4, ceili(S.y / 4.0))
	var raw := _rd.buffer_get_data(see).to_int32_array()
	var seen := raw.duplicate()
	for z in S.y:
		for x in S.x:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := Vector2i(x, z) + d
				if n.x >= 0 and n.y >= 0 and n.x < S.x and n.y < S.y:
					seen[z * S.x + x] |= raw[n.y * S.x + n.x]
	var ints := out.to_int32_array()
	var parts: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var total := C.x * C.y * C.z
	for k in 3:
		var a := PackedInt32Array()
		a.resize(total)
		for i in total:
			a[i] = ints[i * 3 + k]
		parts[k] = a.to_byte_array()
	var res := Resource.new()
	res.set_meta("lamp_raw", parts[0])
	res.set_meta("way_raw", parts[1])
	res.set_meta("pane_raw", parts[2])
	res.set_meta("seen", seen)
	var path := "res://models/pent_light%s.res" % ("_gale" if _ty else "")
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
	var bits := 0
	var cells := 0
	for q in raw:
		if q != 0:
			cells += 1
			for b in 20:
				bits += (q >> b) & 1
	print("BAKE saved %s (%d), %d ms; from the usual place %.1f rooms of 19 are seen" % [path, err, Time.get_ticks_msec() - t0, float(bits) / maxf(cells, 1)])
	art.let_go()
	_rd.free()
	quit()
