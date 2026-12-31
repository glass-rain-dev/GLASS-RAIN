extends RefCounted
# ---------------------------------------------------------------------------
# The Stronghold's hill (fort_art.gd makes it): how high the ground stands
# (`height`, which main.gd reads for everything set down on it), what it is
# under foot (`_plan`, a picture of the whole map painted with soft dabs), the
# grass, the rocks, the wood, and the mountains and mist round it all.
#
# The castle crowns the hill. Everything inside BERM stands at 0; round it runs
# a dry ditch, its outer bank level with the castle's ground, and from there the
# hill falls away: south down a spur to CAMP, a terrace the Redoubt has its
# lorries on, east, west and north to the valleys (VALE). The road comes up the
# spur and parts round the ravelin; the east branch goes over the ditch on a
# bank of earth the Redoubt pushed into it this morning (FORK).
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Kit = preload("res://scripts/fort_kit.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const BERM := 103.5
const SOLID := Rect2(-166.0, -110.0, 332.0, 296.0)      # (x, z) what is stood on; the map is walled at its edge
const VALE := -28.0            # the valleys' floor, a few metres either way, eased out over -32
const CAMP := Rect2(-56.0, 136.0, 100.0, 36.0)
const CAMP_Y := -7.5
const RAMP := 19.5             # the spur's fall from the ditch's bank to the camp, near straight: the road's grade
const FLATS := [[Vector2(-151.0, 170.0), 9.0, -23.4], [Vector2(153.0, 166.0), 9.0, -25.2]]   # the pod's grounds in the valleys: where, how far round, at what height
const PODS := [Vector2(-43.0, 169.0), Vector2(-151.0, 170.0), Vector2(153.0, 166.0), Vector2(-5.0, 162.0)]     # (main.gd POD_SITES and POD_ARRIVE)
const FORK := 19.5             # the branch of the road that is banked across the ditch
const ROAD := [Vector2(0, 176), Vector2(0, 158), Vector2(0, 141), Vector2(7, 134), Vector2(16, 126), Vector2(19.5, 118), Vector2(19.5, 109), Vector2(15, 103), Vector2(6, 98), Vector2(0, 94)]
const PINE_H := [15.0, 19.0, 24.0]
static var _nz: FastNoiseLite  # the swells
static var _gz: FastNoiseLite  # the gullies and spurs down the hill's sides
static var _vz: FastNoiseLite  # the valleys' floor, and the foothills
static var _pz: FastNoiseLite  # the mountains

var art: RefCounted
var k: Kit
var main: Node3D
var _ground: ShaderMaterial

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	main = art.main

# How far (x, z) is out past the berm: 0 on the castle's own ground.
static func out_past(x: float, z: float) -> float:
	var dx := maxf(absf(x) - BERM, 0.0)
	var dz := maxf(absf(z) - BERM, 0.0)
	var d := sqrt(dx * dx + dz * dz)
	# (and round the corner bastions, which stand out past the berm: the ditch follows them, never under them)
	return minf(d, maxf(absf(absf(x) - 97.0) + absf(absf(z) - 97.0) - 19.0, 0.0) * 0.7071)

static func height(x: float, z: float) -> float:
	var d := out_past(x, z)
	if d <= 0.0:
		return 0.0
	if _nz == null:
		_nz = FastNoiseLite.new()
		Build.props(_nz, {seed = 1709, frequency = 0.009, fractal_octaves = 4})
		_gz = FastNoiseLite.new()
		Build.props(_gz, {seed = 2203, frequency = 1.0, fractal_octaves = 3})
		_vz = FastNoiseLite.new()
		Build.props(_vz, {seed = 3317, frequency = 0.006, fractal_octaves = 2})
	var q := Vector2(x, z)
	var a := atan2(z, x)
	# the ditch: 2.2 m deep, its sides under 30 degrees, its outer bank at 0; and the bank across it
	var h := -2.2 * smoothstep(1.0, 5.5, d) * (1.0 - smoothstep(8.5, 13.0, d))
	if z > 100.0:
		h *= smoothstep(2.6, 6.8, absf(x - FORK))
	# how low the hill goes here and how it gets there: down the spur to the camp
	# and on past it; elsewhere to the valleys over 65 m (part straight, part eased)
	var spur := (1.0 - smoothstep(50.0, 105.0, absf(x + 6.0))) * smoothstep(90.0, 112.0, z)
	var vale := VALE + _vz.get_noise_2d(x, z) * 3.0
	var low := lerpf(vale, CAMP_Y - 22.0 * smoothstep(CAMP.end.y + 4.0, 270.0, z), spur)
	var ramp := clampf((d - 13.0) / RAMP, 0.0, 1.0)
	ramp = ramp * 0.75 + ramp * ramp * (3.0 - 2.0 * ramp) * 0.25
	var t := clampf((d - 13.0) / 65.0, 0.0, 1.0)
	var fall := lerpf(t * 0.45 + t * t * (3.0 - 2.0 * t) * 0.55, ramp, spur)
	h += low * fall
	# the ground's own lie: broad swells, gullies and spurs down the hill's sides;
	# none on the ditch's bank, less on the spur, and the road graded smooth down it
	var side := 4.0 * fall * (1.0 - fall)
	var gully := _gz.get_noise_3d(cos(a) * 4.5, sin(a) * 4.5, d * 0.012)
	var relief := _nz.get_noise_2d(x, z) * 5.0 + gully * 3.0 * side + _nz.get_noise_2d(x * 5.1 + 41.0, z * 5.1) * 0.5
	relief *= smoothstep(15.0, 42.0, d) * lerpf(1.0, 0.45, spur)
	var wide := lerpf(24.0, 6.0, smoothstep(132.0, 148.0, z))
	relief *= 1.0 - (1.0 - smoothstep(wide, wide + 8.0, absf(x))) * smoothstep(98.0, 106.0, z)
	h += relief
	# past the edge of the map the valleys go on down, and past them the foothills climb to the mountains' feet
	var outside := Vector2(maxf(maxf(SOLID.position.x - x, x - SOLID.end.x), 0.0), maxf(maxf(SOLID.position.y - z, z - SOLID.end.y), 0.0)).length()
	var deep := smoothstep(0.0, 50.0, outside)
	h -= 16.0 * deep * fall
	h += 72.0 * smoothstep(210.0, 330.0, q.length()) * (0.6 + 0.4 * _vz.get_noise_2d(cos(a) * 160.0, sin(a) * 160.0))
	# (the deepest hollows eased out over -32 where a man can go)
	var floor_y := -32.0 - 16.0 * deep
	if h < floor_y:
		h = floor_y - 3.0 * (1.0 - exp((h - floor_y) / 3.0))
	# the camp's terrace and the pod's grounds, level
	var cdx := maxf(maxf(CAMP.position.x - x, x - CAMP.end.x), 0.0)
	var cdz := maxf((CAMP.position.y - z) * 4.5, maxf(z - CAMP.end.y, 0.0))
	h = lerpf(CAMP_Y, h, smoothstep(0.0, 9.0, sqrt(cdx * cdx + cdz * cdz)))
	for f: Array in FLATS:
		h = lerpf(float(f[2]), h, smoothstep(float(f[1]), float(f[1]) + 11.0, q.distance_to(f[0])))
	return h

static func on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + up, z)

# The ground, and the mountains on it: ridged peaks all round but where the sun
# comes up, a pass the first light runs in through.
const SUNWARD := 0.665         # (which way that is: fort_art.gd `air`)
static func peak(q: Vector2) -> float:
	if _pz == null:
		_pz = FastNoiseLite.new()
		Build.props(_pz, {seed = 911, frequency = 0.0031, fractal_type = FastNoiseLite.FRACTAL_RIDGED, fractal_octaves = 5, fractal_gain = 0.46})
	var r := q.length()
	var h := height(q.x, q.y)
	var rise := smoothstep(292.0, 620.0, r)
	if rise <= 0.0:
		return h
	var pass_ := 1.0 - 0.80 * exp(-pow(wrapf(atan2(q.y, q.x) - SUNWARD, -PI, PI) / 0.33, 2.0))
	var n := 0.5 + 0.5 * _pz.get_noise_2d(q.x, q.y)
	var bulk := 0.5 + 0.5 * _vz.get_noise_2d(q.x * 0.32 + 300.0, q.y * 0.32)
	return h + rise * pass_ * (40.0 + 330.0 * n * (0.35 + 0.9 * bulk))

func build() -> void:
	_plan()
	_sheet()
	_peaks()
	_rocks()
	_wood()
	_mist()
	_smoke()

func _shaded(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	art.dress(m)
	return m

# ---- what the ground is ----

const PLAN := Rect2(-176.0, -120.0, 352.0, 312.0)
const DOTS := 2.0              # of the picture, to a metre
const EARTH := Color(1.0, 0.0, 0.0)
const SETTS := Color(0.0, 1.0, 0.0)
const GRAVEL := Color(0.0, 0.0, 1.0)
const TURF := Color(0.0, 0.0, 0.0)
var _pic: Image
var _burn: Image
static var _dabs: Array[Image] = []

# Soft round dabs with torn edges, white, in alpha.
static func dabs() -> Array[Image]:
	if not _dabs.is_empty():
		return _dabs
	var nz := FastNoiseLite.new()
	Build.props(nz, {seed = 77, frequency = 0.075, fractal_octaves = 3})
	const N := 48
	for e in 4:
		var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var p := Vector2(float(x) + 0.5, float(y) + 0.5) / float(N) * 2.0 - Vector2.ONE
				var r := p.length() + nz.get_noise_2d(float(x + e * 100), float(y)) * 0.42
				im.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0 - smoothstep(0.45, 0.92, r)))
		_dabs.append(im)
	return _dabs

# One dab of `c` at (x, z), `r` metres round, `much` of it.
func dab(c: Color, x: float, z: float, r: float, much := 1.0, on_burn := false) -> void:
	var im := _burn if on_burn else _pic
	var px := maxi(3, int(r * 2.0 * DOTS))
	var d := dabs()[posmod(int(x * 3.7 + z * 5.3), 4)].duplicate() as Image
	d.resize(px, px, Image.INTERPOLATE_BILINEAR)
	d.adjust_bcs(0.0, 1.0, 1.0)
	var t := Image.create(px, px, false, Image.FORMAT_RGBA8)
	t.fill(Color(c.r, c.g, c.b, much))
	# (the dab's own alpha, taken as the mask of a flat sheet of the colour)
	im.blend_rect_mask(t, d, Rect2i(0, 0, px, px), Vector2i(int((x - PLAN.position.x) * DOTS) - px / 2, int((z - PLAN.position.y) * DOTS) - px / 2))

func trail(c: Color, pts: Array, r: float, much := 1.0, wander := 0.0, on_burn := false) -> void:
	var rng: RandomNumberGenerator = art.dice(90, r + (pts[0] as Vector2).x)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / (r * 0.45)))
		for q in n:
			var p := a.lerp(b, float(q) / float(n))
			dab(c, p.x + rng.randf_range(-wander, wander), p.y + rng.randf_range(-wander, wander), r * rng.randf_range(0.85, 1.2), much, on_burn)

func field(c: Color, r: Rect2, step: float, size: float, much: float, share := 1.0) -> void:
	var rng: RandomNumberGenerator = art.dice(91, r.position.x + r.position.y * 3.0)
	var z := r.position.y
	while z < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			if rng.randf() < share:
				dab(c, x + rng.randf_range(0.0, step), z + rng.randf_range(0.0, step), size * rng.randf_range(0.6, 1.3), much)
			x += step
		z += step

func _plan() -> void:
	var w := int(PLAN.size.x * DOTS)
	var h := int(PLAN.size.y * DOTS)
	_pic = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_pic.fill(Color(0.0, 0.0, 0.0, 1.0))
	_burn = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_burn.fill(Color(0.0, 0.0, 0.0, 1.0))
	# the yards: paved once, half of it gone back to earth and grass
	field(EARTH, Rect2(-88, 70, 176, 19), 5.0, 5.0, 0.8, 0.9)
	field(SETTS, Rect2(-84, 72, 168, 16), 7.0, 4.6, 0.95, 0.62)
	field(SETTS, Rect2(-64, 43, 128, 23), 5.0, 4.4, 0.95, 0.85)
	field(EARTH, Rect2(-64, 43, 128, 23), 8.0, 3.4, 0.75, 0.55)
	for sd: float in [-1.0, 1.0]:
		field(EARTH, Rect2(sd * 79.0 - 9.0, 42, 18, 30), 6.0, 4.0, 0.7, 0.6)
	# the road up from the camp, and both ways round the ravelin
	for sd: float in [-1.0, 1.0]:
		var way: Array = []
		for p: Vector2 in ROAD:
			way.append(Vector2(p.x * sd, p.y))
		trail(EARTH, way, 5.4, 0.8, 0.8)
		trail(SETTS, way, 2.7, 0.9, 0.3)
		trail(EARTH, way, 1.5, 0.5, 1.3)
	trail(SETTS, [Vector2(0, 95), Vector2(0, 70), Vector2(0, 44)], 3.3, 0.95, 0.2)
	for sd: float in [-1.0, 1.0]:
		trail(EARTH, [Vector2(sd * 32.0, 104), Vector2(sd * 32.0, 86), Vector2(sd * 30.0, 76), Vector2(sd * 28.0, 60)], 3.0, 0.85, 0.8)
	# the camp, churned to mud by what has been driven over it since it got light
	field(EARTH, Rect2(-50, 140, 88, 30), 6.0, 5.6, 0.72, 0.85)
	trail(EARTH, [Vector2(-48, 158), Vector2(-20, 154), Vector2(0, 156), Vector2(20, 153), Vector2(40, 160)], 4.6, 0.95, 1.4)
	trail(EARTH, [Vector2(19.5, 121), Vector2(19.5, 106)], 4.4, 1.0, 0.6)
	# where the walls have been coming down for centuries: stone at their feet
	for sd: float in [-1.0, 1.0]:
		trail(GRAVEL, [Vector2(sd * 44.0, 88.0), Vector2(sd * 86.0, 88.0)], 1.8, 0.7, 0.6)
		trail(GRAVEL, [Vector2(sd * 40.0, 70.6), Vector2(sd * 64.0, 70.6)], 1.6, 0.7, 0.5)
		trail(GRAVEL, [Vector2(sd * 6.0, 43.0), Vector2(sd * 34.0, 43.0)], 1.5, 0.6, 0.5)

func _sheet() -> void:
	_ground = _shaded("res://scripts/fort_ground.gdshader")
	_ground.set_shader_parameter("plan_at", Vector4(PLAN.position.x, PLAN.position.y, 1.0 / PLAN.size.x, 1.0 / PLAN.size.y))
	const STEP := 2.0
	const N := 301
	const AT := -300.0
	var hs := PackedFloat32Array()
	hs.resize(N * N)
	for j in N:
		var z := AT + float(j) * STEP
		for i in N:
			var x := AT + float(i) * STEP
			hs[j * N + i] = height(x, z) if x * x + z * z < 93000.0 else 0.0
	const PER := 50            # quads a side to a piece, so what is behind you is not drawn
	for cj in (N - 1) / PER:
		for ci in (N - 1) / PER:
			var v := PackedVector3Array()
			var nm := PackedVector3Array()
			var ix := PackedInt32Array()
			for j in PER + 1:
				for i in PER + 1:
					var gi := ci * PER + i
					var gj := cj * PER + j
					v.append(Vector3(AT + float(gi) * STEP, hs[gj * N + gi], AT + float(gj) * STEP))
					nm.append(Vector3(hs[gj * N + maxi(gi - 1, 0)] - hs[gj * N + mini(gi + 1, N - 1)], 2.0 * STEP, hs[maxi(gj - 1, 0) * N + gi] - hs[mini(gj + 1, N - 1) * N + gi]).normalized())
			for j in PER:
				for i in PER:
					var a := j * (PER + 1) + i
					if maxf(Vector2(v[a].x, v[a].z).length(), Vector2(v[a + PER + 2].x, v[a + PER + 2].z).length()) < 297.0:
						ix.append_array([a, a + 1, a + PER + 1, a + 1, a + PER + 2, a + PER + 1])
			if ix.is_empty():
				continue
			_mesh(v, nm, ix, _ground, true)
	# what is stood on of it
	var faces := PackedVector3Array()
	var i0 := int((SOLID.position.x - AT) / STEP)
	var i1 := int((SOLID.end.x - AT) / STEP)
	var j0 := int((SOLID.position.y - AT) / STEP)
	var j1 := int((SOLID.end.y - AT) / STEP)
	for j in range(j0, j1):
		for i in range(i0, i1):
			var a := Vector3(AT + float(i) * STEP, hs[j * N + i], AT + float(j) * STEP)
			var b := Vector3(a.x + STEP, hs[j * N + i + 1], a.z)
			var c := Vector3(a.x, hs[(j + 1) * N + i], a.z + STEP)
			var d := Vector3(a.x + STEP, hs[(j + 1) * N + i + 1], a.z + STEP)
			faces.append_array([a, b, c, b, d, c])
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	Surfaces.tag(cs, "earth")
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	(art.nav as Node3D).add_child(body)

func _mesh(v: PackedVector3Array, nm: PackedVector3Array, ix: PackedInt32Array, mat: Material, shadow: bool) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mi)
	return mi

# (once everything that marks the ground has: fort_art.gd `done`)
func painted() -> void:
	_grass()
	_pic.convert(Image.FORMAT_RGB8)
	_pic.generate_mipmaps()
	_burn.convert(Image.FORMAT_R8)
	_burn.generate_mipmaps()
	_ground.set_shader_parameter("plan", ImageTexture.create_from_image(_pic))
	_ground.set_shader_parameter("burn", ImageTexture.create_from_image(_burn))

# ---- the mountains ----

func _peaks() -> void:
	const SEG := 288
	var radii := PackedFloat32Array([293.0])
	while radii[radii.size() - 1] < 1250.0:
		radii.append(radii[radii.size() - 1] * 1.052 + 1.5)
	var rings := radii.size()
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	for r in radii:
		for s in SEG + 1:
			var a := TAU * float(s % SEG) / float(SEG)
			var q := Vector2(cos(a), sin(a)) * r
			v.append(Vector3(q.x, peak(q), q.y))
	var w := SEG + 1
	for i in rings:
		for s in w:
			var u := v[i * w + (s + 1) % SEG] - v[i * w + (s - 1 + SEG) % SEG]
			var o := v[mini(i + 1, rings - 1) * w + s] - v[maxi(i - 1, 0) * w + s]
			nm.append(u.cross(o).normalized() * (1.0 if u.cross(o).y > 0.0 else -1.0))
	var ix := PackedInt32Array()
	for i in rings - 1:
		for s in SEG:
			var a := i * w + s
			ix.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
	_mesh(v, nm, ix, _shaded("res://scripts/fort_peaks.gdshader"), false)

# ---- rocks ----

# Where one may not stand: the castle, the road, the camp, a pod's ground.
static func kept(x: float, z: float, r := 0.0) -> bool:
	if absf(x) < 104.0 + r and z < 104.0 + r:
		return true
	if absf(x) < 28.0 + r and z > 98.0 and z < 142.0:
		return true
	if absf(x) < 7.0 + r and z > 92.0:
		return true
	if absf(x + 6.0) < 52.0 + r and z > 134.0 - r and z < 176.0 + r:
		return true
	for p: Vector2 in PODS:
		if Vector2(x, z).distance_to(p) < 9.5 + r:
			return true
	return false

func _rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7702
	var n := 0
	while n < 96:
		var x := rng.randf_range(-150.0, 150.0)
		var z := rng.randf_range(-40.0, 164.0)
		if kept(x, z, 1.5) or Vector2(x, z).length() > 172.0:
			continue
		n += 1
		var s := rng.randf_range(1.7, 3.2) if n % 3 == 0 else rng.randf_range(0.4, 1.2)
		var p := on(x, z, s * 0.10)
		k.cell(p)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)))
		_crag(p, Vector3(s * rng.randf_range(1.0, 1.5), s * rng.randf_range(0.6, 0.95), s), turn, rng)
		if s > 1.5:
			art.fk.collide_box(Vector3(s * 0.95, s * 0.62, s * 0.8), Transform3D(Basis(Vector3.UP, turn.get_euler().y), p + Vector3(0.0, 0.05 * s, 0.0)), "stone")
			for j in 3:
				var a := rng.randf() * TAU
				var q := on(x + cos(a) * s * 0.9, z + sin(a) * s * 0.9, 0.05)
				_crag(q, Vector3.ONE * s * rng.randf_range(0.2, 0.42), Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())), rng)

func _crag(p: Vector3, size: Vector3, turn: Basis, rng: RandomNumberGenerator) -> void:
	k.use(Kit.ROCK, Color.WHITE * rng.randf_range(0.85, 1.08), rng.randf())
	k.put(Kit.STONE, Kit.stones()[rng.randi() % Kit.LUMPS], Transform3D(turn * Basis.from_scale(size), p))

# ---- the wood ----

# Eight generations of snow-loaded branches around a tapering trunk.
# Each fork has a white ridge, drooping green tips and a dark underside.
# Keep the original trunk radii, crown clearance, instancing and mesh LODs.
static func spruce(sd: int, h: float, bark: Material, needles: Material) -> ArrayMesh:
	var shape := RandomNumberGenerator.new()
	shape.seed = sd
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	FortKit._frustum(wood, 0.035 * h, 0.005 * h, h * 0.97, 10, Transform3D(Basis.IDENTITY, Vector3.UP * h * 0.485), false, false)
	for k in 7:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 7.0)
		var start := side * h * 0.063 - Vector3.UP * 0.14
		var delta := Vector3.UP * shape.randf_range(0.44, 1.15) - start
		FortKit._frustum(wood, 0.014 * h, 0.008 * h, delta.length(), 5, Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())), start + delta * 0.5), true, false)
	for k in 11:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
		var start := Vector3.UP * h * shape.randf_range(0.055, 0.38)
		var delta := side * h * shape.randf_range(0.039, 0.081) + Vector3.UP * shape.randf_range(-0.27, 0.23)
		FortKit._frustum(wood, 0.076, 0.021, delta.length(), 5, Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())), start + delta * 0.5), false, true)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 60:
		var t := k / 59.0
		var radius := h * lerpf(0.284, 0.041, t) * shape.randf_range(0.74, 1.09)
		var p := Vector3.UP * h * lerpf(0.433, 0.956, t)
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + shape.randf_range(-0.16, 0.16))
		var droop := lerpf(-0.35, 0.58, t * t) * radius
		var side := d.cross(Vector3.UP)
		var up := (Vector3.UP + d * 0.42).normalized()
		leaf.set_color(Color(0.82, 0.82, 0.82) * (0.76 + 0.24 * t))
		for s: float in [-1.0, 1.0]:
			var n := (up + side * s * 0.55).normalized()
			var outer := (side * s - Vector3.UP * 0.63).normalized()
			for j in 4:
				var u := float(j) / 4.0
				var a := p + d * u * radius + Vector3.UP * droop * u * u
				var v := u + 0.25
				var b := p + d * v * radius + Vector3.UP * droop * v * v
				var width := radius * (0.32 - u * 0.215) * shape.randf_range(0.81, 1.27)
				var tip := b + d * width * 0.4 + outer * width
				var lip := a + outer * width * 0.79
				FortKit._tri(leaf, a, b, tip, up, up, outer, Vector3.UP)
				FortKit._tri(leaf, a, tip, lip, up, outer, n, Vector3.UP)
				FortKit._tri(leaf, a, tip, b, Vector3.DOWN, outer, Vector3.DOWN, Vector3.DOWN)
				FortKit._tri(leaf, a, lip, tip, Vector3.DOWN, outer, outer, Vector3.DOWN)
	var im := ImporterMesh.new()
	for st: SurfaceTool in [wood, leaf]:
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, bark if st == wood else needles)
	if OS.get_environment("NOLOD") != "1":
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _wood() -> void:
	var bark := Build.mat({albedo_color = Color(0.115, 0.088, 0.070), roughness = 0.95})
	var needles := ShaderMaterial.new()
	needles.shader = load("res://scripts/fort_needles.gdshader")
	art.dress(needles)
	if art.gale:
		needles.set_shader_parameter("gale", 1.0)
	var kinds: Array = []
	for i in 3:
		kinds.append(spruce(311 + i * 7, PINE_H[i], bark, needles))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var body := StaticBody3D.new()
	main.add_child(body)
	var xfs := [[], [], []]
	var fallen: Array = []
	for i in 620:
		var ang := rng.randf() * TAU
		var rad := 148.0 + 148.0 * pow(rng.randf(), 1.35)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		var kd := rng.randi() % 3
		var s := rng.randf_range(0.75, 1.25)
		var yaw := rng.randf() * TAU
		if (absf(x + 6.0) < 56.0 and z > 130.0 and z < 180.0) or _by_pod(x, z, 9.5):
			continue
		if absf(x) < 8.0 and z > 0.0:
			continue
		var p := on(x, z)
		if art.gale and main.has_method("_fell_slope") and _felled(p, kd, s, fallen):
			continue
		(xfs[kd] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), p))
		if main.has_method("_tree_at"):
			main._tree_at(p, 3.5 * s)
		if SOLID.grow(4.0).has_point(Vector2(x, z)):
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.5 * s
			sh.height = 6.0
			cs.shape = sh
			cs.position = p + Vector3(0.0, 3.0, 0.0)
			body.add_child(cs)
	for i in 3:
		_chunks(kinds[i], xfs[i], 72.0)
	if not fallen.is_empty():
		main._lay_fallen(fallen, kinds, PINE_H, art.nav, k.mats[Kit.STONE])

func _by_pod(x: float, z: float, r: float) -> bool:
	for p: Vector2 in PODS:
		if Vector2(x, z).distance_to(p) < r:
			return true
	return false

# Whether the gale has this tree down (in a patch it went through, where it
# falls clear of the camp, the road and the pod's grounds).
const FELL := 0.65             # in a patch the gale went through, the share of the wood down...
const FELL_PATCH := 0.5        # ...and the share of the wood's 34 m patches it went through
func _felled(p: Vector3, kd: int, s: float, fallen: Array) -> bool:
	var patch: float = art.ty_hash(Vector3(floorf(p.x / 34.0) * 7.31, 0.0, floorf(p.z / 34.0) * 5.17))
	if patch > FELL_PATCH or art.ty_hash(p) > FELL:
		return false
	var w: Vector3 = main._gale_dir()
	var a := atan2(w.z, w.x) + (float(art.ty_hash(p + Vector3(3.1, 0.0, 7.7))) - 0.5) * 1.2
	var d := Vector3(cos(a), 0.0, sin(a))
	var h: float = float(PINE_H[kd]) * s
	for t: float in [0.3, 0.6, 0.95]:
		var q := p + d * h * t
		if kept(q.x, q.z):
			return false
	var slope: float = main._fell_slope(p, d, h, s, Callable(self, "_h"))
	if is_nan(slope):
		return false
	fallen.append([p, kd, s, Vector3(d.x, slope - 0.03, d.z).normalized()])
	return true

func _h(x: float, z: float) -> float:
	return height(x, z)

func _chunks(mesh: Mesh, xfs: Array, cell: float, end := 0.0, cols: PackedColorArray = PackedColorArray(), shadow := true, begin := 0.0) -> void:
	var by := {}
	for i in xfs.size():
		var o: Vector3 = (xfs[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not by.has(key):
			by[key] = PackedInt32Array()
		by[key].append(i)
	for key: Vector2i in by:
		var ix: PackedInt32Array = by[key]
		var mm := MultiMesh.new()
		Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, use_colors = not cols.is_empty(), mesh = mesh, instance_count = ix.size()})
		for q in ix.size():
			mm.set_instance_transform(q, xfs[ix[q]])
			if not cols.is_empty():
				mm.set_instance_color(q, cols[ix[q]])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_begin = begin
		mi.visibility_range_end = end
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		main.add_child(mi)

# ---- the grass ----

const GRASS_FAR := 58.0
func _grass() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/fort_grass.gdshader")
	art.dress(mat)
	mat.set_shader_parameter("gone", GRASS_FAR)
	if art.gale:
		mat.set_shader_parameter("gale", 1.0)
		var w: Vector3 = main._gale_dir()
		mat.set_shader_parameter("wind", Vector2(w.x, w.z))
	var tufts := [tuft(5, 26, 0.62, 0.55, mat), tuft(6, 20, 0.95, 0.42, mat), tuft(7, 30, 0.34, 0.60, mat)]
	var thin := [tuft(5, 9, 0.62, 0.55, mat, 2.1), tuft(6, 7, 0.95, 0.42, mat, 2.1), tuft(7, 9, 0.34, 0.60, mat, 2.4)]
	var xfs := [[], [], []]
	var cols := [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3381
	var want := 26000
	var tries := 0
	while want > 0 and tries < 90000:
		tries += 1
		var x := rng.randf_range(-164.0, 164.0)
		var z := rng.randf_range(38.0, 184.0)
		var c := _pic.get_pixel(clampi(int((x - PLAN.position.x) * DOTS), 0, _pic.get_width() - 1), clampi(int((z - PLAN.position.y) * DOTS), 0, _pic.get_height() - 1))
		var bare := maxf(c.r, maxf(c.g * 0.92, c.b * 0.7))
		if rng.randf() < bare * 1.12 or _by_pod(x, z, 7.0):
			continue
		if absf(x) < 96.5 and z < 100.0 and not _yard(x, z):
			continue
		want -= 1
		var kd := 2 if bare > 0.25 or rng.randf() < 0.3 else (1 if rng.randf() < 0.3 else 0)
		var s := rng.randf_range(0.75, 1.35)
		(xfs[kd] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), on(x, z, -0.03)))
		var g := rng.randf_range(0.75, 1.15)
		(cols[kd] as PackedColorArray).append(Color(g * rng.randf_range(0.92, 1.12), g, g * rng.randf_range(0.8, 1.0)))
	for i in 3:
		_chunks(tufts[i], xfs[i], 16.0, 27.0, cols[i], false)
		_chunks(thin[i], xfs[i], 16.0, GRASS_FAR + 10.0, cols[i], false, 27.0)

# The open ground between the walls (nothing grows under one).
static func _yard(x: float, z: float) -> bool:
	return (absf(x) < 89.5 and z > 74.0 and z < 86.0) or (absf(x) < 62.0 and z > 42.5 and z < 65.5) or (absf(x) > 74.0 and absf(x) < 86.0 and z > 42.5 and z < 74.0)

# A clump of grass: `n` blades up to `h` out of a patch `wide` across.
static func tuft(sd: int, n: int, h: float, wide: float, mat: Material, broad := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for b in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * wide
		var foot := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var out := (Vector3(cos(a), 0.0, sin(a)) * 0.6 + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8))).normalized()
		var tall := h * rng.randf_range(0.45, 1.0)
		var arch := rng.randf_range(0.15, 0.65) * tall
		var w := rng.randf_range(0.010, 0.020) * (1.0 + h * 0.3) * broad
		var side := out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var up := (Vector3.UP * 0.8 + out * 0.5).normalized()
		var q0 := v.size()
		for q in 3:
			var u := float(q) / 3.0
			var p := foot + out * arch * u * u + Vector3.UP * tall * (u - 0.12 * u * u)
			var ww := w * (1.0 - 0.45 * u)
			v.append(p - side * ww)
			v.append(p + side * ww)
			for e in 2:
				nm.append(up)
				uv.append(Vector2(float(b) / float(n), u * tall / h))
		v.append(foot + out * arch + Vector3.UP * tall * 0.88)
		nm.append(up)
		uv.append(Vector2(float(b) / float(n), tall / h))
		ix.append_array([q0, q0 + 1, q0 + 2, q0 + 1, q0 + 3, q0 + 2, q0 + 2, q0 + 3, q0 + 4, q0 + 3, q0 + 5, q0 + 4, q0 + 4, q0 + 5, q0 + 6])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am

# ---- the air a long way off ----

# Mist lying in the valleys past the map's edge: a sheet seen only from over it,
# thicker the more of it you look down through.
func _mist() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fort_mist.gdshader")
	m.set_shader_parameter("relief", art.MarshKit.relief())
	if art.gale:
		m.set_shader_parameter("lit", Color(0.13, 0.15, 0.18))
		m.set_shader_parameter("shade", Color(0.08, 0.095, 0.12))
		m.set_shader_parameter("much", 0.6)
	const SEG := 64
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var ix := PackedInt32Array()
	for r: float in [0.0, 1.0]:
		for s in SEG + 1:
			var a := TAU * float(s) / float(SEG)
			var d := Vector2(cos(a), sin(a))
			# (its inner edge is the map's own, 14 m out from its walls)
			var box := SOLID.grow(14.0)
			var tx := INF if absf(d.x) < 1e-5 else (box.end.x if d.x > 0.0 else box.position.x) / d.x
			var tz := INF if absf(d.y) < 1e-5 else (box.end.y if d.y > 0.0 else box.position.y) / d.y
			var q := d * (minf(tx, tz) if r == 0.0 else 380.0)
			v.append(Vector3(q.x, -17.0, q.y))
			nm.append(Vector3.UP)
	for s in SEG:
		ix.append_array([s, s + 1, s + SEG + 1, s + 1, s + SEG + 2, s + SEG + 1])
	var mi := _mesh(v, nm, ix, m, false)
	mi.name = "Mist"

# What the morning has left burning, over the hills: columns of smoke standing up out of the valleys.
func _smoke() -> void:
	if art.gale:
		return
	var sh: Shader = load("res://scripts/roof_smoke.gdshader")
	var i := 0
	for p: Array in [[205.0, 380.0, 170.0], [160.0, 520.0, 230.0], [118.0, 330.0, 150.0], [58.0, 560.0, 240.0], [262.0, 470.0, 200.0], [330.0, 420.0, 180.0]]:
		var a := deg_to_rad(float(p[0]))
		var q := Vector2(cos(a), sin(a)) * float(p[1])
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("relief", art.MarshKit.relief())
		m.set_shader_parameter("shade", Color(0.125, 0.135, 0.160))
		m.set_shader_parameter("lit", Color(0.44, 0.36, 0.32))
		m.set_shader_parameter("own", float(i) * 0.37)
		m.set_shader_parameter("thick", 0.8)
		m.set_shader_parameter("lit_side", 1.0 if i % 2 == 0 else -1.0)
		var qm := QuadMesh.new()
		qm.size = Vector2(float(p[2]) * 0.75, float(p[2]))
		qm.center_offset = Vector3(0.0, float(p[2]) * 0.5, 0.0)
		qm.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.position = Vector3(q.x, peak(q) - 8.0, q.y)
		mi.extra_cull_margin = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		main.add_child(mi)
		i += 1

func let_go() -> void:
	art = null
	k = null
	main = null
	_pic = null
	_burn = null
