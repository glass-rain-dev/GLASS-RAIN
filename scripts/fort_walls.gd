extends RefCounted
# ---------------------------------------------------------------------------
# The Stronghold's castle (fort_art.gd says what stands where): seven hundred
# years old, Lavonese, and falling down. Pale stone laced with brick, a smooth
# battered foot, galleries carried out on little arches under the battlements,
# round arches of brick and stone turn about, drum towers under slates, some
# of them down to their rafters. Everything is made solid (fk) and drawn (k,
# fort_kit.gd) side by side.
#
# A cut is a hole in a face: [what, u, half across, foot, springing, rise, how
# deep]. A scar is stone fallen off one (fort_kit.gd `wall`).
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/fort_kit.gd")
const Front = Kit.Front
const S := Kit.STONE
enum {WAY, WINDOW, SLIT, BLIND, DOOR}
const JUT := 0.62          # how far the galleries stand out from the walls
const SILL := 0.6          # the battlements' sills over the walk...
const MERLON := 1.75       # ...and their tops
const FOOT := 6.6          # how high the battered foot goes up a wall
const WARM := Color(1.05, 0.985, 0.90)
const COOL := Color(0.92, 0.955, 1.0)

var art: RefCounted
var k: Kit
var fk: RefCounted
var tint := Color.WHITE
var flights: Array = []    # main.gd `flights`' entries for the stairs built here

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	fk = art.fk

func _dice(key: int, s: float) -> RandomNumberGenerator:
	return art.dice(key, s)

# ------------------------------------------------------------- the pieces ----

# A stretch of a face with holes cut in it.
func front(s: Front, u0: float, u1: float, y0: float, y1: float, cuts: Array, scars: Array = []) -> void:
	if u1 - u0 < 0.004 or y1 - y0 < 0.004:
		return
	var here: Array = []
	var big: Array = []
	for c: Array in cuts:
		if float(c[1]) + float(c[2]) > u0 + 0.001 and float(c[1]) - float(c[2]) < u1 - 0.001 and float(c[3]) < y1 - 0.001 and float(c[4]) + float(c[5]) > y0 + 0.001:
			here.append(c)
			if big.is_empty() or float(c[2]) > float(big[2]):
				big = c
	k.use(Kit.WALL, tint)
	if big.is_empty():
		k.wall(s, u0, u1, y0, y1, scars)
		return
	var a := float(big[1]) - float(big[2])
	var b := float(big[1]) + float(big[2])
	var ys: float = big[4]
	var over := minf(y1, ceilf((ys + float(big[5]) + 0.06) / Kit.COURSE) * Kit.COURSE)
	front(s, u0, a, y0, y1, here, scars)
	front(s, b, u1, y0, y1, here, scars)
	front(s, a, b, y0, big[3], here, scars)
	k.use(Kit.WALL, tint)
	if float(big[5]) > 0.01:
		k.over_arch(s, big[1], big[2], ys, big[5], over, 22 if float(big[2]) > 2.0 else 10)
	else:
		k.stretch(s, a, b, ys, over)
	front(s, a, b, over, y1, here, scars)

# What a hole is dressed with: its sides and its head, the ring of stones round
# it, and what is behind it.
func dress(s: Front, c: Array) -> void:
	var what: int = c[0]
	var u: float = c[1]
	var h: float = c[2]
	var y0: float = c[3]
	var ys: float = c[4]
	var rise: float = c[5]
	var deep: float = c[6]
	k.use(Kit.TRIM, tint)
	match what:
		WAY:
			var n := 27 if h > 3.0 else 19
			k.ring(s, u, h, ys, rise, 0.62 if h > 3.0 else 0.5, 0.07, 0.5, n)
			for e: float in [-1.0, 1.0]:
				k.quoins(s, u + e * h, e, y0, ys, 0.06, 0.95, 0.55)
			if deep > 0.0:
				k.use(Kit.WALL, tint)
				k.jambs(s, u, h, y0, ys, deep, 0.72)
				k.use(Kit.BRICK, Color.WHITE, 0.4)
				k.soffit(s, u, h, ys, rise, deep, 20, 0.0, 0.62, 0.5)
		WINDOW:
			k.jambs(s, u, h, y0, ys, deep, 0.6)
			k.soffit(s, u, h, ys, rise, deep, 8, 0.0, 0.5, 0.2)
			k.use(Kit.VOID)
			k.stretch(s, u - h, u + h, y0, ys + rise, -deep)
			k.use(Kit.TRIM, tint)
			k.ring(s, u, h, ys, rise, 0.24, 0.045, 0.2, 9)
			k.use(Kit.TRIM, tint * 1.05, 0.7)
			k.box(S, Vector3(h * 2.0 + 0.5, 0.18, 0.46), s.frame(u, y0 - 0.09, 0.02), 0.03)
		SLIT:
			k.jambs(s, u, h, y0, ys, deep, 0.45)
			k.use(Kit.VOID)
			k.stretch(s, u - h, u + h, y0, ys, -deep)
			for e: float in [-1.0, 1.0]:
				var y := y0
				var i := 0
				while y < ys - 0.1:
					var w := 0.42 if i % 2 == 0 else 0.26
					k.use(Kit.TRIM, tint * 1.04, k.h21(u + float(i) * 3.0, y + e))
					k.box(S, Vector3(w, 0.44, 0.10), s.frame(u + e * (h + w * 0.5), y + 0.225, 0.0), 0.015)
					y += 0.45
					i += 1
			k.use(Kit.TRIM, tint * 1.05, 0.8)
			k.box(S, Vector3(0.86, 0.3, 0.14), s.frame(u, ys + 0.15, 0.0), 0.02)
			k.box(S, Vector3(0.70, 0.2, 0.2), s.frame(u, y0 - 0.1, 0.0), 0.02)
		BLIND:
			# an arch that carries what is over it, filled in under with whatever came
			k.jambs(s, u, h, y0, ys, deep, 0.7)
			k.soffit(s, u, h, ys, rise, deep, 14, 0.0, 0.6, 0.12)
			k.use(Kit.CORE, Color(0.92, 0.90, 0.88), 0.25)
			k.stretch(s, u - h, u + h, y0, ys, -deep)
			_lunette(s, u, h, ys, rise, -deep)
			k.use(Kit.TRIM, tint)
			k.ring(s, u, h, ys, rise, 0.4, 0.03, 0.12, 15)

# The half round under an arch, flat, `out` off the face.
func _lunette(s: Front, u: float, h: float, ys: float, rise: float, out: float) -> void:
	for i in 12:
		var a := k.bend(float(i + 1) / 12.0, h, rise)
		var b := k.bend(float(i) / 12.0, h, rise)
		k.quad(S, s.at(u + a.x, ys, out), s.at(u + b.x, ys, out), s.at(u + b.x, ys + b.y, out), s.at(u + a.x, ys + a.y, out),
			Vector2(u + a.x, s.top - ys), Vector2(u + b.x, s.top - ys), Vector2(u + b.x, s.top - ys - b.y), Vector2(u + a.x, s.top - ys - a.y))

static func slit(u: float, y: float) -> Array:
	return [SLIT, u, 0.11, y, y + 1.8, 0.0, 0.55]

static func window(u: float, y: float, h := 0.55, tall := 1.7) -> Array:
	return [WINDOW, u, h, y, y + tall, h, 0.7]

# Two lights under one arch, a shaft between them.
func twin(s: Front, u: float, y: float, cuts: Array, h := 0.5, tall := 1.7) -> void:
	cuts.append(window(u - h - 0.14, y, h, tall))
	cuts.append(window(u + h + 0.14, y, h, tall))
	k.use(Kit.TRIM, Color(1.1, 1.08, 1.04), 0.8)
	var at := s.frame(u, y, 0.10)
	k.turned(S, PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.17, 0.1), Vector2(0.11, 0.18), Vector2(0.10, tall - 0.3), Vector2(0.14, tall - 0.24), Vector2(0.2, tall - 0.02), Vector2(0.2, tall + 0.08)]), at, 10)
	k.use(Kit.TRIM, tint)
	k.ring(s, u, h * 2.0 + 0.48, y + tall + 0.1, h * 2.0 + 0.30, 0.26, 0.05, 0.05, 17)

const ROLL := [Vector2(0.0, -0.17), Vector2(0.09, -0.15), Vector2(0.16, -0.07), Vector2(0.17, 0.04), Vector2(0.11, 0.13), Vector2(0.0, 0.17)]
const DRIP := [Vector2(0.0, -0.2), Vector2(0.05, -0.18), Vector2(0.17, -0.02), Vector2(0.19, 0.05), Vector2(0.0, 0.22)]

func string(s: Front, u0: float, u1: float, y: float, sec: Array = DRIP, mitred := false) -> void:
	k.use(Kit.TRIM, tint * 1.04, 0.6)
	k.course(s, u0, u1, y, PackedVector2Array(sec), S, mitred)

# The same face stood `out` further out, and what a metre along it has become.
static func proud(s: Front, out: float) -> Array:
	var f := Front.new()
	f.x = s.x
	f.n = s.n
	f.top = s.top
	if s.r > 0.0:
		f.o = s.o
		f.r = s.r + out
		return [f, f.r / s.r]
	f.o = s.o + s.n * out
	return [f, 1.0]

# The head of a wall, its walk at `y`: a gallery stood out from the face on
# corbels and little arches, and its battlements. `gone` [from, to] what is off
# it; `worn` how much of the rest is.
func parapet(s: Front, u0: float, u1: float, y: float, gone: Array = [], worn := 0.3, solid := true, corbels := true, ends := true) -> void:
	var n := maxi(2, roundi((u1 - u0) / 3.0) * 2)
	var w := (u1 - u0) / float(n)
	var pr := proud(s, JUT)
	var f: Front = pr[0]
	var m: float = pr[1]
	f.top = y + SILL
	var half := w * m * 0.5 - 0.21
	var rise := minf(half * 0.9, 0.5)
	var rng := _dice(31, u0 + s.top * 7.0 + s.n.x * 3.0 + s.o.x)
	var off := func(u: float) -> bool:
		for g: Vector2 in gone:
			if u > g.x and u < g.y:
				return true
		return false
	var c0 := tint
	for i in n + 1:
		var u := u0 + w * float(i)
		var here := not bool(off.call(u))
		if corbels and (ends or (i > 0 and i < n)) and (here or rng.randf() < 0.6):
			k.use(Kit.TRIM, tint * 1.03, rng.randf(), 0.85)
			_corbel(s, u, y - 1.55)
		if i == n:
			break
		var uc := (u + w * 0.5) * m
		if bool(off.call(u + w * 0.5)):
			continue
		var ua := u * m
		var ub := (u + w) * m
		k.use(Kit.WALL, tint)
		if corbels:
			k.stretch(f, ua, uc - half, y - 1.55, y - 0.9)
			k.stretch(f, uc + half, ub, y - 1.55, y - 0.9)
			k.over_arch(f, uc, half, y - 1.55, rise, y - 0.9, 8)
			k.use(Kit.BRICK, Color.WHITE, 0.5)
			k.soffit(f, uc, half, y - 1.55, rise, JUT, 7, 0.0, 0.42)
			k.ring(f, uc, half, y - 1.55, rise, 0.13, 0.015, 0.0, 9, 0.0, false)
		k.use(Kit.WALL, tint)
		k.stretch(f, ua, ub, y - 0.9 if corbels else y - 1.2, y + SILL)
		# its inside, and the top of the sill
		k.quad(S, f.at(ub, y, -0.55), f.at(ua, y, -0.55), f.at(ua, y + SILL, -0.55), f.at(ub, y + SILL, -0.55), Vector2(-ub, SILL), Vector2(-ua, SILL), Vector2(-ua, 0.0), Vector2(-ub, 0.0))
		k.use(Kit.TRIM, tint * 1.02, rng.randf())
		k.quad(S, f.at(ua, y + SILL, 0.0), f.at(ub, y + SILL, 0.0), f.at(ub, y + SILL, -0.55), f.at(ua, y + SILL, -0.55), Vector2(ua, 0.0), Vector2(ub, 0.0), Vector2(ub, 0.55), Vector2(ua, 0.55))
		if solid and not (s.r <= 0.0 and i % 2 == 1 and not bool(off.call(u - w * 0.5))):
			var both := s.r <= 0.0 and i + 1 < n and not bool(off.call(u + w * 1.5))
			var len := (w * 2.0 if both else w) * m
			fk.collide_box(Vector3(len + 0.02, SILL + 1.0, 0.55), f.frame(ua + len * 0.5, y + (SILL - 1.0) * 0.5, -0.275))
		if i % 2 == 1:
			continue
		var roll := rng.randf()
		var chance := rng.randf()
		if roll < worn * 0.45:
			continue
		var tall := MERLON - SILL
		if roll < worn:
			tall *= rng.randf_range(0.3, 0.75)
		var um := uc + (w * 0.5) * m
		um = minf(um, u1 * m - 0.8)
		k.use(Kit.WALL, tint, chance)
		var at := f.frame(um, y + SILL + tall * 0.5, -0.275)
		k.box(S, Vector3(1.56, tall, 0.55), at, 0.03)
		if solid:
			fk.collide_box(Vector3(1.56, tall, 0.55), at)
		if roll >= worn:
			if rng.randf() < 0.62:
				k.use(Kit.TRIM, tint * 1.08, chance)
				k.prism(S, PackedVector2Array([Vector2(-0.38, 0.0), Vector2(0.38, 0.0), Vector2(0.38, 0.09), Vector2(0.0, 0.26), Vector2(-0.38, 0.09)]), 1.72,
					Transform3D(Basis(f.way(um), Vector3.UP, f.way(um).cross(Vector3.UP)), f.at(um, y + MERLON - 0.01, -0.275)))
			if rng.randf() < 0.4:
				k.use(Kit.VOID)
				k.quad(S, f.at(um - 0.045, y + SILL + 0.35, 0.004), f.at(um + 0.045, y + SILL + 0.35, 0.004), f.at(um + 0.045, y + SILL + 0.95, 0.004), f.at(um - 0.045, y + SILL + 0.95, 0.004))
	tint = c0
	for g: Vector2 in gone:
		# the broken ends of it, and stumps along the edge
		var u := g.x
		while u < g.y:
			var l := rng.randf_range(0.5, 1.1)
			k.use(Kit.CORE, Color.WHITE, 0.3)
			k.box(S, Vector3(l, rng.randf_range(0.2, 0.75), 0.7), s.frame(u + l * 0.5, y - 0.12, -0.2 + rng.randf_range(-0.1, 0.16)), 0.05)
			u += l
	if not gone.is_empty():
		k.use(Kit.CORE, Color.WHITE, 0.3)
	k.use(Kit.TRIM, tint * 1.05, 0.6)
	var at_u := u0
	var cuts: Array = gone.duplicate()
	cuts.append(Vector2(u1, u1))
	for g: Vector2 in cuts:
		if g.x > at_u + 0.05:
			k.course(f, at_u * m, g.x * m, y - 0.02, PackedVector2Array([Vector2(0.0, -0.13), Vector2(0.09, -0.08), Vector2(0.11, 0.03), Vector2(0.0, 0.12)]), S, not ends and gone.is_empty())
			for e in 2:
				var u := at_u if e == 0 else g.x
				if (e == 0 and at_u > u0) or (e == 1 and g.x < u1):
					k.use(Kit.CORE, Color.WHITE, 0.3)
					k.box(S, Vector3(0.10, SILL + 0.9, 0.56), f.frame(u * m, y + (SILL - 0.9) * 0.5, -0.29), 0.02)
					k.use(Kit.TRIM, tint * 1.05, 0.6)
		at_u = maxf(at_u, g.y)

# A bracket out of the face, its head at `y`, in three swells.
func _corbel(s: Front, u: float, y: float) -> void:
	var w := s.way(u)
	k.prism(S, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, -0.95), Vector2(0.10, -0.92), Vector2(0.20, -0.78), Vector2(0.22, -0.66), Vector2(0.36, -0.60), Vector2(0.43, -0.46), Vector2(0.44, -0.34), Vector2(0.57, -0.28), Vector2(0.63, -0.14), Vector2(0.64, 0.0)]),
		0.42, Transform3D(Basis(w, Vector3.UP, w.cross(Vector3.UP)), s.at(u, y)))

# The smooth slope a wall stands on: `foot` out at the ground, dying into the
# face at `y1` under a roll of stone.
func batter(s: Front, u0: float, u1: float, y1 := FOOT, foot := 4.7, low := -0.4, solid := true, turn := 0.0) -> void:
	var run := Vector2(foot, y1 - low).length()
	var n := maxi(1, ceili((u1 - u0) / (8.0 if s.r <= 0.0 else TAU * s.r / 34.0)))
	var up := foot / run
	var out := (y1 - low) / run
	k.use(Kit.GLACIS, tint)
	for i in n:
		# (`turn`: at a square corner it meets the next side's, head and foot)
		var a := lerpf(u0 - minf(turn, 0.1), u1 + minf(turn, 0.1), float(i) / float(n))
		var b := lerpf(u0 - minf(turn, 0.1), u1 + minf(turn, 0.1), float(i + 1) / float(n))
		var na := s.way(a) * out + Vector3.UP * up
		var nb := s.way(b) * out + Vector3.UP * up
		var wide := 1.0 if s.r <= 0.0 else (s.r + foot * 0.5) / s.r
		var la := lerpf(u0 - turn, u1 + turn, float(i) / float(n))
		var lb := lerpf(u0 - turn, u1 + turn, float(i + 1) / float(n))
		k.quad_n(S, s.at(la, low, foot), s.at(lb, low, foot), s.at(b, y1, 0.1), s.at(a, y1, 0.1), na, nb, nb, na,
			Vector2(la * wide, run), Vector2(lb * wide, run), Vector2(b * wide, 0.0), Vector2(a * wide, 0.0))
	if s.r <= 0.0:
		for e in (2 if turn == 0.0 else 0):
			var u := u0 if e == 0 else u1
			var p := PackedVector3Array([s.at(u, low, 0.0), s.at(u, low, foot), s.at(u, y1, 0.1), s.at(u, y1, 0.0)])
			if e == 0:
				p.reverse()
			k.use(Kit.WALL, tint)
			k.face(S, p)
		if solid:
			fk.collide_hull(PackedVector3Array([s.at(u0, low, -0.3), s.at(u1, low, -0.3), s.at(u0 - turn, low, foot), s.at(u1 + turn, low, foot),
				s.at(u0, y1, 0.12), s.at(u1, y1, 0.12), s.at(u0, y1, -0.3), s.at(u1, y1, -0.3)]))
	k.use(Kit.TRIM, tint * 1.08, 0.7)
	k.course(s, u0, u1, y1 + 0.12, PackedVector2Array([Vector2(0.0, -0.3), Vector2(0.2, -0.24), Vector2(0.33, -0.1), Vector2(0.34, 0.08), Vector2(0.22, 0.24), Vector2(0.0, 0.3)]), S, turn > 0.0)

# A strip of the wall stood forward, from its foot up to a slope under the gallery.
func pilaster(s: Front, u: float, y0: float, y1: float, wide := 1.7, out := 0.55) -> void:
	k.use(Kit.WALL, tint)
	var h := wide * 0.5
	k.stretch(s, u - h, u + h, y0, y1, out)
	for e: float in [-1.0, 1.0]:
		var ue := u + e * h
		var a := s.at(ue, y0, out)
		var b := s.at(ue, y0, 0.0)
		var c := s.at(ue, y1 + 0.55, 0.0)
		var d := s.at(ue, y1, out)
		var l := y1 - y0
		if e > 0.0:
			k.quad(S, a, b, c, d, Vector2(0.0, l), Vector2(out, l), Vector2(out, -0.55), Vector2.ZERO)
		else:
			k.quad(S, b, a, d, c, Vector2(0.0, l), Vector2(out, l), Vector2(out, 0.0), Vector2(0.0, -0.55))
	k.use(Kit.TRIM, tint * 1.05, 0.6)
	k.quad(S, s.at(u - h - 0.06, y1 - 0.03, out + 0.08), s.at(u + h + 0.06, y1 - 0.03, out + 0.08), s.at(u + h + 0.06, y1 + 0.62, 0.0), s.at(u - h - 0.06, y1 + 0.62, 0.0),
		Vector2(0.0, 0.8), Vector2(wide, 0.8), Vector2(wide, 0.0), Vector2.ZERO)
	fk.collide_box(Vector3(wide, y1 - y0, out), s.frame(u, (y0 + y1) * 0.5, out * 0.5))

# The floor of a wall's head, from its battlements back `deep`.
func walk(s: Front, u0: float, u1: float, y: float, deep: float) -> void:
	k.use(Kit.FLAGS, tint)
	k.quad(S, s.at(u0, y, 0.08), s.at(u1, y, 0.08), s.at(u1, y, -deep), s.at(u0, y, -deep), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, deep), Vector2(u0, deep))

# The scars a stretch of wall has by its age, where nothing else is on it.
func weather(key: int, u0: float, u1: float, y0: float, y1: float, much := 1.0) -> Array:
	var out: Array = []
	var u := u0
	while u < u1:
		var rng := _dice(key, u)
		u += rng.randf_range(3.5, 9.5) / much
		if u > u1:
			break
		var big := rng.randf()
		var hu := lerpf(0.5, 2.6, big * big)
		out.append([u, lerpf(y0, y1, rng.randf()), hu, hu * rng.randf_range(0.45, 0.9), rng.randf_range(0.14, 0.24) + hu * 0.03, 0.0])
	return out

# ------------------------------------------------------------ whole walls ----

# A length of curtain wall facing `n`, its middle `mid` out from the castle's:
# made solid with ways through it ([u, half across, springing, rise]), both its
# faces, its foot, its head. What is on it is `opt`'s: foot (runs of battered
# foot), strips, holes outside and in, scars outside and in, gone (off its battlements).
func curtain(n: Vector3, mid: float, thick: float, high: float, u0: float, u1: float, ways: Array, opt := {}) -> void:
	var s := Kit.side(n, n * (mid + thick * 0.5), high)
	var q := Kit.side(-n, n * (mid - thick * 0.5), high)
	var at := u0
	var cuts: Array = []
	var back: Array = []
	var sorted := ways.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in sorted + [[u1, 0.0, 0.0, 0.0]]:
		var a := float(w[0]) - float(w[1])
		if a - at > 0.01:
			fk.collide_box(Vector3(a - at, high + 0.6, thick), s.frame((a + at) * 0.5, (high - 0.6) * 0.5, -thick * 0.5))
		at = float(w[0]) + float(w[1])
		if float(w[1]) <= 0.0:
			break
		cuts.append([WAY, w[0], w[1], 0.0, w[2], w[3], thick])
		back.append([WAY, -float(w[0]), w[1], 0.0, w[2], w[3], 0.0])
		_head(s, w[0], w[1], w[2], w[3], high, thick)
	var outside: Array = cuts + (opt.get("holes", []) as Array)
	var inside: Array = back + (opt.get("inside", []) as Array)
	tint = opt.get("tint", Color.WHITE)
	front(s, u0, u1, 0.0 if opt.get("bare", false) else 0.0, high, outside, opt.get("scars", []))
	front(q, -u1, -u0, 0.0, high, inside, opt.get("worn", []))
	for c: Array in outside:
		dress(s, c)
	for c: Array in inside:
		dress(q, c)
	for r: Vector2 in opt.get("foot", []):
		batter(s, r.x, r.y, opt.get("foot_h", FOOT), opt.get("foot_out", 4.7))
	for u: float in opt.get("strips", []):
		pilaster(s, u, float(opt.get("foot_h", FOOT)) - 1.4, high - 2.9)
	walk(s, u0, u1, high, thick + 0.1)
	string(q, -u1, -u0, high - 0.12)
	for r: Vector2 in opt.get("head", [Vector2(u0, u1)]):
		parapet(s, r.x, r.y, high, opt.get("gone", []), opt.get("ruin", 0.34))

# What is solid over a way through a wall: the wall over its crown, and the
# shoulders of the arch.
func _head(s: Front, u: float, half: float, ys: float, rise: float, high: float, thick: float) -> void:
	var top := ys + rise
	fk.collide_box(Vector3(half * 2.0, high - top, thick), s.frame(u, (high + top) * 0.5, -thick * 0.5))
	for e: float in [-1.0, 1.0]:
		for i in 3:
			var a := Kit.bend(float(i) / 6.0, half, rise)
			var b := Kit.bend(float(i + 1) / 6.0, half, rise)
			var pts := PackedVector3Array()
			for d: float in [0.0, -thick]:
				pts.append(s.at(u + e * a.x, ys + a.y, d))
				pts.append(s.at(u + e * b.x, ys + b.y, d))
				pts.append(s.at(u + e * a.x, top + 0.05, d))
				pts.append(s.at(u + e * b.x, top + 0.05, d))
			fk.collide_hull(pts)

# A square tower or block about c, `half` across, from y0 to y1; `holes` the
# cuts of each side (S, E, N, W), u measured from its middle.
func block(c: Vector3, half: Vector2, y0: float, y1: float, holes: Array = [[], [], [], []], scars: Array = [[], [], [], []], yaw := 0.0) -> Array:
	var out: Array = []
	for i in 4:
		var a := yaw + PI * 0.5 * float(i)
		var n := Vector3(sin(a), 0.0, cos(a))
		var h := half.y if i % 2 == 0 else half.x
		var w := half.x if i % 2 == 0 else half.y
		var s := Kit.side(n, c + n * h, y1)
		var m := c.dot(s.x)
		s.o += s.x * m                         # (u from its own middle)
		front(s, -w, w, y0, y1, holes[i], scars[i])
		for cut: Array in holes[i]:
			dress(s, cut)
		out.append(s)
	return out

# A drum tower: `opt` top (cone, bare its rafters, gone broken off), holes and
# scars by degrees round from the south toward the east, bands, foot.
func tower(c: Vector3, r: float, y0: float, high: float, opt := {}) -> Front:
	var s := Kit.drum(c, r, high)
	k.cell(c)
	tint = opt.get("tint", Color.WHITE)
	var turn := PI * r
	var cuts: Array = []
	for h: Array in opt.get("holes", []):
		var e: Array = h.duplicate()
		e[1] = deg_to_rad(float(h[1])) * r
		cuts.append(e)
	var scars: Array = []
	for h: Array in opt.get("scars", []):
		var e: Array = h.duplicate()
		e[0] = deg_to_rad(float(h[0])) * r
		scars.append(e)
	var top: String = opt.get("top", "cone")
	var whole: float = high if top != "gone" else float(opt.get("whole", high - 6.0))
	front(s, -turn, turn, y0, whole, cuts, scars)
	for e: Array in cuts:
		if float(e[3]) < whole:
			dress(s, e)
	if opt.has("foot"):
		batter(s, -turn, turn, opt["foot"], opt.get("foot_out", 1.3), y0 - 0.4)
	for y: float in opt.get("bands", []):
		string(s, -turn, turn, y)
	if opt.get("solid", true):
		fk.collide_cyl(r, whole - y0 + 0.6, Transform3D(Basis.IDENTITY, c + Vector3(0.0, (whole + y0 - 0.6) * 0.5, 0.0)))
	if top == "gone":
		k.use(Kit.WALL, tint)
		var key: float = opt.get("key", 1.0)
		var lean: float = deg_to_rad(float(opt.get("lean", 0.0))) * r
		k.ragged(s, -turn, turn, whole, 1.1, func(u: float) -> float:
			var d := absf(wrapf((u - lean) / r, -PI, PI)) / PI
			return whole + (high - whole) * clampf(1.08 - d * 1.15 + (Kit.h21(floorf(u * 1.3), key) - 0.5) * 0.34, 0.0, 1.0), 0.62)
		k.use(Kit.CORE, Color(0.7, 0.7, 0.7), 0.3, 0.7)
		k.lid(S, _ring_plan(c, r - 1.0), whole + 0.1)
		return s
	parapet(s, -turn, turn, high, [], opt.get("ruin", 0.25), opt.get("solid", true))
	k.use(Kit.FLAGS, tint, 0.5, 0.8)
	k.lid(S, _ring_plan(c, r + 0.1), high)
	roof(c + Vector3(0.0, high, 0.0), r + JUT - 0.62, top, opt.get("pitch", 2.15))
	return s

static func _ring_plan(c: Vector3, r: float, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		out.append(Vector2(c.x + sin(a) * r, c.z + cos(a) * r))
	return out

# An outwork a quarter turned, its points to the south, east, north and west:
# `half` from its middle to its faces, its floor at `high`. `out` which faces
# (0 south-east, 1 north-east, 2 north-west, 3 south-west) stand on a sloped
# foot; `points` a turret for each point that has one (0 south, 1 east, 2 north,
# 3 west): [its slates, how high].
func diamond(c: Vector3, half: float, y0: float, high: float, out: Array, points: Dictionary, opt := {}) -> void:
	k.cell(c)
	tint = opt.get("tint", Color.WHITE)
	var holes: Array = opt.get("holes", [[], [], [], []])
	var scars: Array = opt.get("scars", [[], [], [], []])
	var sides := block(c, Vector2(half, half), y0, high, holes, scars, PI * 0.25)
	var foot: float = opt.get("foot", FOOT)
	var foot_out: float = opt.get("foot_out", 1.5)
	for i in 4:
		var s: Front = sides[i]
		if out.has(i):
			batter(s, -half, half, foot, foot_out, y0, true, foot_out)
		for y: float in opt.get("bands", []):
			string(s, -half, half, y, DRIP, true)
		var cut: Array = []
		if points.has(i) or points.has((i + 1) % 4):
			cut = []
		parapet(s, -half - JUT, half + JUT, high, cut, opt.get("ruin", 0.3), true, true, false)
		for e: float in [-1.0, 1.0]:
			k.quoins(s, e * half, -e, y0 if not out.has(i) else foot, high - 1.8, 0.035, 0.9, 0.5)
	k.use(Kit.FLAGS, tint, 0.5, 0.95)
	k.lid(S, _square(c, half + 0.1), high)
	fk.collide_box(Vector3(half * 2.0, high - y0 + 0.4, half * 2.0), Transform3D(Basis(Vector3.UP, PI * 0.25), c + Vector3(0.0, (high + y0 - 0.4) * 0.5, 0.0)))
	var ways := [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	for i: int in points:
		var p: Array = points[i]
		var w: Vector3 = ways[i]
		var deg := rad_to_deg(atan2(w.x, w.z))
		turret(c + w * (half * sqrt(2.0) - 0.75) + Vector3(0.0, high - 0.6, 0.0), 1.75, p[1], p[0], [deg, deg - 55.0, deg + 55.0])

static func _square(c: Vector3, half: float) -> PackedVector2Array:
	var d := half * sqrt(2.0)
	return PackedVector2Array([Vector2(c.x, c.z + d), Vector2(c.x + d, c.z), Vector2(c.x, c.z - d), Vector2(c.x - d, c.z)])

# A square tower's roof: four slopes of slate to a point, or half of them gone.
func pyramid(at: Vector3, half: float, high: float, top: String) -> void:
	var tip := at + Vector3(0.0, high, 0.0)
	var c := [Vector3(-half, 0.0, half), Vector3(half, 0.0, half), Vector3(half, 0.0, -half), Vector3(-half, 0.0, -half)]
	var rng := _dice(78, at.x + at.y)
	var l := Vector2(half, high).length()
	for i in 4:
		var a: Vector3 = at + c[i]
		var b: Vector3 = at + c[(i + 1) % 4]
		k.use(Kit.SLATE, Color.WHITE, float(i) * 0.21)
		var f := 1.0
		if top == "bare" and i != 1:
			f = [0.22, 1.0, 0.5, 0.34][i]
		if f >= 1.0:
			k.tri(S, a, b, tip, Vector2(-half, l), Vector2(half, l), Vector2(0.0, 0.0))
		else:
			var p := a.lerp(tip, f)
			var q := b.lerp(tip, f)
			k.quad(S, a, b, q, p, Vector2(-half, l), Vector2(half, l), Vector2(half * (1.0 - f), l * (1.0 - f)), Vector2(-half * (1.0 - f), l * (1.0 - f)))
		if top == "bare":
			for j in 7:
				var e := (float(j) + 0.5) / 7.0
				var foot := a.lerp(b, e)
				var far := 1.0 - absf(e - 0.5) * 2.0
				var peak := a.lerp(b, 0.5).lerp(tip, far) + (b - a) * (e - 0.5) * far
				var to := foot.lerp(foot + (tip - a.lerp(b, 0.5)) * far, rng.randf_range(0.55, 1.0) if f < 1.0 else 1.0)
				k.of(7.0, rng.randf())
				k.col = Color(0.32, 0.285, 0.25)
				k.beam(Kit.MASON, foot, to, 0.16, 0.24, 0.0)
	for i in 4:
		var a: Vector3 = at + c[i]
		k.of(7.0, 0.4)
		k.col = Color(0.30, 0.27, 0.24)
		k.beam(Kit.MASON, a, tip, 0.22, 0.28, 0.0)

# A cone of slates stood inside the battlements at `at`, or what is left of one.
func roof(at: Vector3, r: float, top: String, pitch: float) -> void:
	var h := r * pitch
	var xf := Transform3D(Basis.IDENTITY, at)
	k.use(Kit.WALL, tint)
	k.turned(S, PackedVector2Array([Vector2(r - 0.35, 0.0), Vector2(r - 0.35, 1.5)]), xf, 26)
	k.use(Kit.SLATE, Color.WHITE, k.h21(at.x, at.z))
	if top == "cone":
		k.turned(S, PackedVector2Array([Vector2(r - 0.4, 1.4), Vector2(r + 0.12, 1.42), Vector2(r * 0.80, 1.5 + h * 0.18), Vector2(r * 0.40, 1.5 + h * 0.585), Vector2(0.05, 1.5 + h)]), xf, 26)
		k.of(1.0, 0.6)
		k.col = Color(0.42, 0.44, 0.42)
		k.turned(Kit.STEEL, PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.2, 0.3), Vector2(0.05, 0.42), Vector2(0.05, 0.9), Vector2(0.17, 1.02), Vector2(0.17, 1.12), Vector2(0.04, 1.25), Vector2(0.015, 2.3)]), xf.translated(Vector3(0.0, 1.3 + h, 0.0)), 8)
		return
	# a skirt of slates left at its eaves, the rafters standing up out of it
	var rng := _dice(77, at.x + at.z)
	k.turned(S, PackedVector2Array([Vector2(r - 0.4, 1.4), Vector2(r + 0.12, 1.42), Vector2(r * 0.80, 1.5 + h * 0.18), Vector2(r * 0.72, 1.5 + h * 0.26)]), xf, 26)
	k.turned(S, PackedVector2Array([Vector2(r * 0.70, 1.5 + h * 0.26), Vector2(r * 0.78, 1.5 + h * 0.18), Vector2(r - 0.1, 1.42)]).duplicate(), xf, 26)
	var tip := at + Vector3(0.0, 1.5 + h, 0.0)
	for i in 14:
		var a := TAU * float(i) / 14.0 + 0.1
		var foot := at + Vector3(sin(a) * r * 0.84, 1.5 + h * 0.12, cos(a) * r * 0.84)
		var far := rng.randf_range(0.30, 0.99)
		if i % 4 == 0:
			far = 1.0
		k.of(7.0, rng.randf())
		k.col = Color(0.34, 0.30, 0.26)
		k.beam(Kit.MASON, foot, foot.lerp(tip, far), 0.14, 0.2, 0.0)
	for f: float in [0.34, 0.62]:
		for i in 14:
			if rng.randf() < 0.45:
				continue
			var a0 := TAU * float(i) / 14.0 + 0.1
			var a1 := TAU * float(i + 1) / 14.0 + 0.1
			var rr := r * 0.84 * (1.0 - f)
			var yy := 1.5 + h * (0.12 + 0.88 * f)
			k.beam(Kit.MASON, at + Vector3(sin(a0) * rr, yy, cos(a0) * rr), at + Vector3(sin(a1) * rr, yy, cos(a1) * rr), 0.09, 0.12, 0.0)

# A watch turret hung on a corner, its floor at `at`.
func turret(at: Vector3, r: float, high: float, top: String, faces: Array = []) -> void:
	k.use(Kit.TRIM, tint * 1.03, 0.6)
	k.turned(S, PackedVector2Array([Vector2(0.12, -2.6), Vector2(0.45, -2.2), Vector2(0.5, -1.9), Vector2(0.85, -1.5), Vector2(0.9, -1.2), Vector2(r - 0.2, -0.7), Vector2(r - 0.12, -0.4), Vector2(r + 0.1, -0.1), Vector2(r + 0.1, 0.12), Vector2(r, 0.16)]), Transform3D(Basis.IDENTITY, at), 18)
	var s := Kit.drum(at, r, high)
	var cuts: Array = []
	for d: float in faces:
		cuts.append(slit(deg_to_rad(d) * r, at.y + high * 0.38))
	s.o.y = 0.0
	s.top = at.y + high
	front(s, -PI * r, PI * r, at.y + 0.1, at.y + high, cuts)
	for c: Array in cuts:
		dress(s, c)
	fk.collide_cyl(r, high + 1.0, Transform3D(Basis.IDENTITY, at + Vector3(0.0, high * 0.5 - 0.5, 0.0)))
	string(s, -PI * r, PI * r, at.y + high)
	roof(at + Vector3(0.0, high - 1.4, 0.0), r + 0.25, top, 2.3)

# ------------------------------------------------------------- the stairs ----

const RISE := 0.23          # a stair's step...
const TREAD := 0.40         # ...and how deep it is (a flight is as steep whatever its length: `run`)
const WIDE := 3.8

# A flight up the inside of a wall: from u0 along `way` (1 or -1) to the walk at
# `high`, `run` metres of it, the stair on arched stores where there is room
# under it (`bays`, how far along each is), a wall along its open side.
func flight(q: Front, u0: float, way: float, high: float, run: float, bays: Array, landing := 2.3) -> void:
	var n := roundi(high / RISE)
	var rise := high / float(n)
	var tread := run / float(n)
	var steep := high / run
	var rng := _dice(41, u0 + high)
	var at := func(d: float) -> float: return u0 + way * d
	# what is walked on: a slab from a little before the first step (so its face
	# runs through the middle of the treads) to the walk, flush with it there: any
	# lip at a flight's top stops whoever runs off it
	const BEFORE := 0.28
	var ang := atan2(high, run + BEFORE)
	var dir := q.x * way
	var bs := Basis(dir * cos(ang) + Vector3.UP * sin(ang), Vector3.UP * cos(ang) - dir * sin(ang), dir.cross(Vector3.UP))
	fk.collide_box(Vector3(Vector2(run + BEFORE, high).length() + 0.6, 0.3, WIDE + 0.2),
		Transform3D(bs, q.at(at.call((run - BEFORE) * 0.5 - 0.3 * cos(ang)), high * 0.5 - 0.3 * sin(ang), WIDE * 0.5 - 0.1) - bs.y * 0.15))
	var foot := q.at(at.call(0.0), 0.0, WIDE * 0.5)
	var head := q.at(at.call(run), high, WIDE * 0.5)
	flights.append([foot, head, WIDE, "fort"])
	var first := float(bays[0]) - BAY if not bays.is_empty() else run
	_mass(q, at.call(0.6), at.call(first), 0.0, 0.0, maxf(0.6 * steep - 0.3, 0.02), first * steep - 0.3)
	if first < run:
		_mass(q, at.call(first), at.call(run), BAY_TOP, BAY_TOP, first * steep - 0.3, high - 0.3)
	# its open side, one face from the ground to the top of the wall along it:
	# the stone under the steps, open where the stores are, and that wall, chest
	# high to a man going up and stepped with the stair (from FROM, in lengths of BLOCK)
	const FROM := 2.0
	const BLOCK := 1.6
	var s := Kit.side(q.n, q.o + q.n * WIDE, high)
	var us := PackedFloat32Array()
	for i in n + 1:
		us.append(tread * float(i))
	for i in int((run - FROM) / BLOCK) + 1:
		us.append(FROM + BLOCK * float(i))
	var top := func(d: float) -> float:
		var a0 := FROM + BLOCK * floorf((d - FROM) / BLOCK)
		return -1.0 if d < FROM or a0 > run - 0.1 else (a0 + minf(a0 + BLOCK, run)) * 0.5 * steep + 0.92
	for b: float in bays:
		for i in 17:
			us.append(b + k.bend(float(i) / 16.0, BAY, BAY_RISE).x)
	us.sort()
	k.use(Kit.WALL, tint)
	for i in us.size() - 1:
		var a := us[i]
		var b := us[i + 1]
		if b - a < 0.002:
			continue
		var mid := (a + b) * 0.5
		var hi := maxf((floorf(mid / tread) + 1.0) * rise, top.call(mid))
		var la := 0.0
		var lb := 0.0
		for c: float in bays:
			if absf(mid - c) < BAY:
				la = _vault(a - c)
				lb = _vault(b - c)
		var ua: float = at.call(a)
		var ub: float = at.call(b)
		if way < 0.0:
			k.quad(S, s.at(ub, lb), s.at(ua, la), s.at(ua, hi), s.at(ub, hi), Vector2(ub, high - lb), Vector2(ua, high - la), Vector2(ua, high - hi), Vector2(ub, high - hi))
		else:
			k.quad(S, s.at(ua, la), s.at(ub, lb), s.at(ub, hi), s.at(ua, hi), Vector2(ua, high - la), Vector2(ub, high - lb), Vector2(ub, high - hi), Vector2(ua, high - hi))
	# the steps
	for i in n:
		var a := tread * float(i)
		var b := a + tread
		var y := rise * float(i + 1)
		var ua: float = at.call(a)
		var ub: float = at.call(b)
		k.use(Kit.STEP, tint * rng.randf_range(0.92, 1.05), rng.randf())
		var p := [q.at(ua, y, 0.0), q.at(ua, y, WIDE), q.at(ub, y, WIDE), q.at(ub, y, 0.0)]
		var t := [Vector2(-WIDE * 0.5, 0.0), Vector2(WIDE * 0.5, 0.0), Vector2(WIDE * 0.5, tread), Vector2(-WIDE * 0.5, tread)]
		var l := [q.at(ua, y - rise, 0.0), q.at(ua, y - rise, WIDE), q.at(ua, y, WIDE), q.at(ua, y, 0.0)]
		var tl := [Vector2(-WIDE * 0.5, rise), Vector2(WIDE * 0.5, rise), Vector2(WIDE * 0.5, 0.0), Vector2(-WIDE * 0.5, 0.0)]
		if way > 0.0:
			k.quad(S, p[0], p[1], p[2], p[3], t[0], t[1], t[2], t[3])
			k.col.a = 0.7
			k.quad(S, l[0], l[1], l[2], l[3], tl[0], tl[1], tl[2], tl[3])
		else:
			k.quad(S, p[3], p[2], p[1], p[0], t[3], t[2], t[1], t[0])
			k.col.a = 0.7
			k.quad(S, l[1], l[0], l[3], l[2], tl[1], tl[0], tl[3], tl[2])
	# the inside of the wall along it, its ends and its coping (its outside is
	# the face laid above: these stand 3 mm in from it, never in its plane)
	var a0 := FROM
	while a0 < run - 0.1:
		var a1 := minf(a0 + BLOCK, run)
		var y: float = top.call((a0 + a1) * 0.5)
		var y_low := a0 * steep - 0.1
		k.use(Kit.WALL, tint, rng.randf())
		var m := q.frame(at.call((a0 + a1) * 0.5), (y + y_low) * 0.5, WIDE - 0.1715)
		k.box(S, Vector3(a1 - a0, y - y_low, 0.337), m, 0.0)
		if rng.randf() < 0.8:
			k.use(Kit.TRIM, tint * 1.06, rng.randf())
			k.box(S, Vector3(a1 - a0 + 0.02, 0.13, 0.46), q.frame(at.call((a0 + a1) * 0.5), y + 0.05, WIDE - 0.17), 0.025)
		a0 = a1
	var mid := (FROM + run) * 0.5
	fk.collide_box(Vector3((run - FROM) / cos(ang), 1.1, 0.34), Transform3D(bs, q.at(at.call(mid), mid * steep + 0.42, WIDE - 0.17)))
	if landing > 0.0:
		var ua: float = at.call(run)
		var ub: float = at.call(run + landing)
		var lo := minf(ua, ub)
		var hi := maxf(ua, ub)
		fk.collide_box(Vector3(landing, 0.7, WIDE), q.frame((lo + hi) * 0.5, high - 0.35, WIDE * 0.5))
		k.use(Kit.FLAGS, tint)
		k.quad(S, q.at(lo, high, WIDE), q.at(hi, high, WIDE), q.at(hi, high, 0.0), q.at(lo, high, 0.0))
		k.use(Kit.WALL, tint)
		k.stretch(s, lo, hi, high - 1.3, high + 0.9)
		k.quad(S, s.at(hi, high, -0.34), s.at(lo, high, -0.34), s.at(lo, high + 0.9, -0.34), s.at(hi, high + 0.9, -0.34), Vector2(hi, 0.9), Vector2(lo, 0.9), Vector2(lo, 0.0), Vector2(hi, 0.0))
		k.use(Kit.TRIM, tint * 1.06, 0.4)
		k.box(S, Vector3(landing, 0.13, 0.46), q.frame((lo + hi) * 0.5, high + 0.95, WIDE - 0.17), 0.025)
		fk.collide_box(Vector3(landing, 1.6, 0.34), q.frame((lo + hi) * 0.5, high + 0.2, WIDE - 0.17))
		# its far end shut, and carried on brackets
		var e := ub + way * 0.17
		k.use(Kit.WALL, tint, 0.3)
		k.box(S, Vector3(0.34, 2.1, WIDE), q.frame(e, high - 0.1, WIDE * 0.5), 0.02)
		fk.collide_box(Vector3(0.34, 2.1, WIDE), q.frame(e, high - 0.1, WIDE * 0.5))
		k.use(Kit.TRIM, tint, 0.5, 0.6)
		k.quad(S, q.at(lo, high - 0.7, 0.0), q.at(hi, high - 0.7, 0.0), q.at(hi, high - 0.7, WIDE), q.at(lo, high - 0.7, WIDE))
		for f: float in [0.2, 0.8]:
			var u := lerpf(lo, hi, f)
			k.prism(S, PackedVector2Array([Vector2(0.0, -0.7), Vector2(0.0, -2.6), Vector2(0.5, -2.45), Vector2(1.9, -1.5), Vector2(3.4, -0.9), Vector2(3.7, -0.7)]), 0.5,
				Transform3D(Basis(q.n, Vector3.UP, q.n.cross(Vector3.UP)), q.at(u, high)))
	for b: float in bays:
		_store(q, at.call(b))

const BAY := 2.1            # a store under a stair: half across, how high its sides...
const BAY_SPRING := 2.95
const BAY_RISE := 0.75
const BAY_TOP := 3.72

static func _vault(x: float) -> float:
	return BAY_SPRING + BAY_RISE * sqrt(maxf(0.0, 1.0 - x * x / (BAY * BAY)))

# Solid stone under a stair, from a to b along the wall.
func _mass(q: Front, a: float, b: float, la: float, lb: float, ha: float, hb: float) -> void:
	var pts := PackedVector3Array()
	for out: float in [-0.1, WIDE]:
		pts.append(q.at(a, la, out))
		pts.append(q.at(b, lb, out))
		pts.append(q.at(a, maxf(ha, la + 0.02), out))
		pts.append(q.at(b, maxf(hb, lb + 0.02), out))
	fk.collide_hull(pts)

# One of the stores: its piers, its vault, its ring of stones.
func _store(q: Front, u: float) -> void:
	var s := Kit.side(q.n, q.o + q.n * WIDE, q.top)
	for e: float in [-1.0, 1.0]:
		fk.collide_box(Vector3(0.52, BAY_TOP, WIDE), q.frame(u + e * (BAY + 0.26), BAY_TOP * 0.5, WIDE * 0.5))
	k.use(Kit.WALL, tint)
	k.jambs(s, u, BAY, 0.0, BAY_SPRING, WIDE, 0.55)
	k.use(Kit.BRICK, Color.WHITE, 0.5)
	k.soffit(s, u, BAY, BAY_SPRING, BAY_RISE, WIDE, 14, 0.0, 0.45, 0.3)
	k.use(Kit.TRIM, tint)
	k.ring(s, u, BAY, BAY_SPRING, BAY_RISE, 0.42, 0.04, 0.3, 17)

func let_go() -> void:
	art = null
	k = null
	fk = null
