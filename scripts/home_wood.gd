extends RefCounted
# ---------------------------------------------------------------------------
# The Homestead's wood (home_art.gd makes it): old spruce standing close on
# every side of the house and right up to the road's banks, their boughs weighed
# down with the night's snow; young ones thick between them; what has fallen,
# stones, dead stalks through the snow. Each tree is drawn at three distances.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Kit = preload("res://scripts/home_kit.gd")
const Land = preload("res://scripts/home_land.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const TALL := [17.0, 21.0, 25.0]
const YOUNG := [2.0, 3.1, 4.6]
const GAP := 3.45              # between the trunks, about; never under GAP_LEAST
const GAP_LEAST := 2.75
const NEAR := 26.0             # the first of a tree's three drawings is used this far...
const MID := 70.0              # ...the second this far
const SHADED := 66.0           # its shadow is drawn this far
const GROUNDS := Rect2(-73.0, -43.0, 70.5, 68.0)      # the estate's own ground: what stands in it is put there by hand
const FELL := 0.55             # the typhoon: in a patch the gale went through, the share of the wood it has down...
const FELL_PATCH := 0.45       # ...and the share of its 30 m patches it went through

var art: RefCounted
var k: Kit
var main: Node3D
var gale := false
var trunks := {}               # Vector2i(2 m cell) -> [Vector2]
var _bark: ShaderMaterial
var _needles: ShaderMaterial

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	main = art.main
	gale = art.gale

# ---------------------------------------------------------------- a bough ----

# The sheet the boughs are cut from: three of them lying across it, root to the
# left, each a stem with its side twigs and the needles on them. r how light a
# needle is, g how well the snow holds there, a whether there is anything at all.
const SHEET := 512
const SPRAYS := 3
static var _sheet: ImageTexture
static func bough_sheet() -> ImageTexture:
	if _sheet != null:
		return _sheet
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var buf := PackedByteArray()
	buf.resize(SHEET * SHEET * 4)
	for i in SHEET * SHEET:
		buf[i * 4] = 90
	var cell := float(SHEET) / float(SPRAYS)
	for q in SPRAYS:
		var y0 := (float(q) + 0.5) * cell
		var bow := rng.randf_range(-0.10, 0.10)
		var at := func(u: float) -> Vector2:
			return Vector2(2.0 + u * (float(SHEET) - 12.0), y0 + sin(u * 2.4) * bow * cell)
		var last: Vector2 = at.call(0.0)
		for j in range(1, 41):
			var p: Vector2 = at.call(float(j) / 40.0)
			_line(buf, last, p, 2.4 - 1.6 * float(j) / 40.0, 58, 0)
			_line(buf, last, p, 6.0 - 3.2 * float(j) / 40.0, 240, 1)
			last = p
		const TWIGS := 19
		for j in TWIGS:
			for side: float in [-1.0, 1.0]:
				var u := 0.05 + 0.93 * (float(j) + rng.randf_range(0.1, 0.9)) / float(TWIGS)
				var o: Vector2 = at.call(u)
				var w := sin(PI * pow(clampf(u * 0.92 + 0.08, 0.0, 1.0), 0.62))
				var len := cell * 0.50 * (0.24 + 0.76 * w) * rng.randf_range(0.72, 1.06)
				var a := side * rng.randf_range(0.72, 1.02)
				var d := Vector2.RIGHT.rotated(a)
				var e := o + d * len
				e.y = clampf(e.y, y0 - cell * 0.47, y0 + cell * 0.47)
				_line(buf, o, e, 0.9, 66, 0)
				if rng.randf() < 0.80:
					_line(buf, o, o.lerp(e, rng.randf_range(0.45, 0.88)), rng.randf_range(2.0, 4.0), 130 + rng.randi() % 110, 1)
				_brush(buf, o, e, rng)
				if len > cell * 0.26:
					for b: float in [-1.0, 1.0]:
						var o2 := o.lerp(e, rng.randf_range(0.3, 0.55))
						var e2 := o2 + d.rotated(b * rng.randf_range(0.6, 0.9)) * len * rng.randf_range(0.3, 0.48)
						e2.y = clampf(e2.y, y0 - cell * 0.47, y0 + cell * 0.47)
						_line(buf, o2, e2, 0.8, 72, 0)
						_brush(buf, o2, e2, rng)
		for j in range(20, 40):
			_brush(buf, at.call(float(j) / 40.0), at.call(float(j + 1) / 40.0), rng)
	var im := Image.create_from_data(SHEET, SHEET, false, Image.FORMAT_RGBA8, buf)
	im.generate_mipmaps()
	_sheet = ImageTexture.create_from_image(im)
	return _sheet

# Needles either side of a twig, leaning the way it grows.
static func _brush(buf: PackedByteArray, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / maxf(l, 0.001)
	var n := int(l / 2.1)
	for j in n:
		var c := a + d * (float(j) + rng.randf()) * 2.1
		for s: float in [-1.0, 1.0]:
			_line(buf, c, c + d.rotated(s * rng.randf_range(0.55, 1.05)) * rng.randf_range(5.0, 8.4), 0.52, 84 + rng.randi() % 150, 0)

# A line drawn into the sheet: into the needles (`chan` 0, and the alpha with
# them) or into where the snow holds (1).
static func _line(buf: PackedByteArray, a: Vector2, b: Vector2, r: float, v: int, chan: int) -> void:
	var len := a.distance_to(b)
	var n := maxi(1, int(len / maxf(0.9, r * 0.8)))
	var kk := ceili(r)
	for j in n + 1:
		var p := a.lerp(b, float(j) / float(n))
		var ix := int(p.x)
		var iy := int(p.y)
		for y in range(maxi(iy - kk, 0), mini(iy + kk, SHEET - 1) + 1):
			for x in range(maxi(ix - kk, 0), mini(ix + kk, SHEET - 1) + 1):
				var al := clampf(r + 0.6 - Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(p), 0.0, 1.0)
				if al <= 0.0:
					continue
				var i := (y * SHEET + x) * 4
				if chan == 1:
					buf[i + 1] = maxi(buf[i + 1], int(float(v) * al))
					buf[i + 3] = maxi(buf[i + 3], int(float(v) * al * 0.8))
				elif int(al * 255.0) >= buf[i + 3]:
					buf[i + 3] = int(al * 255.0)
					buf[i] = v

# ---------------------------------------------------------------- a spruce ----

# One, `h` high, its lowest living boughs `low` of the way up it, at one of
# four distances (0 close, 3 the far hills). Two surfaces: its bark, and its boughs with the
# snow lying on them. COLOR r how much light gets to it, g how far it swings,
# b its own chance, a 1 needles 0 a pad of snow.
static func bole(h: float) -> float:
	return 0.0158 * h + 0.03 if h > 8.0 else 0.013 * h + 0.012

static func spruce(sd: int, h: float, low: float, far: int, bark: Material, needles: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var o := MarshKit.Arr.new()
	var r0 := bole(h)
	var bend := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * h * 0.010
	var mid := func(y: float) -> Vector3:
		var t := y / h
		return Vector3(0.0, y, 0.0) + bend * sin(t * 4.0) * t
	var thick := func(y: float) -> float:
		return r0 * (pow(1.0 - clampf(y / h, 0.0, 1.0), 0.75) * 0.96 + 0.04)
	# the bole, spread at its foot into the roots
	var sides: int = [14, 7, 4, 3][far]
	var ys := PackedFloat32Array([-0.5, 0.0, 0.18, 0.45, 0.9, 1.6]) if far == 0 else (PackedFloat32Array([-0.4, 0.5]) if far == 1 else PackedFloat32Array([-0.6]))
	var y := ys[ys.size() - 1]
	var gap: float = [1.9, 4.5, 40.0, 40.0][far] * h / 20.0
	while y + gap * 1.2 < h * 0.96:
		y += gap
		ys.append(y)
	ys.append(h * 0.98)
	var ph := rng.randf() * TAU
	for q in ys.size():
		var c: Vector3 = mid.call(ys[q])
		var flare := 0.9 * exp(-maxf(ys[q], 0.0) * 3.4)
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var lobe := 0.5 + 0.5 * cos(a * 5.0 + ph)
			var rr: float = thick.call(ys[q]) * (1.0 + flare * (0.25 + 0.75 * lobe))
			var nm := Vector3(cos(a), 0.5 * flare, sin(a)).normalized()
			o.add(c + Vector3(cos(a) * rr, 0.0, sin(a) * rr), nm, Vector2(a * r0, ys[q]), Color(1.0, 1.0, 1.0, 1.0 - 0.45 * flare * (1.0 - lobe)))
	var w := sides + 1
	for q in ys.size() - 1:
		for s in sides:
			var a := q * w + s
			o.i.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	var y0 := h * low
	if far == 0 and h > 8.0:
		# dead limbs under the living ones, snapped short, a few of them long
		for j in 19:
			var yy := lerpf(1.9, y0 + 0.8, pow(rng.randf(), 0.8))
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), rng.randf_range(-0.30, 0.12), sin(a))
			var len := rng.randf_range(0.18, 0.6) if j % 3 > 0 else rng.randf_range(0.8, 1.9)
			var c: Vector3 = mid.call(yy) + Vector3(d.x, 0.0, d.z) * float(thick.call(yy)) * 0.7
			MarshKit.limb(o, PackedVector3Array([c, c + d * len * 0.5 + Vector3(0.0, -0.05 * len, 0.0), c + d * len + Vector3(0.0, -0.16 * len, 0.0)]), PackedFloat32Array([0.026, 0.017, 0.005]), 3)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	am.surface_set_material(0, bark)
	var f := MarshKit.Arr.new()
	var wide := h * 0.155 + 0.35
	var step: float = [0.74, 1.10, 2.0, 2.9][far] * (h / 21.0 if h > 8.0 else 0.17 + h * 0.055)
	var big: float = [1.12, 1.40, 2.0, 2.7][far]
	y = y0
	var turn := rng.randf() * TAU
	while y < h * 0.985:
		var t := (y - y0) / (h - y0)
		var reach := wide * pow(1.0 - t, 0.80) * (0.72 + 0.28 * smoothstep(0.0, 0.10, t)) + 0.10
		var n: int = maxi([6, 4, 3, 3][far] - (1 if t > 0.7 else 0) - (1 if t > 0.88 else 0), 3)
		turn += 0.7 + rng.randf() * 0.5
		for b in n:
			var a := turn + TAU * (float(b) + rng.randf_range(-0.28, 0.28)) / float(n)
			var len := reach * rng.randf_range(0.76, 1.10)
			if rng.randf() < 0.05 and far == 0:
				len *= 0.45
			var yy := y + rng.randf_range(-0.35, 0.35) * step
			_bough(f, mid.call(yy), a, len, t, big, rng, far)
		y += step * lerpf(1.0, 0.62, t)
	# its leader
	var tip: Vector3 = mid.call(h * 0.95)
	for b in 2:
		_blade(f, tip, tip + Vector3(0.0, h * 0.055, 0.0), Vector3(cos(PI * 0.5 * b), 0.0, sin(PI * 0.5 * b)) * h * 0.012, rng)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f.arrays())
	am.surface_set_material(1, needles)
	return am

# One bough out from `c` at `a`, `len` long, `t` of the way up the crown: it
# goes out, hangs with what is on it and turns up a little at its end; a tent in
# section. Close to, a pad of snow lies along it.
static func _bough(f: MarshKit.Arr, c: Vector3, a: float, len: float, t: float, big: float, rng: RandomNumberGenerator, far: int) -> void:
	var out := Vector3(cos(a), 0.0, sin(a))
	var side := Vector3(-out.z, 0.0, out.x)
	var rise := lerpf(-0.10, 0.62, smoothstep(0.35, 1.0, t)) + rng.randf_range(-0.10, 0.08)
	var hang := lerpf(0.62, 0.42, t) + rng.randf_range(-0.08, 0.12)
	var spray := rng.randi() % SPRAYS
	var v0 := (float(spray) + 0.03) / float(SPRAYS)
	var v1 := (float(spray) + 0.97) / float(SPRAYS)
	var wide := (0.46 * len + 0.16) * big
	var hue := rng.randf()
	var rows: int = [4, 2, 2, 2][far]
	var skew := rng.randf_range(-0.12, 0.12)
	var at := func(u: float) -> Vector3:
		var y := rise * u - hang * u * u + 0.16 * smoothstep(0.55, 1.0, u) * u
		return c + (out + side * skew * u) * len * u * (0.97 - 0.10 * u) + Vector3(0.0, y * len, 0.0)
	var k0 := f.v.size()
	for q in rows:
		var u := float(q) / float(rows - 1)
		var p: Vector3 = at.call(u)
		var e := 0.17 * wide * (0.4 + 0.6 * sin(PI * clampf(u * 0.8 + 0.1, 0.0, 1.0)))
		var light := clampf(0.10 + 0.90 * pow(u, 0.85) + 0.10 * t, 0.0, 1.0)
		var base := (Vector3.UP * 0.95 + out * 0.42).normalized()
		for s in 3:
			var x := float(s) - 1.0
			f.add(p + side * x * wide * 0.5 - Vector3(0.0, absf(x) * e, 0.0), (base + side * x * 0.42).normalized(), Vector2(0.01 + 0.98 * u, lerpf(v0, v1, float(s) * 0.5)),
				Color(light * (1.0 - 0.10 * absf(x)), u * u * len * 0.10, hue, 1.0))
	for q in rows - 1:
		for s in 2:
			var b := k0 + q * 3 + s
			f.i.append_array(PackedInt32Array([b, b + 1, b + 3, b + 1, b + 4, b + 3]))
	if far > 0 or rng.randf() > 0.55:
		return
	# the snow on it, in a pad or two
	var from := rng.randf_range(0.14, 0.34)
	var to := rng.randf_range(0.66, 0.96)
	var deep := (0.035 + 0.030 * len) * rng.randf_range(0.7, 1.35)
	var half := wide * rng.randf_range(0.15, 0.25)
	k0 = f.v.size()
	const PAD := 5
	for q in PAD:
		var u := lerpf(from, to, float(q) / float(PAD - 1))
		var e := sqrt(maxf(1.0 - pow(absf(float(q) / float(PAD - 1) * 2.0 - 1.0), 2.4), 0.0))
		var lump := 0.75 + 0.45 * sin(u * 17.0 + hue * 40.0)
		var p: Vector3 = at.call(u)
		for s in 4:
			var x := float(s) / 1.5 - 1.0
			var y := (1.0 - x * x * 1.05) * deep * e * lump - 0.02 - absf(x) * half * 0.34
			f.add(p + side * x * half * (0.35 + 0.65 * e) + Vector3(0.0, y, 0.0), (Vector3.UP * 0.9 + side * x * 0.95 + out * (0.7 if q == PAD - 1 else (-0.5 if q == 0 else 0.12))).normalized(), Vector2(float(q) / float(PAD - 1), x),
				Color(clampf(0.35 + u, 0.0, 1.0), u * u * len * 0.10, hue, 0.0))
	for q in PAD - 1:
		for s in 3:
			var b := k0 + q * 4 + s
			f.i.append_array(PackedInt32Array([b, b + 1, b + 4, b + 1, b + 5, b + 4]))

# What throws its shadow: a pole and a leaf of two triangles a bough, solid. (Cut
# out of the sheet, the boughs were 10 ms a frame of the moon's shadow alone.)
static func shade(sd: int, h: float, low: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var o := MarshKit.Arr.new()
	var r0 := bole(h)
	for q in 3:
		for s in 6:
			var a := TAU * float(s) / 5.0
			var y: float = [-0.4, h * 0.5, h][q]
			var r: float = r0 * [1.05, 0.62, 0.02][q]
			o.add(Vector3(cos(a) * r, y, sin(a) * r), Vector3(cos(a), 0.0, sin(a)), Vector2.ZERO, Color.WHITE)
	for q in 2:
		for s in 5:
			var a := q * 6 + s
			o.i.append_array(PackedInt32Array([a, a + 1, a + 6, a + 1, a + 7, a + 6]))
	var y0 := h * low
	var y := y0
	var turn := rng.randf() * TAU
	while y < h * 0.96:
		var t := (y - y0) / (h - y0)
		var reach := (h * 0.155 + 0.35) * pow(1.0 - t, 0.80) * (0.72 + 0.28 * smoothstep(0.0, 0.10, t)) + 0.10
		var n := 5 if t < 0.6 else 4
		turn += 0.7 + rng.randf() * 0.5
		for b in n:
			var a := turn + TAU * (float(b) + rng.randf_range(-0.28, 0.28)) / float(n)
			var len := reach * rng.randf_range(0.76, 1.05)
			var out := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-out.z, 0.0, out.x) * (0.17 * len + 0.07)
			var c := Vector3(0.0, y + rng.randf_range(-0.3, 0.3) - 0.10, 0.0)
			var fall := lerpf(-0.42, 0.10, t)
			var k0 := o.v.size()
			for p: Vector3 in [c + out * len * 0.12, c + out * len * 0.5 + side + Vector3(0.0, len * fall * 0.34, 0.0), c + out * len * 0.94 + Vector3(0.0, len * fall, 0.0), c + out * len * 0.5 - side + Vector3(0.0, len * fall * 0.34, 0.0)]:
				o.add(p, Vector3.UP, Vector2.ZERO, Color.WHITE)
			o.i.append_array(PackedInt32Array([k0, k0 + 1, k0 + 2, k0, k0 + 2, k0 + 3]))
		y += 0.80 * h / 21.0 * lerpf(1.0, 0.7, t)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	am.surface_set_material(0, Build.mat({cull_mode = BaseMaterial3D.CULL_DISABLED, shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED}))
	return am

static func _blade(f: MarshKit.Arr, a: Vector3, b: Vector3, side: Vector3, rng: RandomNumberGenerator) -> void:
	var k0 := f.v.size()
	var v0 := (float(rng.randi() % SPRAYS) + 0.1) / float(SPRAYS)
	for q in 2:
		for s: float in [-1.0, 1.0]:
			f.add((a if q == 0 else b) + side * s, Vector3.UP, Vector2(0.55 + 0.44 * float(q), v0 + (0.13 + 0.13 * s)), Color(0.9, 0.1, 0.5, 1.0))
	f.i.append_array(PackedInt32Array([k0, k0 + 1, k0 + 2, k0 + 1, k0 + 3, k0 + 2]))

# --------------------------------------------------------------- the stand ----

func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x * 0.5), floori(p.y * 0.5))

func trunk_near(p: Vector2, r: float) -> bool:
	var n := ceili(r * 0.5)
	var c := _key(p)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			for q: Vector2 in trunks.get(c + Vector2i(i, j), []):
				if q.distance_to(p) < r:
					return true
	return false

func _root(p: Vector2) -> void:
	var c := _key(p)
	if not trunks.has(c):
		trunks[c] = []
	(trunks[c] as Array).append(p)

# Whether something else has this ground: the estate, the road and what is parked on it, a pod's, a post's.
func kept(p: Vector2, r := 0.0) -> bool:
	if GROUNDS.grow(r).has_point(p):
		return true
	var a := Land.along(p.x, p.y)
	if a.x > 0.0 and absf(a.y) < Land.BANK - 0.5 + r:
		return true
	for c in Land.cuts():
		if absf(a.x - c) < 2.0 + r and absf(a.y) < 10.5:
			return true
	# (and between where you come down and the road, so you see what there is)
	if absf(p.y - 44.0) < 6.0 and absf(p.x + 24.0) < 8.0 + (p.y - 38.0) * 0.25 + r:
		return true
	for q: Vector2 in Land.PODS:
		if p.distance_to(q) < 8.6 + r:
			return true
	for q: Vector2 in art.posts:
		if p.distance_to(q) < 1.7 + r:
			return true
	for q: Array in art.kept:
		if p.distance_to(q[0]) < float(q[1]) + r:
			return true
	return false

func build() -> void:
	_bark = art.shaded("res://scripts/home_bark.gdshader")
	_needles = art.shaded("res://scripts/home_needles.gdshader")
	_needles.set_shader_parameter("sheet", bough_sheet())
	if gale:
		_needles.set_shader_parameter("gale", 1.0)
		var w: Vector3 = main._gale_dir()
		_needles.set_shader_parameter("wind", Vector2(w.x, w.z))
	_stand()
	_young()
	_down()
	_stones()
	_stalks()

# The trunks laid by hand (art.fallen): the same trees, on their sides.
func _laid(mesh: Array) -> void:
	for e: Array in art.fallen:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var kd: int = e[2]
		var up := (b - a).normalized()
		var side := up.cross(Vector3.UP).normalized()
		var s := a.distance_to(b) / float(TALL[kd])
		art.chunks(mesh[kd], [Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(s, s, s)), a)], 24.0, 0.0, 0.0, true)
		for q in 11:
			var p := a.lerp(b, float(q) / 10.0)
			_root(Vector2(p.x, p.z))

func _stand() -> void:
	# (OS env WOODLOG=1 prints what a tree is made of)
	var full: Array = []
	var half: Array = []
	var few: Array = []
	var least: Array = []
	for i in TALL.size():
		least.append(spruce(810 + i, TALL[i], [0.27, 0.30, 0.32][i], 3, _bark, _needles))
		full.append(spruce(810 + i, TALL[i], [0.27, 0.30, 0.32][i], 0, _bark, _needles))
		half.append(spruce(810 + i, TALL[i], [0.27, 0.30, 0.32][i], 1, _bark, _needles))
		few.append(spruce(810 + i, TALL[i], [0.27, 0.30, 0.32][i], 2, _bark, _needles))
	if OS.get_environment("WOODLOG") == "1":
		for m: Array in [full, half, few, least]:
			print("WOOD a tree: ", m.map(func(a: ArrayMesh) -> int: return (a.surface_get_array_index_len(0) + a.surface_get_array_index_len(1)) / 3))
	_laid(full)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	var body := StaticBody3D.new()
	(art.nav as Node3D).add_child(body)
	var near: Array = [[], [], []]
	var off: Array = [[], [], []]
	var fallen: Array = []
	var n := int(200.0 / GAP)
	for j in n:
		for i in n:
			var p := Vector2(-100.0 + (float(i) + rng.randf_range(0.05, 0.95)) * GAP, -100.0 + (float(j) + rng.randf_range(0.05, 0.95)) * GAP)
			var kd := rng.randi() % 3
			var s := rng.randf_range(0.82, 1.18)
			var yaw := rng.randf() * TAU
			if trunk_near(p, GAP_LEAST) or kept(p):
				continue
			var at := Land.on(p.x, p.y, -0.06)
			if gale and _felled(at, kd, s, fallen):
				continue
			_root(p)
			(near[kd] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.94, 1.08), s)), at))
			art.ground.dab(Land.DUFF, p.x, p.y, 1.7 * s, 0.75)
			art.ground.dab(Land.DUFF, p.x, p.y, 0.8 * s, 0.9)
			if maxf(absf(p.x), absf(p.y)) < 97.0:
				if main.has_method("_tree_at"):
					main._tree_at(at, 3.3 * s)
				var cs := CollisionShape3D.new()
				var sh := CylinderShape3D.new()
				sh.radius = bole(TALL[kd]) * 1.04 * s
				sh.height = 9.0
				cs.shape = sh
				cs.position = at + Vector3(0.0, 4.0, 0.0)
				Kit.Surfaces.tag(cs, "wood")
				body.add_child(cs)
	# past the walls it goes on, up the hills and over them
	var hills: Array = [[], [], []]
	for e: Array in [[4.3, 100.0, 150.0], [6.4, 150.0, 330.0]]:
		var g: float = e[0]
		var m := int(float(e[2]) * 2.0 / g)
		for j in m:
			for i in m:
				var p := Vector2((float(i) + rng.randf()) * g, (float(j) + rng.randf()) * g) - Vector2.ONE * float(e[2])
				var r := p.length()
				if maxf(absf(p.x), absf(p.y)) < 100.0 or r < float(e[1]) or r > float(e[2]) or absf(Land.along(p.x, p.y).y) < Land.BANK - 0.4:
					continue
				var s := rng.randf_range(0.85, 1.2)
				((off if r < 150.0 else hills)[rng.randi() % 3] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(p.x, Land.peak(p) - 0.1, p.y)))
	for i in 3:
		art.chunks(full[i], near[i], 24.0, NEAR, 0.0, false)
		art.chunks(half[i], near[i], 24.0, MID, NEAR, false)
		art.chunks(shade(810 + i, TALL[i], [0.27, 0.30, 0.32][i]), near[i], 24.0, SHADED, 0.0, true, PackedColorArray(), true)
		art.chunks(few[i], near[i], 48.0, 0.0, MID, false)
		art.chunks(few[i], off[i], 80.0, 0.0, 0.0, false)
		art.chunks(least[i], hills[i], 160.0, 0.0, 0.0, false)
	if not fallen.is_empty():
		main._lay_fallen(fallen, half, TALL, art.nav, k.mats[Kit.SNOW])

# Whether the gale has this one down: in a patch it went through, where it falls clear of everything that is not the wood's.
func _felled(p: Vector3, kd: int, s: float, fallen: Array) -> bool:
	if not main.has_method("_fell_slope") or maxf(absf(p.x), absf(p.z)) > 88.0:
		return false
	if float(art.ty_hash(Vector3(floorf(p.x / 30.0) * 7.31, 0.0, floorf(p.z / 30.0) * 5.17))) > FELL_PATCH or float(art.ty_hash(p)) > FELL:
		return false
	var w: Vector3 = main._gale_dir()
	var a := atan2(w.z, w.x) + (float(art.ty_hash(p + Vector3(3.1, 0.0, 7.7))) - 0.5) * 1.3
	var d := Vector3(cos(a), 0.0, sin(a))
	var h: float = float(TALL[kd]) * s
	for q in range(1, 11):
		var c := Vector2(p.x, p.z) + Vector2(d.x, d.z) * h * 0.1 * float(q)
		if kept(c, 0.8) or trunk_near(c, 1.5 if q < 5 else 1.1) or maxf(absf(c.x), absf(c.y)) > 92.0:
			return false
	for e: Array in fallen:
		if (e[0] as Vector3).distance_to(p) < 9.0:
			return false
	var slope: float = main._fell_slope(p, d, h, s, Callable(self, "_h"))
	if is_nan(slope):
		return false
	fallen.append([p, kd, s, Vector3(d.x, slope - 0.03, d.z).normalized()])
	for q in range(0, 11):
		_root(Vector2(p.x, p.z) + Vector2(d.x, d.z) * h * 0.1 * float(q))
	return true

func _h(x: float, z: float) -> float:
	return Land.height(x, z)

# The young ones, in thickets along the edge of every open place and here and
# there under the rest: they hide a man, and stop nothing.
func _young() -> void:
	var full: Array = []
	var few: Array = []
	for i in YOUNG.size():
		full.append(spruce(870 + i, YOUNG[i], 0.05, 0, _bark, _needles))
		few.append(spruce(870 + i, YOUNG[i], 0.05, 1, _bark, _needles))
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var xfs: Array = [[], [], []]
	var want := 620
	var tries := 0
	while want > 0 and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-96.0, 96.0), rng.randf_range(-96.0, 96.0))
		var a := Land.along(p.x, p.y)
		var edge := GROUNDS.grow(9.0).has_point(p) or (a.x > 0.0 and absf(a.y) < 12.5)
		if kept(p, 0.1) or trunk_near(p, 1.05) or (not edge and rng.randf() > 0.42):
			continue
		want -= 1
		var kd := 0 if rng.randf() < 0.45 else (1 if rng.randf() < 0.62 else 2)
		var s := rng.randf_range(0.7, 1.2)
		(xfs[kd] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Land.on(p.x, p.y, -0.05)))
	# (and those that have come up through the house, and in its garden)
	for e: Array in art.house.saplings:
		var big: float = e[1]
		var s := big if big < 1.05 else big / 1.35
		(xfs[0 if big < 1.05 else 1] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), e[0]))
	for i in 3:
		art.chunks(full[i], xfs[i], 24.0, 22.0, 0.0, false)
		art.chunks(few[i], xfs[i], 24.0, 60.0, 22.0, false)
		art.chunks(shade(870 + i, YOUNG[i], 0.05), xfs[i], 24.0, 40.0, 0.0, true, PackedColorArray(), true)

# ------------------------------------------------------------ on the ground ----

# Old trunks down among the rest, each cover: its roots up at one end, snow along it.
func _down() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var n := 0
	var tries := 0
	while n < 24 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-86.0, 86.0), rng.randf_range(-86.0, 86.0))
		var yaw := rng.randf() * TAU
		var d := Vector2(sin(yaw), cos(yaw))
		var l := rng.randf_range(5.5, 9.5)
		var clear := true
		for q in range(-4, 5):
			var c := p + d * l * 0.125 * float(q)
			clear = clear and not kept(c, 1.6) and not trunk_near(c, 2.15)
		if not clear:
			continue
		n += 1
		for q in range(-3, 4):
			_root(p + d * l * 0.14 * float(q))
		log_at(p, d, l, rng.randf_range(0.36, 0.48), rng)

func log_at(p: Vector2, d: Vector2, l: float, r: float, rng: RandomNumberGenerator) -> void:
	var a := p - d * l * 0.5
	var b := p + d * l * 0.5
	var pa := Land.on(a.x, a.y, r * 0.72)
	var pb := Land.on(b.x, b.y, r * 0.62)
	var ax := (pb - pa).normalized()
	k.cell(Vector3(p.x, 0.0, p.y))
	k.of(0.0, rng.randf())
	k.col = Color(1, 1, 1, 0.9)
	k.tube(Kit.LOG, PackedVector3Array([pa, pa.lerp(pb, 0.3) + Vector3(0.0, 0.03, 0.0), pa.lerp(pb, 0.7), pb]), r, r * 0.74, 12, true)
	# its roots, torn up
	for q in 9:
		var t := rng.randf() * TAU
		var side := ax.cross(Vector3.UP).normalized() * cos(t) + Vector3.UP * sin(t)
		var e := pa + side * r * rng.randf_range(1.5, 2.7) - ax * rng.randf_range(0.1, 0.6)
		k.tube(Kit.LOG, PackedVector3Array([pa + ax * 0.2 + side * r * 0.5, pa + side * r * 1.15, e]), r * 0.34, 0.03, 5)
	# limbs snapped off along it
	for q in 7:
		var c := pa.lerp(pb, rng.randf_range(0.2, 0.96))
		var t := rng.randf_range(-1.5, 1.5)
		var side := ax.cross(Vector3.UP).normalized() * sin(t) + Vector3.UP * cos(t)
		k.rod(Kit.LOG, c, c + (side + ax * 0.5) * rng.randf_range(0.5, 1.3), 0.035, 0.010, 5)
	k.ledge(pa + Vector3(0.0, r * 0.80, 0.0), pb + Vector3(0.0, r * 0.58, 0.0), r * 1.5, 0.17, rng.randf() * 9.0)
	# (half a metre taller than it is drawn: never a step for the navmesh to send a man over and his capsule not climb)
	art.fk.collide_box(Vector3(r * 1.7, maxf(r * 2.0, 0.95), l), Transform3D(Basis.looking_at(-ax, Vector3.UP), (pa + pb) * 0.5 + Vector3(0.0, 0.10, 0.0)), "wood")
	art.ground.dab(Land.DUFF, p.x, p.y, l * 0.35, 0.5)

func _stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4418
	var n := 0
	var tries := 0
	while n < 74 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-94.0, 94.0), rng.randf_range(-94.0, 94.0))
		var s := rng.randf_range(1.5, 2.6) if n % 4 == 0 else rng.randf_range(0.35, 1.0)
		if kept(p, s * 0.7 + 0.5) or trunk_near(p, s * 0.7 + 1.9):
			continue
		n += 1
		_root(p)
		var at := Land.on(p.x, p.y, s * 0.12)
		if OS.get_environment("WOODLOG") == "1" and s > 1.0:
			print("WOOD a stone %.1f at %.1f %.1f" % [s, p.x, p.y])
		k.cell(at)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		var big := Vector3(s * 1.35, s * 1.05, s * 1.15)
		k.boulder(big, Transform3D(turn, at), n * 7 + 3, Color.WHITE * rng.randf_range(0.62, 0.86))
		if s > 0.9:
			# (its own shape, brought to a point high enough that no road goes over it)
			var pts := PackedVector3Array([at + Vector3(0.0, maxf(s * 0.60, 0.95), 0.0)])
			var ball: PackedVector3Array = Kit.boulders()[posmod(n * 7 + 3, Kit.BOULDERS)][0].v
			for q in range(0, ball.size(), 3):
				pts.append(Transform3D(turn, at) * (ball[q] * big))
			art.fk.collide_hull(pts, Transform3D.IDENTITY, "stone")

# Dead grass and thin stems standing through the snow.
func _stalks() -> void:
	var mat: ShaderMaterial = art.shaded("res://scripts/home_stalk.gdshader")
	mat.set_shader_parameter("gone", 34.0)
	if gale:
		mat.set_shader_parameter("gale", 1.0)
		var w: Vector3 = main._gale_dir()
		mat.set_shader_parameter("wind", Vector2(w.x, w.z))
	const Grass = preload("res://scripts/fort_land.gd")
	var kinds := [Grass.tuft(21, 13, 0.52, 0.30, mat, 0.8), Grass.tuft(22, 7, 0.85, 0.34, mat, 0.75), Grass.tuft(23, 18, 0.30, 0.42, mat, 0.8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	var xfs: Array = [[], [], []]
	var cols := [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	for i in 5200:
		var p := Vector2(rng.randf_range(-95.0, 95.0), rng.randf_range(-95.0, 95.0))
		var a := Land.along(p.x, p.y)
		if a.x > 0.0 and absf(a.y) < Land.BED + 0.6:
			continue
		if Rect2(-67.5, -16.5, 63.5, 33.5).has_point(p) or Rect2(-27.5, -37.8, 22.6, 19.6).has_point(p) or Rect2(-50.5, 19.5, 8.0, 4.5).has_point(p) or trunk_near(p, 0.8):
			continue
		var trod: Color = art.ground._pic.get_pixel(clampi(int((p.x + 100.0) * Land.DOTS), 0, 999), clampi(int((p.y + 100.0) * Land.DOTS), 0, 999))
		if trod.g > 0.45 or trod.r > 0.2:
			continue
		var kd := rng.randi() % 3
		var s := rng.randf_range(0.7, 1.3)
		(xfs[kd] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Land.on(p.x, p.y, -0.06)))
		var g := rng.randf_range(0.7, 1.2)
		(cols[kd] as PackedColorArray).append(Color(g, g * 0.95, g * 0.85))
	for i in 3:
		art.chunks(kinds[i], xfs[i], 20.0, 46.0, 0.0, false, cols[i])

func let_go() -> void:
	art = null
	k = null
	main = null
