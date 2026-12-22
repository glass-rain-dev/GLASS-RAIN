extends SceneTree
# Makes res://models/statue.res, the bronze in the middle of the hospital's
# plaza (hospital.gd): a mother holding her daughter to her and waving to her
# son, who is walking away and waving back. No sculpting program: each figure is
# a distance function (rounded cones and ellipsoids run together, as clay is),
# meshed here with surface nets, which takes a minute, so it is made once and
# kept. No faces: what a modern hospital would put up.
#   Godot --headless --path . --script res://tools/make_statue.gd
# (VOX: the grid in metres, 0.02 by default.)

const MOST := 24000            # triangles kept
var _vox := 0.02

func _init() -> void:
	if OS.get_environment("VOX") != "":
		_vox = float(OS.get_environment("VOX"))
	var t0 := Time.get_ticks_msec()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_net(st, func(p: Vector3) -> float: return _mother(p), AABB(Vector3(-1.45, -0.02, -0.75), Vector3(2.0, 3.35, 1.5)))
	_net(st, func(p: Vector3) -> float: return _girl(p), AABB(Vector3(-1.25, -0.02, -0.35), Vector3(1.05, 1.62, 1.0)))
	_net(st, func(p: Vector3) -> float: return _boy(p), AABB(Vector3(0.95, -0.02, -0.5), Vector3(1.15, 2.0, 1.1)))
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(25.0, 60.0, [])
	# far more triangles than bronze this smooth needs: the first of its LODs
	# under MOST is what is kept, with LODs of its own
	for k in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, k)
		if idx.size() / 3 <= MOST:
			im = _only(im.get_surface_arrays(0), idx)
			im.generate_lods(25.0, 60.0, [])
			break
	var mesh := im.get_mesh()
	print("%d vertices, %d triangles, %d LODs, %d ms" % [mesh.surface_get_array_len(0), mesh.surface_get_array_index_len(0) / 3, im.get_surface_lod_count(0), Time.get_ticks_msec() - t0])
	var err := ResourceSaver.save(mesh, "res://models/statue.res", ResourceSaver.FLAG_COMPRESS)
	print("saved: ", err)
	quit()

# A mesh of just these triangles, and just the vertices they use.
func _only(a: Array, idx: PackedInt32Array) -> ImporterMesh:
	var to := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in idx:
		if not to.has(i):
			to[i] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
		ix.append(to[i])
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, o)
	return im

# ---- the clay ----

static func _u(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25

static func _cut(a: float, b: float, k: float) -> float:      # a less b
	return -_u(-a, b, k)

static func _cap(p: Vector3, a: Vector3, b: Vector3, ra: float, rb: float) -> float:
	var d := b - a
	var t := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
	return p.distance_to(a + d * t) - lerpf(ra, rb, t)

static func _ell(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := p - c
	var k0 := (q / r).length()
	var k1 := (q / (r * r)).length()
	return k0 * (k0 - 1.0) / maxf(k1, 1e-5)

# An open hand on the end of a wrist: `up` the way the fingers go, `side` across it.
static func _hand(p: Vector3, wrist: Vector3, up: Vector3, side: Vector3, s: float, fan := 0.16, thumb := 1.0) -> float:
	var palm := wrist + up * 0.085 * s
	var d := _cap(p, wrist, palm, 0.032 * s, 0.042 * s)
	d = _u(d, _cap(p, palm - side * 0.028 * s, palm + side * 0.028 * s, 0.032 * s, 0.032 * s), 0.03 * s)
	for i in 4:
		var x := (float(i) - 1.5) / 1.5
		var root := palm + side * x * 0.05 * s + up * 0.02 * s
		var tip := root + (up + side * x * fan).normalized() * (0.115 - 0.018 * absf(x - 0.2)) * s
		d = _u(d, _cap(p, root, tip, 0.0205 * s, 0.0155 * s), 0.012 * s)
	var tr := palm + side * 0.045 * s * thumb - up * 0.035 * s
	return _u(d, _cap(p, tr, tr + (side * thumb + up * 0.75).normalized() * 0.085 * s, 0.022 * s, 0.017 * s), 0.02 * s)

# A skirt or a coat's fall: from `top` (a radius each way) to a hem, folds
# opening down it, the hem carried off by a wind.
static func _fall(p: Vector3, y0: float, y1: float, c0: Vector2, c1: Vector2, r0: Vector2, r1: Vector2, folds: int, deep: float, phase: float) -> float:
	var t := clampf((y0 - p.y) / (y0 - y1), 0.0, 1.0)
	var e := t * t * (3.0 - 2.0 * t)
	var c := c0.lerp(c1, t * t)
	var r := r0.lerp(r1, lerpf(t, e, 0.5))
	var q := Vector2(p.x - c.x, p.z - c.y)
	var a := atan2(q.y / r.y, q.x / r.x)
	var f := 1.0 + deep * t * (sin(a * folds + phase + t * 0.9) * 0.65 + sin(a * (folds * 2 - 3) - phase * 2.0) * 0.35)
	var k := (q / r).length()
	var d := (k - f) * minf(r.x, r.y) * 0.82
	var cap := maxf(p.y - y0, y1 - p.y)
	# open under: a thickness of cloth, not a solid
	var inner := (k - f * 0.86) * minf(r.x, r.y) * 0.82
	if p.y < y1 + 0.5:
		d = maxf(d, -maxf(inner, p.y - (y1 + 0.35)))
	return maxf(d, cap)

# ---- the three of them ----

# She stands with her weight on one leg, turned a little to where he is going.
func _mother(p: Vector3) -> float:
	var o := Vector3(-0.42, 0.0, 0.0)
	var q := (p - o).rotated(Vector3.UP, -0.42)       # (her own space: she faces +z)
	# legs and shoes under the hem
	var d := _cap(q, Vector3(-0.1, 0.9, 0.0), Vector3(-0.1, 0.09, 0.01), 0.1, 0.05)
	d = minf(d, _cap(q, Vector3(0.12, 0.9, 0.03), Vector3(0.15, 0.1, 0.1), 0.1, 0.05))
	d = _u(d, _cap(q, Vector3(-0.1, 0.05, -0.03), Vector3(-0.115, 0.035, 0.15), 0.052, 0.04), 0.04)
	d = _u(d, _cap(q, Vector3(0.15, 0.05, 0.06), Vector3(0.185, 0.035, 0.24), 0.052, 0.04), 0.04)
	# the coat, belted, its skirt blown off to one side
	var skirt := _fall(q, 1.80, 0.62, Vector2(0.0, 0.0), Vector2(-0.10, -0.06), Vector2(0.205, 0.165), Vector2(0.50, 0.44), 8, 0.085, 0.6)
	var torso := _cap(q * Vector3(1.0, 1.0, 1.28), Vector3(0.0, 1.80, 0.0), Vector3(-0.01, 2.13, 0.015), 0.19, 0.222)
	torso = _u(torso, _cap(q, Vector3(-0.255, 2.325, -0.01), Vector3(0.255, 2.345, -0.01), 0.088, 0.088), 0.13)
	torso = _u(torso, _ell(q, Vector3(0.0, 2.12, 0.10), Vector3(0.19, 0.14, 0.11)), 0.08)
	var coat := _u(skirt, torso, 0.05)
	var belt := maxf(_cap(q * Vector3(1.0, 1.0, 1.22), Vector3(0.0, 1.70, 0.0), Vector3(0.0, 1.90, 0.0), 0.213, 0.205), absf(q.y - 1.79) - 0.036)
	coat = _u(coat, belt, 0.012)
	coat = _u(coat, _cap(q, Vector3(0.05, 1.79, 0.19), Vector3(0.13, 1.45, 0.25), 0.03, 0.018), 0.015)      # (its end hanging)
	# lapels and collar
	coat = _u(coat, _cap(q, Vector3(-0.13, 2.40, 0.03), Vector3(0.0, 2.02, 0.19), 0.042, 0.022), 0.03)
	coat = _u(coat, _cap(q, Vector3(0.13, 2.41, 0.03), Vector3(0.015, 2.02, 0.19), 0.042, 0.022), 0.03)
	coat = _u(coat, _cap(q, Vector3(-0.12, 2.42, -0.03), Vector3(0.12, 2.43, -0.03), 0.05, 0.05), 0.04)
	d = minf(d, coat)
	# neck and head: turned to him, bent a little
	d = _u(d, _cap(q, Vector3(0.0, 2.35, 0.0), Vector3(0.025, 2.56, 0.03), 0.075, 0.062), 0.05)
	var h := (q - Vector3(0.045, 2.70, 0.045)).rotated(Vector3.UP, -0.62).rotated(Vector3.FORWARD, 0.10)
	var head := _ell(h, Vector3.ZERO, Vector3(0.122, 0.165, 0.142))
	head = _u(head, _ell(h, Vector3(0.0, -0.095, 0.045), Vector3(0.075, 0.075, 0.08)), 0.06)           # jaw
	head = _u(head, _cap(h, Vector3(0.0, 0.035, 0.132), Vector3(0.0, -0.035, 0.158), 0.013, 0.02), 0.022)   # nose
	for s: float in [-1.0, 1.0]:
		head = _cut(head, _ell(h, Vector3(s * 0.052, 0.022, 0.158), Vector3(0.036, 0.024, 0.026)), 0.03)
	d = _u(d, head, 0.03)
	# hair drawn back into a knot, a strand of it loose
	var hair := _ell(h, Vector3(0.0, 0.045, -0.035), Vector3(0.142, 0.158, 0.150))
	hair = _cut(hair, _ell(h, Vector3(0.0, -0.045, 0.16), Vector3(0.118, 0.155, 0.135)), 0.03)
	hair = _u(hair, _ell(h, Vector3(0.0, -0.03, -0.19), Vector3(0.082, 0.078, 0.07)), 0.035)
	hair += 0.0045 * sin(atan2(h.y - 0.04, h.x) * 17.0 + h.z * 30.0)
	d = _u(d, hair, 0.008)
	# the arm that waves: out, and up from the elbow, the sleeve fallen back
	var sh := Vector3(0.285, 2.335, -0.005)
	var el := Vector3(0.60, 2.40, 0.09)
	var wr := Vector3(0.70, 2.84, 0.17)
	d = _u(d, _cap(q, sh, el, 0.092, 0.075), 0.05)
	d = _u(d, _cap(q, el, el.lerp(wr, 0.62), 0.076, 0.066), 0.04)
	d = _u(d, _cap(q, el.lerp(wr, 0.5), wr, 0.044, 0.034), 0.012)
	d = _u(d, _hand(q, wr, Vector3(0.10, 0.98, 0.12).normalized(), Vector3(0.45, -0.06, 0.88).normalized(), 1.42, 0.24, 1.0), 0.02)
	# the arm that holds: down behind the girl's shoulders
	var sh2 := Vector3(-0.28, 2.315, 0.0)
	var el2 := Vector3(-0.47, 1.86, -0.09)
	var wr2 := Vector3(-0.66, 1.42, 0.12)
	d = _u(d, _cap(q, sh2, el2, 0.095, 0.082), 0.05)
	d = _u(d, _cap(q, el2, wr2, 0.082, 0.058), 0.04)
	d = _u(d, _hand(q, wr2, Vector3(-0.22, -0.72, 0.62).normalized(), Vector3(0.72, 0.30, 0.62).normalized(), 1.35, 0.12, 1.0), 0.02)
	return maxf(d, -p.y)

# She has her arms round her mother and her face against her.
func _girl(p: Vector3) -> float:
	var q := (p - Vector3(-0.90, 0.0, 0.20)).rotated(Vector3.UP, -1.25)     # (faces +z: in at her mother)
	var d := _cap(q, Vector3(-0.07, 0.55, 0.0), Vector3(-0.075, 0.07, -0.01), 0.062, 0.04)
	d = minf(d, _cap(q, Vector3(0.07, 0.55, 0.0), Vector3(0.08, 0.09, -0.05), 0.062, 0.04))
	d = _u(d, _cap(q, Vector3(-0.075, 0.045, -0.03), Vector3(-0.085, 0.034, 0.08), 0.044, 0.036), 0.03)
	d = _u(d, _cap(q, Vector3(0.08, 0.075, -0.08), Vector3(0.085, 0.034, 0.03), 0.044, 0.036), 0.03)     # (up on her toes)
	var dress := _fall(q, 0.86, 0.36, Vector2(0.0, 0.0), Vector2(-0.02, -0.05), Vector2(0.125, 0.105), Vector2(0.285, 0.255), 7, 0.10, 1.9)
	var torso := _cap(q * Vector3(1.0, 1.0, 1.2), Vector3(0.0, 0.84, 0.0), Vector3(0.0, 1.00, 0.02), 0.118, 0.125)
	torso = _u(torso, _cap(q, Vector3(-0.12, 1.07, 0.02), Vector3(0.12, 1.07, 0.02), 0.058, 0.058), 0.07)
	d = minf(d, _u(dress, torso, 0.04))
	d = _u(d, _cap(q, Vector3(0.0, 1.06, 0.02), Vector3(0.0, 1.18, 0.05), 0.05, 0.045), 0.03)
	var h := (q - Vector3(0.01, 1.285, 0.075)).rotated(Vector3.UP, 0.75).rotated(Vector3.RIGHT, -0.06)
	var head := _ell(h, Vector3.ZERO, Vector3(0.112, 0.135, 0.125))
	head = _u(head, _ell(h, Vector3(0.0, -0.07, 0.04), Vector3(0.07, 0.06, 0.068)), 0.05)
	head = _u(head, _cap(h, Vector3(0.0, 0.0, 0.122), Vector3(0.0, -0.03, 0.134), 0.01, 0.014), 0.018)
	d = _u(d, head, 0.02)
	var hair := _ell(h, Vector3(0.0, 0.03, -0.025), Vector3(0.130, 0.138, 0.136))
	hair = _cut(hair, _ell(h, Vector3(0.0, -0.05, 0.145), Vector3(0.10, 0.125, 0.115)), 0.025)
	for s: float in [-1.0, 1.0]:                      # two bunches
		hair = _u(hair, _cap(h, Vector3(s * 0.125, -0.01, -0.05), Vector3(s * 0.175, -0.155, -0.055), 0.046, 0.03), 0.02)
	hair += 0.0035 * sin(atan2(h.y, h.x) * 15.0 + h.z * 34.0)
	d = _u(d, hair, 0.008)
	for s: float in [-1.0, 1.0]:
		var sh := Vector3(s * 0.13, 1.065, 0.02)
		var el := Vector3(s * 0.255, 1.045, 0.20)
		var wr := Vector3(s * 0.235, 1.13, 0.42)
		d = _u(d, _cap(q, sh, el, 0.056, 0.045), 0.03)
		d = _u(d, _cap(q, el, wr, 0.045, 0.034), 0.02)
		d = _u(d, _hand(q, wr, Vector3(-s * 0.55, 0.2, 0.8).normalized(), Vector3(0.0, 0.97, -0.2).normalized(), 0.95, 0.12, 1.0), 0.015)
	return maxf(d, -p.y)

# He is on his way, a bag on his back; he has looked round, and put up a hand.
func _boy(p: Vector3) -> float:
	var q := (p - Vector3(1.55, 0.0, 0.05)).rotated(Vector3.UP, -1.15)       # (faces +z: out along the plinth)
	var hip := 0.80
	# a stride: one foot flat before him, the other rolling off its toe
	var kf := Vector3(0.075, 0.44, 0.12)
	var ff := Vector3(0.08, 0.08, 0.20)
	var kb := Vector3(-0.08, 0.43, -0.02)
	var fb := Vector3(-0.085, 0.17, -0.27)
	var d := _cap(q, Vector3(0.07, hip, 0.01), kf, 0.092, 0.07)
	d = _u(d, _cap(q, kf, ff, 0.07, 0.056), 0.02)
	d = minf(d, _cap(q, Vector3(-0.07, hip, 0.0), kb, 0.092, 0.07))
	d = _u(d, _cap(q, kb, fb, 0.07, 0.054), 0.02)
	d = _u(d, _cap(q, Vector3(0.08, 0.05, 0.17), Vector3(0.09, 0.036, 0.33), 0.052, 0.042), 0.03)
	d = _u(d, _cap(q, Vector3(-0.085, 0.13, -0.29), Vector3(-0.09, 0.036, -0.17), 0.05, 0.04), 0.03)
	# his jacket, the body turned back from the hips
	var j := q.rotated(Vector3.UP, -0.55 * smoothstep(0.75, 1.3, q.y))
	var body := _cap(j * Vector3(1.0, 1.0, 1.25), Vector3(0.0, 0.82, 0.0), Vector3(0.0, 1.13, 0.01), 0.155, 0.158)
	body = _u(body, _cap(j, Vector3(-0.155, 1.265, 0.0), Vector3(0.155, 1.265, 0.0), 0.068, 0.068), 0.09)
	body = _u(body, maxf(_cap(j * Vector3(1.0, 1.0, 1.2), Vector3(0.0, 0.7, 0.0), Vector3(0.0, 0.85, 0.0), 0.172, 0.17), absf(q.y - 0.755) - 0.028), 0.012)
	d = _u(d, body, 0.02)
	# the bag
	var bq := j - Vector3(0.0, 1.06, -0.205)
	var e := Vector3(absf(bq.x), absf(bq.y), absf(bq.z)) - Vector3(0.105, 0.135, 0.045)
	var bag := Vector3(maxf(e.x, 0.0), maxf(e.y, 0.0), maxf(e.z, 0.0)).length() + minf(maxf(e.x, maxf(e.y, e.z)), 0.0) - 0.035
	bag = _u(bag, _cap(j, Vector3(-0.09, 1.11, -0.265), Vector3(0.09, 1.11, -0.265), 0.02, 0.02), 0.01)
	d = _u(d, bag, 0.01)
	for s: float in [-1.0, 1.0]:
		d = _u(d, _cap(j, Vector3(s * 0.095, 1.31, -0.06), Vector3(s * 0.10, 1.20, 0.125), 0.022, 0.02), 0.008)
		d = _u(d, _cap(j, Vector3(s * 0.10, 1.20, 0.125), Vector3(s * 0.12, 0.98, 0.09), 0.02, 0.018), 0.008)
	# head: right round over his shoulder, to her
	d = _u(d, _cap(q, Vector3(0.0, 1.27, 0.0), Vector3(0.0, 1.41, 0.02), 0.058, 0.05), 0.04)
	var h := (q - Vector3(0.0, 1.54, 0.025)).rotated(Vector3.UP, 1.55).rotated(Vector3.RIGHT, 0.10)
	var head := _ell(h, Vector3.ZERO, Vector3(0.113, 0.142, 0.128))
	head = _u(head, _ell(h, Vector3(0.0, -0.078, 0.042), Vector3(0.07, 0.062, 0.07)), 0.05)
	head = _u(head, _cap(h, Vector3(0.0, 0.01, 0.122), Vector3(0.0, -0.03, 0.137), 0.011, 0.016), 0.018)
	for s: float in [-1.0, 1.0]:
		head = _u(head, _ell(h, Vector3(s * 0.112, -0.012, -0.005), Vector3(0.018, 0.032, 0.024)), 0.01)
		head = _cut(head, _ell(h, Vector3(s * 0.045, 0.012, 0.137), Vector3(0.03, 0.02, 0.022)), 0.025)
	d = _u(d, head, 0.02)
	var hair := _ell(h, Vector3(0.0, 0.045, -0.02), Vector3(0.127, 0.128, 0.134))
	hair = _cut(hair, _ell(h, Vector3(0.0, -0.07, 0.12), Vector3(0.14, 0.125, 0.125)), 0.02)
	hair += 0.005 * sin(h.x * 85.0 + h.z * 40.0) * sin(h.y * 60.0 + h.z * 55.0)
	d = _u(d, hair, 0.008)
	# the hand he has put up, and the one hooked in the strap
	var js := func(v3: Vector3) -> Vector3: return v3.rotated(Vector3.UP, 0.55)
	var sh: Vector3 = js.call(Vector3(-0.165, 1.265, 0.0))
	var el := sh + Vector3(-0.19, 0.02, 0.02)
	var wr := el + Vector3(-0.045, 0.27, 0.03)
	d = _u(d, _cap(q, sh, el, 0.064, 0.054), 0.03)
	d = _u(d, _cap(q, el, wr, 0.054, 0.042), 0.02)
	d = _u(d, _hand(q, wr, Vector3(-0.08, 0.98, 0.0).normalized(), Vector3(-0.35, 0.0, 0.93).normalized(), 1.1, 0.2, 1.0), 0.015)
	var sh2: Vector3 = js.call(Vector3(0.165, 1.265, 0.0))
	var el2: Vector3 = js.call(Vector3(0.24, 1.03, -0.02))
	var wr2: Vector3 = js.call(Vector3(0.13, 1.14, 0.155))
	d = _u(d, _cap(q, sh2, el2, 0.064, 0.054), 0.03)
	d = _u(d, _cap(q, el2, wr2, 0.054, 0.04), 0.02)
	d = _u(d, _cap(q, wr2, wr2 + Vector3(-0.035, 0.03, 0.01), 0.045, 0.045), 0.02)
	return maxf(d, -p.y)

# ---- meshed ----

# Surface nets: a vertex in every cell the surface passes through, at the mean of
# where it crosses the cell's edges, and a quad for every edge it crosses.
# Blocks of the grid well clear of the surface are never looked at closely.
func _net(st: SurfaceTool, f: Callable, box: AABB) -> void:
	const B := 6
	var n := Vector3i((box.size / _vox).ceil()) + Vector3i.ONE
	n = Vector3i(ceili(float(n.x) / B) * B, ceili(float(n.y) / B) * B, ceili(float(n.z) / B) * B) + Vector3i.ONE
	var val := PackedFloat32Array()
	val.resize(n.x * n.y * n.z)
	val.fill(1.0)
	var o := box.position
	var ix := func(x: int, y: int, z: int) -> int: return x + n.x * (y + n.y * z)
	var near := B * _vox * 0.87 * 1.6 + _vox
	var seen := PackedByteArray()
	seen.resize(val.size())
	var blocks: Array[Vector3i] = []
	for bz in (n.z - 1) / B:
		for by in (n.y - 1) / B:
			for bx in (n.x - 1) / B:
				var c := o + Vector3((bx + 0.5) * B, (by + 0.5) * B, (bz + 0.5) * B) * _vox
				var d: float = f.call(c)
				if absf(d) < near:
					blocks.append(Vector3i(bx, by, bz) * B)
				elif d < 0.0:
					for z in B + 1:
						for y in B + 1:
							for x in B + 1:
								var i: int = ix.call(bx * B + x, by * B + y, bz * B + z)
								if seen[i] == 0:
									val[i] = -1.0
	for b in blocks:
		for z in B + 1:
			for y in B + 1:
				for x in B + 1:
					var g := b + Vector3i(x, y, z)
					var i: int = ix.call(g.x, g.y, g.z)
					if seen[i] == 0:
						seen[i] = 1
						val[i] = f.call(o + Vector3(g) * _vox)
	var at := {}
	var verts: Array[Vector3] = []
	const CORNERS := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	const EDGES := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for b in blocks:
		for z in B:
			for y in B:
				for x in B:
					var g := b + Vector3i(x, y, z)
					var c := PackedFloat32Array()
					var inside := 0
					for k: Vector3i in CORNERS:
						var d := val[ix.call(g.x + k.x, g.y + k.y, g.z + k.z)]
						c.append(d)
						inside += 1 if d < 0.0 else 0
					if inside == 0 or inside == 8:
						continue
					var sum := Vector3.ZERO
					var m := 0
					for e: Array in EDGES:
						var p: float = c[e[0]]
						var q: float = c[e[1]]
						if (p < 0.0) != (q < 0.0):
							sum += Vector3(CORNERS[e[0]]).lerp(Vector3(CORNERS[e[1]]), p / (p - q))
							m += 1
					at[g] = verts.size()
					verts.append(o + (Vector3(g) + sum / m) * _vox)
	var first := {}
	var emit := func(i: int) -> void:
		var p := verts[i]
		if not first.has(i):
			var h := _vox * 0.6
			first[i] = Vector3(f.call(p + Vector3(h, 0, 0)) - f.call(p - Vector3(h, 0, 0)), f.call(p + Vector3(0, h, 0)) - f.call(p - Vector3(0, h, 0)),
				f.call(p + Vector3(0, 0, h)) - f.call(p - Vector3(0, 0, h))).normalized()
		st.set_normal(first[i])
		st.add_vertex(p)
	const AX := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	for g: Vector3i in at:
		for a in 3:
			var e: Vector3i = g + AX[a]
			var p := val[ix.call(g.x, g.y, g.z)]
			var q := val[ix.call(e.x, e.y, e.z)]
			if (p < 0.0) == (q < 0.0):
				continue
			var u: Vector3i = AX[(a + 1) % 3]
			var w: Vector3i = AX[(a + 2) % 3]
			var i0 = at.get(g)
			var i1 = at.get(g - u)
			var i2 = at.get(g - u - w)
			var i3 = at.get(g - w)
			if i0 == null or i1 == null or i2 == null or i3 == null:
				continue
			var quad := [i0, i1, i2, i0, i2, i3] if p < 0.0 else [i0, i2, i1, i0, i3, i2]
			# (clockwise from outside)
			var nrm := (verts[quad[1]] - verts[quad[0]]).cross(verts[quad[2]] - verts[quad[0]])
			var out := Vector3(AX[a]) * (1.0 if p < 0.0 else -1.0)
			if nrm.dot(out) > 0.0:
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for i: int in quad:
				emit.call(i)
	# (each of the nets is its own; one index over all of them)
	print("  %d blocks, %d vertices" % [blocks.size(), verts.size()])
