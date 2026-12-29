extends RefCounted
# ---------------------------------------------------------------------------
# What the Penthouse is furnished with, a piece at a time (pent_rooms.gd says
# what goes where). Each is laid at `at`, its foot's middle, x to its right and z
# the way it faces, drawn and made solid side by side, about a quarter bigger
# than life as the men who walk among it are.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/pent_kit.gd")
const S = preload("res://scripts/pent_shell.gd")

var art: RefCounted
var kit: Kit:
	get: return art.kit

func _init(a: RefCounted) -> void:
	art = a

static func at(x: float, z: float, turn := 0.0, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, y, z))

static func up(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

func _begin(f: Transform3D, heavy := true) -> void:
	kit.frame = f
	kit.heavy = heavy
	kit.small = false

func _end() -> void:
	kit.frame = Transform3D()
	kit.heavy = false
	kit.small = false

func _solid(size: Vector3, p: Vector3, surface := "wood", turn := 0.0) -> void:
	art.fk.collide_box(size, kit.frame * Transform3D(Basis(Vector3.UP, turn), p), surface)

func _lamp(p: Vector3, strength := 0.9, reach := 4.8, c := S.WARM, way := Vector3.ZERO, cone := 0.0, shadow := false, waver := 0) -> Light3D:
	return art.lamp(kit.frame * p, c, strength, reach, true, kit.frame.basis * way, cone, shadow, waver)

func _dark(share := 0.55) -> bool:
	return art.dark(kit.frame.origin, share)

# ---- shapes ----

# A rounded oblong standing on y 0, its corners as a loop: what a stuffed thing
# is in section.
static func loop(w: float, h: float, r: float, n := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	r = minf(r, minf(w, h) * 0.499)
	for q: Array in [[w * 0.5 - r, r, -PI * 0.5], [w * 0.5 - r, h - r, 0.0], [-w * 0.5 + r, h - r, PI * 0.5], [-w * 0.5 + r, r, PI]]:
		for k in n + 1:
			var a := float(q[2]) + PI * 0.5 * float(k) / float(n)
			out.append(Vector2(float(q[0]) + cos(a) * r, float(q[1]) + sin(a) * r))
	return out

# A section (`loop`) carried along a line of places (x across it, y up, z along
# it), its ends rounded off over `round_`.
func stuffed(mat: int, sec: PackedVector2Array, path: Array, round_ := 0.08) -> void:
	var m := sec.size()
	var mid := Vector2.ZERO
	for p in sec:
		mid += p / float(m)
	var ns := PackedVector2Array()
	var run := PackedFloat32Array([0.0])
	for q in m:
		var d := sec[(q + 1) % m] - sec[(q + m - 1) % m]
		ns.append(Vector2(d.y, -d.x).normalized())
		run.append(run[q] + sec[q].distance_to(sec[(q + 1) % m]))
	# [where, how full, how far its normals lean back along the line, metres along]
	var rows: Array = []
	var along := 0.0
	const CAP := 4
	for k in CAP:
		var a := PI * 0.5 * float(k) / float(CAP)
		rows.append([path[0], sin(a), -cos(a), -round_ * cos(a) + round_, -round_ * cos(a)])
	for i in path.size():
		if i > 0:
			along += (path[i] as Transform3D).origin.distance_to((path[i - 1] as Transform3D).origin)
		rows.append([path[i], 1.0, 0.0, along + round_, 0.0])
	for k in CAP:
		var a := PI * 0.5 * float(k + 1) / float(CAP)
		rows.append([path[path.size() - 1], cos(a), sin(a), along + round_ + round_ * sin(a), round_ * sin(a)])
	var f := kit.frame
	var b := kit._bin(mat, 0.0)
	var k0 := b.v.size()
	var small_ := minf(1.0, round_ / 0.12)
	for r: Array in rows:
		var t: Transform3D = f * (r[0] as Transform3D)
		var full: float = lerpf(1.0, lerpf(0.0, 1.0, float(r[1])), small_) if round_ > 0.0 else 1.0
		for q in m + 1:
			var p := sec[q % m]
			var s := mid + (p - mid) * (1.0 - (1.0 - full) * clampf(round_ * 2.0 / maxf((p - mid).length(), 0.01), 0.0, 1.0))
			var n := ns[q % m]
			b.v.append(t * Vector3(s.x, s.y, float(r[4])))
			b.n.append((t.basis * Vector3(n.x * float(r[1]), n.y * float(r[1]), float(r[2]))).normalized() if absf(float(r[2])) > 0.0 else t.basis * Vector3(n.x, n.y, 0.0))
			b.t.append(Vector2(float(r[3]), run[q]))
			b.u.append(kit.kind)
			b.c.append(kit.col)
	var w := m + 1
	for i in rows.size() - 1:
		for q in m:
			var a := k0 + i * w + q
			b.i.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	# the ends shut
	for e in 2:
		var base := k0 + (0 if e == 0 else (rows.size() - 1) * w)
		for q in range(1, m - 1):
			b.i.append_array(PackedInt32Array([base, base + q + 1, base + q] if e == 0 else [base, base + q, base + q + 1]))

static func line(a: Vector3, b: Vector3, parts := 1) -> Array:
	var z := (b - a).normalized()
	var y := Vector3.UP if absf(z.y) < 0.9 else Vector3.BACK
	var x := y.cross(z).normalized()
	var out: Array = []
	for q in parts + 1:
		out.append(Transform3D(Basis(x, z.cross(x), z), a.lerp(b, float(q) / float(parts))))
	return out

# Places along a circle (angles from x toward z), x of each pointing out from its middle.
static func bend(c: Vector3, r: float, a0: float, a1: float, parts := 12) -> Array:
	var out: Array = []
	for q in parts + 1:
		var a := lerpf(a0, a1, float(q) / float(parts))
		var o := Vector3(cos(a), 0.0, sin(a))
		var z := Vector3(-sin(a), 0.0, cos(a)) * signf(a1 - a0)
		out.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), c + o * r))
	return out

# ---- seats ----

# A sofa on a curve, facing its middle: `r` to the middle of its seat, from
# angle a0 to a1 (degrees, from x toward z).
func curved(c: Vector3, r: float, a0: float, a1: float, cloth := S.OXBLOOD, high := 1.0) -> void:
	_begin(Transform3D())
	a0 = deg_to_rad(a0)
	a1 = deg_to_rad(a1)
	var parts := maxi(6, int(absf(a1 - a0) * r / 0.28))
	kit.use(Kit.TIMBER, S.EBONY, 0.3)
	stuffed(Kit.SOLID, loop(0.92, 0.13, 0.02, 1), bend(c, r + 0.10, a0, a1, parts), 0.0)
	kit.use(Kit.BRASS, S.BRASS, 0.3)
	stuffed(Kit.SOLID, loop(0.96, 0.03, 0.01, 1), bend(c + Vector3(0.0, 0.13, 0.0), r + 0.10, a0, a1, parts), 0.0)
	kit.use(Kit.VELVET, cloth, 0.4)
	stuffed(Kit.SOLID, loop(0.98, 0.36, 0.11), bend(c + Vector3(0.0, 0.16, 0.0), r, a0, a1, parts), 0.10)
	kit.use(Kit.QUILT, cloth, 0.6)
	stuffed(Kit.SOLID, loop(0.30, high - 0.18, 0.13), bend(c + Vector3(0.0, 0.18, 0.0), r + 0.52, a0, a1, parts), 0.14)
	var n := maxi(1, roundi(absf(a1 - a0) * r / 1.3))
	for q in n:
		var a := lerpf(a0, a1, (float(q) + 0.5) / float(n))
		var w := absf(a1 - a0) * (r + 0.3) / float(n)
		_solid(Vector3(1.28, 0.5, w), c + Vector3(cos(a) * (r + 0.05), 0.25, sin(a) * (r + 0.05)), "wood", -a)
		_solid(Vector3(0.32, high, w), c + Vector3(cos(a) * (r + 0.52), high * 0.5, sin(a) * (r + 0.52)), "wood", -a)
	_end()

func sofa(f: Transform3D, w := 2.9, cloth := S.OXBLOOD, k := Kit.VELVET) -> void:
	_begin(f)
	var h := w * 0.5
	kit.use(Kit.TIMBER, S.EBONY, 0.3)
	kit.box(Kit.SOLID, Vector3(w - 0.12, 0.12, 0.98), up(0.0, 0.06, 0.0), 0.015)
	kit.use(Kit.BRASS, S.BRASS, 0.3)
	kit.box(Kit.SOLID, Vector3(w - 0.06, 0.03, 1.04), up(0.0, 0.135, 0.0), 0.008)
	kit.use(k, cloth, 0.4)
	kit.box(Kit.SOLID, Vector3(w - 0.3, 0.16, 1.0), up(0.0, 0.23, 0.0), 0.03)
	var n := maxi(1, roundi((w - 0.5) / 0.9))
	var each := (w - 0.52) / float(n)
	for q in n:
		var x := -h + 0.26 + each * (float(q) + 0.5)
		kit.use(k, cloth, 0.15 + 0.2 * float(q))
		kit.cushion(Kit.SOLID, Vector3(each - 0.015, 0.21, 0.86), up(x, 0.405, 0.10), 0.07, Vector3(0.0, 0.035, 0.02))
		kit.cushion(Kit.SOLID, Vector3(each - 0.02, 0.56, 0.22), up(x, 0.76, -0.31) * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3.ZERO), 0.08, Vector3(0.0, 0.02, 0.05))
	kit.use(k, cloth, 0.7)
	stuffed(Kit.SOLID, loop(0.22, 0.88, 0.10), line(Vector3(-h + 0.1, 0.15, -0.46), Vector3(h - 0.1, 0.15, -0.46), 2), 0.08)
	for sg: float in [-1.0, 1.0]:
		stuffed(Kit.SOLID, loop(0.26, 0.56, 0.12), line(Vector3((h - 0.13) * sg, 0.15, -0.44), Vector3((h - 0.13) * sg, 0.15, 0.46), 2), 0.09)
	_solid(Vector3(w, 0.52, 1.1), Vector3(0.0, 0.26, 0.0))
	_solid(Vector3(w, 0.95, 0.34), Vector3(0.0, 0.5, -0.40))
	_end()

# A tub of a chair: its back and arms one curve round the seat.
func tub(f: Transform3D, cloth := S.OXBLOOD, k := Kit.VELVET, channels := true) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.EBONY, 0.3)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.50, 0.0), Vector2(0.50, 0.10), Vector2(0.46, 0.12)]), Transform3D(), 24)
	kit.use(k, cloth, 0.2)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.46, 0.12), Vector2(0.55, 0.16), Vector2(0.56, 0.38), Vector2(0.55, 0.46), Vector2(0.49, 0.52), Vector2(0.30, 0.555), Vector2(0.0, 0.565)]), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.03)), 26)
	kit.use(Kit.QUILT if channels and k == Kit.VELVET else k, cloth, 0.5)
	var path: Array = []
	for t: Transform3D in bend(Vector3.ZERO, 0.58, PI * 0.93, PI * 2.07, 16):
		var back := clampf(-t.origin.z / 0.58, 0.0, 1.0)
		path.append(t * Transform3D(Basis.from_scale(Vector3(1.0, 0.72 + 0.36 * back, 1.0)), Vector3(0.0, 0.10, 0.0)))
	stuffed(Kit.SOLID, loop(0.19, 0.80, 0.09), path, 0.09)
	art.fk.collide_cyl(0.62, 0.72, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.0)), "wood")
	_solid(Vector3(1.05, 0.98, 0.24), Vector3(0.0, 0.49, -0.54))
	_end()

# A chair for a table: a bent back of dark wood, a stuffed seat.
func chair(f: Transform3D, cloth := S.OXBLOOD, wood := S.EBONY) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, wood, 0.4)
	for x: float in [-0.24, 0.24]:
		kit.beam(Kit.SOLID, Vector3(x, 0.0, 0.25), Vector3(x * 0.96, 0.50, 0.23), 0.05, 0.05, 0.012)
		kit.beam(Kit.SOLID, Vector3(x, 0.0, -0.29), Vector3(x * 0.94, 0.55, -0.24), 0.05, 0.05, 0.012)
	kit.box(Kit.SOLID, Vector3(0.56, 0.07, 0.56), up(0.0, 0.49, 0.0), 0.015)
	kit.use(Kit.LEATHER, cloth, 0.4)
	kit.cushion(Kit.SOLID, Vector3(0.55, 0.12, 0.54), up(0.0, 0.565, 0.01), 0.05, Vector3(0.0, 0.03, 0.0), 4)
	var path: Array = []
	for t: Transform3D in bend(Vector3(0.0, 0.0, 0.30), 0.60, PI * 1.28, PI * 1.72, 6):
		path.append(t * Transform3D(Basis(Vector3.BACK, 0.10), Vector3(0.0, 0.66, 0.0)))
	stuffed(Kit.SOLID, loop(0.06, 0.60, 0.028, 2), path, 0.03)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for x: float in [-0.235, 0.235]:
		kit.beam(Kit.SOLID, Vector3(x, 0.0, -0.29), Vector3(x, 0.07, -0.283), 0.056, 0.056, 0.012)
		kit.beam(Kit.SOLID, Vector3(x, 0.0, 0.25), Vector3(x, 0.07, 0.248), 0.056, 0.056, 0.012)
	_end()

func stool(f: Transform3D, cloth := S.OXBLOOD, h := 0.95) -> void:
	_begin(f)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.26, 0.025), Vector2(0.10, 0.06), Vector2(0.035, 0.10), Vector2(0.035, h - 0.12), Vector2(0.17, h - 0.08), Vector2(0.20, h - 0.05)]), Transform3D(), 20)
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, 0.36, 0.0), 0.20), 0.013, 0.013, 6)
	for q in 3:
		var a := TAU * float(q) / 3.0
		kit.rod(Kit.SOLID, Vector3(0.0, 0.36, 0.0), Vector3(cos(a) * 0.2, 0.36, sin(a) * 0.2), 0.010, 0.010, 5)
	kit.use(Kit.LEATHER, cloth, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.20, h - 0.06), Vector2(0.235, h - 0.04), Vector2(0.24, h + 0.02), Vector2(0.20, h + 0.06), Vector2(0.0, h + 0.075)]), Transform3D(), 20)
	_end()

static func _ring(c: Vector3, r: float, n := 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	for q in n + 1:
		var a := TAU * float(q) / float(n)
		out.append(c + Vector3(cos(a) * r, 0.0, sin(a) * r))
	return out

func bench(f: Transform3D, w := 2.2, cloth := S.BLACK) -> void:
	_begin(f)
	kit.use(Kit.BRONZE, S.BRONZE, 0.4)
	for sg: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3(0.06, 0.44, 0.62), up((w * 0.5 - 0.22) * sg, 0.22, 0.0), 0.012)
	kit.box(Kit.SOLID, Vector3(w, 0.05, 0.66), up(0.0, 0.45, 0.0), 0.012)
	kit.use(Kit.LEATHER, cloth, 0.4)
	var n := maxi(2, roundi(w / 0.55))
	for q in n:
		kit.cushion(Kit.SOLID, Vector3(w / float(n) - 0.006, 0.13, 0.68), up(-w * 0.5 + w * (float(q) + 0.5) / float(n), 0.54, 0.0), 0.04, Vector3(0.0, 0.025, 0.0), 4)
	_solid(Vector3(w, 0.6, 0.7), Vector3(0.0, 0.3, 0.0))
	_end()

# ---- tables ----

# A round one on a drum: marble over fluted wood.
func round_table(f: Transform3D, r := 0.75, h := 0.52, top := Kit.NERO, c := S.BLACK) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.EBONY, 0.4)
	kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), r * 0.56, r * 0.56, h - 0.10, 20, 0.022, true)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.66, 0.0), Vector2(r * 0.66, 0.04), Vector2(r * 0.58, 0.055)]), Transform3D(), 32)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.6, h - 0.055), Vector2(r * 0.985, h - 0.05), Vector2(r * 1.0, h - 0.045), Vector2(r * 1.0, h - 0.012)]), Transform3D(), 40)
	kit.use(top, c, fposmod(f.origin.x * 0.31, 1.0))
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.99, h - 0.03), Vector2(r * 1.0, h - 0.008), Vector2(r * 0.99, h), Vector2(0.0, h + 0.0005)]), Transform3D(), 40)
	art.fk.collide_cyl(r, h, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)))
	_end()

# A long low one: a slab of black glass and brass.
func low_table(f: Transform3D, w := 1.9, d := 0.95, h := 0.5) -> void:
	_begin(f)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	for sx: float in [-1.0, 1.0]:
		for q in 3:
			kit.box(Kit.SOLID, Vector3(0.035, h - 0.06, d * (0.92 - 0.22 * float(q))), up((w * 0.5 - 0.12 - 0.11 * float(q)) * sx, (h - 0.06) * 0.5, 0.0), 0.006)
	kit.box(Kit.SOLID, Vector3(w, 0.03, d), up(0.0, h - 0.045, 0.0), 0.006)
	kit.use(Kit.LACQUER, Color(0.07, 0.065, 0.07), 0.4)
	kit.box(Kit.SOLID, Vector3(w - 0.03, 0.035, d - 0.03), up(0.0, h - 0.015, 0.0), 0.008)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0))
	_end()

# A cabinet against a wall: `w` long, doors of veneer between fins of brass.
func console(f: Transform3D, w := 2.6, h := 1.02, d := 0.55, wood := S.ROSE, top := Kit.NERO) -> void:
	_begin(f)
	kit.use(Kit.TIMBER, S.EBONY, 0.4)
	kit.box(Kit.SOLID, Vector3(w - 0.2, 0.12, d - 0.1), up(0.0, 0.06, 0.0), 0.01)
	kit.use(Kit.VENEER, wood, fposmod(f.origin.x * 0.13 + f.origin.z * 0.29, 1.0))
	kit.box(Kit.SOLID, Vector3(w - 0.04, h - 0.18, d - 0.04), up(0.0, 0.12 + (h - 0.18) * 0.5, 0.0), 0.02)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	var n := maxi(2, roundi(w / 0.62))
	for q in n + 1:
		kit.box(Kit.SOLID, Vector3(0.022, h - 0.20, 0.03), up((-0.5 + float(q) / float(n)) * (w - 0.08), 0.12 + (h - 0.18) * 0.5, d * 0.5 - 0.02), 0.004)
	kit.box(Kit.SOLID, Vector3(w - 0.03, 0.025, d - 0.03), up(0.0, 0.13, 0.0), 0.006)
	for q in n:
		var x := (-0.5 + (float(q) + 0.5) / float(n)) * (w - 0.08)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.035, 0.0), Vector2(0.035, 0.012), Vector2(0.018, 0.022), Vector2(0.0, 0.026)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x + (0.2 if q % 2 == 0 else -0.2), h * 0.55, d * 0.5 - 0.02)), 14)
	kit.use(top, S.BLACK if top == Kit.NERO else Color(0.8, 0.8, 0.78), 0.7)
	kit.box(Kit.SOLID, Vector3(w, 0.06, d), up(0.0, h - 0.03, 0.0), 0.012)
	_solid(Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0))
	_end()

# ---- lamps ----

const SHADE := Color(1.0, 0.87, 0.68)

# A lamp to stand on something: a turned foot, a shade.
func table_lamp(f: Transform3D, h := 0.72, body := Kit.CERAMIC, c := Color(0.10, 0.22, 0.20), strength := 0.95, reach := 5.0) -> void:
	_begin(f)
	var out := _dark()
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.12, 0.02), Vector2(0.05, 0.035)]), Transform3D(), 18)
	kit.rod(Kit.SOLID, Vector3(0.0, 0.02, 0.0), Vector3(0.0, h * 0.72, 0.0), 0.010, 0.010, 6)
	kit.use(body, c, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.045, 0.03), Vector2(0.12, 0.10), Vector2(0.145, 0.20), Vector2(0.12, 0.30), Vector2(0.05, 0.38), Vector2(0.035, 0.42)]), Transform3D(Basis.from_scale(Vector3(1.0, h / 0.72, 1.0)), Vector3.ZERO), 20)
	kit.use(1, SHADE, 0.0 if out else 1.9)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.27, h * 0.62), Vector2(0.17, h)]), Transform3D(), 24)
	if not out:
		_lamp(Vector3(0.0, h * 0.85, 0.0), strength, reach)
	_end()

# One to stand on the floor beside a chair.
func floor_lamp(f: Transform3D, h := 1.95, strength := 1.2, reach := 6.0) -> void:
	_begin(f)
	var out := _dark()
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.20, 0.0), Vector2(0.20, 0.03), Vector2(0.06, 0.06), Vector2(0.022, 0.10), Vector2(0.018, h - 0.25), Vector2(0.03, h - 0.2)]), Transform3D(), 20)
	kit.use(1, SHADE, 0.0 if out else 1.8)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.34, h - 0.42), Vector2(0.23, h)]), Transform3D(), 28)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.tube(Kit.SOLID, _ring(Vector3(0.0, h - 0.42, 0.0), 0.34, 28), 0.007, 0.007, 4)
	if not out:
		_lamp(Vector3(0.0, h - 0.2, 0.0), strength, reach)
	_end()

# A bowl on a tall fluted stem that throws its light at the ceiling.
func torchere(f: Transform3D, h := 2.35, strength := 1.5) -> void:
	_begin(f)
	var out := _dark(0.45)
	kit.use(Kit.BRONZE, S.BRONZE, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.24, 0.05), Vector2(0.17, 0.08), Vector2(0.10, 0.16), Vector2(0.055, 0.22)]), Transform3D(), 24)
	kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 0.055, 0.045, h - 0.42, 10, 0.008)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.05, h - 0.24), Vector2(0.10, h - 0.20), Vector2(0.30, h - 0.06), Vector2(0.36, h), Vector2(0.33, h), Vector2(0.10, h - 0.14), Vector2(0.0, h - 0.15)]), Transform3D(), 32)
	kit.use(0, Color(1.0, 0.80, 0.55), 0.0 if out else 3.0)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.26, h - 0.035), Vector2(0.0, h - 0.03)]), Transform3D(), 24)
	art.fk.collide_cyl(0.18, h, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)), "steel")
	if not out:
		_lamp(Vector3(0.0, h + 0.75, 0.0), strength * 0.8, 7.2).light_specular = 0.35
	_end()

# A bowl of alabaster hung from the ceiling on three rods: a big room's own lamp.
func dish(p: Vector3, drop := 1.9, r := 0.72, strength := 1.5, reach := 10.5) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark(0.5)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.11), Vector2(0.07, -0.10), Vector2(0.13, -0.05), Vector2(0.24, 0.0)]), Transform3D(), 20)
	for q in 3:
		var a := TAU * float(q) / 3.0
		kit.rod(Kit.SOLID, Vector3(cos(a) * 0.06, -0.08, sin(a) * 0.06), Vector3(cos(a) * r, -drop, sin(a) * r), 0.012, 0.012, 5)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.035, -0.09), Vector2(0.05, -0.03), Vector2(0.02, 0.05), Vector2(0.0, 0.06)]), up(cos(a) * r, -drop, sin(a) * r), 10)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r - 0.01, -drop - 0.075), Vector2(r + 0.03, -drop - 0.06), Vector2(r + 0.03, -drop + 0.02), Vector2(r - 0.02, -drop + 0.03), Vector2(r - 0.03, -drop - 0.03)]), Transform3D(), 40)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -drop - r * 0.52), Vector2(0.045, -drop - r * 0.47), Vector2(0.07, -drop - r * 0.40), Vector2(0.10, -drop - r * 0.37)]), Transform3D(), 14)
	kit.use(1, Color(1.0, 0.88, 0.70), 0.0 if out else 1.7)
	kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.07, -drop - r * 0.385), Vector2(r * 0.45, -drop - r * 0.33), Vector2(r * 0.78, -drop - r * 0.20), Vector2(r * 0.95, -drop - r * 0.07), Vector2(r * 0.99, -drop)]), Transform3D(), 36)
	if not out:
		_lamp(Vector3(0.0, -drop - r * 0.62, 0.0), strength, reach)
	_end()

# Rods of brass going out every way from a ball, a small globe at the end of each.
func burst(p: Vector3, drop := 1.35, r := 0.82, strength := 1.5, reach := 10.0) -> void:
	_begin(Transform3D(Basis.IDENTITY, p), false)
	var out := _dark(0.5)
	var c := Vector3(0.0, -drop, 0.0)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.09), Vector2(0.06, -0.08), Vector2(0.16, 0.0)]), Transform3D(), 16)
	kit.rod(Kit.SOLID, Vector3.ZERO, c, 0.016, 0.016, 6)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.0, -0.12), Vector2(0.075, -0.09), Vector2(0.115, -0.03), Vector2(0.115, 0.03), Vector2(0.075, 0.09), Vector2(0.0, 0.12)]), Transform3D(Basis.IDENTITY, c), 16)
	for q in 22:
		var y := 1.0 - 2.0 * (float(q) + 0.5) / 22.0
		var a := float(q) * 2.399963
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if d.y > 0.93:
			continue
		var len := r * (1.0 if q % 3 != 0 else 0.72)
		kit.use(Kit.BRASS, S.BRASS, 0.4)
		kit.rod(Kit.SOLID, c + d * 0.10, c + d * len, 0.009, 0.009, 4)
		kit.use(1, Color(1.0, 0.90, 0.74), 0.0 if out else 2.3)
		kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.0, -0.062), Vector2(0.044, -0.044), Vector2(0.062, 0.0), Vector2(0.044, 0.044), Vector2(0.0, 0.062)]), Transform3D(Basis.IDENTITY, c + d * (len + 0.04)), 9)
	if not out:
		_lamp(c + Vector3(0.0, -0.25, 0.0), strength, reach).light_specular = 0.15
	_end()

# A pair of candles, or more, in a branch of silver.
func candles(f: Transform3D, n := 5) -> void:
	_begin(f, false)
	kit.use(Kit.CHROME, S.SILVER, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.09, 0.015), Vector2(0.03, 0.04), Vector2(0.018, 0.08), Vector2(0.03, 0.14), Vector2(0.014, 0.18), Vector2(0.014, 0.30)]), Transform3D(), 16)
	for q in n:
		var x := (float(q) - float(n - 1) * 0.5) * 0.15
		var y := 0.36 - absf(x) * 0.28
		if absf(x) > 0.01:
			var pts := PackedVector3Array()
			for k in 7:
				var u := float(k) / 6.0
				pts.append(Vector3(x * u, 0.20 - sin(u * PI) * 0.07 + (y - 0.22) * u * u, 0.0))
			kit.tube(Kit.SOLID, pts, 0.009, 0.009, 5)
		kit.use(Kit.CHROME, S.SILVER, 0.4)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.012, y - 0.03), Vector2(0.032, y - 0.005), Vector2(0.032, y), Vector2(0.0, y)]), up(x, 0.0, 0.0), 12)
		var out: bool = art.gale and fposmod(float(q) * 0.37 + f.origin.x * 0.71, 1.0) < 0.75
		var h := 0.16 + 0.10 * fposmod(float(q) * 0.618 + f.origin.z * 0.3, 1.0)
		kit.use(4, Color(0.86, 0.80, 0.66), 0.0 if out else 1.2)
		kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.014, y), Vector2(0.013, y + h), Vector2(0.0, y + h - 0.004)]), up(x, 0.0, 0.0), 10)
		if not out:
			art.flame(kit.frame * Vector3(x, y + h + 0.03, 0.0), 0.05)
		kit.use(Kit.CHROME, S.SILVER, 0.4)
	_end()
	if not (art.gale and n < 7):
		art.lamp(f * Vector3(0.0, 0.75, 0.0), Color(1.0, 0.62, 0.30), 0.55 if art.gale else 0.85, 4.6, true, Vector3.ZERO, 0.0, false, 1)

# ---- plants ----

func planter(r: float, h: float, k: int, c: Color) -> void:
	kit.use(k, c, 0.5)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.72, 0.0), Vector2(r * 0.78, 0.03), Vector2(r * 0.98, h * 0.7), Vector2(r, h * 0.93), Vector2(r * 1.06, h * 0.95), Vector2(r * 1.06, h), Vector2(r * 0.92, h), Vector2(r * 0.90, h - 0.06)]), Transform3D(), 28)
	kit.use(Kit.SOIL, Color(0.20, 0.15, 0.11), 0.5)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.92, h - 0.07), Vector2(0.0, h - 0.04)]), Transform3D(), 20)

# A palm in a pot: arching fronds, each a rib with fingers down both sides.
func palm(f: Transform3D, h := 3.2, pot := Kit.BRASS, c := S.BRASS) -> void:
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 5)
	planter(0.42, 0.62, pot, c)
	art.fk.collide_cyl(0.44, 1.1, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0)), "steel" if pot == Kit.BRASS else "stone")
	for q in 3:
		var a := rng.randf() * TAU
		var o := Vector3(cos(a) * 0.12, 0.55, sin(a) * 0.12)
		var top := o + Vector3(cos(a) * 0.35, h * rng.randf_range(0.30, 0.48), sin(a) * 0.35)
		kit.use(Kit.SOIL, Color(0.34, 0.28, 0.20), rng.randf())
		kit.tube(Kit.SOLID, PackedVector3Array([o, o.lerp(top, 0.5) + Vector3(0.0, 0.06, 0.0), top]), 0.045, 0.030, 6)
		for k in rng.randi_range(6, 8):
			var b := a + rng.randf() * TAU
			_frond(top, Vector3(cos(b), rng.randf_range(0.7, 1.7), sin(b)), h * rng.randf_range(0.38, 0.58), rng)
	_end()

func _frond(o: Vector3, way: Vector3, len: float, rng: RandomNumberGenerator) -> void:
	way = way.normalized()
	var green := Color(0.24, 0.36, 0.17).lerp(Color(0.36, 0.40, 0.18), rng.randf() * 0.6)
	var pts := PackedVector3Array()
	var droop := rng.randf_range(0.5, 0.85)
	for k in 9:
		var u := float(k) / 8.0
		pts.append(o + way * len * u + Vector3.DOWN * droop * len * u * u)
	kit.use(1, green.darkened(0.25), rng.randf())
	kit.col.a = 0.3
	kit.tube(Kit.LEAF, pts, 0.011, 0.004, 4)
	var side := way.cross(Vector3.UP).normalized()
	for k in 15:
		var u := 0.16 + 0.84 * float(k) / 14.0
		var p := o + way * len * u + Vector3.DOWN * droop * len * u * u
		var t := (way + Vector3.DOWN * droop * 2.0 * u).normalized()
		for sg: float in [-1.0, 1.0]:
			kit.use(1, green, rng.randf())
			var l := len * 0.42 * sin(PI * clampf(u * 0.85 + 0.12, 0.0, 1.0)) * rng.randf_range(0.85, 1.1)
			kit.blade(p, side * sg * 0.9 + t * 0.75 + Vector3.UP * 0.18, l, 0.055, 0.45, 3, 0.35 * sg)

# Big plain leaves on stalks (a rubber plant, or something like it).
func leafy(f: Transform3D, h := 1.9, pot := Kit.CERAMIC, c := Color(0.12, 0.13, 0.13)) -> void:
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 6)
	planter(0.34, 0.50, pot, c)
	art.fk.collide_cyl(0.36, 1.0, kit.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)))
	for q in 5:
		var a := TAU * (float(q) + rng.randf() * 0.6) / 5.0
		var o := Vector3(cos(a) * 0.1, 0.45, sin(a) * 0.1)
		var top := o + Vector3(cos(a) * 0.25, h * rng.randf_range(0.5, 0.85) - 0.4, sin(a) * 0.25)
		kit.use(Kit.SOIL, Color(0.30, 0.30, 0.20), rng.randf())
		kit.tube(Kit.SOLID, PackedVector3Array([o, top]), 0.018, 0.010, 5)
		for k in 7:
			var u := 0.25 + 0.75 * float(k) / 6.0
			var b := a + float(k) * 2.4
			kit.use(0, Color(0.13, 0.25, 0.14).lerp(Color(0.20, 0.32, 0.16), rng.randf()), rng.randf())
			kit.blade(o.lerp(top, u), Vector3(cos(b), 0.55 + 0.5 * u, sin(b)), rng.randf_range(0.34, 0.52), rng.randf_range(0.17, 0.25), 0.5, 5)
	_end()

func vase(f: Transform3D, h := 0.5, k := Kit.CERAMIC, c := Color(0.55, 0.16, 0.10), shape := 0) -> void:
	_begin(f)
	kit.use(k, c, fposmod(f.origin.x * 0.7, 1.0))
	var p: PackedVector2Array = [PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.17, 0.10), Vector2(0.21, 0.30), Vector2(0.19, 0.55), Vector2(0.10, 0.78), Vector2(0.075, 0.90), Vector2(0.105, 1.0), Vector2(0.09, 1.0), Vector2(0.06, 0.9)]),
		PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.10, 0.04), Vector2(0.09, 0.3), Vector2(0.13, 0.7), Vector2(0.20, 1.0), Vector2(0.18, 1.0), Vector2(0.11, 0.7)]),
		PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.20, 0.16), Vector2(0.24, 0.36), Vector2(0.20, 0.56), Vector2(0.06, 0.70), Vector2(0.045, 0.95), Vector2(0.06, 1.0), Vector2(0.03, 0.96)])][shape % 3]
	kit.turned(Kit.SOLID, p, Transform3D(Basis.from_scale(Vector3(h * 1.5, h, h * 1.5)), Vector3.ZERO), 26)
	_end()

# Tall white flowers in it.
func lilies(f: Transform3D, h := 0.75) -> void:
	vase(f, h * 0.62, Kit.LACQUER, Color(0.07, 0.07, 0.075), 1)
	_begin(f)
	var rng: RandomNumberGenerator = art.roll(f.origin, 7)
	for q in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.10, 0.30)
		var top := Vector3(cos(a) * r, h * rng.randf_range(1.15, 1.75), sin(a) * r)
		kit.use(0, Color(0.20, 0.34, 0.15), rng.randf())
		kit.col.a = 0.2
		kit.tube(Kit.LEAF, PackedVector3Array([Vector3(0.0, h * 0.5, 0.0), Vector3(cos(a) * r * 0.4, h * 0.95, sin(a) * r * 0.4), top]), 0.008, 0.006, 4)
		kit.use(Kit.PORCELAIN, Color(0.90, 0.88, 0.80), rng.randf())
		var b := Basis(Vector3(sin(a), 0.0, -cos(a)), -0.5)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.008, 0.0), Vector2(0.018, 0.06), Vector2(0.045, 0.13), Vector2(0.075, 0.16)]), Transform3D(b, top), 10)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.074, 0.159), Vector2(0.04, 0.125), Vector2(0.0, 0.05)]), Transform3D(b, top), 10)
	for q in 5:
		var a := rng.randf() * TAU
		kit.use(0, Color(0.14, 0.27, 0.13), rng.randf())
		kit.blade(Vector3(0.0, h * 0.58, 0.0), Vector3(cos(a), 1.4, sin(a)), h * 0.9, 0.12, 0.35, 5)
	_end()

# ---- things on walls ----

# A picture: `which` 0 to 7, its frame.
func canvas(f: Transform3D, w: float, h: float, which: int, frame_ := Kit.TIMBER, c := S.EBONY) -> void:
	_begin(f)
	kit.use(32, Color.WHITE, (float(which) + 0.5) / 8.0)
	kit.quad(Kit.SOLID, Vector3(-w * 0.5, 0.0, 0.05), Vector3(w * 0.5, 0.0, 0.05), Vector3(w * 0.5, h, 0.05), Vector3(-w * 0.5, h, 0.05), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	kit.use(frame_, c, 0.4)
	kit.framed(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)), w + 0.16, h + 0.16, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.09), Vector2(0.03, 0.10), Vector2(0.06, 0.085), Vector2(0.085, 0.045)]))
	_end()

# A lamp in a long brass hood over a picture.
func picture_light(f: Transform3D, strength := 0.9) -> void:
	_begin(f, false)
	var out := _dark(0.5)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.cyl(Kit.SOLID, 0.035, 0.035, 0.9, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.10, 0.32)), 10)
	for x: float in [-0.3, 0.3]:
		kit.tube(Kit.SOLID, PackedVector3Array([Vector3(x, 0.0, 0.0), Vector3(x, 0.12, 0.10), Vector3(x, 0.14, 0.25), Vector3(x, 0.10, 0.32)]), 0.008, 0.008, 5)
	kit.use(0, S.SHADE_LAMP, 0.0 if out else 2.0)
	kit.box(Kit.GLOW, Vector3(0.84, 0.012, 0.03), up(0.0, 0.066, 0.318), 0.0)
	if not out:
		_lamp(Vector3(0.0, 0.1, 0.62), strength, 5.0, S.WARM, Vector3(0.0, -1.0, -0.42), 62.0)
	_end()

# ---- the curtains ----

# A pair of heavy ones drawn back either side of a stretch of glass, from a to b.
func drapes(a: Vector2, b: Vector2, c := S.OXBLOOD, kind := 0, wide := 1.5, top := 6.86) -> void:
	_begin(Transform3D())
	var d := (b - a).normalized()
	kit.use(kind, c, 0.4)
	for e: Array in [[a, a + d * wide], [b - d * wide, b]]:
		var p: Vector2 = e[0]
		var q: Vector2 = e[1]
		var own := fposmod(p.x * 0.37 + p.y * 0.71, 1.0)
		if art.storm != null and art.storm.open_at((p + q) * 0.5):
			kit.streaming(p, q, top, 5.6, Vector2(-signf(p.x), 0.0), own)      # (the glass beside it has gone)
		else:
			kit.curtain(p, q, top, 0.03, 0.13, 3.4, own)
	kit.use(Kit.BRASS, S.BRASS, 0.4)
	kit.heavy = false
	kit.rod(Kit.SOLID, Vector3(a.x, top + 0.02, a.y), Vector3(b.x, top + 0.02, b.y), 0.028, 0.028, 8, true)
	_end()

# ---- a rug ----

func rug(f: Transform3D, which: int, c: Color, size: Vector2) -> void:
	_begin(f, false)
	kit.use(10, c, float(which) / 8.0)
	if which == 0:
		var pts := kit.circle(Vector2.ZERO, size.x, 48)
		var b := kit._bin(Kit.FLOOR, 0.0)
		var k := b.v.size()
		for p in pts:
			b.v.append(kit.frame * Vector3(p.x, 0.012, p.y))
			b.n.append(Vector3.UP)
			b.t.append(p * 5.2 / size.x)
			b.u.append(kit.kind)
			b.c.append(kit.col)
		for q in range(1, pts.size() - 1):
			b.i.append_array(PackedInt32Array([k, k + q, k + q + 1]))
	else:
		var x := size.x * 0.5
		var z := size.y * 0.5
		var u: Vector2 = [Vector2.ONE, Vector2(1.2, size.y * 0.5), Vector2(4.7, 3.3), Vector2(x, z)][which]
		kit.quad(Kit.FLOOR, Vector3(-x, 0.012, z), Vector3(x, 0.012, z), Vector3(x, 0.012, -z), Vector3(-x, 0.012, -z), Vector2(-u.x, u.y), Vector2(u.x, u.y), Vector2(u.x, -u.y), Vector2(-u.x, -u.y))
	_end()

# ---- shelves ----

# A bay of books: `w` wide, `h` tall, a carcass of wood `d` deep, its shelves
# full, or nearly.
func books(f: Transform3D, w: float, h: float, wood := S.WALNUT, d := 0.42, base := 0.9) -> void:
	_begin(f, false)
	var rng: RandomNumberGenerator = art.roll(f.origin, 11)
	kit.use(Kit.VENEER, wood, rng.randf())
	var t := 0.05
	for sg: float in [-1.0, 1.0]:
		kit.box(Kit.SOLID, Vector3(t, h, d), up((w * 0.5 - t * 0.5) * sg, h * 0.5, d * 0.5), 0.006)
	kit.box(Kit.SOLID, Vector3(w, 0.08, d + 0.03), up(0.0, h - 0.04, d * 0.5 + 0.015), 0.01)
	if base > 0.0:
		kit.box(Kit.SOLID, Vector3(w, base, d + 0.12), up(0.0, base * 0.5, d * 0.5 + 0.06), 0.012)
		for sg: float in [-1.0, 1.0]:
			kit.use(Kit.VENEER, wood, rng.randf())
			kit.panel(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(w * 0.25 * sg, base * 0.5 + 0.03, d + 0.121)), w * 0.5 - 0.10, base - 0.22, 0.022, 0.035)
			kit.use(Kit.BRASS, S.BRASS, 0.4)
			kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.022, 0.0), Vector2(0.018, 0.022), Vector2(0.0, 0.03)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.09 * sg, base * 0.55, d + 0.14)), 10)
	# what is behind the books is not seen: a dark back
	kit.use(Kit.BLACKOUT, Color.BLACK, 0.0)
	kit.quad(Kit.SOLID, Vector3(-w * 0.5, base, 0.05), Vector3(w * 0.5, base, 0.05), Vector3(w * 0.5, h, 0.05), Vector3(-w * 0.5, h, 0.05))
	var n := maxi(1, roundi((h - base - 0.08) / 0.46))
	var each := (h - base - 0.08) / float(n)
	for q in n:
		var y := base + each * float(q)
		kit.use(Kit.VENEER, wood, rng.randf())
		kit.box(Kit.SOLID, Vector3(w - t * 2.0, 0.035, d - 0.03), up(0.0, y + 0.017, d * 0.5 - 0.01), 0.004)
		var x := -w * 0.5 + t
		var end := w * 0.5 - t
		while x < end - 0.05:
			var len := minf(rng.randf_range(0.25, 0.85), end - x)
			var what := rng.randf()
			if what < 0.86 or len < 0.3:
				var top := each * rng.randf_range(0.62, 0.86)
				var back := rng.randf_range(0.03, 0.10)
				kit.use(Kit.BOOKS, Color.WHITE, rng.randf())
				kit.quad(Kit.SOLID, Vector3(x, y + 0.035, d - back), Vector3(x + len, y + 0.035, d - back), Vector3(x + len, y + 0.035 + top, d - back), Vector3(x, y + 0.035 + top, d - back), Vector2(x, top), Vector2(x + len, top), Vector2(x + len, 0.0), Vector2(x, 0.0))
				kit.use(Kit.PAPER, Color(0.62, 0.56, 0.44), rng.randf())
				kit.quad(Kit.SOLID, Vector3(x, y + 0.03 + top, d - back), Vector3(x + len, y + 0.03 + top, d - back), Vector3(x + len, y + 0.03 + top, 0.08), Vector3(x, y + 0.03 + top, 0.08), Vector2(x, 0), Vector2(x + len, 0), Vector2(x + len, 0.3), Vector2(x, 0.3))
				for e: float in [x, x + len]:
					var sg := -1.0 if e == x else 1.0
					kit.use(Kit.LEATHER, [Color(0.38, 0.12, 0.10), Color(0.12, 0.22, 0.17), Color(0.36, 0.26, 0.16)][rng.randi() % 3], rng.randf())
					kit.facet(Kit.SOLID, Vector3(e, y + 0.035, 0.08), Vector3(e, y + 0.035, d - back), Vector3(e, y + 0.035 + top, d - back), Vector3(e, y + 0.035 + top, 0.08), Vector3(sg, 0.0, 0.0), Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.3), Vector2(0, 0.3))
			elif what < 0.93:
				# a few lying flat
				var yy := y + 0.035
				for k in rng.randi_range(2, 4):
					var th := rng.randf_range(0.03, 0.06)
					kit.use(Kit.LEATHER, [Color(0.38, 0.12, 0.10), Color(0.12, 0.22, 0.17), Color(0.16, 0.18, 0.28), Color(0.36, 0.26, 0.16)][rng.randi() % 4], rng.randf())
					kit.box(Kit.SOLID, Vector3(0.24, th, 0.30), up(x + 0.16, yy + th * 0.5, d - 0.20, rng.randf_range(-0.12, 0.12)), 0.006)
					yy += th
				len = 0.34
			else:
				len = 0.32
				_end()
				vase(f * up(x + 0.16, y + 0.035, d - 0.2), each * 0.62, Kit.CERAMIC, [Color(0.62, 0.60, 0.52), Color(0.16, 0.30, 0.30), Color(0.50, 0.20, 0.12)][rng.randi() % 3], rng.randi())
				_begin(f, false)
			x += len + rng.randf_range(0.0, 0.03)
	_end()
