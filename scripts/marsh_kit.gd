extends RefCounted
# ---------------------------------------------------------------------------
# What the Causeway's marsh is grown from: its textures, all made in code and
# once a session; the marsh seen from over it, one small picture every plant
# and the water look themselves up in (Ground); the bald cypress, alive and
# dead, drawn at three distances; the reeds, blade by blade.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")

# ---------------------------------------------------------------- textures ----

static var _relief: ImageTexture
static var _ripple: ImageTexture
static var _leaves: ImageTexture

static func _field(sd: int, freq: float, octaves: int, size: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	Build.props(n, {seed = sd, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = freq,
		fractal_type = FastNoiseLite.FRACTAL_FBM, fractal_octaves = octaves})
	return n

# How a rough face leans (rg), crooked cracks in it (b: 0 on one), and soft blotches (a).
static func relief() -> ImageTexture:
	if _relief != null:
		return _relief
	const N := 512
	var lean := _field(6101, 0.03, 5, N).get_seamless_image(N, N)
	lean.convert(Image.FORMAT_RGBA8)
	lean.bump_map_to_normal_map(5.5)
	lean.convert(Image.FORMAT_RGB8)
	var web := FastNoiseLite.new()
	Build.props(web, {seed = 6102, noise_type = FastNoiseLite.TYPE_CELLULAR, cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB,
		cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN, fractal_type = FastNoiseLite.FRACTAL_NONE, frequency = 0.013,
		domain_warp_enabled = true, domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX, domain_warp_amplitude = 26.0,
		domain_warp_frequency = 0.017, domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_PROGRESSIVE, domain_warp_fractal_octaves = 4})
	var w := web.get_seamless_image(N, N)
	w.convert(Image.FORMAT_L8)
	var b := _field(6103, 0.0085, 3, N).get_seamless_image(N, N)
	b.convert(Image.FORMAT_L8)
	var ld := lean.get_data()
	var wd := w.get_data()
	var bd := b.get_data()
	var out := PackedByteArray()
	out.resize(N * N * 4)
	for i in N * N:
		out[i * 4] = ld[i * 3]
		out[i * 4 + 1] = ld[i * 3 + 1]
		out[i * 4 + 2] = wd[i]
		out[i * 4 + 3] = bd[i]
	var im := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, out)
	im.generate_mipmaps()
	_relief = ImageTexture.create_from_image(im)
	return _relief

# The lean of open water: wavelets every way, longer than they are wide.
static func ripple() -> ImageTexture:
	if _ripple != null:
		return _ripple
	const N := 512
	var im := _field(6111, 0.022, 4, N).get_seamless_image(N, N)
	im.convert(Image.FORMAT_RGBA8)
	im.bump_map_to_normal_map(7.0)
	im.convert(Image.FORMAT_RGB8)
	im.generate_mipmaps(true)
	_ripple = ImageTexture.create_from_image(im)
	return _ripple

# The sheet the cypress's leaves and its moss are cut from: four sprays down its
# left half, each a stalk with feathers of needles either side; three beards of
# moss across its right, gathered where they hang from and frayed out below.
const SHEET := 512
const SPRAYS := 4
const BEARDS := 3
static func leaf_sheet() -> ImageTexture:
	if _leaves != null:
		return _leaves
	var rng := RandomNumberGenerator.new()
	rng.seed = 6120
	var buf := PackedByteArray()
	buf.resize(SHEET * SHEET * 4)
	for i in SHEET * SHEET:
		var moss := (i % SHEET) >= SHEET / 2
		buf[i * 4] = 150 if moss else 128
		buf[i * 4 + 1] = 150 if moss else 128
		buf[i * 4 + 2] = 150 if moss else 128
	var half := float(SHEET) * 0.5
	var cell := float(SHEET) / float(SPRAYS)
	for q in SPRAYS:
		var y0 := (float(q) + 0.5) * cell
		var bow := rng.randf_range(-0.16, 0.16)
		var at := func(u: float) -> Vector2:
			return Vector2(4.0 + u * (half - 34.0), y0 + sin(u * 2.6) * bow * cell)
		var last: Vector2 = at.call(0.0)
		for j in range(1, 21):
			var p: Vector2 = at.call(float(j) / 20.0)
			_stroke(buf, last, p, 2.1 - 1.4 * float(j) / 20.0, 84)
			last = p
		for j in 11:
			var u := 0.1 + 0.9 * (float(j) + rng.randf() * 0.8) / 11.0
			var o: Vector2 = at.call(u)
			var side := 1.0 if j % 2 == 0 else -1.0
			var len := cell * (0.26 + 0.26 * sin(PI * clampf(u * 0.8 + 0.16, 0.0, 1.0))) * rng.randf_range(0.65, 1.12)
			var d := Vector2.RIGHT.rotated(side * rng.randf_range(0.5, 1.05))
			var e := o + d * len
			_stroke(buf, o, e, 0.95, 92)
			var m := int(len / 5.2)
			for t in m + 1:
				if rng.randf() < 0.14:
					continue
				var c := o.lerp(e, (float(t) + 0.8) / float(m + 1))
				var fl := rng.randf_range(9.0, 17.0) * (1.0 - 0.3 * float(t) / float(m + 1))
				_feather(buf, c, d.rotated((1.0 if t % 2 == 0 else -1.0) * rng.randf_range(0.35, 1.0)), fl, 105 + rng.randi() % 90)
		for t in 9:
			_feather(buf, last + Vector2(rng.randf_range(-16.0, 2.0), rng.randf_range(-3.0, 3.0)), Vector2.RIGHT.rotated(rng.randf_range(-0.8, 0.8)), rng.randf_range(10.0, 17.0), 120 + rng.randi() % 80)
	for q in BEARDS:
		var w := half / float(BEARDS)
		var cx := half + (float(q) + 0.5) * w
		# (in locks, each a hank of curled strands drawn down to a wisp of its own)
		for l in 7:
			var lx := (float(l) - 3.0) / 3.0 * w * 0.36 + rng.randf_range(-4.0, 4.0)
			var long := float(SHEET) * (0.97 if l == (q * 3 + 1) % 7 or l == (q * 2 + 4) % 7 else rng.randf_range(0.28, 0.85))
			for t in 9:
				var off := rng.randfn(0.0, 0.42) * w * 0.17
				var len := long * rng.randf_range(0.55, 1.0)
				var ph := rng.randf() * TAU
				var amp := rng.randf_range(0.8, 2.4)
				var curl := rng.randf_range(0.05, 0.1)
				var tone := 95 + rng.randi() % 120
				var last := Vector2(cx + lx * 0.4, 3.0)
				var n := int(len / 6.5)
				for j in range(1, n + 1):
					var v := float(j) / float(n)
					var body := sqrt(v) * (1.0 - v) * 2.2
					var p := Vector2(cx + lx * lerpf(0.4, 1.0, smoothstep(0.0, 0.3, v)) + off * body + (sin(ph + v * len * curl) * 1.5 + sin(ph * 1.7 + v * len * 0.23) * 0.5) * amp * (1.0 - 0.6 * v), 3.0 + (len - 3.0) * v)
					p.x = clampf(p.x, cx - w * 0.47, cx + w * 0.47)
					_stroke(buf, last, p, 1.35 - 0.7 * v, tone)
					if j % 3 == 0 and rng.randf() < 0.45:
						_stroke(buf, p, p + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(7.0, 18.0)), 0.6, tone + 25)
					last = p
	var im := Image.create_from_data(SHEET, SHEET, false, Image.FORMAT_RGBA8, buf)
	im.generate_mipmaps()
	_leaves = ImageTexture.create_from_image(im)
	return _leaves

# One feather of needles, a few pixels of them either side of a stalk.
static func _feather(buf: PackedByteArray, o: Vector2, d: Vector2, len: float, v: int) -> void:
	_stroke(buf, o, o + d * len, 0.75, v - 20)
	var n := int(len / 2.4)
	for j in n:
		var u := float(j) / float(n)
		var c := o + d * len * u
		var w := 4.3 * sin(PI * clampf(u * 0.85 + 0.15, 0.0, 1.0))
		_stroke(buf, c, c + d.rotated(1.0) * w, 0.55, v + (j % 3) * 12)
		_stroke(buf, c, c + d.rotated(-1.0) * w, 0.55, v + (j % 2) * 14)

# A line drawn into an RGBA picture, `r` its half width, grey `v`.
static func _stroke(buf: PackedByteArray, a: Vector2, b: Vector2, r: float, v: int) -> void:
	var len := a.distance_to(b)
	var n := maxi(1, int(len / maxf(0.8, r * 0.9)))
	var k := ceili(r)
	for j in n + 1:
		var p := a.lerp(b, float(j) / float(n))
		var ix := int(p.x)
		var iy := int(p.y)
		for y in range(maxi(iy - k, 0), mini(iy + k, SHEET - 1) + 1):
			for x in range(maxi(ix - k, 0), mini(ix + k, SHEET - 1) + 1):
				var al := clampf(r + 0.6 - Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(p), 0.0, 1.0)
				if al <= 0.0:
					continue
				var i := (y * SHEET + x) * 4
				if al * 255.0 > float(buf[i + 3]):
					buf[i + 3] = int(al * 255.0)
				buf[i] = mini(v, 255)
				buf[i + 1] = mini(v, 255)
				buf[i + 2] = mini(v, 255)

# ------------------------------------------------- the marsh from over it ----

# One small picture of the marsh, half a metre to a dot, that the water and
# whatever grows in it look themselves up in (marsh.gdshaderinc): how far the
# nearest thing standing in the water is, how much sky is over the place, how
# shallow it is and how still.
class Ground:
	const DOT := 0.5
	const REACH := 4.0
	var at: Vector2
	var w: int
	var h: int
	var buf := PackedByteArray()

	func _init(lo: Vector2, hi: Vector2) -> void:
		at = lo
		w = int((hi.x - lo.x) / DOT) + 1
		h = int((hi.y - lo.y) / DOT) + 1
		buf.resize(w * h * 4)
		buf.fill(255)                      # (nothing put there yet: `shut` tells it by this)

	func size() -> Vector2:
		return Vector2(float(w), float(h)) * DOT

	# What one place is: how far to the bank or the slab's side, the sky over it, how shallow, how still.
	func put(x: float, z: float, near: float, sky: float, shoal: float, still: float) -> void:
		var ix := int((x - at.x) / DOT)
		var iz := int((z - at.y) / DOT)
		if ix < 0 or iz < 0 or ix >= w or iz >= h:
			return
		var i := (iz * w + ix) * 4
		buf[i] = int(clampf(near / REACH, 0.0, 1.0) * 255.0)
		buf[i + 1] = int(clampf(sky, 0.0, 1.0) * 255.0)
		buf[i + 2] = int(clampf(shoal, 0.0, 1.0) * 254.0)
		buf[i + 3] = int(clampf(still, 0.0, 1.0) * 254.0)

	# The dots nothing was put in, filled from the one before them.
	func shut() -> void:
		for i in range(4, w * h * 4, 4):
			if buf[i + 2] == 255 and buf[i + 3] == 255 and buf[i - 2] != 255:
				buf[i] = buf[i - 4]
				buf[i + 1] = buf[i - 3]
				buf[i + 2] = mini(buf[i - 2], 254)
				buf[i + 3] = mini(buf[i - 1], 253)

	# Something round standing in it, `r` across its middle.
	func post(p: Vector3, r: float) -> void:
		var k := int((r + REACH) / DOT) + 1
		var cx := (p.x - at.x) / DOT
		var cz := (p.z - at.y) / DOT
		for iz in range(maxi(int(cz) - k, 0), mini(int(cz) + k, h - 1) + 1):
			for ix in range(maxi(int(cx) - k, 0), mini(int(cx) + k, w - 1) + 1):
				var d := (Vector2(float(ix) + 0.5 - cx, float(iz) + 0.5 - cz).length() * DOT - r) / REACH
				if d >= 1.0:
					continue
				var i := (iz * w + ix) * 4
				buf[i] = mini(buf[i], int(maxf(d, 0.0) * 255.0))

	# Something square, its frame and its half sizes across the ground.
	func block(xf: Transform3D, hx: float, hz: float) -> void:
		var k := int((Vector2(hx, hz).length() + REACH) / DOT) + 1
		var inv := xf.affine_inverse()
		var cx := int((xf.origin.x - at.x) / DOT)
		var cz := int((xf.origin.z - at.y) / DOT)
		for iz in range(maxi(cz - k, 0), mini(cz + k, h - 1) + 1):
			for ix in range(maxi(cx - k, 0), mini(cx + k, w - 1) + 1):
				var l := inv * Vector3(at.x + (float(ix) + 0.5) * DOT, xf.origin.y, at.y + (float(iz) + 0.5) * DOT)
				var d := Vector2(maxf(absf(l.x) - hx, 0.0), maxf(absf(l.z) - hz, 0.0)).length() / REACH
				if d >= 1.0:
					continue
				var i := (iz * w + ix) * 4
				buf[i] = mini(buf[i], int(d * 255.0))

	# A place the water lies stiller for `r` round it (a reed bed).
	func hush(p: Vector3, r: float, much: float) -> void:
		var k := int(r / DOT) + 1
		var cx := (p.x - at.x) / DOT
		var cz := (p.z - at.y) / DOT
		for iz in range(maxi(int(cz) - k, 0), mini(int(cz) + k, h - 1) + 1):
			for ix in range(maxi(int(cx) - k, 0), mini(int(cx) + k, w - 1) + 1):
				var d := Vector2(float(ix) + 0.5 - cx, float(iz) + 0.5 - cz).length() * DOT / r
				if d < 1.0:
					var i := (iz * w + ix) * 4 + 3
					buf[i] = maxi(buf[i], int(much * (1.0 - d * d) * 255.0))

	func texture() -> ImageTexture:
		return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, buf))

# ---------------------------------------------------------------- cypress ----

class Arr:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func add(p: Vector3, nm: Vector3, uv: Vector2, col: Color, uv2 := Vector2.ZERO) -> void:
		v.append(p)
		n.append(nm)
		t.append(uv)
		u.append(uv2)
		c.append(col)

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = t
		a[Mesh.ARRAY_TEX_UV2] = u
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		return a

# A tapering limb along a line of points, a radius at each.
static func limb(o: Arr, pts: PackedVector3Array, rad: PackedFloat32Array, sides: int, bare := 0.0) -> void:
	var m := pts.size()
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
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var nm := x * cos(a) + y * sin(a)
			o.add(pts[q] + nm * rad[q], nm, Vector2(a * rad[0], run), Color.WHITE, Vector2(bare, 0.0))
	var w := sides + 1
	for q in m - 1:
		for s in sides:
			var a := k + q * w + s
			o.i.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))

# A clump of dead bracken, a metre or so across: fronds thrown up and over from
# one foot, cut from the cypress's own sheet.
static func bracken(sd: int, far: bool, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var o := Arr.new()
	var turn := rng.randf() * TAU
	for b in 14:
		turn += 2.399 + rng.randf_range(-0.3, 0.3)
		var core := b > 8                                   # (the middle of it: short ones, near upright, down to the ground)
		var len := rng.randf_range(0.4, 0.65) if core else rng.randf_range(0.7, 1.15)
		var up := rng.randf_range(1.5, 2.1) if core else rng.randf_range(0.75, 1.15)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var side := Vector3(-out.z, rng.randf_range(-0.35, 0.35), out.x).normalized()
		var spray := rng.randi() % SPRAYS
		var hue := rng.randf()
		if far and b % 2 == 1:
			continue
		var wide := len * (0.6 if core else 0.46 if far else 0.36)
		var col := Color(0.52, 0.375, 0.27).lerp(Color(0.43, 0.385, 0.285), hue) * (0.8 if core else 1.0)
		var v0 := float(spray) / float(SPRAYS) + 0.004
		var v1 := float(spray + 1) / float(SPRAYS) - 0.004
		var k := o.v.size()
		var rows := 2 if far else 4
		for q in rows:
			var u := float(q) / float(rows - 1)
			var c := out * len * u * (0.55 + 0.4 * u) * (0.6 if core else 1.0) + Vector3(0.0, len * up * (u - 0.72 * u * u) - (0.16 if core else 0.04), 0.0)
			col.a = 0.05 + 0.3 * u
			var tu := lerpf(0.1 if core else 0.035, 0.496, u)     # (the bare foot of the spray left out)
			o.add(c - side * wide * 0.5, (Vector3.UP + out * u * 0.6).normalized(), Vector2(tu, v0), col)
			o.add(c + side * wide * 0.5, (Vector3.UP + out * u * 0.6).normalized(), Vector2(tu, v1), col)
		for q in rows - 1:
			var a := k + q * 2
			o.i.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	am.surface_set_material(0, mat)
	return am

# A branch torn off one, a metre of it up y (the typhoon floats them).
static func branch(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var o := Arr.new()
	var bend := rng.randf_range(0.05, 0.12)
	var at := func(u: float) -> Vector3:
		return Vector3(sin(u * 3.0) * bend, u - 0.5, cos(u * 4.1) * bend * 0.3)
	limb(o, PackedVector3Array([at.call(0.0), at.call(0.25), at.call(0.5), at.call(0.75), at.call(1.0)]), PackedFloat32Array([0.07, 0.058, 0.046, 0.032, 0.012]), 7)
	for j in 4:
		var u := 0.3 + 0.17 * float(j) + rng.randf_range(-0.04, 0.04)
		var c: Vector3 = at.call(u)
		var d := Vector3((1.0 if j % 2 == 0 else -1.0) * rng.randf_range(0.6, 1.0), rng.randf_range(0.25, 0.5), rng.randf_range(-0.15, 0.2))
		var len := rng.randf_range(0.18, 0.45) * (1.15 - u * 0.5)
		limb(o, PackedVector3Array([c, c + d * len * 0.55, c + d * len + Vector3(0.0, 0.1 * len, 0.0)]), PackedFloat32Array([0.028, 0.017, 0.005]), 5)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	return am

# What a cypress is, before it is drawn at any distance: its bole, its limbs, the
# sprays on them, the moss under them. `h` its height; `leafy` alive, `broken`
# its top gone.
static func cypress_plan(sd: int, h: float, leafy: bool, broken := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var top := h * (rng.randf_range(0.5, 0.72) if broken else 0.93)
	var la := rng.randf() * TAU
	var plan := {"h": h, "top": top, "lean": Vector3(cos(la), 0.0, sin(la)) * h * rng.randf_range(0.015, 0.06),
		"w1": rng.randf() * TAU, "w2": rng.randf() * TAU, "wa": h * rng.randf_range(0.006, 0.014),
		"r0": h * rng.randf_range(0.024, 0.028), "lobes": rng.randi_range(6, 8), "ph": rng.randf() * TAU, "broken": broken}
	var limbs: Array = []        # [points, radius at its root, height share, whether it forks]
	var sprays: Array = []       # [where, which way, up, length, width, spray, how high]
	var moss: Array = []         # [where, length, width, turn, beard]
	var n := rng.randi_range(4, 6) if broken else rng.randi_range(10, 14)
	var turn := rng.randf() * TAU
	for b in n:
		var u := lerpf(0.4 if not broken else 0.35, 0.98, (float(b) + rng.randf() * 0.8) / float(n))
		var y := top * u
		turn += 2.399 + rng.randf_range(-0.5, 0.5)
		var len := h * rng.randf_range(0.15, 0.31) * lerpf(0.62, 1.16, smoothstep(0.42, 0.8, u)) * (1.0 - 0.3 * smoothstep(0.86, 1.0, u))
		if broken:
			len *= rng.randf_range(0.3, 0.8)
		var d := Vector3(cos(turn), rng.randf_range(0.1, 0.45) + 0.35 * smoothstep(0.7, 1.0, u), sin(turn)).normalized()
		var r := bole_r(plan, y) * rng.randf_range(0.34, 0.5)
		var pts := PackedVector3Array([bole_at(plan, y)])
		var q := pts[0]
		for j in 5:
			q += d * (len / 5.0)
			d = (d + Vector3(rng.randf_range(-0.2, 0.2), -0.12 - 0.05 * float(j) * (0.4 if leafy else 0.0), rng.randf_range(-0.2, 0.2))).normalized()
			pts.append(q)
		limbs.append([pts, r, u])
		var subs := rng.randi_range(4, 6) if not broken else 1
		for j in subs:
			var f := lerpf(0.3, 0.98, (float(j) + rng.randf() * 0.7) / float(subs))
			var at := _along(pts, f)
			var way := (_along(pts, minf(f + 0.1, 1.0)) - _along(pts, maxf(f - 0.1, 0.0))).normalized()
			var side := 1.0 if j % 2 == 0 else -1.0
			var sdw := (way * 0.75 + way.cross(Vector3.UP).normalized() * side * rng.randf_range(0.6, 1.1) + Vector3(0.0, rng.randf_range(-0.1, 0.3), 0.0)).normalized()
			var sl := len * rng.randf_range(0.24, 0.42)
			var mid := at + sdw * sl * 0.55
			var end := at + sdw * sl + Vector3(0.0, -0.12 * sl, 0.0)
			limbs.append([PackedVector3Array([at, mid, end]), r * 0.4, u])
			if leafy:
				for c in rng.randi_range(4, 6):
					var g := lerpf(0.2, 1.0, (float(c) + rng.randf()) / 5.5)
					var o := at.lerp(mid, g * 2.0) if g < 0.5 else mid.lerp(end, g * 2.0 - 1.0)
					var yaw := rng.randf_range(-1.1, 1.1)
					sprays.append([o, (sdw.rotated(Vector3.UP, yaw) + Vector3(0.0, rng.randf_range(-0.35, 0.3), 0.0)).normalized(),
						rng.randf_range(-0.9, 0.9), rng.randf_range(1.15, 2.0) * (0.75 + 0.02 * h), rng.randf_range(0.6, 0.95), rng.randi() % SPRAYS, rng.randf()])
			if rng.randf() < (0.8 if leafy else 0.5):
				moss.append([mid, rng.randf()])
			if rng.randf() < 0.4:
				moss.append([end, rng.randf()])
		for j in range(1, 6):
			if rng.randf() < (0.8 if leafy else 0.6):
				moss.append([pts[j].lerp(pts[j - 1], rng.randf()), rng.randf()])
		if leafy:
			for c in 5:
				sprays.append([pts[5].lerp(pts[4], rng.randf()), (d.rotated(Vector3.UP, rng.randf_range(-1.3, 1.3)) + Vector3(0.0, rng.randf_range(-0.3, 0.35), 0.0)).normalized(),
					rng.randf_range(-0.9, 0.9), rng.randf_range(1.2, 2.1) * (0.75 + 0.02 * h), rng.randf_range(0.6, 0.95), rng.randi() % SPRAYS, rng.randf()])
	if leafy and not broken:
		# the crown: short limbs off its head, spread flat
		for c in 5:
			turn += 2.399
			var o := bole_at(plan, top)
			var d := Vector3(cos(turn), rng.randf_range(0.2, 0.7), sin(turn)).normalized()
			var e := o + d * h * rng.randf_range(0.05, 0.1)
			limbs.append([PackedVector3Array([o - Vector3(0.0, 0.3, 0.0), o.lerp(e, 0.5), e]), bole_r(plan, top) * 0.7, 1.0])
			for j in 5:
				sprays.append([o.lerp(e, rng.randf_range(0.4, 1.0)), (d.rotated(Vector3.UP, rng.randf_range(-1.4, 1.4)) + Vector3(0.0, rng.randf_range(-0.3, 0.4), 0.0)).normalized(),
					rng.randf_range(-0.9, 0.9), rng.randf_range(1.0, 1.8) * (0.75 + 0.02 * h), rng.randf_range(0.6, 0.95), rng.randi() % SPRAYS, rng.randf()])
	# (never down past head height over the deck: a curtain of it there would hide a man)
	var hung: Array = []
	for e: Array in moss:
		var at: Vector3 = e[0]
		var room := at.y - 5.4
		if room > 0.7:
			hung.append([at, minf(rng.randf_range(0.9, 3.4) * (0.6 + 0.8 * float(e[1])), room), rng.randf_range(0.34, 0.62), rng.randf() * PI, rng.randi() % BEARDS])
	plan["limbs"] = limbs
	plan["sprays"] = sprays
	plan["moss"] = hung
	return plan

static func _along(pts: PackedVector3Array, f: float) -> Vector3:
	var x := clampf(f, 0.0, 1.0) * float(pts.size() - 1)
	var i := mini(int(x), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], x - float(i))

# The bole's middle and how thick it is at a height.
static func bole_at(p: Dictionary, y: float) -> Vector3:
	var u := y / float(p["h"])
	var a := float(p["wa"]) * smoothstep(0.02, 0.25, u)
	return Vector3(0.0, y, 0.0) + (p["lean"] as Vector3) * u * u + Vector3(sin(float(p["w1"]) + u * 7.1), 0.0, sin(float(p["w2"]) + u * 5.7)) * a

static func bole_r(p: Dictionary, y: float) -> float:
	var u := clampf(y / (float(p["h"]) * 0.95), 0.0, 1.0)
	return float(p["r0"]) * (1.0 - 0.8 * pow(u, 0.8))

# Draw it: `far` 0 up close, 1 across the marsh, 2 on the mountains.
static func cypress(p: Dictionary, far: int, bark: Material, leaf: Material) -> ArrayMesh:
	var h: float = p["h"]
	var top: float = p["top"]
	var o := Arr.new()
	var sides: int = [18, 10, 5][far]
	var ys: Array[float] = []
	if far == 0:
		ys = [-0.7, -0.2, 0.15, 0.5, 0.85, 1.25, 1.7, 2.3, 3.0, 4.0]
	elif far == 1:
		ys = [-0.6, 0.2, 0.9, 1.8, 3.2]
	else:
		ys = [-1.5, 1.2]
	var y := ys[ys.size() - 1]
	var gap: float = [1.5, 3.0, 7.0][far]
	while y + gap * 1.3 < top:
		y += gap
		ys.append(y)
	ys.append(top)
	var lobes := float(p["lobes"])
	var ph: float = p["ph"]
	var k := o.v.size()
	for q in ys.size():
		var yy := ys[q]
		var c := bole_at(p, yy)
		var foot := maxf(yy, 0.0)
		var r := bole_r(p, yy) * (1.0 + 1.15 * exp(-foot / (h * 0.05)))
		var cut := 0.44 * exp(-foot / (h * 0.1))
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var lobe := cos(lobes * a + ph + foot * 0.12)
			var rr := r * (1.0 + cut * (0.5 * lobe + 0.22 * cos(a * 3.0 + ph * 2.0)) + 0.045 * sin(a * 5.0 + yy * 0.9))
			var nm := Vector3(cos(a), 0.0, sin(a))
			var tw := Vector3(-sin(a), 0.0, cos(a))
			nm = (nm + tw * cut * 0.5 * lobes * sin(lobes * a + ph + foot * 0.12) * 0.55 + Vector3(0.0, 0.32 * exp(-foot / (h * 0.055)), 0.0)).normalized()
			o.add(c + Vector3(cos(a) * rr, 0.0, sin(a) * rr), nm, Vector2(a * float(p["r0"]) * 1.35, yy), Color(1.0, 1.0, 1.0, 0.72 + 0.28 * clampf(0.5 + 0.5 * lobe + foot * 0.15, 0.0, 1.0)), Vector2(0.0, 0.0))
	var w := sides + 1
	for q in ys.size() - 1:
		for s in sides:
			var a := k + q * w + s
			o.i.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	if bool(p["broken"]) and far < 2:
		# its head snapped off: splinters round the break
		var c := bole_at(p, top)
		var r := bole_r(p, top)
		for s in 7:
			var a := TAU * float(s) / 7.0 + ph
			var d := Vector3(cos(a), 0.0, sin(a))
			var up := 0.35 + 0.9 * absf(sin(a * 2.3 + ph))
			limb(o, PackedVector3Array([c + d * r * 0.7 - Vector3(0.0, 0.3, 0.0), c + d * r * 0.6 + Vector3(0.0, up * 0.5, 0.0), c + d * r * 0.45 + Vector3(0.0, up, 0.0)]), PackedFloat32Array([r * 0.4, r * 0.25, 0.012]), 4, 0.9)
	var i := 0
	for l: Array in p["limbs"]:
		var pts: PackedVector3Array = l[0]
		var r: float = l[1]
		i += 1
		if far == 2 and pts.size() < 5:
			continue
		if far == 1 and pts.size() < 5 and i % 2 == 0:
			continue
		if far > 0 and pts.size() > 3:
			pts = PackedVector3Array([pts[0], pts[2], pts[5]]) if pts.size() > 5 else pts
		var rad := PackedFloat32Array()
		for q in pts.size():
			rad.append(lerpf(r, 0.018, pow(float(q) / float(pts.size() - 1), 0.75)))
		limb(o, pts, rad, [6, 4, 3][far] if pts.size() > 3 or far > 0 else 4, 0.35 if bool(p["broken"]) else 0.0)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	am.surface_set_material(0, bark)
	var f := Arr.new()
	var crown := Vector3(0.0, top * 0.72, 0.0)
	i = 0
	for e: Array in p["sprays"]:
		i += 1
		if (far == 1 and i % 5 > 2) or (far == 2 and i % 7 > 1):
			continue
		var big: float = [1.0, 1.35, 2.2][far]
		var at: Vector3 = e[0]
		var d: Vector3 = e[1]
		var len := float(e[3]) * big
		var wide := float(e[4]) * len * 0.62
		var side := d.cross(Vector3.UP).normalized()
		side = side.rotated(d, float(e[2]))
		var nm := ((at - crown).normalized() + Vector3(0.0, 0.7, 0.0)).normalized()
		var hue := float(e[6])
		var col := Color(0.44, 0.35, 0.265).lerp(Color(0.335, 0.345, 0.29), hue)
		var v0 := float(e[5]) / float(SPRAYS) + 0.004
		var v1 := (float(e[5]) + 1.0) / float(SPRAYS) - 0.004
		var kk := f.v.size()
		var rows := 3 if far == 0 else 2
		for q in rows:
			var u := float(q) / float(rows - 1)
			var c := at + d * len * u + Vector3(0.0, -0.3 * len * u * u, 0.0)
			col.a = 0.12 + 0.5 * u
			f.add(c - side * wide * 0.5, nm, Vector2(0.004 + u * 0.492, v0), col)
			f.add(c + side * wide * 0.5, nm, Vector2(0.004 + u * 0.492, v1), col)
		for q in rows - 1:
			var a := kk + q * 2
			f.i.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	i = 0
	for e: Array in p["moss"]:
		i += 1
		if (far == 1 and i % 3 > 0) or far == 2:          # (far off it read as blobs)
			continue
		var at: Vector3 = e[0]
		var len: float = e[1]
		var wide: float = (0.1 + 0.13 * len) * (0.6 + 0.8 * float(e[2])) * (1.0 if far == 0 else 1.15)   # (drawn long and thin: as wide as it was long it hung there like a bat)
		var u0 := 0.5 + (float(e[4]) + 0.03) / float(BEARDS) * 0.5
		var u1 := 0.5 + (float(e[4]) + 0.97) / float(BEARDS) * 0.5
		var rows := 4 if far == 0 else 2
		for cross in (2 if far == 0 and len > 1.3 else 1):
			var a0 := float(e[3]) + PI * 0.5 * float(cross)
			var d := Vector3(cos(a0), 0.0, sin(a0))
			var kk := f.v.size()
			for q in rows:
				var v := float(q) / float(rows - 1)
				var c := at + Vector3(sin(a0 * 3.0) * 0.09 * len * v * v, 0.04 - len * v, cos(a0 * 3.0) * 0.09 * len * v * v)
				var col := Color(0.37, 0.385, 0.365, v * v * len * 0.55)
				var nm := Vector3(d.z * 0.3, 1.0, -d.x * 0.3).normalized()     # (lit all alike, whichever way it is turned)
				f.add(c - d * wide * 0.5, nm, Vector2(u0, v), col)
				f.add(c + d * wide * 0.5, nm, Vector2(u1, v), col)
			for q in rows - 1:
				var a := kk + q * 2
				f.i.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	if not f.i.is_empty():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f.arrays())
		am.surface_set_material(1, leaf)
	return am

# ------------------------------------------------------------------ reeds ----

# A clump: `n` blades up to `h` tall out of a patch `wide` across, arching out
# from its middle; `heads` cattails standing over them. `far`: fewer and broader.
static func clump(sd: int, n: int, h: float, wide: float, heads: int, far: bool, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var o := Arr.new()
	for b in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * wide
		var foot := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var out := (Vector3(cos(a), 0.0, sin(a)) * (r / wide) + Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.7, 0.7))).normalized()
		var tall := h * rng.randf_range(0.5, 1.0) * (1.0 - 0.25 * r / wide)
		var arch := rng.randf_range(0.06, 0.34) * tall
		var broke := rng.randf() < 0.1
		var w := rng.randf_range(0.008, 0.019) * (h / 1.7)
		if far:
			if b % 3 != 0:
				continue
			w *= 2.3
		var yaw := rng.randf() * PI
		var side := Vector3(cos(yaw), 0.0, sin(yaw))
		var nm := side.cross(Vector3.UP)
		var k := o.v.size()
		var rows := 2 if far else 4
		for q in rows:
			var u := float(q) / float(rows)
			var bow := pow(u, 2.2)
			var p := foot + out * arch * bow + Vector3.UP * tall * (u - 0.1 * bow)
			if broke and u > 0.6:
				p = foot + out * (arch + tall * (u - 0.6) * 0.9) + Vector3.UP * tall * (0.6 - (u - 0.6) * 0.5)
			var ww := w * (1.0 - 0.5 * u * u)
			o.add(p - side * ww, nm, Vector2(0.0, u), Color.WHITE, Vector2(0.0, float(b % 7) / 7.0))
			o.add(p + side * ww, nm, Vector2(1.0, u), Color.WHITE, Vector2(0.0, float(b % 7) / 7.0))
		var tip := foot + out * arch + Vector3.UP * tall * 0.9
		if broke:
			tip = foot + out * (arch + tall * 0.36) + Vector3.UP * tall * 0.38
		o.add(tip, nm, Vector2(0.5, 1.0), Color.WHITE, Vector2(0.0, float(b % 7) / 7.0))
		for q in rows - 1:
			var j := k + q * 2
			o.i.append_array(PackedInt32Array([j, j + 1, j + 2, j + 1, j + 3, j + 2]))
		var e := k + (rows - 1) * 2
		o.i.append_array(PackedInt32Array([e, e + 1, e + 2]))
	for b in heads:
		var a := rng.randf() * TAU
		var r := rng.randf() * wide * 0.7
		var foot := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var tall := h * rng.randf_range(0.9, 1.18)
		var lean := Vector3(rng.randf_range(-0.14, 0.14), 0.0, rng.randf_range(-0.14, 0.14)) * tall
		var hl := rng.randf_range(0.14, 0.23)
		# [height, radius, whether it is the head]
		var prof := [[0.0, 0.007, 0.0], [tall - hl, 0.005, 0.0], [tall - hl, 0.008, 1.0], [tall - hl * 0.92, 0.0165, 1.0], [tall - hl * 0.08, 0.0155, 1.0], [tall, 0.006, 1.0], [tall + 0.13, 0.002, 0.0]]
		var sides := 3 if far else 6
		var k := o.v.size()
		for e: Array in prof:
			var u := float(e[0]) / (tall + 0.13)
			for s in sides + 1:
				var t := TAU * float(s) / float(sides)
				var nm := Vector3(cos(t), 0.0, sin(t))
				o.add(foot + lean * u * u + Vector3.UP * float(e[0]) + nm * float(e[1]) * (1.8 if far else 1.0), nm, Vector2(0.5, u * 0.85), Color.WHITE, Vector2(e[2], 0.5))
		var w := sides + 1
		for q in prof.size() - 1:
			for s in sides:
				var j := k + q * w + s
				o.i.append_array(PackedInt32Array([j, j + 1, j + w, j + 1, j + w + 1, j + w]))
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o.arrays())
	am.surface_set_material(0, mat)
	return am

# Lay the same thing in many places, a draw a length of the marsh (`cell`): near
# to `near_to` the full one, past it `far` (null: nothing).
static func lay(parent: Node3D, full: Mesh, far: Mesh, xfs: Array, cols: PackedColorArray, cell: float, near_to: float, shadow := false, end := 0.0) -> void:
	var cells := {}
	for j in xfs.size():
		var p: Vector3 = (xfs[j] as Transform3D).origin
		var key := Vector2i(floori(p.x / cell), floori(p.z / cell))
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(j)
	for key: Vector2i in cells:
		var ix: PackedInt32Array = cells[key]
		for e in 2:
			var mesh := full if e == 0 else far
			if mesh == null:
				continue
			var mm := MultiMesh.new()
			Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, use_colors = not cols.is_empty(), mesh = mesh, instance_count = ix.size()})
			for q in ix.size():
				mm.set_instance_transform(q, xfs[ix[q]])
				if not cols.is_empty():
					mm.set_instance_color(q, cols[ix[q]])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and e == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if e == 0:
				mi.visibility_range_end = near_to
			else:
				mi.visibility_range_begin = near_to
				mi.visibility_range_end = end
			parent.add_child(mi)
