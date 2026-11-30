extends RefCounted
# Building kit for the mire.
#
# The old swamp was flat-coloured boxes in a green fog: a sheet of tinted
# glass for water, stacked cylinders for trees, a rock slab for a horizon. This
# kit makes the things a swamp is made of: bald cypress with buttressed,
# fluted bases and branches dripping Spanish moss; cypress knees; lily pads;
# black still water with scum drifting on it and the trees standing in their
# own reflections; low mist that pools on the water and moves; a dead sky.
const Build = preload("res://scripts/build.gd")

# ---------------------------------------------------------------- cypress ----

# A bald cypress, as one mesh with two surfaces (bark, moss): a trunk that
# flares into fluted buttresses where it meets the water and narrows up a
# leaning, wandering bole; branches reaching out and sagging at their ends;
# and moss hanging off every branch in long grey-green strands. `h` is its
# height. The bark surface carries no UVs (the material maps in world space);
# the moss does.
static func cypress(sd: int, h: float, bark: Material, moss: Material, leaf: Material, leafy := true) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tm := SurfaceTool.new()
	tm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tl := SurfaceTool.new()
	tl.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the bole's path: a lean and a wander
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(0.01, 0.05)
	var path: Array = []
	var rads: Array = []
	var p := Vector3(0.0, -0.6, 0.0)
	var r_base := h * rng.randf_range(0.03, 0.037)
	var rings := maxi(10, int(h / 0.5))
	var wob := Vector3.ZERO
	var ph := rng.randf() * TAU
	for k in rings + 1:
		var u := float(k) / float(rings)
		path.append(p)
		rads.append(lerpf(r_base, r_base * 0.22, pow(u, 0.7)))
		wob += Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.04
		p += Vector3(0.0, (h * 0.9 + 0.6) / float(rings), 0.0) + lean + wob * 0.12
	const SIDES := 14
	var lobes := rng.randi_range(5, 7)
	var rings_pts: Array = []
	for k in path.size():
		var c: Vector3 = path[k]
		var y := c.y + 0.6
		var flare := 1.0 + 1.5 * exp(-maxf(y, 0.0) / (h * 0.075))       # the swelling at the waterline
		var flute := exp(-maxf(y, 0.0) / (h * 0.11))                     # and the buttresses running up into it
		var ring: Array = []
		for s in SIDES:
			var a := TAU * float(s) / float(SIDES)
			var lobe := pow(maxf(0.0, cos(float(lobes) * a + ph)), 1.5)
			var rr: float = float(rads[k]) * flare * (1.0 + flute * (lobe * 0.9 - 0.25)) * (1.0 + 0.05 * sin(a * 3.0 + float(k) * 0.7))
			ring.append(c + Vector3(cos(a) * rr, 0.0, sin(a) * rr))
		rings_pts.append(ring)
	for k in rings_pts.size() - 1:
		var r0: Array = rings_pts[k]
		var r1: Array = rings_pts[k + 1]
		var c0: Vector3 = path[k]
		var c1: Vector3 = path[k + 1]
		for s in SIDES:
			var a0: Vector3 = r0[s]
			var b0: Vector3 = r0[(s + 1) % SIDES]
			var a1: Vector3 = r1[s]
			var b1: Vector3 = r1[(s + 1) % SIDES]
			_quad(tb, a0, b0, b1, a1, (a0 - c0).normalized(), (b0 - c0).normalized(), (b1 - c1).normalized(), (a1 - c1).normalized())
	var top: Vector3 = path[path.size() - 1]
	var tr: Array = rings_pts[rings_pts.size() - 1]
	for s in SIDES:
		_tri(tb, tr[s], tr[(s + 1) % SIDES], top + Vector3(0.0, 0.2, 0.0), Vector3.UP)
	# limbs out of the upper bole, each with branchlets, sagging at their ends;
	# the crown flat-topped and wide, as an old cypress's is
	var tips: Array = []            # [where, how big a spray]
	var hangs: Array = []           # where moss hangs from
	var nbr := rng.randi_range(8, 12)
	for b in nbr:
		var u := lerpf(0.4, 0.95, (float(b) + rng.randf()) / float(nbr))
		var ki := mini(int(u * float(rings)), rings - 1)
		var root: Vector3 = path[ki]
		var rr0: float = float(rads[ki]) * 0.5
		var yaw := TAU * float(b) / float(nbr) * 2.4 + rng.randf_range(-0.4, 0.4)
		var len := h * rng.randf_range(0.2, 0.32) * (1.2 - u * 0.5)
		var dir := Vector3(cos(yaw), rng.randf_range(0.25, 0.7), sin(yaw)).normalized()
		var pts: Array = [root]
		var q := root
		for j in 5:
			q += dir * (len / 5.0)
			dir = (dir + Vector3(0.0, -0.13, 0.0) + Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18))).normalized()
			pts.append(q)
		_branch(tb, pts, rr0, 0.035)
		tips.append([pts[pts.size() - 1], 1.0])
		for j in range(1, pts.size()):
			hangs.append([pts[j], u])
			if j >= 2 and rng.randf() < 0.75:
				# a branchlet
				var at: Vector3 = pts[j]
				var bd := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 0.5), rng.randf_range(-0.9, 0.9))).normalized()
				var bl := rng.randf_range(0.7, 1.6)
				var mid := at + bd * bl * 0.55
				var end := at + bd * bl + Vector3(0.0, -0.15, 0.0)
				_branch(tb, [at, mid, end], rr0 * 0.35, 0.012)
				tips.append([end, 0.75])
				hangs.append([mid, u])
	# a knot of short limbs at the top, spread flat
	for t in 4:
		var yaw := rng.randf() * TAU
		var e := top + Vector3(cos(yaw) * rng.randf_range(0.6, 1.4), rng.randf_range(0.3, 0.8), sin(yaw) * rng.randf_range(0.6, 1.4))
		_branch(tb, [top - Vector3(0.0, 0.4, 0.0), e], float(rads[rings]) * 0.8, 0.02)
		tips.append([e, 0.9])
	# the foliage: feathery sprays of needles at the ends, fanned out flat
	if leafy:
		for tp in tips:
			var at: Vector3 = tp[0]
			var sz: float = float(tp[1]) * rng.randf_range(1.6, 2.6)
			for c in 3:
				_spray(tl, at + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.2), rng.randf_range(-0.3, 0.3)), sz * rng.randf_range(0.7, 1.0),
					rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
	# the moss: long pale strands off every limb, and a few off the bole
	for hg in hangs:
		if rng.randf() < 0.2:
			continue
		var at: Vector3 = hg[0]
		# never down past head height over the boardwalks: a curtain of it there
		# would hide a man on the planks
		var room := at.y - 5.2
		if room < 0.6:
			continue
		for m in rng.randi_range(2, 4):
			var o := at + Vector3(rng.randf_range(-0.4, 0.4), -0.05, rng.randf_range(-0.4, 0.4))
			_strand(tm, o, minf(rng.randf_range(1.2, 3.6) * (0.7 + 0.5 * float(hg[1])), room), rng.randf_range(0.35, 0.7), rng.randf() * PI)
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	tm.commit(am)
	am.surface_set_material(1, moss)
	if leafy:
		tl.commit(am)
		am.surface_set_material(2, leaf)
	return am

# A spray of needles: a card laid out flat-ish (tilted by `tilt`), turned by
# `yaw`, both faces drawn, its normal up like the canopy it is part of.
static func _spray(t: SurfaceTool, c: Vector3, s: float, yaw: float, tilt: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var p := [c + b * Vector3(-s * 0.5, 0.0, -s * 0.5), c + b * Vector3(s * 0.5, 0.0, -s * 0.5), c + b * Vector3(s * 0.5, 0.0, s * 0.5), c + b * Vector3(-s * 0.5, 0.0, s * 0.5)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
		for i in tri:
			t.set_normal(Vector3.UP)
			t.set_uv(uv[i])
			t.add_vertex(p[i])

# A dead snag: the same bole with no moss, broken off short and splintered,
# a couple of bare limbs.
static func snag(sd: int, h: float, bark: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(0.05, 0.16)
	var pts: Array = []
	var p := Vector3(0.0, -0.5, 0.0)
	for k in 6:
		pts.append(p)
		p += Vector3(0.0, (h + 0.5) / 5.0, 0.0) + lean + Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
	_branch(tb, pts, h * 0.06, h * 0.025)
	var top: Vector3 = pts[pts.size() - 1]
	for s in 5:                                        # the splintered break
		var a := TAU * float(s) / 5.0 + rng.randf()
		_branch(tb, [top - Vector3(0.0, 0.1, 0.0) + Vector3(cos(a), 0.0, sin(a)) * h * 0.02, top + Vector3(cos(a) * 0.05, rng.randf_range(0.2, 0.6), sin(a) * 0.05)], h * 0.012, 0.004)
	for b in rng.randi_range(2, 3):
		var root: Vector3 = pts[rng.randi_range(2, 4)]
		var yaw := rng.randf() * TAU
		var d := Vector3(cos(yaw), rng.randf_range(0.2, 0.8), sin(yaw)).normalized()
		_branch(tb, [root, root + d * h * 0.18, root + d * h * 0.3 + Vector3(0.0, -0.3, 0.0)], h * 0.018, 0.01)
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	return am

# A tapering tube along a polyline (radius r0 at the start, r1 at the end).
static func _branch(t: SurfaceTool, pts: Array, r0: float, r1: float) -> void:
	const SIDES := 6
	var m := pts.size()
	var rings: Array = []
	var ref := Vector3.UP
	for k in m:
		var a: Vector3 = pts[maxi(k - 1, 0)]
		var b: Vector3 = pts[mini(k + 1, m - 1)]
		var d := (b - a).normalized()
		if absf(d.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var x := d.cross(ref).normalized()
		var y := x.cross(d).normalized()
		var r := lerpf(r0, r1, float(k) / float(m - 1))
		var ring: Array = []
		for s in SIDES:
			var ang := TAU * float(s) / float(SIDES)
			ring.append((pts[k] as Vector3) + (x * cos(ang) + y * sin(ang)) * r)
		rings.append(ring)
	for k in m - 1:
		var ra: Array = rings[k]
		var rb: Array = rings[k + 1]
		var ca: Vector3 = pts[k]
		var cb: Vector3 = pts[k + 1]
		for s in SIDES:
			var a0: Vector3 = ra[s]
			var b0: Vector3 = ra[(s + 1) % SIDES]
			var a1: Vector3 = rb[s]
			var b1: Vector3 = rb[(s + 1) % SIDES]
			_quad(t, a0, b0, b1, a1, (a0 - ca).normalized(), (b0 - ca).normalized(), (b1 - cb).normalized(), (a1 - cb).normalized())

# A hanging strand of moss: two crossed cards that narrow and fray toward the
# bottom, both sides drawn, lit from above like the canopy they hang in.
static func _strand(t: SurfaceTool, top: Vector3, len: float, w: float, yaw: float) -> void:
	for k in 2:
		var a := yaw + PI * 0.5 * float(k)
		var d := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var sway := Vector3(cos(a + 1.3), 0.0, sin(a + 1.3)) * len * 0.08
		var p := [top - d, top + d, top + d * 0.35 + Vector3(0.0, -len, 0.0) + sway, top - d * 0.35 + Vector3(0.0, -len, 0.0) + sway]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(0.8, 1), Vector2(0.2, 1)]
		for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
			for i in tri:
				t.set_normal(Vector3.UP)
				t.set_uv(uv[i])
				t.add_vertex(p[i])

# A quad a-b-c-d round a ring (a, b on the lower ring, c over b, d over a),
# as two triangles clockwise seen from outside: Godot's front faces.
static func _quad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	t.set_normal(na); t.add_vertex(a)
	t.set_normal(nb); t.add_vertex(b)
	t.set_normal(nc); t.add_vertex(c)
	t.set_normal(na); t.add_vertex(a)
	t.set_normal(nc); t.add_vertex(c)
	t.set_normal(nd); t.add_vertex(d)

static func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	t.set_normal(n); t.add_vertex(a)
	t.set_normal(n); t.add_vertex(b)
	t.set_normal(n); t.add_vertex(c)

# ------------------------------------------------------------ small things ----

# A lily pad: a flat disc with its notch cut out, mapped for the pad texture.
static func lily_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 14
	var notch := 0.5
	for s in SEG:
		var a0 := notch * 0.5 + (TAU - notch) * float(s) / float(SEG)
		var a1 := notch * 0.5 + (TAU - notch) * float(s + 1) / float(SEG)
		var p0 := Vector3(cos(a0), 0.0, sin(a0)) * 0.5
		var p1 := Vector3(cos(a1), 0.0, sin(a1)) * 0.5
		for v in [[Vector3.ZERO, Vector2(0.5, 0.5)], [p0, Vector2(0.5 + p0.x, 0.5 + p0.z)], [p1, Vector2(0.5 + p1.x, 0.5 + p1.z)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var am := st.commit()
	am.surface_set_material(0, mat)
	return am

# A cattail head on its stalk.
static func cattail_mesh(mat: Material) -> Mesh:
	var cm := CapsuleMesh.new()
	Build.props(cm, {radius = 0.035, height = 0.26, radial_segments = 6, rings = 2, material = mat})
	return cm

# ---------------------------------------------------------------- water ----

const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 deep : source_color = vec3(0.012, 0.02, 0.015);
uniform vec3 murk : source_color = vec3(0.04, 0.05, 0.03);
uniform vec3 scum : source_color = vec3(0.17, 0.21, 0.08);
uniform vec3 weed : source_color = vec3(0.23, 0.32, 0.09);
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { s += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return s;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	// the scum: slow-drifting rafts of it, flecked, and duckweed thick in their hearts
	vec2 drift = vec2(TIME * 0.006, TIME * 0.004);
	float raft = fbm(p * 0.05 + drift + vec2(3.1, 7.7));
	float m = smoothstep(0.5, 0.64, raft);
	float fleck = vnoise(p * 4.0 + drift * 20.0);
	m *= 0.55 + 0.45 * smoothstep(0.3, 0.7, fleck);
	float dw = smoothstep(0.62, 0.72, raft) * smoothstep(0.45, 0.6, vnoise(p * 9.0));
	// ripples: a slow swell and a fine shiver, both stilled where the scum lies
	vec2 q = p * 0.5 + vec2(TIME * 0.04, TIME * 0.025);
	float e = 0.08;
	float h0 = fbm(q); float hx = fbm(q + vec2(e, 0.0)); float hz = fbm(q + vec2(0.0, e));
	vec2 r = p * 2.2 - vec2(TIME * 0.11, TIME * 0.07);
	float g0 = vnoise(r); float gx = vnoise(r + vec2(0.05, 0.0)); float gz = vnoise(r + vec2(0.0, 0.05));
	float still = 1.0 - m * 0.85;
	vec3 n = normalize(vec3(((h0 - hx) * 0.45 + (g0 - gx) * 0.1) * still, 1.0, ((h0 - hz) * 0.45 + (g0 - gz) * 0.1) * still));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float tint = fbm(p * 0.02 + vec2(5.0, 1.0));
	vec3 water = mix(deep, murk, smoothstep(0.35, 0.75, tint));
	ALBEDO = mix(mix(water, scum, m), weed, dw);
	ROUGHNESS = mix(0.09, 0.85, max(m, dw));
	SPECULAR = 0.3;
}
"""

static func water_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = WATER
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

# ----------------------------------------------------------------- mist ----

# Ground mist for a FogVolume: thick on the water and thinning by `top` metres
# over it, broken into banks by a slow 3D noise that drifts with the air.
const MIST := """
shader_type fog;
uniform float density = 0.08;
uniform vec3 albedo : source_color = vec3(0.6, 0.64, 0.55);
uniform float floor_y = 0.3;
uniform float top = 5.0;
float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), u.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), u.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}
void fog() {
	vec3 w = WORLD_POSITION;
	vec3 p = w * vec3(0.05, 0.12, 0.05) + vec3(TIME * 0.018, TIME * 0.004, TIME * 0.011);
	float n = noise3(p) * 0.6 + noise3(p * 2.3 + 4.1) * 0.4;
	float h = clamp(1.0 - (w.y - floor_y) / top, 0.0, 1.0);
	DENSITY = density * h * h * (0.25 + 1.2 * smoothstep(0.35, 0.75, n));
	ALBEDO = albedo;
}
"""

static func mist_material(density: float, top: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = MIST
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("density", density)
	m.set_shader_parameter("top", top)
	return m

# ------------------------------------------------------------------ sky ----

# A dead sky: a low, heavy overcast, its belly lit a sick yellow-green where
# the sun is somewhere behind it, darkening overhead.
const SKY := """
shader_type sky;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float s = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { s += a * vnoise(p); p *= 2.07; a *= 0.5; } return s; }
void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -0.2, 1.0);
	vec3 horizon = vec3(0.36, 0.39, 0.3);
	vec3 zenith = vec3(0.11, 0.13, 0.11);
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.6, up));
	vec2 cp = d.xz / max(d.y + 0.25, 0.08) * 1.4 + vec2(TIME * 0.004, 0.0);
	float c = fbm(cp);
	col = mix(col, col * 0.62, smoothstep(0.4, 0.75, c) * smoothstep(-0.05, 0.25, up));
	vec3 sd = normalize(-LIGHT0_DIRECTION);
	float glow = pow(max(dot(d, sd), 0.0), 6.0);
	col += vec3(0.32, 0.33, 0.16) * glow * (1.0 - smoothstep(0.45, 0.8, c) * 0.6);
	if (d.y < 0.0) { col = mix(col, horizon * 0.7, smoothstep(0.0, -0.2, d.y)); }
	COLOR = col;
}
"""

static func sky_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SKY
	var m := ShaderMaterial.new()
	m.shader = sh
	return m
