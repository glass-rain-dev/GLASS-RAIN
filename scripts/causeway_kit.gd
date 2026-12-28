extends RefCounted
# ---------------------------------------------------------------------------
# What the Causeway is drawn with (causeway_art.gd): faces laid by hand into
# bins, a bin a material a length of the marsh (CELL), so each length is one
# draw a material however much stands on it. FortKit's pieces carry only where
# they are and which way they face; these also carry
#   UV     metres along the face and down it from its top edge, so a stain
#          runs down from the edge it came over, whichever way the face leans;
#   UV2    what it is (each shader's own list) and that piece's own chance, 0 to 1;
#   COLOR  its paint, and in alpha how open to the light it is.
# Nothing here is solid: whoever draws with it lays what stops you beside it.
# ---------------------------------------------------------------------------
enum {CONC, ROAD, STEEL, EARTH, BARK, SLOPE}
const CELL := 32.0
const SMALL_FAR := 62.0        # what is laid as `small` is not drawn past this, and throws no shadow

class Bin:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

# A shape made once and laid many times (put).
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

var bins := {}                 # Vector3i(material, cell, small) -> Bin
var mats := {}                 # CONC.. -> its material
var frame := Transform3D()     # where the whole thing being built stands
var small := false
var col := Color.WHITE         # the paint and shade of what is laid next
var kind := Vector2.ZERO       # what it is made of, and its own chance
var _key := Vector3i(-1, 0, 0)
var _last: Bin

func _bin(mat: int, z: float) -> Bin:
	var key := Vector3i(mat, floori(z / CELL), int(small))
	if key != _key:
		_key = key
		_last = bins.get(key)
		if _last == null:
			_last = Bin.new()
			bins[key] = _last
	return _last

func of(k: float, chance := 0.5) -> void:
	kind = Vector2(k, chance)

# ---- faces ----

# A four-cornered face, its corners counter-clockwise seen from outside.
func quad(mat: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	var n := (c - a).cross(d - b)
	quad_n(mat, a, b, c, d, n, n, n, n, ua, ub, uc, ud)

# The same with a normal at each corner.
func quad_n(mat: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	var f := frame
	a = f * a
	var o := _bin(mat, a.z)
	var k := o.v.size()
	o.v.append(a)
	o.v.append(f * b)
	o.v.append(f * c)
	o.v.append(f * d)
	var r := f.basis
	o.n.append(r * na)
	o.n.append(r * nb)
	o.n.append(r * nc)
	o.n.append(r * nd)
	o.t.append(ua)
	o.t.append(ub)
	o.t.append(uc)
	o.t.append(ud)
	for q in 4:
		o.u.append(kind)
		o.c.append(col)
	o.i.append_array(PackedInt32Array([k, k + 2, k + 1, k, k + 3, k + 2]))

func tri(mat: int, a: Vector3, b: Vector3, c: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var n := (b - a).cross(c - a)
	var f := frame
	a = f * a
	var o := _bin(mat, a.z)
	var k := o.v.size()
	o.v.append(a)
	o.v.append(f * b)
	o.v.append(f * c)
	n = f.basis * n
	for q in 3:
		o.n.append(n)
		o.u.append(kind)
		o.c.append(col)
	o.t.append(ua)
	o.t.append(ub)
	o.t.append(uc)
	o.i.append_array(PackedInt32Array([k, k + 2, k + 1]))

# A flat face with any number of corners, counter-clockwise from outside, mapped in its own plane.
func face(mat: int, pts: PackedVector3Array) -> void:
	if pts.size() < 3:
		return
	var n := Vector3.ZERO
	for q in range(1, pts.size() - 1):
		n += (pts[q] - pts[0]).cross(pts[q + 1] - pts[0])
	n = n.normalized()
	var x := (Vector3.UP if absf(n.y) < 0.9 else Vector3.BACK).cross(n).normalized()
	var y := n.cross(x)
	var top := -INF
	for p in pts:
		top = maxf(top, p.dot(y))
	var f := frame
	var o := _bin(mat, (f * pts[0]).z)
	var k := o.v.size()
	for p in pts:
		o.v.append(f * p)
		o.n.append(f.basis * n)
		o.t.append(Vector2(p.dot(x), top - p.dot(y)))
		o.u.append(kind)
		o.c.append(col)
	for q in range(1, pts.size() - 1):
		o.i.append_array(PackedInt32Array([k, k + q + 1, k + q]))

# ---- blocks ----

static var _box_ix: PackedInt32Array     # a box's faces, then its bevels and corners
const BOX_FACES := 36

static func _box_index() -> PackedInt32Array:
	if not _box_ix.is_empty():
		return _box_ix
	var at := PackedVector3Array()
	for q in 24:
		at.append(_box_corner(q, Vector3.ONE, 0.2))
	var add := func(a: int, b: int, c: int) -> void:
		var m := (at[a] + at[b] + at[c]) / 3.0
		if (at[b] - at[a]).cross(at[c] - at[a]).dot(m) > 0.0:
			_box_ix.append_array(PackedInt32Array([a, c, b]))
		else:
			_box_ix.append_array(PackedInt32Array([a, b, c]))
	for ax in 3:
		var o1 := (ax + 1) % 3
		var o2 := (ax + 2) % 3
		for sg in 2:
			var c0 := sg << ax
			var q := [c0, c0 | (1 << o1), c0 | (1 << o1) | (1 << o2), c0 | (1 << o2)]
			add.call(q[0] * 3 + ax, q[1] * 3 + ax, q[2] * 3 + ax)
			add.call(q[0] * 3 + ax, q[2] * 3 + ax, q[3] * 3 + ax)
	for ax in 3:                                  # (the edge that runs along `ax`)
		var o1 := (ax + 1) % 3
		var o2 := (ax + 2) % 3
		for s1 in 2:
			for s2 in 2:
				var c0 := (s1 << o1) | (s2 << o2)
				var c1 := c0 | (1 << ax)
				add.call(c0 * 3 + o1, c1 * 3 + o1, c1 * 3 + o2)
				add.call(c0 * 3 + o1, c1 * 3 + o2, c0 * 3 + o2)
	for c0 in 8:
		add.call(c0 * 3, c0 * 3 + 1, c0 * 3 + 2)
	return _box_ix

static func _box_corner(q: int, h: Vector3, r: float) -> Vector3:
	var c := q / 3
	var ax := q % 3
	var s := Vector3(1.0 if c & 1 else -1.0, 1.0 if c & 2 else -1.0, 1.0 if c & 4 else -1.0)
	var p := s * h
	for a in 3:
		if a != ax:
			p[a] -= s[a] * r
	return p

# A block of a size, its middle at xf, its edges rounded off `bevel`.
func box(mat: int, size: Vector3, xf: Transform3D, bevel := 0.02) -> void:
	xf = frame * xf
	var o := _bin(mat, xf.origin.z)
	var h := size * 0.5
	var r := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.7)
	var k := o.v.size()
	var ix := _box_index()
	for q in 24:
		var p := _box_corner(q, h, r)
		var ax := q % 3
		var n := Vector3.ZERO
		n[ax] = signf(p[ax])
		o.v.append(xf * p)
		o.n.append(xf.basis * n)
		o.t.append(Vector2(p.z, h.y - p.y) if ax == 0 else (Vector2(p.x, p.z) if ax == 1 else Vector2(p.x, h.y - p.y)))
		o.u.append(kind)
		o.c.append(col)
	for q in (ix.size() if r > 0.0005 else BOX_FACES):
		o.i.append(k + ix[q])

# A beam from a to b, `w` across and `d` deep, its depth as near `up` as it goes.
func beam(mat: int, a: Vector3, b: Vector3, w: float, d: float, bevel := 0.01, up := Vector3.UP) -> void:
	var l := b - a
	var len := l.length()
	if len < 0.001:
		return
	var z := l / len
	var x := up.cross(z)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	box(mat, Vector3(w, d, len), Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), bevel)

# A tube along a line of points, r0 at its start and r1 at its end, its ends open unless `caps`.
func tube(mat: int, pts: PackedVector3Array, r0: float, r1 := -1.0, sides := 6, caps := false) -> void:
	if r1 < 0.0:
		r1 = r0
	var m := pts.size()
	if m < 2:
		return
	var f := frame
	var o := _bin(mat, (f * pts[0]).z)
	var k := o.v.size()
	var x := Vector3.ZERO
	var run := 0.0
	for q in m:
		var d := (pts[mini(q + 1, m - 1)] - pts[maxi(q - 1, 0)]).normalized()
		if q == 0:
			x = (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
		else:
			run += pts[q].distance_to(pts[q - 1])
			x = (x - d * x.dot(d)).normalized()
		var y := d.cross(x)
		var r := lerpf(r0, r1, float(q) / float(m - 1))
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var n := x * cos(a) + y * sin(a)
			o.v.append(f * (pts[q] + n * r))
			o.n.append(f.basis * n)
			o.t.append(Vector2(a * r0, run))
			o.u.append(kind)
			o.c.append(col)
	var w := sides + 1
	for q in m - 1:
		for s in sides:
			var a := k + q * w + s
			o.i.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	if caps:
		for e in 2:
			var c: Vector3 = f * (pts[0] if e == 0 else pts[m - 1])
			var row := k + (0 if e == 0 else (m - 1) * w)
			var n := f.basis * ((pts[0] - pts[1]) if e == 0 else (pts[m - 1] - pts[m - 2]))
			var c0 := o.v.size()
			for s in sides + 1:
				o.v.append(o.v[row + s] if s < sides else c)
				o.n.append(n)
				o.t.append(Vector2.ZERO)
				o.u.append(kind)
				o.c.append(col)
			for s in sides:
				var s1 := (s + 1) % sides
				if e == 0:
					o.i.append_array(PackedInt32Array([c0 + sides, c0 + s, c0 + s1]))
				else:
					o.i.append_array(PackedInt32Array([c0 + sides, c0 + s1, c0 + s]))

func rod(mat: int, a: Vector3, b: Vector3, r: float, r1 := -1.0, sides := 6, caps := false) -> void:
	if a.distance_squared_to(b) > 0.000001:
		tube(mat, PackedVector3Array([a, b]), r, r1, sides, caps)

# A turned thing standing up +y at xf: `prof` its [radius, height] from the
# foot up; an edge of it turning more than about 40 degrees is kept sharp. UV
# runs round it, and down from its top.
func turned(mat: int, prof: PackedVector2Array, xf: Transform3D, sides := 16) -> void:
	xf = frame * xf
	var o := _bin(mat, xf.origin.z)
	var m := prof.size()
	var top := prof[m - 1].y
	var ns: Array[Vector2] = []
	for q in m - 1:
		var d := prof[q + 1] - prof[q]
		ns.append(Vector2(d.y, -d.x).normalized())
	for q in m - 1:
		var n0 := ns[q]
		var n1 := ns[q]
		if q > 0 and ns[q - 1].dot(ns[q]) > 0.76:
			n0 = (ns[q - 1] + ns[q]).normalized()
		if q < m - 2 and ns[q + 1].dot(ns[q]) > 0.76:
			n1 = (ns[q + 1] + ns[q]).normalized()
		var k := o.v.size()
		for e in 2:
			var p := prof[q + e]
			var n2 := n0 if e == 0 else n1
			for s in sides + 1:
				var a := TAU * float(s) / float(sides)
				var c := cos(a)
				var z := sin(a)
				o.v.append(xf * Vector3(c * p.x, p.y, z * p.x))
				o.n.append(xf.basis * Vector3(c * n2.x, n2.y, z * n2.x))
				o.t.append(Vector2(a * maxf(prof[q].x, prof[q + 1].x), top - p.y + absf(p.x) * 0.001))
				o.u.append(kind)
				o.c.append(col)
		var w := sides + 1
		for s in sides:
			var a := k + s
			o.i.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))

# A straight can or pole at xf (its middle), r0 at its foot.
func cyl(mat: int, r0: float, r1: float, h: float, xf: Transform3D, sides := 12, caps := true) -> void:
	var p := PackedVector2Array()
	if caps:
		p.append(Vector2(0.0, -h * 0.5))
	p.append(Vector2(r0, -h * 0.5))
	p.append(Vector2(r1, h * 0.5))
	if caps:
		p.append(Vector2(0.0, h * 0.5))
	turned(mat, p, xf, sides)

# A section drawn along a line. `sec` its points (across, up; across x up runs
# along the line), its outside to the right of the way they go; `soft` marks the
# short edges that are roundings (their ends take their neighbours' normals);
# `down` how far below its top each edge begins and ends; `shade` how open each
# is; `rows` the rings, each [the origin, across, up, metres along].
func sweep(mat: int, sec: PackedVector2Array, soft: PackedByteArray, down: PackedVector2Array, rows: Array, shade := PackedFloat32Array()) -> void:
	var e := sec.size() - 1
	var ns: Array[Vector2] = []
	for j in e:
		var d := sec[j + 1] - sec[j]
		ns.append(Vector2(d.y, -d.x).normalized())
	var c0 := col
	for j in e:
		var n0 := ns[j]
		var n1 := ns[j]
		if soft[j] == 1:
			n0 = ns[maxi(j - 1, 0)]
			n1 = ns[mini(j + 1, e - 1)]
		var v0 := down[j].x
		var v1 := down[j].y
		if not shade.is_empty():
			col = Color(c0.r, c0.g, c0.b, c0.a * shade[j])
		for i in rows.size() - 1:
			var A: Array = rows[i]
			var B: Array = rows[i + 1]
			var ao: Vector3 = A[0]
			var ax: Vector3 = A[1]
			var ay: Vector3 = A[2]
			var bo: Vector3 = B[0]
			var bx: Vector3 = B[1]
			var by: Vector3 = B[2]
			var sa: float = A[3]
			var sb: float = B[3]
			quad_n(mat, ao + ax * sec[j].x + ay * sec[j].y, ao + ax * sec[j + 1].x + ay * sec[j + 1].y,
				bo + bx * sec[j + 1].x + by * sec[j + 1].y, bo + bx * sec[j].x + by * sec[j].y,
				ax * n0.x + ay * n0.y, ax * n1.x + ay * n1.y, bx * n1.x + by * n1.y, bx * n0.x + by * n0.y,
				Vector2(sa, v0), Vector2(sa, v1), Vector2(sb, v1), Vector2(sb, v0))
	col = c0

# ---- broken pieces ----

# A lump broken out of concrete: a block with its corners and edges cut off by
# planes any way about, sharp. The cut faces are fresh breaks (COLOR.r 1), what
# is left of the block's own faces the old skin (0). Twenty of them, once a session.
static var _lumps: Array[Shape] = []
const LUMPS := 20

static func lumps() -> Array[Shape]:
	if not _lumps.is_empty():
		return _lumps
	var rng := RandomNumberGenerator.new()
	rng.seed = 5171
	for q in LUMPS:
		var polys: Array = []       # [its corners, its normal, broken]
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 0.5
				var w := n.cross(u)
				polys.append([PackedVector3Array([n * 0.5 - u - w, n * 0.5 + u - w, n * 0.5 + u + w, n * 0.5 - u + w]), n, rng.randf() < 0.35])
		for k in rng.randi_range(5, 9):
			var n := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8), rng.randf_range(-1.0, 1.0)).normalized()
			_cut(polys, n, (absf(n.x) + absf(n.y) + absf(n.z)) * 0.5 * rng.randf_range(0.62, 0.86))
		var sh := Shape.new()
		for p: Array in polys:
			var pts: PackedVector3Array = p[0]
			if pts.size() < 3:
				continue
			var k := sh.v.size()
			for v in pts:
				sh.v.append(v)
				sh.n.append(p[1])
				sh.t.append(Vector2.ZERO)
				sh.c.append(Color(1.0 if p[2] else 0.0, 0.0, 0.0, 1.0))
			for j in range(1, pts.size() - 1):
				sh.i.append_array(PackedInt32Array([k, k + j + 1, k + j]))
		_lumps.append(sh)
	return _lumps

# Cut what lies past the plane n.p = d off a solid of flat faces, and shut it.
static func _cut(polys: Array, n: Vector3, d: float) -> void:
	var edge: Array[Vector3] = []
	for e: Array in polys:
		var pts: PackedVector3Array = e[0]
		var out := PackedVector3Array()
		var m := pts.size()
		for i in m:
			var a := pts[i]
			var b := pts[(i + 1) % m]
			var da := a.dot(n) - d
			var db := b.dot(n) - d
			if da <= 0.0:
				out.append(a)
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
				var x := a.lerp(b, da / (da - db))
				out.append(x)
				edge.append(x)
		e[0] = out
	if edge.size() < 3:
		return
	var c := Vector3.ZERO
	for p in edge:
		c += p
	c /= float(edge.size())
	var x := (edge[0] - c).normalized()
	var y := n.cross(x)
	edge.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - c).dot(y), (a - c).dot(x)) < atan2((b - c).dot(y), (b - c).dot(x)))
	var cap := PackedVector3Array()
	for p in edge:
		if cap.is_empty() or cap[cap.size() - 1].distance_to(p) > 0.004:
			cap.append(p)
	if cap.size() >= 3:
		polys.append([cap, n, true])

# Lay a shape at xf (any stretch) in the paint and kind set.
func put(mat: int, s: Shape, xf: Transform3D, own := false) -> void:
	xf = frame * xf
	var o := _bin(mat, xf.origin.z)
	var k := o.v.size()
	var m := s.v.size()
	o.v.append_array(xf * s.v)
	o.n.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * s.n)
	o.t.append_array(s.t)
	var u := PackedVector2Array()
	u.resize(m)
	u.fill(kind)
	o.u.append_array(u)
	if own:
		o.c.append_array(s.c)
	else:
		var c := PackedColorArray()
		c.resize(m)
		c.fill(col)
		o.c.append_array(c)
	var ix := s.i.duplicate()
	for j in ix.size():
		ix[j] += k
	o.i.append_array(ix)

# A lump of broken concrete `size` across, its middle at xf.
func lump(size: Vector3, xf: Transform3D, which: int, open := 1.0, chance := 0.5) -> void:
	var s := lumps()[posmod(which, LUMPS)]
	var k0 := kind
	kind = Vector2(3.0, chance)
	var c0 := col
	if open < 0.999:
		var sh := Shape.new()
		sh.v = s.v
		sh.n = s.n
		sh.t = s.t
		sh.i = s.i
		sh.c = s.c.duplicate()
		for j in sh.c.size():
			sh.c[j].a = open
		put(CONC, sh, xf * Transform3D(Basis.from_scale(size), Vector3.ZERO), true)
	else:
		put(CONC, s, xf * Transform3D(Basis.from_scale(size), Vector3.ZERO), true)
	kind = k0
	col = c0

# ---- drawn ----

func commit(parent: Node3D) -> void:
	for key: Vector3i in bins:
		var b: Bin = bins[key]
		if b.i.is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.v
		a[Mesh.ARRAY_NORMAL] = b.n
		a[Mesh.ARRAY_TEX_UV] = b.t
		a[Mesh.ARRAY_TEX_UV2] = b.u
		a[Mesh.ARRAY_COLOR] = b.c
		a[Mesh.ARRAY_INDEX] = b.i
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(0, mats[key.x])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		if key.z == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = SMALL_FAR
		parent.add_child(mi)
	bins.clear()
	_key = Vector3i(-1, 0, 0)
	_last = null
