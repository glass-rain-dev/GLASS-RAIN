extends RefCounted
# ---------------------------------------------------------------------------
# The highway over the marsh. main.gd (LEVEL 10) says where it runs and how high
# (CW_RUNS, cw_off, cw_deck, cw_pt); every piece of it is made solid and drawn
# here, the two side by side so the one is never far from the other: the deck
# and its barriers as one open sheet (_faces), everything else through main's
# FortKit (fk), and all of it drawn by causeway_kit.gd. Each piece draws its
# chances from where it stands (_dice), so the typhoon's highway is the same one
# with two of its sags torn through.
# ---------------------------------------------------------------------------
const Main = preload("res://scripts/main.gd")
const Kit = preload("res://scripts/causeway_kit.gd")
const Cars = preload("res://scripts/causeway_cars.gd")
const Build = preload("res://scripts/build.gd")
const C = Kit.CONC
const R = Kit.ROAD
const S = Kit.STEEL
const RUSTED := 2.0

var fk: RefCounted              # main's FortKit: what stops you goes through it
var k: Kit
var cars: Cars
var busy: Array = []            # [where, how far round]: kept clear of the deck's furniture
var keep: Array = []            # [frame, middle, half x, half z]: what stands in the marsh, for what grows there
var posts: Array = []           # [where, how thick]: what breaks the water, round
var blocks: Array = []          # [frame, half x, half z]: and square
var fires: Array = []           # [where, how big, its own chance, how far up its smoke starts]
var lamps: Array = []           # [what, where, which way]: the lamps still lit on the wrecks
var _faces := PackedVector3Array()
var _marks: Array = []          # [how it lies, across, along]: the road's painted arrows

static func _dice(key: int, s: float) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, roundi(s * 4.0)])
	return rng

static func _any(rng: RandomNumberGenerator, lean := 0.4) -> Basis:
	return Basis.from_euler(Vector3(rng.randf_range(-lean, lean), rng.randf() * TAU, rng.randf_range(-lean, lean)))

func highway(nav: Node3D) -> void:
	for run: Array in Main.cw_runs():
		_run(run)
	_piers(6.0, Main.mire_len())
	_banks()
	_furniture()
	_beyond()
	_wrecks()
	_fallen()
	_dressing()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	nav.add_child(body)

# A face of that sheet, its corners counter-clockwise from outside as the kit
# has them, laid the other way about: Godot's fronts are clockwise, and the
# navmesh takes only the front of a face for a floor. (`turned`: they are given
# clockwise.)
func _solid(a: Vector3, b: Vector3, c: Vector3, d: Vector3, turned := false) -> void:
	_faces.append_array([a, b, c, a, c, d] if turned else [a, c, b, a, d, c])

# ---------------------------------------------------------------- the deck ----

# How each face of the section (main.gd CW_SECTION, edge by edge) is laid: how
# far below its top it begins and ends, for the stains, and how open it is.
const SEC_DOWN := [Vector2(0.3, 0.0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0.0, 0.3),
	Vector2(0.3, 1.7), Vector2(0.0, 1.39), Vector2(1.39, 4.59), Vector2(1.39, 0.0), Vector2(0.0, 2.8), Vector2(0.0, 1.39), Vector2(1.39, 4.59), Vector2(1.39, 0.0), Vector2(1.7, 0.3)]
const SEC_OPEN := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.55, 0.74, 0.64, 0.4, 0.32, 0.4, 0.64, 0.74, 0.55]

# One run of deck: ring after ring of its section a metre apart (and at each of
# its rows, where the slab bent), its ends torn ragged where it broke off (each
# point of the last ring set back a different way), and capped.
func _run(run: Array) -> void:
	var L := Main.mire_len()
	var s0 := float(run[0][0])
	var s1 := float(run[run.size() - 1][0])
	var at: Array[float] = []
	for r: Array in run:
		at.append(float(r[0]))
	for q in range(int(ceilf(s0 + 1.0)), int(floorf(s1 - 1.0)) + 1):
		if not at.has(float(q)):
			at.append(float(q))
	at.sort()
	var broke0 := s0 > -1.0               # (inside the map its ends broke off; past it, it runs on into the mist)
	var broke1 := s1 < L + 1.0
	var n := at.size()
	var sec: Array = Main.CW_SECTION
	var npt := sec.size()
	var rings: Array[PackedVector3Array] = []
	for i in n:
		var s := at[i]
		var ring := PackedVector3Array()
		var torn := (i == 0 and broke0) or (i == n - 1 and broke1)
		var into := 1.0 if i == 0 else -1.0
		var rng := _dice(1, s)
		for j in npt:
			var p: Vector2 = sec[j]
			var sj := s
			if torn:
				sj = clampf(s + into * rng.randf_range(-0.1, 0.85) * (1.0 if p.y > -0.05 else 0.7), s0 - 0.2, s1 + 0.2)
			ring.append(Main.mire_pt(sj, Main.cw_off(sj) + p.x, Main.cw_deck(clampf(sj, s0, s1)) + p.y))
		rings.append(ring)
	k.of(0.0)
	k.small = false
	for i in n - 1:
		var sa := at[i]
		var sb := at[i + 1]
		var solid := sb > -2.5 and sa < L + 2.5
		var r0 := rings[i]
		var r1 := rings[i + 1]
		var tear := (i == 0 and broke0) or (i == n - 2 and broke1)
		for j in npt:
			var jj := (j + 1) % npt
			var pa: Vector2 = sec[j]
			var pb: Vector2 = sec[jj]
			if solid:
				_solid(r0[j], r0[jj], r1[jj], r1[j])
			var road := pa.y == 0.0 and pb.y == 0.0
			if tear and (road or j in [9, 13, 17]):
				continue                          # (drawn finer, below)
			if road:
				k.col = Color(0.0, 0.0, 0.0, 1.0)
				k.quad(R, r0[j], r0[jj], r1[jj], r1[j], Vector2(pa.x, sa), Vector2(pb.x, sa), Vector2(pb.x, sb), Vector2(pa.x, sb))
			else:
				k.col = Color(1.0, 1.0, 1.0, SEC_OPEN[j])
				var v: Vector2 = SEC_DOWN[j]
				k.quad(C, r0[j], r0[jj], r1[jj], r1[j], Vector2(sa, v.x), Vector2(sa, v.y), Vector2(sb, v.y), Vector2(sb, v.x))
	var cap := Geometry2D.triangulate_polygon(PackedVector2Array(sec))
	for e in 2:
		var i := 0 if e == 0 else n - 1
		if at[i] > -2.5 and at[i] < L + 2.5:
			for t in range(0, cap.size(), 3):
				_faces.append_array([rings[i][cap[t]], rings[i][cap[t + 1 + e]], rings[i][cap[t + 2 - e]]])
		if (e == 0 and broke0) or (e == 1 and broke1):
			_torn(rings[1] if e == 0 else rings[n - 2], rings[i], at[1] if e == 0 else at[n - 2], at[i], -1.0 if e == 0 else 1.0)
	k.col = Color.WHITE
	for r: Array in run.slice(1, run.size() - 1):
		_crack(float(r[0]))
	_barriers(run, broke0, broke1)

# A broken end: the last metre of it from the ring `a` (at sa) to the ragged
# one `b` (at sb), broken the way `out`. The slab in narrow strips whose edge
# wanders about the solid one, asphalt over concrete, stones in the break and
# the two mats of its steel out of it; the girders under it hollow.
func _torn(a: PackedVector3Array, b: PackedVector3Array, sa: float, sb: float, out: float) -> void:
	var rng := _dice(2, sb)
	var dir := Main.cw_dir(sb) * out
	var top := Main.cw_deck(sb)
	const STEP := 0.35
	var m := int(14.0 / STEP)
	var ups: Array = []            # across the end: [road at a, soffit at a, the lip, under its asphalt, the break's middle, its foot]
	for q in m + 1:
		var x := 7.0 - STEP * float(q)
		var u := float(q) / float(m)
		var edge := 0.0 if q == 0 or q == m else 1.0
		var lip := _over(b, [1, 2, 3, 4, 5, 6, 7, 8], [7.0, 5.0, 3.0, 1.0, -1.0, -3.0, -5.0, -7.0], x) + dir * rng.randf_range(-0.3, 0.06) * edge
		var foot := _over(b, [0, 17, 14, 13, 10, 9], [7.0, 5.6, 1.4, -1.4, -5.6, -7.0], x) + dir * rng.randf_range(-0.34, 0.1) * edge
		var under := lip + Vector3(0.0, -0.07, 0.0) + dir * rng.randf_range(-0.03, 0.09) * edge
		var mid := lip.lerp(foot, 0.6) + dir * rng.randf_range(-0.16, 0.16) * edge
		ups.append([a[1].lerp(a[8], u), a[0].lerp(a[9], u), lip, under, mid, foot, x])
	for q in m:
		var p: Array = ups[q]
		var r: Array = ups[q + 1]
		var x0: float = p[6]
		var x1: float = r[6]
		var flip := out < 0.0
		var lay := func(mat: int, c0: Vector3, c1: Vector3, c2: Vector3, c3: Vector3, u0 := Vector2.ZERO, u1 := Vector2.ZERO, u2 := Vector2.ZERO, u3 := Vector2.ZERO) -> void:
			if flip:
				k.quad(mat, c3, c2, c1, c0, u3, u2, u1, u0)
			else:
				k.quad(mat, c0, c1, c2, c3, u0, u1, u2, u3)
		k.col = Color(0.0, 0.0, 0.0, 1.0)
		lay.call(R, p[0], r[0], r[2], p[2], Vector2(x0, sa), Vector2(x1, sa), Vector2(x1, sb), Vector2(x0, sb))
		k.of(0.0)
		k.col = Color(1.0, 1.0, 1.0, 0.5)
		lay.call(C, r[1], p[1], p[5], r[5], Vector2(sa, x1), Vector2(sa, x0), Vector2(sb, x0), Vector2(sb, x1))
		k.of(10.0)
		k.col = Color(0.27, 0.27, 0.28, 1.0)
		lay.call(S, p[2], r[2], r[3], p[3])
		k.of(3.0, rng.randf())
		k.col = Color(1.0, 0.0, 0.0, 0.95)
		lay.call(C, p[3], r[3], r[4], p[4])
		k.col = Color(1.0, 0.0, 0.0, 0.75)
		lay.call(C, p[4], r[4], r[5], p[5])
	# the girders' ends: hollow where they broke off high, dark inside
	if top > 3.0:
		for g: Array in [[17, 16, 15, 14], [13, 12, 11, 10]]:
			var o := PackedVector3Array()
			for j: int in g:
				o.append(b[j])
			var c := (o[0] + o[1] + o[2] + o[3]) * 0.25
			var x := (o[3] - o[0]).normalized()
			var hole := PackedVector3Array([o[0] + x * 0.3 - Vector3(0.0, 0.16, 0.0), o[1] + x * 0.22 + Vector3(0.0, 0.2, 0.0), o[2] - x * 0.22 + Vector3(0.0, 0.2, 0.0), o[3] - x * 0.3 - Vector3(0.0, 0.16, 0.0)])
			for j in 4:
				hole[j] += dir * rng.randf_range(-0.12, 0.05)
			var deep := PackedVector3Array()
			for j in 4:
				deep.append(hole[j].lerp(c, 0.04) - dir * 3.2)
			for j in 4:
				var jj := (j + 1) % 4
				k.of(3.0, rng.randf())
				k.col = Color(1.0, 0.0, 0.0, 0.85)
				_either(C, o[j], o[jj], hole[jj], hole[j], dir)
				k.of(0.0)
				k.col = Color(1.0, 1.0, 1.0, 0.2)
				_either(C, hole[j], hole[jj], deep[jj], deep[j], c - (hole[j] + hole[jj]) * 0.5)
			k.of(9.0)
			k.col = Color(0.0, 0.0, 0.0, 0.0)
			_either(S, deep[0], deep[1], deep[2], deep[3], dir)
			for q in 9:
				var p := o[1].lerp(o[2], rng.randf_range(0.04, 0.96)) + Vector3(0.0, rng.randf_range(0.04, 0.16), 0.0)
				_bar(p - dir * 0.3, dir, rng.randf_range(0.5, 1.5), rng.randf_range(0.0, 0.5), 0.016, rng)
	# its steel: two mats of it, a hand apart, bent whichever way it went
	for lay_y: float in [-0.09, -0.24]:
		var x := -6.7
		while x < 6.8:
			if rng.randf() < 0.78:
				var u := (7.0 - x) / 14.0
				var p := b[1].lerp(b[8], u) + Vector3(0.0, lay_y, 0.0) - dir * 0.45
				_bar(p, dir, rng.randf_range(0.55, 1.65), rng.randf_range(-0.12, 0.75), 0.011, rng)
			x += rng.randf_range(0.3, 0.48)
	for q in 5:                                   # (and a few of the bars that ran across it, hung off those)
		var x := rng.randf_range(-6.0, 4.6)
		var p := b[1].lerp(b[8], (7.0 - x) / 14.0) + dir * rng.randf_range(0.1, 0.6) + Vector3(0.0, rng.randf_range(-0.4, -0.05), 0.0)
		_bar(p, (Main._cw_right(sb) + Vector3(0.0, rng.randf_range(-0.3, 0.2), 0.0)).normalized(), rng.randf_range(0.7, 1.7), rng.randf_range(0.0, 0.3), 0.01, rng)
	if top > 5.0:
		# pieces of it hanging by their steel
		for q in 4:
			var x := rng.randf_range(-5.8, 5.8)
			var root := b[1].lerp(b[8], (7.0 - x) / 14.0) + Vector3(0.0, -0.18, 0.0)
			var hang := rng.randf_range(0.9, 2.3)
			var c := root + dir * rng.randf_range(0.15, 0.5) + Vector3(0.0, -hang, 0.0)
			var b1 := Basis(Vector3.UP, Main.cw_yaw(sb)) * Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.6)))
			k.lump(Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.6, 1.2), rng.randf_range(0.26, 0.36)), Transform3D(b1, c), rng.randi(), 0.9, rng.randf())
			for j in 3:
				var o := c + b1 * Vector3(rng.randf_range(-0.35, 0.35), 0.15, 0.0)
				k.of(RUSTED)
				k.col = Color(0.6, 0.6, 0.6)
				k.tube(S, PackedVector3Array([root + Vector3(rng.randf_range(-0.3, 0.3), 0.0, 0.0) - dir * 0.2, root + dir * 0.2 + Vector3(rng.randf_range(-0.25, 0.25), -0.12, 0.0), o]), 0.011, -1.0, 4)
	k.col = Color.WHITE

# A face whichever way round it was given, turned to look `out`.
func _either(mat: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	if (c - a).cross(d - b).dot(out) >= 0.0:
		k.quad(mat, a, b, c, d)
	else:
		k.quad(mat, d, c, b, a)

# The point at x across a ring, along the ones of its corners named (each at its own x, falling).
static func _over(ring: PackedVector3Array, ix: Array, xs: Array, x: float) -> Vector3:
	for q in ix.size() - 1:
		if x >= float(xs[q + 1]) - 0.0001:
			return ring[ix[q]].lerp(ring[ix[q + 1]], clampf((float(xs[q]) - x) / (float(xs[q]) - float(xs[q + 1])), 0.0, 1.0))
	return ring[ix[ix.size() - 1]]

# A reinforcing bar out of a break at p: `len` of it along d, bending as it goes, dropping `droop`.
func _bar(p: Vector3, d: Vector3, len: float, droop: float, r: float, rng: RandomNumberGenerator) -> void:
	var was := k.small
	k.small = true
	k.of(RUSTED, rng.randf())
	k.col = Color(0.62, 0.62, 0.62)
	var side := d.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.1:
		side = Vector3.RIGHT
	var pts := PackedVector3Array([p])
	var w := rng.randf_range(-0.35, 0.35)
	for q in 3:
		var u := float(q + 1) / 3.0
		pts.append(p + d * len * u + side * w * len * u * u + Vector3(0.0, -droop * u * u, 0.0))
	k.tube(S, pts, r, -1.0, 4)
	k.small = was

# Lumps about a place on the deck, `n` of them within `far`, the biggest `big` across.
func _strew(s: float, a: float, n: int, far: float, big: float, rng: RandomNumberGenerator) -> void:
	for q in n:
		var u := rng.randf()
		var z := big * lerpf(0.16, 1.0, u * u * u)
		var t := s + rng.randf_range(-far, far)
		if Main.cw_deck(t) < 0.2:
			continue
		k.small = z < 0.3
		k.lump(Vector3(z * rng.randf_range(0.7, 1.25), z * rng.randf_range(0.45, 0.8), z), Transform3D(_any(rng), Main.cw_pt(t, clampf(a + rng.randf_range(-far, far), -6.1, 6.1), z * 0.18)), rng.randi(), 1.0, rng.randf())
	k.small = false

# Where the slab bent at `s`: its top split across, plates of road lifted and
# tipped along the split, dust and stones in it, steel up through it.
func _crack(s: float) -> void:
	var top := Main.cw_deck(s)
	if top < 0.7:
		return
	var rng := _dice(3, s)
	var at := func(a: float, ds: float, h: float) -> Vector3:
		return Main.cw_pt(s + ds, a, h)
	var a := -6.1
	var w0 := rng.randf_range(0.04, 0.16)
	var j0 := 0.0
	while a < 6.1:
		var a1 := minf(a + rng.randf_range(0.35, 0.8), 6.15)
		var w1 := rng.randf_range(0.03, 0.24)
		var j1 := clampf(j0 + rng.randf_range(-0.22, 0.22), -0.4, 0.4)
		k.of(5.0, rng.randf())                       # (the split, full of its own dust)
		k.col = Color(1.0, 1.0, 1.0, 0.18)
		k.quad(C, at.call(a1, j1 - w1, 0.007), at.call(a, j0 - w0, 0.007), at.call(a, j0 + w0, 0.007), at.call(a1, j1 + w1, 0.007))
		for sg: float in [-1.0, 1.0]:
			if rng.randf() < 0.62:
				var m := (a + a1) * 0.5
				var len := rng.randf_range(0.3, 0.75)
				var tip := rng.randf_range(0.05, 0.24)
				var lay := Main.cw_lay(s + (j0 + j1) * 0.5 + sg * (maxf(w0, w1) + len * 0.48), m, rng.randf_range(-0.2, 0.2))
				var xf := lay * Transform3D(Basis(Vector3.RIGHT, sg * tip), Vector3(0.0, len * 0.5 * sin(tip) - 0.012, 0.0))
				k.of(10.0)
				k.col = Color(0.33, 0.33, 0.34)
				k.box(S, Vector3((a1 - a) * rng.randf_range(0.8, 1.02), 0.07, len), xf, 0.012)
		a = a1
		w0 = w1
		j0 = j1
	_strew(s, 0.0, 34, 6.0, 0.42, rng)
	for q in 7:
		_bar(at.call(rng.randf_range(-5.6, 5.6), rng.randf_range(-0.1, 0.1), -0.05), (Vector3.UP + _any(rng, 0.9) * Vector3(0.6, 0.0, 0.0)).normalized(), rng.randf_range(0.25, 0.75), rng.randf_range(0.0, 0.3), 0.011, rng)
	k.col = Color.WHITE

# ------------------------------------------------------------ its barriers ----

# The barrier down the +across edge as it is drawn: main.gd CW_BARRIER with its
# top's corners taken off. Its other edge's is this one turned about.
const BAR := [Vector2(7.0, 0.0), Vector2(7.0, 0.88), Vector2(6.96, 0.92), Vector2(6.76, 0.92), Vector2(6.715, 0.885), Vector2(6.55, 0.32), Vector2(6.38, 0.08), Vector2(6.2, 0.0)]
const BAR_SOFT := [0, 1, 0, 1, 0, 0, 0]
const BAR_DOWN := [Vector2(0.92, 0.04), Vector2(0.04, 0.0), Vector2(0.0, 0.2), Vector2(0.0, 0.05), Vector2(0.05, 0.64), Vector2(0.64, 0.93), Vector2(0.93, 1.13)]

# What went through them: [from, to] down each side, the length of the map.
static func _hits(side: float) -> Array:
	var rng := _dice(4, side * 10.0)
	var out: Array = []
	var s := -30.0 + rng.randf_range(12.0, 40.0)
	while s < Main.mire_len() + 30.0:
		out.append([s, s + rng.randf_range(2.5, 6.0)])
		s += rng.randf_range(30.0, 70.0)
	return out

# The barriers down a run's two edges: wherever the deck stands up off the marsh
# (under 0.9 m they are torn away, so you wade up onto it there), broken where
# something went through them, and short of a broken end.
func _barriers(run: Array, broke0: bool, broke1: bool) -> void:
	var s0 := float(run[0][0]) + (1.3 if broke0 else 0.0)
	var s1 := float(run[run.size() - 1][0]) - (1.3 if broke1 else 0.0)
	for side: float in [1.0, -1.0]:
		var hits := _hits(side)
		var on: Array = []
		var from := -INF
		var s := s0
		while s <= s1 + 0.001:
			var up := Main.cw_deck(s) >= 0.9
			for h: Array in hits:
				if s >= float(h[0]) and s <= float(h[1]):
					up = false
			if up and from == -INF:
				from = s
			elif not up and from != -INF:
				if s - 0.5 - from > 1.5:
					on.append([from, s - 0.5])
				from = -INF
			s += 0.5
		if from != -INF and s1 - from > 1.5:
			on.append([from, s1])
		for iv: Array in on:
			_barrier(iv[0], iv[1], side)

func _row(s: float) -> Array:
	return [Main.mire_pt(s, Main.cw_off(s), Main.cw_deck(s)), Main._cw_right(s), Vector3.UP, s]

func _barrier(sa: float, sb: float, side: float) -> void:
	var L := Main.mire_len()
	var at: Array[float] = [sa]
	for q in range(int(ceilf(sa + 0.3)), int(floorf(sb - 0.3)) + 1):
		at.append(float(q))
	at.append(sb)
	var rows: Array = []
	for s in at:
		rows.append(_row(s))
	# solid as main.gd has it
	var solid: Array = Main.CW_BARRIER
	for i in at.size() - 1:
		for j in solid.size() - 1:
			var p0: Vector2 = solid[j]
			var p1: Vector2 = solid[j + 1]
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			_solid(a[0] + a[1] * side * p0.x + Vector3.UP * p0.y, a[0] + a[1] * side * p1.x + Vector3.UP * p1.y,
				b[0] + b[1] * side * p1.x + Vector3.UP * p1.y, b[0] + b[1] * side * p0.x + Vector3.UP * p0.y, side < 0.0)
	for e in 2:
		var a: Array = rows[0 if e == 0 else rows.size() - 1]
		for j in range(1, solid.size() - 1):
			var on := (e == 0) == (side > 0.0)
			for p: Vector2 in [solid[0], solid[j if on else j + 1], solid[j + 1 if on else j]]:
				_faces.append(a[0] + a[1] * side * p.x + Vector3.UP * p.y)
	# and drawn
	var sec := PackedVector2Array()
	var soft := PackedByteArray()
	var down := PackedVector2Array()
	var m := BAR.size()
	for j in m:
		var q := j if side > 0.0 else m - 1 - j
		var p: Vector2 = BAR[q]
		sec.append(Vector2(p.x * side, p.y))
	for j in m - 1:
		var q := j if side > 0.0 else m - 2 - j
		soft.append(BAR_SOFT[q])
		var d: Vector2 = BAR_DOWN[q]
		down.append(d if side > 0.0 else Vector2(d.y, d.x))
	k.small = false
	k.of(1.0)
	k.col = Color.WHITE
	k.sweep(C, sec, soft, down, rows)
	for e in 2:
		var s := sa if e == 0 else sb
		if s < -1.0 or s > L + 1.0:
			continue
		var out := -1.0 if e == 0 else 1.0
		var rng := _dice(5, s + side * 0.25)
		var row: Array = rows[0 if e == 0 else rows.size() - 1]
		var dir := Main.cw_dir(s) * out
		var pts := PackedVector3Array()
		for p: Vector2 in solid:
			pts.append(row[0] + row[1] * side * p.x + Vector3.UP * p.y)
		if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(dir) < 0.0:
			pts.reverse()
		k.of(3.0, rng.randf())
		k.col = Color(1.0, 0.0, 0.0, 1.0)
		k.face(C, pts)
		# the break itself, all lumps; what fell off it beside it; its steel
		for q in 6:
			var y := rng.randf_range(0.08, 0.84)
			var x := lerpf(6.55, 6.82, y) + rng.randf_range(-0.1, 0.12)
			var z := rng.randf_range(0.2, 0.42) * (1.15 - 0.4 * y)
			k.lump(Vector3(z * 0.8, z, z), Transform3D(_any(rng, 1.0), row[0] + row[1] * side * x + Vector3.UP * y - dir * rng.randf_range(0.0, 0.1)), rng.randi(), 1.0, rng.randf())
		_strew(s + out * 0.9, side * 5.9, 12, 1.3, 0.55, rng)
		for q in 7:
			var y := 0.12 + 0.11 * float(q)
			_bar(row[0] + row[1] * side * (lerpf(6.6, 6.84, y) + rng.randf_range(-0.05, 0.05)) + Vector3.UP * y - dir * 0.1, dir, rng.randf_range(0.3, 0.95), rng.randf_range(-0.15, 0.4), 0.012, rng)
	k.small = true
	_rail(sa + 0.4, sb - 0.4, side)
	# a stud on it every so often, for a headlamp to find
	var s := ceilf(sa / 12.0) * 12.0 + 4.0
	while s < sb:
		var row := _row(s)
		k.of(8.0, 0.0)
		k.col = Color(0.95, 0.5, 0.08) if side > 0.0 else Color(0.85, 0.87, 0.9)
		k.box(S, Vector3(0.03, 0.08, 0.1), Transform3D(Basis(Vector3.UP, Main.cw_yaw(s)), row[0] + row[1] * side * 6.625 + Vector3.UP * 0.62), 0.008)
		s += 12.0
	k.small = false
	k.col = Color.WHITE

# The handrail on it: posts every two metres and a tube along them, whole, bent,
# or gone, a length at a time.
func _rail(sa: float, sb: float, side: float) -> void:
	var x := side * 6.86
	var g := floorf(sa / 8.0)
	while g * 8.0 < sb:
		var rng := _dice(6, g * 8.0 + side * 0.5)
		var fate := rng.randf()
		var push := rng.randf_range(0.12, 0.5)
		var tube := PackedVector3Array()
		var gone := rng.randf_range(0.35, 0.8)
		for q in 5:
			var s := g * 8.0 + 2.0 * float(q)
			if s < sa or s > sb:
				continue
			var row := _row(s)
			var foot: Vector3 = row[0] + row[1] * x + Vector3.UP * 0.9
			var lean := 0.0
			var h := 0.36
			if fate > 0.92:
				h = rng.randf_range(0.05, 0.14)
			elif fate > 0.6:
				lean = push * sin(PI * float(q) / 4.0) * (1.0 if fate < 0.8 else 1.6)
			var top := foot + Vector3.UP * h * (1.0 - 0.35 * lean) + (row[1] as Vector3) * side * lean * h * 1.5
			k.of(1.0, gone)
			k.col = Color(0.5, 0.51, 0.52)
			if q < 4 or s + 0.01 > sb:
				k.beam(S, foot, top, 0.05, 0.085, 0.008, Main.cw_dir(s))
				k.box(S, Vector3(0.15, 0.025, 0.2), Transform3D(Basis(Vector3.UP, Main.cw_yaw(s)), foot + Vector3.UP * 0.02), 0.005)
			if fate < 0.92 and not (fate > 0.72 and fate < 0.8 and q == 2):
				tube.append(top + Vector3.UP * 0.02)
			elif tube.size() > 1:
				k.tube(S, tube, 0.03, -1.0, 6, true)
				tube.clear()
		if tube.size() > 1:
			k.of(1.0, gone)
			k.col = Color(0.5, 0.51, 0.52)
			k.tube(S, tube, 0.03, -1.0, 6, true)
		g += 1.0

# --------------------------------------------------------------- its bents ----

# The bents: two columns on pile caps and a crosshead under the girders where
# the deck still stands on them; where it sagged or fell, the columns snapped
# off, their steel out of the break. Each is cover in the marsh.
func _piers(s: float, to: float) -> void:
	const FOOT := -0.6
	while s < to:
		var top := Main.cw_deck(s)
		var basis := Basis(Vector3.UP, Main.cw_yaw(s))
		var full := top >= 7.0
		var rng := _dice(7, s)
		for side: float in [1.0, -1.0]:
			var c := Main.mire_pt(s, Main.cw_off(s) + side * Main.CW_PIER_AT, 0.0)
			fk.collide_box(Vector3(2.6, 0.95, 2.6), Transform3D(basis, c + Vector3(0.0, FOOT + 0.475, 0.0)))
			k.of(2.0, rng.randf())
			k.col = Color(1.0, 1.0, 1.0, 0.7)
			k.box(C, Vector3(2.6, 0.95, 2.6), Transform3D(basis, c + Vector3(0.0, FOOT + 0.475, 0.0)), 0.07)
			keep.append([Transform3D(basis, c), Vector3.ZERO, 1.5, 1.5])
			var h := top - 2.7 - FOOT
			var snap := rng.randf()
			if not full:
				h = minf(lerpf(1.4, 4.2, snap), top - 1.75 - FOOT) if top >= 0.0 else lerpf(1.6, 5.5, snap)    # (snapped under the sagging deck)
			if h < 0.9:
				continue
			posts.append([c, 0.8])
			fk.collide_cyl(0.8, h, Transform3D(basis, c + Vector3(0.0, FOOT + h * 0.5, 0.0)))
			_column(Transform3D(basis, c + Vector3(0.0, FOOT, 0.0)), h, full, rng)
			if full and rng.randf() < 0.75:
				_downpipe(s, side, c, top, rng)
		if full:
			var mid := Main.mire_pt(s, Main.cw_off(s), top - 2.15)
			fk.collide_box(Vector3(11.0, 1.1, 1.9), Transform3D(basis, mid))
			k.of(2.0, rng.randf())
			k.col = Color(1.0, 1.0, 1.0, 0.66)
			k.box(C, Vector3(11.0, 1.1, 1.9), Transform3D(basis, mid - Vector3(0.0, 0.11, 0.0)), 0.05)
			# the bearings the girders sit on, and the wall across between them
			for x: float in [-4.75, -2.25, 2.25, 4.75]:
				k.of(3.0)
				k.col = Color(1.0, 1.0, 1.0, 0.5)
				k.box(S, Vector3(0.52, 0.09, 0.46), Transform3D(basis, mid + basis * Vector3(x, 0.5, 0.0)), 0.01)
				k.of(2.0, rng.randf())
				k.col = Color(1.0, 1.0, 1.0, 0.5)
				k.box(C, Vector3(0.7, 0.06, 0.66), Transform3D(basis, mid + basis * Vector3(x, 0.46, 0.0)), 0.01)
			k.of(2.0, rng.randf())
			k.col = Color(1.0, 1.0, 1.0, 0.34)
			k.box(C, Vector3(3.6, 1.0, 0.35), Transform3D(basis, mid + Vector3(0.0, 1.2, 0.0)), 0.03)
		s += Main.CW_PIERS
	k.col = Color.WHITE

# A column standing `h` up from xf; whole, or broken off ragged with its bars
# and a hoop or two of its steel standing out of it.
func _column(xf: Transform3D, h: float, full: bool, rng: RandomNumberGenerator) -> void:
	k.of(4.0, rng.randf())
	k.col = Color(1.0, 1.0, 1.0, 0.86)
	if full:
		k.turned(C, PackedVector2Array([Vector2(0.8, 0.0), Vector2(0.8, h * 0.5), Vector2(0.8, h - 0.08)]), xf, 28)
		return
	const N := 26
	var top := PackedFloat32Array()
	var ph := rng.randf() * TAU
	for q in N:
		var a := TAU * float(q) / float(N)
		top.append(h - 0.42 * absf(sin(a * 1.5 + ph)) - rng.randf_range(0.0, 0.22))
	var c := xf * Vector3(0.0, h - 0.3, 0.0)
	for q in N:
		var a0 := TAU * float(q) / float(N)
		var a1 := TAU * float(q + 1) / float(N)
		var h0 := top[q]
		var h1 := top[(q + 1) % N]
		var n0 := xf.basis * Vector3(cos(a0), 0.0, sin(a0))
		var n1 := xf.basis * Vector3(cos(a1), 0.0, sin(a1))
		k.of(4.0, 0.3)
		k.col = Color(1.0, 1.0, 1.0, 0.9)
		var f0 := xf.origin + n0 * 0.8
		var f1 := xf.origin + n1 * 0.8
		k.quad_n(C, f1, f0, f0 + Vector3.UP * h0, f1 + Vector3.UP * h1, n1, n0, n0, n1, Vector2(a1 * 0.8, h), Vector2(a0 * 0.8, h), Vector2(a0 * 0.8, h - h0), Vector2(a1 * 0.8, h - h1))
		k.of(3.0, rng.randf())
		k.col = Color(1.0, 0.0, 0.0, 1.0)
		var i0 := xf.origin + n0 * 0.45 + Vector3.UP * (h0 + 0.1 * sin(a0 * 5.0 + ph))
		var i1 := xf.origin + n1 * 0.45 + Vector3.UP * (h1 + 0.1 * sin(a1 * 5.0 + ph))
		k.quad(C, f1 + Vector3.UP * h1, f0 + Vector3.UP * h0, i0, i1)
		k.tri(C, i1, i0, c)
	for q in 5:
		var a := rng.randf() * TAU
		var z := rng.randf_range(0.25, 0.6)
		k.lump(Vector3(z, z * 0.7, z), Transform3D(_any(rng, 0.8), xf * Vector3(cos(a) * 0.38, h - 0.22, sin(a) * 0.38)), rng.randi(), 1.0, rng.randf())
	for q in 14:
		if rng.randf() < 0.2:
			continue
		var a := TAU * (float(q) + rng.randf() * 0.3) / 14.0
		var out := xf.basis * Vector3(cos(a), 0.0, sin(a))
		_bar(xf * Vector3(cos(a) * 0.69, top[int(float(q) / 14.0 * float(N))] - 0.1, sin(a) * 0.69), (Vector3.UP + out * rng.randf_range(-0.3, 0.7)).normalized(), rng.randf_range(0.35, 1.5), rng.randf_range(-0.05, 0.5), 0.016, rng)
	k.small = true
	k.of(RUSTED)
	k.col = Color(0.62, 0.62, 0.62)
	for q in 2:
		var ring := PackedVector3Array()
		var b := xf * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))), Vector3(0.0, h + 0.08 + 0.2 * float(q), 0.0))
		for j in 13:
			var a := TAU * float(j) / 14.0
			ring.append(b * Vector3(cos(a) * 0.71, 0.0, sin(a) * 0.71))
		k.tube(S, ring, 0.009, -1.0, 4)
	k.small = false
	k.col = Color.WHITE

# The pipe that brings the road's water down a column, broken off over the marsh.
func _downpipe(s: float, side: float, c: Vector3, top: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, Main.cw_yaw(s))
	var face := b * Vector3(side, 0.0, 0.0)
	var foot := rng.randf_range(0.9, 3.4)
	k.of(1.0, rng.randf_range(0.5, 0.95))
	k.col = Color(0.36, 0.37, 0.38, 0.8)
	var at := c + face * 0.93
	k.tube(S, PackedVector3Array([Main.mire_pt(s, Main.cw_off(s) + side * 6.05, top - 0.28), Main.mire_pt(s, Main.cw_off(s) + side * 6.05, top - 1.05),
		Vector3(at.x, top - 1.5, at.z) + face * 0.55, Vector3(at.x, top - 1.9, at.z) + face * 0.45, Vector3(at.x, top - 2.95, at.z) + face * 0.45, Vector3(at.x, top - 3.3, at.z), Vector3(at.x, foot, at.z)]), 0.085, -1.0, 9)
	k.small = true
	var y := top - 3.6
	while y > foot:
		k.box(S, Vector3(0.24, 0.06, 0.14), Transform3D(b, Vector3(at.x, y, at.z) - face * 0.05), 0.01)
		y -= 1.7
	k.small = false

# ------------------------------------------------- what the low spans lie on ----

# What came down with the low spans, packed under them: solid from the mud to
# the slab's underside, edge to edge, wherever the deck is lower than 4.6 m
# (lower, a man would walk in under it and wedge, standing taller than the gap;
# where it is only knee high over the mud, his feet went in under its edge), and
# a step out from each edge at its foot; seen as a bank of what broke: lumps,
# plates of the slab with the road still on them, steel.
func _banks() -> void:
	for run: Array in Main.cw_runs():
		var s := float(run[0][0])
		var s1 := float(run[run.size() - 1][0])
		while s < s1 - 0.01:
			var e := minf(s + 0.5, s1)
			var lo := minf(Main.cw_deck(s), Main.cw_deck(e))
			if lo > 0.4 and lo < 4.6:
				var h := lo - 0.3 + 0.6
				var m := (s + e) * 0.5
				var b := Basis(Vector3.UP, Main.mire_yaw(m))
				fk.collide_box(Vector3(13.98, h, e - s + 0.06), Transform3D(b, Main.mire_pt(m, Main.cw_off(m), -0.6 + h * 0.5)))
				var w := minf(2.0, s1 - s)
				if is_equal_approx(fmod(absf(s) * 2.0, 4.0), 0.0) and minf(lo, Main.cw_deck(s + w)) > 1.35:
					_foot(s + w * 0.5, w * 0.5 + 0.03, minf(1.55, minf(lo, Main.cw_deck(s + w)) - 0.3))
				blocks.append([Transform3D(b, Main.mire_pt(m, Main.cw_off(m), 0.0)), 7.5 if lo > 1.62 else 7.0, 0.3])
				_bank(m, lo)
			s = e
	k.small = false
	k.col = Color.WHITE

# What of it lies out past the deck's edge is solid as a slope, too steep to
# stand on (level, it was a shelf under the deck that the tall men, ducking
# along it, would have wedged on).
func _foot(s: float, hl: float, top: float) -> void:
	var lay := Transform3D(Basis(Vector3.UP, Main.mire_yaw(s)), Main.mire_pt(s, Main.cw_off(s)))
	for side: float in [1.0, -1.0]:
		var pts := PackedVector3Array()
		for z: float in [-hl, hl]:
			for p: Vector2 in [Vector2(6.9, -0.6), Vector2(6.9, top), Vector2(7.72, 0.3), Vector2(7.72, -0.6)]:
				pts.append(Vector3(p.x * side, p.y, z))
		var hull := ConvexPolygonShape3D.new()
		hull.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = hull
		cs.transform = lay
		fk.body.add_child(cs)

func _bank(s: float, lo: float) -> void:
	var rng := _dice(8, s)
	var room := lo - 0.34                       # (up to the slab's underside)
	for side: float in [1.0, -1.0]:
		var n := 3 + int(room * 2.6)
		for q in n:
			var u := (float(q) + rng.randf()) / float(n)
			var y := lerpf(-0.1, room, pow(u, 1.15))
			var out := lerpf(7.75 if lo > 1.62 else 7.15, 6.3, pow(u, 0.7)) + rng.randf_range(-0.35, 0.2)
			var z := lerpf(1.25, 0.42, u) * rng.randf_range(0.55, 1.15) * clampf(room * 0.75, 0.35, 1.0)
			k.small = z < 0.28
			var open := lerpf(0.95, 0.5, u * u)
			k.lump(Vector3(z * rng.randf_range(0.8, 1.35), minf(z * rng.randf_range(0.55, 0.95), room), z * rng.randf_range(0.8, 1.2)),
				Transform3D(_any(rng, 0.6), Main.mire_pt(s + rng.randf_range(-0.3, 0.3), Main.cw_off(s) + side * out, y)), rng.randi(), open, rng.randf())
		if lo > 1.5 and rng.randf() < 0.17:
			# a plate of the slab stood against it, the road still on its face
			var w := rng.randf_range(1.2, 2.3)
			var h := rng.randf_range(0.8, 1.0) * minf(room, 2.4)
			var tilt := rng.randf_range(0.5, 0.95)
			var xf := Transform3D(Basis(Vector3.UP, Main.mire_yaw(s) + (0.0 if side > 0.0 else PI) + rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, -tilt - 0.35) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)),
				Main.mire_pt(s, Main.cw_off(s) + side * 7.35, h * 0.42))
			_plate(xf, Vector3(h * 1.15, 0.27, w), rng)
		if rng.randf() < 0.3:
			_bar(Main.mire_pt(s, Main.cw_off(s) + side * 6.9, room * rng.randf_range(0.2, 0.9)), (Main._cw_right(s) * side + Vector3(0.0, rng.randf_range(-0.3, 0.9), 0.0)).normalized(), rng.randf_range(0.6, 1.6), rng.randf_range(0.0, 0.8), 0.013, rng)

# A piece of the slab lying at xf, `size` (x and z its breadth, y its thickness):
# four or five ragged sides, road on its top, its steel out of its edges.
func _plate(xf: Transform3D, size: Vector3, rng: RandomNumberGenerator) -> void:
	var n := rng.randi_range(5, 7)
	var up := PackedVector3Array()
	var dn := PackedVector3Array()
	var ph := rng.randf() * TAU
	for q in n:
		var a := ph + TAU * (float(q) + rng.randf_range(-0.22, 0.22)) / float(n)
		var p := Vector2(cos(a), sin(a))
		p /= maxf(maxf(absf(p.x), absf(p.y)), 0.75)
		up.append(xf * Vector3(p.x * size.x * 0.5, size.y * 0.5, p.y * size.z * 0.5))
		p *= rng.randf_range(0.84, 1.04)
		dn.append(xf * Vector3(p.x * size.x * 0.5, -size.y * 0.5, p.y * size.z * 0.5))
	var c := xf * Vector3(0.0, size.y * 0.5, 0.0)
	var f := xf * Vector3(0.0, -size.y * 0.5, 0.0)
	k.small = false
	var road := rng.randf() < 0.7
	var at := Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(0.0, 90.0))
	for q in n:
		var j := (q + 1) % n
		if road:
			k.col = Color(0.0, 0.0, 0.0, 0.95)
			var uv := func(p: Vector3) -> Vector2:
				var l := xf.affine_inverse() * p
				return at + Vector2(l.x, l.z)
			k.tri(R, c, up[j], up[q], uv.call(c), uv.call(up[j]), uv.call(up[q]))
		else:
			k.of(3.0, 0.4)
			k.col = Color(0.1, 0.0, 0.0, 0.95)
			k.tri(C, c, up[j], up[q])
		k.of(3.0, rng.randf())
		k.col = Color(0.15, 0.0, 0.0, 0.7)
		k.tri(C, f, dn[q], dn[j])
		k.col = Color(1.0, 0.0, 0.0, 0.95)
		k.quad(C, dn[j], dn[q], up[q], up[j])
		if rng.randf() < 0.75:
			for t in 3:
				var u := (float(t) + rng.randf()) / 3.0
				var p := up[q].lerp(up[j], u).lerp(dn[q].lerp(dn[j], u), rng.randf_range(0.3, 0.75))
				_bar(p, (p - (c + f) * 0.5).normalized(), rng.randf_range(0.15, 0.7), rng.randf_range(-0.1, 0.3), 0.011, rng)
	k.col = Color.WHITE

# ------------------------------------------------------ what stands on it ----

func _clear(p: Vector3, r: float) -> bool:
	for e: Array in busy:
		if p.distance_to(e[0]) < float(e[1]) + r:
			return false
	return true

# The median's barriers in lengths (some knocked askew, gaps between), the lamp
# standards dead on it (some bent over, some snapped), the sign gantries.
func _furniture() -> void:
	var L := Main.mire_len()
	var rng := _dice(9, 0.0)
	var s := -1.0
	while s < L + 1.0:
		for g in rng.randi_range(2, 4):
			var m := s + 1.95
			var there := rng.randf() > 0.12
			var knock := rng.randf() < 0.22
			var off := rng.randf_range(-0.7, 0.7)
			var turn := rng.randf_range(-0.45, 0.45)
			if there and m + 1.95 < L + 1.0 and Main.cw_deck(s) >= 7.5 and Main.cw_deck(s + 3.9) >= 7.5 and _clear(Main.cw_pt(m), 2.0):
				_median(Main.cw_lay(m, off if knock else 0.0, turn if knock else 0.0), m)
			s += 3.95
		s += rng.randf_range(2.6, 4.5)
	rng = _dice(10, 0.0)
	var ls := 14.0
	while ls < L:
		var fate := rng.randf()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var much := rng.randf()
		if Main.cw_deck(ls) >= 7.5 and _clear(Main.cw_pt(ls), 2.0):
			_lamp(ls, fate, side, much)
		ls += rng.randf_range(30.0, 38.0)
	if Main.cw_deck(Main.CW_GANTRY) >= 7.5:
		_gantry(Main.CW_GANTRY)
	if Main.cw_deck(Main.CW_GANTRY_DOWN) >= 7.5:
		_gantry_down(Main.CW_GANTRY_DOWN)

# Past both ends: lengths of the median dragged across the road to shut it, and
# beyond them the road running on into the mist on its piers, its lamps along
# it. That much of it is only seen: what would be solid of it is laid on a body
# that is thrown away.
func _beyond() -> void:
	var L := Main.mire_len()
	for e: float in [-1.0, 1.0]:
		var at := -0.9 if e < 0.0 else L + 0.9
		var rng := _dice(13, at)
		for q in 3:
			_median(Main.cw_lay(at + rng.randf_range(-0.2, 0.2), (float(q) - 1.0) * 4.05 + rng.randf_range(-0.05, 0.05), PI * 0.5 + rng.randf_range(-0.09, 0.09)), at + e * float(q + 1))
	var real := fk
	var off := Node3D.new()
	fk = real.get_script().new(off)
	_piers(6.0 - Main.CW_PIERS * 3.0, 0.0)
	_piers(6.0 + Main.CW_PIERS * ceilf((L - 6.0) / Main.CW_PIERS), L + 74.0)
	for e: Array in [[-19.0, 0.9, 1.0], [-52.0, 0.3, 1.0], [L + 24.0, 0.7, -1.0], [L + 57.0, 0.9, 1.0]]:
		_lamp(e[0], e[1], e[2], 0.2)
	for s: float in [-7.4, -11.4, -23.0, -27.0, -31.0, -44.0, L + 9.0, L + 13.0, L + 17.0, L + 31.0, L + 35.0, L + 48.0]:
		_median(Main.cw_lay(s, 0.0), s)
	fk = real
	off.free()

# One length of the median, standing at xf: cast, its foot spread, slots under it for the forks.
func _median(xf: Transform3D, s: float) -> void:
	fk.collide_box(Vector3(0.6, 0.28, 3.9), xf.translated_local(Vector3(0.0, 0.14, 0.0)))
	fk.collide_box(Vector3(0.4, 0.85, 3.9), xf.translated_local(Vector3(0.0, 0.425, 0.0)))
	var rng := _dice(11, s)
	var sec := PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.3, 0.09), Vector2(0.205, 0.29), Vector2(0.17, 0.815), Vector2(0.14, 0.85),
		Vector2(-0.14, 0.85), Vector2(-0.17, 0.815), Vector2(-0.205, 0.29), Vector2(-0.3, 0.09), Vector2(-0.3, 0.0)])
	var rows: Array = []
	for z: float in [-1.95, 1.95]:
		rows.append([xf * Vector3(0.0, 0.0, z), xf.basis.x, xf.basis.y, z + rng.randf() * 0.001 + s])
	k.small = false
	k.of(2.0, rng.randf())
	k.col = Color.WHITE
	k.sweep(C, sec, PackedByteArray([0, 0, 0, 1, 0, 1, 0, 0, 0]), PackedVector2Array([Vector2(0.88, 0.79), Vector2(0.79, 0.57), Vector2(0.57, 0.04), Vector2(0.04, 0.0),
		Vector2(0.0, 0.28), Vector2(0.0, 0.04), Vector2(0.04, 0.57), Vector2(0.57, 0.79), Vector2(0.79, 0.88)]), rows)
	for e: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for p in sec:
			pts.append(xf * Vector3(p.x, p.y, e * 1.95))
		if e < 0.0:
			pts.reverse()
		k.of(2.0, rng.randf())
		k.face(C, pts)
	k.small = true
	k.of(9.0)
	k.col = Color(0.03, 0.03, 0.03, 0.4)
	for z: float in [-1.05, 1.05]:
		k.box(S, Vector3(0.606, 0.075, 0.46), xf.translated_local(Vector3(0.0, 0.037, z)), 0.0)
	for e: float in [-1.0, 1.0]:                      # (the loop that pinned it to the next)
		k.of(RUSTED)
		k.col = Color(0.6, 0.6, 0.6)
		for y: float in [0.24, 0.62]:
			k.tube(S, PackedVector3Array([xf * Vector3(-0.055, y, e * 1.94), xf * Vector3(-0.05, y, e * 2.05), xf * Vector3(0.05, y, e * 2.05), xf * Vector3(0.055, y, e * 1.94)]), 0.011, -1.0, 4)
	if rng.randf() < 0.5:
		k.of(8.0, 0.0)
		k.col = Color(0.95, 0.5, 0.08)
		k.box(S, Vector3(0.1, 0.09, 0.03), xf.translated_local(Vector3(0.0, 0.89, 0.0)), 0.008)
	var gone := rng.randf()
	if gone < 0.28:                                  # (a corner of it knocked off)
		var e := 1.0 if rng.randf() < 0.5 else -1.0
		for q in 4:
			var z := rng.randf_range(0.16, 0.34)
			k.lump(Vector3(z, z, z), xf * Transform3D(_any(rng, 1.0), Vector3(rng.randf_range(-0.13, 0.13), rng.randf_range(0.62, 0.86), e * rng.randf_range(1.76, 1.96))), rng.randi(), 1.0, rng.randf())
		_strew(s + e * 1.9, 0.0, 6, 0.9, 0.24, rng)
	k.small = false
	k.col = Color.WHITE

# A lamp standard on its plinth on the median, its two arms out over the road,
# all of them dead; one in six snapped off, a quarter of them bent over.
func _lamp(s: float, fate: float, side: float, much: float) -> void:
	var rng := _dice(12, s)
	var lay := Main.cw_lay(s, 0.0)
	fk.collide_box(Vector3(0.75, 0.5, 0.75), lay.translated_local(Vector3(0.0, 0.25, 0.0)))
	k.small = false
	k.of(2.0, rng.randf())
	k.col = Color.WHITE
	k.box(C, Vector3(0.75, 0.5, 0.75), lay.translated_local(Vector3(0.0, 0.25, 0.0)), 0.04)
	var h := 10.0
	var lean := Basis.IDENTITY
	if fate < 0.18:
		h = lerpf(1.5, 3.2, much)
	elif fate < 0.45:
		lean = Basis(Vector3.BACK, lerpf(0.25, 0.6, much) * side)
	var pole := lay * Transform3D(lean, Vector3(0.0, 0.5, 0.0))
	fk.collide_cyl(0.12, h, pole.translated_local(Vector3(0.0, h * 0.5, 0.0)), "steel")
	var gone := rng.randf_range(0.3, 0.75)
	k.of(1.0, gone)
	k.col = Color(0.46, 0.47, 0.48)
	k.box(S, Vector3(0.42, 0.03, 0.42), pole.translated_local(Vector3(0.0, 0.015, 0.0)), 0.006)
	k.turned(S, PackedVector2Array([Vector2(0.135, 0.02), Vector2(0.135, 1.35), Vector2(0.115, 1.5), Vector2(lerpf(0.115, 0.07, minf(h, 10.0) / 10.0), h)]), pole, 12)
	k.small = true
	for x: float in [-0.16, 0.16]:
		for z: float in [-0.16, 0.16]:
			k.cyl(S, 0.02, 0.02, 0.07, pole.translated_local(Vector3(x, 0.06, z)), 6)
	k.of(1.0, gone * 0.6)
	k.col = Color(0.4, 0.41, 0.42)
	k.box(S, Vector3(0.11, 0.42, 0.03), pole.translated_local(Vector3(0.0, 0.62, -0.13)), 0.006)
	k.small = false
	if h > 5.0:
		_lamp_head(pole, h, gone, rng)
	else:
		# snapped: its torn end, and the rest of it down on the road
		k.of(1.0, 0.9)
		k.col = Color(0.42, 0.42, 0.42)
		for q in 5:
			var a := TAU * float(q) / 5.0 + much
			var p := pole * Vector3(cos(a) * 0.085, h - 0.05, sin(a) * 0.085)
			k.beam(S, p, p + pole.basis * Vector3(cos(a) * rng.randf_range(0.02, 0.16), rng.randf_range(0.1, 0.32), sin(a) * rng.randf_range(0.02, 0.16)), 0.09, 0.012, 0.0, pole.basis * Vector3(cos(a), 0.0, sin(a)))
		var rest := 10.0 - h
		var yaw := lerpf(0.5, 1.1, much) * side
		var down := lay * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.UP, yaw) * Vector3(0.0, 0.12, 0.6))
		k.of(1.0, gone)
		k.col = Color(0.46, 0.47, 0.48)
		k.turned(S, PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.07, rest)]), down, 12)
		_lamp_head(down * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), rest, gone, rng)
	k.col = Color.WHITE

# Its two arms and the lanterns on their ends, `h` up a pole.
func _lamp_head(pole: Transform3D, h: float, gone: float, rng: RandomNumberGenerator) -> void:
	k.of(1.0, gone)
	k.col = Color(0.46, 0.47, 0.48)
	k.cyl(S, 0.085, 0.085, 0.34, pole.translated_local(Vector3(0.0, h - 0.02, 0.0)), 10)
	for side: float in [1.0, -1.0]:
		var pts := PackedVector3Array()
		for q in 7:
			var u := float(q) / 6.0
			pts.append(pole * Vector3(side * (0.05 + 1.75 * u), h - 0.05 + 0.32 * sin(u * PI * 0.5), 0.0))
		k.tube(S, pts, 0.042, 0.03, 8)
		var hd := pole * Transform3D(Basis(Vector3.BACK, side * 0.06), Vector3(side * 2.1, h + 0.27, 0.0))
		if rng.randf() < 0.16:
			continue                                 # (the lantern gone off it)
		k.of(1.0, gone * 0.7)
		k.col = Color(0.32, 0.33, 0.34)
		k.box(S, Vector3(0.74, 0.11, 0.3), hd.translated_local(Vector3(0.0, 0.02, 0.0)), 0.045)
		k.box(S, Vector3(0.3, 0.07, 0.22), hd.translated_local(Vector3(-side * 0.2, 0.08, 0.0)), 0.03)
		k.of(4.0, rng.randf())
		k.col = Color.WHITE
		k.box(S, Vector3(0.46, 0.06, 0.22), hd.translated_local(Vector3(side * 0.1, -0.05, 0.0)), 0.025)

# A box truss lying along x at xf, `w` long, 0.9 deep and 0.8 through: four
# chords laced together, a tray of cable along the bottom.
func _truss(xf: Transform3D, w: float, gone: float) -> void:
	k.of(1.0, gone)
	k.col = Color(0.44, 0.45, 0.46)
	var hw := w * 0.5
	for y: float in [-0.45, 0.45]:
		for z: float in [-0.4, 0.4]:
			k.beam(S, xf * Vector3(-hw, y, z), xf * Vector3(hw, y, z), 0.13, 0.13, 0.014, xf.basis.y)
	var n := maxi(2, int(w / 1.55))
	var step := w / float(n)
	for q in n + 1:
		var x := -hw + step * float(q)
		for z: float in [-0.4, 0.4]:
			k.rod(S, xf * Vector3(x, -0.4, z), xf * Vector3(x, 0.4, z), 0.036, -1.0, 6)
			if q < n:
				var up := 1.0 if q % 2 == 0 else -1.0
				k.rod(S, xf * Vector3(x, -0.4 * up, z), xf * Vector3(x + step, 0.4 * up, z), 0.03, -1.0, 6)
		for y: float in [-0.45, 0.45]:
			k.rod(S, xf * Vector3(x, y, -0.36), xf * Vector3(x, y, 0.36), 0.03, -1.0, 6)
			if q < n:
				k.rod(S, xf * Vector3(x, y, -0.36), xf * Vector3(x + step, y, 0.36), 0.024, -1.0, 5)
		for y: float in [-0.45, 0.45]:              # (gussets where they meet)
			for z: float in [-0.4, 0.4]:
				k.box(S, Vector3(0.26, 0.24, 0.022), xf.translated_local(Vector3(x, y * 0.86, z * 1.17)), 0.0)
	k.of(9.0)
	k.col = Color(0.12, 0.12, 0.125)
	k.box(S, Vector3(w, 0.05, 0.22), xf.translated_local(Vector3(0.0, -0.36, 0.0)), 0.0)

# A sign gantry standing over the road: its legs on plinths at the edges, the
# truss across, a sign over each carriageway.
func _gantry(s: float) -> void:
	var lay := Main.cw_lay(s, 0.0)
	k.small = false
	for side: float in [1.0, -1.0]:
		fk.collide_box(Vector3(0.9, 0.6, 0.9), lay.translated_local(Vector3(side * 5.9, 0.3, 0.0)))
		fk.collide_cyl(0.2, 7.4, lay.translated_local(Vector3(side * 5.9, 4.3, 0.0)), "steel")
		k.of(2.0, 0.3 + 0.4 * side)
		k.col = Color.WHITE
		k.box(C, Vector3(0.9, 0.6, 0.9), lay.translated_local(Vector3(side * 5.9, 0.3, 0.0)), 0.05)
		_leg(lay.translated_local(Vector3(side * 5.9, 0.6, 0.0)), 7.4)
	_truss(lay.translated_local(Vector3(0.0, 7.2, 0.0)), 12.4, 0.6)
	_sign(lay * Transform3D(Basis(Vector3.UP, PI), Vector3(3.1, 5.85, -0.58)), 1.0, 11)
	# the other let go at one end, and hung off its last bolt since
	_sign(lay * Transform3D(Basis.IDENTITY, Vector3(-3.1, 5.85, 0.58)) * Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-0.1, -0.3, 0.0)), 0.6, 12)
	k.col = Color.WHITE

# One of its legs: a tube on a stiffened foot.
func _leg(xf: Transform3D, h: float) -> void:
	k.of(1.0, 0.62)
	k.col = Color(0.44, 0.45, 0.46)
	k.box(S, Vector3(0.62, 0.035, 0.62), xf.translated_local(Vector3(0.0, 0.018, 0.0)), 0.006)
	k.turned(S, PackedVector2Array([Vector2(0.195, 0.03), Vector2(0.185, h * 0.5), Vector2(0.17, h)]), xf, 16)
	k.cyl(S, 0.2, 0.2, 0.05, xf.translated_local(Vector3(0.0, h - 0.02, 0.0)), 16)
	k.small = true
	for q in 4:
		var b := xf * Transform3D(Basis(Vector3.UP, PI * 0.25 + PI * 0.5 * float(q)), Vector3.ZERO)
		k.beam(S, b * Vector3(0.0, 0.03, 0.3), b * Vector3(0.0, 0.4, 0.2), 0.02, 0.1, 0.0)
		k.cyl(S, 0.028, 0.028, 0.09, b.translated_local(Vector3(0.0, 0.07, 0.36)), 6)
	k.of(1.0, 0.4)
	k.col = Color(0.38, 0.39, 0.4)
	k.box(S, Vector3(0.24, 0.5, 0.12), xf.translated_local(Vector3(0.0, 1.35, 0.22)), 0.015)       # (its switch box, its cable up)
	k.of(9.0)
	k.col = Color(0.08, 0.08, 0.085)
	k.tube(S, PackedVector3Array([xf * Vector3(0.06, 1.6, 0.22), xf * Vector3(0.07, 2.4, 0.21), xf * Vector3(0.05, h - 0.4, 0.2)]), 0.018, -1.0, 5)
	k.small = false

# A road sign facing +z at xf, 4.4 by 2.3: five planks of it on three posts, a
# border, an arrow down onto each lane. What it said is gone; the plates it was
# said on have left their shapes. `left` how much of it is still there.
func _sign(xf: Transform3D, left: float, sd: int) -> void:
	var rng := _dice(13, float(sd))
	var chance := rng.randf()
	k.small = false
	for q in 5:
		var y := -0.92 + 0.46 * float(q)
		var len := 4.4
		var at := xf.translated_local(Vector3(0.0, y, 0.0))
		if rng.randf() > left:
			len = rng.randf_range(1.6, 3.6)
			at = at.translated_local(Vector3((4.4 - len) * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, 0.0))
			at = at * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)), Vector3(0.0, 0.0, 0.02))
		k.of(7.0, chance)
		k.col = Color(0.22, 0.31, 0.41)
		k.box(S, Vector3(len, 0.45, 0.035), at, 0.008)
	k.of(7.0, chance)
	k.col = Color(0.8, 0.81, 0.8)
	var put := func(c: Vector2, sz: Vector2) -> void:
		k.quad(S, xf * Vector3(c.x - sz.x * 0.5, c.y - sz.y * 0.5, 0.0195), xf * Vector3(c.x + sz.x * 0.5, c.y - sz.y * 0.5, 0.0195), xf * Vector3(c.x + sz.x * 0.5, c.y + sz.y * 0.5, 0.0195), xf * Vector3(c.x - sz.x * 0.5, c.y + sz.y * 0.5, 0.0195),
			Vector2(c.x - sz.x * 0.5, 1.15 - c.y + sz.y * 0.5), Vector2(c.x + sz.x * 0.5, 1.15 - c.y + sz.y * 0.5), Vector2(c.x + sz.x * 0.5, 1.15 - c.y - sz.y * 0.5), Vector2(c.x - sz.x * 0.5, 1.15 - c.y - sz.y * 0.5))
	if left > 0.8:
		put.call(Vector2(0.0, 1.07), Vector2(4.24, 0.05))
		put.call(Vector2(0.0, -1.07), Vector2(4.24, 0.05))
		put.call(Vector2(-2.1, 0.0), Vector2(0.05, 2.1))
		put.call(Vector2(2.1, 0.0), Vector2(0.05, 2.1))
	for x: float in [-1.15, 1.15]:
		put.call(Vector2(x, -0.34), Vector2(0.13, 0.5))
		k.tri(S, xf * Vector3(x, -0.92, 0.0195), xf * Vector3(x + 0.27, -0.54, 0.0195), xf * Vector3(x - 0.27, -0.54, 0.0195), Vector2(x, 2.07), Vector2(x + 0.27, 1.69), Vector2(x - 0.27, 1.69))
	k.col = Color(0.27, 0.36, 0.455)                     # (the ghosts of its plates)
	put.call(Vector2(-0.45, 0.62), Vector2(2.6, 0.4))
	put.call(Vector2(-0.75, 0.16), Vector2(2.0, 0.3))
	k.of(1.0, 0.55)
	k.col = Color(0.42, 0.43, 0.44)
	for x: float in [-1.6, 0.0, 1.6]:
		k.box(S, Vector3(0.09, 2.5, 0.09), xf.translated_local(Vector3(x, 0.12, -0.065)), 0.01)
		k.box(S, Vector3(0.12, 0.12, 0.3), xf.translated_local(Vector3(x, 1.22, -0.2)), 0.01)

# The other gantry, down across the road: its truss lying broken nearly across
# it, one leg still standing and bent, a sign face up beside it.
func _gantry_down(s: float) -> void:
	var rng := _dice(14, s)
	var lay := Main.cw_lay(s, -2.0, 0.4)
	fk.collide_box(Vector3(9.0, 0.95, 1.0), lay.translated_local(Vector3(0.0, 0.47, 0.0)), "steel")
	var t := lay * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.5, 0.0))
	k.small = false
	_truss(t, 9.0, 0.75)
	k.of(1.0, 0.85)
	k.col = Color(0.42, 0.42, 0.42)
	for q in 6:                                   # (its torn end, the chords bent)
		var y := -0.45 if q % 2 == 0 else 0.45
		var z := -0.4 if q < 3 else 0.4
		var a := t * Vector3(4.45, y, z)
		var b := t * Vector3(4.45 + rng.randf_range(0.4, 0.9), y * rng.randf_range(0.3, 1.0), z + rng.randf_range(-0.3, 0.3))
		k.tube(S, PackedVector3Array([a, a.lerp(b, 0.5) + Vector3(0.0, rng.randf_range(0.0, 0.2), 0.0), b + Vector3(0.0, rng.randf_range(-0.2, 0.1), 0.0)]), 0.05, 0.035, 5)
	_sign(Main.cw_lay(s + 3.4, -3.6, 0.25) * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.03), Vector3(0.0, 0.17, 0.0)), 0.75, 15)
	var leg := Main.cw_lay(s, 5.9)
	fk.collide_box(Vector3(0.9, 0.6, 0.9), leg.translated_local(Vector3(0.0, 0.3, 0.0)))
	k.of(2.0, 0.7)
	k.col = Color.WHITE
	k.box(C, Vector3(0.9, 0.6, 0.9), leg.translated_local(Vector3(0.0, 0.3, 0.0)), 0.05)
	var bent := leg * Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.0, 0.6, 0.0))
	fk.collide_cyl(0.2, 5.2, bent.translated_local(Vector3(0.0, 2.6, 0.0)), "steel")
	_leg(bent, 5.2)
	k.of(1.0, 0.85)
	k.col = Color(0.42, 0.42, 0.42)
	for q in 5:
		var a := TAU * float(q) / 5.0
		var p := bent * Vector3(cos(a) * 0.15, 5.15, sin(a) * 0.15)
		k.beam(S, p, p + bent.basis * Vector3(cos(a) * rng.randf_range(0.05, 0.25), rng.randf_range(0.15, 0.45), sin(a) * rng.randf_range(0.05, 0.25)), 0.16, 0.014, 0.0, bent.basis * Vector3(cos(a), 0.0, sin(a)))
	_strew(s, 2.5, 14, 3.0, 0.3, rng)
	k.col = Color.WHITE

# -------------------------------------------------------------- the wrecks ----

# The cars of main.gd CW_CARS, one by one: what each is and what became of it
# (causeway_cars.gd `car`).
const CARS := [
	{"kind": 1, "paint": Color(0.5, 0.5, 0.47), "gone": 0.22, "glass": 0.9, "lamps": "hazard", "phase": 0},
	{"kind": 0, "paint": Color(0.13, 0.2, 0.3), "gone": 0.3, "glass": 0.7},
	{"kind": 2, "paint": Color(0.42, 0.13, 0.1), "gone": 0.42, "glass": 0.3, "hit": 0.8},
	{"kind": 0, "paint": Color(0.55, 0.56, 0.55), "gone": 0.5, "glass": 0.35},
	{"kind": 0, "burnt": true},
	{"kind": 1, "paint": Color(0.34, 0.42, 0.48), "gone": 0.28, "glass": 0.8, "lid": true},
	{"kind": 2, "paint": Color(0.52, 0.5, 0.42), "gone": 0.55, "glass": 0.3, "hit": 0.4},
	{"kind": 0, "paint": Color(0.46, 0.47, 0.48), "gone": 0.2, "glass": 0.85, "lamps": "head"},
	{"kind": 0, "paint": Color(0.2, 0.21, 0.22), "gone": 0.36, "glass": 0.45, "hit": 1.0},
	{"kind": 1, "paint": Color(0.3, 0.14, 0.12), "gone": 0.4, "glass": 0.6},
	{"kind": 0, "paint": Color(0.56, 0.57, 0.56), "gone": 0.24, "glass": 0.8, "lamps": "hazard", "phase": 1},
]

# The cars left on the deck, one slid down a sag, the rig across the second
# span, three gone over the side into the marsh; two burning.
func _wrecks() -> void:
	for i in Main.CW_CARS.size():
		var e: Array = Main.CW_CARS[i]
		var s := float(e[0])
		if Main.cw_deck(s) < 0.0:
			continue
		var lay := Main.cw_lay(s, float(e[1]), float(e[2]))
		var spec: Dictionary = (CARS[i] as Dictionary).duplicate()
		spec["seed"] = 60 + i
		spec["open"] = bool(e[3])
		_car(lay, spec)
		if s == 104.0:
			fires.append([lay * Vector3(0.0, 0.9, -0.2), 0.7, 3.1, 1.0])
		match String(spec.get("lamps", "")):
			"hazard":
				lamps.append(["hazard", lay, int(spec["phase"])])
			"head":
				lamps.append(["head", lay, 0])
		if float(spec.get("hit", 0.0)) > 0.3 and Main.cw_deck(s) > 1.0:
			_glass(lay * Vector3(0.0, 0.0, 2.6), s, _dice(15, s))
	_rig(Main.CW_TRUCK)
	# over the side: on its roof below the first span's fall, on its side under
	# the second, nose down in the gap where the third came down
	var sunk := [
		[132.0, 10.5, Basis(Vector3.BACK, PI), 1.42, 0.4, {"kind": 0, "paint": Color(0.36, 0.38, 0.4), "gone": 0.6, "glass": 0.0}],
		[205.0, -11.5, Basis(Vector3.BACK, PI * 0.5), 0.88, 1.2, {"kind": 1, "paint": Color(0.14, 0.24, 0.27), "gone": 0.55, "glass": 0.15}],
		[285.0, -5.0, Basis(Vector3.RIGHT, 0.45), -0.3, 2.6, {"kind": 0, "paint": Color(0.5, 0.47, 0.4), "gone": 0.6, "glass": 0.1}],
	]
	for i in sunk.size():
		var e: Array = sunk[i]
		var s: float = e[0]
		var c := Main.mire_pt(s, Main.cw_off(s) + float(e[1]), float(e[3]))
		var turn := Basis(Vector3.UP, Main.cw_yaw(s) + float(e[4]))
		var spec: Dictionary = (e[5] as Dictionary).duplicate()
		spec["seed"] = 80 + i
		_car(Transform3D(turn * (e[2] as Basis), c), spec)
		fk.collide_box(Vector3(1.8, 1.0, 4.2), Transform3D(turn, Vector3(c.x, 0.4, c.z)), "steel")   # (nothing under it to wedge in)
		var flat := Transform3D(turn, Vector3(c.x, 0.0, c.z))
		keep.append([flat, Vector3.ZERO, 1.8, 3.0])
		blocks.append([flat, 0.85, 2.1])

func _car(lay: Transform3D, spec: Dictionary) -> void:
	fk.collide_box(Vector3(1.8, 0.95, 4.5), lay.translated_local(Vector3(0.0, 0.43, 0.0)), "steel")
	k.small = false
	cars.car(lay, spec)
	k.small = false
	k.col = Color.WHITE

# Its windscreen, all over the road.
func _glass(at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	k.small = true
	k.of(4.0, 0.98)
	k.col = Color.WHITE
	for q in 40:
		var p := at + Vector3(rng.randfn(0.0, 0.7), 0.0, rng.randfn(0.0, 0.8))
		var n := Main.mire_near(p)
		var top := Main.cw_deck(clampf(n.x, 0.0, Main.mire_len()))
		if top < 0.0:
			continue
		p.y = Main.cw_pt(s).y + (p - Main.cw_pt(s)).dot(Main.cw_dir(s)) * (Main.cw_deck(s + 0.5) - Main.cw_deck(s - 0.5)) + 0.008
		var z := rng.randf_range(0.012, 0.04)
		k.box(S, Vector3(z, z * 0.5, z), Transform3D(_any(rng, 0.5), p), 0.0)
	k.small = false

# The rig: a box trailer slewed across the road, the tractor folded back
# against its nose, burnt out and still burning.
func _rig(s: float) -> void:
	var trailer := Main.cw_lay(s, 1.0, 0.42)
	fk.collide_box(Vector3(2.5, 3.7, 11.0), trailer.translated_local(Vector3(0.0, 2.05, 0.0)), "steel")
	var tractor := trailer * Transform3D(Basis(Vector3.UP, -1.2), Vector3(0.0, 0.0, 4.3)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.6))
	fk.collide_box(Vector3(2.5, 3.1, 2.3), tractor.translated_local(Vector3(0.0, 2.1, 1.9)), "steel")
	fk.collide_box(Vector3(2.4, 1.0, 5.4), tractor.translated_local(Vector3(0.0, 0.8, -0.6)), "steel")
	cars.trailer(trailer)
	cars.tractor(tractor)
	k.small = false
	k.col = Color.WHITE
	fires.append([tractor * Vector3(0.0, 3.0, 1.7), 1.0, 7.3, 1.0])
	keep.append([trailer, Vector3.ZERO, 2.0, 6.0])
	_glass(tractor * Vector3(0.0, -0.0, 3.6), s, _dice(15, s))
	_strew(s + 4.0, -1.0, 16, 5.0, 0.22, _dice(16, s))

# --------------------------------------------- what lies where it is gone ----

# What lies in the marsh where the deck is gone: rubble and lengths of its
# barrier in every gap, and in the wide one past the second span's broken end
# the span that stood there, in pieces: a length of slab tilted in the water, a
# girder on its back.
func _fallen() -> void:
	var L := Main.mire_len()
	var runs := Main.cw_runs()
	for i in runs.size() - 1:
		var g0 := float(runs[i][runs[i].size() - 1][0])
		var g1 := float(runs[i + 1][0][0])
		if g1 < 0.0 or g0 > L:
			continue
		var rng := _dice(17, g0)
		for q in int((g1 - g0) * 0.9) + 3:
			var s := rng.randf_range(g0 - 2.0, g1 + 2.0)
			var p := Main.mire_pt(s, Main.cw_off(s) + rng.randf_range(-7.5, 7.5), 0.0)
			if Main.cw_deck(s) >= 0.0 and absf(Main.mire_near(p).y - Main.cw_off(s)) < Main.CW_W + 0.5:
				continue
			var sz := Vector3(rng.randf_range(0.9, 2.2), rng.randf_range(0.5, 1.1), rng.randf_range(0.8, 1.8))
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(0.0, sz.y * 0.25 - 0.1, 0.0))
			fk.collide_box(sz * Vector3(0.7, 0.5, 0.7), xf)
			blocks.append([xf, sz.x * 0.4, sz.z * 0.4])
			k.small = false
			k.lump(sz * Vector3(0.98, 0.95, 0.98), xf * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.16, 0.16), 0.0, rng.randf_range(-0.16, 0.16))), Vector3(0.0, -0.05, 0.0)), rng.randi(), 0.95, rng.randf())
			for j in 7:
				var a := rng.randf() * TAU
				var z := rng.randf_range(0.18, 0.6)
				k.small = z < 0.3
				k.lump(Vector3(z, z * 0.7, z * 0.9), Transform3D(_any(rng, 0.7), p + Vector3(cos(a) * sz.x * rng.randf_range(0.4, 0.8), z * 0.15 + rng.randf_range(-0.05, 0.12), sin(a) * sz.z * rng.randf_range(0.4, 0.8))), rng.randi(), 0.9, rng.randf())
			for j in 3:
				_bar(xf * Vector3(rng.randf_range(-0.3, 0.3) * sz.x, sz.y * 0.2, rng.randf_range(-0.3, 0.3) * sz.z), (Vector3.UP * 0.8 + _any(rng) * Vector3.RIGHT).normalized(), rng.randf_range(0.4, 1.2), rng.randf_range(0.0, 0.5), 0.012, rng)
		for q in 3:
			var s := rng.randf_range(g0, g1)
			var len := rng.randf_range(1.4, 3.2)
			var lay := Transform3D(Basis(Vector3.UP, Main.cw_yaw(s) + rng.randf_range(-1.2, 1.2)) * Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5)), Main.mire_pt(s, Main.cw_off(s) + rng.randf_range(-5.0, 5.0), 0.25))
			fk.collide_box(Vector3(0.6, 0.85, len), lay)
			blocks.append([Transform3D(Basis(Vector3.UP, lay.basis.get_euler().y), lay.origin), 0.35, len * 0.5])
			_stub(lay, len, rng)
		if g1 - g0 > 20.0:
			_span_down(g0, rng)
	k.small = false
	k.col = Color.WHITE

# A length broken out of the barrier, its middle at xf.
func _stub(xf: Transform3D, len: float, rng: RandomNumberGenerator) -> void:
	var sec := PackedVector2Array()
	for p: Vector2 in BAR:
		sec.append(Vector2(p.x - 6.7, p.y - 0.425))
	sec.append(sec[0])
	var soft := PackedByteArray(BAR_SOFT)
	soft.append(0)
	var down := PackedVector2Array(BAR_DOWN)
	down.append(Vector2(0.0, 0.8))
	var o := xf.origin
	k.small = false
	k.of(2.0, rng.randf())
	k.col = Color(1.0, 1.0, 1.0, 0.95)
	k.sweep(C, sec, soft, down, [[o - xf.basis.z * len * 0.5, xf.basis.x, xf.basis.y, 0.0], [o + xf.basis.z * len * 0.5, xf.basis.x, xf.basis.y, len]])
	for e: float in [-1.0, 1.0]:
		for q in 5:
			var y := rng.randf_range(-0.36, 0.38)
			var z := rng.randf_range(0.22, 0.42)
			k.lump(Vector3(z, z, z), xf * Transform3D(_any(rng, 1.0), Vector3(rng.randf_range(-0.15, 0.2), y, e * (len * 0.5 - 0.03))), rng.randi(), 0.95, rng.randf())
		for q in 5:
			_bar(xf * Vector3(rng.randf_range(-0.1, 0.15), rng.randf_range(-0.3, 0.35), e * (len * 0.5 - 0.1)), (xf.basis.z * e + _any(rng) * Vector3(0.3, 0.0, 0.0)).normalized(), rng.randf_range(0.3, 0.9), rng.randf_range(-0.1, 0.4), 0.012, rng)

# The span that fell: a length of slab in the water, its south end up on the
# rubble (a hand's breadth under 1.3 m, so no one walks in under it), and a
# girder on its back beyond it, broken open at both ends.
func _span_down(g0: float, rng: RandomNumberGenerator) -> void:
	var sm := g0 + 11.0
	var slab := Transform3D(Basis(Vector3.UP, Main.cw_yaw(sm)) * Basis(Vector3.RIGHT, 0.14) * Basis(Vector3.BACK, 0.04), Main.mire_pt(sm, Main.cw_off(sm) - 1.5, 0.5))
	fk.collide_box(Vector3(10.5, 0.4, 8.0), slab)
	fk.collide_box(Vector3(10.5, 0.8, 4.2), slab.translated_local(Vector3(0.0, -0.6, -1.9)))   # (shut under its raised end)
	keep.append([slab, Vector3.ZERO, 5.6, 4.4])
	blocks.append([slab, 5.2, 4.0])
	k.small = false
	# its outline, ragged where it broke, straight down the edge it had
	var out := PackedVector2Array()
	for q in 22:
		out.append(Vector2(-5.2 + 10.4 * float(q) / 21.0, 4.0 + (rng.randf_range(-0.7, 0.05) if q > 0 else 0.0)))
	for q in range(1, 16):
		out.append(Vector2(5.25 + rng.randf_range(-0.4, 0.05), 4.0 - 8.0 * float(q) / 16.0))
	for q in 22:
		out.append(Vector2(5.2 - 10.4 * float(q) / 21.0, -4.0 + rng.randf_range(-0.05, 0.5)))
	var ix := Geometry2D.triangulate_polygon(out)
	for t in range(0, ix.size(), 3):
		var a := out[ix[t]]
		var b := out[ix[t + 1]]
		var c := out[ix[t + 2]]
		if (b - a).cross(c - a) > 0.0:             # (counter-clockwise from above, x right and z toward you)
			var w := b
			b = c
			c = w
		k.col = Color(0.0, 0.0, 0.0, 1.0)
		k.tri(R, slab * Vector3(a.x, 0.2, a.y), slab * Vector3(b.x, 0.2, b.y), slab * Vector3(c.x, 0.2, c.y), a + Vector2(-1.4, 71.0), b + Vector2(-1.4, 71.0), c + Vector2(-1.4, 71.0))
		k.of(0.0)
		k.col = Color(1.0, 1.0, 1.0, 0.4)
		k.tri(C, slab * Vector3(a.x, -0.2, a.y), slab * Vector3(c.x, -0.2, c.y), slab * Vector3(b.x, -0.2, b.y), a, c, b)
	for q in out.size():
		var a := out[q]
		var b := out[(q + 1) % out.size()]
		var n := Vector3(a.x + b.x, 0.0, a.y + b.y)
		k.of(3.0, rng.randf())
		k.col = Color(1.0, 0.0, 0.0, 0.95)
		_either(C, slab * Vector3(a.x, 0.2, a.y), slab * Vector3(b.x, 0.2, b.y), slab * Vector3(b.x, -0.2, b.y), slab * Vector3(a.x, -0.2, a.y), slab.basis * n)
		if rng.randf() < 0.55:
			var p := slab * Vector3((a.x + b.x) * 0.5, rng.randf_range(-0.12, 0.1), (a.y + b.y) * 0.5)
			_bar(p - (slab.basis * n).normalized() * 0.1, (slab.basis * n).normalized(), rng.randf_range(0.3, 1.3), rng.randf_range(-0.1, 0.6), 0.012, rng)
	# the rubble its raised end lies on
	for q in 34:
		var x := rng.randf_range(-5.3, 5.3)
		var z := rng.randf_range(0.35, 1.0)
		k.lump(Vector3(z, z * 0.75, z), Transform3D(_any(rng, 0.7), slab * Vector3(x, 0.0, -3.9 - rng.randf_range(-0.2, 0.55)) + Vector3(0.0, -rng.randf_range(0.35, 1.0), 0.0)), rng.randi(), 0.8, rng.randf())
	# the girder
	var gm := g0 + 21.0
	var girder := Transform3D(Basis(Vector3.UP, Main.cw_yaw(gm) + 0.35) * Basis(Vector3.BACK, 0.05), Main.mire_pt(gm, Main.cw_off(gm) + 3.0, 0.32))
	fk.collide_box(Vector3(3.6, 1.25, 9.0), girder)
	keep.append([girder, Vector3.ZERO, 2.2, 5.0])
	blocks.append([girder, 1.8, 4.5])
	var sec := PackedVector2Array([Vector2(1.95, -0.62), Vector2(1.6, 0.58), Vector2(1.55, 0.625), Vector2(-1.55, 0.625), Vector2(-1.6, 0.58), Vector2(-1.95, -0.62)])
	var o := girder.origin
	var gx := girder.basis.x
	var gy := girder.basis.y
	var gz := girder.basis.z
	k.of(0.0)
	k.col = Color.WHITE
	k.sweep(C, sec, PackedByteArray([0, 1, 0, 1, 0]), PackedVector2Array([Vector2(1.25, 0.05), Vector2(0.05, 0.0), Vector2(0.0, 3.1), Vector2(0.0, 0.05), Vector2(0.05, 1.25)]),
		[[o - gz * 4.5, gx, gy, 0.0], [o + gz * 4.5, gx, gy, 9.0]])
	for e: float in [-1.0, 1.0]:
		var rim := [Vector2(1.95, -0.62), Vector2(1.6, 0.6), Vector2(-1.6, 0.6), Vector2(-1.95, -0.62)]
		var hole := [Vector2(1.66, -0.62), Vector2(1.36, 0.36), Vector2(-1.36, 0.36), Vector2(-1.66, -0.62)]
		for j in 3:
			var a := girder * Vector3(rim[j].x, rim[j].y, e * 4.5)
			var b := girder * Vector3(rim[j + 1].x, rim[j + 1].y, e * 4.5)
			var c := girder * Vector3(hole[j + 1].x, hole[j + 1].y, e * (4.5 + rng.randf_range(-0.12, 0.05)))
			var d := girder * Vector3(hole[j].x, hole[j].y, e * (4.5 + rng.randf_range(-0.12, 0.05)))
			k.of(3.0, rng.randf())
			k.col = Color(1.0, 0.0, 0.0, 0.95)
			_either(C, a, b, c, d, gz * e)
			k.of(0.0)
			k.col = Color(1.0, 1.0, 1.0, 0.16)
			var c1 := girder * Vector3(hole[j + 1].x, hole[j + 1].y, e * 1.6)
			var d1 := girder * Vector3(hole[j].x, hole[j].y, e * 1.6)
			_either(C, d, c, c1, d1, o + gz * e * 3.0 - (c + d) * 0.5)
		k.of(9.0)
		k.col = Color(0.0, 0.0, 0.0, 0.0)
		_either(S, girder * Vector3(-1.66, -0.62, e * 1.6), girder * Vector3(1.66, -0.62, e * 1.6), girder * Vector3(1.36, 0.36, e * 1.6), girder * Vector3(-1.36, 0.36, e * 1.6), gz * e)
		for q in 16:
			var j := q % 3
			var p := girder * Vector3(lerpf((rim[j] as Vector2).x, (rim[j + 1] as Vector2).x, rng.randf()) * 0.93, lerpf((rim[j] as Vector2).y, (rim[j + 1] as Vector2).y, rng.randf()) * 0.9, e * 4.4)
			if j == 1:
				p = girder * Vector3(rng.randf_range(-1.5, 1.5), 0.48, e * 4.4)
			_bar(p, gz * e, rng.randf_range(0.3, 1.4), rng.randf_range(-0.2, 0.7), 0.014, rng)
	k.small = false
	for q in 26:                                  # (and what broke off it round its foot)
		var a := rng.randf() * TAU
		var z := rng.randf_range(0.2, 0.7)
		k.small = z < 0.3
		k.lump(Vector3(z, z * 0.7, z), Transform3D(_any(rng, 0.7), girder * Vector3(cos(a) * 2.2, -0.4, sin(a) * 4.9)), rng.randi(), 0.9, rng.randf())
	k.small = false
	k.col = Color.WHITE

# ------------------------------------------------- what is left on the road ----

# The arrows on its lanes, the rubber the wrecks left getting where they are, a
# few cones blown about.
func _dressing() -> void:
	for e: Array in [[27.0, 1.0], [99.0, 1.0], [115.0, -1.0], [192.5, -1.0], [246.0, 1.0], [328.0, -1.0], [345.0, 1.0]]:
		for a: float in [1.92, 4.52]:
			_arrow(e[0], a * float(e[1]), float(e[1]))
	_skid([[166.0, 3.0], [172.0, 3.1], [177.0, 3.0], [181.5, 2.4], [184.5, 1.7]], 0.95)
	_skid([[88.0, 4.5], [94.0, 4.3], [99.0, 3.6], [102.6, 2.9]], 0.72)
	_skid([[272.0, -1.9], [266.0, -2.0], [262.6, -2.6]], 0.72)
	_skid([[238.0, 1.8], [243.0, 2.1], [246.8, 2.8]], 0.72)
	var rng := _dice(18, 0.0)
	for e: Array in [[330.5, 1.4], [331.6, 3.1], [329.4, 4.7], [318.5, -4.4], [40.4, 4.4], [39.7, 1.9], [178.4, -3.4], [179.6, -5.2], [246.5, -4.9]]:
		_cone(e[0], e[1], rng)
	k.col = Color.WHITE

# An arrow painted on a lane at (s, a), pointing up the road (`way` 1) or down it.
func _arrow(s: float, a: float, way: float) -> void:
	if Main.cw_deck(s) < 7.0 or Main.cw_deck(s + 4.0 * way) < 7.0:
		return
	var at := func(x: float, z: float) -> Array:
		var t := s + z * way
		return [Main.cw_pt(t, a + x, 0.006), Vector2(a + x, t)]
	k.small = false
	k.col = Color(1.0, 0.0, 0.0, 1.0)
	var lay := func(p: Array, q: Array, r: Array) -> void:
		if ((q[0] as Vector3) - (p[0] as Vector3)).cross((r[0] as Vector3) - (p[0] as Vector3)).y > 0.0:
			k.tri(R, p[0], q[0], r[0], p[1], q[1], r[1])
		else:
			k.tri(R, p[0], r[0], q[0], p[1], r[1], q[1])
	lay.call(at.call(-0.075, 0.0), at.call(0.075, 0.0), at.call(0.075, 2.5))
	lay.call(at.call(-0.075, 0.0), at.call(0.075, 2.5), at.call(-0.075, 2.5))
	lay.call(at.call(-0.4, 2.3), at.call(0.4, 2.3), at.call(0.0, 4.0))

# Rubber laid down along [s, across] points by a pair of wheels `gauge` either side of them.
func _skid(way: Array, gauge: float) -> void:
	k.small = false
	for w: float in [-1.0, 1.0]:
		var pts: Array = []
		for q in way.size() - 1:
			for t in 6:
				var u := float(t) / 6.0
				var s := lerpf(way[q][0], way[q + 1][0], u)
				var a := lerpf(way[q][1], way[q + 1][1], u)
				pts.append(Vector2(a + w * gauge, s))
		for q in pts.size() - 1:
			var p: Vector2 = pts[q]
			var r: Vector2 = pts[q + 1]
			if Main.cw_deck(p.y) < 6.8 or Main.cw_deck(r.y) < 6.8:
				continue
			var m0 := clampf(float(q) / float(pts.size()) * 1.6, 0.0, 1.0)
			var m1 := clampf(float(q + 1) / float(pts.size()) * 1.6, 0.0, 1.0)
			for h: float in [-0.13, 0.0]:
				var x0 := h
				var x1 := h + 0.13
				var c0 := Color(0.0, m0 * (1.0 if h == 0.0 else 0.35), 0.0, 1.0)
				var c1 := Color(0.0, m0 * (1.0 if h != 0.0 else 0.35), 0.0, 1.0)
				k.col = Color(0.0, (c0.g + c1.g) * 0.5 * (m0 + m1) * 0.5 / maxf(m0, 0.01), 0.0, 1.0)
				var a := Main.cw_pt(p.y, p.x + x0, 0.005)
				var b := Main.cw_pt(p.y, p.x + x1, 0.005)
				var c := Main.cw_pt(r.y, r.x + x1, 0.005)
				var d := Main.cw_pt(r.y, r.x + x0, 0.005)
				if (c - a).cross(d - b).y > 0.0:
					k.quad(R, a, b, c, d, Vector2(p.x + x0, p.y), Vector2(p.x + x1, p.y), Vector2(r.x + x1, r.y), Vector2(r.x + x0, r.y))
				else:
					k.quad(R, d, c, b, a, Vector2(r.x + x0, r.y), Vector2(r.x + x1, r.y), Vector2(p.x + x1, p.y), Vector2(p.x + x0, p.y))

func _cone(s: float, a: float, rng: RandomNumberGenerator) -> void:
	var down := rng.randf() < 0.62
	var yaw := rng.randf() * TAU
	if Main.cw_deck(s) < 7.0:
		return
	var xf := Main.cw_lay(s, a, yaw)
	if down:
		xf = xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.14), Vector3(0.0, 0.17, 0.0))
	k.small = true
	k.of(9.0, rng.randf())
	k.col = Color(0.05, 0.05, 0.05)
	k.box(S, Vector3(0.38, 0.035, 0.38), xf.translated_local(Vector3(0.0, 0.018, 0.0)), 0.012)
	k.col = Color(0.86, 0.3, 0.09)
	k.turned(S, PackedVector2Array([Vector2(0.145, 0.035), Vector2(0.105, 0.26)]), xf, 14)
	k.turned(S, PackedVector2Array([Vector2(0.075, 0.42), Vector2(0.03, 0.68), Vector2(0.0, 0.685)]), xf, 14)
	k.col = Color(0.78, 0.79, 0.78)
	k.turned(S, PackedVector2Array([Vector2(0.106, 0.26), Vector2(0.076, 0.42)]), xf, 14)
	k.small = false
