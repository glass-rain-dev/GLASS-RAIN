extends "res://scripts/causeway_kit.gd"
# ---------------------------------------------------------------------------
# What the Rooftops are drawn with: the Causeway's faces, blocks and tubes
# (causeway_kit.gd), binned by the roof they belong to (`place`) instead of by
# how far along they are, and three of its own for buildings: walls run round a
# plan, mouldings run round it mitred at the corners, and places set out along
# one of its sides. A plan is its corners in order, south side first and on
# round by the east: going from one to the next the outside is on your right.
# Nothing here is solid.
# ---------------------------------------------------------------------------
enum {MASON = 10, DECK, WOOD, PLAIN, LAMP, TUBE}      # (steel and all its kinds are the Causeway's STEEL)
var place := 0

func _bin(mat: int, _z: float) -> Bin:
	var key := Vector3i(mat, place, int(small))
	if key != _key:
		_key = key
		_last = bins.get(key)
		if _last == null:
			_last = Bin.new()
			bins[key] = _last
	return _last

static func rect(cx: float, cz: float, w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(cx - w * 0.5, cz + d * 0.5), Vector2(cx + w * 0.5, cz + d * 0.5), Vector2(cx + w * 0.5, cz - d * 0.5), Vector2(cx - w * 0.5, cz - d * 0.5)])

# The way out of the side from corner i.
static func outward(plan: PackedVector2Array, i: int) -> Vector2:
	var d := (plan[(i + 1) % plan.size()] - plan[i]).normalized()
	return Vector2(-d.y, d.x)

# Which way each corner goes as the plan is grown a metre.
static func mitres(plan: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := plan.size()
	for i in m:
		var a := outward(plan, (i + m - 1) % m)
		var b := outward(plan, i)
		out.append((a + b) / maxf(1.0 + a.dot(b), 0.25))
	return out

static func grown(plan: PackedVector2Array, by: float) -> PackedVector2Array:
	var ms := mitres(plan)
	var out := PackedVector2Array()
	for i in plan.size():
		out.append(plan[i] + ms[i] * by)
	return out

# The walls round a plan from `top` down to `low`. UV is metres along each side
# (a whole number of `bay`s to a side if it is given) and down from the top.
# `curved`: its corners are points on a curve, lit as one.
func walls(mat: int, plan: PackedVector2Array, top: float, low: float, bay := 0.0, curved := false, sides: Array = []) -> void:
	var m := plan.size()
	var ms := mitres(plan)
	var run := 0.0
	var whole := 0.0
	for i in m:
		whole += plan[i].distance_to(plan[(i + 1) % m])
	for i in m:
		var a := plan[i]
		var b := plan[(i + 1) % m]
		var len := a.distance_to(b)
		var u0 := run if curved else 0.0
		var u1 := u0 + len
		if bay > 0.0:
			if curved:
				var k := maxf(1.0, roundf(whole / bay)) * bay / whole
				u0 *= k
				u1 *= k
			else:
				u1 = maxf(1.0, roundf(len / bay)) * bay
		run += len
		if not sides.is_empty() and not sides.has(i):
			continue
		var n := outward(plan, i)
		var na := ms[i].normalized() if curved else n
		var nb := ms[(i + 1) % m].normalized() if curved else n
		quad_n(mat, Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y),
			Vector3(na.x, 0.0, na.y), Vector3(nb.x, 0.0, nb.y), Vector3(nb.x, 0.0, nb.y), Vector3(na.x, 0.0, na.y),
			Vector2(u0, top - low), Vector2(u1, top - low), Vector2(u1, 0.0), Vector2(u0, 0.0))

# A moulding round a plan at height y: `sec` its section from its foot up, each
# point [out from the wall, up from y]. UV runs along it, and down from its top.
func band(mat: int, plan: PackedVector2Array, sec: PackedVector2Array, y: float, curved := false, sides: Array = []) -> void:
	var m := plan.size()
	var ms := mitres(plan)
	var down := PackedFloat32Array()
	down.resize(sec.size())
	var acc := 0.0
	for j in range(sec.size() - 1, -1, -1):
		down[j] = acc
		if j > 0:
			acc += sec[j].distance_to(sec[j - 1])
	var run := 0.0
	for i in m:
		var a := plan[i]
		var b := plan[(i + 1) % m]
		var len := a.distance_to(b)
		if sides.is_empty() or sides.has(i):
			var n := outward(plan, i)
			_length(mat, a, b, ms[i], ms[(i + 1) % m], ms[i].normalized() if curved else n, ms[(i + 1) % m].normalized() if curved else n, sec, down, y, run)
		run += len

# One straight length of a moulding, from a to b: which way each end of it goes
# as it stands further out, and which way it is lit there.
func _length(mat: int, a: Vector2, b: Vector2, ma: Vector2, mb: Vector2, na: Vector2, nb: Vector2, sec: PackedVector2Array, down: PackedFloat32Array, y: float, run: float) -> void:
	var len := a.distance_to(b)
	for j in sec.size() - 1:
		var p := sec[j]
		var q := sec[j + 1]
		var f := Vector2(q.y - p.y, -(q.x - p.x)).normalized()      # (out, up)
		var a0 := a + ma * p.x
		var b0 := b + mb * p.x
		var a1 := a + ma * q.x
		var b1 := b + mb * q.x
		var va := Vector3(na.x * f.x, f.y, na.y * f.x)
		var vb := Vector3(nb.x * f.x, f.y, nb.y * f.x)
		quad_n(mat, Vector3(a0.x, y + p.y, a0.y), Vector3(b0.x, y + p.y, b0.y), Vector3(b1.x, y + q.y, b1.y), Vector3(a1.x, y + q.y, a1.y),
			va, vb, vb, va, Vector2(run, down[j]), Vector2(run + len, down[j]), Vector2(run + len, down[j + 1]), Vector2(run, down[j + 1]))

# A moulding round a plan with ways through it: `gaps` is [where on its edge,
# how far either side], and it is cut off square there, its ends closed.
func band_cut(mat: int, plan: PackedVector2Array, sec: PackedVector2Array, y: float, gaps: Array, curved := false) -> void:
	var m := plan.size()
	var ms := mitres(plan)
	var down := PackedFloat32Array()
	down.resize(sec.size())
	for j in range(sec.size() - 2, -1, -1):
		down[j] = down[j + 1] + sec[j].distance_to(sec[j + 1])
	var run := 0.0
	for i in m:
		var a := plan[i]
		var b := plan[(i + 1) % m]
		var len := a.distance_to(b)
		var d := (b - a) / len
		var n := outward(plan, i)
		var cuts: Array = []
		for g: Array in gaps:
			var o := (g[0] as Vector2) - a
			if absf(o.dot(n)) < 0.8 and o.dot(d) > -float(g[1]) and o.dot(d) < len + float(g[1]):
				cuts.append([maxf(o.dot(d) - float(g[1]), 0.0), minf(o.dot(d) + float(g[1]), len)])
		cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var at := 0.0
		for q in cuts.size() + 1:
			var to: float = cuts[q][0] if q < cuts.size() else len
			if to - at > 0.02:
				var first := at <= 0.0
				var last := to >= len
				var p0 := a + d * at
				var p1 := a + d * to
				_length(mat, p0, p1, ms[i] if first else n, ms[(i + 1) % m] if last else n, ms[i].normalized() if curved and first else n,
					ms[(i + 1) % m].normalized() if curved and last else n, sec, down, y, run + at)
				for e in 2:
					if (first if e == 0 else last):
						continue
					var c := p0 if e == 0 else p1
					var pts := PackedVector3Array()
					for s in sec:
						pts.append(Vector3(c.x + n.x * s.x, y + s.y, c.y + n.y * s.x))
					if e == 1:
						pts.reverse()
					face(mat, pts)
			at = float(cuts[q][1]) if q < cuts.size() else len
		run += len

# A flat top (or, `under`, a flat underside) over a plan at height y. UV is
# metres east and south.
func lid(mat: int, plan: PackedVector2Array, y: float, under := false) -> void:
	var o := _bin(mat, 0.0)
	var k := o.v.size()
	var n := frame.basis * (Vector3.DOWN if under else Vector3.UP)
	for p in plan:
		o.v.append(frame * Vector3(p.x, y, p.y))
		o.n.append(n)
		o.t.append(p)
		o.u.append(kind)
		o.c.append(col)
	for j in range(1, plan.size() - 1):
		o.i.append_array(PackedInt32Array([k, k + j, k + j + 1] if under else [k, k + j + 1, k + j]))

# Places along side i of a plan, about `step` apart and `inset` in from its
# corners: each stands on the wall, x along it, y up, z out.
static func along(plan: PackedVector2Array, i: int, step: float, inset: float, y: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var a := plan[i]
	var b := plan[(i + 1) % plan.size()]
	var d := (b - a).normalized()
	var n := outward(plan, i)
	var len := a.distance_to(b) - inset * 2.0
	var k := maxi(1, roundi(len / step))
	var bs := Basis(Vector3(d.x, 0.0, d.y), Vector3.UP, Vector3(n.x, 0.0, n.y))
	for q in k + 1:
		var p := a + d * (inset + len * float(q) / float(k))
		out.append(Transform3D(bs, Vector3(p.x, y, p.y)))
	return out

# A wire hung from a to b, `sag` low in its middle.
func wire(mat: int, a: Vector3, b: Vector3, sag: float, r := 0.012, parts := 10) -> void:
	var pts := PackedVector3Array()
	for q in parts + 1:
		var u := float(q) / float(parts)
		pts.append(a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u))
	tube(mat, pts, r, r, 4)
