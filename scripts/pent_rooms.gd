extends "res://scripts/pent_stuff.gd"
# ---------------------------------------------------------------------------
# How the Penthouse is furnished, room by room, and the few things in it there
# is only one of: the hearth, the piano, the orrery, the bed. What is solid keeps
# a brute's width from everything else on the ways through, and off the ground
# the pods come down on (pent_art.gd `HOLES`).
# ---------------------------------------------------------------------------

func all() -> void:
	_foyer()
	_gallery()
	_halls()
	_library()
	_lounge()
	_dining()
	_kitchen()
	_study()
	_club()
	_bar()
	_bedroom()
	_pool()
	_small()

func _in(room: int) -> void:
	kit.room = room
	_end()

# ---- the foyer ----

func _foyer() -> void:
	_in(art.FOYER)
	for x: float in [-33.0, -22.75, -12.5, 0.0, 12.5, 22.75, 33.0, 43.9]:
		if art.gale and x == DOWN.x:
			fallen()
		else:
			chandelier(Vector3(x, 7.03, 29.95), 1.0 if absf(x) > 1.0 else 1.25, 1.75, 1.9)
	for x: float in [-33.0, 22.75]:
		console(at(x, 25.4), 3.4, 1.05, 0.58)
		table_lamp(at(x - 1.25, 25.42, 0.0, 1.05), 0.85, Kit.NERO, S.BLACK, 1.0, 5.6)
		table_lamp(at(x + 1.25, 25.42, 0.0, 1.05), 0.85, Kit.NERO, S.BLACK, 1.0, 5.6)
		lilies(at(x, 25.42, 0.0, 1.05), 0.8)
		mirror(at(x, 25.12, 0.0, 1.65), 2.3, 2.7)
	console(at(41.6, 25.4), 3.0, 1.05, 0.58)
	table_lamp(at(41.6, 25.42, 0.0, 1.05), 0.85, Kit.CERAMIC, Color(0.09, 0.20, 0.19), 1.0, 5.6)
	canvas(at(-22.75, 25.12, 0.0, 1.75), 3.4, 2.5, 1, Kit.GILT, S.GOLD)
	picture_light(at(-22.75, 25.12, 0.0, 4.35), 1.2)
	bench(at(-22.75, 25.65), 2.6)
	canvas(at(33.0, 25.12, 0.0, 1.75), 3.4, 2.5, 4, Kit.CHROME, S.SILVER)
	picture_light(at(33.0, 25.12, 0.0, 4.35), 1.2)
	bench(at(33.0, 25.65), 2.6)
	# chairs before the glass, between the columns
	for x: float in [-22.75, 22.75, 33.0]:
		tub(at(x - 1.25, 33.0, 160.0), S.OXBLOOD)
		tub(at(x + 1.25, 33.0, -160.0) if not (art.gale and x > 30.0) else tipped(x + 1.0, 31.7, -70.0, -90.0, 0.55), S.OXBLOOD)
		round_table(at(x, 33.45), 0.38, 0.62)
	for x: float in [-12.5, 12.5]:
		palm(at(x, 33.6), 3.9)
	palm(at(48.6, 33.6) if not art.gale else tipped(48.4, 32.9, -118.0, 90.0, 0.42), 3.9)

# (the typhoon) A thing thrown over: turned to face `turn`, tipped `tip` degrees
# forward (or back), lying `y` off the floor.
static func tipped(x: float, z: float, turn: float, tip: float, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.RIGHT, deg_to_rad(tip)), Vector3(x, y, z))

# ...and the one of these that has come down: on its side in its own glass.
const DOWN := Vector2(-12.5, 29.95)

func fallen() -> void:
	_begin(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 1.22), Vector3(DOWN.x, 0.86, DOWN.y) - Basis(Vector3.UP, 0.7) * Vector3(0.0, 0.0, -1.0)))
	_blades(0.95, 1.7, true, 0.34)
	_begin(Transform3D(Basis(Vector3.UP, 0.7), Vector3(DOWN.x, 0.0, DOWN.y)))
	_solid(Vector3(1.9, 1.0, 1.6), Vector3(0.0, 0.5, 0.0), "glass")
	kit.heavy = false
	# one of its bulbs still going, in the heart of it
	kit.use(0, Color(1.0, 0.78, 0.50), 2.6)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.035, -0.02), Vector2(0.040, 0.015), Vector2(0.02, 0.05), Vector2(0.0, 0.06)]), up(0.05, 0.42, 0.10), 10)
	art.lamp(kit.frame * Vector3(0.05, 0.50, 0.10), Color(1.0, 0.74, 0.46), 0.75, 4.5, true, Vector3.ZERO, 0.0, false, 1)
	kit.small = true
	var rng: RandomNumberGenerator = art.roll(Vector3(DOWN.x, 0.0, DOWN.y), 9)
	for q in 64:
		var a := rng.randf() * TAU
		var r := 0.9 + 1.9 * pow(rng.randf(), 1.7)
		if q < 34:
			kit.use(1, Color(1.0, 0.84, 0.62), 0.0)
			kit.box(Kit.GLOW, Vector3(0.10, rng.randf_range(0.12, 0.46), 0.014), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.12, 0.12)), Vector3(cos(a) * r, 0.02 + rng.randf() * 0.02, sin(a) * r)), 0.0)
		else:
			art.storm._shard(kit, Vector3(cos(a) * r, 0.0, sin(a) * r), rng.randf_range(0.03, 0.09), rng)
	kit.use(Kit.PLASTER, S.IVORY, 0.4)
	for q in 9:
		var a := rng.randf() * TAU
		kit.broken(Kit.PLASTER, S.IVORY, Vector3(rng.randf_range(0.10, 0.34), 0.05, rng.randf_range(0.10, 0.28)), Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.8, 2.2) + Vector3(0.0, 0.03, 0.0), rng, 0.04)
	_end()

# Glass blades in rings, one under another, light inside them. `p` the ceiling.
func chandelier(p: Vector3, r := 0.95, drop := 1.7, strength := 1.4, reach := 7.9) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark(0.5)
	_blades(r, drop, out)
	if not out:
		_lamp(Vector3(0.0, -drop * 0.55 - 0.45, 0.0), strength, reach)
	_end()

# (`gone` the share of its blades that are not on it any more: the rest hang anyhow)
func _blades(r: float, drop: float, out: bool, gone := 0.0) -> void:
	var rng: RandomNumberGenerator = art.roll(kit.frame.origin, 3)
	var y := -drop * 0.55
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.10), Vector2(0.05, -0.09), Vector2(0.10, -0.04), Vector2(0.20, 0.0)]), Transform3D(), 20)
	kit.rod(Kit.SOLID, Vector3.ZERO, Vector3(0.0, y - 0.75, 0.0), 0.018, 0.018, 6)
	for t in 3:
		var rr := r * (1.0 - 0.28 * float(t))
		var yy := y - 0.33 * float(t)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.tube(Kit.SOLID, _ring(Vector3(0.0, yy, 0.0), rr, 32), 0.020, 0.020, 5)
		kit.tube(Kit.SOLID, _ring(Vector3(0.0, yy - 0.05, 0.0), rr + 0.012, 32), 0.010, 0.010, 4)
		for q in 4:
			var a := PI * 0.25 + PI * 0.5 * float(q)
			kit.rod(Kit.SOLID, Vector3(0.0, yy, 0.0), Vector3(cos(a) * rr, yy, sin(a) * rr), 0.010, 0.010, 4)
		var n := int(TAU * rr / 0.165)
		var h := 0.44 + 0.05 * float(t)
		kit.use(1, Color(1.0, 0.84, 0.62), 0.0 if out else 1.25)
		for q in n:
			var a := TAU * (float(q) + 0.5 * float(t % 2)) / float(n)
			var hang := Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(cos(a) * rr, yy - 0.02, sin(a) * rr))
			if gone > 0.0:
				if rng.randf() < gone:
					continue
				hang.basis = hang.basis * Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.35, 0.35)))
			kit.box(Kit.GLOW, Vector3(0.10, h, 0.014), hang * Transform3D(Basis.IDENTITY, Vector3(0.0, -h * 0.5, 0.0)), 0.0)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, y - 1.18), Vector2(0.03, y - 1.14), Vector2(0.05, y - 1.06), Vector2(0.02, y - 0.98), Vector2(0.016, y - 0.7)]), Transform3D(), 12)

# A looking-glass in a stepped frame, its foot at y 0.
func mirror(f: Transform3D, w: float, h: float, frame_ := Kit.BRASS, c := S.BRASS) -> void:
	_begin(f)
	kit.use(Kit.MIRROR, Color(0.74, 0.74, 0.74), fposmod(f.origin.x * 0.37, 1.0))
	kit.quad(Kit.SOLID, Vector3(-w * 0.5, 0.0, 0.035), Vector3(w * 0.5, 0.0, 0.035), Vector3(w * 0.5, h, 0.035), Vector3(-w * 0.5, h, 0.035), Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0))
	kit.use(frame_, c, 0.4)
	kit.framed(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)), w + 0.12, h + 0.12, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.07), Vector2(0.025, 0.08), Vector2(0.05, 0.06), Vector2(0.065, 0.035)]))
	_end()

# ---- the gallery ----

const FINS := [-42.0, -32.0, -22.0, 22.0, 31.0]

func _gallery() -> void:
	_in(art.GALLERY)
	for q in FINS.size():
		# (the typhoon has had one of them over)
		fin(at(FINS[q], -30.97, 90.0) if not (art.gale and q == 3) else Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(-86.0)), Vector3(FINS[q], 0.19, -30.97)), q * 2)
	var on := [[-46.0, 6], [-37.0, 3], [-27.0, 0], [-18.0, 2], [-7.5, 5], [18.5, 7], [26.5, 1], [35.0, 6], [45.5, 3]]
	for q in on.size():
		var off: bool = art.gale and q in [1, 4, 6]                # (...and these off the wall)
		canvas(at(on[q][0], -27.12, 180.0, 1.35) if not off else Transform3D(Basis(Vector3.UP, PI + 0.06) * Basis(Vector3.RIGHT, -0.20), Vector3(float(on[q][0]) - 0.5, 0.09, -27.62)), 2.7 if q % 2 == 0 else 2.2, 2.2, on[q][1], Kit.TIMBER, S.EBONY)
		if q % 2 == 1:
			picture_light(at(on[q][0], -27.12, 180.0, 3.72), 1.0)
	figure(at(-37.0, -31.6, 20.0), 2.7)
	figure(at(-35.9, -32.4, -10.0), 2.35)
	bird(at(-27.0, -32.2), 2.3)
	hoop(at(-17.6, -32.3, 24.0), 0.85)
	figure(at(11.1, -32.4, 160.0), 2.9)
	bird(at(26.5, -32.2), 1.8, Kit.NERO, S.BLACK)
	hoop(at(35.4, -32.4, -30.0), 0.7, Kit.WHITE, Color(0.80, 0.80, 0.78))
	for x: float in [-47.0, 4.2, 45.8]:
		bench(at(x, -31.4), 2.4)
	leafy(at(-49.0, -28.0), 2.3)
	leafy(at(48.9, -28.0) if not art.gale else tipped(48.0, -28.4, -100.0, 88.0, 0.34), 2.3)
	mobile(Vector3(0.0, 6.55, -31.2))

# A wall by itself with a picture on each side of it.
func fin(f: Transform3D, n: int) -> void:
	_begin(f)
	kit.use(Kit.PLASTER, Color(0.70, 0.685, 0.645), 0.3)
	kit.box(Kit.SOLID, Vector3(3.8, 3.5, 0.34), up(0.0, 1.87, 0.0), 0.02)
	kit.use(Kit.BRONZE, S.BRONZE, 0.4)
	kit.box(Kit.SOLID, Vector3(3.86, 0.14, 0.40), up(0.0, 0.07, 0.0), 0.01)
	kit.box(Kit.SOLID, Vector3(3.84, 0.05, 0.38), up(0.0, 3.63, 0.0), 0.01)
	_solid(Vector3(3.8, 3.65, 0.36), Vector3(0.0, 1.82, 0.0), "stone")
	_end()
	for e in 2:
		var g := f * Transform3D(Basis(Vector3.UP, PI * float(e)), Vector3(0.0, 0.0, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.18))
		canvas(g, 2.5, 1.95, [2, 7, 0, 6, 5, 3, 1, 4, 2, 0][(n + e) % 10], Kit.TIMBER, S.EBONY)
		if e == n / 2 % 2:
			picture_light(f * Transform3D(Basis(Vector3.UP, PI * float(e)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.1, 0.18)), 1.0)

func plinth(w: float, h: float, k := Kit.TRAVERTINE, c := S.STONE) -> void:
	kit.use(k, c, 0.4)
	kit.box(Kit.SOLID, Vector3(w, h, w), up(0.0, h * 0.5, 0.0), 0.015)
	_solid(Vector3(w, maxf(h, 1.0), w), Vector3(0.0, maxf(h, 1.0) * 0.5, 0.0), "stone")

# A man in bronze, all height, as if the rest of him had been worn off.
func figure(f: Transform3D, h := 2.5) -> void:
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 21)
	plinth(0.72, 0.28, Kit.NERO, S.BLACK)
	kit.use(Kit.PATINA, Color(0.30, 0.31, 0.25), rng.randf())
	var o := Vector3(0.0, 0.28, 0.0)
	var hip := o + Vector3(0.0, h * 0.50, 0.02)
	for sg: float in [-1.0, 1.0]:
		var foot := o + Vector3(0.09 * sg, 0.05, 0.10 * sg)
		kit.cushion(Kit.SOLID, Vector3(0.11, 0.12, 0.30), Transform3D(Basis.IDENTITY, foot + Vector3(0.0, 0.0, 0.06)), 0.05, Vector3.ZERO, 4)
		var knee := foot.lerp(hip, 0.52) + Vector3(0.012 * sg, 0.0, 0.05)
		kit.tube(Kit.SOLID, PackedVector3Array([foot, foot.lerp(knee, 0.55) + Vector3(rng.randf_range(-0.01, 0.01), 0.0, -0.02), knee, knee.lerp(hip, 0.5), hip + Vector3(0.035 * sg, 0.0, 0.0)]), 0.034, 0.050, 7)
	var neck := o + Vector3(0.0, h * 0.86, 0.05)
	var prof := PackedVector2Array()
	for q in 10:
		var u := float(q) / 9.0
		prof.append(Vector2([0.055, 0.075, 0.066, 0.060, 0.072, 0.092, 0.105, 0.098, 0.060, 0.026][q] * rng.randf_range(0.92, 1.10), hip.y - 0.04 + (neck.y - hip.y + 0.04) * u))
	kit.turned(Kit.SOLID, prof, Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(0.0, 0.0, 0.0)), 9)
	for sg: float in [-1.0, 1.0]:
		var sh := o + Vector3(0.115 * sg, h * 0.79, 0.045)
		var el := o + Vector3(0.150 * sg, h * 0.62, 0.02)
		var wr := o + Vector3(0.115 * sg, h * 0.47, 0.09)
		kit.tube(Kit.SOLID, PackedVector3Array([sh, sh.lerp(el, 0.5) + Vector3(0.012 * sg, 0.0, -0.01), el, wr, wr + Vector3(-0.01 * sg, -0.12, 0.01)]), 0.032, 0.020, 6)
	kit.cushion(Kit.SOLID, Vector3(0.085, 0.24, 0.13), Transform3D(Basis.IDENTITY, neck + Vector3(0.0, 0.14, 0.01)), 0.04, Vector3.ZERO, 5)
	_end()

# One curve of metal, going up.
func bird(f: Transform3D, h := 2.2, k := Kit.BRASS, c := S.BRASS) -> void:
	_begin(f)
	plinth(0.62, 0.62, Kit.WHITE, Color(0.80, 0.80, 0.77))
	kit.use(k, c, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.10, 0.62), Vector2(0.055, 0.70), Vector2(0.030, 0.62 + h * 0.10), Vector2(0.045, 0.62 + h * 0.18), Vector2(0.090, 0.62 + h * 0.34), Vector2(0.125, 0.62 + h * 0.52),
		Vector2(0.120, 0.62 + h * 0.68), Vector2(0.090, 0.62 + h * 0.83), Vector2(0.045, 0.62 + h * 0.95), Vector2(0.0, 0.62 + h)]), Transform3D(Basis(Vector3.BACK, 0.035), Vector3(0.0, 0.0, 0.0)), 24)
	_end()

func hoop(f: Transform3D, r := 0.8, k := Kit.VERDE, c := S.GREEN) -> void:
	_begin(f)
	plinth(0.9, 0.5, Kit.NERO, S.BLACK)
	kit.use(k, c, 0.4)
	var pts := PackedVector3Array()
	for q in 41:
		var a := TAU * float(q) / 40.0
		pts.append(Vector3(cos(a) * r, 0.5 + r + 0.13 + sin(a) * r, 0.0))
	kit.tube(Kit.SOLID, pts, 0.17, 0.17, 14)
	_end()

# Leaves of black iron and one of red hung from one another on wires, always turning.
func mobile(p: Vector3) -> void:
	var top := _mover(p, Vector3.UP, 0.11)
	var k: Kit = top[1]
	k.use(Kit.IRON, Color(0.16, 0.16, 0.17), 0.4)
	k.rod(Kit.SOLID, Vector3.ZERO, Vector3(0.0, -0.55, 0.0), 0.006, 0.006, 4)
	_mobile_arm(top, Vector3(0.0, -0.55, 0.0), 1.9, 0)
	_moved(top)

func _mobile_arm(m: Array, o: Vector3, r: float, n: int) -> void:
	var k: Kit = m[1]
	k.use(Kit.IRON, Color(0.16, 0.16, 0.17), 0.4)
	var a := o + Vector3(-r * 0.42, -0.10, 0.0)
	var b := o + Vector3(r * 0.95, -0.06 - 0.04 * float(n), 0.0)
	k.tube(Kit.SOLID, PackedVector3Array([a, a.lerp(o, 0.5) + Vector3(0.0, 0.05, 0.0), o, o.lerp(b, 0.5) + Vector3(0.0, 0.05, 0.0), b]), 0.010, 0.010, 5)
	k.use(Kit.LACQUER, Color(0.50, 0.05, 0.035) if n == 2 else Color(0.075, 0.075, 0.08), 0.4)
	for s in 2:
		var c := b if s == 0 else a
		if s == 1 and n < 3:
			continue
		var w := 0.34 if s == 0 else 0.26
		var pts := PackedVector2Array()
		for q in 12:
			var t := TAU * float(q) / 12.0
			pts.append(Vector2(cos(t) * w * (1.25 if cos(t) > 0.0 else 0.8), sin(t) * w * 0.62))
		for e in 2:
			var y := -0.07 if e == 0 else -0.078
			for q in range(1, 11):
				var tri := [pts[0], pts[q], pts[q + 1]] if e == 1 else [pts[0], pts[q + 1], pts[q]]
				k.tri(Kit.SOLID, c + Vector3(tri[0].x, y + tri[0].x * 0.25, tri[0].y), c + Vector3(tri[1].x, y + tri[1].x * 0.25, tri[1].y), c + Vector3(tri[2].x, y + tri[2].x * 0.25, tri[2].y))
	if n < 3:
		var down := _mover(a, Vector3.UP, [-0.23, 0.31, -0.42][n], m[0])
		(down[1] as Kit).use(Kit.IRON, Color(0.16, 0.16, 0.17), 0.4)
		(down[1] as Kit).rod(Kit.SOLID, Vector3.ZERO, Vector3(0.0, -0.36, 0.0), 0.006, 0.006, 4)
		_mobile_arm(down, Vector3(0.0, -0.36, 0.0), r * 0.80, n + 1)
		_moved(down)

# Something that turns by itself: [its node, the kit it is laid in]. `_moved` draws it.
func _mover(p: Vector3, axis: Vector3, speed: float, parent: Node3D = null) -> Array:
	var n := Node3D.new()
	n.position = p
	(parent if parent != null else art.homes[kit.room] as Node3D).add_child(n)
	var k := Kit.new()
	k.mats = art.mats
	k.room = kit.room
	k.heavy = true
	art.moves.append([n, axis, speed])
	return [n, k]

func _moved(m: Array) -> void:
	(m[1] as Kit).commit(m[0])

# ---- the halls ----

func _halls() -> void:
	_in(art.WEST)
	rug(at(-29.8, 0.0, 90.0), 1, Color(0.36, 0.09, 0.09), Vector2(2.6, 37.0))
	for q: Array in [[-43.4, -3.12, 0.0, 0], [-21.6, -3.12, 0.0, 1], [-43.4, 3.12, 180.0, 1], [-24.4, 3.12, 180.0, 0]]:
		console(at(q[0], q[1], q[2]), 2.3, 1.0, 0.5, S.EBONY.lightened(0.05))
		if int(q[3]) == 0:
			table_lamp(at(q[0], q[1], q[2], 1.0), 0.72, Kit.CERAMIC, Color(0.42, 0.10, 0.07), 0.8, 4.6)
			mirror(at(q[0], -3.38 if q[1] < 0.0 else 3.38, q[2], 1.45), 1.5, 1.8)
		else:
			vase(at(q[0] - 0.5, q[1], q[2], 1.0), 0.55, Kit.CERAMIC, Color(0.10, 0.20, 0.20), 0)
			vase(at(q[0] + 0.4, q[1], q[2], 1.0), 0.36, Kit.CERAMIC, Color(0.62, 0.58, 0.48), 2)
			canvas(at(q[0], -3.38 if q[1] < 0.0 else 3.38, q[2], 1.5), 1.7, 1.5, 2 if q[1] < 0.0 else 6)
	bust(at(-15.9, 2.9, 180.0))
	bust(at(-32.9, -2.9, 0.0), 1)
	bench(at(-13.0, -2.95), 1.9, S.OXBLOOD)
	palm(at(-48.7, 0.0), 3.2, Kit.CERAMIC, Color(0.10, 0.11, 0.12))
	_in(art.EAST)
	rug(at(29.8, 0.0, 90.0), 1, Color(0.36, 0.09, 0.09), Vector2(2.6, 37.0))
	for q: Array in [[43.4, -3.12, 0.0, 1], [21.6, -3.12, 0.0, 0], [43.4, 3.12, 180.0, 0], [27.0, 3.12, 180.0, 1]]:
		console(at(q[0], q[1], q[2]), 2.3, 1.0, 0.5, S.EBONY.lightened(0.05))
		if int(q[3]) == 0:
			table_lamp(at(q[0], q[1], q[2], 1.0), 0.72, Kit.CERAMIC, Color(0.08, 0.17, 0.25), 0.8, 4.6)
			mirror(at(q[0], -3.38 if q[1] < 0.0 else 3.38, q[2], 1.45), 1.5, 1.8)
		else:
			vase(at(q[0], q[1], q[2], 1.0), 0.62, Kit.LACQUER, Color(0.42, 0.06, 0.04), 1)
			canvas(at(q[0], -3.38 if q[1] < 0.0 else 3.38, q[2], 1.5), 1.7, 1.5, 5 if q[1] < 0.0 else 0)
	bust(at(15.9, -2.9, 0.0), 1)
	bust(at(32.4, 2.9, 180.0))
	bench(at(13.4, 2.95), 1.9, S.OXBLOOD)
	palm(at(48.7, 0.0), 3.2, Kit.CERAMIC, Color(0.10, 0.11, 0.12))
	_in(art.NORTH)
	rug(at(0.0, -17.6), 1, Color(0.36, 0.09, 0.09), Vector2(2.6, 14.4))
	console(at(-3.12, -20.4, 90.0), 2.3, 1.0, 0.5, S.EBONY.lightened(0.05))
	table_lamp(at(-3.12, -20.4, 90.0, 1.0), 0.72, Kit.CERAMIC, Color(0.42, 0.10, 0.07), 0.8, 4.6)
	bust(at(2.9, -20.4, -90.0))
	_in(art.SOUTH)
	rug(at(0.0, 16.6), 1, Color(0.36, 0.09, 0.09), Vector2(2.6, 12.6))
	console(at(3.12, 20.2, -90.0), 2.3, 1.0, 0.5, S.EBONY.lightened(0.05))
	table_lamp(at(3.12, 20.2, -90.0, 1.0), 0.72, Kit.CERAMIC, Color(0.08, 0.17, 0.25), 0.8, 4.6)
	bust(at(-2.9, 20.2, 90.0), 1)

# A head on a tall drum of black marble: `which` 0 bronze, 1 white.
func bust(f: Transform3D, which := 0) -> void:
	_begin(f)
	kit.use(Kit.NERO, S.BLACK, 0.4)
	kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.0)), 0.26, 0.26, 1.14, 14, 0.02)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.34, 0.08), Vector2(0.27, 0.10)]), Transform3D(), 24)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.27, 1.20), Vector2(0.33, 1.22), Vector2(0.33, 1.28), Vector2(0.0, 1.281)]), Transform3D(), 24)
	if which == 0:
		kit.use(Kit.BRONZE, S.BRONZE, 0.3)
	else:
		kit.use(Kit.WHITE, Color(0.80, 0.79, 0.76), 0.3)
	# only the planes of it: a neck, an egg of a head, a ridge for the nose, the hair one wave
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.15, 1.28), Vector2(0.13, 1.31), Vector2(0.075, 1.36), Vector2(0.072, 1.50)]), Transform3D(), 14)
	kit.cushion(Kit.SOLID, Vector3(0.23, 0.36, 0.28), Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0.0, 1.66, 0.02)), 0.11, Vector3(0.0, 0.02, 0.0), 8)
	kit.beam(Kit.SOLID, Vector3(0.0, 1.71, 0.150), Vector3(0.0, 1.63, 0.182), 0.032, 0.05, 0.012)
	kit.beam(Kit.SOLID, Vector3(-0.085, 1.722, 0.142), Vector3(0.085, 1.722, 0.142), 0.020, 0.030, 0.008)
	kit.cushion(Kit.SOLID, Vector3(0.26, 0.20, 0.29), Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0.0, 1.775, -0.03)), 0.09, Vector3(0.0, 0.015, 0.0), 6)
	art.fk.collide_cyl(0.30, 1.8, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)))
	_end()

# ---- the library ----

const LOFT := 3.62                   # the library's gallery, underfoot

func _library() -> void:
	_in(art.LIBRARY)
	# books: the north wall to the cornice, the south and the east under the gallery and on it
	for q in 5:
		books(at(-48.3 + 2.06 * float(q), 4.2), 2.02, 5.9, S.WALNUT, 0.42, 0.95)
	ladder(at(-42.1, 4.86), 4.7)
	for q in 10:
		books(at(-48.35 + 2.24 * float(q), 24.3, 180.0), 2.2, 3.36, S.WALNUT, 0.42, 0.8)
		books(at(-48.35 + 2.24 * float(q), 24.3, 180.0, LOFT), 2.2, 2.46, S.WALNUT, 0.36, 0.0)
	for z: float in [5.35, 7.45, 9.55, 11.65, 16.9, 19.0, 21.1]:
		books(at(-26.4, z, -90.0), 2.06, 3.36, S.WALNUT, 0.42, 0.8)
	for q in 8:
		books(at(-26.4, 7.35 + 2.1 * float(q), -90.0, LOFT), 2.06, 2.46, S.WALNUT, 0.36, 0.0)
	_loft()
	# two long tables, green lamps down them
	rug(at(-38.7, 13.4), 3, Color(0.34, 0.075, 0.075), Vector2(14.6, 6.4))
	for x: float in [-42.4, -35.0]:
		reading_table(at(x, 13.4), 4.4, 1.5)
		for k in 3:
			var cx := x - 1.45 + 1.45 * float(k)
			chair(at(cx, 12.35, float(k * 13 % 7) - 3.0), Color(0.30, 0.16, 0.09), S.WALNUT)
			chair(at(cx, 14.45, 180.0 + float(k * 17 % 9) - 4.0), Color(0.30, 0.16, 0.09), S.WALNUT)
	# by the glass
	tub(at(-47.6, 7.9, 60.0), Color(0.30, 0.15, 0.08), Kit.LEATHER)
	tub(at(-47.6, 11.2, 105.0), Color(0.30, 0.15, 0.08), Kit.LEATHER)
	round_table(at(-48.1, 9.55), 0.42, 0.62)
	floor_lamp(at(-48.9, 9.6), 2.0, 1.2, 6.4)
	globe(at(-32.6, 9.3), 0.62)
	sofa(at(-38.4, 18.6, 180.0), 3.1, Color(0.30, 0.15, 0.08), Kit.LEATHER)
	floor_lamp(at(-36.2, 18.7), 2.0, 1.1, 6.0)
	low_table(at(-32.6, 18.4, 90.0), 1.7, 0.9)
	leafy(at(-49.0, 5.6), 2.2)
	drapes(Vector2(-49.45, 4.6), Vector2(-49.45, 14.8), Color(0.20, 0.27, 0.20), 0, 1.3, 6.5)
	for x: float in [-42.9, -34.6]:
		dish(Vector3(x, 6.93, 13.4), 2.2, 0.82, 1.9, 12.0)

func ladder(f: Transform3D, h: float) -> void:
	_begin(f)
	var b := Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.0, 0.0, 0.78))
	kit.use(Kit.TIMBER, S.WALNUT, 0.4)
	for x: float in [-0.24, 0.24]:
		kit.beam(Kit.SOLID, b * Vector3(x, 0.08, 0.0), b * Vector3(x, h, 0.0), 0.05, 0.085, 0.01)
	for q in 14:
		var y := 0.4 + (h - 0.6) * float(q) / 13.0
		kit.beam(Kit.SOLID, b * Vector3(-0.22, y, 0.0), b * Vector3(0.22, y, 0.0), 0.035, 0.10, 0.008)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for x: float in [-0.24, 0.24]:
		kit.cyl(Kit.SOLID, 0.06, 0.06, 0.03, Transform3D(Basis(Vector3.BACK, PI * 0.5), b * Vector3(x, 0.05, 0.0)), 14)
	kit.rod(Kit.SOLID, Vector3(-6.3, h - 0.32, 0.02), Vector3(3.0, h - 0.32, 0.02), 0.022, 0.022, 8, true)
	_end()

# The gallery: a floor of steel and walnut along two of its walls, a flight up to each end of it.
func _loft() -> void:
	_begin(Transform3D())
	var x1 := -26.4
	var x0 := -29.7
	var z1 := 24.3
	var z0 := 21.0
	var low := LOFT - 0.2
	art.solid(Vector3(23.1, 0.2, z1 - z0 + 0.1), Vector3(-37.95, LOFT - 0.1, (z0 + z1) * 0.5), "wood")
	art.solid(Vector3(x1 - x0 + 0.1, 0.2, z0 - 4.2), Vector3((x0 + x1) * 0.5, LOFT - 0.1, (z0 + 4.2) * 0.5), "wood")
	var plan := PackedVector2Array([Vector2(x0, 4.2), Vector2(x1, 4.2), Vector2(x1, z1), Vector2(-49.5, z1), Vector2(-49.5, z0), Vector2(x0, z0)])
	kit.use(Kit.VENEER, S.WALNUT, 0.3)
	kit.sheet(Kit.SOLID, plan, low, true)
	kit.use(2, Color(0.40, 0.27, 0.17), 0.0)
	kit.sheet(Kit.FLOOR, plan, LOFT)
	kit.use(Kit.BRONZE, S.BRONZE, 0.4)
	kit.box(Kit.SOLID, Vector3(19.8, 0.30, 0.12), up(-39.6, LOFT - 0.10, z0 - 0.03), 0.02)
	kit.box(Kit.SOLID, Vector3(0.12, 0.30, z0 - 4.2), up(x0 - 0.03, LOFT - 0.10, (z0 + 4.2) * 0.5), 0.02)
	for p: Vector2 in [Vector2(-29.62, 6.35), Vector2(-29.62, 11.7), Vector2(-29.62, 16.8), Vector2(-29.62, 21.08), Vector2(-34.0, 21.08), Vector2(-38.4, 21.08), Vector2(-42.7, 21.08)]:
		kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y)), 0.085, 0.085, low, 8, 0.012)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.16, 0.06), Vector2(0.09, 0.12)]), Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y)), 14)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.09, low - 0.16), Vector2(0.17, low - 0.04), Vector2(0.17, low)]), Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y)), 14)
		art.fk.collide_cyl(0.10, low, Transform3D(Basis.IDENTITY, Vector3(p.x, low * 0.5, p.y)), "steel")
	# the flights: one up the north wall, one up the edge of it toward the glass
	flight(Vector3(-34.9, 0.0, 5.15), Vector3(x0, LOFT, 5.15), 1.9)
	flight(Vector3(-43.0, 0.0, 19.98), Vector3(-48.15, LOFT, 19.98), 1.92)
	art.solid(Vector3(1.35, LOFT, 1.98), Vector3(-48.825, LOFT * 0.5, 20.0), "wood")
	_begin(Transform3D())
	kit.use(Kit.VENEER, S.WALNUT, 0.6)
	kit.box(Kit.SOLID, Vector3(1.35, LOFT - 0.02, 1.98), up(-48.825, LOFT * 0.5 - 0.01, 20.0), 0.01)
	kit.use(2, Color(0.40, 0.27, 0.17), 0.0)
	kit.sheet(Kit.FLOOR, kit.hall(-49.5, -48.15, 19.0, 21.01), LOFT + 0.002)
	rail(Vector3(x0 + 0.02, LOFT, 6.15), Vector3(x0 + 0.02, LOFT, z0 + 0.02))
	rail(Vector3(x0 + 0.02, LOFT, z0 + 0.02), Vector3(-48.1, LOFT, z0 + 0.02))
	rail(Vector3(-48.1, LOFT, 19.02), Vector3(-49.48, LOFT, 19.02))
	rail(Vector3(-49.48, LOFT, 19.02), Vector3(-49.48, LOFT, z1))
	rail(Vector3(-34.9, 0.0, 6.12), Vector3(x0, LOFT, 6.12), 0.9)
	rail(Vector3(-43.0, 0.0, 19.02), Vector3(-48.15, LOFT, 19.02), 0.9)
	# lamps along the underside of it, and small ones over the shelves above
	for p: Vector3 in [Vector3(-31.5, low, 22.5), Vector3(-36.2, low, 22.5), Vector3(-40.9, low, 22.5), Vector3(-45.6, low, 22.5), Vector3(-28.1, low, 9.0), Vector3(-28.1, low, 18.6)]:
		dome(p, 0.75, 4.4)
	for p: Vector3 in [Vector3(-32.4, 6.5, 22.6), Vector3(-40.4, 6.5, 22.6), Vector3(-28.0, 6.5, 13.2)]:
		dome(p, 0.85, 5.0)
	_end()

# A shallow bowl of glass close up under a ceiling.
func dome(p: Vector3, strength := 0.8, reach := 4.6, c := Color(1.0, 0.84, 0.60)) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark()
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.20, -0.05), Vector2(0.235, -0.035), Vector2(0.235, 0.0)]), Transform3D(), 24)
	kit.use(1, c, 0.0 if out else 1.8)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.0, -0.125), Vector2(0.09, -0.115), Vector2(0.16, -0.085), Vector2(0.205, -0.045)]), Transform3D(), 20)
	if not out:
		_lamp(Vector3(0.0, -0.45, 0.0), strength, reach).light_specular = 0.25
	_end()

# A flight up from `a` to `b`, `w` wide: what is walked on is a slope through the
# middle of its treads, solid to the floor.
func flight(a: Vector3, b: Vector3, w: float, wood := S.WALNUT, top_ := Color(0.40, 0.27, 0.17)) -> void:
	_begin(Transform3D())
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var run := d.length()
	d /= run
	var side := Vector3(-d.z, 0.0, d.x)
	var pts := PackedVector3Array()
	for sg: float in [-0.5, 0.5]:
		pts.append(a + side * w * sg)
		pts.append(Vector3(b.x, a.y, b.z) + side * w * sg)
		pts.append(b + side * w * sg)
	art.fk.collide_hull(pts, Transform3D.IDENTITY, "wood")
	var n := roundi((b.y - a.y) / 0.181)
	var rise := (b.y - a.y) / float(n)
	var go := run / float(n)
	var f := Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)), a)
	# (z of it down the flight: up it is -z or +z, whichever d is)
	var fz := signf(f.basis.z.dot(d))
	for q in n:
		var z := (float(q) + 0.5) * go * fz
		var y := rise * float(q + 1)
		kit.use(Kit.TIMBER, wood, 0.3)
		kit.box(Kit.SOLID, Vector3(w, 0.05, go + 0.03), f * up(0.0, y - 0.025, z - 0.015 * fz), 0.01)
		kit.use(Kit.VENEER, wood, 0.7)
		kit.facet(Kit.SOLID, f * Vector3(-w * 0.5, y - rise, z - go * 0.5 * fz), f * Vector3(w * 0.5, y - rise, z - go * 0.5 * fz), f * Vector3(w * 0.5, y - 0.04, z - go * 0.5 * fz), f * Vector3(-w * 0.5, y - 0.04, z - go * 0.5 * fz), -d,
			Vector2(0, rise), Vector2(w, rise), Vector2(w, 0), Vector2(0, 0))
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.box(Kit.SOLID, Vector3(w - 0.06, 0.014, 0.035), f * up(0.0, y + 0.002, z - (go * 0.5 + 0.005) * fz), 0.0)
		kit.use(Kit.VENEER, wood, 0.2)
		for sg: float in [-1.0, 1.0]:
			kit.facet(Kit.SOLID, f * Vector3(w * 0.5 * sg, 0.0, z - go * 0.5 * fz), f * Vector3(w * 0.5 * sg, 0.0, z + go * 0.5 * fz), f * Vector3(w * 0.5 * sg, y - 0.02, z + go * 0.5 * fz), f * Vector3(w * 0.5 * sg, y - 0.02, z - go * 0.5 * fz), side * sg,
				Vector2(float(q) * go, y), Vector2(float(q + 1) * go, y), Vector2(float(q + 1) * go, 0), Vector2(float(q) * go, 0))
	art.flights.append([a, b, w, "pent_stair"])
	_end()

# A rail of bronze bars under a brass hand, along a floor or up a flight.
func rail(a: Vector3, b: Vector3, h := 1.0) -> void:
	kit.heavy = true
	var d := b - a
	var len := d.length()
	var flat := Vector3(d.x, 0.0, d.z).length()
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.beam(Kit.SOLID, a + Vector3(0.0, h, 0.0), b + Vector3(0.0, h, 0.0), 0.075, 0.045, 0.015)
	kit.use(Kit.BRONZE, S.BRONZE, 0.4)
	kit.beam(Kit.SOLID, a + Vector3(0.0, 0.10, 0.0), b + Vector3(0.0, 0.10, 0.0), 0.03, 0.03, 0.0)
	kit.beam(Kit.SOLID, a + Vector3(0.0, h - 0.17, 0.0), b + Vector3(0.0, h - 0.17, 0.0), 0.025, 0.025, 0.0)
	var n := maxi(1, roundi(flat / 0.92))
	for q in n + 1:
		var p := a.lerp(b, float(q) / float(n))
		kit.beam(Kit.SOLID, p, p + Vector3(0.0, h, 0.0), 0.04, 0.04, 0.0)
		if q == n:
			break
		var e := a.lerp(b, (float(q) + 1.0) / float(n))
		for k in 5:
			var u := (float(k) + 1.0) / 6.0
			var m := p.lerp(e, u)
			kit.beam(Kit.SOLID, m + Vector3(0.0, 0.10, 0.0), m + Vector3(0.0, h - 0.17, 0.0), 0.014, 0.014, 0.0)
	var z := d / len
	var x := Vector3(z.z, 0.0, -z.x).normalized()
	art.fk.collide_box(Vector3(0.09, h, len), Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + Vector3(0.0, h * 0.5, 0.0)), "steel")

func reading_table(f: Transform3D, w: float, d: float) -> void:
	_begin(f)
	var h := 0.94
	kit.use(Kit.TIMBER, S.WALNUT, 0.4)
	for sx: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3(0.62, h - 0.10, d - 0.36), up((w * 0.5 - 0.55) * sx, (h - 0.10) * 0.5, 0.0), 0.02)
		for q in 5:
			kit.box(Kit.SOLID, Vector3(0.05, h - 0.26, 0.03), up((w * 0.5 - 0.55) * sx + (float(q) - 2.0) * 0.12, (h - 0.10) * 0.5, d * 0.5 - 0.17), 0.006)
			kit.box(Kit.SOLID, Vector3(0.05, h - 0.26, 0.03), up((w * 0.5 - 0.55) * sx + (float(q) - 2.0) * 0.12, (h - 0.10) * 0.5, -d * 0.5 + 0.17), 0.006)
	kit.box(Kit.SOLID, Vector3(w - 1.4, 0.16, 0.10), up(0.0, 0.3, 0.0), 0.015)
	kit.use(Kit.VENEER, S.WALNUT, 0.2)
	kit.box(Kit.SOLID, Vector3(w, 0.09, d), up(0.0, h - 0.045, 0.0), 0.018)
	kit.use(Kit.LEATHER, Color(0.13, 0.22, 0.16), 0.4)
	kit.quad(Kit.SOLID, Vector3(-w * 0.5 + 0.16, h + 0.002, d * 0.5 - 0.16), Vector3(w * 0.5 - 0.16, h + 0.002, d * 0.5 - 0.16), Vector3(w * 0.5 - 0.16, h + 0.002, -d * 0.5 + 0.16), Vector3(-w * 0.5 + 0.16, h + 0.002, -d * 0.5 + 0.16), Vector2(0, d), Vector2(w, d), Vector2(w, 0), Vector2(0, 0))
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0))
	_end()
	var rng: RandomNumberGenerator = art.roll(f.origin, 31)
	for sx: float in [-1.0, 1.0]:
		bankers(f * up(w * 0.25 * sx, h, 0.0))
	for q in 5:
		_begin(f)
		var p := Vector3(rng.randf_range(-w * 0.42, w * 0.42), h + 0.004, rng.randf_range(-0.45, 0.45))
		if q < 2:
			open_book(kit.frame * up(p.x, p.y, 0.42 * (1.0 if q == 0 else -1.0), rng.randf_range(-0.3, 0.3) + (0.0 if q == 0 else PI)))
		else:
			var y := h
			for k in rng.randi_range(1, 4):
				var th := rng.randf_range(0.035, 0.065)
				kit.use(Kit.LEATHER, [Color(0.38, 0.12, 0.10), Color(0.12, 0.22, 0.17), Color(0.16, 0.18, 0.28), Color(0.36, 0.26, 0.16)][rng.randi() % 4], rng.randf())
				kit.box(Kit.SOLID, Vector3(0.24, th, 0.32), up(p.x, y + th * 0.5, p.z * 0.4, rng.randf_range(-0.4, 0.4)), 0.006)
				y += th
		_end()

func open_book(f: Transform3D) -> void:
	kit.frame = f
	kit.use(Kit.LEATHER, Color(0.24, 0.10, 0.08), 0.4)
	kit.box(Kit.SOLID, Vector3(0.52, 0.012, 0.36), up(0.0, 0.006, 0.0), 0.0)
	kit.use(Kit.PAPER, Color(0.80, 0.75, 0.62), 0.4)
	for sg: float in [-1.0, 1.0]:
		for q in 4:
			var u0 := float(q) / 4.0
			var u1 := float(q + 1) / 4.0
			kit.facet(Kit.SOLID, Vector3(0.245 * u0 * sg, 0.014 + 0.032 * sin(PI * pow(u0, 0.6)) , 0.17), Vector3(0.245 * u1 * sg, 0.014 + 0.032 * sin(PI * pow(u1, 0.6)), 0.17), Vector3(0.245 * u1 * sg, 0.014 + 0.032 * sin(PI * pow(u1, 0.6)), -0.17), Vector3(0.245 * u0 * sg, 0.014 + 0.032 * sin(PI * pow(u0, 0.6)), -0.17),
				Vector3.UP, Vector2(u0 * 0.25, 0.34), Vector2(u1 * 0.25, 0.34), Vector2(u1 * 0.25, 0), Vector2(u0 * 0.25, 0))

# A reading lamp with a trough of green glass.
func bankers(f: Transform3D, strength := 0.85) -> void:
	_begin(f)
	var out := _dark(0.4)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.13, 0.02), Vector2(0.10, 0.035), Vector2(0.022, 0.05), Vector2(0.014, 0.09), Vector2(0.014, 0.42)]), Transform3D(), 18)
	kit.rod(Kit.SOLID, Vector3(-0.23, 0.42, 0.0), Vector3(0.23, 0.42, 0.0), 0.010, 0.010, 5, true)
	for q in 8:
		var a0 := PI * (0.06 + 0.88 * float(q) / 8.0)
		var a1 := PI * (0.06 + 0.88 * float(q + 1) / 8.0)
		var p0 := Vector2(cos(a0) * 0.13, 0.385 + sin(a0) * 0.10)
		var p1 := Vector2(cos(a1) * 0.13, 0.385 + sin(a1) * 0.10)
		var n := Vector3(0.0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
		kit.use(1, Color(0.16, 0.62, 0.34), 0.0 if out else 1.5)
		kit.facet(Kit.GLOW, Vector3(-0.23, p0.y, p0.x), Vector3(0.23, p0.y, p0.x), Vector3(0.23, p1.y, p1.x), Vector3(-0.23, p1.y, p1.x), n, Vector2(0, a0 * 0.13), Vector2(0.46, a0 * 0.13), Vector2(0.46, a1 * 0.13), Vector2(0, a1 * 0.13))
	kit.use(0, Color(1.0, 0.84, 0.60), 0.0 if out else 2.4)
	kit.box(Kit.GLOW, Vector3(0.40, 0.012, 0.16), up(0.0, 0.392, 0.0), 0.0)
	if not out:
		_lamp(Vector3(0.0, 0.34, 0.0), strength, 4.6, S.WARM)
	_end()

func globe(f: Transform3D, r := 0.6) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.WALNUT, 0.4)
	var y := 0.52 + r
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, y, 0.0), r + 0.10, 36), 0.045, 0.045, 8)
	for q in 4:
		var a := PI * 0.25 + PI * 0.5 * float(q)
		var o := Vector3(cos(a), 0.0, sin(a))
		kit.tube(Kit.SOLID, PackedVector3Array([o * (r + 0.10) + Vector3(0.0, y, 0.0), o * (r + 0.02) + Vector3(0.0, y * 0.55, 0.0), o * (r * 0.55) + Vector3(0.0, 0.32, 0.0), o * (r * 0.92) + Vector3(0.0, 0.02, 0.0)]), 0.034, 0.028, 7)
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, 0.32, 0.0), r * 0.55, 20), 0.022, 0.022, 6)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	var pts := PackedVector3Array()
	for q in 37:
		var a := TAU * float(q) / 36.0
		pts.append(Transform3D(Basis(Vector3.BACK, 0.41), Vector3(0.0, y, 0.0)) * Vector3(cos(a) * (r + 0.045), sin(a) * (r + 0.045), 0.0))
	kit.tube(Kit.SOLID, pts, 0.014, 0.014, 5)
	kit.use(33, Color(0.70, 0.58, 0.38), 0.3)
	ball_(Transform3D(Basis(Vector3.BACK, 0.41), Vector3(0.0, y, 0.0)), r)
	art.fk.collide_cyl(r + 0.12, y + 0.3, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, (y + 0.3) * 0.5, 0.0)), "wood")
	_end()

func ball_(f: Transform3D, r: float, sides := 28, mat := Kit.SOLID, k: Kit = null) -> void:
	var p := PackedVector2Array()
	var n := maxi(6, sides / 2)
	for q in n + 1:
		var a := -PI * 0.5 + PI * float(q) / float(n)
		p.append(Vector2(maxf(cos(a) * r, 0.0), sin(a) * r))
	(k if k != null else kit).turned(mat, p, f, sides)

# ---- the lounge ----

func _lounge() -> void:
	_in(art.LOUNGE)
	rug(at(-14.5, 14.2), 2, Color(0.40, 0.33, 0.24), Vector2(10.4, 8.6))
	hearth(at(-17.2, 4.2))
	tub(at(-20.6, 7.0, 128.0), Color(0.12, 0.26, 0.22))
	tub(at(-13.8, 7.0, -128.0), Color(0.12, 0.26, 0.22))
	round_table(at(-12.4, 6.0), 0.36, 0.6)
	table_lamp(at(-12.4, 6.0, 0.0, 0.6), 0.62, Kit.CERAMIC, Color(0.45, 0.11, 0.07), 0.9, 5.0)
	curved(Vector3(-22.35, 0.0, 9.0), 1.55, 128.0, 262.0, Color(0.44, 0.08, 0.07))
	round_table(at(-22.1, 9.2), 0.55, 0.52)
	curved(Vector3(-22.3, 0.0, 20.9), 1.75, 72.0, 200.0, Color(0.44, 0.08, 0.07))
	round_table(at(-22.1, 20.7), 0.62, 0.52)
	vase(at(-22.1, 20.7, 0.0, 0.52), 0.34, Kit.CERAMIC, Color(0.12, 0.24, 0.24), 2)
	torchere(at(-24.9, 11.9))
	torchere(at(-24.9, 17.1))
	leaves(at(-20.6, 16.9, 24.0), 3)
	console(at(-18.3, 24.0, 180.0), 3.0, 1.02, 0.55)
	table_lamp(at(-19.3, 24.0, 180.0, 1.02), 0.78, Kit.CERAMIC, Color(0.09, 0.20, 0.19))
	table_lamp(at(-17.3, 24.0, 180.0, 1.02), 0.78, Kit.CERAMIC, Color(0.09, 0.20, 0.19))
	canvas(at(-18.3, 24.27, 180.0, 1.95), 2.2, 2.2, 0, Kit.GILT, S.GOLD)
	piano(at(-7.9, 20.6, -52.0))
	canvas(at(-4.22, 20.6, -90.0, 1.7), 2.6, 2.2, 1, Kit.GILT, S.GOLD)
	torchere(at(-4.9, 17.4), 2.35, 1.3)
	palm(at(-10.6, 5.3), 3.4)
	palm(at(-5.2, 23.4), 3.4)

# A fold of fluted glass in brass, standing by itself: `n` leaves.
func leaves(f: Transform3D, n := 3, h := 2.25, w := 0.92, c := Color(0.92, 0.90, 0.82)) -> void:
	_begin(f)
	var p := Vector3(-w * float(n) * 0.46, 0.0, 0.0)
	for q in n:
		var a := 0.42 * (1.0 if q % 2 == 0 else -1.0)
		var g := Transform3D(Basis(Vector3.UP, a), p)
		var e := g * Vector3(w, 0.0, 0.0)
		var m := g * Transform3D(Basis.IDENTITY, Vector3(w * 0.5, 0.0, 0.0))
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.framed(Kit.SOLID, m * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5 + 0.04, -0.02)), w, h, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.04), Vector2(0.045, 0.04), Vector2(0.045, 0.0)]))
		kit.framed(Kit.SOLID, m * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, h * 0.5 + 0.04, 0.02)), w, h, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.04), Vector2(0.045, 0.04), Vector2(0.045, 0.0)]))
		kit.box(Kit.SOLID, Vector3(0.03, 0.04, 0.05), m * up(-w * 0.42, 0.02, 0.0), 0.0)
		kit.box(Kit.SOLID, Vector3(0.03, 0.04, 0.05), m * up(w * 0.42, 0.02, 0.0), 0.0)
		kit.use(1, c, 0.4)
		kit.quad(Kit.FLUTE, m * Vector3(-w * 0.46, 0.08, 0.0), m * Vector3(w * 0.46, 0.08, 0.0), m * Vector3(w * 0.46, h, 0.0), m * Vector3(-w * 0.46, h, 0.0), Vector2(0, h), Vector2(w * 0.92, h), Vector2(w * 0.92, 0), Vector2(0, 0))
		art.fk.collide_box(Vector3(w, h, 0.08), kit.frame * m * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)), "glass")
		p = e
	_end()

# The fire: black marble in steps up to the ceiling, a sun of brass over it.
func hearth(f: Transform3D) -> void:
	_begin(f)
	var w := 4.4
	var o := 2.3                       # the opening
	var h := 1.45
	var d := 0.78
	kit.use(Kit.NERO, S.BLACK, 0.35)
	for sg: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3((w - o) * 0.5, 2.1, d), up((w + o) * 0.25 * sg, 1.05, d * 0.5), 0.02)
		_solid(Vector3((w - o) * 0.5, 2.3, d), Vector3((w + o) * 0.25 * sg, 1.15, d * 0.5), "stone")
	kit.box(Kit.SOLID, Vector3(o, 2.1 - h, d), up(0.0, (2.1 + h) * 0.5, d * 0.5), 0.0)
	kit.box(Kit.SOLID, Vector3(w + 0.24, 0.13, d + 0.16), up(0.0, 2.165, (d + 0.16) * 0.5), 0.02)
	_solid(Vector3(w, 6.4 - h, d), Vector3(0.0, (6.4 + h) * 0.5, d * 0.5), "stone")
	_solid(Vector3(o, h, 0.2), Vector3(0.0, h * 0.5, 0.1), "stone")
	# over it, coming in by steps
	for q in 3:
		var ww := w - 0.35 - 0.55 * float(q)
		kit.use(Kit.NERO if q % 2 == 0 else Kit.VERDE, S.BLACK if q % 2 == 0 else S.GREEN, 0.2 + 0.2 * float(q))
		kit.box(Kit.SOLID, Vector3(ww, 6.42 - 2.2, 0.26 + 0.12 * float(q)), up(0.0, 4.31, (0.26 + 0.12 * float(q)) * 0.5), 0.015)
	# the fire's box: iron plates
	kit.use(Kit.IRON, Color(0.13, 0.12, 0.115), 0.5)
	kit.quad(Kit.SOLID, Vector3(-o * 0.5, 0.0, 0.06), Vector3(o * 0.5, 0.0, 0.06), Vector3(o * 0.5, h, 0.06), Vector3(-o * 0.5, h, 0.06), Vector2(0, h), Vector2(o, h), Vector2(o, 0), Vector2(0, 0))
	kit.facet(Kit.SOLID, Vector3(-o * 0.5, h, 0.06), Vector3(o * 0.5, h, 0.06), Vector3(o * 0.5, h, d), Vector3(-o * 0.5, h, d), Vector3.DOWN)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.surround(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, d)), o * 0.5, h, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.0, 0.05), Vector2(0.05, 0.05), Vector2(0.07, 0.025), Vector2(0.15, 0.025), Vector2(0.17, 0.0)]))
	kit.box(Kit.SOLID, Vector3(w + 0.2, 0.03, 0.03), up(0.0, 2.11, d + 0.145), 0.0)
	# the hearthstone
	kit.use(Kit.NERO, S.BLACK, 0.7)
	kit.box(Kit.SOLID, Vector3(w + 0.3, 0.07, d + 0.75), up(0.0, 0.035, (d + 0.75) * 0.5), 0.015)
	_solid(Vector3(w + 0.3, 0.07, d + 0.75), Vector3(0.0, 0.035, (d + 0.75) * 0.5), "stone")
	# logs on dogs
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for sg: float in [-1.0, 1.0]:
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.03, 0.12), Vector2(0.025, 0.45), Vector2(0.06, 0.52), Vector2(0.08, 0.60), Vector2(0.05, 0.68), Vector2(0.0, 0.70)]), up(0.82 * sg, 0.0, d - 0.08), 14)
		kit.beam(Kit.SOLID, Vector3(0.82 * sg, 0.2, d - 0.1), Vector3(0.82 * sg, 0.2, 0.15), 0.04, 0.05, 0.0)
	var cold: bool = art.gale
	for l: Array in [[Vector3(-0.85, 0.30, 0.30), Vector3(0.80, 0.27, 0.26), 0.115], [Vector3(-0.72, 0.28, 0.52), Vector3(0.88, 0.32, 0.50), 0.10], [Vector3(-0.55, 0.46, 0.36), Vector3(0.62, 0.44, 0.46), 0.09]]:
		kit.use(Kit.SOIL, Color(0.10, 0.075, 0.06), 0.3)
		kit.rod(Kit.SOLID, l[0], l[1], l[2], l[2] * 0.85, 9, true)
	kit.use(6, Color.WHITE, 0.25 if cold else 2.6)
	kit.quad(Kit.GLOW, Vector3(-0.95, 0.12, 0.70), Vector3(0.95, 0.12, 0.70), Vector3(0.95, 0.24, 0.12), Vector3(-0.95, 0.24, 0.12), Vector2(0, 0.6), Vector2(1.9, 0.6), Vector2(1.9, 0), Vector2(0, 0))
	if not cold:
		for q in 5:
			art.flame(kit.frame * Vector3((float(q) - 2.0) * 0.30, 0.42, 0.40 + 0.06 * float(q % 2)), 0.62 + 0.16 * float((q * 3) % 5) / 4.0)
		art.lamp(kit.frame * Vector3(0.0, 0.75, d + 0.22), Color(1.0, 0.60, 0.32), 1.7, 9.0, true, Vector3.ZERO, 0.0, true, 1)
	# the sun
	var c := Vector3(0.0, 4.15, 0.52)
	kit.use(Kit.GILT, S.GOLD, 0.4)
	for q in 40:
		var a := TAU * float(q) / 40.0
		var v := Vector3(cos(a), sin(a), 0.0)
		kit.beam(Kit.SOLID, c + v * 0.44, c + v * (1.02 if q % 2 == 0 else 0.76), 0.035, 0.03, 0.0, Vector3.BACK)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.50, -0.02), Vector2(0.50, 0.03), Vector2(0.44, 0.06), Vector2(0.40, 0.03)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), 40)
	kit.use(Kit.MIRROR, Color(0.75, 0.74, 0.70), 0.2)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.42, 0.03), Vector2(0.25, 0.06), Vector2(0.0, 0.07)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), 32)
	_end()
	vase(f * up(-1.75, 2.23, 0.45), 0.5, Kit.CERAMIC, Color(0.50, 0.14, 0.08), 0)
	vase(f * up(1.75, 2.23, 0.45), 0.5, Kit.CERAMIC, Color(0.50, 0.14, 0.08), 0)
	candles(f * up(0.0, 2.23, 0.62), 5)

# A grand piano, its keys toward z.
func piano(f: Transform3D) -> void:
	_begin(f)
	var out := PackedVector2Array([Vector2(-0.96, 0.62), Vector2(-0.96, -2.0)])
	var soft := PackedByteArray([0, 0])
	# the tail, and the long bend back to the keys
	for q in 6:
		var a := PI + PI * 0.5 * float(q + 1) / 6.0
		out.append(Vector2(-0.46 + cos(a) * 0.50, -2.0 + sin(a) * 0.46))
		soft.append(1)
	for q in 9:
		var u := float(q + 1) / 9.0
		out.append(Vector2(lerpf(-0.46, 0.96, smoothstep(0.0, 1.0, u)), lerpf(-2.46, -0.62, smoothstep(0.0, 1.0, u * 0.55 + 0.45 * u * u))))
		soft.append(1)
	out.append(Vector2(0.96, 0.62))
	soft.append(0)
	var y0 := 0.72
	var y1 := 1.12
	var c := Color(0.045, 0.042, 0.045)
	kit.use(Kit.LACQUER, c, 0.4)
	var plan := S._other_way(out)
	var s2 := soft.duplicate()
	if plan[0] != out[0]:
		s2.reverse()
	kit.wall(Kit.SOLID, plan, y1, y0, [], s2)
	kit.sheet(Kit.SOLID, out, y0, true)
	# inside: gold plate and strings
	kit.use(Kit.GILT, S.GOLD, 0.3)
	kit.sheet(Kit.SOLID, kit.grown(plan, -0.05), y1 - 0.10)
	kit.use(Kit.CHROME, S.SILVER, 0.3)
	for q in 22:
		var x := -0.84 + 1.62 * float(q) / 21.0
		var far := -2.2 + 1.5 * smoothstep(0.0, 1.0, float(q) / 21.0)
		kit.beam(Kit.SOLID, Vector3(x, y1 - 0.06, 0.18), Vector3(lerpf(x, x * 0.8 - 0.1, 0.5), y1 - 0.06, far), 0.006, 0.006, 0.0)
	# the lid, up on its prop
	var hinge := Transform3D(Basis(Vector3.BACK, 0.62), Vector3(-0.96, y1 + 0.01, 0.0))
	var lid := PackedVector2Array()
	for p in out:
		lid.append(Vector2(p.x + 0.96, minf(p.y, 0.20)))
	kit.use(Kit.LACQUER, c, 0.6)
	var keep := kit.frame
	kit.frame = keep * hinge
	var lp := S._other_way(lid)
	kit.block(Kit.SOLID, lp, 0.0, 0.035)
	kit.sheet(Kit.SOLID, lid, 0.0, true)
	kit.frame = keep
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.rod(Kit.SOLID, Vector3(0.88, y1, -0.35), hinge * Vector3(1.45, 0.0, -0.35), 0.012, 0.012, 6)
	# the keys
	kit.use(Kit.LACQUER, c, 0.2)
	kit.box(Kit.SOLID, Vector3(1.92, 0.12, 0.42), up(0.0, y0 + 0.02, 0.62), 0.015)
	kit.box(Kit.SOLID, Vector3(1.60, 0.34, 0.03), up(0.0, y1 + 0.17, 0.22), 0.01)
	for sg: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3(0.12, 0.24, 0.42), up(0.90 * sg, y0 + 0.18, 0.62), 0.02)
	kit.use(Kit.PORCELAIN, Color(0.86, 0.83, 0.74), 0.4)
	for q in 36:
		kit.box(Kit.SOLID, Vector3(0.0445, 0.03, 0.22), up(-0.81 + 1.62 * (float(q) + 0.5) / 36.0, y0 + 0.095, 0.69), 0.004)
	kit.use(Kit.LACQUER, Color(0.03, 0.03, 0.03), 0.4)
	for q in 35:
		if not (q % 7) in [2, 6]:
			kit.box(Kit.SOLID, Vector3(0.024, 0.03, 0.13), up(-0.81 + 1.62 * float(q + 1) / 36.0, y0 + 0.122, 0.64), 0.004)
	kit.use(Kit.PAPER, Color(0.80, 0.76, 0.66), 0.4)
	kit.box(Kit.SOLID, Vector3(0.52, 0.32, 0.008), up(0.05, y1 + 0.19, 0.245) * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3.ZERO), 0.0)
	# three legs, and the lyre
	kit.use(Kit.LACQUER, c, 0.8)
	for p: Vector2 in [Vector2(-0.80, 0.42), Vector2(0.80, 0.42), Vector2(-0.48, -1.95)]:
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.05, 0.05), Vector2(0.06, 0.10), Vector2(0.10, 0.45), Vector2(0.13, y0)]), up(p.x, 0.0, p.y), 14)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.04, 0.0), Vector2(0.06, 0.03), Vector2(0.05, 0.06)]), up(p.x, 0.0, p.y), 12)
		kit.use(Kit.LACQUER, c, 0.8)
	kit.box(Kit.SOLID, Vector3(0.34, 0.05, 0.12), up(0.0, 0.14, 0.18), 0.01)
	for x: float in [-0.12, 0.12]:
		kit.rod(Kit.SOLID, Vector3(x, 0.14, 0.18), Vector3(x * 0.8, y0, 0.24), 0.018, 0.018, 6)
	_solid(Vector3(1.92, 1.16, 1.35), Vector3(0.0, 0.58, 0.10))
	_solid(Vector3(1.35, 1.16, 1.0), Vector3(-0.28, 0.58, -1.0))
	_solid(Vector3(0.95, 1.16, 1.0), Vector3(-0.46, 0.58, -1.95))
	# the stool
	kit.use(Kit.TIMBER, S.EBONY, 0.4)
	for x: float in [-0.40, 0.40]:
		for z: float in [1.28, 1.62]:
			kit.beam(Kit.SOLID, Vector3(x, 0.0, z), Vector3(x, 0.46, z), 0.05, 0.05, 0.01)
	kit.use(Kit.LEATHER, S.BLACK, 0.4)
	kit.cushion(Kit.SOLID, Vector3(0.95, 0.14, 0.44), up(0.0, 0.53, 1.45), 0.05, Vector3(0.0, 0.025, 0.0))
	_solid(Vector3(0.95, 0.6, 0.45), Vector3(0.0, 0.3, 1.45))
	_end()
	candles(f * up(-0.62, y1 + 0.34, 0.24), 1)

# ---- the dining room ----

func _dining() -> void:
	_in(art.DINING)
	rug(at(-14.9, -18.3), 3, Color(0.27, 0.075, 0.10), Vector2(15.6, 6.5))
	var f := at(-14.9, -18.3)
	_begin(f)
	var w := 11.8
	var h := 0.96
	kit.use(Kit.LACQUER, Color(0.06, 0.05, 0.05), 0.4)
	for x: float in [-4.2, 0.0, 4.2]:
		kit.shaft(Kit.SOLID, up(x, 0.08, 0.0), 0.42, 0.42, h - 0.20, 18, 0.02, true)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.66, 0.0), Vector2(0.66, 0.05), Vector2(0.46, 0.09)]), up(x, 0.0, 0.0), 32)
		kit.use(Kit.LACQUER, Color(0.06, 0.05, 0.05), 0.4)
	kit.use(Kit.VENEER, S.ROSE, 0.3)
	kit.box(Kit.SOLID, Vector3(w, 0.10, 1.9), up(0.0, h - 0.05, 0.0), 0.02)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.012, 0.03, 1.912), up(0.0, h - 0.05, 0.0), 0.0)
	_solid(Vector3(w, h, 1.9), Vector3(0.0, h * 0.5, 0.0))
	_end()
	for q in 9:
		var x := -4.8 + 1.2 * float(q)
		for sg: float in [-1.0, 1.0]:
			var gone: bool = art.gale and art.ty_hash(Vector3(x, sg, -18.0)) < 0.4
			if gone:
				continue
			chair(f * up(x, 0.0, 1.22 * sg, 0.0 if sg < 0.0 else PI), Color(0.38, 0.065, 0.06))
			place(f * up(x, h, 0.66 * sg, 0.0 if sg > 0.0 else PI))
	chair(f * up(-6.45, 0.0, 0.0, PI * 0.5), Color(0.38, 0.065, 0.06))
	chair(f * up(6.45, 0.0, 0.0, -PI * 0.5), Color(0.38, 0.065, 0.06))
	place(f * up(-5.45, h, 0.0, -PI * 0.5))
	place(f * up(5.45, h, 0.0, PI * 0.5))
	for x: float in [-3.6, 0.0, 3.6]:
		candles(f * up(x, h, 0.0), 7)
	for x: float in [-1.8, 1.8]:
		lilies(f * up(x, h, 0.0), 0.42)
	rods(Vector3(-14.9, 6.95, -18.3), 8.6, 0.95)
	for x: float in [-20.2, -10.6]:
		burst(Vector3(x, 5.6, -8.2), 1.25, 0.80, 1.5, 10.5)
	# a long side table to carve at, two against the wall
	console(at(-20.2, -8.8, 180.0), 4.2, 1.08, 1.05, S.EBONY.lightened(0.05), Kit.VERDE)
	for x: float in [-21.4, -20.2, -19.0]:
		cloche(at(x, -8.8, 0.0, 1.08))
	for x: float in [-20.0, -8.6]:
		console(at(x, -26.0), 3.0, 1.04, 0.55, S.EBONY.lightened(0.05))
		table_lamp(at(x - 1.1, -26.0, 0.0, 1.04), 0.72, Kit.BRASS, S.BRASS, 0.8, 4.8)
		table_lamp(at(x + 1.1, -26.0, 0.0, 1.04), 0.72, Kit.BRASS, S.BRASS, 0.8, 4.8)
		vase(at(x, -26.0, 0.0, 1.04), 0.6, Kit.LACQUER, Color(0.09, 0.08, 0.08), 0)
	tub(at(-13.4, -6.5, 205.0), Color(0.30, 0.09, 0.14))
	tub(at(-16.2, -6.5, 155.0), Color(0.30, 0.09, 0.14))
	round_table(at(-14.8, -5.9), 0.42, 0.62)
	torchere(at(-24.9, -5.0), 2.4, 1.3)
	torchere(at(-24.9, -17.9), 2.4, 1.3)
	torchere(at(-4.9, -20.6), 2.4, 1.3)
	palm(at(-24.7, -25.4), 3.3)
	palm(at(-5.2, -25.4), 3.3)

# A place laid at a table: plates, glass, silver.
func place(f: Transform3D) -> void:
	_begin(f, false)
	kit.small = true
	kit.use(Kit.PORCELAIN, Color(0.86, 0.85, 0.80), 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.175, 0.018), Vector2(0.17, 0.022), Vector2(0.11, 0.010), Vector2(0.0, 0.009)]), Transform3D(), 22)
	kit.use(Kit.GILT, S.GOLD, 0.4)
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, 0.021, 0.0), 0.17, 22), 0.003, 0.003, 3)
	kit.use(Kit.LINEN, Color(0.80, 0.78, 0.72), 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.06, 0.012), Vector2(0.045, 0.06), Vector2(0.0, 0.15)]), Transform3D(), 6)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	for x: float in [-0.235, 0.225, 0.262]:
		kit.box(Kit.SOLID, Vector3(0.014, 0.005, 0.22), up(x, 0.003, 0.0), 0.0)
	kit.use(1, Color(0.70, 0.76, 0.80), 0.16)
	for p: Vector3 in [Vector3(0.20, 0.0, -0.19), Vector3(0.30, 0.0, -0.14)]:
		kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.036, 0.002), Vector2(0.006, 0.010), Vector2(0.005, 0.10), Vector2(0.034, 0.14), Vector2(0.040, 0.19), Vector2(0.034, 0.22)]), up(p.x, 0.0, p.z), 9)
	_end()

func cloche(f: Transform3D) -> void:
	_begin(f)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.40, 0.0), Vector2(0.42, 0.012), Vector2(0.34, 0.02), Vector2(0.33, 0.05), Vector2(0.31, 0.15), Vector2(0.22, 0.25), Vector2(0.08, 0.30), Vector2(0.02, 0.31), Vector2(0.03, 0.34), Vector2(0.0, 0.36)]), Transform3D(), 28)
	_end()

# Three hundred rods of glass over the table, their ends cut to a wave.
func rods(p: Vector3, w: float, d: float) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark(0.3)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.2, 0.07, d + 0.2), up(0.0, -1.15, 0.0), 0.015)
	for x: float in [-w * 0.38, 0.0, w * 0.38]:
		kit.rod(Kit.SOLID, Vector3(x, 0.0, 0.0), Vector3(x, -1.15, 0.0), 0.02, 0.02, 6)
	var nx := 54
	var nz := 6
	for i in nx:
		for j in nz:
			var u := (float(i) + 0.5) / float(nx)
			var v := (float(j) + 0.5) / float(nz)
			var h := 0.62 + 0.34 * sin(u * TAU * 1.5 + v * 1.9) + 0.30 * (1.0 - absf(v - 0.5) * 2.0)
			kit.use(1, Color(1.0, 0.86, 0.66), 0.0 if out else 0.95 + 0.4 * fposmod(float(i * 7 + j * 3) * 0.137, 1.0))
			kit.box(Kit.GLOW, Vector3(0.032, h, 0.032), up((u - 0.5) * w, -1.18 - h * 0.5, (v - 0.5) * d, float(i * j) * 0.7), 0.0)
	if not out:
		for x: float in [-w * 0.33, 0.0, w * 0.33]:
			(_lamp(Vector3(x, -1.95, 0.0), 1.45, 9.5) as Light3D).light_specular = 0.12
	_end()

# ---- the kitchen ----

const STEEL := Color(0.62, 0.63, 0.65)

func _kitchen() -> void:
	_in(art.KITCHEN)
	island(at(-41.4, -11.6), 8.4, 1.5, Kit.WHITE, Color(0.80, 0.80, 0.78))
	island(at(-41.4, -17.6), 8.4, 1.5, Kit.CHROME, STEEL)
	pans(Vector3(-41.4, 2.85, -11.6), 6.4)
	# the ranges along the north wall, a hood of copper over them
	stove(at(-41.4, -26.3), 6.4)
	counter(at(-47.0, -26.3), 4.4, 0.9)
	counter(at(-35.4, -26.3), 5.2, 0.9)
	_shelves(at(-47.0, -26.3), 4.0, 2)
	_shelves(at(-35.4, -26.3), 4.8, 2)
	# sinks and plates along the south
	counter(at(-44.2, -4.2, 180.0), 10.4, 0.9, true)
	_shelves(at(-44.2, -4.2, 180.0), 9.6, 4)
	cold_press(at(-33.75, -4.2, 180.0))
	# a block to cut on, and a table by the glass
	_begin(at(-41.4, -22.2))
	kit.use(Kit.TIMBER, Color(0.56, 0.42, 0.27), 0.3)
	kit.box(Kit.SOLID, Vector3(2.2, 0.36, 1.1), up(0.0, 0.88, 0.0), 0.03)
	for x: float in [-0.92, 0.92]:
		for z: float in [-0.40, 0.40]:
			kit.beam(Kit.SOLID, Vector3(x, 0.0, z), Vector3(x, 0.72, z), 0.14, 0.14, 0.02)
	_solid(Vector3(2.2, 1.06, 1.1), Vector3(0.0, 0.53, 0.0))
	_end()
	round_table(at(-47.6, -14.6), 0.72, 0.92, Kit.WHITE, Color(0.80, 0.80, 0.78))
	for a: float in [100.0, 215.0, 325.0]:
		var v := Vector2.from_angle(deg_to_rad(a))
		chair(at(-47.6 + v.x * 1.02, -14.6 + v.y * 1.02, rad_to_deg(atan2(-v.x, -v.y))), Color(0.14, 0.26, 0.21), S.BLACK)
	vase(at(-47.6, -14.6, 0.0, 0.92), 0.4, Kit.CERAMIC, Color(0.55, 0.52, 0.44), 0)
	for p: Vector2 in [Vector2(-44.2, -17.6), Vector2(-38.6, -17.6), Vector2(-29.4, -14.8), Vector2(-47.4, -8.6), Vector2(-37.0, -7.4)]:
		pendant(Vector3(p.x, 4.9, p.y))

func island(f: Transform3D, w: float, d: float, top: int, c: Color) -> void:
	_begin(f)
	var h := 1.12
	kit.use(Kit.LACQUER, Color(0.11, 0.20, 0.165), 0.3)
	kit.box(Kit.SOLID, Vector3(w - 0.16, h - 0.22, d - 0.16), up(0.0, 0.14 + (h - 0.22) * 0.5, 0.0), 0.015)
	kit.use(Kit.IRON, Color(0.07, 0.07, 0.07), 0.3)
	kit.box(Kit.SOLID, Vector3(w - 0.32, 0.14, d - 0.32), up(0.0, 0.07, 0.0), 0.0)
	var n := roundi(w / 0.84)
	for sg: float in [-1.0, 1.0]:
		for q in n:
			var x := (float(q) + 0.5 - float(n) * 0.5) * (w - 0.2) / float(n)
			var g := Transform3D(Basis(Vector3.UP, 0.0 if sg > 0.0 else PI), Vector3(x, 0.0, (d * 0.5 - 0.08) * sg))
			kit.use(Kit.LACQUER, Color(0.12, 0.215, 0.18), 0.1 * float(q))
			kit.panel(Kit.SOLID, g * up(0.0, 0.14 + (h - 0.22) * 0.5, 0.0), (w - 0.2) / float(n) - 0.05, h - 0.32, 0.02, 0.03)
			kit.use(Kit.BRASS, S.BRASS, 0.4)
			kit.rod(Kit.SOLID, g * Vector3(-0.13, h - 0.30, 0.055), g * Vector3(0.13, h - 0.30, 0.055), 0.010, 0.010, 6, true)
	kit.use(top, c, fposmod(f.origin.z * 0.37, 1.0))
	kit.box(Kit.SOLID, Vector3(w, 0.08, d), up(0.0, h - 0.04, 0.0), 0.015)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), "stone" if top != Kit.CHROME else "steel")
	# what is left out on it
	var rng: RandomNumberGenerator = art.roll(f.origin, 41)
	for q in 5:
		var x := rng.randf_range(-w * 0.44, w * 0.44)
		var z := rng.randf_range(-0.35, 0.35)
		kit.use([Kit.COPPER, Kit.CERAMIC, Kit.CHROME][q % 3], [Color(0.88, 0.54, 0.38), Color(0.72, 0.68, 0.58), S.SILVER][q % 3], rng.randf())
		var s := rng.randf_range(0.15, 0.24)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(s * 0.6, 0.0), Vector2(s * 0.95, s * 0.4), Vector2(s, s * 0.85), Vector2(s * 0.94, s * 0.85), Vector2(s * 0.85, s * 0.4), Vector2(0.0, s * 0.15)]), up(x, h, z), 20)
	_end()

func counter(f: Transform3D, w: float, h := 1.12, sinks := false) -> void:
	h = 1.12
	_begin(f)
	var d := 0.85
	kit.use(Kit.LACQUER, Color(0.11, 0.20, 0.165), 0.3)
	kit.box(Kit.SOLID, Vector3(w, h - 0.22, d - 0.08), up(0.0, 0.14 + (h - 0.22) * 0.5, (d - 0.08) * 0.5), 0.01)
	kit.use(Kit.IRON, Color(0.07, 0.07, 0.07), 0.3)
	kit.box(Kit.SOLID, Vector3(w, 0.14, d - 0.18), up(0.0, 0.07, (d - 0.18) * 0.5), 0.0)
	var n := maxi(1, roundi(w / 0.84))
	for q in n:
		var x := (float(q) + 0.5 - float(n) * 0.5) * w / float(n)
		kit.use(Kit.LACQUER, Color(0.12, 0.215, 0.18), 0.1 * float(q))
		kit.panel(Kit.SOLID, up(x, 0.14 + (h - 0.22) * 0.5, d - 0.08), w / float(n) - 0.05, h - 0.32, 0.02, 0.03)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.rod(Kit.SOLID, Vector3(x - 0.13, h - 0.30, d - 0.025), Vector3(x + 0.13, h - 0.30, d - 0.025), 0.010, 0.010, 6, true)
	kit.use(Kit.WHITE, Color(0.80, 0.80, 0.78), fposmod(f.origin.x * 0.21, 1.0))
	kit.box(Kit.SOLID, Vector3(w, 0.08, d), up(0.0, h - 0.04, d * 0.5), 0.015)
	if sinks:
		for x: float in [-1.6, 1.6]:
			kit.use(Kit.PORCELAIN, Color(0.84, 0.84, 0.82), 0.4)
			kit.framed(Kit.SOLID, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, h + 0.001, d * 0.5)), 1.1, 0.58, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.05), Vector2(0.05, 0.05), Vector2(0.08, -0.02)]))
			kit.use(Kit.IRON, Color(0.10, 0.10, 0.10), 0.4)
			kit.quad(Kit.SOLID, Vector3(x - 0.5, h + 0.004, d * 0.5 + 0.24), Vector3(x + 0.5, h + 0.004, d * 0.5 + 0.24), Vector3(x + 0.5, h + 0.004, d * 0.5 - 0.24), Vector3(x - 0.5, h + 0.004, d * 0.5 - 0.24))
			kit.use(Kit.BRASS, S.BRASS, 0.4)
			kit.tube(Kit.SOLID, PackedVector3Array([Vector3(x, h, 0.12), Vector3(x, h + 0.42, 0.12), Vector3(x, h + 0.50, 0.20), Vector3(x, h + 0.46, 0.32), Vector3(x, h + 0.36, 0.34)]), 0.018, 0.016, 8)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, d * 0.5), "stone")
	_end()

# Open shelves on a wall over a counter, plates and pots along them.
func _shelves(f: Transform3D, w: float, key: int) -> void:
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 43)
	for s in 2:
		var y := 1.78 + 0.62 * float(s)
		kit.use(Kit.TIMBER, S.WALNUT, 0.3)
		kit.box(Kit.SOLID, Vector3(w, 0.05, 0.34), up(0.0, y, 0.17), 0.008)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		var n := maxi(2, roundi(w / 1.4))
		for q in n + 1:
			var x := (float(q) / float(n) - 0.5) * (w - 0.3)
			kit.beam(Kit.SOLID, Vector3(x, y - 0.03, 0.30), Vector3(x, y - 0.26, 0.01), 0.02, 0.03, 0.0)
		kit.small = true
		var x := -w * 0.5 + 0.18
		while x < w * 0.5 - 0.2:
			var what := (rng.randi() + key) % 4
			if what == 0:
				kit.use(Kit.PORCELAIN, Color(0.84, 0.83, 0.78), rng.randf())
				for k in rng.randi_range(4, 9):
					kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.13, 0.014), Vector2(0.0, 0.012)]), up(x, y + 0.026 + 0.013 * float(k), 0.17), 14)
			elif what == 1:
				var s_ := rng.randf_range(0.07, 0.11)
				kit.use(Kit.COPPER, Color(0.88, 0.54, 0.38), rng.randf())
				kit.turned(Kit.SOLID, PackedVector2Array([Vector2(s_, 0.0), Vector2(s_ * 1.06, s_ * 1.9), Vector2(s_, s_ * 1.9), Vector2(0.03, s_ * 2.2), Vector2(0.02, s_ * 2.5), Vector2(0.0, s_ * 2.5)]), up(x, y + 0.026, 0.17), 16)
			else:
				var s_ := rng.randf_range(0.055, 0.09)
				kit.use(Kit.CERAMIC, [Color(0.70, 0.66, 0.55), Color(0.14, 0.27, 0.25), Color(0.50, 0.24, 0.13)][rng.randi() % 3], rng.randf())
				kit.turned(Kit.SOLID, PackedVector2Array([Vector2(s_ * 0.8, 0.0), Vector2(s_, s_ * 0.7), Vector2(s_, s_ * 2.2), Vector2(s_ * 0.7, s_ * 2.8), Vector2(s_ * 0.75, s_ * 3.0), Vector2(0.0, s_ * 3.0)]), up(x, y + 0.026, 0.17), 14)
			x += rng.randf_range(0.24, 0.34)
		kit.small = false
	_end()

func stove(f: Transform3D, w: float) -> void:
	_begin(f)
	var h := 1.12
	var d := 0.95
	kit.use(Kit.IRON, Color(0.085, 0.085, 0.09), 0.3)
	kit.box(Kit.SOLID, Vector3(w, h - 0.16, d), up(0.0, 0.16 + (h - 0.16) * 0.5, d * 0.5), 0.02)
	var n := 5
	for q in n:
		var x := (float(q) + 0.5 - float(n) * 0.5) * w / float(n)
		kit.use(Kit.LACQUER, Color(0.075, 0.075, 0.08), 0.1 * float(q))
		kit.panel(Kit.SOLID, up(x, 0.52, d), w / float(n) - 0.10, 0.60, 0.035, 0.03)
		kit.use(Kit.CHROME, S.SILVER, 0.4)
		kit.rod(Kit.SOLID, Vector3(x - 0.45, 0.88, d + 0.09), Vector3(x + 0.45, 0.88, d + 0.09), 0.016, 0.016, 8, true)
		for k in 4:
			kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.035, 0.0), Vector2(0.032, 0.03), Vector2(0.0, 0.035)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x - 0.36 + 0.24 * float(k), 1.0, d)), 12)
		kit.use(Kit.IRON, Color(0.05, 0.05, 0.05), 0.5)
		for z: float in [0.28, 0.68]:
			kit.tube(Kit.SOLID, _ring(Vector3(x, h + 0.025, z), 0.13, 14), 0.014, 0.014, 4)
			for k in 3:
				var a := PI * float(k) / 3.0
				kit.beam(Kit.SOLID, Vector3(x - cos(a) * 0.17, h + 0.035, z - sin(a) * 0.17), Vector3(x + cos(a) * 0.17, h + 0.035, z + sin(a) * 0.17), 0.018, 0.02, 0.0)
	kit.use(Kit.CHROME, STEEL, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.02, 0.05, d + 0.03), up(0.0, h - 0.02, d * 0.5), 0.01)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, d * 0.5), "steel")
	for q: Array in [[-2.55, 0.68, 0.23, 0.28], [-0.1, 0.28, 0.20, 0.20], [1.3, 0.66, 0.26, 0.36]]:
		kit.use(Kit.COPPER, Color(0.88, 0.54, 0.38), 0.3)
		var r: float = q[2]
		var hh: float = q[3]
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.96, 0.0), Vector2(r, 0.03), Vector2(r, hh), Vector2(r * 1.04, hh + 0.012), Vector2(r * 0.94, hh + 0.02), Vector2(r * 0.92, hh * 0.2), Vector2(0.0, hh * 0.18)]), up(q[0], h + 0.045, q[1]), 24)
	# the hood
	kit.use(Kit.COPPER, Color(0.94, 0.62, 0.46), 1.0)
	var lo := 2.55
	var a0 := [Vector3(-w * 0.5 - 0.1, lo + 0.22, 1.18), Vector3(w * 0.5 + 0.1, lo + 0.22, 1.18), Vector3(w * 0.5 + 0.1, lo + 0.22, 0.0), Vector3(-w * 0.5 - 0.1, lo + 0.22, 0.0)]
	var a1 := [Vector3(-w * 0.26, 4.92, 0.62), Vector3(w * 0.26, 4.92, 0.62), Vector3(w * 0.26, 4.92, 0.0), Vector3(-w * 0.26, 4.92, 0.0)]
	for q: int in [0, 1, 3]:
		var a: Vector3 = a0[q]
		var b: Vector3 = a0[(q + 1) % 4]
		var c: Vector3 = a1[(q + 1) % 4]
		var e: Vector3 = a1[q]
		var nn := (b - a).cross(e - a).normalized()
		if nn.y < 0.0:
			nn = -nn
		kit.facet(Kit.SOLID, a, b, c, e, nn, Vector2(0, 2.2), Vector2(a.distance_to(b), 2.2), Vector2(a.distance_to(b), 0), Vector2(0, 0))
	kit.box(Kit.SOLID, Vector3(w + 0.22, 0.24, 1.2), up(0.0, lo + 0.12, 0.6), 0.015)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.rod(Kit.SOLID, Vector3(-w * 0.5, lo - 0.08, 1.24), Vector3(w * 0.5, lo - 0.08, 1.24), 0.016, 0.016, 8, true)
	kit.box(Kit.SOLID, Vector3(w + 0.26, 0.035, 1.24), up(0.0, lo + 0.01, 0.6), 0.008)
	_solid(Vector3(w + 0.2, 2.4, 1.2), Vector3(0.0, lo + 1.2, 0.6), "steel")
	var out := _dark(0.4)
	kit.use(3, Color(1.0, 0.86, 0.66), 0.0 if out else 1.1)
	kit.heavy = false
	kit.quad(Kit.GLOW, Vector3(-w * 0.4, lo - 0.012, 0.35), Vector3(w * 0.4, lo - 0.012, 0.35), Vector3(w * 0.4, lo - 0.012, 0.85), Vector3(-w * 0.4, lo - 0.012, 0.85), Vector2(0, 0), Vector2(w * 0.8, 0), Vector2(w * 0.8, 0.5), Vector2(0, 0.5))
	if not out:
		for x: float in [-1.6, 1.6]:
			_lamp(Vector3(x, lo - 0.25, 0.6), 0.6, 5.2)
	_end()

# A rail hung over an island with copper on it.
func pans(p: Vector3, w: float) -> void:
	_begin(Transform3D(Basis.IDENTITY, p))
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for z: float in [-0.42, 0.42]:
		kit.rod(Kit.SOLID, Vector3(-w * 0.5, 0.0, z), Vector3(w * 0.5, 0.0, z), 0.018, 0.018, 8, true)
	for x: float in [-w * 0.46, 0.0, w * 0.46]:
		kit.rod(Kit.SOLID, Vector3(x, 0.0, -0.42), Vector3(x, 0.0, 0.42), 0.014, 0.014, 6, true)
		kit.rod(Kit.SOLID, Vector3(x, 0.0, 0.0), Vector3(x, 4.9 - p.y, 0.0), 0.012, 0.012, 6)
	var rng: RandomNumberGenerator = art.roll(p, 47)
	for q in 15:
		var x := -w * 0.47 + w * 0.94 * (float(q) + rng.randf_range(0.2, 0.8)) / 15.0
		var z := 0.42 if q % 2 == 0 else -0.42
		var r := rng.randf_range(0.10, 0.19)
		kit.use(Kit.COPPER, Color(0.88, 0.54, 0.38), rng.randf())
		var g := up(x, -0.10 - r * 1.9, z, rng.randf_range(-0.7, 0.7)) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.12, 0.12)), Vector3.ZERO)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.92, 0.002), Vector2(r, 0.02), Vector2(r * 1.03, r * 0.55), Vector2(r * 0.98, r * 0.55), Vector2(r * 0.95, 0.025), Vector2(0.0, 0.012)]), g, 20)
		kit.use(Kit.IRON, Color(0.12, 0.11, 0.10), 0.4)
		kit.beam(Kit.SOLID, g * Vector3(0.0, r * 0.35, -r), g * Vector3(0.0, r * 0.45, -r - 0.24 - r * 0.7), 0.028, 0.012, 0.0)
	_end()

func cold_press(f: Transform3D) -> void:
	_begin(f)
	var w := 2.5
	var h := 2.55
	var d := 0.95
	kit.use(Kit.CHROME, STEEL, 0.3)
	kit.box(Kit.SOLID, Vector3(w, h - 0.12, d - 0.06), up(0.0, 0.12 + (h - 0.12) * 0.5, (d - 0.06) * 0.5), 0.05)
	kit.box(Kit.SOLID, Vector3(w * 0.7, 0.18, d * 0.6), up(0.0, h + 0.09, d * 0.4), 0.03)
	for q in 2:
		var x := (float(q) - 0.5) * w * 0.5
		kit.use(Kit.CHROME, STEEL, 0.2 + 0.4 * float(q))
		kit.panel(Kit.SOLID, up(x, 1.45, d - 0.06), w * 0.5 - 0.06, 1.95, 0.05, 0.05)
		kit.panel(Kit.SOLID, up(x, 0.29, d - 0.06), w * 0.5 - 0.06, 0.30, 0.04, 0.03)
		kit.rod(Kit.SOLID, Vector3(0.10 * (float(q) * 2.0 - 1.0), 1.1, d + 0.05), Vector3(0.10 * (float(q) * 2.0 - 1.0), 1.8, d + 0.05), 0.02, 0.02, 8, true)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, d * 0.5), "steel")
	_end()

# A globe of opal glass on a stem.
func pendant(p: Vector3, drop := 1.35, r := 0.30, strength := 0.60, reach := 7.0) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark(0.5)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.rod(Kit.SOLID, Vector3.ZERO, Vector3(0.0, -drop + r, 0.0), 0.014, 0.014, 6)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.10, -drop + r * 0.92), Vector2(0.11, -drop + r * 1.02), Vector2(0.03, -drop + r * 1.2)]), Transform3D(), 16)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.09, -0.03), Vector2(0.10, 0.0)]), Transform3D(), 16)
	kit.use(1, Color(1.0, 0.90, 0.74), 0.0 if out else 1.7)
	ball_(up(0.0, -drop, 0.0), r, 22, Kit.GLOW)
	if not out:
		_lamp(Vector3(0.0, -drop - 0.45, 0.0), strength, reach, Color(1.0, 0.88, 0.74))
	_end()

# ---- the study ----

func _study() -> void:
	_in(art.STUDY)
	rug(at(14.9, 14.25), 0, Color(0.10, 0.17, 0.27), Vector2(5.6, 5.6))
	orrery(Vector3(14.9, 0.0, 14.25))
	desk(at(21.0, 20.0, -135.0))
	for z: float in [6.1, 8.3, 10.5]:
		books(at(25.6, z, -90.0), 2.16, 4.6, S.EBONY.lightened(0.10), 0.42, 0.95)
	for x: float in [5.5, 7.7, 9.9]:
		books(at(x, 24.3, 180.0), 2.16, 4.6, S.EBONY.lightened(0.10), 0.42, 0.95)
	console(at(18.6, 4.55), 4.6, 1.0, 0.7, S.WALNUT, Kit.VERDE)
	model_ship(at(18.6, 4.55, 0.0, 1.0))
	table_lamp(at(16.7, 4.55, 0.0, 1.0), 0.7, Kit.BRASS, S.BRASS, 0.9, 5.0)
	console(at(4.55, 20.0, 90.0), 3.4, 1.0, 0.6, S.WALNUT, Kit.VERDE)
	table_lamp(at(4.55, 21.2, 90.0, 1.0), 0.7, Kit.BRASS, S.BRASS, 0.9, 5.0)
	vase(at(4.55, 19.4, 90.0, 1.0), 0.45, Kit.CERAMIC, Color(0.12, 0.22, 0.34), 2)
	telescope(at(21.8, 8.2, 140.0))
	globe(at(8.6, 20.0), 0.55)
	tub(at(11.4, 21.6, 200.0), Color(0.12, 0.21, 0.33))
	tub(at(17.0, 22.6, 190.0), Color(0.12, 0.21, 0.33))
	floor_lamp(at(18.2, 23.4), 1.95, 1.0, 5.6)
	torchere(at(5.2, 12.2), 2.35, 1.2)
	leafy(at(24.7, 23.4), 2.3, Kit.BRASS, S.BRASS)

# The planets in brass round a lamp for a sun, each going at its own pace, in a
# cage of rings: their shadows go round the stars on the ceiling.
func orrery(o: Vector3) -> void:
	_begin(Transform3D(Basis.IDENTITY, o))
	kit.use(Kit.NERO, S.BLACK, 0.3)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(1.95, 0.0), Vector2(1.95, 0.20), Vector2(1.90, 0.22)]), Transform3D(), 48)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(1.91, 0.215), Vector2(1.25, 0.225), Vector2(1.22, 0.24), Vector2(1.22, 0.42), Vector2(1.17, 0.45), Vector2(0.0, 0.455)]), Transform3D(), 48)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.62, 0.45), Vector2(0.60, 0.52), Vector2(0.30, 0.62), Vector2(0.16, 0.80), Vector2(0.11, 1.1), Vector2(0.15, 1.30), Vector2(0.09, 1.42), Vector2(0.075, 3.0), Vector2(0.12, 3.12), Vector2(0.05, 3.25)]), Transform3D(), 28)
	for q in 36:
		var a := TAU * float(q) / 36.0
		kit.box(Kit.SOLID, Vector3(0.02, 0.008, 0.20 if q % 3 == 0 else 0.10), Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(cos(a) * 1.72, 0.222, sin(a) * 1.72)), 0.0)
	# the rail round it
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, 0.98, 0.0), 1.86, 48), 0.03, 0.03, 8)
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, 0.62, 0.0), 1.86, 48), 0.014, 0.014, 6)
	for q in 12:
		var a := TAU * float(q) / 12.0
		kit.rod(Kit.SOLID, Vector3(cos(a) * 1.86, 0.2, sin(a) * 1.86), Vector3(cos(a) * 1.86, 0.98, sin(a) * 1.86), 0.018, 0.018, 6)
	art.fk.collide_cyl(1.95, 1.02, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.51, 0.0)), "steel")
	# the cage
	var c := Vector3(0.0, 3.62, 0.0)
	for g: Array in [[Basis.IDENTITY, 1.98, 0.035], [Basis(Vector3.RIGHT, deg_to_rad(23.5)), 1.90, 0.045], [Basis(Vector3.RIGHT, PI * 0.5), 2.04, 0.030], [Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5), 2.04, 0.030]]:
		var pts := PackedVector3Array()
		for p in _ring(Vector3.ZERO, g[1], 64):
			pts.append(c + (g[0] as Basis) * p)
		kit.tube(Kit.SOLID, pts, g[2], g[2], 6)
	for q in 4:
		var a := PI * 0.25 + PI * 0.5 * float(q)
		kit.tube(Kit.SOLID, PackedVector3Array([Vector3(cos(a) * 1.15, 0.45, sin(a) * 1.15), Vector3(cos(a) * 1.65, 1.6, sin(a) * 1.65), Vector3(cos(a) * 1.98, 3.62, sin(a) * 1.98)]), 0.03, 0.022, 7)
	# the sun
	var out := _dark(0.0)
	kit.heavy = false
	kit.use(1, Color(1.0, 0.80, 0.46), 0.0 if out else 3.4)
	ball_(Transform3D(Basis.IDENTITY, c), 0.24, 24, Kit.GLOW)
	if not out:
		art.lamp(kit.frame * c, Color(1.0, 0.79, 0.55), 3.3, 14.0, true, Vector3.ZERO, 0.0, true)
	_end()
	var set_ := [[0.42, 0.045, 0.62, Kit.CERAMIC, Color(0.50, 0.42, 0.34)], [0.62, 0.07, 0.45, Kit.CERAMIC, Color(0.80, 0.70, 0.50)], [0.86, 0.08, 0.34, Kit.CERAMIC, Color(0.10, 0.28, 0.42)], [1.08, 0.06, 0.26, Kit.CERAMIC, Color(0.56, 0.20, 0.10)],
		[1.36, 0.16, 0.145, Kit.TRAVERTINE, Color(0.82, 0.62, 0.42)], [1.62, 0.13, 0.10, Kit.BRASS, S.GOLD], [1.80, 0.09, 0.07, Kit.VERDE, S.GREEN]]
	for q in set_.size():
		var s: Array = set_[q]
		var y := 3.02 - 0.10 * float(q)
		var m := _mover(o + Vector3(0.0, y, 0.0), Vector3.UP, s[2])
		(m[0] as Node3D).rotation.y = float(q) * 2.4
		var k: Kit = m[1]
		k.use(Kit.BRASS, S.BRASS, 0.4)
		k.turned(Kit.SOLID, PackedVector2Array([Vector2(0.11, -0.035), Vector2(0.11, 0.035)]), Transform3D(), 18)
		var r: float = s[0]
		k.tube(Kit.SOLID, PackedVector3Array([Vector3(0.08, 0.0, 0.0), Vector3(r * 0.7, 0.0, 0.0), Vector3(r, 0.06, 0.0), Vector3(r, 3.62 - y - float(s[1]), 0.0)]), 0.012, 0.009, 6)
		k.rod(Kit.SOLID, Vector3(-0.08, 0.0, 0.0), Vector3(-0.26 - 0.05 * r, 0.0, 0.0), 0.012, 0.012, 5)
		ball_(Transform3D(Basis.IDENTITY, Vector3(-0.28 - 0.05 * r, 0.0, 0.0)), 0.035, 10, Kit.SOLID, k)
		k.use(s[3], s[4], 0.4)
		ball_(Transform3D(Basis.IDENTITY, Vector3(r, 3.62 - y, 0.0)), s[1], 22, Kit.SOLID, k)
		k.use(Kit.BRASS, S.BRASS, 0.4)
		if q == 5:
			for rr: float in [0.19, 0.23, 0.27]:
				var pts := PackedVector3Array()
				for p in _ring(Vector3.ZERO, rr, 28):
					pts.append(Vector3(r, 3.62 - y, 0.0) + Basis(Vector3.BACK, 0.42) * p)
				k.tube(Kit.SOLID, pts, 0.010, 0.010, 4)
		if q == 2:
			k.tube(Kit.SOLID, PackedVector3Array([Vector3(r, 3.62 - y - 0.12, 0.0), Vector3(r + 0.14, 3.62 - y - 0.10, 0.0), Vector3(r + 0.16, 3.62 - y, 0.0)]), 0.006, 0.006, 4)
			ball_(Transform3D(Basis.IDENTITY, Vector3(r + 0.16, 3.62 - y, 0.0)), 0.024, 10, Kit.SOLID, k)
		_moved(m)

func desk(f: Transform3D) -> void:
	_begin(f)
	var w := 3.0
	var d := 1.5
	var h := 0.98
	for sg: float in [-1.0, 1.0]:
		kit.use(Kit.VENEER, S.WALNUT, 0.3 + 0.2 * sg)
		kit.box(Kit.SOLID, Vector3(0.82, h - 0.10, d - 0.16), up((w * 0.5 - 0.46) * sg, (h - 0.10) * 0.5, 0.0), 0.06)
		for q in 3:
			for e: float in [-1.0, 1.0]:
				kit.use(Kit.VENEER, S.WALNUT, 0.15 * float(q))
				var g := Transform3D(Basis(Vector3.UP, 0.0 if e > 0.0 else PI), Vector3((w * 0.5 - 0.46) * sg, 0.20 + 0.28 * float(q), (d * 0.5 - 0.08) * e))
				kit.panel(Kit.SOLID, g, 0.62, 0.22, 0.02, 0.02)
				kit.use(Kit.BRASS, S.BRASS, 0.4)
				kit.rod(Kit.SOLID, g * Vector3(-0.09, 0.0, 0.045), g * Vector3(0.09, 0.0, 0.045), 0.010, 0.010, 6, true)
	kit.use(Kit.VENEER, S.WALNUT, 0.8)
	kit.box(Kit.SOLID, Vector3(w - 1.7, h - 0.30, 0.05), up(0.0, (h - 0.10) * 0.5 + 0.05, 0.25), 0.01)
	kit.box(Kit.SOLID, Vector3(w, 0.11, d), up(0.0, h - 0.055, 0.0), 0.035)
	kit.use(Kit.LEATHER, Color(0.10, 0.17, 0.26), 0.4)
	kit.quad(Kit.SOLID, Vector3(-w * 0.5 + 0.14, h + 0.002, d * 0.5 - 0.14), Vector3(w * 0.5 - 0.14, h + 0.002, d * 0.5 - 0.14), Vector3(w * 0.5 - 0.14, h + 0.002, -d * 0.5 + 0.14), Vector3(-w * 0.5 + 0.14, h + 0.002, -d * 0.5 + 0.14), Vector2(0, d), Vector2(w, d), Vector2(w, 0), Vector2(0, 0))
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0))
	# what is on it: charts, a rule, ink
	var rng: RandomNumberGenerator = art.roll(f.origin, 53)
	for q in 5:
		kit.use(Kit.PAPER, Color(0.78, 0.72, 0.58).darkened(rng.randf() * 0.2), rng.randf())
		kit.box(Kit.SOLID, Vector3(rng.randf_range(0.3, 0.8), 0.003, rng.randf_range(0.25, 0.55)), up(rng.randf_range(-0.8, 0.7), h + 0.005 + 0.003 * float(q), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.4, 0.4)), 0.0)
	kit.use(Kit.PAPER, Color(0.74, 0.68, 0.54), 0.4)
	for q in 3:
		kit.rod(Kit.SOLID, Vector3(0.75 + 0.07 * float(q), h + 0.035, -0.45), Vector3(0.85 + 0.07 * float(q), h + 0.035, 0.42), 0.032, 0.032, 10, true)
	_end()
	bankers(f * up(-0.95, h, 0.18, PI))
	tub(f * up(0.0, 0.0, -1.42), Color(0.17, 0.10, 0.06), Kit.LEATHER)

func telescope(f: Transform3D) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.WALNUT, 0.4)
	var top := Vector3(0.0, 1.42, 0.0)
	for q in 3:
		var a := PI * 0.5 + TAU * float(q) / 3.0
		kit.beam(Kit.SOLID, Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62), top, 0.05, 0.05, 0.01)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.10, 1.38), Vector2(0.10, 1.46), Vector2(0.04, 1.50), Vector2(0.04, 1.60)]), Transform3D(), 16)
	var t := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.42), Vector3(0.0, 1.66, 0.0))
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.035, -0.95), Vector2(0.045, -0.93), Vector2(0.045, -0.80), Vector2(0.03, -0.79), Vector2(0.03, -0.62), Vector2(0.065, -0.60), Vector2(0.065, -0.55), Vector2(0.085, -0.52), Vector2(0.085, 0.95), Vector2(0.10, 0.96), Vector2(0.10, 1.10), Vector2(0.085, 1.10), Vector2(0.08, 1.0), Vector2(0.0, 0.99)]), t, 22)
	art.fk.collide_cyl(0.42, 1.7, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)), "steel")
	_end()

func model_ship(f: Transform3D) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.EBONY, 0.4)
	kit.box(Kit.SOLID, Vector3(1.3, 0.05, 0.3), up(0.0, 0.025, 0.0), 0.01)
	kit.use(Kit.TIMBER, Color(0.46, 0.27, 0.15), 0.4)
	var rows: Array = []
	for q in 9:
		var u := float(q) / 8.0
		var w := 0.11 * sin(PI * clampf(u * 0.92 + 0.06, 0.0, 1.0))
		rows.append([Vector3(-0.55 + 1.1 * u, 0.0, 0.0), w])
	for q in 8:
		var a: Vector3 = rows[q][0]
		var b: Vector3 = rows[q + 1][0]
		var wa: float = rows[q][1]
		var wb: float = rows[q + 1][1]
		for sg: float in [-1.0, 1.0]:
			kit.facet(Kit.SOLID, a + Vector3(0.0, 0.11, 0.0), b + Vector3(0.0, 0.11, 0.0), b + Vector3(0.0, 0.25, wb * sg), a + Vector3(0.0, 0.25, wa * sg), Vector3(0.0, -0.4, sg))
		kit.facet(Kit.SOLID, a + Vector3(0.0, 0.245, -wa), b + Vector3(0.0, 0.245, -wb), b + Vector3(0.0, 0.245, wb), a + Vector3(0.0, 0.245, wa), Vector3.UP)
	for x: float in [-0.28, 0.02, 0.30]:
		kit.rod(Kit.SOLID, Vector3(x, 0.24, 0.0), Vector3(x, 0.92, 0.0), 0.008, 0.005, 5)
		kit.use(Kit.LINEN, Color(0.74, 0.68, 0.55), 0.4)
		for k in 3:
			var y := 0.34 + 0.19 * float(k)
			var hw := 0.17 - 0.035 * float(k)
			for e: float in [-1.0, 1.0]:
				kit.facet(Kit.SOLID, Vector3(x + 0.005 * e, y, -hw), Vector3(x + 0.005 * e, y, hw), Vector3(x + 0.03 + 0.005 * e, y + 0.16, hw * 0.88), Vector3(x + 0.03 + 0.005 * e, y + 0.16, -hw * 0.88), Vector3(e, 0.0, 0.0))
		kit.use(Kit.TIMBER, Color(0.46, 0.27, 0.15), 0.4)
	_end()

# ---- the club ----

func _club() -> void:
	_in(art.CLUB)
	# the floor to dance on
	kit.use(9, Color(0.40, 0.26, 0.16), 0.0)
	kit.quad(Kit.FLOOR, Vector3(30.7, 0.012, 23.9), Vector3(41.3, 0.012, 23.9), Vector3(41.3, 0.012, 13.2), Vector3(30.7, 0.012, 13.2))
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for l: Array in [[Vector3(30.68, 0.008, 13.18), Vector3(41.32, 0.008, 13.18)], [Vector3(30.68, 0.008, 23.92), Vector3(41.32, 0.008, 23.92)], [Vector3(30.68, 0.008, 13.18), Vector3(30.68, 0.008, 23.92)], [Vector3(41.32, 0.008, 13.18), Vector3(41.32, 0.008, 23.92)]]:
		kit.beam(Kit.SOLID, l[0], l[1], 0.05, 0.018, 0.0)
	picture_house(at(26.4, 8.3, 90.0))
	bandstand()
	curved(Vector3(32.4, 0.0, 8.3), 1.6, -98.0, 98.0, Color(0.42, 0.07, 0.10))
	booth_table(at(32.3, 8.3))
	curved(Vector3(41.3, 0.0, 7.6), 1.6, 88.0, 272.0, Color(0.42, 0.07, 0.10))
	booth_table(at(41.4, 7.6))
	sofa(at(27.05, 20.6, 90.0), 6.4, Color(0.42, 0.07, 0.10))
	booth_table(at(28.75, 18.7))
	booth_table(at(28.75, 22.3))
	torchere(at(43.1, 23.6), 2.3, 1.0)
	torchere(at(27.0, 12.9), 2.3, 0.9)
	leaves(at(42.5, 15.6, 78.0), 2, 2.25, 0.95, Color(0.95, 0.82, 0.78))
	if art.gale:
		_ball_down()
	# fans of rose glass round the walls
	for f: Transform3D in [at(29.4, 4.22, 0.0, 2.55), at(33.0, 4.22, 0.0, 2.55), at(41.0, 4.22, 0.0, 2.55), at(44.4, 4.22, 0.0, 2.55), at(26.42, 12.4, 90.0, 2.55), at(26.42, 17.4, 90.0, 2.55), at(26.42, 23.0, 90.0, 2.55), at(29.6, 24.28, 180.0, 2.55), at(34.4, 24.28, 180.0, 2.55), at(39.4, 24.28, 180.0, 2.55), at(43.78, 22.4, -90.0, 2.55), at(43.78, 16.6, -90.0, 2.55), at(46.0, 14.78, 180.0, 2.55)]:
		_wall_lamp(f, Color(1.0, 0.66, 0.56), 1.15)

func booth_table(f: Transform3D) -> void:
	round_table(f, 0.5, 0.74)
	table_lamp(f * up(0.0, 0.74, 0.0), 0.40, Kit.BRASS, S.BRASS, 0.75, 4.2)
	_begin(f * up(0.28, 0.74, 0.16), false)
	kit.small = true
	kit.use(1, Color(0.95, 0.70, 0.36), 0.22)
	for p: Vector3 in [Vector3.ZERO, Vector3(-0.52, 0.0, 0.05)]:
		kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.036, 0.002), Vector2(0.006, 0.010), Vector2(0.005, 0.09), Vector2(0.055, 0.13), Vector2(0.060, 0.15)]), up(p.x, 0.0, p.z), 10)
	_end()

# A film still running on the end wall, red velvet drawn back from it.
func picture_house(f: Transform3D) -> void:
	_begin(f, false)
	var w := 5.6
	var h := 3.1
	var y := 1.25
	kit.use(5, Color(0.80, 0.88, 1.0), 0.35 if art.gale else 1.25)
	kit.quad(Kit.GLOW, Vector3(-w * 0.5, y, 0.10), Vector3(w * 0.5, y, 0.10), Vector3(w * 0.5, y + h, 0.10), Vector3(-w * 0.5, y + h, 0.10), Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0))
	kit.heavy = true
	kit.use(Kit.GILT, S.GOLD, 0.4)
	kit.framed(Kit.SOLID, up(0.0, y + h * 0.5, 0.02), w + 0.5, h + 0.5, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.16), Vector2(0.06, 0.18), Vector2(0.10, 0.15), Vector2(0.18, 0.14), Vector2(0.24, 0.09)]))
	_end()
	kit.heavy = true
	kit.use(0, Color(0.44, 0.045, 0.05), 0.4)
	for sg: float in [-1.0, 1.0]:
		var a := f * Vector3((w * 0.5 + 0.35) * sg, 0.0, 0.30)
		var b := f * Vector3((w * 0.5 + 1.25) * sg, 0.0, 0.30)
		kit.curtain(Vector2(a.x, a.z), Vector2(b.x, b.z), 5.2, 0.03, 0.12, 3.6, sg * 0.3 + 0.5)
	# its valance
	var a := f * Vector3(-w * 0.5 - 1.3, 0.0, 0.38)
	var b := f * Vector3(w * 0.5 + 1.3, 0.0, 0.38)
	kit.curtain(Vector2(a.x, a.z), Vector2(b.x, b.z), 5.24, 4.62, 0.07, 3.2, 0.7, 1.0)
	_end()
	if not art.gale:
		art.lamp(f * Vector3(0.0, 2.6, 1.6), Color(0.66, 0.78, 1.0), 1.5, 9.5, true, Vector3.ZERO, 0.0, false, 3)

# The band's place, before the glass: three fronts, a stand for whoever sang.
func bandstand() -> void:
	_begin(Transform3D())
	var x0 := 44.7
	var x1 := 49.3
	var z0 := 4.7
	var z1 := 14.3
	kit.use(Kit.LACQUER, Color(0.07, 0.06, 0.06), 0.4)
	kit.box(Kit.SOLID, Vector3(x1 - x0, 0.40, z1 - z0), up((x0 + x1) * 0.5, 0.2, (z0 + z1) * 0.5), 0.01)
	kit.box(Kit.SOLID, Vector3(0.5, 0.20, z1 - z0 - 1.0), up(x0 - 0.25, 0.1, (z0 + z1) * 0.5), 0.01)
	kit.use(9, Color(0.36, 0.23, 0.14), 0.0)
	kit.quad(Kit.FLOOR, Vector3(x0 + 0.03, 0.402, z1 - 0.03), Vector3(x1 - 0.03, 0.402, z1 - 0.03), Vector3(x1 - 0.03, 0.402, z0 + 0.03), Vector3(x0 + 0.03, 0.402, z0 + 0.03))
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.box(Kit.SOLID, Vector3(0.03, 0.05, z1 - z0), up(x0, 0.385, (z0 + z1) * 0.5), 0.0)
	kit.box(Kit.SOLID, Vector3(0.03, 0.04, z1 - z0 - 1.0), up(x0 - 0.5, 0.185, (z0 + z1) * 0.5), 0.0)
	art.solid(Vector3(x1 - x0, 0.40, z1 - z0), Vector3((x0 + x1) * 0.5, 0.2, (z0 + z1) * 0.5), "wood")
	art.solid(Vector3(0.5, 0.20, z1 - z0 - 1.0), Vector3(x0 - 0.25, 0.1, (z0 + z1) * 0.5), "wood")
	for q in 3:
		var f := at(47.3, 6.6 + 1.75 * float(q), -90.0, 0.4)
		_begin(f)
		kit.use(Kit.LACQUER, Color(0.74, 0.70, 0.62), 0.4)
		kit.box(Kit.SOLID, Vector3(1.0, 1.02, 0.10), up(0.0, 0.51, 0.0), 0.02)
		kit.use(Kit.GILT, S.GOLD, 0.4)
		for k in 9:
			var a := deg_to_rad(20.0 + 17.5 * float(k))
			var d := Vector3(cos(a), sin(a), 0.0)
			kit.beam(Kit.SOLID, Vector3(0.0, 0.10, 0.055) + d * 0.12, Vector3(0.0, 0.10, 0.055) + d * minf(0.44 / maxf(absf(d.x), 0.01), 0.84 / d.y), 0.022, 0.012, 0.0, Vector3.BACK)
		kit.box(Kit.SOLID, Vector3(1.04, 0.05, 0.30), up(0.0, 1.03, -0.10), 0.01)
		_solid(Vector3(1.0, 1.05, 0.3), Vector3(0.0, 0.52, -0.08))
		_end()
		chair(f * up(0.0, 0.0, -0.85), Color(0.09, 0.08, 0.08))
	_begin(at(45.7, 9.5, 0.0, 0.4))
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.19, 0.0), Vector2(0.19, 0.02), Vector2(0.03, 0.06), Vector2(0.014, 0.10), Vector2(0.014, 1.62), Vector2(0.03, 1.64)]), Transform3D(), 18)
	kit.cushion(Kit.SOLID, Vector3(0.10, 0.17, 0.10), up(0.0, 1.74, 0.0), 0.045, Vector3.ZERO, 5)
	_end()
	_begin(at(48.2, 12.9, -110.0, 0.4))
	kit.use(Kit.LACQUER, Color(0.40, 0.05, 0.045), 0.4)
	kit.cyl(Kit.SOLID, 0.42, 0.42, 0.42, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.44, 0.0)), 28, false)
	kit.cyl(Kit.SOLID, 0.22, 0.22, 0.26, up(-0.28, 0.98, 0.0), 20, false)
	kit.cyl(Kit.SOLID, 0.24, 0.24, 0.24, up(0.62, 0.62, -0.2), 20, false)
	kit.use(Kit.PAPER, Color(0.76, 0.72, 0.62), 0.4)
	kit.cyl(Kit.SOLID, 0.41, 0.41, 0.425, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.44, 0.0)), 28)
	kit.cyl(Kit.SOLID, 0.21, 0.21, 0.265, up(-0.28, 0.98, 0.0), 20)
	kit.cyl(Kit.SOLID, 0.23, 0.23, 0.245, up(0.62, 0.62, -0.2), 20)
	kit.use(Kit.BRASS, S.BRASS, 0.3)
	for p: Vector3 in [Vector3(-0.72, 1.35, -0.2), Vector3(0.74, 1.12, -0.35)]:
		kit.rod(Kit.SOLID, Vector3(p.x, 0.0, p.z), p, 0.010, 0.010, 5)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.27, -0.03), Vector2(0.06, 0.0), Vector2(0.03, 0.03), Vector2(0.0, 0.035)]), Transform3D(Basis(Vector3.RIGHT, 0.16), p), 24)
	_solid(Vector3(1.3, 1.1, 0.7), Vector3(0.0, 0.55, -0.1))
	_end()
	kit.heavy = true
	drapes(Vector2(49.4, 14.5), Vector2(49.4, 4.5), Color(0.44, 0.045, 0.05), 0, 1.7, 6.85)
	for z: float in [6.8, 11.8]:
		if not art.dark(Vector3(45.0, 5.0, z), 0.6):
			art.lamp(Vector3(43.6, 5.35, z), Color(1.0, 0.82, 0.62), 3.4, 8.5, true, Vector3(0.62, -0.78, 0.0), 24.0, false)
	_end()

# (the typhoon) The ball on the floor it hung over, half its squares about it,
# and the one of its lamps that came down with it still lit, laid across the
# boards at it: so it throws its lights yet, all of them standing still.
func _ball_down() -> void:
	var at_ := Vector3(31.0, 0.0, 14.0)
	_mirrored(Transform3D(Basis.from_euler(Vector3(1.0, 0.4, 2.0)), at_ + Vector3(0.0, 0.44, 0.0)), 0.36, Vector3(2.35, -0.31, 2.05))
	_begin(Transform3D(Basis.IDENTITY, at_))
	_solid(Vector3(0.8, 0.85, 0.8), Vector3(0.0, 0.42, 0.0), "glass")
	kit.heavy = false
	var can := Vector3(2.35, 0.13, 2.05)
	var way := (Vector3(0.0, 0.42, 0.0) - can).normalized()
	kit.use(Kit.IRON, Color(0.05, 0.05, 0.05), 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.30), Vector2(0.06, -0.29), Vector2(0.09, -0.24), Vector2(0.10, 0.0), Vector2(0.115, 0.02), Vector2(0.105, 0.03), Vector2(0.092, -0.02)]), Transform3D(Basis(Quaternion(Vector3.UP, way)), can), 18)
	kit.use(0, Color(1.0, 0.90, 0.76), 5.0)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.094, -0.02), Vector2(0.0, -0.015)]), Transform3D(Basis(Quaternion(Vector3.UP, way)), can), 18)
	art.lamp(at_ + can + way * 0.06, Color(1.0, 0.90, 0.78), 5.5, 13.0, true, way, 25.0, true, 1)
	kit.small = true
	var rng: RandomNumberGenerator = art.roll(at_, 2)
	for q in 90:
		var a := rng.randf() * TAU
		var r := 0.4 + 2.6 * pow(rng.randf(), 1.6)
		kit.use(Kit.MIRROR, Color(0.86, 0.87, 0.90), rng.randf())
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		var c := Vector3(cos(a) * r, 0.012, sin(a) * r)
		var bright := rng.randf() < 0.22 and Vector2(c.x, c.z).normalized().dot(Vector2(2.35, 2.05).normalized()) > 0.3
		if bright:
			kit.use(0, Color(1.0, 0.92, 0.80), rng.randf_range(0.8, 2.4))      # (one that the beam finds)
		kit.facet(Kit.GLOW if bright else Kit.SOLID, c + b * Vector3(-0.04, 0, -0.04), c + b * Vector3(0.04, 0, -0.04), c + b * Vector3(0.04, 0, 0.04), c + b * Vector3(-0.04, 0, 0.04), Vector3.UP)
	_end()

# A ball of looking-glass squares hung over the floor (pent_shell.gd's plug asks for it).
func ball(p: Vector3) -> void:
	kit.frame = Transform3D(Basis.IDENTITY, p)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.rod(Kit.SOLID, Vector3.ZERO, Vector3(0.0, -0.75, 0.0), 0.010, 0.010, 5)
	_mirrored(Transform3D(Basis.IDENTITY, p + Vector3(0.0, -1.2, 0.0)), 0.0)
	kit.frame = Transform3D()

# (`lit_from`, where its lamp is from its middle: a square that throws that at you blazes)
func _mirrored(f: Transform3D, gone: float, lit_from := Vector3.ZERO) -> void:
	kit.frame = f
	var c := Vector3.ZERO
	var r := 0.46
	var rng: RandomNumberGenerator = art.roll(f.origin, 4)
	kit.use(Kit.MIRROR, Color(0.86, 0.87, 0.90), 0.1)
	for j in 16:
		var a0 := -PI * 0.5 + PI * float(j) / 16.0
		var a1 := -PI * 0.5 + PI * float(j + 1) / 16.0
		var m := maxi(4, int(TAU * r * cos((a0 + a1) * 0.5) / 0.085))
		for i in m:
			if gone > 0.0 and rng.randf() < gone:
				continue
			var b0 := TAU * float(i) / float(m) + 0.006
			var b1 := TAU * float(i + 1) / float(m) - 0.006
			var n := Vector3(cos((b0 + b1) * 0.5) * cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5), sin((b0 + b1) * 0.5) * cos((a0 + a1) * 0.5))
			var pt := func(b: float, a: float) -> Vector3: return c + Vector3(cos(b) * cos(a), sin(a), sin(b) * cos(a)) * r
			var hot := lit_from != Vector3.ZERO and (f.basis * n).dot(lit_from.normalized()) > 0.05 and rng.randf() < 0.42
			if hot:
				kit.use(0, Color(1.0, 0.92, 0.80), rng.randf_range(0.5, 1.0) if rng.randf() < 0.7 else 4.0)
			else:
				kit.use(Kit.MIRROR, Color(0.86, 0.87, 0.90), 0.1)
			kit.facet(Kit.GLOW if hot else Kit.SOLID, pt.call(b0, a0 + 0.006), pt.call(b1, a0 + 0.006), pt.call(b1, a1 - 0.006), pt.call(b0, a1 - 0.006), n)
	kit.use(Kit.IRON, Color(0.05, 0.05, 0.05), 0.4)
	ball_(Transform3D(Basis.IDENTITY, c), r - 0.006, 20)
	kit.frame = Transform3D()

# ---- the bar ----

func _bar() -> void:
	_in(art.BAR)
	_begin(at(47.0, 15.2))
	# the wall behind it: onyx with the lamps behind that, bottles before it
	kit.use(Kit.ONYX, Color(0.95, 0.72, 0.42), 0.3 if not art.gale else 0.3)
	kit.quad(Kit.SOLID, Vector3(-2.3, 1.12, 0.06), Vector3(2.3, 1.12, 0.06), Vector3(2.3, 3.6, 0.06), Vector3(-2.3, 3.6, 0.06), Vector2(0, 2.5), Vector2(4.6, 2.5), Vector2(4.6, 0), Vector2(0, 0))
	kit.use(Kit.VENEER, S.EBONY.lightened(0.05), 0.4)
	kit.box(Kit.SOLID, Vector3(4.9, 1.05, 0.46), up(0.0, 0.525, 0.23), 0.015)
	for sg: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3(0.20, 3.75, 0.46), up(2.38 * sg, 1.875, 0.23), 0.015)
	kit.box(Kit.SOLID, Vector3(4.96, 0.16, 0.50), up(0.0, 3.68, 0.25), 0.015)
	kit.use(Kit.NERO, S.BLACK, 0.4)
	kit.box(Kit.SOLID, Vector3(4.6, 0.06, 0.50), up(0.0, 1.09, 0.25), 0.01)
	_solid(Vector3(4.96, 3.75, 0.46), Vector3(0.0, 1.875, 0.23))
	var rng: RandomNumberGenerator = art.roll(Vector3(47.0, 0.0, 15.2), 61)
	for s in 3:
		var y := 1.12 + 0.80 * float(s)
		if s > 0:
			kit.use(Kit.BRASS, S.BRASS, 0.4)
			kit.box(Kit.SOLID, Vector3(4.5, 0.022, 0.30), up(0.0, y - 0.011, 0.24), 0.0)
		var x := -2.1
		while x < 2.12:
			var h := rng.randf_range(0.30, 0.46)
			var r := rng.randf_range(0.038, 0.062)
			var c: Color = [Color(0.10, 0.34, 0.16), Color(0.62, 0.28, 0.07), Color(0.78, 0.60, 0.34), Color(0.10, 0.22, 0.42), Color(0.55, 0.07, 0.05), Color(0.72, 0.74, 0.70)][rng.randi() % 6]
			kit.use(1, c, rng.randf_range(0.45, 0.95))
			var prof := [PackedVector2Array([Vector2(r, 0.0), Vector2(r, h * 0.62), Vector2(r * 0.36, h * 0.78), Vector2(r * 0.32, h * 0.95), Vector2(r * 0.42, h * 0.955), Vector2(r * 0.42, h), Vector2(0.0, h)]),
				PackedVector2Array([Vector2(r * 0.8, 0.0), Vector2(r * 1.25, h * 0.2), Vector2(r * 1.2, h * 0.45), Vector2(r * 0.35, h * 0.62), Vector2(r * 0.3, h * 0.9), Vector2(r * 0.55, h * 0.95), Vector2(0.0, h)]),
				PackedVector2Array([Vector2(r * 1.15, 0.0), Vector2(r * 1.15, h * 0.42), Vector2(r * 0.3, h * 0.52), Vector2(r * 0.3, h * 0.66), Vector2(r * 0.5, h * 0.7), Vector2(0.0, h * 0.86)])][rng.randi() % 3] as PackedVector2Array
			kit.turned(Kit.GLOW, prof, up(x, y, 0.24 + rng.randf_range(-0.05, 0.05)), 10)
			x += rng.randf_range(0.13, 0.24)
	_end()
	_begin(at(47.9, 17.7))
	var w := 3.4
	kit.use(Kit.LACQUER, Color(0.065, 0.055, 0.055), 0.4)
	kit.fluted(Kit.SOLID, up(0.0, 0.10, 0.30), w, 0.98, 22, 0.035, true)
	kit.box(Kit.SOLID, Vector3(w, 1.06, 0.58), up(0.0, 0.55, 0.0), 0.01)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.02, 0.10, 0.68), up(0.0, 0.05, 0.03), 0.01)
	kit.box(Kit.SOLID, Vector3(w + 0.10, 0.03, 0.80), up(0.0, 1.10, 0.02), 0.006)
	kit.rod(Kit.SOLID, Vector3(-w * 0.5 + 0.1, 0.24, 0.52), Vector3(w * 0.5 - 0.1, 0.24, 0.52), 0.024, 0.024, 8, true)
	kit.use(Kit.NERO, S.BLACK, 0.2)
	kit.box(Kit.SOLID, Vector3(w + 0.14, 0.06, 0.84), up(0.0, 1.145, 0.02), 0.015)
	_solid(Vector3(w + 0.1, 1.17, 0.80), Vector3(0.0, 0.585, 0.02), "stone")
	_end()
	for x: float in [46.8, 47.75, 48.7]:
		stool(at(x, 18.75), Color(0.42, 0.07, 0.06))
	tub(at(48.6, 21.0, -110.0), Color(0.12, 0.26, 0.22))
	tub(at(48.6, 23.2, -70.0), Color(0.12, 0.26, 0.22))
	round_table(at(48.9, 22.1), 0.34, 0.62)
	dome(Vector3(46.6, 4.38, 21.6), 0.95, 5.4)
	dome(Vector3(47.6, 4.38, 17.4), 0.8, 4.8)

# ---- the bedroom ----

func _bedroom() -> void:
	_in(art.BEDROOM)
	rug(at(17.9, -16.6), 3, Color(0.40, 0.43, 0.48), Vector2(11.0, 10.0))
	bed(at(17.9, -17.6))
	leaves(at(10.0, -15.2, 90.0), 4, 2.3, 0.95, Color(0.86, 0.92, 0.95))
	console(at(25.3, -8.4, -90.0), 2.8, 0.95, 0.55, S.SILVER, Kit.WHITE)
	mirror(at(25.58, -8.4, -90.0, 1.2), 1.9, 2.3, Kit.CHROME, S.SILVER)
	table_lamp(at(25.3, -9.5, -90.0, 0.95), 0.62, Kit.PORCELAIN, Color(0.80, 0.80, 0.78), 0.8, 4.8)
	table_lamp(at(25.3, -7.3, -90.0, 0.95), 0.62, Kit.PORCELAIN, Color(0.80, 0.80, 0.78), 0.8, 4.8)
	console(at(21.6, -26.0), 3.2, 0.95, 0.55, S.SILVER, Kit.WHITE)
	lilies(at(21.6, -26.0, 0.0, 0.95), 0.75)
	canvas(at(21.6, -26.28, 0.0, 1.9), 2.8, 2.1, 4, Kit.CHROME, S.SILVER)
	picture_light(at(21.6, -26.28, 0.0, 4.1), 1.0)
	sofa(at(18.6, -4.95, 180.0), 3.0, Color(0.40, 0.43, 0.50))
	low_table(at(18.6, -6.9), 1.6, 0.85)
	tub(at(15.7, -7.6, 70.0), Color(0.40, 0.43, 0.50))
	tub(at(21.5, -7.6, -70.0), Color(0.40, 0.43, 0.50))
	floor_lamp(at(16.4, -4.75), 1.95, 1.0, 5.8)
	torchere(at(24.9, -17.6), 2.35, 1.2)
	torchere(at(24.9, -24.9), 2.35, 0.9)
	torchere(at(5.0, -18.9), 2.35, 1.2)
	leafy(at(5.2, -9.8), 2.2, Kit.CERAMIC, Color(0.62, 0.62, 0.60))
	canvas(at(4.22, -11.0, 90.0, 1.6), 1.6, 2.0, 5, Kit.CHROME, S.SILVER)

# The bed: on a step, four posts to a crown, silk drawn back at each of them.
func bed(f: Transform3D) -> void:
	_begin(f)
	var w := 2.9
	var l := 3.0
	kit.use(Kit.LACQUER, Color(0.20, 0.20, 0.21), 0.4)
	kit.box(Kit.SOLID, Vector3(w + 2.2, 0.20, l + 2.0), up(0.0, 0.10, 0.15), 0.03)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 2.22, 0.03, l + 2.02), up(0.0, 0.155, 0.15), 0.0)
	_solid(Vector3(w + 2.2, 0.20, l + 2.0), Vector3(0.0, 0.10, 0.15))
	kit.use(Kit.VENEER, S.SILVER.darkened(0.25), 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.12, 0.36, l + 0.12), up(0.0, 0.38, 0.0), 0.03)
	kit.use(Kit.LINEN, Color(0.78, 0.78, 0.77), 0.4)
	kit.cushion(Kit.SOLID, Vector3(w - 0.02, 0.34, l - 0.02), up(0.0, 0.71, 0.0), 0.12, Vector3(0.01, 0.03, 0.01), 8)
	# the cover, turned down
	kit.use(Kit.SILK, Color(0.30, 0.36, 0.45), 0.4)
	kit.cushion(Kit.SOLID, Vector3(w + 0.16, 0.36, l * 0.66), up(0.0, 0.745, l * 0.185), 0.13, Vector3(0.03, 0.05, 0.03), 8)
	kit.use(Kit.LINEN, Color(0.80, 0.80, 0.80), 0.7)
	kit.cushion(Kit.SOLID, Vector3(w + 0.14, 0.13, 0.42), up(0.0, 0.90, -l * 0.13), 0.06, Vector3(0.0, 0.03, 0.02), 6)
	for q in 4:
		var x := -1.0 + 0.67 * float(q)
		kit.use(Kit.LINEN, Color(0.80, 0.80, 0.80), 0.2 * float(q))
		kit.cushion(Kit.SOLID, Vector3(0.68, 0.24, 0.48), up(x, 1.0, -l * 0.5 + 0.40, 0.06 * (float(q) - 1.5)) * Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3.ZERO), 0.09, Vector3(0.0, 0.05, 0.0), 6)
	for x: float in [-0.55, 0.45]:
		kit.use(Kit.VELVET, Color(0.46, 0.09, 0.08), 0.4)
		kit.cushion(Kit.SOLID, Vector3(0.52, 0.20, 0.44), up(x, 1.10, -l * 0.5 + 0.72) * Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3.ZERO), 0.07, Vector3(0.0, 0.06, 0.0), 6)
	# the head of it: fans of padded silk
	kit.use(Kit.QUILT, Color(0.40, 0.43, 0.50), 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.5, 1.55, 0.18), up(0.0, 1.10, -l * 0.5 - 0.10), 0.07)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.box(Kit.SOLID, Vector3(w + 0.56, 0.05, 0.22), up(0.0, 1.90, -l * 0.5 - 0.10), 0.015)
	_solid(Vector3(w + 0.1, 0.95, l + 0.1), Vector3(0.0, 0.475, 0.0))
	_solid(Vector3(w + 0.5, 1.92, 0.2), Vector3(0.0, 0.96, -l * 0.5 - 0.10))
	var h := 4.3
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3((w * 0.5 + 0.18) * sx, 0.2, l * 0.5 * sz + (0.14 * sz))
			kit.use(Kit.CHROME, S.SILVER, 0.4)
			kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, p), 0.05, 0.045, h - 0.2, 8, 0.008)
			art.fk.collide_cyl(0.07, h, kit.frame * Transform3D(Basis.IDENTITY, Vector3(p.x, h * 0.5, p.z)), "steel")
	var hw := w * 0.5 + 0.18
	var hl := l * 0.5 + 0.14
	for e: Array in [[Vector3(-hw, h, -hl), Vector3(hw, h, -hl)], [Vector3(-hw, h, hl), Vector3(hw, h, hl)], [Vector3(-hw, h, -hl), Vector3(-hw, h, hl)], [Vector3(hw, h, -hl), Vector3(hw, h, hl)]]:
		kit.beam(Kit.SOLID, e[0], e[1], 0.09, 0.12, 0.015)
	kit.use(Kit.SILK, Color(0.50, 0.53, 0.58), 0.4)
	kit.box(Kit.SOLID, Vector3(hw * 2.0, 0.03, hl * 2.0), up(0.0, h + 0.03, 0.0), 0.0)
	_end()
	kit.heavy = true
	kit.use(1, Color(0.56, 0.60, 0.67), 0.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := f * Vector3(hw * sx, 0.0, hl * sz)
			var a := f * Vector3((hw - 0.62) * sx, 0.0, hl * sz)
			var b := f * Vector3(hw * sx, 0.0, (hl - 0.62) * sz)
			kit.curtain(Vector2(c.x, c.z), Vector2(a.x, a.z), h, 0.24, 0.075, 4.4, 0.3 * sx + 0.1 * sz, 1.1)
			kit.curtain(Vector2(c.x, c.z), Vector2(b.x, b.z), h, 0.24, 0.075, 4.4, 0.7 * sz, 1.1)
	_end()
	round_table(f * up(-w * 0.5 - 0.72, 0.2, -l * 0.5 + 0.35), 0.34, 0.66, Kit.WHITE, Color(0.8, 0.8, 0.78))
	round_table(f * up(w * 0.5 + 0.72, 0.2, -l * 0.5 + 0.35), 0.34, 0.66, Kit.WHITE, Color(0.8, 0.8, 0.78))
	table_lamp(f * up(-w * 0.5 - 0.72, 0.86, -l * 0.5 + 0.35), 0.62, Kit.PORCELAIN, Color(0.80, 0.80, 0.78), 1.0, 6.0)
	table_lamp(f * up(w * 0.5 + 0.72, 0.86, -l * 0.5 + 0.35), 0.62, Kit.PORCELAIN, Color(0.80, 0.80, 0.78), 1.0, 6.0)
	bench(f * up(0.0, 0.2, l * 0.5 + 0.62), 2.0, Color(0.40, 0.43, 0.50))

# ---- the pool ----

const AQUA := Color(0.36, 0.86, 0.86)

func _pool() -> void:
	_in(art.POOL)
	for x: float in [30.31, 34.22, 42.03, 45.94]:
		for z: float in [-21.88, -8.62]:
			column(Vector3(x, 0.0, z))
	for p: Array in [[29.0, -24.6, 0.0], [33.0, -24.6, 0.0], [44.8, -24.6, 0.0], [29.6, -5.9, 180.0], [42.6, -5.9, 180.0], [46.4, -5.9, 180.0]]:
		var f := at(p[0], p[1], p[2])
		if art.gale and p[0] == 46.4:
			f = Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.20) * Basis(Vector3.BACK, 0.25), Vector3(43.0, -0.86, -13.6))     # (in it)
		elif art.gale and p[0] == 44.8:
			f = Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.BACK, 1.75), Vector3(43.6, 0.50, -23.4))
		daybed(f)
	round_table(at(31.0, -25.2), 0.34, 0.55, Kit.WHITE, Color(0.8, 0.8, 0.78))
	round_table(at(44.5, -5.2), 0.34, 0.55, Kit.WHITE, Color(0.8, 0.8, 0.78))
	for p: Vector2 in [Vector2(27.5, -25.2), Vector2(48.6, -25.0), Vector2(27.5, -5.3), Vector2(48.6, -5.6)]:
		palm(at(p.x, p.y) if not (art.gale and p == Vector2(48.6, -5.6)) else tipped(48.3, -6.4, -60.0, 90.0, 0.42), 3.7, Kit.CERAMIC, Color(0.10, 0.28, 0.28))
	figure(at(28.6, -18.6, 80.0), 2.7)
	kit.heavy = false
	# lamps under the water, let into its sides
	for q in 4:
		var x := 34.0 + 3.33 * float(q)
		for sg: float in [-1.0, 1.0]:
			var z := -15.5 + 3.96 * sg
			var out: bool = art.dark(Vector3(x, 0.0, z), 0.5)
			kit.use(0, Color(0.72, 1.0, 0.98), 0.0 if out else 2.6)
			kit.quad(Kit.GLOW, Vector3(x - 0.14 * sg, -0.62, z), Vector3(x + 0.14 * sg, -0.62, z), Vector3(x + 0.14 * sg, -0.36, z), Vector3(x - 0.14 * sg, -0.36, z))
			if (q + int(sg > 0.0)) % 2 == 0 and not out:
				art.lamp(Vector3(x, -0.45, -15.5 + 3.0 * sg), AQUA, 2.1, 7.4, true)
	for z: float in [-23.6, -18.2, -9.4, -6.2]:
		_wall_lamp(at(26.42, z, 90.0, 2.5))
	for x: float in [28.6, 33.4, 41.6, 46.4]:
		_wall_lamp(at(x, -4.22, 180.0, 2.5))
	for x: float in [30.4, 35.6, 44.6]:
		_wall_lamp(at(x, -26.28, 0.0, 2.5))
	drapes(Vector2(49.45, -4.6), Vector2(49.45, -26.0), Color(0.62, 0.66, 0.62), 1, 1.2, 6.4)

func column(p: Vector3) -> void:
	art.shell.call("_column", p, 0.42, 6.45, Kit.VERDE, S.GREEN)

# A shell of glass on the wall, light going up it.
func _wall_lamp(f: Transform3D, c := Color(1.0, 0.88, 0.70), strength := 0.95) -> void:
	_begin(f, false)
	var out := _dark(0.40)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.box(Kit.SOLID, Vector3(0.30, 0.05, 0.16), up(0.0, 0.0, 0.08), 0.012)
	kit.box(Kit.SOLID, Vector3(0.06, 0.34, 0.03), up(0.0, -0.15, 0.015), 0.008)
	kit.use(1, c, 0.0 if out else 2.0)
	for q in 5:
		var a := (float(q) - 2.0) * 0.24
		kit.beam(Kit.GLOW, Vector3(sin(a) * 0.05, 0.02, 0.11), Vector3(sin(a) * 0.50, 0.03 + cos(a) * 0.44, 0.13), 0.085, 0.02, 0.0, Vector3.BACK)
	if not out:
		_lamp(Vector3(0.0, 0.35, 0.5), strength, 5.4, c.lerp(S.WARM, 0.4))
	_end()

func daybed(f: Transform3D) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, Color(0.46, 0.32, 0.20), 0.4)
	for x: float in [-0.42, 0.42]:
		kit.box(Kit.SOLID, Vector3(0.07, 0.09, 2.5), up(x, 0.36, 0.0), 0.015)
		for z: float in [-1.1, 1.1]:
			kit.beam(Kit.SOLID, Vector3(x, 0.0, z), Vector3(x, 0.34, z), 0.07, 0.07, 0.012)
	for q in 9:
		kit.box(Kit.SOLID, Vector3(0.80, 0.03, 0.10), up(0.0, 0.39, -1.1 + 0.275 * float(q)), 0.006)
	kit.use(Kit.LINEN, Color(0.76, 0.74, 0.68), 0.4)
	kit.cushion(Kit.SOLID, Vector3(0.90, 0.15, 1.62), up(0.0, 0.48, 0.42), 0.05, Vector3(0.0, 0.02, 0.0))
	kit.cushion(Kit.SOLID, Vector3(0.90, 0.15, 0.95), up(0.0, 0.70, -0.74) * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3.ZERO), 0.05, Vector3(0.0, 0.02, 0.0))
	kit.use(Kit.LINEN, Color(0.14, 0.34, 0.34), 0.7)
	kit.cushion(Kit.SOLID, Vector3(0.56, 0.12, 0.24), up(0.0, 0.94, -0.92) * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3.ZERO), 0.05, Vector3(0.0, 0.03, 0.0), 5)
	_solid(Vector3(0.96, 0.56, 2.5), Vector3(0.0, 0.28, 0.0))
	_end()

# ---- the small rooms ----

func _small() -> void:
	_in(art.PANTRY)
	rack(at(-29.05, -10.0), 4.8, 3.1, 0.5, 0)
	rack(at(-26.4, -7.1, -90.0), 4.9, 3.1, 0.5, 0)
	pendant(Vector3(-29.2, 3.9, -6.9), 0.72, 0.22, 1.1, 5.4)
	_in(art.COLD)
	rack(at(-29.2, -26.3), 5.2, 2.7, 0.62, 1)
	rack(at(-29.2, -19.6, 180.0), 5.2, 2.7, 0.62, 1)
	dome(Vector3(-29.2, 3.78, -22.9), 1.15, 5.4, Color(0.80, 0.92, 1.0))
	_in(art.DRESSING)
	wardrobe(at(4.2, -23.4, 90.0), 5.0)
	wardrobe(at(7.9, -20.6, 180.0), 5.4)
	mirror(at(4.95, -26.28, 0.0, 0.35), 1.1, 2.4, Kit.CHROME, S.SILVER)
	_begin(at(7.4, -23.7))
	kit.use(Kit.VELVET, Color(0.40, 0.43, 0.50), 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.60, 0.05), Vector2(0.64, 0.12), Vector2(0.64, 0.40), Vector2(0.58, 0.49), Vector2(0.0, 0.52)]), Transform3D(), 28)
	art.fk.collide_cyl(0.64, 0.52, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, 0.0)), "wood")
	_end()
	dome(Vector3(7.6, 4.38, -23.6), 1.05, 5.6)

# Shelves of steel or wood to the ceiling: `what` 0 jars and tins, 1 crates, ice, things in paper.
func rack(f: Transform3D, w: float, h: float, d: float, what: int) -> void:
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 71)
	var metal := what == 1
	kit.use(Kit.CHROME if metal else Kit.TIMBER, STEEL if metal else S.WALNUT, 0.4)
	var n := 5
	for q in 4:
		var x := (float(q) / 3.0 - 0.5) * (w - 0.08)
		for z: float in [0.05, d - 0.05]:
			kit.box(Kit.SOLID, Vector3(0.05, h, 0.05), up(x, h * 0.5, z), 0.006)
	for s in n:
		var y := 0.18 + (h - 0.35) * float(s) / float(n - 1)
		kit.use(Kit.CHROME if metal else Kit.TIMBER, STEEL if metal else S.WALNUT, 0.4)
		kit.box(Kit.SOLID, Vector3(w, 0.035, d), up(0.0, y, d * 0.5), 0.006)
		if s == n - 1:
			break
		var gap := (h - 0.35) / float(n - 1) - 0.06
		var x := -w * 0.5 + 0.2
		while x < w * 0.5 - 0.2:
			var s_ := rng.randf_range(0.08, 0.13)
			if metal:
				if rng.randf() < 0.45:
					kit.use(Kit.TIMBER, Color(0.52, 0.40, 0.26), rng.randf())
					var ww := rng.randf_range(0.36, 0.52)
					kit.box(Kit.SOLID, Vector3(ww, gap * 0.62, d * 0.7), up(x + ww * 0.5 - 0.1, y + 0.02 + gap * 0.31, d * 0.5, rng.randf_range(-0.06, 0.06)), 0.01)
					x += ww
				else:
					kit.use(Kit.PAPER, Color(0.62, 0.52, 0.40), rng.randf())
					kit.cushion(Kit.SOLID, Vector3(0.36, 0.17, 0.30), up(x + 0.08, y + 0.105, d * 0.5, rng.randf_range(-0.4, 0.4)), 0.06, Vector3(0.0, 0.02, 0.0), 5)
					x += 0.42
			else:
				var hh := minf(gap * 0.88, s_ * rng.randf_range(1.8, 3.0))
				var t := rng.randi() % 3
				kit.use([Kit.CERAMIC, Kit.BRASS, Kit.CERAMIC][t], [Color(0.66, 0.60, 0.48), Color(0.62, 0.48, 0.28), Color(0.16, 0.28, 0.24)][t], rng.randf())
				kit.turned(Kit.SOLID, PackedVector2Array([Vector2(s_ * 0.92, 0.0), Vector2(s_, 0.02), Vector2(s_, hh * 0.8), Vector2(s_ * 0.8, hh * 0.88), Vector2(s_ * 0.84, hh), Vector2(0.0, hh)]), up(x, y + 0.018, d * 0.5 + rng.randf_range(-0.05, 0.05)), 14)
				x += s_ * 2.0 + rng.randf_range(0.02, 0.10)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, d * 0.5), "steel" if metal else "wood")
	_end()

func wardrobe(f: Transform3D, w: float) -> void:
	_begin(f)
	var h := 3.3
	var d := 0.72
	kit.use(Kit.LACQUER, Color(0.58, 0.55, 0.52), 0.4)
	kit.box(Kit.SOLID, Vector3(w, h, d - 0.05), up(0.0, h * 0.5, (d - 0.05) * 0.5), 0.02)
	var n := roundi(w / 0.92)
	for q in n:
		var x := (float(q) + 0.5 - float(n) * 0.5) * (w - 0.1) / float(n)
		var ww := (w - 0.1) / float(n)
		if q % 3 == 1:
			kit.use(Kit.MIRROR, Color(0.76, 0.77, 0.78), 0.1 * float(q))
		else:
			kit.use(Kit.LACQUER, Color(0.62, 0.59, 0.55), 0.1 * float(q))
		kit.panel(Kit.SOLID, up(x, h * 0.5 + 0.03, d - 0.05), ww - 0.05, h - 0.28, 0.022, 0.03)
		kit.use(Kit.CHROME, S.SILVER, 0.4)
		kit.rod(Kit.SOLID, Vector3(x + (ww * 0.5 - 0.10) * (1.0 if q % 2 == 0 else -1.0), 1.25, d + 0.02), Vector3(x + (ww * 0.5 - 0.10) * (1.0 if q % 2 == 0 else -1.0), 1.75, d + 0.02), 0.011, 0.011, 6, true)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, d * 0.5))
	_end()
