extends RefCounted
# ---------------------------------------------------------------------------
# The Homestead's ground (home_art.gd makes it): how high the snow lies
# (`height`, which main.gd reads for everything set down on it), what has been
# over it (`_plan`, a picture of the whole map painted with soft dabs), and the
# road: a dirt track right across the map, out of the wood at its east edge,
# along before the house and into the wood at its west edge. The Redoubt's
# column has churned it to mud and slush between banks of the snow its first
# carrier pushed aside, as far west as the tree that stopped it (HEAD); past
# that nothing has been along it since the snow came down.
#
# x is east, z south. A place on the road is (s, across): metres along it from
# well past the west edge, and across it, + to the north. `at_x` is the s where it is at an x.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Dabs = preload("res://scripts/fort_land.gd")
const EDGE := 95.0             # the ground that is stood on ends here; main.gd's unseen walls are a metre inside it
const FLATS := [[Vector2(-36, 0), 34.0], [Vector2(-36, 27), 24.0], [Vector2(-34, -30), 17.0], [Vector2(-14, -30), 12.0], [Vector2(-23, 56), 10.0], [Vector2(41, -10), 8.0], [Vector2(36, 60), 8.0]]     # dead level: the estate, and the pod's grounds
const PODS := [Vector2(-24, 55), Vector2(-20, 58), Vector2(41, -10), Vector2(36, 60)]       # (main.gd POD_ARRIVE and POD_SITES)
const ROAD := [Vector2(-160, 58), Vector2(-138, 54), Vector2(-118, 49), Vector2(-100, 44), Vector2(-82, 36.5), Vector2(-64, 32.0), Vector2(-46, 31.0), Vector2(-28, 31.6), Vector2(-10, 31.4), Vector2(8, 27.8),
	Vector2(26, 25.0), Vector2(44, 28.0), Vector2(60, 35.0), Vector2(77, 41.0), Vector2(95, 40.0), Vector2(112, 34.0), Vector2(130, 32.0), Vector2(150, 38.0), Vector2(172, 36.0)]
const HEAD := -84.5            # (x) the tree across the road that has stopped them all
# How many stand in each of the two files between one way across them and the
# next, from the tree eastward: `cuts` is where that leaves the ways (s).
const RUNS := [2, 3, 3, 3, 3, 2, 2, 2]
const SLOT := 8.12             # one of them and the gap behind it
const SLACK := 0.9             # how far one file may stand on from the other
const WAY := 1.45              # half of a way across
const STEP := 0.5              # between two of the road's points
const BED := 4.3               # the road's half width between its banks
const BANK := 7.4              # where the banks have run out into the wood
const SUNK := 0.16

static var _nz: FastNoiseLite
static var _pts: PackedVector2Array      # the road, a point each STEP
static var _tan: PackedVector2Array
static var _grade: PackedFloat32Array    # how high it runs
static var _near: PackedInt32Array       # which of its points is nearest a square metre (-1: none near)
const NEAR_W := 310
const NEAR_H := 70
const NEAR_AT := Vector2(-140.0, 5.0)

var art: RefCounted
var main: Node3D
var _snow: ShaderMaterial
var _mud: ShaderMaterial

func _init(owner: RefCounted) -> void:
	art = owner
	main = art.main

static func _noise() -> FastNoiseLite:
	if _nz == null:
		_nz = FastNoiseLite.new()
		Build.props(_nz, {seed = 404, frequency = 0.03, fractal_octaves = 3})
	return _nz

# The lie of the wood before there was a road through it: swells a man can lose
# sight of another over, a hill to the east the road comes down, country past the walls.
static func wild(x: float, z: float) -> float:
	var n := _noise()
	var q := Vector2(x, z)
	var r := q.length()
	var flat := 1.0
	for f: Array in FLATS:
		flat = minf(flat, smoothstep(float(f[1]), float(f[1]) + 12.0, q.distance_to(f[0])))
	var roll := n.get_noise_2d(x * 1.15, z * 1.15) * 2.7 + n.get_noise_2d(x * 4.1 + 31.0, z * 4.1) * 0.34
	var e := maxf(absf(x), absf(z))
	var hill := smoothstep(30.0, 112.0, x) * 6.2 + smoothstep(66.0, 108.0, e) * (2.6 + 2.2 * n.get_noise_2d(x * 0.6 + 70.0, z * 0.6))
	var far := smoothstep(112.0, 270.0, r) * (24.0 + 30.0 * (0.5 + 0.5 * n.get_noise_2d(x * 0.15, z * 0.15)))
	return (roll + hill) * flat + far

static func _lay() -> void:
	if not _pts.is_empty():
		return
	var pts := PackedVector2Array()
	for i in ROAD.size() - 1:
		var a: Vector2 = ROAD[maxi(i - 1, 0)]
		var b: Vector2 = ROAD[i]
		var c: Vector2 = ROAD[i + 1]
		var d: Vector2 = ROAD[mini(i + 2, ROAD.size() - 1)]
		for q in 40:
			var t := float(q) / 40.0
			pts.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t))
	var out := PackedVector2Array([pts[0]])
	var left := STEP
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var l := a.distance_to(pts[i])
		while l >= left:
			a = a.move_toward(pts[i], left)
			out.append(a)
			l -= left
			left = STEP
		left -= l
	var tg := PackedVector2Array()
	for i in out.size():
		tg.append((out[mini(i + 1, out.size() - 1)] - out[maxi(i - 1, 0)]).normalized())
	var raw := PackedFloat32Array()
	for p in out:
		raw.append(wild(p.x, p.y))
	var gr := PackedFloat32Array()
	for i in out.size():
		var sum := 0.0
		var w := 0.0
		for q in range(-22, 23):
			var k := 1.0 - absf(float(q)) / 23.0
			sum += raw[clampi(i + q, 0, raw.size() - 1)] * k
			w += k
		gr.append(sum / w)
	_tan = tg
	_grade = gr
	_near = PackedInt32Array()
	_near.resize(NEAR_W * NEAR_H)
	_near.fill(-1)
	var best := PackedFloat32Array()
	best.resize(NEAR_W * NEAR_H)
	best.fill(1e9)
	for i in out.size():
		var g := out[i] - NEAR_AT
		for j in range(maxi(int(g.y) - 15, 0), mini(int(g.y) + 16, NEAR_H)):
			for q in range(maxi(int(g.x) - 15, 0), mini(int(g.x) + 16, NEAR_W)):
				var d := Vector2(float(q) + 0.5, float(j) + 0.5).distance_squared_to(g)
				var at := j * NEAR_W + q
				if d < best[at]:
					best[at] = d
					_near[at] = i
	_pts = out

static func long() -> float:
	_lay()
	return float(_pts.size() - 1) * STEP

# Where (x, z) is on the road: (s, across), or across 99 with none of it near.
static func along(x: float, z: float) -> Vector2:
	_lay()
	var cx := int(x - NEAR_AT.x)
	var cz := int(z - NEAR_AT.y)
	if x < NEAR_AT.x or z < NEAR_AT.y or cx >= NEAR_W or cz >= NEAR_H:
		return Vector2(0.0, 99.0)
	var i := _near[cz * NEAR_W + cx]
	if i < 0:
		return Vector2(0.0, 99.0)
	var p := Vector2(x, z)
	for q in 3:
		var k := (p - _pts[i]).dot(_tan[i]) / STEP
		if absf(k) <= 0.55:
			break
		i = clampi(i + int(round(k)), 0, _pts.size() - 1)
	var d := p - _pts[i]
	var t := _tan[i]
	return Vector2(float(i) * STEP + d.dot(t), d.x * t.y - d.y * t.x)

static func _mix(a: PackedVector2Array, s: float) -> Vector2:
	var f := clampf(s / STEP, 0.0, float(a.size()) - 1.001)
	return a[int(f)].lerp(a[int(f) + 1], f - floorf(f))

static func way(s: float) -> Vector2:
	_lay()
	return _mix(_tan, s).normalized()

static func spot(s: float, across := 0.0) -> Vector2:
	_lay()
	var t := way(s)
	return _mix(_pts, s) + Vector2(t.y, -t.x) * across

static func grade(s: float) -> float:
	_lay()
	var f := clampf(s / STEP, 0.0, float(_grade.size()) - 1.001)
	return lerpf(_grade[int(f)], _grade[int(f) + 1], f - floorf(f)) - SUNK

# The s where the road is at x (it goes east all the way).
static func at_x(x: float) -> float:
	_lay()
	var a := 0
	var b := _pts.size() - 1
	while b - a > 1:
		var m := (a + b) / 2
		if _pts[m].x < x:
			a = m
		else:
			b = m
	return (float(a) + clampf((x - _pts[a].x) / maxf(_pts[b].x - _pts[a].x, 0.001), 0.0, 1.0)) * STEP

static var _cuts: PackedFloat32Array
static func first() -> float:
	return at_x(HEAD) + 3.2

static func cuts() -> PackedFloat32Array:
	if _cuts.is_empty():
		var s := first()
		var out := PackedFloat32Array()
		for n: int in RUNS.slice(0, RUNS.size() - 1):
			s += float(n) * SLOT + SLACK
			out.append(s + WAY)
			s += WAY * 2.0
		_cuts = out
	return _cuts

# How much of a bank there is at s, where the road is at x: trodden out before
# the house, cut through where men go across, none past the tree.
static func banked(s: float, x: float, north: bool) -> float:
	var k := smoothstep(HEAD - 1.0, HEAD + 5.0, x)
	for c in cuts():
		k *= smoothstep(1.3, 3.6, absf(s - c))
	if north:
		k *= 1.0 - smoothstep(-52.0, -45.0, x) * (1.0 - smoothstep(-17.0, -10.0, x)) * 0.92
	return k

static func height(x: float, z: float) -> float:
	var h := wild(x, z)
	var a := along(x, z)
	var d := absf(a.y)
	if d > BANK + 5.0 or a.x <= 0.0 or a.x >= long():
		return h
	var g := grade(a.x)
	var n := _noise()
	var up := (0.52 + 0.30 * n.get_noise_2d(a.x * 2.4, 90.0 * signf(a.y))) * banked(a.x, x, a.y > 0.0)
	var crest := BED + 1.25
	var bank := up * smoothstep(BED - 0.15, crest, d) * (1.0 - smoothstep(crest, BANK, d))
	return lerpf(g, h, smoothstep(BED + 0.6, BANK + 5.0, d)) + bank

static func on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + up, z)

# Where a thing `l` long and `w` wide sits on the road where that is at x:
# `across` it, its nose (+z) to the west, the way they were all going, turned
# `yaw` degrees more, lying as the ground does.
static func parked(x: float, across: float, yaw := 0.0, l := 6.0, w := 2.4) -> Transform3D:
	return parked_s(at_x(x), across, yaw, l, w)

static func parked_s(s: float, across: float, yaw := 0.0, l := 6.0, w := 2.4) -> Transform3D:
	var p := spot(s, across)
	var t := way(s)
	return lying(p.x, p.y, rad_to_deg(atan2(-t.x, -t.y)) + yaw, l, w)

static func lying(x: float, z: float, yaw: float, l := 6.0, w := 2.4) -> Transform3D:
	var f := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))
	var r := Vector2(f.y, -f.x)
	var c := Vector2(x, z)
	var hs: Array[float] = []
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var e := c + f * q.y * l * 0.36 + r * q.x * w * 0.42
		hs.append(height(e.x, e.y))
	var fore := Vector3(f.x * l * 0.72, (hs[0] + hs[1] - hs[2] - hs[3]) * 0.5, f.y * l * 0.72).normalized()
	var side := Vector3(r.x * w * 0.84, (hs[0] + hs[3] - hs[1] - hs[2]) * 0.5, r.y * w * 0.84).normalized()
	var up := fore.cross(side).normalized()
	return Transform3D(Basis(up.cross(fore).normalized(), up, fore), Vector3(x, (hs[0] + hs[1] + hs[2] + hs[3]) * 0.25, z))

# ---- what has been over it ----

const PLAN := Rect2(-100.0, -100.0, 200.0, 200.0)
const DOTS := 5.0
const MUD := Color(1.0, 0.0, 0.0)          # churned to slush and earth
const TROD := Color(0.0, 1.0, 0.0)         # trodden flat
const DUFF := Color(0.0, 0.0, 1.0)         # needles and twigs, under the trees
var _pic: Image

func dab(c: Color, x: float, z: float, r: float, much := 1.0) -> void:
	var px := maxi(3, int(r * 2.0 * DOTS))
	var d := Dabs.dabs()[posmod(int(x * 3.7 + z * 5.3), 4)].duplicate() as Image
	d.resize(px, px, Image.INTERPOLATE_BILINEAR)
	var t := Image.create(px, px, false, Image.FORMAT_RGBA8)
	t.fill(Color(c.r, c.g, c.b, much))
	_pic.blend_rect_mask(t, d, Rect2i(0, 0, px, px), Vector2i(int((x - PLAN.position.x) * DOTS) - px / 2, int((z - PLAN.position.y) * DOTS) - px / 2))

func trail(c: Color, pts: Array, r: float, much := 1.0, wander := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([r, pts[0]])
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / (r * 0.55)))
		for q in n:
			var p := a.lerp(b, float(q) / float(n))
			dab(c, p.x + rng.randf_range(-wander, wander), p.y + rng.randf_range(-wander, wander), r * rng.randf_range(0.8, 1.25), much)

func _plan() -> void:
	var w := int(PLAN.size.x * DOTS)
	_pic = Image.create(w, w, false, Image.FORMAT_RGBA8)
	_pic.fill(Color(0.0, 0.0, 0.0, 1.0))
	# before the house, where they have been coming and going since last night
	trail(TROD, [Vector2(-52, 25), Vector2(-40, 24), Vector2(-28, 24), Vector2(-14, 25)], 4.4, 0.85, 1.6)
	trail(TROD, [Vector2(-39, 13), Vector2(-39, 27)], 2.6, 1.0, 0.5)
	trail(TROD, [Vector2(-39, 23), Vector2(-30, 21), Vector2(-20, 20), Vector2(-9, 14)], 1.6, 0.85, 0.7)
	trail(MUD, [Vector2(-38.8, 16.4), Vector2(-38.4, 21.5), Vector2(-39.0, 28.0)], 1.3, 0.85, 0.35)
	trail(MUD, [Vector2(-50, 26), Vector2(-39, 25.6), Vector2(-24, 26)], 1.5, 0.6, 0.9)
	# round the back, and a man or two gone off into the trees
	trail(TROD, [Vector2(-50.8, -15.4), Vector2(-49, -20), Vector2(-44, -29)], 0.8, 0.75, 0.4)
	trail(TROD, [Vector2(-10, 14), Vector2(-3, 6), Vector2(4, -6), Vector2(16, -20), Vector2(27, -24)], 0.7, 0.7, 0.6)
	trail(TROD, [Vector2(-70, 24), Vector2(-76, 8), Vector2(-80, -14), Vector2(-74, -36)], 0.7, 0.7, 0.6)
	for s in cuts():
		var a := spot(s, 11.0)
		var b := spot(s, -11.0)
		trail(TROD, [a + Vector2(3, -7), a, spot(s), b, b + Vector2(-4, 6)], 1.2, 0.85, 0.5)

func build() -> void:
	_plan()
	_sheet()
	_track()

# The ground: a sheet to 165 m out, a metre to a square inside the walls; what
# is stood on of it, and the road's own bed left out of the picture for _track.
const FINE := 1.0
func _sheet() -> void:
	_snow = art.shaded("res://scripts/home_ground.gdshader")
	_snow.set_shader_parameter("plan_at", Vector4(PLAN.position.x, PLAN.position.y, 1.0 / PLAN.size.x, 1.0 / PLAN.size.y))
	const N := 193
	const AT := -96.0
	var hs := PackedFloat32Array()
	hs.resize(N * N)
	var road := PackedByteArray()
	road.resize(N * N)
	for j in N:
		for i in N:
			var x := AT + float(i) * FINE
			var z := AT + float(j) * FINE
			hs[j * N + i] = height(x, z)
			var a := along(x, z)
			road[j * N + i] = 1 if absf(a.y) < TRACK_W - 1.5 and a.x > 0.6 else 0
	const PER := 32
	for cj in 6:
		for ci in 6:
			var v := PackedVector3Array()
			var nm := PackedVector3Array()
			var ix := PackedInt32Array()
			for j in PER + 1:
				for i in PER + 1:
					var gi := ci * PER + i
					var gj := cj * PER + j
					v.append(Vector3(AT + float(gi) * FINE, hs[gj * N + gi] - (0.16 if road[gj * N + gi] == 1 else 0.0), AT + float(gj) * FINE))
					nm.append(Vector3(hs[gj * N + maxi(gi - 1, 0)] - hs[gj * N + mini(gi + 1, N - 1)], 2.0 * FINE, hs[maxi(gj - 1, 0) * N + gi] - hs[mini(gj + 1, N - 1) * N + gi]).normalized())
			for j in PER:
				for i in PER:
					var g := (cj * PER + j) * N + ci * PER + i
					if road[g] + road[g + 1] + road[g + N] + road[g + N + 1] == 4:
						continue
					var a := j * (PER + 1) + i
					ix.append_array([a, a + 1, a + PER + 1, a + 1, a + PER + 2, a + PER + 1])
			art.sheet(v, nm, ix, _snow)
	# past the walls, coarser and coarser
	_beyond()
	# what is stood on
	var faces := PackedVector3Array()
	for j in N - 1:
		for i in N - 1:
			var g := j * N + i
			var x := AT + float(i) * FINE
			var z := AT + float(j) * FINE
			if absf(along(x + 0.5, z + 0.5).y) < BANK + 1.0:
				# (half a metre to a square over the road and its banks)
				for q in 4:
					var x0 := x + 0.5 * float(q % 2)
					var z0 := z + 0.5 * float(q / 2)
					var a := on(x0, z0)
					var b := on(x0 + 0.5, z0)
					var c := on(x0, z0 + 0.5)
					var d := on(x0 + 0.5, z0 + 0.5)
					faces.append_array([a, b, c, b, d, c])
				continue
			var a := Vector3(x, hs[g], z)
			var b := Vector3(x + 1.0, hs[g + 1], z)
			var c := Vector3(x, hs[g + N], z + 1.0)
			var d := Vector3(x + 1.0, hs[g + N + 1], z + 1.0)
			faces.append_array([a, b, c, b, d, c])
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	Surfaces.tag(cs, "snow")
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	(art.nav as Node3D).add_child(body)

func _beyond() -> void:
	const SEG := 192
	var rings: Array[float] = [0.0]
	while rings[rings.size() - 1] < 560.0:
		rings.append(rings[rings.size() - 1] * 1.16 + 3.0)
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	for r in rings:
		for s in SEG + 1:
			# (its inner edge is the square the fine sheet ends on)
			var a := TAU * float(s % SEG) / float(SEG)
			var d := Vector2(cos(a), sin(a))
			var q := d * (96.0 / maxf(absf(d.x), absf(d.y)) + r) if r < 1.0 else d * lerpf(96.0 / maxf(absf(d.x), absf(d.y)), 112.0, smoothstep(0.0, 60.0, r)) + d * r
			v.append(Vector3(q.x, peak(q), q.y))
	var w := SEG + 1
	for i in rings.size():
		for s in w:
			var u := v[i * w + (s + 1) % SEG] - v[i * w + (s - 1 + SEG) % SEG]
			var o := v[mini(i + 1, rings.size() - 1) * w + s] - v[maxi(i - 1, 0) * w + s]
			var n := u.cross(o).normalized()
			nm.append(n if n.y > 0.0 else -n)
	var ix := PackedInt32Array()
	for i in rings.size() - 1:
		for s in SEG:
			var a := i * w + s
			ix.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
	var mi: MeshInstance3D = art.sheet(v, nm, ix, _snow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# The country past the walls: wooded hills, and mountains over them.
static func peak(q: Vector2) -> float:
	var h := height(q.x, q.y)
	var r := q.length()
	var ridge := 1.0 - absf(_noise().get_noise_2d(q.x * 0.05 + 11.0, q.y * 0.05))
	return h + smoothstep(230.0, 580.0, r) * (70.0 + 190.0 * ridge * ridge)

# ---- the road itself ----

# What the wheels have made of it, over `height`: two pairs of ruts that wander
# and run into one another, the mud squeezed up beside them, clods along the banks.
const TRACK_W := 7.6
static func ruts(s: float, across: float) -> float:
	var n := _noise()
	var k := smoothstep(HEAD - 0.5, HEAD + 3.5, _mix(_pts, s).x)
	var h := 0.0
	for f: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var c := f * 1.95 + e * 0.98 + n.get_noise_2d(s * 1.1, f * 40.0 + e * 7.0) * 0.55
			var d := absf(across - c)
			var deep := 0.10 + 0.09 * n.get_noise_2d(s * 3.0 + 200.0, c * 3.0)
			h -= deep * (1.0 - smoothstep(0.12, 0.30, d))
			h += 0.055 * exp(-pow((d - 0.40) / 0.11, 2.0))
	var clod := n.get_noise_2d(s * 34.0, across * 34.0) * 0.045 + n.get_noise_2d(s * 13.0 + 50.0, across * 13.0) * 0.07
	var side := smoothstep(BED - 0.5, BED + 0.6, absf(across)) * (1.0 - smoothstep(BANK - 1.4, BANK - 0.2, absf(across)))
	return (h * k * (1.0 - smoothstep(BED - 0.7, BED + 0.1, absf(across))) + clod * (0.45 + 0.9 * side) * (0.35 + 0.65 * k)) * (1.0 - smoothstep(BANK - 1.0, TRACK_W, absf(across)))

func _track() -> void:
	_mud = art.shaded("res://scripts/home_road.gdshader")
	const ACROSS := 0.19
	const DOWN := 0.30
	var m := int(TRACK_W * 2.0 / ACROSS)
	var from := at_x(-128.0)
	var rows := int((at_x(150.0) - from) / DOWN)
	const PER := 48
	for c in ceili(float(rows) / float(PER)):
		var v := PackedVector3Array()
		var nm := PackedVector3Array()
		var uv := PackedVector2Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		var top := mini(PER, rows - c * PER)
		for j in top + 1:
			var s := from + float(c * PER + j) * DOWN
			for i in m + 1:
				var x := (float(i) / float(m) * 2.0 - 1.0) * TRACK_W
				var p := spot(s, x)
				var lift := ruts(s, x)
				# (its edge goes down under the snow beside it)
				v.append(Vector3(p.x, height(p.x, p.y) + lift + 0.03 - 0.15 * smoothstep(TRACK_W - 1.1, TRACK_W, absf(x)), p.y))
				uv.append(Vector2(p.x, x))
				cs.append(Color(clampf(0.5 + lift / 0.6, 0.0, 1.0), 0.0, 0.0))
		var w := m + 1
		for j in top + 1:
			for i in w:
				var u := v[j * w + mini(i + 1, m)] - v[j * w + maxi(i - 1, 0)]
				var o := v[mini(j + 1, top) * w + i] - v[maxi(j - 1, 0) * w + i]
				var n := o.cross(u).normalized()
				nm.append(n if n.y > 0.0 else -n)
		for j in top:
			for i in m:
				var a := j * w + i
				ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
		art.sheet(v, nm, ix, _mud, uv, cs)

# (once everything that marks the ground has: home_art.gd `done`)
func painted() -> void:
	_pic.convert(Image.FORMAT_RGB8)
	_pic.generate_mipmaps()
	var t := ImageTexture.create_from_image(_pic)
	for m: ShaderMaterial in [_snow, _mud]:
		m.set_shader_parameter("plan", t)
		m.set_shader_parameter("plan_at", Vector4(PLAN.position.x, PLAN.position.y, 1.0 / PLAN.size.x, 1.0 / PLAN.size.y))

func let_go() -> void:
	art = null
	main = null
	_pic = null
