extends "res://scripts/roof_kit.gd"
# ---------------------------------------------------------------------------
# What the Stronghold is drawn with: the Rooftops' faces, blocks and mouldings
# (roof_kit.gd), binned by where they stand (`cell`), and the ones an old wall
# needs. A wall is laid here in the same courses fort_stone.gdshader draws on
# it, block for block (`_blocks`), so where its face has fallen away (`wall`'s
# scars) it is whole stones that are gone, and the rubble it was filled with
# shows behind them. Nothing here is solid.
#
# A side of something is a Front: metres along it (`u`, to the right as you look
# at it), metres up, and out of it. Flat, or round a drum.
# ---------------------------------------------------------------------------
enum {STONE = 20, CLOTH, NET, LEAF, GLOW}
# what it is made of, in STONE (fort_stone.gdshader)
enum {WALL, TRIM, BRICK, CORE, FLAGS, SLATE, GLACIS, VOID, STEP, ROCK}
const COURSE := 0.30           # a course of the wall...
const PAIR := 1.2              # ...and two stones of it
const LIME := Color(0.86, 0.80, 0.69)
const TILE := 48.0

class Front:
	var o := Vector3.ZERO      # flat: where u = 0 and its height 0 are; round: its middle
	var x := Vector3.RIGHT
	var n := Vector3.BACK
	var r := 0.0               # a drum's radius (0: flat)
	var top := 0.0             # what the stains are measured down from

	func at(u: float, y: float, out := 0.0) -> Vector3:
		if r <= 0.0:
			return o + x * u + n * out + Vector3(0.0, y, 0.0)
		var a := u / r
		return o + Vector3(sin(a) * (r + out), y, cos(a) * (r + out))

	func way(u: float) -> Vector3:
		return n if r <= 0.0 else Vector3(sin(u / r), 0.0, cos(u / r))

	func across(u: float) -> Vector3:
		return x if r <= 0.0 else Vector3(cos(u / r), 0.0, -sin(u / r))

	func frame(u: float, y: float, out := 0.0) -> Transform3D:
		return Transform3D(Basis(across(u), Vector3.UP, way(u)), at(u, y, out))

# The side facing `n`, its face through `p`; u is then metres along the world's own axes.
static func side(n: Vector3, p: Vector3, top: float) -> Front:
	var s := Front.new()
	s.n = n
	s.x = Vector3.UP.cross(n).normalized()
	s.o = n * p.dot(n)
	s.top = top
	return s

static func drum(c: Vector3, r: float, top: float) -> Front:
	var s := Front.new()
	s.o = c
	s.r = r
	s.top = top
	return s

func cell(p: Vector3) -> void:
	place = floori((p.x + 480.0) / TILE) * 64 + floori((p.z + 480.0) / TILE)

func use(k: int, c := Color.WHITE, chance := 0.5, open := 1.0) -> void:
	kind = Vector2(float(k), chance)
	col = Color(c.r, c.g, c.b, open)

# ---- plain stretches ----

# How finely a drum is cut: its share of u.
static func _arc(s: Front) -> float:
	return INF if s.r <= 0.0 else TAU * s.r / float(maxi(14, int(s.r * 6.0)))

# A plain stretch of a side, `out` off its face.
func stretch(s: Front, u0: float, u1: float, y0: float, y1: float, out := 0.0, mat := STONE) -> void:
	if u1 - u0 < 0.004 or y1 - y0 < 0.004:
		return
	var step := _arc(s)
	var a := u0
	while a < u1 - 0.0005:
		var b := minf(u1, (floorf(a / step + 0.001) + 1.0) * step) if s.r > 0.0 else u1
		var na := s.way(a)
		var nb := s.way(b)
		quad_n(mat, s.at(a, y0, out), s.at(b, y0, out), s.at(b, y1, out), s.at(a, y1, out), na, nb, nb, na,
			Vector2(a, s.top - y0), Vector2(b, s.top - y0), Vector2(b, s.top - y1), Vector2(a, s.top - y1))
		a = b

# The same numbers the shader has (causeway.gdshaderinc h21).
static func h21(x: float, y: float) -> float:
	var a := fposmod(x * 0.1031, 1.0)
	var b := fposmod(y * 0.1031, 1.0)
	var c := a
	var d := a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	a += d
	b += d
	c += d
	return fposmod((a + b) * c, 1.0)

# Where the stones of a course part, from u0 to u1: each [from, to].
static func _blocks(row: int, u0: float, u1: float) -> Array:
	var off := fposmod(float(row) * 0.618034, 1.0)
	var out: Array = []
	var i := floori(u0 / PAIR - off) - 1
	while (float(i) + off) * PAIR < u1:
		var a := (float(i) + off) * PAIR
		var m := a + PAIR * (0.5 + (h21(float(i), float(row)) - 0.5) * 0.34)
		out.append(Vector2(a, m))
		out.append(Vector2(m, a + PAIR))
		i += 1
	return out

# What of [a, b] is left once the runs `gone` (in order) are taken out of it.
static func _less(a: float, b: float, gone: Array) -> Array:
	var out: Array = []
	var at := a
	for g: Vector2 in gone:
		if g.y <= at or g.x >= b:
			continue
		if g.x > at + 0.002:
			out.append(Vector2(at, g.x))
		at = maxf(at, g.y)
	if b > at + 0.002:
		out.append(Vector2(at, b))
	return out

static func _deep(u: float, y: float, d: float) -> float:
	return d * (0.78 + 0.22 * sin(u * 3.7 + y * 1.9) * cos(y * 4.3 - u * 1.1) + 0.16 * sin(u * 9.1 - y * 7.3))

# A stretch of coursed wall with its face fallen off it in places. `scars`:
# [u, y, half across, half up, how deep, fresh (0 or 1)].
func wall(s: Front, u0: float, u1: float, y0: float, y1: float, scars: Array = []) -> void:
	var near: Array = []
	for e: Array in scars:
		if float(e[0]) + float(e[2]) * 1.4 > u0 and float(e[0]) - float(e[2]) * 1.4 < u1 and float(e[1]) + float(e[3]) * 1.4 > y0 and float(e[1]) - float(e[3]) * 1.4 < y1:
			near.append(e)
	if near.is_empty():
		stretch(s, u0, u1, y0, y1)
		return
	var r0 := floori(y0 / COURSE + 0.001)
	var r1 := ceili(y1 / COURSE - 0.001)
	var gone := {}
	for r in range(r0, r1):
		var runs: Array = []
		var ym := (float(r) + 0.5) * COURSE
		var any := false
		for e: Array in near:
			any = any or absf(ym - float(e[1])) < float(e[3]) * 1.4
		if any:
			for b: Vector2 in _blocks(r, u0, u1):
				var um := (b.x + b.y) * 0.5
				var lost := false
				for e: Array in near:
					var d := Vector2((um - float(e[0])) / float(e[2]), (ym - float(e[1])) / float(e[3])).length()
					if d + (h21(um * 7.0, float(r) * 3.0) - 0.5) * 0.62 < 1.0:
						lost = true
						break
				if not lost:
					continue
				var a := maxf(b.x, u0)
				var c := minf(b.y, u1)
				if c <= a:
					continue
				if not runs.is_empty() and a - (runs[-1] as Vector2).y < 0.002:
					runs[-1] = Vector2((runs[-1] as Vector2).x, c)
				else:
					runs.append(Vector2(a, c))
		gone[r] = runs
	var keep_kind := kind
	var keep_col := col
	var r := r0
	while r < r1:
		if (gone[r] as Array).is_empty():
			var q := r
			while q < r1 and (gone[q] as Array).is_empty():
				q += 1
			stretch(s, u0, u1, maxf(y0, float(r) * COURSE), minf(y1, float(q) * COURSE))
			r = q
			continue
		var ya := maxf(y0, float(r) * COURSE)
		var yb := minf(y1, float(r + 1) * COURSE)
		for p: Vector2 in _less(u0, u1, gone[r]):
			stretch(s, p.x, p.y, ya, yb)
		for g: Vector2 in gone[r]:
			_hollow(s, g, ya, yb, near, gone.get(r + 1, []), gone.get(r - 1, []))
			kind = keep_kind
			col = keep_col
		r += 1

# One course's gap: the rubble behind it, and the sides of the stones round it.
func _hollow(s: Front, g: Vector2, ya: float, yb: float, scars: Array, over: Array, under: Array) -> void:
	var d := 0.17
	var fresh := 0.0
	var um := (g.x + g.y) * 0.5
	var best := INF
	for e: Array in scars:
		var q := Vector2((um - float(e[0])) / float(e[2]), ((ya + yb) * 0.5 - float(e[1])) / float(e[3])).length()
		if q < best:
			best = q
			d = e[4]
			fresh = e[5]
	var tint := col
	use(CORE, Color.WHITE, 0.25 + 0.5 * fresh, 0.86)
	var n := maxi(1, ceili((g.y - g.x) / 0.5))
	for i in n:
		var a := lerpf(g.x, g.y, float(i) / float(n))
		var b := lerpf(g.x, g.y, float(i + 1) / float(n))
		quad(STONE, s.at(a, ya, -_deep(a, ya, d)), s.at(b, ya, -_deep(b, ya, d)), s.at(b, yb, -_deep(b, yb, d)), s.at(a, yb, -_deep(a, yb, d)),
			Vector2(a, s.top - ya), Vector2(b, s.top - ya), Vector2(b, s.top - yb), Vector2(a, s.top - yb))
	use(TRIM, Color(tint.r, tint.g, tint.b) * (1.12 if fresh > 0.5 else 0.82), h21(g.x, ya), 0.8)
	quad(STONE, s.at(g.x, ya, 0.0), s.at(g.x, ya, -d), s.at(g.x, yb, -d), s.at(g.x, yb, 0.0), Vector2(0.0, yb - ya), Vector2(d, yb - ya), Vector2(d, 0.0), Vector2.ZERO)
	quad(STONE, s.at(g.y, ya, -d), s.at(g.y, ya, 0.0), s.at(g.y, yb, 0.0), s.at(g.y, yb, -d), Vector2(0.0, yb - ya), Vector2(d, yb - ya), Vector2(d, 0.0), Vector2.ZERO)
	for p: Vector2 in _less(g.x, g.y, over):
		col.a = 0.5
		quad(STONE, s.at(p.x, yb, -d), s.at(p.x, yb, 0.0), s.at(p.y, yb, 0.0), s.at(p.y, yb, -d), Vector2(p.x, 0.0), Vector2(p.x, d), Vector2(p.y, d), Vector2(p.y, 0.0))
	col.a = 1.0
	for p: Vector2 in _less(g.x, g.y, under):
		quad(STONE, s.at(p.x, ya, 0.0), s.at(p.x, ya, -d), s.at(p.y, ya, -d), s.at(p.y, ya, 0.0), Vector2(p.x, 0.0), Vector2(p.x, d), Vector2(p.y, d), Vector2(p.y, 0.0))

# A flat shape with a front and a back: `pts` (x, y) counter-clockwise from the
# front, `deep` from front to back, its front at xf's +z. Convex. UV down from
# `top` if it is given.
func prism(mat: int, pts: PackedVector2Array, deep: float, xf: Transform3D, back := true) -> void:
	var f0 := frame
	frame = f0 * xf
	var h := deep * 0.5
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for p in pts:
		a.append(Vector3(p.x, p.y, h))
		b.append(Vector3(p.x, p.y, -h))
	face(mat, a)
	if back:
		var c := PackedVector3Array([b[0]])        # (a fan from the same corner)
		for i in range(b.size() - 1, 0, -1):
			c.append(b[i])
		face(mat, c)
	var m := pts.size()
	for i in m:
		var j := (i + 1) % m
		var l := pts[i].distance_to(pts[j])
		quad(mat, a[i], b[i], b[j], a[j], Vector2(0.0, 0.0), Vector2(0.0, deep), Vector2(l, deep), Vector2(l, 0.0))
	frame = f0

# A moulding along a side at height y: `sec` its section from its foot up, each
# point [out, up]; its ends shut.
func course(s: Front, u0: float, u1: float, y: float, sec: PackedVector2Array, mat := STONE, mitred := false) -> void:
	var step := _arc(s)
	var down := PackedFloat32Array()
	down.resize(sec.size())
	for j in range(sec.size() - 2, -1, -1):
		down[j] = down[j + 1] + sec[j].distance_to(sec[j + 1])
	var a := u0
	while a < u1 - 0.0005:
		var b := minf(u1, (floorf(a / step + 0.001) + 1.0) * step) if s.r > 0.0 else u1
		var wa := s.way(a)
		var wb := s.way(b)
		for j in sec.size() - 1:
			var p := sec[j]
			var q := sec[j + 1]
			var f := Vector2(q.y - p.y, -(q.x - p.x)).normalized()
			var na := wa * f.x + Vector3.UP * f.y
			var nb := wb * f.x + Vector3.UP * f.y
			# (mitred: it runs on to meet the next side's at a square corner)
			var mp := p.x if mitred else 0.0
			var mq := q.x if mitred else 0.0
			quad_n(mat, s.at(a - mp, y + p.y, p.x), s.at(b + mp, y + p.y, p.x), s.at(b + mq, y + q.y, q.x), s.at(a - mq, y + q.y, q.x), na, nb, nb, na,
				Vector2(a, down[j]), Vector2(b, down[j]), Vector2(b, down[j + 1]), Vector2(a, down[j + 1]))
		a = b
	if mitred or (s.r > 0.0 and u1 - u0 > TAU * s.r - 0.01):
		return
	for e in 2:
		var u := u0 if e == 0 else u1
		var pts := PackedVector3Array()
		for q in sec:
			pts.append(s.at(u, y + q.y, q.x))
		if e == 0:
			pts.reverse()
		face(mat, pts)

# ---- arches ----

# A point of an arch, `t` from 0 (its right foot) to 1 (its left), `half` across
# and `rise` high over its springing; `point` how far it comes to a point.
static func bend(t: float, half: float, rise: float, point := 0.0) -> Vector2:
	var a := PI * t
	var p := Vector2(cos(a) * half, sin(a) * rise)
	if point > 0.0:
		p.y = lerpf(p.y, rise * (1.0 - pow(absf(cos(a)), 1.6)) * (1.0 + 0.10 * point), point)
	return p

# The wall over an arch in a side, from its springing `y0` up to `y1`.
func over_arch(s: Front, uc: float, half: float, y0: float, rise: float, y1: float, n := 16, point := 0.0) -> void:
	for i in n:
		var a := bend(float(i + 1) / float(n), half, rise, point)
		var b := bend(float(i) / float(n), half, rise, point)
		quad(STONE, s.at(uc + a.x, y0 + a.y), s.at(uc + b.x, y0 + b.y), s.at(uc + b.x, y1), s.at(uc + a.x, y1),
			Vector2(uc + a.x, s.top - y0 - a.y), Vector2(uc + b.x, s.top - y0 - b.y), Vector2(uc + b.x, s.top - y1), Vector2(uc + a.x, s.top - y1))

# The ring of stones round an arch: two of stone to one of brick, turn about,
# `band` wide, standing `out` off the wall and `deep` into it.
func ring(s: Front, uc: float, half: float, y0: float, rise: float, band: float, out: float, deep: float, n := 17, point := 0.0, laced := true) -> void:
	var c0 := col
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var a := bend(t0, half, rise, point)
		var b := bend(t1, half, rise, point)
		var big := 1.18 if i * 2 + 1 == n else 1.0 + 0.05 * (h21(uc + float(i), y0) - 0.5)
		var da := _off(t0, half, rise, point)
		var db := _off(t1, half, rise, point)
		var c := b + db * band * big
		var d := a + da * band * big
		var red := laced and i % 3 == 1 and i * 2 + 1 != n
		use(BRICK if red else TRIM, Color.WHITE if red else c0, h21(float(i), uc * 3.0 + y0), 1.0)
		var g := 0.012
		var shr := (a + b + c + d) * 0.25
		var pa := a + (shr - a).normalized() * g
		var pb := b + (shr - b).normalized() * g
		var pc := c + (shr - c).normalized() * g
		var pd := d + (shr - d).normalized() * g
		var o1 := out - (0.012 if red else 0.0)
		var f := func(p: Vector2, q: float) -> Vector3: return s.at(uc + p.x, y0 + p.y, q)
		var la := a.distance_to(b)
		quad(STONE, f.call(pa, o1), f.call(pd, o1), f.call(pc, o1), f.call(pb, o1), Vector2(0.0, band), Vector2(0.0, 0.0), Vector2(la, 0.0), Vector2(la, band))
		quad(STONE, f.call(pd, o1), f.call(pd, 0.0), f.call(pc, 0.0), f.call(pc, o1), Vector2(0.0, 0.0), Vector2(0.0, out), Vector2(la, out), Vector2(la, 0.0))
		col.a = 0.7
		quad(STONE, f.call(pb, o1), f.call(pb, -deep), f.call(pa, -deep), f.call(pa, o1), Vector2(la, 0.0), Vector2(la, out + deep), Vector2(0.0, out + deep), Vector2(0.0, 0.0))
		col.a = 1.0
	col = c0

static func _off(t: float, half: float, rise: float, point: float) -> Vector2:
	var e := 0.002
	var p := bend(maxf(t - e, 0.0), half, rise, point)
	var q := bend(minf(t + e, 1.0), half, rise, point)
	var d := (q - p).normalized()
	return Vector2(d.y, -d.x)

# The underside of an arch from `from` behind the face of one side straight back to `deep`.
func soffit(s: Front, uc: float, half: float, y0: float, rise: float, deep: float, n := 16, point := 0.0, dark := 0.75, from := 0.0) -> void:
	var c0 := col
	var run := 0.0
	var ax := s.across(uc)
	for i in n:
		var a := bend(float(i) / float(n), half, rise, point)
		var b := bend(float(i + 1) / float(n), half, rise, point)
		var l := a.distance_to(b)
		var na := -_off(float(i) / float(n), half, rise, point)
		var nb := -_off(float(i + 1) / float(n), half, rise, point)
		col = Color(c0.r, c0.g, c0.b, dark)
		quad_n(STONE, s.at(uc + b.x, y0 + b.y, -from), s.at(uc + b.x, y0 + b.y, -deep), s.at(uc + a.x, y0 + a.y, -deep), s.at(uc + a.x, y0 + a.y, -from),
			ax * nb.x + Vector3.UP * nb.y, ax * nb.x + Vector3.UP * nb.y, ax * na.x + Vector3.UP * na.y, ax * na.x + Vector3.UP * na.y,
			Vector2(0.0, run + l), Vector2(deep, run + l), Vector2(deep, run), Vector2(0.0, run))
		run += l
	col = c0

# The sides of an opening, `deep` back from a side's face.
func jambs(s: Front, uc: float, half: float, y0: float, y1: float, deep: float, dark := 0.8) -> void:
	var c0 := col
	col = Color(c0.r, c0.g, c0.b, dark)
	for e: float in [-1.0, 1.0]:
		var u := uc + e * half
		var a := s.at(u, y0, 0.0)
		var b := s.at(u, y0, -deep)
		var c := s.at(u, y1, -deep)
		var d := s.at(u, y1, 0.0)
		if e < 0.0:
			quad(STONE, a, b, c, d, Vector2(0.0, y1 - y0), Vector2(deep, y1 - y0), Vector2(deep, 0.0), Vector2.ZERO)
		else:
			quad(STONE, b, a, d, c, Vector2(0.0, y1 - y0), Vector2(deep, y1 - y0), Vector2(deep, 0.0), Vector2.ZERO)
	col = c0

# Dressed stones up the corner of an opening or a pier, long and short turn
# about, `out` proud of the face. `way` which side of u they lie on.
func quoins(s: Front, u: float, way_: float, y0: float, y1: float, out := 0.03, long := 0.62, short := 0.36) -> void:
	var y := y0
	var i := 0
	var c0 := col
	while y < y1 - 0.05:
		var h := minf(COURSE * (2.0 if i % 2 == 0 else 1.0), y1 - y)
		var w := long if i % 2 == 0 else short
		use(TRIM, c0, h21(u + float(i), y0), 1.0)
		var m := s.frame(u + way_ * w * 0.5, y + h * 0.5, out * 0.5)
		box(STONE, Vector3(w, h - 0.012, out + 0.04), m, 0.012)
		y += h
		i += 1
	col = c0

# ---- what has come down ----

# A face whose top and foot both wander: at each of `us` (in order) it runs
# from `lo` up to `hi`.
func skirt(s: Front, us: PackedFloat32Array, lo: PackedFloat32Array, hi: PackedFloat32Array, out := 0.0) -> void:
	for i in us.size() - 1:
		var a := us[i]
		var b := us[i + 1]
		if b - a < 0.001 or (hi[i] - lo[i] < 0.004 and hi[i + 1] - lo[i + 1] < 0.004):
			continue
		quad(STONE, s.at(a, lo[i], out), s.at(b, lo[i + 1], out), s.at(b, hi[i + 1], out), s.at(a, hi[i], out),
			Vector2(a, s.top - lo[i]), Vector2(b, s.top - lo[i + 1]), Vector2(b, s.top - hi[i + 1]), Vector2(a, s.top - hi[i]))

# A length of wall broken off along its top, stone by stone: both its faces, the
# rubble in it, the ends where it steps. `high` gives how high it stands at u.
func ragged(s: Front, u0: float, u1: float, y0: float, thick: float, high: Callable, wide := 0.6) -> void:
	var n := maxi(1, roundi((u1 - u0) / wide))
	var tint := col
	var kd := kind
	var was := y0
	for i in n + 1:
		var a := lerpf(u0, u1, float(i) / float(n))
		var b := lerpf(u0, u1, float(i + 1) / float(n))
		var y := y0
		if i < n:
			y = maxf(y0, roundf(float(high.call((a + b) * 0.5)) / COURSE) * COURSE)
		if absf(y - was) > 0.01:
			use(CORE, Color.WHITE, 0.3, 0.92)
			var lo := minf(y, was)
			var hi := maxf(y, was)
			if y > was:
				quad(STONE, s.at(a, lo, -thick), s.at(a, lo, 0.0), s.at(a, hi, 0.0), s.at(a, hi, -thick), Vector2(0.0, hi - lo), Vector2(thick, hi - lo), Vector2(thick, 0.0), Vector2.ZERO)
			else:
				quad(STONE, s.at(a, lo, 0.0), s.at(a, lo, -thick), s.at(a, hi, -thick), s.at(a, hi, 0.0), Vector2(0.0, hi - lo), Vector2(thick, hi - lo), Vector2(thick, 0.0), Vector2.ZERO)
		was = y
		if i == n or y <= y0 + 0.01:
			continue
		kind = kd
		col = tint
		stretch(s, a, b, y0, y)
		quad(STONE, s.at(b, y0, -thick), s.at(a, y0, -thick), s.at(a, y, -thick), s.at(b, y, -thick), Vector2(-b, s.top - y0), Vector2(-a, s.top - y0), Vector2(-a, s.top - y), Vector2(-b, s.top - y))
		use(CORE, Color.WHITE, 0.3, 0.95)
		var m := y - 0.10 + 0.16 * sin(a * 5.1)
		quad(STONE, s.at(a, y, 0.0), s.at(b, y, 0.0), s.at(b, m, -thick * 0.5), s.at(a, m, -thick * 0.5), Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, thick * 0.5), Vector2(a, thick * 0.5))
		quad(STONE, s.at(a, m, -thick * 0.5), s.at(b, m, -thick * 0.5), s.at(b, y, -thick), s.at(a, y, -thick), Vector2(a, thick * 0.5), Vector2(b, thick * 0.5), Vector2(b, thick), Vector2(a, thick))
	kind = kd
	col = tint

# The Causeway's broken lumps, mapped to be stone.
static var _stones: Array[Shape] = []
static func stones() -> Array[Shape]:
	if not _stones.is_empty():
		return _stones
	for l: Shape in lumps():
		var sh := Shape.new()
		sh.v = l.v
		sh.n = l.n
		sh.i = l.i
		for q in l.v.size():
			var a := l.n[q].abs()
			var p := l.v[q]
			sh.t.append(Vector2(p.z, p.y) if a.x > a.y and a.x > a.z else (Vector2(p.x, p.z) if a.y > a.z else Vector2(p.x, p.y)))
		_stones.append(sh)
	return _stones

# A lump of the wall's inside, or a stone broken out of its face.
func stone(size: Vector3, xf: Transform3D, which: int, broken := false, fresh := 0.0, tint := Color.WHITE, open := 0.95) -> void:
	use(CORE if broken else TRIM, tint, 0.25 + 0.5 * fresh if broken else h21(float(which), size.x * 31.0), open)
	put(STONE, stones()[posmod(which, LUMPS)], xf * Transform3D(Basis.from_scale(size), Vector3.ZERO))

# Fallen masonry: a heap `high` over an oval `half` across, `flat` of it level at
# its top; rubble, and the wall's own stones lying over it. `h_at` (x, z) is the
# ground it lies on. `square` 2 an oval, more of it nearer a box's plan.
func heap(c: Vector3, half: Vector2, high: float, flat: float, rng: RandomNumberGenerator, fresh := 0.0, lay := 1.0, yaw := 0.0, square := 2.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var out := func(a: float) -> Vector2:
		return Vector2(cos(a), sin(a)) / pow(pow(absf(cos(a)), square) + pow(absf(sin(a)), square), 1.0 / square)
	var far := func(q: Vector2) -> float:
		return pow(pow(absf(q.x), square) + pow(absf(q.y), square), 1.0 / square)
	var up := func(q: Vector2) -> float:
		var r: float = far.call(q)
		var t := clampf((r - flat) / (1.0 - flat), 0.0, 1.0)
		return high * (1.0 - t) + (h21(q.x * 57.0 + 90.0, q.y * 57.0 + 90.0) - 0.5) * 0.22 * minf(high, 1.4) * (1.0 - t * 0.7)
	const RINGS := 7
	var sides := maxi(14, int((half.x + half.y) * 2.6))
	var rows: Array = []
	for i in RINGS + 1:
		var row := PackedVector3Array()
		for j in sides + 1:
			var a := TAU * float(j % sides) / float(sides)
			var r := float(i) / float(RINGS) * (1.0 + (0.10 * sin(a * 3.0 + c.x) + 0.07 * sin(a * 7.0 + c.z)) * float(i) / float(RINGS))
			var q: Vector2 = (out.call(a) as Vector2) * r
			row.append(c + b * Vector3(q.x * half.x, float(up.call(q)) if i < RINGS else -0.15, q.y * half.y))
		rows.append(row)
	use(CORE, Color.WHITE, 0.25 + 0.5 * fresh, 0.95)
	for i in RINGS:
		for j in sides:
			var p0: Vector3 = rows[i][j]
			var p1: Vector3 = rows[i][j + 1]
			var p2: Vector3 = rows[i + 1][j + 1]
			var p3: Vector3 = rows[i + 1][j]
			quad(STONE, p0, p1, p2, p3, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(p2.x, p2.z), Vector2(p3.x, p3.z))
	var many := int(half.x * half.y * 3.0 * lay)
	for i in many:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.12
		var q: Vector2 = (out.call(a) as Vector2) * r
		var s := rng.randf_range(0.28, 0.75) * (1.0 if rng.randf() < 0.8 else 1.6)
		var p := c + b * Vector3(q.x * half.x, maxf(float(up.call(q)), 0.0) + s * 0.1, q.y * half.y)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
		if rng.randf() < 0.45:
			use(TRIM, Color(0.96, 0.96, 0.96) * rng.randf_range(0.8, 1.1), rng.randf(), 0.95)
			box(STONE, Vector3(s * 1.25, minf(s * 0.62, 0.34), s * 0.8), Transform3D(turn, p), 0.03)
		else:
			stone(Vector3(s * 1.2, s * 0.8, s), Transform3D(turn, p), rng.randi(), rng.randf() < 0.6, fresh)

func commit(parent: Node3D) -> void:
	super(parent)
