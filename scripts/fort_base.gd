extends RefCounted
# ---------------------------------------------------------------------------
# What the Redoubt has brought up to the Stronghold since it fell this morning
# (fort_art.gd): lorries on the terrace below it and one that did not get there,
# tents, one of them up, sandbags and wire bins filled with the hill's own earth
# in every gap, floodlights run off a trailer, a command post under a sheet of
# canvas in the inner ward, guns on the old platforms, a bridge thrown from one
# wall to the next, the empty shells its first men came down in. All of it put
# down where there was room and nothing yet put away.
# Everything is made solid (fk) and drawn (k) side by side.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Kit = preload("res://scripts/fort_kit.gd")
const Cars = preload("res://scripts/causeway_cars.gd")
const DropShell = preload("res://scripts/dropshell.gd")
const Land = preload("res://scripts/fort_land.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const S := Kit.STEEL
const M := Kit.MASON
const C := Kit.CLOTH
enum {PAINT, GALV, RUST, RUBBER, GLASS, BRIGHT, BURNT, SIGN, LENS, TRIM, STUFF}     # (causeway_steel.gdshader)
const BOARDS := 7.0            # (roof_solid.gdshader)
const SACK := 9.0
enum {CANVAS, MESH, HUNG, BANNER, BIN}                                               # (fort_cloth.gdshader)
const OLIVE := Color(0.300, 0.318, 0.235)
const DARK := Color(0.155, 0.160, 0.140)
const WOOD := Color(0.375, 0.335, 0.275)
const OCHRE := Color(0.50, 0.40, 0.19)
const DUCK := Color(0.335, 0.340, 0.275)          # canvas
const CORD := Color(0.30, 0.285, 0.245)
const BONE := Color(0.74, 0.71, 0.62)
const EMBER := Color(1.0, 0.45, 0.18)
const COLD := Color(0.78, 0.88, 1.0)
const WARM := Color(1.0, 0.72, 0.42)

var art: RefCounted
var k: Kit
var fk: RefCounted
var cars: Cars
var rng := RandomNumberGenerator.new()
var _bags: Array = []
var _coils: Array = []
var gale := false

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	fk = art.fk
	gale = art.gale
	cars = Cars.new(k)
	rng.seed = 4177

static func at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))

# On the hill's own ground, lying to its slope if `lean`.
static func ground(x: float, z: float, yaw := 0.0, lean := false) -> Transform3D:
	var p := Land.on(x, z)
	if not lean:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p)
	var n := Vector3(Land.height(x - 1.6, z) - Land.height(x + 1.6, z), 3.2, Land.height(x, z - 1.6) - Land.height(x, z + 1.6)).normalized()
	var f := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	var r := n.cross(f).normalized()
	return Transform3D(Basis(r, n, r.cross(n)), p)

func steel(kind: int, c := Color.WHITE, chance := 0.3, open := 1.0) -> void:
	k.of(float(kind), chance)
	k.col = Color(c.r, c.g, c.b, open)

func mason(kind: float, c: Color, chance := 0.5, open := 1.0) -> void:
	k.of(kind, chance)
	k.col = Color(c.r, c.g, c.b, open)

func cloth(kind: int, c: Color, chance := 0.5, open := 1.0) -> void:
	k.of(float(kind), chance)
	k.col = Color(c.r, c.g, c.b, open)

func solid(size: Vector3, xf: Transform3D, surface := "steel") -> void:
	fk.collide_box(size, xf, surface)

# ---------------------------------------------------------- stores and kit ----

# A stores box: plate or board, its battens, its catches; `size` across. The
# Redoubt's own mark, a pale lozenge, on the end of one here and there.
func crate(xf: Transform3D, size: Vector3, wood := false, tint := 1.0) -> void:
	var c: Color = (WOOD if wood else OLIVE) * tint * rng.randf_range(0.88, 1.1)
	var h := size * 0.5
	var o := xf.translated_local(Vector3(0.0, h.y, 0.0))
	if wood:
		mason(BOARDS, c, rng.randf())
	else:
		steel(PAINT, c, 0.22 + 0.25 * rng.randf())
	var mat: int = M if wood else S
	k.box(mat, size - Vector3(0.05, 0.05, 0.05), o, 0.012)
	k.col = Color(c.r * 0.82, c.g * 0.82, c.b * 0.82, k.col.a)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(mat, Vector3(0.09, size.y, 0.03), o.translated_local(Vector3(sx * (h.x - 0.045), 0.0, sz * (h.z - 0.01))), 0.006)
			k.box(mat, Vector3(0.03, size.y, 0.09), o.translated_local(Vector3(sx * (h.x - 0.01), 0.0, sz * (h.z - 0.045))), 0.006)
	for sy: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(mat, Vector3(size.x - 0.18, 0.08, 0.028), o.translated_local(Vector3(0.0, sy * (h.y - 0.05), sz * (h.z - 0.01))), 0.006)
	k.small = true
	steel(GALV, Color(0.4, 0.4, 0.4), 0.7)
	for sx: float in [-0.28, 0.28]:
		k.box(S, Vector3(0.05, 0.11, 0.02), o.translated_local(Vector3(sx * size.x, h.y * 0.62, h.z + 0.004)), 0.004)
	if rng.randf() < 0.4:
		lozenge(o.translated_local(Vector3(0.0, -0.02, h.z - 0.02)), minf(size.x, size.y) * 0.30)
	k.small = false

# The mark, `r` across, on whatever xf's +z looks out of.
func lozenge(xf: Transform3D, r: float) -> void:
	steel(SIGN, BONE, 0.9)
	for i in 4:
		var a := [Vector2(r, 0), Vector2(0, r * 0.62), Vector2(-r, 0), Vector2(0, -r * 0.62)]
		var p: Vector2 = a[i]
		var q: Vector2 = a[(i + 1) % 4]
		k.quad(S, xf * Vector3(p.x, p.y, 0.008), xf * Vector3(q.x, q.y, 0.008), xf * Vector3(q.x * 0.68, q.y * 0.68, 0.008), xf * Vector3(p.x * 0.68, p.y * 0.68, 0.008))

# A stack of them, solid as one: `n` across, `m` deep, up to `high` high.
func stack(xf: Transform3D, n: int, m: int, high: int, size := Vector3(0.9, 0.5, 0.6), wood := false, pallet := true) -> void:
	var y := 0.0
	if pallet:
		_pallet(xf, Vector2(float(n) * size.x + 0.1, float(m) * size.z + 0.1))
		y = 0.14
	var top := 0
	for i in n:
		for j in m:
			var here := high if rng.randf() < 0.7 else maxi(1, high - 1)
			top = maxi(top, here)
			for q in here:
				crate(xf * at((float(i) - float(n - 1) * 0.5) * size.x + rng.randf_range(-0.02, 0.02), y + float(q) * size.y, (float(j) - float(m - 1) * 0.5) * size.z + rng.randf_range(-0.02, 0.02), rng.randf_range(-3.0, 3.0)), size - Vector3(0.03, 0.0, 0.03), wood)
	var h := y + float(top) * size.y
	solid(Vector3(float(n) * size.x, h, float(m) * size.z), xf.translated_local(Vector3(0.0, h * 0.5, 0.0)), "wood" if wood else "steel")

func _pallet(xf: Transform3D, size: Vector2) -> void:
	mason(BOARDS, WOOD * rng.randf_range(0.75, 1.0), rng.randf(), 0.8)
	for i in 3:
		k.box(M, Vector3(size.x, 0.08, 0.09), xf.translated_local(Vector3(0.0, 0.06, (float(i) - 1.0) * (size.y * 0.5 - 0.06))), 0.0)
	var n := int(size.x / 0.17)
	for i in n:
		k.box(M, Vector3(0.12, 0.025, size.y), xf.translated_local(Vector3((float(i) + 0.5) / float(n) * size.x - size.x * 0.5, 0.115, 0.0)), 0.0)

func drum(xf: Transform3D, c := DARK, lying := false) -> void:
	var o := xf
	if lying:
		o = xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.45, 0.29, 0.0))
	steel(PAINT, c * rng.randf_range(0.85, 1.15), 0.45)
	k.turned(S, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.27, 0.02), Vector2(0.29, 0.0), Vector2(0.29, 0.28), Vector2(0.302, 0.30), Vector2(0.29, 0.32), Vector2(0.29, 0.58), Vector2(0.302, 0.60), Vector2(0.29, 0.62), Vector2(0.29, 0.90), Vector2(0.27, 0.88), Vector2(0.0, 0.88)]), o, 18)
	k.small = true
	k.cyl(S, 0.035, 0.035, 0.03, o * Transform3D(Basis.IDENTITY, Vector3(0.17, 0.895, 0.0)), 8)
	k.small = false
	fk.collide_cyl(0.29, 0.9, o * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), "steel")

func jerry(xf: Transform3D) -> void:
	k.small = true
	steel(PAINT, OLIVE * rng.randf_range(0.8, 1.1), 0.35)
	k.box(S, Vector3(0.34, 0.42, 0.15), xf.translated_local(Vector3(0.0, 0.21, 0.0)), 0.03)
	k.box(S, Vector3(0.26, 0.05, 0.03), xf.translated_local(Vector3(0.03, 0.46, 0.0)), 0.01)
	k.cyl(S, 0.03, 0.03, 0.05, xf.translated_local(Vector3(-0.12, 0.44, 0.0)), 7)
	k.small = false

# Something under a sheet, roped down: `size` of what is under it.
func sheeted(xf: Transform3D, size: Vector3, c := DUCK) -> void:
	const N := 10
	cloth(CANVAS, c * rng.randf_range(0.85, 1.05), rng.randf())
	var pts: Array = []
	var sd := rng.randf() * 9.0
	for j in N + 1:
		var row := PackedVector3Array()
		for i in N + 1:
			var u := float(i) / float(N) * 2.0 - 1.0
			var v := float(j) / float(N) * 2.0 - 1.0
			var e := maxf(absf(u), absf(v))
			var fold := 0.05 * sin(u * 9.0 + sd) * cos(v * 8.0 - sd) + 0.03 * sin(u * 17.0 - v * 13.0)
			var y := size.y + fold * 0.7
			var out := 1.0
			if e > 0.72:
				var t := (e - 0.72) / 0.28
				y = lerpf(size.y, 0.02, pow(t, 0.9)) + fold * (1.0 - t)
				out = 1.0 + 0.10 * t + fold * 1.4 * t
			var su := clampf(u / 0.72, -1.0, 1.0)
			var sv := clampf(v / 0.72, -1.0, 1.0)
			row.append(xf * Vector3(su * size.x * 0.5 * out, y, sv * size.z * 0.5 * out))
		pts.append(row)
	_drape(pts, size.x / float(N) * 1.3)
	k.small = true
	steel(STUFF, CORD, 0.5)
	for x: float in [-0.28, 0.28]:
		k.tube(S, PackedVector3Array([xf * Vector3(x * size.x, 0.05, size.z * 0.57), xf * Vector3(x * size.x, size.y + 0.05, size.z * 0.44), xf * Vector3(x * size.x, size.y + 0.07, 0.0), xf * Vector3(x * size.x, size.y + 0.05, -size.z * 0.44), xf * Vector3(x * size.x, 0.05, -size.z * 0.57)]), 0.014, -1.0, 5)
	k.small = false
	solid(size, xf.translated_local(Vector3(0.0, size.y * 0.5, 0.0)), "wood")

# Cloth over a grid of points (rows of them), seen from both sides.
func _drape(pts: Array, step := 0.5, mat := C) -> void:
	var n := pts.size()
	var m := (pts[0] as PackedVector3Array).size()
	var ns: Array = []
	for j in n:
		var row := PackedVector3Array()
		for i in m:
			var u: Vector3 = pts[j][mini(i + 1, m - 1)] - pts[j][maxi(i - 1, 0)]
			var v: Vector3 = pts[mini(j + 1, n - 1)][i] - pts[maxi(j - 1, 0)][i]
			row.append(v.cross(u).normalized())
		ns.append(row)
	for j in n - 1:
		for i in m - 1:
			k.quad_n(mat, pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], pts[j][i], ns[j + 1][i], ns[j + 1][i + 1], ns[j][i + 1], ns[j][i],
				Vector2(i, j + 1) * step, Vector2(i + 1, j + 1) * step, Vector2(i + 1, j) * step, Vector2(i, j) * step)

# ------------------------------------------------------------- hasty works ----

const BAG := Vector3(0.62, 0.165, 0.33)
static var _bag: ArrayMesh

# A filled sandbag, slumped, its neck folded under.
static func _bag_mesh(mat: Material) -> ArrayMesh:
	if _bag == null:
		var v := PackedVector3Array()
		var nm := PackedVector3Array()
		var uv := PackedVector2Array()
		var u2 := PackedVector2Array()
		var ix := PackedInt32Array()
		const A := 7
		const B := 8
		for i in A + 1:
			var x := float(i) / float(A) * 2.0 - 1.0
			var w := pow(maxf(1.0 - pow(absf(x), 5.0), 0.0), 0.5) * 0.92 + 0.08 * (1.0 - absf(x))
			for j in B + 1:
				var a := TAU * float(j) / float(B)
				var c := cos(a)
				var s := sin(a)
				var p := Vector3(x * BAG.x * 0.5, signf(s) * pow(absf(s), 0.62) * BAG.y * 0.5 * maxf(w, 0.16), signf(c) * pow(absf(c), 0.7) * BAG.z * 0.5 * maxf(w, 0.22))
				v.append(p)
				nm.append(Vector3(x * x * x * 1.1, s * 1.5, c * 0.8).normalized())
				uv.append(Vector2(p.x + 0.3, a * 0.07) * 2.3)
				u2.append(Vector2(SACK, 0.5))
		for i in A:
			for j in B:
				var a := i * (B + 1) + j
				ix.append_array([a, a + 1, a + B + 1, a + 1, a + B + 2, a + B + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nm
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = u2
		arr[Mesh.ARRAY_INDEX] = ix
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(25.0, 60.0, [])
		_bag = im.get_mesh()
	_bag.surface_set_material(0, mat)
	return _bag

# A wall of them along xf's x, `long` long and `high` high, two deep at its foot.
func bags(xf: Transform3D, long: float, high: float, deep := 2, hard := true) -> void:
	var rows := maxi(1, roundi(high / (BAG.y * 0.93)))
	for r in rows:
		var d := deep if r < rows - 2 else maxi(1, deep - 1)
		for q in d:
			var n := maxi(1, int(long / (BAG.x * 0.94)))
			for i in n + (1 if r % 2 == 1 else 0):
				var x := (float(i) - float(n - 1) * 0.5 - (0.5 if r % 2 == 1 else 0.0)) * BAG.x * 0.94
				if absf(x) > long * 0.5:
					x = signf(x) * (long * 0.5 - 0.12)
				if r == rows - 1 and rng.randf() < 0.10:
					continue
				var z := (float(q) - float(d - 1) * 0.5) * BAG.z * 0.92 + rng.randf_range(-0.02, 0.02)
				_bags.append(xf * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.09, 0.09), rng.randf_range(-0.05, 0.05))), Vector3(x, (float(r) + 0.5) * BAG.y * 0.93, z)))
	if hard:
		solid(Vector3(long, high, float(deep) * BAG.z * 0.95), xf.translated_local(Vector3(0.0, high * 0.5, 0.0)), "earth")

# Wire bins lined with felt and filled with the hill: `n` in a row along x, each a metre and a bit.
const BIN_W := 1.08
func bins(xf: Transform3D, n: int, high := 1.35) -> void:
	for i in n:
		var o := xf.translated_local(Vector3((float(i) - float(n - 1) * 0.5) * BIN_W, 0.0, 0.0)) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3.ZERO)
		cloth(BIN, Color(0.47, 0.425, 0.335) * rng.randf_range(0.85, 1.08), rng.randf())
		var h := BIN_W * 0.5
		var bulge := 0.05
		for s in 4:
			var b := o * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(s)), Vector3.ZERO)
			k.quad(C, b * Vector3(-h, 0.0, h), b * Vector3(0.0, 0.0, h + bulge), b * Vector3(0.0, high, h + bulge), b * Vector3(-h, high, h), Vector2(0.0, high), Vector2(h, high), Vector2(h, 0.0), Vector2.ZERO)
			k.quad(C, b * Vector3(0.0, 0.0, h + bulge), b * Vector3(h, 0.0, h), b * Vector3(h, high, h), b * Vector3(0.0, high, h + bulge), Vector2(h, high), Vector2(BIN_W, high), Vector2(BIN_W, 0.0), Vector2(h, 0.0))
		k.use(Kit.CORE, Color(0.62, 0.50, 0.38), 0.3)
		var top := [o * Vector3(-h, high - 0.06, h), o * Vector3(h, high - 0.06, h), o * Vector3(h, high - 0.06, -h), o * Vector3(-h, high - 0.06, -h)]
		var mid := o * Vector3(0.04, high + 0.10, -0.03)
		for s in 4:
			k.tri(Kit.STONE, top[s], top[(s + 1) % 4], mid, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.5))
	solid(Vector3(float(n) * BIN_W, high, BIN_W), xf.translated_local(Vector3(0.0, high * 0.5, 0.0)), "earth")

static var _coil: ArrayMesh
static func _coil_mesh(mat: Material) -> ArrayMesh:
	if _coil == null:
		var kit := Kit.new()
		kit.mats = {S: mat}
		kit.of(float(GALV), 0.55)
		kit.col = Color(0.5, 0.5, 0.5)
		var pts := PackedVector3Array()
		var n := 200
		for i in n + 1:
			var t := float(i) / float(n)
			var a := t * TAU * 11.0
			pts.append(Vector3((t - 0.5) * 3.3 + 0.10 * sin(a * 0.5), 0.46 + cos(a) * 0.46, sin(a) * 0.44))
		kit.tube(S, pts, 0.0085, -1.0, 3)
		for i in range(4, n, 5):
			var p := pts[i]
			var d := Vector3(sin(float(i) * 2.1), cos(float(i) * 1.3), sin(float(i) * 3.7)).normalized() * 0.035
			kit.tri(S, p - d, p + d, p + d.cross(Vector3.UP).normalized() * 0.012)
			kit.tri(S, p + d, p - d, p + d.cross(Vector3.UP).normalized() * 0.012)
		var b: RefCounted = kit.bins.values()[0]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_NORMAL] = b.n
		arr[Mesh.ARRAY_TEX_UV] = b.t
		arr[Mesh.ARRAY_TEX_UV2] = b.u
		arr[Mesh.ARRAY_COLOR] = b.c
		arr[Mesh.ARRAY_INDEX] = b.i
		_coil = ArrayMesh.new()
		_coil.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_coil.surface_set_material(0, mat)
	return _coil

# Razor wire along xf's x, `n` coils of it, on pickets: it stops a man, and nothing else.
func coil(xf: Transform3D, n: int) -> void:
	for i in n:
		_coils.append(xf.translated_local(Vector3((float(i) - float(n - 1) * 0.5) * 3.2, 0.0, 0.0)))
	for i in n + 1:
		steel(RUST, Color(0.8, 0.8, 0.8))
		var p := xf * Vector3((float(i) - float(n) * 0.5) * 3.2, 0.0, 0.0)
		k.rod(S, p - Vector3.UP * 0.2, p + Vector3.UP * 1.1, 0.016, -1.0, 5)
	var cs: Variant = fk.collide_box(Vector3(float(n) * 3.2, 0.9, 0.8), xf.translated_local(Vector3(0.0, 0.45, 0.0)), "steel")
	if cs is CollisionShape3D:
		Surfaces.hide(cs)

# A nest: a wall of bags with its ends turned back, what they are fighting it with behind them.
func nest(xf: Transform3D, form: int) -> void:
	k.cell(xf.origin)
	if form == 0:
		bags(xf, 3.6, 1.12)
		bags(xf * at(-1.62, 0.0, -0.92, 90.0), 1.3, 0.96)
		bags(xf * at(1.62, 0.0, -0.92, 90.0), 1.3, 0.96)
		gun(xf * at(0.15, 1.12, -0.08), true)
		crate(xf * at(-0.75, 0.0, -0.72, 8.0), Vector3(0.6, 0.32, 0.36))
	elif form == 1:
		bins(xf, 3)
		bags(xf.translated_local(Vector3(-0.5, 1.35, 0.1)), 1.9, 0.32, 1, false)
		solid(Vector3(1.1, 0.95, 0.8), xf * at(1.0, 0.47, -0.95), "steel")
		crate(xf * at(1.0, 0.0, -0.95, 4.0), Vector3(1.05, 0.5, 0.72))
		crate(xf * at(0.95, 0.5, -0.95, -7.0), Vector3(0.95, 0.44, 0.62), true)
	else:
		bags(xf, 3.4, 1.12)
		bags(xf * at(1.55, 0.0, -0.95, 90.0), 1.4, 1.0)
		stack(xf * at(-0.95, 0.0, -0.78, 3.0), 1, 1, 2, Vector3(1.0, 0.46, 0.7), false, false)
		k.small = true
		jerry(xf * at(0.6, 0.0, -0.6, 70.0))
		jerry(xf * at(0.72, 0.0, -0.86, 82.0))
		k.small = false

# A machine gun on its tripod (`low`: over a wall of bags), its muzzle down +z, its belt in its box.
func gun(xf: Transform3D, low := false) -> void:
	k.small = true
	var y := 0.26 if low else 0.92
	steel(PAINT, Color(0.10, 0.10, 0.105), 0.3)
	for a: float in [25.0, -25.0, 180.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0.0, cos(deg_to_rad(a)))
		k.rod(S, xf * Vector3(0.0, y - 0.05, -0.05), xf * (d * (0.42 if low else 0.7)), 0.018, -1.0, 6)
	k.box(S, Vector3(0.10, 0.14, 0.62), xf.translated_local(Vector3(0.0, y + 0.06, -0.12)), 0.012)
	k.box(S, Vector3(0.12, 0.05, 0.34), xf.translated_local(Vector3(0.0, y + 0.15, -0.06)), 0.01)
	k.cyl(S, 0.036, 0.034, 0.5, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, y + 0.07, 0.42)), 9)
	k.cyl(S, 0.018, 0.018, 0.34, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, y + 0.07, 0.80)), 7)
	k.cyl(S, 0.028, 0.024, 0.09, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, y + 0.07, 1.0)), 7)
	for sx: float in [-0.07, 0.07]:
		k.box(S, Vector3(0.025, 0.14, 0.035), xf.translated_local(Vector3(sx, y + 0.06, -0.47)), 0.008)
	steel(PAINT, OLIVE, 0.3)
	k.box(S, Vector3(0.13, 0.18, 0.26), xf.translated_local(Vector3(-0.17, y - 0.01, 0.0)), 0.01)
	k.small = false

# ------------------------------------------------------------------ lamps ----

# A lamp in a cage on a wall, `xf`'s +z out of it.
func bulkhead(xf: Transform3D, c := EMBER, lights := 0.0) -> void:
	k.small = true
	steel(GALV, Color(0.32, 0.32, 0.32), 0.7)
	k.box(S, Vector3(0.18, 0.26, 0.06), xf.translated_local(Vector3(0.0, 0.0, 0.03)), 0.015)
	steel(LENS, c, 1.0 if not out(xf.origin) else 0.0)
	k.box(S, Vector3(0.10, 0.17, 0.09), xf.translated_local(Vector3(0.0, 0.0, 0.10)), 0.03)
	steel(GALV, Color(0.25, 0.25, 0.25), 0.6)
	for y: float in [-0.06, 0.0, 0.06]:
		k.box(S, Vector3(0.15, 0.010, 0.13), xf.translated_local(Vector3(0.0, y, 0.10)), 0.0)
	k.small = false
	if lights > 0.0 and not out(xf.origin):
		art.lamp(xf * Vector3(0.0, -0.1, 0.55), c, 8.0, lights)

func out(p: Vector3) -> bool:
	return gale and art.ty_hash(p) < 0.5

# A floodlight on a tripod: two lamps on a bar, a cable off it. It looks at `to`.
func flood(p: Vector3, to: Vector3, high := 2.7, beam := true) -> void:
	var d := to - p
	var yaw := atan2(d.x, d.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	var dead := out(p)
	if dead:
		xf = Transform3D(Basis(Vector3.UP, atan2(0.565, 0.825) + (p.x - floorf(p.x)) * 0.8) * Basis(Vector3.RIGHT, 1.46), p + Vector3(0.0, 0.42, 0.0))
	steel(PAINT, OCHRE * 0.9, 0.45)
	for a: float in [0.0, 120.0, 240.0]:
		var e := Vector3(sin(deg_to_rad(a)), 0.0, cos(deg_to_rad(a)))
		k.rod(S, xf * (Vector3.UP * 1.25), xf * (e * 0.72), 0.022, -1.0, 6)
	steel(GALV, Color(0.5, 0.5, 0.5), 0.35)
	k.rod(S, xf * (Vector3.UP * 0.5), xf * (Vector3.UP * high), 0.024, -1.0, 7)
	k.beam(S, xf * Vector3(-0.42, high, 0.0), xf * Vector3(0.42, high, 0.0), 0.04, 0.05, 0.005)
	var tip := atan2(high - (to.y - p.y), Vector2(d.x, d.z).length())
	for sx: float in [-0.30, 0.30]:
		var l := xf * Transform3D(Basis(Vector3.RIGHT, tip), Vector3(sx, high + 0.06, 0.05))
		steel(PAINT, Color(0.13, 0.13, 0.13), 0.3)
		k.box(S, Vector3(0.36, 0.28, 0.14), l, 0.03)
		steel(LENS, COLD, 0.0 if dead else 1.0)
		k.box(S, Vector3(0.30, 0.22, 0.02), l.translated_local(Vector3(0.0, 0.0, 0.072)), 0.01)
	fk.collide_cyl(0.42, 1.4, xf.translated_local(Vector3(0.0, 0.7, 0.0)), "steel")
	if beam and not dead:
		art.spot(xf * Vector3(0.0, high, 0.2), to, COLD, 26.0, 7.0, 36.0)

# A cable along the ground or a wall, through `pts`.
func cable(pts: Array, r := 0.016) -> void:
	k.small = true
	steel(RUBBER, Color.WHITE, 0.5)
	var p := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(2, int(a.distance_to(b) / 0.7))
		for q in n:
			var t := float(q) / float(n)
			var w := a.lerp(b, t)
			p.append(w + Vector3(sin(w.z * 1.7 + w.x) * 0.10, 0.0, cos(w.x * 1.9) * 0.10) * (1.0 if absf(a.y - b.y) < 0.6 else 0.15))
	p.append(pts[pts.size() - 1])
	k.tube(S, p, r, -1.0, 4)
	k.small = false

# The generator that runs them: a box on two wheels, its louvres, its drawbar.
func generator(xf: Transform3D) -> void:
	k.cell(xf.origin)
	steel(PAINT, OLIVE * 1.05, 0.45)
	k.box(S, Vector3(1.25, 1.0, 2.1), xf.translated_local(Vector3(0.0, 1.0, 0.0)), 0.05)
	steel(PAINT, Color(0.12, 0.12, 0.12), 0.4)
	k.box(S, Vector3(1.3, 0.12, 2.3), xf.translated_local(Vector3(0.0, 0.46, 0.0)), 0.02)
	k.beam(S, xf * Vector3(0.0, 0.46, 1.1), xf * Vector3(0.0, 0.40, 2.2), 0.10, 0.10, 0.01)
	k.rod(S, xf * Vector3(0.0, 0.42, 2.0), xf * Vector3(0.0, 0.0, 2.0), 0.035)
	for sx: float in [-1.0, 1.0]:
		_tyre(xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.76, 0.33, -0.15)), sx, 0.33, 0.20)
		k.small = true
		steel(PAINT, Color(0.10, 0.10, 0.10), 0.3, 0.6)
		for q in 7:
			k.box(S, Vector3(0.02, 0.05, 0.8), xf.translated_local(Vector3(sx * 0.632, 0.75 + 0.075 * float(q), -0.35)), 0.0)
		k.small = false
	steel(PAINT, Color(0.10, 0.10, 0.10), 0.5)
	k.rod(S, xf * Vector3(0.35, 1.5, -0.7), xf * Vector3(0.35, 1.95, -0.7), 0.045, -1.0, 8)
	steel(PAINT, Color(0.2, 0.2, 0.2), 0.2)
	k.box(S, Vector3(0.5, 0.42, 0.03), xf.translated_local(Vector3(-0.2, 1.12, 1.06)), 0.01)
	k.small = true
	steel(LENS, Color(0.35, 1.0, 0.45), 0.8)
	k.box(S, Vector3(0.04, 0.04, 0.03), xf.translated_local(Vector3(-0.32, 1.24, 1.08)), 0.01)
	k.small = false
	solid(Vector3(1.6, 1.55, 2.4), xf.translated_local(Vector3(0.0, 0.78, 0.0)))

func _tyre(xf: Transform3D, side: float, r: float, w: float, twin := false) -> void:
	var f0 := k.frame
	k.frame = f0 * xf
	cars._wheel(Vector3.ZERO, side, r, w, 0.0, twin)
	k.frame = f0

# ---------------------------------------------------------------- lorries ----

# One of the Redoubt's lorries, its nose to +z: 7 m, a canvas tilt on hoops
# over a boarded bed, `tilt` false the hoops bare, `down` its tailboard let
# down, `burnt` what is left of one.
func _wheel(at_: Vector3, side: float, r: float, w: float, steer := 0.0, twin := false, burnt := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, steer) * Basis(Vector3.BACK, -side * PI * 0.5), at_)      # (its axle up +y, out of the lorry)
	var hw := w * 0.5
	steel(RUBBER, Color.WHITE, 0.5, 0.8)
	k.turned(S, PackedVector2Array([Vector2(r * 0.62, -hw), Vector2(r * 0.9, -hw), Vector2(r, -hw * 0.62), Vector2(r, hw * 0.62), Vector2(r * 0.9, hw), Vector2(r * 0.66, hw), Vector2(r * 0.62, hw * 0.8)]), xf, 20)
	# (painted with the rest of it, and mud to the nuts: alpha low is how filmed it is)
	steel(BURNT if burnt else PAINT, OLIVE * 0.75, 0.5 if burnt else 0.16, 0.35)
	var deep := -0.35 if twin else 0.35
	k.turned(S, PackedVector2Array([Vector2(r * 0.62, -hw * 0.9), Vector2(r * 0.64, hw * 0.86), Vector2(r * 0.57, hw * 0.8), Vector2(r * 0.5, hw * deep), Vector2(r * 0.24, hw * (deep + 0.15)), Vector2(r * 0.2, hw * (deep + 0.45)), Vector2(0.0, hw * (deep + 0.45))]), xf, 18)
	k.small = true
	steel(TRIM, Color(0.02, 0.02, 0.02), 0.5, 0.5)
	for j in 6:
		var a := TAU * float(j) / 6.0
		k.cyl(S, r * 0.07, r * 0.07, 0.01, xf * Transform3D(Basis.IDENTITY, Vector3(cos(a) * r * 0.38, hw * (deep + 0.09), sin(a) * r * 0.38)), 7)
	k.small = false

func lorry(xf: Transform3D, tilt := true, down := false, burnt := false, lit := false) -> void:
	k.cell(xf.origin)
	var f0 := k.frame
	k.frame = f0 * xf
	cars._body = Cars.BURNT if burnt else Cars.PAINT
	_running(burnt)
	_bed(down, burnt)
	_hoops(tilt, burnt)
	_cab(burnt, lit)
	k.frame = f0
	cars._body = Cars.PAINT
	solid(Vector3(2.4, 1.9, 4.45), xf.translated_local(Vector3(0.0, 1.0, -1.5)))
	solid(Vector3(2.2, 1.05, 4.2), xf.translated_local(Vector3(0.0, 2.45, -1.6)), "wood" if not burnt else "steel")
	solid(Vector3(2.1, 2.55, 1.35), xf.translated_local(Vector3(0.0, 1.38, 1.40)))
	solid(Vector3(2.1, 1.6, 1.5), xf.translated_local(Vector3(0.0, 0.9, 2.75)))

func _skin(burnt: bool, c: Color, chance := 0.28, open := 1.0) -> void:
	steel(BURNT if burnt else PAINT, c, 0.5 if burnt else chance, open)

func _running(burnt: bool) -> void:
	var drop := -0.12 if burnt else 0.0
	# its rails, axles, wheels
	_skin(burnt, Color(0.09, 0.09, 0.09), 0.5, 0.6)
	for x: float in [-0.42, 0.42]:
		k.box(S, Vector3(0.10, 0.22, 6.5), Transform3D(Basis.IDENTITY, Vector3(x, 0.92 + drop, -0.1)), 0.01)
	for z: float in [2.05, -1.35, -2.55]:
		k.rod(S, Vector3(-0.95, 0.52, z), Vector3(0.95, 0.52, z), 0.07, -1.0, 8)
	for s: float in [-1.0, 1.0]:
		_wheel(Vector3(s * 0.98, 0.52, 2.05), s, 0.52, 0.30, 0.16, false, burnt)
		for z: float in [-1.35, -2.55]:
			_wheel(Vector3(s * 1.02, 0.52, z), s, 0.52, 0.28, 0.0, true, burnt)
			_wheel(Vector3(s * 0.71, 0.52, z), s, 0.52, 0.26, 0.0, true, burnt)

func _bed(down: bool, burnt: bool) -> void:
	var drop := -0.12 if burnt else 0.0
	# the bed: floor, sides of boards on steel posts
	_skin(burnt, OLIVE * 0.8)
	k.box(S, Vector3(2.36, 0.10, 4.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.16 + drop, -1.55)), 0.01)
	for s: float in [-1.0, 1.0]:
		for q in 3:
			_skin(burnt, OLIVE * rng.randf_range(0.85, 1.08), 0.3 + 0.2 * rng.randf())
			k.box(S, Vector3(0.05, 0.20, 4.28), Transform3D(Basis.IDENTITY, Vector3(s * 1.18, 1.32 + 0.215 * float(q) + drop, -1.55)), 0.01)
		for q in 5:
			_skin(burnt, OLIVE * 0.7)
			k.box(S, Vector3(0.07, 0.72, 0.07), Transform3D(Basis.IDENTITY, Vector3(s * 1.22, 1.52 + drop, -3.66 + 1.05 * float(q))), 0.008)
		k.box(S, Vector3(0.34, 0.03, 2.9), Transform3D(Basis.IDENTITY, Vector3(s * 1.0, 1.10 + drop, -1.95)), 0.0)
	_skin(burnt, OLIVE * 0.95)
	k.box(S, Vector3(2.3, 0.66, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.52 + drop, 0.60)), 0.01)
	if down:
		k.box(S, Vector3(2.3, 0.05, 0.64), Transform3D(Basis(Vector3.RIGHT, 1.32), Vector3(0.0, 0.86, -3.80)), 0.01)
	else:
		k.box(S, Vector3(2.3, 0.64, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.52 + drop, -3.70)), 0.01)

func _hoops(tilt: bool, burnt: bool) -> void:
	# hoops, and the canvas on them sagging between
	const HOOPS := 5
	for q in HOOPS:
		var z := -3.62 + 4.14 * float(q) / float(HOOPS - 1)
		if burnt and q == 3:
			continue
		_skin(burnt, OLIVE * 0.55, 0.2)
		var sag := (0.22 * sin(float(q) * 2.1)) if burnt else 0.0
		k.tube(S, PackedVector3Array([Vector3(-1.16, 1.85, z), Vector3(-1.15, 2.55, z + sag), Vector3(-0.95, 2.86, z + sag), Vector3(0.0, 2.98 - absf(sag), z + sag * 1.4), Vector3(0.95, 2.86, z + sag), Vector3(1.15, 2.55, z + sag), Vector3(1.16, 1.85, z)]), 0.022, -1.0, 6)
	if tilt and not burnt:
		cloth(CANVAS, DUCK * 0.92, rng.randf())
		var pts: Array = []
		var sec := [Vector2(-1.20, 1.62), Vector2(-1.19, 2.1), Vector2(-1.17, 2.55), Vector2(-0.97, 2.89), Vector2(-0.5, 2.98), Vector2(0.0, 3.01), Vector2(0.5, 2.98), Vector2(0.97, 2.89), Vector2(1.17, 2.55), Vector2(1.19, 2.1), Vector2(1.20, 1.62)]
		for q in 17:
			var z := -3.68 + 4.26 * float(q) / 16.0
			var dip := 0.045 * absf(sin(float(q) / 16.0 * PI * float(HOOPS - 1)))
			var row := PackedVector3Array()
			for p: Vector2 in sec:
				row.append(Vector3(p.x * (1.0 - dip * 0.8), p.y - dip * (1.4 if p.y > 2.7 else 0.0) + (0.03 * sin(float(q) * 1.9) if p.y < 1.7 else 0.0), z))
			pts.append(row)
		_drape(pts, 0.42)
		k.quad(C, Vector3(-1.18, 1.86, 0.60), Vector3(-1.18, 2.55, 0.60), Vector3(1.18, 2.55, 0.60), Vector3(1.18, 1.86, 0.60), Vector2(0, 1), Vector2(0, 0.3), Vector2(2.4, 0.3), Vector2(2.4, 1))
		k.quad(C, Vector3(-1.18, 2.55, 0.60), Vector3(-0.95, 2.88, 0.60), Vector3(0.95, 2.88, 0.60), Vector3(1.18, 2.55, 0.60), Vector2(0, 0.3), Vector2(0.2, 0), Vector2(2.2, 0), Vector2(2.4, 0.3))
		steel(TRIM, Color(0.01, 0.01, 0.01), 0.5, 0.1)
		k.quad(S, Vector3(1.1, 1.85, -3.3), Vector3(-1.1, 1.85, -3.3), Vector3(-1.1, 2.8, -3.3), Vector3(1.1, 2.8, -3.3))

func _cab(burnt: bool, lit: bool) -> void:
	var drop := -0.12 if burnt else 0.0
	# the cab: a bonnet out before it, guards over its front wheels
	_skin(burnt, OLIVE, 0.26)
	k.box(S, Vector3(1.16, 0.62, 1.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.36 + drop, 2.75)), 0.08)
	k.box(S, Vector3(1.24, 0.05, 1.34), Transform3D(Basis(Vector3.RIGHT, 0.05 if not burnt else -0.5), Vector3(0.0, 1.70 + (0.3 if burnt else 0.0), 2.74)), 0.02)
	k.box(S, Vector3(2.16, 0.95, 1.22), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.50 + drop, 1.40)), 0.05)
	for s: float in [-1.0, 1.0]:
		var pr := PackedVector2Array([Vector2(1.38, 0.86), Vector2(1.50, 1.12), Vector2(1.78, 1.20), Vector2(2.4, 1.20), Vector2(2.74, 1.08), Vector2(2.90, 0.80)])
		for q in pr.size() - 1:
			k.beam(S, Vector3(s * 0.93, pr[q].y + drop, pr[q].x), Vector3(s * 0.93, pr[q + 1].y + drop, pr[q + 1].x), 0.46, 0.03, 0.0)
		k.beam(S, Vector3(s * 1.05, 1.95 + drop, 0.84), Vector3(s * 1.0, 2.58 + drop, 0.86), 0.07, 0.09, 0.01, Vector3.BACK)
		k.beam(S, Vector3(s * 1.05, 1.95 + drop, 1.98), Vector3(s * 1.0, 2.58 + drop, 1.80), 0.06, 0.08, 0.01, Vector3.BACK)
		k.small = true
		k.rod(S, Vector3(s * 1.08, 2.0, 1.95), Vector3(s * 1.32, 2.25, 2.0), 0.014)
		k.box(S, Vector3(0.16, 0.26, 0.03), Transform3D(Basis.IDENTITY, Vector3(s * 1.36, 2.28, 2.0)), 0.02)
		steel(LENS if not burnt else BURNT, Color(1.0, 0.92, 0.75), 0.9 if lit else 0.03)
		k.cyl(S, 0.10, 0.10, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.84, 1.36 + drop, 3.10)), 12)
		k.small = false
		_skin(burnt, OLIVE * 0.9)
		k.cyl(S, 0.12, 0.12, 0.16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.84, 1.36 + drop, 3.0)), 12)
	_skin(burnt, OLIVE * 0.92, 0.35)
	k.box(S, Vector3(2.12, 0.07, 1.08), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.62 + drop, 1.33)), 0.03)
	k.box(S, Vector3(2.06, 0.62, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.26 + drop, 0.84)), 0.01)
	k.box(S, Vector3(2.2, 0.22, 0.14), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88 + drop, 3.44)), 0.03)
	if not burnt:
		steel(GLASS, Color.WHITE, 0.12)
		for s: float in [-1.0, 1.0]:
			k.quad(S, Vector3(s * 0.5 - 0.47, 1.99, 1.985), Vector3(s * 0.5 + 0.47, 1.99, 1.985), Vector3(s * 0.5 + 0.45, 2.56, 1.82), Vector3(s * 0.5 - 0.45, 2.56, 1.82), Vector2(0, 0.6), Vector2(0.9, 0.6), Vector2(0.9, 0), Vector2.ZERO)
		_skin(burnt, OLIVE * 0.8)
		k.beam(S, Vector3(0.0, 1.96, 2.0), Vector3(0.0, 2.58, 1.83), 0.05, 0.05, 0.0)
		for s: float in [-1.0, 1.0]:
			lozenge(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.082, 1.52, 1.40)), 0.24)
	k.small = true
	steel(TRIM, Color(0.02, 0.02, 0.02), 0.3, 0.4)
	for q in 9:
		k.box(S, Vector3(0.05, 0.46, 0.03), Transform3D(Basis.IDENTITY, Vector3(-0.44 + 0.11 * float(q), 1.36 + drop, 3.41)), 0.0)
	k.small = false

# ------------------------------------------------------------------ tents ----

# A ridge tent `w` across and `l` long, its end flaps tied back, lit from inside.
func tent(xf: Transform3D, w := 4.4, l := 6.2, lamp := true) -> void:
	k.cell(xf.origin)
	const EAVE := 1.55
	const RIDGE := 2.75
	cloth(CANVAS, DUCK * rng.randf_range(0.92, 1.06), rng.randf())
	var pts: Array = []
	var h := w * 0.5
	for q in 13:
		var t := float(q) / 12.0
		var z := (t - 0.5) * l
		var dip := 0.10 * absf(sin(t * PI * 3.0))
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-h - 0.05, 0.02), Vector2(-h, EAVE * 0.5), Vector2(-h + 0.04, EAVE), Vector2(-h * 0.66, lerpf(EAVE, RIDGE, 0.30)), Vector2(-h * 0.33, lerpf(EAVE, RIDGE, 0.63)), Vector2(0.0, RIDGE),
				Vector2(h * 0.33, lerpf(EAVE, RIDGE, 0.63)), Vector2(h * 0.66, lerpf(EAVE, RIDGE, 0.30)), Vector2(h - 0.04, EAVE), Vector2(h, EAVE * 0.5), Vector2(h + 0.05, 0.02)]:
			var slack := dip * (1.0 - absf(absf(p.x) / h - 0.5) * 2.0) + (dip * 0.5 if absf(p.x) < 0.01 else 0.0)
			row.append(xf * Vector3(p.x, p.y - slack, z))
		pts.append(row)
	_drape(pts, 0.5)
	# its ends: the back shut, the front parted
	for e: float in [-1.0, 1.0]:
		var z := e * l * 0.5
		for s: float in [-1.0, 1.0]:
			var in_ := 0.0 if e < 0.0 else 0.62
			var a := xf * Vector3(s * h, 0.02, z)
			var b := xf * Vector3(s * in_, 0.02, z + e * 0.10 * in_)
			var c := xf * Vector3(s * in_ * 0.35, lerpf(EAVE, RIDGE, 1.0 - in_ * 0.35 / h) - 0.02, z)
			var d := xf * Vector3(s * h, EAVE, z)
			k.quad(C, a, b, c, d, Vector2(0, 2.6), Vector2(h, 2.6), Vector2(h, 0), Vector2(0, 1.1))
			steel(STUFF, CORD, 0.5)
			k.small = true
			k.rod(S, xf * Vector3(s * (h - 0.02), EAVE, z), xf * Vector3(s * (h + 1.0), 0.0, z + e * 0.5), 0.010, -1.0, 4)
			k.rod(S, xf * Vector3(0.0, RIDGE, z), xf * Vector3(0.0, 0.0, z + e * 1.9), 0.010, -1.0, 4)
			k.small = false
			cloth(CANVAS, DUCK, 0.4)
	mason(BOARDS, WOOD * 0.8, 0.4)
	k.rod(M, xf * Vector3(0.0, 0.0, l * 0.5 - 0.12), xf * Vector3(0.0, RIDGE + 0.1, l * 0.5 - 0.12), 0.05, -1.0, 7)
	solid(Vector3(w, EAVE, l), xf.translated_local(Vector3(0.0, EAVE * 0.5, 0.0)), "wood")
	solid(Vector3(w * 0.5, RIDGE - 0.1, l), xf.translated_local(Vector3(0.0, (RIDGE - 0.1) * 0.5, 0.0)), "wood")
	if lamp and not out(xf.origin):
		steel(LENS, WARM, 1.0)
		k.box(S, Vector3(0.12, 0.16, 0.12), xf.translated_local(Vector3(0.0, 2.05, l * 0.28)), 0.03)
		art.lamp(xf * Vector3(0.0, 1.8, l * 0.30), WARM, 9.0, 2.0)

# One still going up: its poles, and the canvas in a heap over the ridge.
func tent_down(xf: Transform3D) -> void:
	k.cell(xf.origin)
	mason(BOARDS, WOOD * 0.85, 0.5)
	for z: float in [-2.4, 2.4]:
		k.rod(M, xf * Vector3(0.0, 0.0, z), xf * Vector3(0.0, 2.6, z), 0.045, -1.0, 7)
	k.rod(M, xf * Vector3(0.0, 2.6, -2.5), xf * Vector3(0.0, 2.6, 2.5), 0.045, -1.0, 7)
	for s: float in [-1.0, 1.0]:
		k.rod(M, xf * Vector3(s * 2.0, 0.0, -2.4), xf * Vector3(s * 2.0, 1.6, -2.4), 0.035, -1.0, 6)
	cloth(CANVAS, DUCK, 0.6)
	var pts: Array = []
	for q in 11:
		var t := float(q) / 10.0
		var row := PackedVector3Array()
		for i in 13:
			var u := float(i) / 12.0
			var a := (u - 0.42) * 5.4
			var y := 2.63 - absf(a) * 1.35 if absf(a) < 1.9 else 0.06
			var x := a * 0.62 if absf(a) < 1.9 else signf(a) * (1.18 + (absf(a) - 1.9) * 0.9)
			var lump := 0.16 * sin(u * 21.0 + t * 9.0) * cos(t * 13.0 - u * 6.0)
			row.append(xf * Vector3(x + lump * 0.4, maxf(y, 0.05) + maxf(lump, 0.0) * (2.0 if y < 0.1 else 0.3), (t - 0.72) * 4.0))
		pts.append(row)
	_drape(pts, 0.42)
	solid(Vector3(3.0, 1.0, 4.4), xf.translated_local(Vector3(0.0, 0.5, -0.4)), "wood")

# ----------------------------------------------------------- the big things ----

# A light twin gun on a cross of legs, its barrels up at the sky, `up` degrees.
func flak(xf: Transform3D, up := 32.0) -> void:
	k.cell(xf.origin)
	steel(PAINT, OLIVE * 0.85, 0.35)
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0.0, cos(deg_to_rad(a)))
		k.beam(S, xf * (d * 0.3 + Vector3.UP * 0.28), xf * (d * 1.75 + Vector3.UP * 0.16), 0.16, 0.14, 0.01)
		k.cyl(S, 0.20, 0.20, 0.06, xf.translated_local(d * 1.75 + Vector3.UP * 0.05), 12)
		k.rod(S, xf * (d * 1.75 + Vector3.UP * 0.05), xf * (d * 1.75 + Vector3.UP * 0.55), 0.03, -1.0, 6)
	k.cyl(S, 0.42, 0.34, 0.6, xf.translated_local(Vector3(0.0, 0.5, 0.0)), 18)
	k.cyl(S, 0.55, 0.55, 0.08, xf.translated_local(Vector3(0.0, 0.82, 0.0)), 20)
	for s: float in [-1.0, 1.0]:
		k.box(S, Vector3(0.08, 0.75, 0.6), xf.translated_local(Vector3(s * 0.42, 1.2, 0.0)), 0.02)
	var g := xf * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(up)), Vector3(0.0, 1.45, 0.0))
	k.box(S, Vector3(0.70, 0.30, 1.0), g.translated_local(Vector3(0.0, 0.0, -0.15)), 0.03)
	for s: float in [-0.2, 0.2]:
		steel(PAINT, Color(0.10, 0.10, 0.105), 0.35)
		k.cyl(S, 0.075, 0.07, 1.1, g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s, 0.0, 0.9)), 12)
		k.cyl(S, 0.036, 0.032, 1.5, g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s, 0.0, 2.1)), 10)
		k.cyl(S, 0.05, 0.06, 0.2, g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s, 0.0, 2.9)), 10)
		steel(PAINT, OLIVE * 0.8, 0.4)
		k.box(S, Vector3(0.12, 0.42, 0.24), g.translated_local(Vector3(s, 0.30, 0.0)), 0.015)
	# its shield, its two seats
	steel(PAINT, OLIVE, 0.4)
	for s: float in [-1.0, 1.0]:
		k.box(S, Vector3(0.62, 0.95, 0.03), xf * Transform3D(Basis(Vector3.UP, -s * 0.25), Vector3(s * 0.68, 1.35, 0.55)), 0.01)
		k.box(S, Vector3(0.36, 0.05, 0.36), xf.translated_local(Vector3(s * 0.66, 0.95, -0.55)), 0.02)
		k.box(S, Vector3(0.36, 0.34, 0.05), xf * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(s * 0.66, 1.16, -0.75)), 0.02)
		k.rod(S, xf * Vector3(s * 0.4, 0.82, -0.2), xf * Vector3(s * 0.66, 0.92, -0.55), 0.03)
	solid(Vector3(1.9, 1.7, 1.9), xf.translated_local(Vector3(0.0, 0.85, 0.0)))

# A mast up in sections on wires, its aerials at its head.
func mast(p: Vector3, high: float, guy := 5.0) -> void:
	k.cell(p)
	steel(GALV, Color(0.52, 0.53, 0.54), 0.4)
	var bent := gale
	var top := p + Vector3(0.0, high, 0.0)
	if bent:
		top = p + Vector3(high * 0.42, high * 0.72, high * 0.16)
	var mid := p + Vector3(0.0, high * 0.45, 0.0)
	for a: float in [0.0, 120.0, 240.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0.0, cos(deg_to_rad(a))) * 0.19
		k.tube(S, PackedVector3Array([p + d, mid + d, top + d * 0.6]), 0.022, -1.0, 5)
	var n := int(high / 0.55)
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var c0 := p.lerp(mid, t0 / 0.45) if t0 < 0.45 else mid.lerp(top, (t0 - 0.45) / 0.55)
		var c1 := p.lerp(mid, t1 / 0.45) if t1 < 0.45 else mid.lerp(top, (t1 - 0.45) / 0.55)
		var a0 := deg_to_rad(120.0 * float(i % 3))
		var a1 := deg_to_rad(120.0 * float((i + 1) % 3))
		k.rod(S, c0 + Vector3(sin(a0), 0.0, cos(a0)) * 0.19, c1 + Vector3(sin(a1), 0.0, cos(a1)) * 0.19, 0.010, -1.0, 4)
	steel(PAINT, Color(0.16, 0.16, 0.16), 0.3)
	for q in 3:
		k.rod(S, top + Vector3(0.0, -0.4 * float(q), 0.0) - Vector3(0.7, 0.0, 0.0), top + Vector3(0.7, -0.4 * float(q), 0.0), 0.014, -1.0, 5)
	k.rod(S, top, top + Vector3(0.0, 1.9, 0.0), 0.014, 0.006, 5)
	steel(LENS, Color(1.0, 0.12, 0.08), 0.9 if not gale else 0.0)
	k.box(S, Vector3(0.10, 0.14, 0.10), Transform3D(Basis.IDENTITY, top + Vector3(0.18, 0.1, 0.0)), 0.03)
	steel(GALV, Color(0.4, 0.4, 0.4), 0.5)
	for a: float in [60.0, 180.0, 300.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0.0, cos(deg_to_rad(a)))
		if not gale or a == 180.0:
			k.wire(S, mid + (top - mid) * 0.8, p + d * guy, 0.25, 0.007, 8)
			k.wire(S, mid, p + d * guy, 0.12, 0.007, 6)
		k.rod(S, p + d * guy - Vector3.UP * 0.1, p + d * guy + Vector3.UP * 0.25, 0.02)
	solid(Vector3(0.6, 3.0, 0.6), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.5, 0.0)))

# A net on poles over something, garnished: corners `c` (round), `up` its middle's height over them.
func net(c: Array, up: float, poles := true) -> void:
	cloth(MESH, Color(0.40, 0.42, 0.28), rng.randf())
	var pts: Array = []
	const N := 10
	for j in N + 1:
		var row := PackedVector3Array()
		for i in N + 1:
			var u := float(i) / float(N)
			var v := float(j) / float(N)
			var p: Vector3 = (c[0] as Vector3).lerp(c[1], u).lerp((c[3] as Vector3).lerp(c[2], u), v)
			var b := 4.0 * u * (1.0 - u) * 4.0 * v * (1.0 - v)
			row.append(p + Vector3(0.0, up * b - 0.28 * (4.0 * u * (1.0 - u)) * (1.0 - b) + 0.10 * sin(u * 15.0 + v * 6.0), 0.0))
		pts.append(row)
	_drape(pts, (c[0] as Vector3).distance_to(c[1]) / float(N))
	if poles:
		mason(BOARDS, WOOD * 0.7, 0.4)
		for q: Vector3 in c:
			var g := Vector3(q.x, Land.height(q.x, q.z), q.z)
			if q.y - g.y < 5.0:
				k.rod(M, g, q, 0.045, -1.0, 6)
				solid(Vector3(0.16, q.y - g.y, 0.16), Transform3D(Basis.IDENTITY, (g + q) * 0.5), "wood")

# A bridge in steel panels from a to b (the ends of its deck), `wide` clear.
func bridge(a: Vector3, b: Vector3, wide := 2.8) -> void:
	k.cell((a + b) * 0.5)
	var l := b - a
	var len := l.length()
	var z := l / len
	var x := Vector3.UP.cross(z).normalized()
	var up := z.cross(x)
	var bs := Basis(x, up, z)
	var mid := (a + b) * 0.5
	fk.collide_box(Vector3(wide + 0.3, 0.3, len + 0.5), Transform3D(bs, mid - up * 0.15), "steel")
	var n := maxi(2, roundi(len / 1.7))
	for s: float in [-1.0, 1.0]:
		var e := x * s * (wide * 0.5 + 0.10)
		fk.collide_box(Vector3(0.12, 1.1, len), Transform3D(bs, mid + e + up * 0.5), "steel")
		steel(PAINT, OLIVE * 0.9, 0.5)
		k.beam(S, a + e + up * 1.02, b + e + up * 1.02, 0.10, 0.09, 0.008, up)
		k.beam(S, a + e - up * 0.32, b + e - up * 0.32, 0.12, 0.12, 0.008, up)
		for i in n + 1:
			var p := a + l * float(i) / float(n) + e
			k.beam(S, p - up * 0.36, p + up * 1.02, 0.07, 0.09, 0.0, z)
			if i < n:
				var q := a + l * float(i + 1) / float(n) + e
				if i % 2 == 0:
					k.beam(S, p - up * 0.3, q + up * 1.0, 0.05, 0.06, 0.0, x)
				else:
					k.beam(S, p + up * 1.0, q - up * 0.3, 0.05, 0.06, 0.0, x)
	for i in n + 1:
		steel(PAINT, OLIVE * 0.7, 0.55, 0.7)
		var p := a + l * float(i) / float(n)
		k.beam(S, p - x * (wide * 0.5 + 0.16) - up * 0.30, p + x * (wide * 0.5 + 0.16) - up * 0.30, 0.09, 0.14, 0.0, up)
	var m := int(len / 0.235)
	for i in m:
		var t := (float(i) + 0.5) / float(m)
		mason(BOARDS, WOOD * rng.randf_range(0.65, 1.02), rng.randf())
		k.box(M, Vector3(wide + 0.1, 0.06, 0.215), Transform3D(bs, a + l * t - up * (0.03 + 0.008 * rng.randf())), 0.006)

# One of the shells its first men came down in: opened and empty, its petals on the ground.
func shell(p: Vector3, lean: Vector3, turn: float) -> void:
	var ax := (Vector3.UP * cos(lean.length()) + lean.normalized() * sin(lean.length())).normalized() if lean.length() > 0.01 else Vector3.UP
	var o := Transform3D(DropShell._axis_basis(ax) * Basis(Vector3.UP, turn), p)
	var parts: Dictionary = DropShell._parts()
	for key: String in parts["body"]:
		_shell_bit(key, parts["body"][key], o)
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * float(i)
		var hinge := Vector3(DropShell.R * sin(a), DropShell.HINGE + 0.012 - DropShell.BURY, DropShell.R * cos(a))
		# (each has fallen open until it met the ground, as they do in play: dropshell.gd `_solve_petals`)
		var th := 0.35
		var down := false
		while th < DropShell.OPEN_MAX + 0.25 and not down:
			th += 0.04
			for c: Vector3 in DropShell._tips():
				var q := o * (Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, th), hinge) * c)
				down = down or q.y < Land.height(q.x, q.z) + 0.10
		var pv := o * Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, th), hinge)
		for key: String in parts["petal"]:
			_shell_bit(key, parts["petal"][key], pv)
	fk.collide_cyl(DropShell.R, 2.5, o * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), "steel")
	fk.collide_cyl(0.5, 4.0, o * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.2, 0.0)), "steel")
	crater(p.x, p.z, 3.4, false)

var _shell_st := {}
func _shell_bit(key: String, mesh: Mesh, xf: Transform3D) -> void:
	if not _shell_st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_shell_st[key] = st
	(_shell_st[key] as SurfaceTool).append_from(mesh, 0, xf)

# Where something came down on the hill: burnt, and the earth thrown out of it.
func crater(x: float, z: float, r: float, deep := true) -> void:
	art.ground.dab(Color.WHITE, x, z, r * 1.7, 0.75, true)
	art.ground.dab(Color.WHITE, x, z, r * 0.8, 1.0, true)
	art.ground.dab(Land.EARTH, x, z, r * 1.25, 0.95)
	var c := Land.on(x, z)
	k.cell(c)
	var n := int(r * 9.0)
	for i in n:
		var a := rng.randf() * TAU
		var d := r * (rng.randf_range(0.62, 0.95) if rng.randf() < 0.75 else rng.randf_range(0.95, 1.9))
		var s := rng.randf_range(0.12, 0.46) * (1.0 if d < r else 0.55)
		var q := Land.on(x + cos(a) * d, z + sin(a) * d, s * 0.12)
		k.small = s < 0.2
		k.use(Kit.CORE, Color(0.42, 0.33, 0.25) * rng.randf_range(0.7, 1.1), 0.3)
		k.put(Kit.STONE, Kit.stones()[rng.randi() % Kit.LUMPS], Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())) * Basis.from_scale(Vector3(s * 1.5, s * 0.8, s * 1.2)), q))
	k.small = false

# ------------------------------------------------------------- set down ----

func build() -> void:
	_terrace()
	_glacis()
	_outer()
	_ward()
	_walls()
	_finish()

const Y := Land.CAMP_Y

func _terrace() -> void:
	# lorries: one being emptied, one with its hood off, one across the way in
	lorry(at(17.5, Y, 151.5, 196.0), true, true)
	stack(at(15.6, Y, 157.4, 14.0), 2, 1, 2, Vector3(1.0, 0.5, 0.7))
	crate(at(18.6, Y, 157.0, 40.0), Vector3(1.0, 0.5, 0.7))
	lorry(at(-29.0, Y, 148.0, 158.0), false)
	stack(at(-28.0, Y + 1.21, 149.9, 158.0), 1, 2, 1, Vector3(1.3, 0.5, 0.8), true, false)
	lorry(at(33.5, Y, 160.5, 262.0), true, false, false, true)
	# tents
	if gale:
		tent_down(at(-22.5, Y, 159.0, 10.0))
		tent_down(at(22.5, Y, 164.5, 95.0))
	else:
		tent(at(-22.5, Y, 159.0, 10.0))
		tent(at(22.5, Y, 164.8, 95.0), 4.0, 5.4)
	tent_down(at(-35.5, Y, 156.0, -15.0))
	# the way in: a boom between two walls of bags, a lamp, nobody on it
	for sd: float in [-1.0, 1.0]:
		k.cell(Vector3(sd * 7.0, Y, 144.0))
		bags(at(sd * 7.0, Y, 144.0), 3.4, 1.1)
		bags(at(sd * 5.45, Y, 145.2, 90.0), 1.6, 1.1)
	gun(at(-7.2, Y + 1.1, 143.95, 180.0), true)
	steel(PAINT, DARK, 0.4)
	k.box(S, Vector3(0.24, 1.1, 0.24), at(4.55, Y + 0.55, 143.2), 0.02)
	var up := 1.05
	for i in 9:
		steel(PAINT, BONE * 0.8 if i % 2 == 0 else Color(0.30, 0.12, 0.09), 0.6)
		var d := Vector3(-cos(up), sin(up), 0.0)
		k.rod(S, Vector3(4.55, Y + 1.05, 143.2) + d * 0.8 * float(i), Vector3(4.55, Y + 1.05, 143.2) + d * 0.8 * float(i + 1), 0.045, -1.0, 8)
	steel(PAINT, DARK, 0.5)
	k.box(S, Vector3(0.7, 0.4, 0.3), Transform3D(Basis(Vector3.BACK, -up), Vector3(4.55 + 0.45, Y + 0.55, 143.2)), 0.03)
	solid(Vector3(0.6, 1.2, 0.5), at(4.75, Y + 0.6, 143.2))
	# bins and wire along the terrace's edge, with ways left through
	for b: Array in [[-36.3, 3], [-22.3, 3], [15.7, 3], [41.6, 3]]:
		k.cell(Vector3(b[0], Y, 141.5))
		bins(at(b[0], Y, 141.5, rng.randf_range(-4.0, 4.0)), b[1])
	for c: Array in [[-12.6, 1, 2.0], [26.0, 2, -3.0], [-29.4, 1, 4.0]]:
		coil(at(c[0], Y, 141.3, c[2]), c[1])
	bins(at(-46.0, Y, 152.0, 65.0), 3)
	stack(at(-10.6, Y, 150.2, 24.0), 2, 2, 2, Vector3(1.0, 0.52, 0.7))
	sheeted(at(33.0, Y, 151.0, -18.0), Vector3(2.4, 1.35, 1.7))
	stack(at(-27.4, Y, 155.2, 12.0), 1, 2, 2, Vector3(1.2, 0.6, 0.8), true)
	for d: Array in [[-16.0, 160.4, 0], [-15.36, 160.6, 0], [-15.7, 161.1, 0], [-16.4, 161.0, 0], [-17.3, 159.9, 1], [11.5, 158.2, 0], [12.15, 158.3, 0], [11.8, 158.9, 0]]:
		drum(at(d[0], Y, d[1], rng.randf() * 360.0), OCHRE * 0.55 if rng.randf() < 0.3 else DARK, d[2] == 1)
	for j in 7:
		jerry(at(13.3 + 0.2 * float(j % 4), Y, 158.4 + 0.42 * float(j / 4), 86.0))
	flood(Vector3(-13.0, Y, 146.0), Vector3(-2.0, Y + 0.5, 128.0), 3.4)
	flood(Vector3(10.4, Y, 149.0), Vector3(19.0, -2.0, 128.0), 3.4)
	generator(at(-17.5, Y, 148.4, 100.0))
	cable([Vector3(-16.4, Y + 0.03, 148.0), Vector3(-14.5, Y + 0.03, 147.0), Vector3(-13.0, Y + 0.03, 146.2)])
	cable([Vector3(-16.4, Y + 0.03, 148.3), Vector3(-8.0, Y + 0.03, 148.0), Vector3(4.0, Y + 0.03, 148.6), Vector3(10.2, Y + 0.03, 149.2)])
	cable([Vector3(-17.2, Y + 0.03, 149.3), Vector3(-19.0, Y + 0.03, 154.0), Vector3(-21.5, Y + 0.03, 156.6)])
	fire(Vector3(-12.0, Y, 156.0), 0.9)
	for t: Array in [[-3.0, 172.0, -1.5, 150.0], [1.5, 174.0, 0.4, 146.0], [16.5, 160.0, 12.0, 172.0], [-28.0, 152.0, -20.0, 166.0]]:
		ruts(Vector2(t[0], t[1]), Vector2(t[2], t[3]))

# Two wheels' worth of mud pressed into the ground from a to b.
func ruts(a: Vector2, b: Vector2) -> void:
	var side := (b - a).normalized().orthogonal() * 0.95
	for s: float in [-1.0, 1.0]:
		art.ground.trail(Land.EARTH, [a + side * s, a.lerp(b, 0.5) + side * s + side * 0.5, b + side * s], 0.55, 1.0, 0.05)

func _glacis() -> void:
	# the first of them came down here
	shell(Land.on(-57.0, 125.0), Vector3(0.10, 0.0, -0.22), 0.4)
	shell(Land.on(47.0, 128.5), Vector3(-0.16, 0.0, -0.18), 1.3)
	# one lorry that did not get up it
	lorry(ground(-29.5, 126.5, 208.0, true), false, false, true)
	art.ground.dab(Color.WHITE, -29.5, 126.5, 5.5, 0.95, true)
	for c: Array in [[-40.0, 118.0, 2.6], [30.0, 131.0, 2.2], [58.0, 119.0, 2.8], [-12.0, 132.0, 1.9], [72.0, 124.0, 2.4], [-74.0, 121.0, 2.6], [9.0, 134.5, 1.5], [-22.0, 113.0, 1.8]]:
		crater(c[0], c[1], c[2])
	# wire on the way up, cut where the road goes through
	coil(ground(31.5, 121.0, 8.0), 2)
	coil(ground(-34.0, 134.5, -10.0), 1)
	bins(ground(27.5, 124.5, 40.0), 2)
	bags(ground(-10.6, 134.0, 24.0), 3.0, 0.95)
	# the bank across the ditch: pipes in bundles under it, steel mats on it
	for z: float in [105.5, 107.6, 109.6, 111.6, 113.6]:
		steel(RUST, Color(0.7, 0.7, 0.7))
		for x: float in [-1.0, 1.0]:
			k.cyl(S, 0.42, 0.42, 1.7, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(Land.FORK + x * 5.0, -1.55, z)), 14, false)
	for i in 8:
		var z := 103.4 + 1.95 * float(i)
		for x: float in [-1.0, 1.0]:
			steel(GALV, Color(0.34, 0.33, 0.31), 0.85)
			var p := Land.on(Land.FORK + x * 0.95, z, 0.035)
			k.box(S, Vector3(0.95, 0.03, 1.9), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)) * Basis(Vector3.RIGHT, -atan2(Land.height(Land.FORK, z + 0.9) - Land.height(Land.FORK, z - 0.9), 1.8)), p), 0.0)
			k.small = true
			steel(TRIM, Color(0.03, 0.025, 0.02), 0.4, 0.4)
			for q in 9:
				for e in 3:
					k.box(S, Vector3(0.16, 0.034, 0.10), Transform3D(Basis.IDENTITY, p + Vector3((float(e) - 1.0) * 0.29, 0.001, (float(q) - 4.0) * 0.205)), 0.0)
			k.small = false

func _outer() -> void:
	# the gate: its leaves blown in off their pins, what is left of the grille over it
	k.cell(Vector3(0.0, 0.0, 88.0))
	for g: Array in [[Vector3(-2.4, 0.075, 83.4), 24.0], [Vector3(4.4, 0.075, 81.4), -58.0]]:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(g[1]))) * Basis(Vector3.RIGHT, PI * 0.5), g[0] as Vector3)
		solid(Vector3(3.84, 4.7, 0.13), xf, "wood")
		mason(BOARDS + 3.0, Color(0.30, 0.25, 0.20), 0.6)
		for i in 9:
			var h := 5.2 - 0.9 * absf(sin(float(i) * 1.9)) * (1.0 if i > 4 else 0.3)
			k.box(M, Vector3(0.40, h, 0.13), xf.translated_local(Vector3(-1.72 + 0.43 * float(i), h * 0.5 - 2.6, 0.0)), 0.008)
		steel(RUST, Color(0.6, 0.6, 0.6))
		for y: float in [-1.9, -0.2, 1.5]:
			k.box(S, Vector3(3.7, 0.18, 0.05), xf.translated_local(Vector3(0.0, y, -0.09)), 0.0)
			for i in 6:
				k.box(S, Vector3(0.11, 0.11, 0.06), xf.translated_local(Vector3(-1.6 + 0.64 * float(i), y, -0.12)), 0.02)
	steel(RUST, Color(0.75, 0.75, 0.75))
	for i in 9:
		var x := -3.4 + 0.85 * float(i)
		var foot := 3.5 + 0.5 * sin(float(i) * 2.3) + (0.6 if i in [3, 4, 5] else 0.0)
		k.tube(S, PackedVector3Array([Vector3(x, 6.6, 92.6), Vector3(x, 4.6, 92.6), Vector3(x + 0.10 * sin(float(i) * 3.0), foot, 92.6 - (0.5 if i in [3, 4, 5] else 0.12))]), 0.045, 0.02, 6)
	for y: float in [4.7, 5.5, 6.3]:
		k.box(S, Vector3(7.2, 0.09, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, y, 92.66)), 0.0)
	for sd: float in [-1.0, 1.0]:
		bags(at(sd * 5.0, 0.0, 86.0), 4.6, 1.15)
	# where they mean to hold it from
	nest(at(-24.0, 0.0, 84.0, 0.0), 0)
	nest(at(36.0, 0.0, 85.4, 12.0), 1)
	nest(at(-38.5, 0.0, 83.6, -14.0), 2)
	nest(at(54.0, 0.0, 77.0, 70.0), 2)
	nest(at(-14.0, 0.0, 80.4, 20.0), 1)
	nest(at(16.0, 0.0, 81.0, -16.0), 0)
	# the wall that came down on them
	for h: Array in [[Vector3(46.0, 0.0, 76.0), Vector2(5.0, 3.0), 2.2], [Vector3(-45.0, 0.0, 75.6), Vector2(5.5, 3.1), 2.6]]:
		if gale and (h[0] as Vector3).x < 0.0:
			continue
		heap(h[0], h[1], h[2])
	# a lorry got in as far as this, under a net; stores off it
	lorry(at(67.0, 0.0, 80.4, 92.0), true, true)
	net([Vector3(60.5, 3.7, 84.6), Vector3(72.4, 3.7, 84.6), Vector3(72.4, 3.9, 76.2), Vector3(60.5, 3.9, 76.2)], 0.7)
	stack(at(60.2, 0.0, 80.6, 90.0), 2, 1, 2, Vector3(1.0, 0.5, 0.7))
	stack(at(11.0, 0.0, 74.9, 0.0), 2, 1, 3, Vector3(1.0, 0.5, 0.75))
	sheeted(at(14.6, 0.0, 75.0, 3.0), Vector3(1.9, 1.25, 1.4))
	stack(at(-10.6, 0.0, 74.9, 2.0), 1, 1, 2, Vector3(1.3, 0.62, 0.9), true)
	reel(at(-14.4, 0.0, 75.0, 20.0), false)
	reel(at(-63.0, 0.0, 82.0, 74.0), true)
	generator(at(-63.5, 0.0, 77.0, 82.0))
	cable([Vector3(-62.4, 0.03, 76.6), Vector3(-56.0, 0.03, 74.6), Vector3(-52.0, 0.03, 75.0), Vector3(-39.0, 0.03, 74.4)])
	cable([Vector3(-62.4, 0.03, 77.4), Vector3(-58.0, 0.03, 80.0), Vector3(-53.0, 0.03, 80.6)])
	flood(Vector3(-52.6, 0.0, 80.8), Vector3(-30.0, 0.0, 80.0), 3.0)
	flood(Vector3(-4.6, 0.0, 74.6), Vector3(1.5, 0.0, 90.0), 3.0)
	flood(Vector3(42.0, 0.0, 84.2), Vector3(60.0, 0.5, 78.0), 3.0)
	cable([Vector3(-39.0, 0.03, 74.4), Vector3(-20.0, 0.03, 75.6), Vector3(-5.0, 0.03, 74.6), Vector3(10.0, 0.03, 73.9), Vector3(18.0, 0.03, 76.0), Vector3(30.0, 0.03, 79.0), Vector3(41.8, 0.03, 84.0)])
	shell(Vector3(-73.5, 0.0, 78.0), Vector3(0.06, 0.0, 0.10), 0.2)
	fire(Vector3(-8.4, 0.0, 78.8), 1.35)
	for p: Vector3 in [Vector3(-46.0, 0.0, 84.6), Vector3(46.0, 0.0, 83.0)]:
		fire(p, 1.15)
	# caged lamps along the walls, a wire between them
	for sd: float in [-1.0, 1.0]:
		for x: float in [12.0, 16.0]:
			bulkhead(Transform3D(Basis(Vector3.UP, PI), Vector3(sd * x if x < 14.0 else sd * 24.6, 3.5, 89.98)), EMBER, 1.5 if x < 14.0 else 0.0)
		for x: float in [17.4, 41.0, 56.0]:
			bulkhead(Transform3D(Basis.IDENTITY, Vector3(sd * x, 7.0, 69.52)), EMBER, 0.0)
	bulkhead(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-3.98, 3.0, 91.6)), COLD, 0.0)
	art.lamp(Vector3(0.0, 4.6, 91.4), Color(1.0, 0.82, 0.6), 9.0, 1.6)
	stores()

# What is in the arches under the stairs already (all but the last: it is the way
# round the corner bastion's prow, with a lamp in it).
func stores() -> void:
	for sd: float in [-1.0, 1.0]:
		bulkhead(Transform3D(Basis(Vector3.UP, PI), Vector3(sd * 74.0, 2.5, 89.95)), WARM, 1.2)
		for b: Array in [[12.4, 0], [17.8, 1], [23.2, 2]]:
			var x := sd * (44.0 + float(b[0]))
			var o := at(x, 0.0, 88.3, rng.randf_range(-4.0, 4.0))
			k.cell(o.origin)
			match int(b[1]):
				0:
					stack(o, 3, 2, 3, Vector3(1.15, 0.52, 0.95))
				1:
					stack(o.translated_local(Vector3(0.0, 0.0, 0.2)), 2, 2, 4, Vector3(1.55, 0.44, 1.2), true)
				2:
					for i in 4:
						for j in 2:
							drum(o * at(-1.05 + 0.7 * float(i), 0.0, -0.5 + 0.75 * float(j), 20.0 * float(i)), DARK if i % 3 else OCHRE * 0.6)
					solid(Vector3(3.0, 0.9, 1.6), o.translated_local(Vector3(0.0, 0.45, -0.1)))
			if int(b[1]) != 1:
				bulkhead(Transform3D(Basis(Vector3.UP, PI), Vector3(x + 1.2, 2.5, 89.95)), EMBER, 0.9 if sd > 0.0 or int(b[1]) == 2 else 0.0)

func _ward() -> void:
	bags(at(-0.0, 0.0, 63.0), 13.6, 1.15)
	bags(at(0.0, 0.0, 45.6), 9.6, 1.0)
	barricade(at(-6.0, 0.0, 58.4), 7.0)
	# the command post: canvas on six poles, a map on a table, sets on another
	var o := at(0.0, 0.0, 52.4)
	k.cell(o.origin)
	if not gale:
		cloth(CANVAS, DUCK * 1.05, 0.3)
		var pts: Array = []
		for j in 9:
			var v := float(j) / 8.0
			var row := PackedVector3Array()
			for i in 15:
				var u := float(i) / 14.0
				var ridge := 1.0 - absf(v - 0.5) * 2.0
				var span := 0.10 * absf(sin(u * PI * 2.0)) * (0.4 + 0.6 * (1.0 - ridge))
				var hem := 0.0 if j > 0 and j < 8 else -0.10
				row.append(o * Vector3((u - 0.5) * 9.2, 3.12 + 0.62 * ridge - span + hem, (v - 0.5) * 6.4))
			pts.append(row)
		_drape(pts, 0.65)
	for x: float in [-4.4, 0.0, 4.4]:
		for z: float in [-3.0, 3.0]:
			if gale and x == 0.0:
				continue
			mason(BOARDS, WOOD * 0.8, 0.5)
			k.rod(M, o * Vector3(x, 0.0, z), o * Vector3(x, 3.1, z), 0.045, -1.0, 7)
			solid(Vector3(0.14, 3.1, 0.14), o * at(x, 1.55, z), "wood")
			steel(STUFF, CORD, 0.5)
			k.small = true
			k.rod(S, o * Vector3(x, 3.08, z), o * Vector3(x * 1.12, 0.0, z * 1.75), 0.009, -1.0, 4)
			k.small = false
	if gale:
		cloth(CANVAS, DUCK, 0.4)
		var pts: Array = []
		for j in 8:
			var row := PackedVector3Array()
			for i in 12:
				var u := float(i) / 11.0
				var v := float(j) / 7.0
				row.append(o * Vector3(-4.4 + 6.4 * u, lerpf(3.0, 0.12, pow(u, 0.55)) + 0.18 * sin(u * 9.0 + v * 5.0) * u, -2.9 + 5.6 * v + 0.4 * sin(u * 5.0)))
			pts.append(row)
		_drape(pts, 0.55)
	table(o * at(0.4, 0.0, 0.7, 4.0), Vector2(2.3, 1.15))
	map_sheet(o * at(0.4, 0.86, 0.7, 4.0))
	table(o * at(-3.0, 0.0, -0.9, 90.0), Vector2(2.0, 0.75))
	radio(o * at(-3.0, 0.84, -1.4, 90.0))
	radio(o * at(-3.0, 0.84, -0.55, 90.0))
	stack(o * at(3.3, 0.0, -1.7, 90.0), 2, 1, 2, Vector3(1.0, 0.5, 0.65))
	crate(o * at(1.4, 0.0, 1.9, 20.0), Vector3(0.55, 0.42, 0.4), true)
	crate(o * at(-1.0, 0.0, 1.7, -14.0), Vector3(0.55, 0.42, 0.4), true)
	if not gale:
		steel(LENS, WARM, 1.0)
		k.turned(S, PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.07, 0.04), Vector2(0.06, 0.12), Vector2(0.02, 0.16)]), o * at(0.4, 2.62, 0.7), 10)
		steel(PAINT, DARK, 0.3)
		k.turned(S, PackedVector2Array([Vector2(0.24, 0.10), Vector2(0.06, 0.22), Vector2(0.0, 0.24)]), o * at(0.4, 2.60, 0.7), 14)
		k.rod(S, o * Vector3(0.4, 2.84, 0.7), o * Vector3(0.4, 3.6, 0.7), 0.008, -1.0, 4)
		art.lamp(o * Vector3(0.4, 2.45, 0.7), WARM, 8.5, 2.2)
	mast(Vector3(9.6, 0.0, 47.2), 15.0, 4.6)
	cable([o * Vector3(-3.0, 0.9, -1.4), o * Vector3(-3.4, 0.03, -2.4), Vector3(2.0, 0.03, 47.3), Vector3(9.4, 0.03, 47.0)])
	generator(at(-13.8, 0.0, 47.0, 95.0))
	cable([Vector3(-12.6, 0.03, 47.3), Vector3(-7.0, 0.03, 50.6), Vector3(-3.4, 0.03, 51.2)])
	stack(at(-8.6, 0.0, 49.8, 14.0), 2, 2, 3, Vector3(1.05, 0.46, 0.8))
	for d: Array in [[12.0, 54.0], [13.0, 53.4], [12.7, 54.3]]:
		drum(at(d[0], 0.0, d[1]))
	flood(Vector3(-17.4, 0.0, 51.0), Vector3(-2.0, 0.0, 60.0), 3.0)
	flood(Vector3(17.6, 0.0, 49.4), Vector3(30.0, 0.6, 62.0), 3.0)
	cable([Vector3(-14.8, 0.03, 47.4), Vector3(-17.0, 0.03, 50.6)])
	cable([Vector3(9.6, 0.03, 47.0), Vector3(17.2, 0.03, 49.2)])
	nest(at(-38.0, 0.0, 58.6, 0.0), 1)
	nest(at(41.0, 0.0, 58.4, -10.0), 0)
	nest(at(-21.5, 0.0, 45.6, 24.0), 2)
	nest(at(23.0, 0.0, 45.0, -20.0), 1)
	platform(Rect2(-35.0, 49.0, 10.0, 8.0), 2.2)
	platform(Rect2(25.0, 49.0, 10.0, 8.0), 1.8)
	flak(at(-30.0, 2.2, 53.0, 28.0), 34.0)
	flak(at(30.0, 1.8, 53.0, -24.0), 41.0)
	stack(at(-27.0, 2.2, 50.8, 0.0), 1, 1, 2, Vector3(0.95, 0.42, 0.6), false, false)
	stack(at(33.0, 1.8, 55.2, 90.0), 1, 1, 2, Vector3(0.95, 0.42, 0.6), false, false)
	for p: Vector3 in [Vector3(-46.0, 0.0, 50.0), Vector3(50.0, 0.0, 49.0), Vector3(-15.0, 0.0, 56.6), Vector3(16.5, 0.0, 58.4)]:
		fire(p, 1.1)
	sheeted(at(52.0, 0.0, 55.0, 80.0), Vector3(2.2, 1.3, 1.5))
	stack(at(-52.0, 0.0, 56.0, 100.0), 2, 1, 2, Vector3(1.1, 0.55, 0.8), true)
	reel(at(47.0, 0.0, 61.8, 30.0), true)
	for sd: float in [-1.0, 1.0]:
		for x: float in [9.9, 23.1]:
			bulkhead(Transform3D(Basis.IDENTITY, Vector3(sd * x, 3.6, 41.96)), EMBER, 1.3 if x > 12.0 else 0.0)
	if not gale:
		bridge(Vector3(20.0, 20.0, 90.1), Vector3(20.0, 15.0, 69.7))

func _walls() -> void:
	# up on the outer wall: guns in the gaps, lamps over the glacis
	for g: Array in [[-35.8, 20.0, 93.4, 0.0], [39.0, 20.0, 93.1, 0.0], [76.3, 20.0, 93.4, 0.0]]:
		var o := at(g[0], g[1], g[2], g[3])
		k.cell(o.origin)
		bags(o, 2.8, 0.95, 2, true)
		gun(o.translated_local(Vector3(0.0, 0.95, -0.05)), true)
		crate(o * at(1.0, 0.0, -0.8, 12.0), Vector3(0.6, 0.32, 0.36))
	for sd: float in [-1.0, 1.0]:
		searchlight(Vector3(sd * 62.0, 20.0, 95.6), Vector3(sd * 34.0, -6.0, 146.0))
	k.cell(Vector3(-20.0, 20.0, 92.0))
	sheeted(at(-26.5, 20.0, 91.4, 0.0), Vector3(1.8, 1.0, 1.2))
	stack(at(46.0, 20.0, 91.6, 4.0), 2, 1, 2, Vector3(0.95, 0.42, 0.62))
	stack(at(-52.0, 20.0, 91.7, -4.0), 1, 1, 3, Vector3(0.95, 0.42, 0.62))
	stack(at(-30.0, 15.0, 68.0, 4.0), 2, 1, 1, Vector3(0.95, 0.42, 0.62))
	# a net off the middle wall's head, let down over its battlements
	net([Vector3(-20.0, 15.7, 70.2), Vector3(-8.6, 15.7, 70.2), Vector3(-8.6, 9.2, 71.6), Vector3(-20.0, 8.4, 71.9)], 0.0, false)
	net([Vector3(-58.0, 20.7, 94.8), Vector3(-44.0, 20.7, 94.8), Vector3(-44.5, 13.2, 96.4), Vector3(-57.0, 12.0, 96.8)], 0.0, false)
	# its own colours, over the gate it came in by
	banner(Vector3(10.0, 18.6, 98.36), 2.3, 8.6)
	mast(Vector3(3.6, 24.6, 92.0), 11.0, 3.4)
	k.cell(Vector3(0.0, 8.0, 113.0))
	bags(at(0.0, 8.0, 116.6, 0.0), 4.4, 0.9)
	gun(at(0.0, 8.9, 116.6), true)
	stack(at(-2.6, 8.0, 113.2, 20.0), 2, 1, 2, Vector3(0.95, 0.42, 0.62))

func banner(top: Vector3, wide: float, long: float) -> void:
	k.cell(top)
	steel(GALV, Color(0.4, 0.4, 0.4), 0.5)
	k.rod(S, top - Vector3(wide * 0.56, 0.0, 0.0), top + Vector3(wide * 0.56, 0.0, 0.0), 0.03)
	cloth(BANNER, Color(0.115, 0.110, 0.110), 0.5)
	const N := 14
	for i in N:
		var y0 := -long * float(i) / float(N)
		var y1 := -long * float(i + 1) / float(N)
		for j in 4:
			var x0 := (float(j) / 4.0 - 0.5) * wide
			var x1 := (float(j + 1) / 4.0 - 0.5) * wide
			k.quad(C, top + Vector3(x0, y1, 0.0), top + Vector3(x1, y1, 0.0), top + Vector3(x1, y0, 0.0), top + Vector3(x0, y0, 0.0),
				Vector2(x0 / wide + 0.5, -y1 / long), Vector2(x1 / wide + 0.5, -y1 / long), Vector2(x1 / wide + 0.5, -y0 / long), Vector2(x0 / wide + 0.5, -y0 / long))

# A searchlight on its stand, looking down at `to`.
func searchlight(p: Vector3, to: Vector3) -> void:
	k.cell(p)
	var d := (to - p).normalized()
	var yaw := atan2(d.x, d.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	steel(PAINT, OLIVE * 0.8, 0.4)
	k.cyl(S, 0.5, 0.42, 0.22, xf.translated_local(Vector3(0.0, 0.11, 0.0)), 16)
	for s: float in [-1.0, 1.0]:
		k.beam(S, xf * Vector3(s * 0.46, 0.2, 0.0), xf * Vector3(s * 0.46, 1.42, 0.0), 0.07, 0.16, 0.01, Vector3.BACK)
	var l := xf * Transform3D(Basis(Vector3.RIGHT, -asin(d.y)), Vector3(0.0, 1.36, 0.0)) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	k.turned(S, PackedVector2Array([Vector2(0.0, -0.36), Vector2(0.24, -0.32), Vector2(0.40, -0.16), Vector2(0.42, 0.30), Vector2(0.45, 0.32), Vector2(0.45, 0.38), Vector2(0.40, 0.38)]), l, 20)
	var dead := out(p)
	steel(LENS, COLD, 0.0 if dead else 1.0)
	k.cyl(S, 0.40, 0.40, 0.02, l.translated_local(Vector3(0.0, 0.34, 0.0)), 20)
	solid(Vector3(1.0, 1.8, 1.0), xf.translated_local(Vector3(0.0, 0.9, 0.0)))
	if not dead:
		art.spot(p + Vector3(0.0, 1.36, 0.0) + d * 0.6, to, COLD, 95.0, 14.0, 8.5, 5.0)

func table(xf: Transform3D, size: Vector2) -> void:
	mason(BOARDS, WOOD * 0.9, rng.randf())
	k.box(M, Vector3(size.x, 0.05, size.y), xf.translated_local(Vector3(0.0, 0.82, 0.0)), 0.008)
	steel(GALV, Color(0.4, 0.4, 0.4), 0.5)
	for x: float in [-1.0, 1.0]:
		k.beam(S, xf * Vector3(x * size.x * 0.38, 0.8, -size.y * 0.42), xf * Vector3(x * size.x * 0.38, 0.0, size.y * 0.42), 0.035, 0.05, 0.0)
		k.beam(S, xf * Vector3(x * size.x * 0.38, 0.8, size.y * 0.42), xf * Vector3(x * size.x * 0.38, 0.0, -size.y * 0.42), 0.035, 0.05, 0.0)
	solid(Vector3(size.x, 0.86, size.y), xf.translated_local(Vector3(0.0, 0.43, 0.0)), "wood")

func map_sheet(xf: Transform3D) -> void:
	k.small = true
	steel(SIGN, Color(0.72, 0.69, 0.58), 0.95)
	k.box(S, Vector3(1.35, 0.006, 0.9), xf, 0.0)
	steel(SIGN, Color(0.35, 0.42, 0.32), 0.95)
	for i in 5:
		var a := float(i) * 1.7
		k.box(S, Vector3(0.34 + 0.1 * sin(a), 0.004, 0.14 + 0.05 * cos(a)), xf * Transform3D(Basis(Vector3.UP, a), Vector3(-0.4 + 0.2 * float(i), 0.004, 0.16 * sin(a * 2.0))), 0.0)
	steel(PAINT, Color(0.5, 0.1, 0.07), 0.1)
	for i in 6:
		k.cyl(S, 0.014, 0.014, 0.05, xf * Transform3D(Basis.IDENTITY, Vector3(-0.5 + 0.19 * float(i), 0.03, 0.25 * sin(float(i) * 2.4))), 6)
	steel(PAINT, OLIVE * 0.8, 0.3)
	k.box(S, Vector3(0.28, 0.09, 0.18), xf.translated_local(Vector3(0.88, 0.05, 0.25)), 0.02)
	k.small = false

func radio(xf: Transform3D) -> void:
	k.small = true
	steel(PAINT, OLIVE * 0.75, 0.3)
	k.box(S, Vector3(0.62, 0.42, 0.36), xf.translated_local(Vector3(0.0, 0.21, 0.0)), 0.02)
	steel(PAINT, Color(0.07, 0.07, 0.07), 0.2)
	k.box(S, Vector3(0.54, 0.33, 0.02), xf.translated_local(Vector3(0.0, 0.21, 0.185)), 0.01)
	for i in 4:
		steel(GALV, Color(0.45, 0.45, 0.45), 0.3)
		k.cyl(S, 0.028, 0.026, 0.03, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.19 + 0.125 * float(i), 0.12, 0.205)), 9)
	steel(LENS, Color(0.55, 1.0, 0.5), 0.55)
	k.box(S, Vector3(0.2, 0.06, 0.02), xf.translated_local(Vector3(-0.12, 0.29, 0.196)), 0.005)
	steel(LENS, Color(1.0, 0.3, 0.12), 0.8)
	k.box(S, Vector3(0.025, 0.025, 0.02), xf.translated_local(Vector3(0.18, 0.29, 0.196)), 0.005)
	steel(PAINT, Color(0.1, 0.1, 0.1), 0.2)
	k.rod(S, xf * Vector3(0.24, 0.42, -0.1), xf * Vector3(0.24, 1.35, -0.12), 0.007, 0.003, 4)
	k.small = false

func reel(xf: Transform3D, standing: bool) -> void:
	k.cell(xf.origin)
	var o := xf * (Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.62, 0.0)) if standing else Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 0.0)))
	mason(BOARDS, WOOD * 0.9, rng.randf())
	for y: float in [-0.36, 0.36]:
		k.cyl(M, 0.62, 0.62, 0.05, o.translated_local(Vector3(0.0, y, 0.0)), 22)
	steel(RUBBER, Color.WHITE, 0.6)
	var pr := PackedVector2Array()
	for i in 17:
		pr.append(Vector2(0.42 + (0.03 if i % 2 == 0 else 0.0), -0.33 + 0.66 * float(i) / 16.0))
	k.turned(S, pr, o, 18)
	solid(Vector3(1.24, 0.76, 1.24) if not standing else Vector3(0.76, 1.24, 1.24), xf.translated_local(Vector3(0.0, 0.62 if standing else 0.38, 0.0)), "wood")

# What was to hand, dragged across: beams, a cart's side, sheet iron, the palace's own benches.
func barricade(xf: Transform3D, long: float) -> void:
	k.cell(xf.origin)
	var n := int(long / 1.1)
	for i in n:
		var x := (float(i) + 0.5) / float(n) * long - long * 0.5
		mason(BOARDS, WOOD * rng.randf_range(0.55, 1.0), rng.randf())
		k.beam(M, xf * Vector3(x - 0.7, 0.05, 0.42), xf * Vector3(x + 0.6, 1.25 + 0.3 * rng.randf(), -0.2), 0.16, 0.2, 0.01)
		k.beam(M, xf * Vector3(x + 0.6, 0.05, 0.36), xf * Vector3(x - 0.55, 1.15 + 0.35 * rng.randf(), -0.28), 0.13, 0.18, 0.01)
	mason(BOARDS + 1.0, Color(0.36, 0.33, 0.30), 0.6)
	for i in int(long / 2.2):
		k.box(M, Vector3(1.9, 1.1, 0.04), xf * Transform3D(Basis.from_euler(Vector3(-0.16, rng.randf_range(-0.05, 0.05), rng.randf_range(-0.12, 0.12))), Vector3((float(i) + 0.5) * 2.2 - long * 0.5, 0.6, 0.12)), 0.0)
	solid(Vector3(long, 1.25, 0.75), xf.translated_local(Vector3(0.0, 0.62, 0.0)), "wood")

# Fallen wall, walked over: solid as one lump, seen as what fell.
func heap(c: Vector3, half: Vector2, high: float) -> void:
	k.cell(c)
	# (up it from either end at 30 degrees, its long sides steeper than anyone walks)
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pts.append_array([Vector3(sx * half.x * 0.22, high, sz * half.y * 0.36), Vector3(sx * half.x, 0.0, sz * half.y), Vector3(sx * half.x, -0.2, sz * half.y)])
	fk.collide_hull(pts, Transform3D(Basis.IDENTITY, c), "stone")
	k.heap(c, half * 1.12, high + 0.06, 0.24, rng, 1.0, 1.1, 0.0, 5.0)
	art.ground.dab(Land.GRAVEL, c.x, c.z, maxf(half.x, half.y) * 1.25, 1.0)

# One of the old gun platforms: earth behind stone, ramps up it north and
# south, and on top of it this morning's sandbags.
func platform(r: Rect2, h: float) -> void:
	var c := r.get_center()
	k.cell(Vector3(c.x, 0.0, c.y))
	fk.collide_box(Vector3(r.size.x, h, r.size.y), Transform3D(Basis.IDENTITY, Vector3(c.x, h * 0.5, c.y)), "stone")
	var w: RefCounted = art.walls
	w.tint = Color(0.94, 0.92, 0.90)
	for i in 4:
		var a := PI * 0.5 * float(i)
		var n := Vector3(roundf(sin(a)), 0.0, roundf(cos(a)))
		var half := r.size.y * 0.5 if i % 2 == 0 else r.size.x * 0.5
		var s := Kit.side(n, Vector3(c.x, 0.0, c.y) + n * half, h)
		var m := Vector3(c.x, 0.0, c.y).dot(s.x)
		var l := r.size.x * 0.5 if i % 2 == 0 else r.size.y * 0.5
		k.use(Kit.WALL, w.tint)
		k.wall(s, m - l, m + l, 0.0, h, [[m + l * 0.5, h * 0.6, 0.8, 0.5, 0.2, 0.0]])
		k.use(Kit.TRIM, w.tint * 1.05, 0.5)
		k.course(s, m - l - 0.1, m + l + 0.1, h - 0.06, PackedVector2Array([Vector2(0.0, -0.14), Vector2(0.10, -0.10), Vector2(0.12, 0.04), Vector2(0.0, 0.065)]))
	k.use(Kit.FLAGS, w.tint)
	k.lid(Kit.STONE, Kit.rect(c.x, c.y, r.size.x + 0.2, r.size.y + 0.2), h)
	for sx: float in [-1.0, 1.0]:
		bags(at(c.x + sx * (r.size.x * 0.5 - 0.36), h, c.y, 90.0), r.size.y - 1.0, 0.85)
	var run := h / tan(deg_to_rad(22.0))
	for sz: float in [-1.0, 1.0]:
		var top := Vector3(c.x, h, c.y + sz * r.size.y * 0.5)
		var foot := top + Vector3(0.0, -h, sz * run)
		var pts := PackedVector3Array()
		for x: float in [-2.0, 2.0]:
			pts.append_array([top + Vector3(x, 0.0, -sz * 0.1), foot + Vector3(x, 0.0, 0.0), top + Vector3(x, -h - 0.2, 0.0), foot + Vector3(x, -0.2, 0.0)])
		fk.collide_hull(pts, Transform3D.IDENTITY, "wood")
		k.use(Kit.CORE, Color(0.58, 0.48, 0.38), 0.3)
		for x: float in [-1.0, 1.0]:
			var a := foot + Vector3(x * 2.0, -0.1, 0.0)
			var b := top + Vector3(x * 2.0, -h - 0.1, 0.0)
			var d := top + Vector3(x * 2.0, 0.0, 0.0)
			if x * sz < 0.0:
				k.tri(Kit.STONE, a, b, d, Vector2(0, h), Vector2(run, h), Vector2(run, 0))
			else:
				k.tri(Kit.STONE, b, a, d, Vector2(run, h), Vector2(0, h), Vector2(run, 0))
		var n := int(run / 0.27)
		for i in n:
			var t := (float(i) + 0.5) / float(n)
			mason(BOARDS, WOOD * rng.randf_range(0.6, 1.0), rng.randf())
			k.box(M, Vector3(3.96, 0.06, 0.25), Transform3D(Basis(Vector3.RIGHT, sz * deg_to_rad(22.0)), foot.lerp(top, t) + Vector3(rng.randf_range(-0.04, 0.04), -0.022, 0.0)), 0.006)

func fire(p: Vector3, sc: float) -> void:
	if (art.main as Node).has_method("_brazier"):
		art.main._brazier(p, sc)

# The bags, the wire and the shells, each laid in one go.
func _finish() -> void:
	var bag := _bag_mesh(k.mats[M])
	var cols := PackedColorArray()
	for i in _bags.size():
		var t := rng.randf_range(0.78, 1.12)
		cols.append(Color(0.475 * t, 0.435 * t, 0.350 * t * rng.randf_range(0.92, 1.05)))
	art.ground._chunks(bag, _bags, 40.0, 130.0, cols)
	art.ground._chunks(_coil_mesh(k.mats[S]), _coils, 40.0, 90.0, PackedColorArray(), false)
	for key: String in _shell_st:
		var mi := MeshInstance3D.new()
		mi.mesh = (_shell_st[key] as SurfaceTool).commit()
		mi.material_override = DropShell._mat(key)
		(art.main as Node3D).add_child(mi)
	_shell_st.clear()

func let_go() -> void:
	art = null
	k = null
	fk = null
	cars = null
