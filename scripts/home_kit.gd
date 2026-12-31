extends "res://scripts/fort_kit.gd"
# ---------------------------------------------------------------------------
# What the Homestead is drawn with (home_art.gd): the Stronghold's kit, and what
# snow does on top of anything: it lies in pillows on what is flat, along every
# edge and rail, in drifts against a wall, in icicles off an eave.
# Nothing here is solid.
# ---------------------------------------------------------------------------
enum {SNOW = 40, ICE, LOG}
# what STONE and MASON are made of here (home_house.gdshader): the Rooftops' own twenty, and the house's
enum {BRICKS = 0, ASHLAR, CONCRETE, RENDER, TILE_, PANEL, FELT, BOARD, IRON_, SACKS, CLADDING,
	TERRAZZO = 20, PLASTER, CHAR, FIELDSTONE, BROKEN, ROCKS, CEILING, SLAB, TIMBER}
const Surfaces = preload("res://scripts/surfaces.gd")
static var _soft: FastNoiseLite

static func soft(x: float, y: float) -> float:
	if _soft == null:
		_soft = FastNoiseLite.new()
		_soft.seed = 612
		_soft.frequency = 0.42
		_soft.fractal_octaves = 2
	return _soft.get_noise_2d(x, y)

# A sheet over rows of points (each row as many), smooth all over; wound so that
# (along a row) x (row to row) looks out of it. `opens`: how open to the sky
# each point is, if they are not all as `col` has it.
func grid(mat: int, rows: Array, opens: Array = []) -> void:
	var m := (rows[0] as PackedVector3Array).size()
	var h := rows.size()
	var f := frame
	var o := _bin(mat, (f * (rows[0] as PackedVector3Array)[0]).z)
	var b := o.v.size()
	for j in h:
		var r: PackedVector3Array = rows[j]
		var r0: PackedVector3Array = rows[maxi(j - 1, 0)]
		var r1: PackedVector3Array = rows[mini(j + 1, h - 1)]
		for i in m:
			var u := r[mini(i + 1, m - 1)] - r[maxi(i - 1, 0)]
			var v := r1[i] - r0[i]
			o.v.append(f * r[i])
			o.n.append(f.basis * u.cross(v).normalized())
			o.t.append(Vector2(r[i].x, r[i].z))
			o.u.append(kind)
			o.c.append(col if opens.is_empty() else Color(col.r, col.g, col.b, (opens[j] as PackedFloat32Array)[i]))
	for j in h - 1:
		for i in m - 1:
			var a := b + j * m + i
			o.i.append_array(PackedInt32Array([a, a + m, a + 1, a + 1, a + m, a + m + 1]))

# Boulders, a metre across: a ball the ice has ground flat here and there and
# knocked about, and the snow that lies on the top of it: [rock, snow]. Nine of
# them, once a session.
const BOULDERS := 9
static var _boulders: Array = []
static func boulders() -> Array:
	if not _boulders.is_empty():
		return _boulders
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	for q in BOULDERS:
		var nz := FastNoiseLite.new()
		nz.seed = 40 + q
		nz.frequency = 1.5
		nz.fractal_octaves = 3
		var cuts: Array = []
		for j in 7:
			cuts.append([Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.9), rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.30, 0.42)])
		const RINGS := 9
		const SIDES := 16
		var rock := Shape.new()
		for j in RINGS + 1:
			for i in SIDES + 1:
				var a := TAU * float(i % SIDES) / float(SIDES)
				var b := PI * float(j) / float(RINGS)
				var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
				var p := d * (0.5 + 0.13 * nz.get_noise_3dv(d))
				for c: Array in cuts:
					p -= (c[0] as Vector3) * maxf(p.dot(c[0]) - float(c[1]), 0.0) * 0.88
				rock.v.append(p)
				rock.n.append(d)
				rock.t.append(Vector2(p.x + p.z, p.y))
		var w := SIDES + 1
		for j in RINGS:
			for i in SIDES:
				var o := j * w + i
				rock.i.append_array(PackedInt32Array([o, o + w, o + 1, o + 1, o + w, o + w + 1]))
		for j in RINGS + 1:
			for i in w:
				var l := rock.v[j * w + posmod(i - 1, SIDES)]
				var r := rock.v[j * w + (i + 1) % SIDES]
				var u := rock.v[maxi(j - 1, 0) * w + i]
				var e := rock.v[mini(j + 1, RINGS) * w + i]
				var n := (r - l).cross(u - e)
				if n.length() > 0.0001:
					n = n.normalized()
					rock.n[j * w + i] = n if n.dot(rock.n[j * w + i]) > 0.0 else -n
		var snow := Shape.new()
		var most := 5
		for j in most + 1:
			for i in w:
				var o := j * w + i
				var lies := smoothstep(0.30, 0.80, rock.n[o].y) * (1.0 - smoothstep(float(most) - 1.4, float(most), float(j)))
				snow.v.append(rock.v[o] + Vector3(0.0, 0.13 * lies - 0.03, 0.0) + rock.n[o] * 0.03 * lies)
				snow.n.append((rock.n[o] + Vector3(0.0, 0.7 * lies, 0.0)).normalized())
				snow.t.append(rock.t[o])
		for j in most:
			for i in SIDES:
				var o := j * w + i
				snow.i.append_array(PackedInt32Array([o, o + w, o + 1, o + 1, o + w, o + w + 1]))
		_boulders.append([rock, snow])
	return _boulders

# One of them `size` across, standing at xf.
func boulder(size: Vector3, xf: Transform3D, which: int, tint := Color.WHITE) -> void:
	var b: Array = boulders()[posmod(which, BOULDERS)]
	var at := xf * Transform3D(Basis.from_scale(size), Vector3.ZERO)
	use(ROCKS, tint, h21(float(which), size.x * 31.0))
	put(STONE, b[0], at)
	of(0.0, h21(size.z * 17.0, float(which)))
	col = Color(1, 1, 1, 1)
	put(SNOW, b[1], at)

# Snow on something flat: `xf` the middle of its top, `sx` by `sz`, `thick` deep
# in the middle; it rolls over every edge and hangs out past it a little.
func pillow(xf: Transform3D, sx: float, sz: float, thick: float, sd := 0.0, over := 0.05) -> void:
	of(0.0, sd)
	col = Color(1, 1, 1, 1)
	var nx := clampi(int(sx / 0.40) + 3, 5, 15)
	var nz := clampi(int(sz / 0.40) + 3, 5, 21)
	var rows: Array = []
	for j in nz + 1:
		var v := float(j) / float(nz) * 2.0 - 1.0
		v = signf(v) * (1.0 - pow(1.0 - absf(v), 1.7))
		var row := PackedVector3Array()
		for i in nx + 1:
			var u := float(i) / float(nx) * 2.0 - 1.0
			u = signf(u) * (1.0 - pow(1.0 - absf(u), 1.7))
			var e := pow(pow(absf(u), 7.0) + pow(absf(v), 7.0), 1.0 / 7.0)
			var x := u * (sx * 0.5 + over)
			var z := v * (sz * 0.5 + over)
			var y := thick * sqrt(maxf(1.0 - pow(minf(e, 1.0), 5.0), 0.0)) * (0.82 + 0.55 * soft(x + sd * 13.0, z + sd * 7.0))
			if e > 0.93:
				y -= (e - 0.93) / 0.10 * minf(thick * 0.55, 0.07)
			row.append(xf * Vector3(x, y, z))
		rows.append(row)
	rows.reverse()
	grid(SNOW, rows)

# Snow along a line from a to b (a sill, a rail, a wall's head, a log), `w` across, `thick` deep.
func ledge(a: Vector3, b: Vector3, w: float, thick: float, sd := 0.0, over := 0.03) -> void:
	of(0.0, sd)
	col = Color(1, 1, 1, 1)
	var l := a.distance_to(b)
	if l < 0.05:
		return
	var d := (b - a) / l
	var side := d.cross(Vector3.UP)
	if side.length() < 0.01:
		return
	side = side.normalized()
	var n := clampi(int(l / 0.30) + 2, 3, 60)
	var rows: Array = []
	for j in n + 1:
		var t := float(j) / float(n)
		var e := smoothstep(0.0, minf(0.22 / l, 0.4), t) * smoothstep(0.0, minf(0.22 / l, 0.4), 1.0 - t)
		var h := thick * (0.30 + 0.70 * e) * clampf(0.92 + 1.1 * soft(t * l * 1.7 + sd * 11.0, sd * 5.0), 0.25, 1.6)
		var c := a + d * (l * t) + side * w * 0.10 * soft(t * l * 0.9, sd * 3.0 + 40.0)
		var row := PackedVector3Array()
		for x: float in [-1.0, -0.86, -0.45, 0.0, 0.45, 0.86, 1.0]:
			var y := h * sqrt(maxf(1.0 - pow(absf(x), 2.6), 0.0)) - (0.03 if absf(x) > 0.95 else 0.0)
			row.append(c + side * x * (w * 0.5 + over) + Vector3(0.0, y, 0.0))
		rows.append(row)
	grid(SNOW, rows)
	# (its two ends, shut)
	var first: PackedVector3Array = (rows[0] as PackedVector3Array).duplicate()
	first.reverse()
	face(SNOW, first)
	face(SNOW, rows[n])

# A drift: a soft heap `half` across either way of c, `high` in the middle, its
# steep side the way `yaw` looks. It runs down under whatever it lies on.
func drift(c: Vector3, half: Vector2, high: float, yaw: float, sd := 0.0, ground := Callable()) -> void:
	of(0.0, sd)
	col = Color(1, 1, 1, 1)
	var bs := Basis(Vector3.UP, yaw)
	const N := 13
	var rows: Array = []
	for j in N + 1:
		var v := float(j) / float(N) * 2.0 - 1.0
		var row := PackedVector3Array()
		for i in N + 1:
			var u := float(i) / float(N) * 2.0 - 1.0
			var e := minf(sqrt(u * u + v * v), 1.4)
			var lee := v * 0.32
			var y := high * pow(maxf(1.0 - e * e * (1.0 + lee), 0.0), 1.25) * (0.86 + 0.6 * soft(u * 2.4 + sd, v * 2.4 + sd * 3.0)) - 0.05 - 0.10 * smoothstep(0.85, 1.1, e)
			var p := c + bs * Vector3(u * half.x, 0.0, v * half.y)
			p.y = (float(ground.call(p.x, p.z)) if ground.is_valid() else c.y) + y
			row.append(p)
		rows.append(row)
	rows.reverse()
	grid(SNOW, rows)

# Icicles off an edge from a to b, `n` a metre, the longest `long`.
func icicles(a: Vector3, b: Vector3, n: float, long: float, rng: RandomNumberGenerator) -> void:
	of(0.0, 0.5)
	col = Color(1, 1, 1, 1)
	var was := small
	small = true
	for i in int(a.distance_to(b) * n):
		var t := rng.randf()
		var clump := clampf(0.5 + 1.4 * soft(t * a.distance_to(b) * 1.3, a.x + a.z), 0.0, 1.0)
		var l := long * clump * pow(rng.randf(), 1.7)
		if l < 0.04:
			continue
		var p := a.lerp(b, t) + Vector3(0.0, 0.015, 0.0)
		var r := 0.007 + l * 0.030
		tube(ICE, PackedVector3Array([p, p - Vector3(0.0, l * 0.35, 0.0), p - Vector3(0.0, l, 0.0)]), r, 0.0015, 5)
	small = was

# A length of trunk sawn off at both ends; `fresh`: brought in tonight, no snow on it.
func timber_log(a: Vector3, b: Vector3, r0: float, r1: float, fresh := false, sides := 12) -> void:
	of(0.0, 0.02 + fposmod(a.x * 0.37 + b.z * 0.21, 0.96))
	col = Color(1.0, 1.0, 1.0, 0.5 if fresh else 1.0)
	rod(LOG, a, b, r0, r1, sides, false)
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	of(float(TIMBER), 0.3)
	col = Color(0.72, 0.58, 0.40, 0.62)
	for e: Array in [[a, r0, -1.0], [b, r1, 1.0]]:
		var pts := PackedVector3Array()
		for i in sides:
			var t := TAU * float(i) / float(sides) * float(e[2])
			pts.append((e[0] as Vector3) + (x * cos(t) + y * sin(t)) * float(e[1]) * 0.995 + d * 0.004 * float(e[2]))
		face(STONE, pts)
