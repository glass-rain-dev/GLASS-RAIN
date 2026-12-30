extends "res://scripts/roof_kit.gd"
# ---------------------------------------------------------------------------
# What the Penthouse is drawn with (pent_art.gd): the Rooftops' faces, blocks
# and mouldings, turned to look into rooms instead of out over a street, and
# what furnishing takes: walls with ways through them, frames, flutes, cushions,
# curtains, leaves. A room's plan is its corners going round with the room on
# your right: north-west, north-east, south-east, south-west.
# Every face carries, as the kits before it do, metres along it and down it (UV),
# what it is and its own chance (UV2: SOLID's kinds are below, pent_solid.gdshader
# draws them) and its colour. `room` and `heavy` say whose it is and whether it
# throws a shadow: each room is drawn only while it can be seen from where you
# are (pent_art.gd `look_from`).
# ---------------------------------------------------------------------------
enum {SOLID = 30, FLOOR, GLOW, PANE, FLUTE, CLOTH, LEAF, WATER, SHADE}
# what SOLID is made of
enum {PLASTER, NERO, VERDE, WHITE, TRAVERTINE, VENEER, TIMBER, LACQUER, BRASS, CHROME,
	LEATHER, VELVET, SILK, LINEN, TILE, MOSAIC, MIRROR, BOOKS, COPPER, IRON,
	CERAMIC, PATINA, GILT, SOIL, PAPER, QUILT, BRONZE, CONCRETE, STARS, ONYX, PORCELAIN, BLACKOUT}

const ROOMS := 24
# Which of five render layers each room is on (pent_art.gd's order): a lamp lights
# its own room's and no neighbour's through the wall (pent_art.gd `lamp`).
const SIDE := [64, 64, 4, 8, 8, 8, 8, 32, 16, 32, 16, 32, 16, 16, 32, 64, 32, 32, 8, 1, 1, 1, 1, 1]
var room := 0
var heavy := false             # its shadow is thrown (furniture; the walls have plain blocks to throw theirs)
var homes: Array[Node3D] = []  # each room's own node, once committed (none: all of it under what it is committed to)
static var watch: Array = []   # tools/bake_penthouse.gd: every bin laid, before it is drawn and dropped
static var watching := false

func _bin(mat: int, _z: float) -> Bin:
	var key := Vector3i(mat, room * 2 + int(heavy), int(small))
	if key != _key:
		_key = key
		_last = bins.get(key)
		if _last == null:
			_last = Bin.new()
			bins[key] = _last
	return _last

# What is laid next: what it is made of, its colour, its own chance.
func use(k: int, c: Color, chance := 0.5) -> void:
	kind = Vector2(float(k), chance)
	col = c

# A four-cornered face any way round: it is turned to be seen from where n points.
func facet(mat: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	if (c - a).cross(d - b).dot(n) >= 0.0:
		quad_n(mat, a, b, c, d, n, n, n, n, ua, ub, uc, ud)
	else:
		quad_n(mat, d, c, b, a, n, n, n, n, ud, uc, ub, ua)

# A flat top (or, `under`, a flat underside) over a plan of any shape at height y,
# mapped in metres east and south; `hole` left out of it.
func sheet(mat: int, plan: PackedVector2Array, y: float, under := false, hole := Rect2()) -> void:
	var parts: Array[PackedVector2Array] = [plan]
	if hole.has_area():
		parts = []
		for r: Rect2 in [Rect2(-999.0, -999.0, 999.0 + hole.position.x, 1998.0), Rect2(hole.end.x, -999.0, 999.0, 1998.0),
				Rect2(hole.position.x, -999.0, hole.size.x, 999.0 + hole.position.y), Rect2(hole.position.x, hole.end.y, hole.size.x, 999.0)]:
			parts.append_array(Geometry2D.intersect_polygons(plan, hall(r.position.x, r.end.x, r.position.y, r.end.y)))
	for p in parts:
		var ix := Geometry2D.triangulate_polygon(p)
		var o := _bin(mat, 0.0)
		var k := o.v.size()
		var n := frame.basis * (Vector3.DOWN if under else Vector3.UP)
		for q in p:
			o.v.append(frame * Vector3(q.x, y, q.y))
			o.n.append(n)
			o.t.append(q)
			o.u.append(kind)
			o.c.append(col)
		for t in range(0, ix.size(), 3):
			var a := p[ix[t]]
			var turn := (p[ix[t + 1]] - a).cross(p[ix[t + 2]] - a) > 0.0        # (clockwise seen from over it: x east, z south)
			if turn != under:
				o.i.append_array(PackedInt32Array([k + ix[t], k + ix[t + 1], k + ix[t + 2]]))
			else:
				o.i.append_array(PackedInt32Array([k + ix[t], k + ix[t + 2], k + ix[t + 1]]))

# A moulding up one side of an opening, over it and down the other, mitred: `at`
# the middle of its foot (x along the wall, y up, z out of it); `sec` its
# section from the opening's edge outward, [away from the opening, proud of the wall].
func surround(mat: int, at: Transform3D, half: float, head: float, sec: PackedVector2Array) -> void:
	var run := 0.0
	for j in sec.size() - 1:
		var p := sec[j]
		var q := sec[j + 1]
		var e := p.distance_to(q)
		var n := Vector2(-(q.y - p.y), q.x - p.x).normalized()
		var leg := [
			[Vector3(-half - p.x, 0.0, p.y), Vector3(-half - q.x, 0.0, q.y), Vector3(-half - q.x, head + q.x, q.y), Vector3(-half - p.x, head + p.x, p.y), Vector3(-n.x, 0.0, n.y), 1],
			[Vector3(half + p.x, 0.0, p.y), Vector3(half + q.x, 0.0, q.y), Vector3(half + q.x, head + q.x, q.y), Vector3(half + p.x, head + p.x, p.y), Vector3(n.x, 0.0, n.y), 1],
			[Vector3(-half - p.x, head + p.x, p.y), Vector3(-half - q.x, head + q.x, q.y), Vector3(half + q.x, head + q.x, q.y), Vector3(half + p.x, head + p.x, p.y), Vector3(0.0, n.x, n.y), 0]]
		for l: Array in leg:
			var u: Array = []
			for c in 4:
				var v: Vector3 = l[c]
				var over := run if c == 0 or c == 3 else run + e
				u.append(Vector2(over, head + 1.0 - v.y) if l[5] == 1 else Vector2(over, v.x))
			facet(mat, at * (l[0] as Vector3), at * (l[1] as Vector3), at * (l[2] as Vector3), at * (l[3] as Vector3), at.basis * (l[4] as Vector3), u[0], u[1], u[2], u[3])
		run += e

# ---- rooms ----

static func hall(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])

static func arc(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in n + 1:
		var a := lerpf(a0, a1, float(q) / float(n))
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

static func circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := arc(c, r, 0.0, TAU, n)
	out.remove_at(n)
	return out

# Which way each corner of a plan is lit: along a curve, as the curve is.
func _lit_ways(plan: PackedVector2Array, soft: PackedByteArray, i: int) -> Array[Vector2]:
	var m := plan.size()
	var n := outward(plan, i)
	var j := (i + 1) % m
	var na := n
	var nb := n
	if not soft.is_empty():
		if soft[i] == 1:
			na = (outward(plan, (i + m - 1) % m) + n).normalized()
		if soft[j] == 1:
			nb = (outward(plan, j) + n).normalized()
	return [na, nb]

# The stretches of side i left between the ways cut in it: [from, to] along it.
# `ways` is [where, half its width, its sill, its head]; `y` the height asked at.
func _left(plan: PackedVector2Array, i: int, ways: Array, y0: float, y1: float) -> Array:
	var a := plan[i]
	var b := plan[(i + 1) % plan.size()]
	var len := a.distance_to(b)
	var d := (b - a) / maxf(len, 1e-5)
	var n := Vector2(-d.y, d.x)
	var cuts: Array = []
	for w: Array in ways:
		var o := (w[0] as Vector2) - a
		var at := o.dot(d)
		var h := float(w[1])
		if absf(o.dot(n)) < 0.75 and at > -h and at < len + h and float(w[3]) > y0 + 0.001 and float(w[2]) < y1 - 0.001:
			cuts.append([maxf(at - h, 0.0), minf(at + h, len)])
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var out: Array = []
	var from := 0.0
	for c: Array in cuts:
		if float(c[0]) - from > 0.004:
			out.append([from, float(c[0])])
		from = maxf(from, float(c[1]))
	if len - from > 0.004:
		out.append([from, len])
	return out

# The walls of a room from `low` to `top`, the ways left open in them. `sides`:
# only these; `shut`: these not at all.
func wall(mat: int, plan: PackedVector2Array, top: float, low: float, ways: Array = [], soft := PackedByteArray(), sides: Array = []) -> void:
	var ys := [low, top]
	for w: Array in ways:
		for q: float in [float(w[2]), float(w[3])]:
			if q > low + 0.001 and q < top - 0.001 and not ys.has(q):
				ys.append(q)
	ys.sort()
	var run := 0.0
	for i in plan.size():
		var a := plan[i]
		var b := plan[(i + 1) % plan.size()]
		var len := a.distance_to(b)
		if sides.is_empty() or sides.has(i):
			var d := (b - a) / maxf(len, 1e-5)
			var nn := _lit_ways(plan, soft, i)
			# as few pieces as the ways allow: a whole side in one
			var y := 0
			while y < ys.size() - 1:
				var left := _left(plan, i, ways, ys[y], ys[y + 1])
				var e := y + 1
				while e < ys.size() - 1 and str(_left(plan, i, ways, ys[e], ys[e + 1])) == str(left):
					e += 1
				var y0: float = ys[y]
				var y1: float = ys[e]
				for s: Array in left:
					var p := a + d * float(s[0])
					var q := a + d * float(s[1])
					var na := nn[0].lerp(nn[1], float(s[0]) / len)
					var nb := nn[0].lerp(nn[1], float(s[1]) / len)
					quad_n(mat, Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y),
						Vector3(na.x, 0.0, na.y), Vector3(nb.x, 0.0, nb.y), Vector3(nb.x, 0.0, nb.y), Vector3(na.x, 0.0, na.y),
						Vector2(run + float(s[0]), top - y0), Vector2(run + float(s[1]), top - y0), Vector2(run + float(s[1]), top - y1), Vector2(run + float(s[0]), top - y1))
				y = e
		run += len

# A moulding round a room at height y, mitred at the corners, cut where a way
# goes through it. `sec` its section from its foot up: [into the room, up].
# (`v`: what UV says at each point of it, in place of how far it is from its top)
func trim(mat: int, plan: PackedVector2Array, sec: PackedVector2Array, y: float, ways: Array = [], soft := PackedByteArray(), sides: Array = [], v := PackedFloat32Array()) -> void:
	var m := plan.size()
	var ms := mitres(plan)
	var down := PackedFloat32Array()
	down.resize(sec.size())
	var lo := INF
	var hi := -INF
	for s in sec:
		lo = minf(lo, s.y)
		hi = maxf(hi, s.y)
	for j in range(sec.size() - 2, -1, -1):
		down[j] = down[j + 1] + sec[j].distance_to(sec[j + 1])
	if not v.is_empty():
		down = v
	# (where it is cut across it is shut with a piece of its own shape: down the wall behind it too, where it does not begin or end on the wall)
	var ends := sec.duplicate()
	if (sec[0].x > 0.0005) != (sec[sec.size() - 1].x > 0.0005):
		ends.insert(0, Vector2(0.0, sec[0].y if sec[0].x > 0.0005 else sec[sec.size() - 1].y))
	var laid: Array = []
	for i in m:
		laid.append(_left(plan, i, ways, y + lo, y + hi) if sides.is_empty() or sides.has(i) else [])
	var run := 0.0
	for i in m:
		var a := plan[i]
		var b := plan[(i + 1) % m]
		var len := a.distance_to(b)
		if not (laid[i] as Array).is_empty():
			var d := (b - a) / maxf(len, 1e-5)
			var n := outward(plan, i)
			var nn := _lit_ways(plan, soft, i)
			# (at a corner it turns, if it goes on round it; else it is shut there)
			var before: Array = laid[(i + m - 1) % m]
			var after: Array = laid[(i + 1) % m]
			var from: bool = not before.is_empty() and float(before[before.size() - 1][1]) >= plan[(i + m - 1) % m].distance_to(a) - 0.001
			var on: bool = not after.is_empty() and float(after[0][0]) <= 0.001
			for s: Array in laid[i]:
				var first := float(s[0]) <= 0.001 and from
				var last := float(s[1]) >= len - 0.001 and on
				var p0 := a + d * float(s[0])
				var p1 := a + d * float(s[1])
				_length(mat, p0, p1, ms[i] if first else n, ms[(i + 1) % m] if last else n, nn[0] if first else n, nn[1] if last else n, sec, down, y, run + float(s[0]))
				for e in 2:
					if (first if e == 0 else last):
						continue
					var c := p0 if e == 0 else p1
					var pts := PackedVector3Array()
					for q in ends:
						pts.append(Vector3(c.x + n.x * q.x, y + q.y, c.y + n.y * q.x))
					if e == 1:
						pts.reverse()
						pts.insert(0, pts[pts.size() - 1])     # (still fanned from its first point, the wall's)
						pts.remove_at(pts.size() - 1)
					face(mat, pts)
		run += len

# The same moulding laid round a rectangle standing on a wall: `at` its middle,
# x along the wall, y up, z out of it.
func framed(mat: int, at: Transform3D, w: float, h: float, sec: PackedVector2Array) -> void:
	var f := frame
	# (a plan's x and z are the wall's across and down; its up is out of the wall)
	frame = f * at * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	trim(mat, hall(-w * 0.5, w * 0.5, -h * 0.5, h * 0.5), sec, 0.0)
	frame = f

# A flat panel on a wall, its edges bevelled back to it: `at` as in framed.
func panel(mat: int, at: Transform3D, w: float, h: float, out: float, slope := 0.03) -> void:
	var f := frame
	frame = f * at
	var x := w * 0.5
	var y := h * 0.5
	var i := x - slope
	var j := y - slope
	quad(mat, Vector3(-i, -j, out), Vector3(i, -j, out), Vector3(i, j, out), Vector3(-i, j, out), Vector2(slope, h - slope), Vector2(w - slope, h - slope), Vector2(w - slope, slope), Vector2(slope, slope))
	quad(mat, Vector3(-x, -y, 0.0), Vector3(x, -y, 0.0), Vector3(i, -j, out), Vector3(-i, -j, out), Vector2(0, h), Vector2(w, h), Vector2(w - slope, h - slope), Vector2(slope, h - slope))
	quad(mat, Vector3(x, -y, 0.0), Vector3(x, y, 0.0), Vector3(i, j, out), Vector3(i, -j, out), Vector2(w, h), Vector2(w, 0), Vector2(w - slope, slope), Vector2(w - slope, h - slope))
	quad(mat, Vector3(x, y, 0.0), Vector3(-x, y, 0.0), Vector3(-i, j, out), Vector3(i, j, out), Vector2(w, 0), Vector2(0, 0), Vector2(slope, slope), Vector2(w - slope, slope))
	quad(mat, Vector3(-x, y, 0.0), Vector3(-x, -y, 0.0), Vector3(-i, -j, out), Vector3(-i, j, out), Vector2(0, 0), Vector2(0, h), Vector2(slope, h - slope), Vector2(slope, slope))
	frame = f

# A flat face standing at `at` (x across, y up, z out of it), w by h, its foot at `at`.
func card(mat: int, at: Transform3D, w: float, h: float, u0 := 0.0) -> void:
	var x := w * 0.5
	quad(mat, at * Vector3(-x, 0.0, 0.0), at * Vector3(x, 0.0, 0.0), at * Vector3(x, h, 0.0), at * Vector3(-x, h, 0.0), Vector2(u0, h), Vector2(u0 + w, h), Vector2(u0 + w, 0.0), Vector2(u0, 0.0))

# A plan stood up as a solid thing: its sides from y0 to y1 and its top. The plan
# goes the other way round from a room's (its outside on your right).
func block(mat: int, plan: PackedVector2Array, y0: float, y1: float, curved := false, top := true, bevel := 0.0) -> void:
	if bevel > 0.0005:
		walls(mat, plan, y1 - bevel, y0, 0.0, curved)
		band(mat, plan, PackedVector2Array([Vector2(0.0, 0.0), Vector2(-bevel * 0.3, bevel * 0.7), Vector2(-bevel, bevel)]), y1 - bevel, curved)
		if top:
			lid(mat, grown(plan, -bevel), y1)
	else:
		walls(mat, plan, y1, y0, 0.0, curved)
		if top:
			lid(mat, plan, y1)

# ---- flutes and reeds ----

# A strip of flutes standing at `at` (x across, y up, z out), w wide and h tall,
# n of them cut `deep` into it; `reed`: ribs standing out instead.
func fluted(mat: int, at: Transform3D, w: float, h: float, n: int, deep: float, reed := false, flat := 0.18) -> void:
	const PARTS := 6
	var pts := PackedVector2Array()
	var ns := PackedVector2Array()
	var each := w / float(n)
	var land := each * flat
	var r := (each - land) * 0.5
	var sg := 1.0 if reed else -1.0
	for q in n:
		var x0 := -w * 0.5 + each * float(q)
		if land > 0.0005:
			pts.append_array([Vector2(x0, 0.0), Vector2(x0 + land * 0.5, 0.0)])
			ns.append_array([Vector2(0.0, 1.0), Vector2(0.0, 1.0)])
		for k in PARTS + 1:
			var a := PI * float(k) / float(PARTS)
			pts.append(Vector2(x0 + land * 0.5 + r - r * cos(a), sg * sin(a) * deep))
			ns.append(Vector2(-cos(a) * deep, sin(a) * r).normalized() if reed else Vector2(cos(a) * deep, sin(a) * r).normalized())
		if land > 0.0005:
			pts.append_array([Vector2(x0 + land * 0.5 + r * 2.0, 0.0), Vector2(x0 + each, 0.0)])
			ns.append_array([Vector2(0.0, 1.0), Vector2(0.0, 1.0)])
	var run := 0.0
	for q in pts.size() - 1:
		var p := pts[q]
		var s := pts[q + 1]
		var step := p.distance_to(s)
		if step > 0.0004:
			var na := at.basis * Vector3(ns[q].x, 0.0, ns[q].y)
			var nb := at.basis * Vector3(ns[q + 1].x, 0.0, ns[q + 1].y)
			quad_n(mat, at * Vector3(p.x, 0.0, p.y), at * Vector3(s.x, 0.0, s.y), at * Vector3(s.x, h, s.y), at * Vector3(p.x, h, p.y), na, nb, nb, na,
				Vector2(run, h), Vector2(run + step, h), Vector2(run + step, 0.0), Vector2(run, 0.0))
		run += step

# A round column's shaft, n flutes round it, its foot at `at`; thinning as it goes up.
func shaft(mat: int, at: Transform3D, r0: float, r1: float, h: float, n: int, deep: float, reed := false) -> void:
	const PARTS := 4
	var o := frame * at
	var ring := PackedVector3Array()          # x, z on the unit circle, and which way it is lit
	var lit := PackedVector2Array()
	for q in n * PARTS + 1:
		var a := TAU * float(q) / float(n * PARTS)
		var u := float(q % PARTS) / float(PARTS)
		var cut := sin(PI * u) * deep * (-1.0 if not reed else 1.0)
		var lean := cos(PI * u) * PI * deep * float(n) / TAU * (-1.0 if not reed else 1.0)
		if q % PARTS == 0:
			lean = 0.0
		ring.append(Vector3(cos(a), sin(a), cut))
		var nn := Vector2(cos(a), sin(a)) - Vector2(-sin(a), cos(a)) * lean
		lit.append(nn.normalized())
	var b := _bin(mat, 0.0)
	var k := b.v.size()
	for e in 2:
		var r := r0 if e == 0 else r1
		for q in ring.size():
			var p := ring[q]
			b.v.append(o * Vector3(p.x * (r + p.z), h * float(e), p.y * (r + p.z)))
			b.n.append(o.basis * Vector3(lit[q].x, 0.0, lit[q].y))
			b.t.append(Vector2(TAU * r0 * float(q) / float(ring.size() - 1), h * (1.0 - float(e))))
			b.u.append(kind)
			b.c.append(col)
	var w := ring.size()
	for q in w - 1:
		b.i.append_array(PackedInt32Array([k + q, k + q + 1, k + w + q, k + q + 1, k + w + q + 1, k + w + q]))

# ---- soft things ----

static var _soft := {}          # how fine -> [where on a unit cube (face, u, v), its triangles]

static func _soft_grid(n: int) -> Array:
	if _soft.has(n):
		return _soft[n]
	var p := PackedVector3Array()
	var ix := PackedInt32Array()
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var k := p.size()
			for j in n + 1:
				for i in n + 1:
					var u := 2.0 * float(i) / float(n) - 1.0
					var v := 2.0 * float(j) / float(n) - 1.0
					# (closer together toward the edges, where it turns)
					u = signf(u) * (1.0 - pow(1.0 - absf(u), 1.5))
					v = signf(v) * (1.0 - pow(1.0 - absf(v), 1.5))
					var q := Vector3.ZERO
					q[ax] = sg
					q[(ax + 1) % 3] = u
					q[(ax + 2) % 3] = v
					p.append(q)
			for j in n:
				for i in n:
					var a := k + j * (n + 1) + i
					var c := a + n + 1
					if sg > 0.0:
						ix.append_array(PackedInt32Array([a, c, a + 1, a + 1, c, c + 1]))
					else:
						ix.append_array(PackedInt32Array([a, a + 1, c, a + 1, c + 1, c]))
	_soft[n] = [p, ix]
	return _soft[n]

# A cushion of a size, its middle at xf: corners rounded `r`, each face pushed
# out by `puff` (x, y, z) at its middle. `n` how fine.
func cushion(mat: int, size: Vector3, xf: Transform3D, r := 0.06, puff := Vector3(0.02, 0.04, 0.02), n := 6) -> void:
	xf = frame * xf
	var g := _soft_grid(n)
	var src: PackedVector3Array = g[0]
	var ix: PackedInt32Array = g[1]
	var o := _bin(mat, 0.0)
	var k := o.v.size()
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var core := h - Vector3.ONE * r
	var nm := xf.basis.inverse().transposed()
	for q in src.size():
		var c := src[q]
		var f := Vector3(c.x * h.x, c.y * h.y, c.z * h.z)
		var inner := Vector3(clampf(f.x, -core.x, core.x), clampf(f.y, -core.y, core.y), clampf(f.z, -core.z, core.z))
		var d := f - inner
		var n3 := d.normalized() if d.length_squared() > 1e-10 else Vector3(c.x if absf(c.x) > 0.999 else 0.0, c.y if absf(c.y) > 0.999 else 0.0, c.z if absf(c.z) > 0.999 else 0.0).normalized()
		var p := inner + n3 * r
		# pushed out at the middle of each face, and leaning as it falls away
		var bx := 1.0 - c.x * c.x
		var by := 1.0 - c.y * c.y
		var bz := 1.0 - c.z * c.z
		p += Vector3(signf(c.x) * puff.x * by * bz * absf(c.x), signf(c.y) * puff.y * bx * bz * absf(c.y), signf(c.z) * puff.z * bx * by * absf(c.z))
		var lean := Vector3.ZERO
		if absf(c.y) > 0.999:
			lean = Vector3(2.0 * c.x * bz * puff.y / h.x, 0.0, 2.0 * c.z * bx * puff.y / h.z)
		elif absf(c.x) > 0.999:
			lean = Vector3(0.0, 2.0 * c.y * bz * puff.x / h.y, 2.0 * c.z * by * puff.x / h.z)
		else:
			lean = Vector3(2.0 * c.x * by * puff.z / h.x, 2.0 * c.y * bx * puff.z / h.y, 0.0)
		o.v.append(xf * p)
		o.n.append((nm * (n3 + lean)).normalized())
		o.t.append(Vector2(p.x + p.z * 0.7, h.y - p.y + p.z * 0.7) if absf(c.y) < 0.999 else Vector2(p.x, p.z))
		o.u.append(kind)
		o.c.append(col)
	for q in ix:
		o.i.append(k + q)

# A curtain hung from a to b at height `top` down to `low`: `folds` a metre of it,
# each `deep`; gathered to `gather` of its width at its top. Drawn both sides
# (CLOTH). COLOR.a is how freely each place moves.
func curtain(a: Vector2, b: Vector2, top: float, low: float, deep := 0.09, folds := 3.6, seed_ := 0.0, flare := 1.25) -> void:
	var len := a.distance_to(b)
	var d := (b - a) / len
	var n := Vector2(-d.y, d.x)
	var m := maxi(6, int(len * folds * 7.0))
	const ROWS := 7
	var o := _bin(CLOTH, 0.0)
	var k := o.v.size()
	for j in ROWS + 1:
		var v := float(j) / float(ROWS)
		var y := lerpf(top, low, v)
		for i in m + 1:
			var u := float(i) / float(m)
			var s := u * len
			var ph := s * folds * TAU + sin(s * 2.1 + seed_ * 9.0) * 1.3 + sin(s * 0.7 + seed_ * 5.0) * 1.1
			var amp := deep * lerpf(0.55, flare, smoothstep(0.0, 0.5, v)) * (0.75 + 0.35 * sin(s * 1.3 + seed_ * 3.0))
			var off := sin(ph) * amp + cos(ph * 0.5 + v * 1.4) * amp * 0.25
			var lean := cos(ph) * amp * folds * TAU
			var p := a + d * s + n * off
			var nn := (n - d * lean).normalized()
			o.v.append(frame * Vector3(p.x, y, p.y))
			o.n.append(frame.basis * Vector3(nn.x, 0.0, nn.y))
			o.t.append(Vector2(s * 1.6, top - y))
			o.u.append(kind)
			o.c.append(Color(col.r, col.g, col.b, v * v))
	var w := m + 1
	for j in ROWS:
		for i in m:
			var c := k + j * w + i
			o.i.append_array(PackedInt32Array([c, c + 1, c + w, c + 1, c + w + 1, c + w]))

# The same torn loose at its foot and streaming in from its rod on the wind,
# `long` metres of it: out along n, sinking as it goes.
func streaming(a: Vector2, b: Vector2, top: float, long: float, n: Vector2, seed_ := 0.0) -> void:
	const ROWS := 16
	var len := a.distance_to(b)
	var d := (b - a) / len
	var m := maxi(8, int(len * 9.0))
	var o := _bin(CLOTH, 0.0)
	var k := o.v.size()
	var out := 0.0
	var y := top
	for j in ROWS + 1:
		var v := float(j) / float(ROWS)
		var lean := lerpf(0.25, 1.30, smoothstep(0.0, 0.35, v)) - 0.55 * smoothstep(0.55, 1.0, v) + 0.16 * sin(v * 9.0 + seed_ * 6.0)
		if j > 0:
			out += sin(lean) * long / float(ROWS)
			y -= cos(lean) * long / float(ROWS)
		for i in m + 1:
			var u := float(i) / float(m)
			var fold := sin(u * len * 5.2 + seed_ * 9.0 + v * 2.2) * 0.10 * (0.4 + 0.6 * v) + sin(u * len * 2.1 - v * 5.0) * 0.12 * v
			var s := u * len + 0.35 * v * v * sin(seed_ * 17.0)
			var p := a + d * s + n * (out + fold * cos(lean))
			var nn := Vector3(n.x * cos(lean), sin(lean), n.y * cos(lean)) - Vector3(d.x, 0.0, d.y) * cos(u * len * 5.2 + seed_ * 9.0 + v * 2.2) * 0.45
			o.v.append(frame * Vector3(p.x, y + fold * sin(lean), p.y))
			o.n.append(frame.basis * nn.normalized())
			o.t.append(Vector2(s * 1.6, long * v))
			o.u.append(kind + Vector2(4.0, 0.0))
			o.c.append(Color(col.r, col.g, col.b, v))
	var w := m + 1
	var other := d.y * n.x - d.x * n.y > 0.0         # (which way round the cloth goes, seen from the side it blows to)
	for j in ROWS:
		for i in m:
			var c := k + j * w + i
			if other:
				o.i.append_array(PackedInt32Array([c, c + w, c + 1, c + 1, c + w, c + w + 1]))
			else:
				o.i.append_array(PackedInt32Array([c, c + 1, c + w, c + 1, c + w + 1, c + w]))

# A leaf: a blade from `root` going `way`, `len` long and `w` across, falling
# over by `droop`; `split` cuts it into fingers (a palm's), 0 a whole one.
func blade(root: Vector3, way: Vector3, len: float, w: float, droop: float, parts := 5, twist := 0.0) -> void:
	var o := _bin(LEAF, 0.0)
	var k := o.v.size()
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized().rotated(way, twist)
	for j in parts + 1:
		var u := float(j) / float(parts)
		var c := root + way * len * u + Vector3.DOWN * droop * len * u * u
		var half := w * 0.5 * pow(sin(PI * clampf(u * 0.94 + 0.06, 0.0, 1.0)), 0.7) * (1.0 if j < parts else 0.0)
		var tan := (way * len + Vector3.DOWN * droop * len * 2.0 * u).normalized()
		var n := side.cross(tan).normalized()
		for e in 3:
			var s := float(e - 1)
			o.v.append(frame * (c + side * half * s - n * absf(s) * half * -0.25))
			o.n.append(frame.basis * (n - side * s * 0.35).normalized())
			o.t.append(Vector2(s * half, u * len))
			o.u.append(kind)
			o.c.append(Color(col.r, col.g, col.b, u * u))
	for j in parts:
		for e in 2:
			var c := k + j * 3 + e
			o.i.append_array(PackedInt32Array([c, c + 3, c + 1, c + 1, c + 3, c + 4]))

# A lump broken off something: `size` across, any way up.
func broken(k: int, c: Color, size: Vector3, at: Vector3, rng: RandomNumberGenerator, tumble := 1.0) -> void:
	use(k, c, rng.randf())
	put(SOLID, lumps()[rng.randi() % LUMPS], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-PI, PI) * tumble, rng.randf() * TAU, rng.randf_range(-PI, PI) * tumble)) * Basis.from_scale(size), at))

# ---- drawn ----

func commit(parent: Node3D) -> void:
	if watching:
		watch.append(bins.duplicate())
	for key: Vector3i in bins:
		var b: Bin = bins[key]
		if b.i.is_empty() or not mats.has(key.x):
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
		if key.x == SHADE:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		elif key.y % 2 == 0 or key.z == 1 or key.x in [GLOW, PANE, FLUTE, WATER]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2 | int(SIDE[key.y >> 1])              # (2: what the rooms' reflections are taken from)
		if key.z == 1:
			mi.visibility_range_end = 46.0
		var at := parent
		if not homes.is_empty():
			at = homes[key.y >> 1]
		at.add_child(mi)
	bins.clear()
	_key = Vector3i(-1, 0, 0)
	_last = null
