extends RefCounted
# ---------------------------------------------------------------------------
# The vehicles left on the Causeway, each built where it stands (causeway_kit.gd):
# a saloon, an estate, a pickup, their bodies drawn station by station from a
# side view and a plan, wheel arches cut in them, the cab on its pillars over an
# inside you can see into; and the rig across the second span. A car's frame is
# the road under its middle, its front to +z. What stops you is causeway_art.gd's.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/causeway_kit.gd")
const S = Kit.STEEL
enum {SALOON, ESTATE, PICKUP}
enum {PAINT, GALV, RUST, RUBBER, GLASS, BRIGHT, BURNT, SIGN, LENS, TRIM, CLOTH}
const AXLE := 1.36
const ARCH := 0.375
const HUB := 0.31

var k: Kit
var _rng := RandomNumberGenerator.new()
var _body := PAINT
var _paint := Color.WHITE
var _gone := 0.3

func _init(kit: Kit) -> void:
	k = kit

func _use(kind: int, col := Color.WHITE, chance := 0.4, open := 1.0) -> void:
	if _body == BURNT and kind in [PAINT, TRIM, CLOTH, BRIGHT, GALV]:
		kind = BURNT
	k.of(float(kind), chance)
	k.col = Color(col.r, col.g, col.b, open)

func _skin(open := 1.0) -> void:
	_use(_body, _paint, _gone, open)

# ---- its lines ----

# Half its width at z: full down the doors, drawn in round its corners.
func _plan(z: float) -> float:
	var a := absf(z)
	return 0.885 - 0.05 * smoothstep(0.9, 2.0, a) - 0.13 * pow(smoothstep(1.95, 2.27, a), 2.0)

# The height of its waist at z.
func _waist(z: float, form: int) -> float:
	if z > 0.84:
		return lerpf(0.9, 0.7, pow((z - 0.84) / 1.42, 1.35))
	if form == SALOON and z < -1.35:
		return lerpf(0.94, 0.88, (-1.35 - z) / 0.92)
	return 0.9 + 0.035 * smoothstep(0.4, -1.4, z)

# A car on the road at xf: `spec` kind, paint, gone (how far its paint has), and
# maybe open (the driver's door), lid (its bonnet up), hit (its nose stove in),
# burnt, glass (the share of it left), lamps ("hazard", "head"), phase, seed.
func car(xf: Transform3D, spec: Dictionary) -> void:
	var form: int = spec.get("kind", SALOON)
	_rng.seed = int(spec.get("seed", 1))
	_body = BURNT if spec.get("burnt", false) else PAINT
	_paint = spec.get("paint", Color(0.4, 0.45, 0.5))
	_gone = spec.get("gone", 0.3)
	var hit: float = spec.get("hit", 0.0)
	var drop := 0.07 if _body == BURNT else 0.03
	var f0 := k.frame
	k.frame = f0 * xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -drop, 0.0))
	_shell(form, hit, bool(spec.get("lid", false)), bool(spec.get("open", false)))
	_ends(form, hit, spec)
	_cab(form, float(spec.get("glass", 0.5)), bool(spec.get("open", false)))
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			_wheel(Vector3(s * 0.755, HUB, e * AXLE), s, 0.31, 0.21, _rng.randf_range(-0.35, 0.35) if e > 0.0 else 0.0)
	k.frame = f0
	_body = PAINT

# The body's shell: ribs of points from the sill up over the shoulder to the
# middle of its top, joined one to the next down its length.
func _shell(form: int, hit: float, lid: bool, open: bool) -> void:
	var zs: Array[float] = [-2.27, -2.22, -2.08, -1.9, -0.86, -0.4, 0.1, 0.5, 0.84, 0.98, 1.9, 2.08, 2.2, 2.27]
	for e: float in [-1.0, 1.0]:
		for u: float in [-1.0, -0.93, -0.74, -0.4, 0.0, 0.4, 0.74, 0.93, 1.0]:
			zs.append(e * AXLE + u * ARCH)
	zs.sort()
	var rows: Array = []
	for z: float in zs:
		var w := _plan(z)
		var y1 := _waist(z, form)
		var foot := 0.21 + 0.06 * smoothstep(1.8, 2.27, absf(z))
		var dz := absf(absf(z) - AXLE)
		if dz < ARCH:
			foot = maxf(foot, HUB + sqrt(ARCH * ARCH - dz * dz))
		var rib := PackedVector3Array([Vector3(w - 0.035, foot, z), Vector3(w - 0.004, maxf(0.34, foot + 0.02), z), Vector3(w + 0.012, maxf(0.55, foot + 0.045), z),
			Vector3(w - 0.018, y1 - 0.05, z), Vector3(w - 0.075, y1 + 0.004, z), Vector3(w * 0.52, y1 + 0.045, z), Vector3(0.0, y1 + 0.056, z)])
		if hit > 0.0 and z > 1.2:
			# stove in: pushed back and up, more the nearer the nose, unevenly across
			for j in rib.size():
				var far := pow((z - 1.2) / 1.07, 1.6)
				var side := 0.75 + 0.35 * sin(rib[j].x * 2.1 + 1.0)
				rib[j] += Vector3(_rng.randf_range(-0.03, 0.03), (0.12 if j > 3 else -0.02) * sin(far * 2.6) + _rng.randf_range(-0.025, 0.025), -0.62 * far * side) * hit
		rows.append(rib)
	for side: float in [1.0, -1.0]:
		_skin()
		_net(rows, side, zs, lid, open)
	# the wells the wheels stand in, and its floor
	_use(TRIM, Color(0.05, 0.05, 0.05), 0.5, 0.3)
	for e: float in [-1.0, 1.0]:
		k.box(S, Vector3(1.62, 0.42, 0.8), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, e * AXLE)), 0.0)
	k.box(S, Vector3(1.66, 0.06, 3.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), 0.0)
	# its seams, handles, the strip down its flanks
	k.small = true
	var bs: Array = [0.8, -0.16] if form == PICKUP else [0.8, -0.16, -1.02]
	for side: float in [1.0, -1.0]:
		for z: float in bs:
			var w := _plan(z)
			_use(TRIM, Color(0.03, 0.03, 0.03))
			var y1 := _waist(z, form)
			k.tube(S, PackedVector3Array([Vector3(side * (w - 0.033), 0.24, z), Vector3(side * (w + 0.001), 0.36, z), Vector3(side * (w + 0.0165), 0.55, z), Vector3(side * (w - 0.012), y1 - 0.05, z), Vector3(side * (w - 0.07), y1 + 0.007, z)]), 0.0075, -1.0, 4)
		for z: float in ([0.02] if form == PICKUP else [0.02, -0.86]):
			_use(BRIGHT, Color(0.5, 0.5, 0.5), 0.5)
			k.box(S, Vector3(0.03, 0.028, 0.15), Transform3D(Basis.IDENTITY, Vector3(side * (_plan(z) + 0.004), 0.79, z)), 0.01)
		_use(TRIM, Color(0.07, 0.07, 0.07))
		k.box(S, Vector3(0.02, 0.05, 1.86), Transform3D(Basis.IDENTITY, Vector3(side * (_plan(0.0) + 0.017), 0.5, -0.02)), 0.008)
		# its mirrors
		if _rng.randf() < 0.72:
			k.box(S, Vector3(0.16, 0.11, 0.07), Transform3D(Basis(Vector3.UP, side * 0.25), Vector3(side * 0.95, 0.98, 0.68)), 0.02)
	k.small = false

# One side of the shell, from its ribs, its normals smoothed over them.
func _net(rows: Array, side: float, zs: Array[float], lid: bool, open: bool) -> void:
	var m := (rows[0] as PackedVector3Array).size()
	var flip := Vector3(side, 1.0, 1.0)
	var nm: Array = []
	for i in rows.size():
		var a: PackedVector3Array = rows[maxi(i - 1, 0)]
		var b: PackedVector3Array = rows[mini(i + 1, rows.size() - 1)]
		var r: PackedVector3Array = rows[i]
		var line := PackedVector3Array()
		for j in m:
			var up := r[mini(j + 1, m - 1)] - r[maxi(j - 1, 0)]
			var along := b[j] - a[j]
			line.append(along.cross(up).normalized() * -1.0)
		nm.append(line)
	for i in rows.size() - 1:
		var z := (zs[i] + zs[i + 1]) * 0.5
		var r0: PackedVector3Array = rows[i]
		var r1: PackedVector3Array = rows[i + 1]
		for j in m - 1:
			if lid and j >= 4 and z > 0.98 and z < 2.08:
				continue                     # (its bonnet is up)
			if open and side < 0.0 and j < 4 and z > -0.16 and z < 0.8:
				continue                     # (its door stands open)
			var q := [r0[j] * flip, r1[j] * flip, r1[j + 1] * flip, r0[j + 1] * flip]
			var n: Array = [nm[i][j] * flip, nm[i + 1][j] * flip, nm[i + 1][j + 1] * flip, nm[i][j + 1] * flip]
			var shade: Array = []
			for p: Vector3 in q:
				shade.append(lerpf(0.42, 1.0, smoothstep(0.2, 0.75, p.y)))
			var c := k.col
			c.a = (float(shade[0]) + float(shade[2])) * 0.5
			k.col = c
			if side > 0.0:
				k.quad_n(S, q[1], q[0], q[3], q[2], n[1], n[0], n[3], n[2])
			else:
				k.quad_n(S, q[0], q[1], q[2], q[3], n[0], n[1], n[2], n[3])

# Its nose and its tail: bumpers, grille, lamps, plates; the engine if its lid is up.
func _ends(form: int, hit: float, spec: Dictionary) -> void:
	var lamps: String = spec.get("lamps", "")
	var ph := 2.0 + float(spec.get("phase", 0))
	var nose := Transform3D(Basis(Vector3.UP, 0.09 * hit) * Basis(Vector3.RIGHT, -0.1 * hit), Vector3(0.0, 0.0, -0.52 * hit))
	# (front) the panel, the grille's bars, the lamps
	_skin(0.8)
	k.box(S, Vector3(1.5, 0.42, 0.05), nose * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 2.235)), 0.02)
	_use(TRIM, Color(0.03, 0.03, 0.032), 0.4, 0.7)
	k.box(S, Vector3(0.8, 0.17, 0.05), nose * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.575, 2.255)), 0.015)
	k.small = true
	_use(BRIGHT, Color(0.42, 0.42, 0.42), 0.5)
	for j in 4:
		k.box(S, Vector3(0.78, 0.012, 0.02), nose * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.515 + 0.04 * float(j), 2.28)), 0.0)
	k.small = false
	for s: float in [1.0, -1.0]:
		if hit > 0.4 and s > 0.0:
			_use(TRIM, Color(0.015, 0.015, 0.015), 0.5, 0.5)
			k.box(S, Vector3(0.3, 0.15, 0.04), nose * Transform3D(Basis.IDENTITY, Vector3(s * 0.6, 0.575, 2.245)), 0.01)
			continue
		if lamps == "head":
			_use(LENS, Color(1.0, 0.93, 0.78), 1.0)
		elif _body == BURNT:
			_use(TRIM, Color(0.02, 0.02, 0.02))
		else:
			_use(GLASS, Color.WHITE, 0.4)
		k.box(S, Vector3(0.31, 0.15, 0.06), nose * Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(s * 0.6, 0.575, 2.245)), 0.025)
		_use(LENS, Color(0.95, 0.42, 0.06), ph if lamps == "hazard" else 0.0)
		if _body != BURNT:
			k.box(S, Vector3(0.09, 0.13, 0.08), nose * Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 0.785, 0.575, 2.19)), 0.02)
	_bumper(nose, 1.0, hit)
	# (tail) the panel, the lamps, the boot's lid line
	var back := -2.235
	_skin(0.75)
	k.box(S, Vector3(1.5, 0.52, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, back)), 0.02)
	for s: float in [1.0, -1.0]:
		_use(LENS, Color(0.55, 0.02, 0.015), 0.0)
		if _body != BURNT:
			k.box(S, Vector3(0.24, 0.16, 0.05), Transform3D(Basis(Vector3.UP, -s * 0.12), Vector3(s * 0.62, 0.68, back - 0.012)), 0.02)
			_use(LENS, Color(0.95, 0.42, 0.06), ph if lamps == "hazard" else 0.0)
			k.box(S, Vector3(0.1, 0.14, 0.07), Transform3D(Basis(Vector3.UP, -s * 0.5), Vector3(s * 0.79, 0.68, back + 0.04)), 0.02)
	k.small = true
	_use(TRIM, Color(0.03, 0.03, 0.03))
	k.box(S, Vector3(0.46, 0.12, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, back - 0.02)), 0.01)
	_use(PAINT, Color(0.62, 0.62, 0.6), 0.5)
	k.box(S, Vector3(0.4, 0.09, 0.012), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, back - 0.04)), 0.0)
	k.box(S, Vector3(0.4, 0.09, 0.012), nose * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 2.35)), 0.0)
	k.small = false
	_bumper(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 1.0, 0.0)
	if spec.get("lid", false):
		# its bonnet up on its stay, the engine under it
		_use(TRIM, Color(0.03, 0.03, 0.03), 0.5, 0.45)
		k.box(S, Vector3(1.42, 0.03, 1.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 1.52)), 0.0)
		_use(RUST, Color(0.5, 0.5, 0.5), 0.5, 0.7)
		k.box(S, Vector3(0.5, 0.26, 0.62), Transform3D(Basis(Vector3.UP, 0.05), Vector3(0.05, 0.75, 1.42)), 0.03)
		_use(TRIM, Color(0.09, 0.09, 0.1), 0.5, 0.8)
		k.cyl(S, 0.15, 0.15, 0.07, Transform3D(Basis.IDENTITY, Vector3(0.05, 0.92, 1.42)), 14)
		k.box(S, Vector3(0.24, 0.2, 0.17), Transform3D(Basis.IDENTITY, Vector3(-0.52, 0.74, 1.12)), 0.01)
		k.box(S, Vector3(0.72, 0.36, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 2.02)), 0.01)
		for j in 4:
			k.tube(S, PackedVector3Array([Vector3(-0.1 + 0.09 * float(j), 0.88, 1.2 + 0.12 * float(j)), Vector3(-0.3, 0.93, 1.24 + 0.09 * float(j)), Vector3(-0.44, 0.84, 1.16)]), 0.011, -1.0, 4)
		var up := Transform3D(Basis(Vector3.RIGHT, -0.98), Vector3(0.0, 0.93, 0.98))
		_skin()
		k.box(S, Vector3(1.5, 0.03, 1.12), up * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.56)), 0.012)
		_use(TRIM, Color(0.05, 0.05, 0.05), 0.5, 0.6)
		k.box(S, Vector3(1.3, 0.03, 0.94), up * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.005, 0.56)), 0.0)
		_use(GALV, Color(0.5, 0.5, 0.5))
		k.rod(S, Vector3(0.62, 0.7, 1.86), up * Vector3(0.6, 0.0, 0.82), 0.008, -1.0, 4)

func _bumper(at: Transform3D, z: float, hit: float) -> void:
	_use(TRIM, Color(0.055, 0.055, 0.058), 0.5, 0.75)
	var b := at * Transform3D(Basis(Vector3.BACK, 0.13 * hit), Vector3(0.0, -0.05 * hit, 0.0))
	k.box(S, Vector3(1.62, 0.17, 0.13), b * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 2.27 * z)), 0.045)
	for s: float in [1.0, -1.0]:
		k.box(S, Vector3(0.13, 0.17, 0.42), b * Transform3D(Basis(Vector3.UP, -s * 0.2), Vector3(s * 0.825, 0.36, 2.06 * z)), 0.045)

# The cab over the waist: its floor and seats, dash and wheel, pillars and roof,
# and what glass is left (`left`, the share of its panes).
func _cab(form: int, left: float, open: bool) -> void:
	var rear := {SALOON: [-1.02, -1.56], ESTATE: [-1.86, -2.12], PICKUP: [-0.42, -0.52]}[form] as Array       # where its roof ends, and its back glass's foot
	var rz: float = rear[0]
	var bz: float = rear[1]
	var fz := 0.24
	var wz := 0.86
	var ry := 1.385
	var fy := 0.905
	var by := _waist(bz, form) + 0.012
	_use(TRIM, Color(0.045, 0.043, 0.042), 0.5, 0.5)
	k.box(S, Vector3(1.5, 0.05, 1.5 if form != PICKUP else 1.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), 0.0)
	k.box(S, Vector3(1.5, 0.2, 0.34), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.9, 0.68)), 0.05)
	var ring := PackedVector3Array()
	var wh := Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(-0.37, 1.0, 0.46))
	for j in 13:
		var a := TAU * float(j) / 12.0
		ring.append(wh * Vector3(cos(a) * 0.18, sin(a) * 0.18, 0.0))
	k.tube(S, ring, 0.014, -1.0, 5)
	k.rod(S, wh * Vector3.ZERO, wh * Vector3(0.0, -0.04, 0.3), 0.03)
	for a: float in [0.2, PI - 0.2, PI * 1.5]:
		k.rod(S, wh * Vector3.ZERO, wh * (Vector3(cos(a), sin(a), 0.0) * 0.18), 0.012, -1.0, 4)
	_use(CLOTH, Color(0.2, 0.19, 0.18), 0.5, 0.65)
	for s: float in [1.0, -1.0]:
		var lean := _rng.randf_range(-0.34, -0.14)
		k.box(S, Vector3(0.5, 0.17, 0.5), Transform3D(Basis.IDENTITY, Vector3(s * 0.37, 0.6, 0.02)), 0.05)
		var bk := Transform3D(Basis(Vector3.RIGHT, lean), Vector3(s * 0.37, 0.64, -0.24))
		k.box(S, Vector3(0.48, 0.58, 0.13), bk * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.27, 0.0)), 0.05)
		k.box(S, Vector3(0.25, 0.16, 0.1), bk * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.67, 0.0)), 0.035)
	if form != PICKUP:
		k.box(S, Vector3(1.34, 0.17, 0.48), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -0.82)), 0.05)
		k.box(S, Vector3(1.34, 0.52, 0.14), Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0.0, 0.88, -1.12)), 0.05)
	# pillars, from its waist to its roof
	var bw := 0.79
	var tw := 0.635
	_skin(0.95)
	for s: float in [1.0, -1.0]:
		k.beam(S, Vector3(s * bw, fy, wz - 0.03), Vector3(s * tw, ry - 0.02, fz), 0.055, 0.06, 0.015)
		k.beam(S, Vector3(s * (bw + 0.012), fy, -0.17), Vector3(s * tw, ry - 0.02, -0.2), 0.05, 0.09, 0.015, Vector3.BACK)
		k.beam(S, Vector3(s * (bw - 0.01), by, bz + 0.05), Vector3(s * tw, ry - 0.02, rz), 0.055, 0.13 if form != ESTATE else 0.08, 0.015)
		if form == ESTATE:
			k.beam(S, Vector3(s * (bw + 0.01), fy, -1.08), Vector3(s * tw, ry - 0.02, -1.08), 0.05, 0.08, 0.015, Vector3.BACK)
		k.beam(S, Vector3(s * tw, ry - 0.005, fz + 0.01), Vector3(s * tw, ry - 0.005, rz - 0.01), 0.07, 0.05, 0.02)
	# the roof, crowned
	var nx := 6
	var len := fz - rz
	for i in 5:
		for j in nx:
			var pts := PackedVector3Array()
			var ns: Array = []
			for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
				var x := (float(j) + c.x) / float(nx) * 2.0 - 1.0
				var z := (float(i) + c.y) / 5.0 * 2.0 - 1.0
				pts.append(Vector3(x * tw, ry + 0.012 + 0.045 * (1.0 - x * x) * (1.0 - 0.35 * z * z), rz + len * (z * 0.5 + 0.5)))
				ns.append(Vector3(x * 0.16, 1.0, z * 0.05))
			k.quad_n(S, pts[0], pts[1], pts[2], pts[3], ns[0], ns[1], ns[2], ns[3])
	_use(CLOTH, Color(0.13, 0.13, 0.13), 0.5, 0.4)
	k.box(S, Vector3(tw * 2.0 - 0.06, 0.02, len - 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, ry - 0.02, (fz + rz) * 0.5)), 0.0)
	# the glass that is left in it
	if _body != BURNT:
		_pane([Vector3(-bw + 0.05, fy + 0.02, wz - 0.03), Vector3(bw - 0.05, fy + 0.02, wz - 0.03), Vector3(tw - 0.03, ry - 0.03, fz + 0.03), Vector3(-tw + 0.03, ry - 0.03, fz + 0.03)], Vector3(0.0, 0.7, 0.7), left + 0.25)
		_pane([Vector3(-bw + 0.05, by + 0.01, bz + 0.03), Vector3(bw - 0.05, by + 0.01, bz + 0.03), Vector3(tw - 0.03, ry - 0.03, rz - 0.02), Vector3(-tw + 0.03, ry - 0.03, rz - 0.02)], Vector3(0.0, 0.5, -0.8), left)
		for s: float in [1.0, -1.0]:
			var spans: Array = [[0.72, 0.2, -0.13, -0.16]]
			if form == SALOON:
				spans.append([-0.22, -0.24, -1.38, -0.96])
			elif form == ESTATE:
				spans.append([-0.22, -0.24, -1.04, -1.04])
				spans.append([-1.12, -1.12, -1.98, -1.8])
			for e: Array in spans:
				if open and s < 0.0 and float(e[0]) > 0.5:
					continue
				_pane([Vector3(s * bw, fy + 0.01, e[0]), Vector3(s * bw, fy + 0.01, e[2]), Vector3(s * tw, ry - 0.03, e[3]), Vector3(s * tw, ry - 0.03, e[1])], Vector3(s, 0.2, 0.0), left - 0.1)
	if form == PICKUP:
		_bed()
	if open:
		# the driver's door, hung open on its front hinge
		var door := Transform3D(Basis(Vector3.UP, 0.95), Vector3(-0.885, 0.0, 0.79))
		_skin()
		k.box(S, Vector3(0.07, 0.58, 0.94), door * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.6, -0.47)), 0.025)
		_use(TRIM, Color(0.09, 0.085, 0.08), 0.5, 0.8)
		k.box(S, Vector3(0.03, 0.44, 0.8), door * Transform3D(Basis.IDENTITY, Vector3(0.025, 0.6, -0.47)), 0.015)
		_skin()
		k.tube(S, PackedVector3Array([door * Vector3(-0.02, 0.88, -0.04), door * Vector3(0.1, 1.33, -0.52), door * Vector3(0.1, 1.33, -0.9), door * Vector3(-0.02, 0.88, -0.92)]), 0.018, -1.0, 5)

# One pane: whole and crazed, or knocked out of its frame with only its edge left.
func _pane(q: Array, out: Vector3, left: float) -> void:
	var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
	if n.dot(out) < 0.0:
		q = [q[1], q[0], q[3], q[2]]
	if _rng.randf() < left:
		_use(GLASS, Color.WHITE, _rng.randf_range(0.15, 0.85))
		k.quad(S, q[0], q[1], q[2], q[3])
		k.quad(S, q[1], q[0], q[3], q[2])
		return
	k.small = true
	var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
	_use(GLASS, Color.WHITE, 0.9)
	for j in 4:
		var a: Vector3 = q[j]
		var b: Vector3 = q[(j + 1) % 4]
		for t in 3:
			if _rng.randf() < 0.45:
				continue
			var u := (float(t) + _rng.randf() * 0.5) / 3.0
			var p0 := a.lerp(b, u)
			var p1 := a.lerp(b, minf(u + _rng.randf_range(0.15, 0.3), 1.0))
			var tip := p0.lerp(p1, _rng.randf_range(0.2, 0.8)).lerp(c, _rng.randf_range(0.1, 0.34))
			k.tri(S, p0, p1, tip)
			k.tri(S, p1, p0, tip)
	k.small = false

# A pickup's bed: its floor, its sides, the tail of it down.
func _bed() -> void:
	_use(PAINT, _paint.darkened(0.35), minf(_gone + 0.35, 0.95), 0.6)
	k.box(S, Vector3(1.4, 0.04, 1.62), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -1.4)), 0.0)
	for j in 6:
		k.box(S, Vector3(0.06, 0.02, 1.6), Transform3D(Basis.IDENTITY, Vector3(-0.56 + 0.225 * float(j), 1.03, -1.4)), 0.006)
	_skin(0.9)
	for s: float in [1.0, -1.0]:
		k.box(S, Vector3(0.09, 0.32, 1.7), Transform3D(Basis.IDENTITY, Vector3(s * 0.74, 1.1, -1.4)), 0.02)
	k.box(S, Vector3(1.5, 0.32, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, -0.56)), 0.02)
	k.box(S, Vector3(1.4, 0.05, 0.36), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.95, -2.42)), 0.015)

# A wheel at `at`, its face to `side`, turned `steer`.
func _wheel(at: Vector3, side: float, r: float, w: float, steer := 0.0, twin := false) -> void:
	var b := Basis(Vector3.UP, steer) * Basis(Vector3.BACK, -side * PI * 0.5)       # (its axle up +y, out of the car)
	var xf := Transform3D(b, at)
	_use(RUBBER, Color.WHITE, 0.5, 0.8)
	var hw := w * 0.5
	k.turned(S, PackedVector2Array([Vector2(r * 0.62, -hw), Vector2(r * 0.9, -hw), Vector2(r, -hw * 0.62), Vector2(r, hw * 0.62), Vector2(r * 0.9, hw), Vector2(r * 0.66, hw), Vector2(r * 0.62, hw * 0.8)]), xf, 20)
	if _body == BURNT:
		_use(BURNT)
	else:
		_use(GALV, Color(0.42, 0.42, 0.42), 0.7, 0.85)
	var deep := -0.35 if twin else 0.35
	k.turned(S, PackedVector2Array([Vector2(r * 0.62, -hw * 0.9), Vector2(r * 0.64, hw * 0.86), Vector2(r * 0.57, hw * 0.8), Vector2(r * 0.5, hw * deep), Vector2(r * 0.24, hw * (deep + 0.15)), Vector2(r * 0.2, hw * (deep + 0.45)), Vector2(0.0, hw * (deep + 0.45))]), xf, 18)
	k.small = true
	_use(TRIM, Color(0.02, 0.02, 0.02), 0.5, 0.5)
	for j in 6:
		var a := TAU * float(j) / 6.0
		k.cyl(S, r * 0.07, r * 0.07, 0.01, xf * Transform3D(Basis.IDENTITY, Vector3(cos(a) * r * 0.38, hw * (deep + 0.09), sin(a) * r * 0.38)), 7)
	k.small = false

# ---- the rig ----

# Its trailer at xf (its middle on the road, its nose to +z): a box on rails
# and four wheels, scorched up its nose, one of its rear doors swung back off
# what it was carrying.
func trailer(xf: Transform3D) -> void:
	var f0 := k.frame
	k.frame = f0 * xf
	_rng.seed = 188
	k.small = false
	const Y0 := 1.2
	const Y1 := 3.92
	var ym := (Y0 + Y1) * 0.5
	# its sides, a panel at a time, going from paint to scorched to burnt toward its nose
	for q in 11:
		var z := -5.0 + float(q)
		var burnt := z > 3.4
		for s: float in [1.0, -1.0]:
			_body = BURNT if burnt else PAINT
			_paint = Color(0.52, 0.54, 0.54)
			_gone = 0.95 if z > 2.4 else (0.55 if z > 1.4 else 0.26 + 0.14 * _rng.randf())
			_skin(0.7 if z > 2.4 else 1.0)
			k.box(S, Vector3(0.04, Y1 - Y0 - 0.2, 0.996), Transform3D(Basis.IDENTITY, Vector3(s * 1.215, ym, z)), 0.0)
			for j in 3:
				k.box(S, Vector3(0.022, Y1 - Y0 - 0.26, 0.05), Transform3D(Basis.IDENTITY, Vector3(s * 1.243, ym, z - 0.33 + 0.33 * float(j))), 0.008)
			if not burnt:                             # (a broad band down it, faded)
				_use(PAINT, Color(0.3, 0.37, 0.44), _gone + 0.12)
				k.box(S, Vector3(0.045, 0.5, 0.994), Transform3D(Basis.IDENTITY, Vector3(s * 1.2165, 1.9, z)), 0.0)
				for j in 3:
					k.box(S, Vector3(0.026, 0.5, 0.054), Transform3D(Basis.IDENTITY, Vector3(s * 1.243, 1.9, z - 0.33 + 0.33 * float(j))), 0.0)
		_body = BURNT if burnt else PAINT
		_use(GALV, Color(0.5, 0.51, 0.52), 0.5)
		k.box(S, Vector3(2.44, 0.035, 0.998), Transform3D(Basis.IDENTITY, Vector3(0.0, Y1 - 0.02 - (0.09 if burnt else 0.0), z)), 0.0)
	_body = PAINT
	k.box(S, Vector3(2.4, Y1 - Y0 - 0.1, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, ym, 5.47)), 0.0)
	_body = BURNT
	_skin(0.8)
	k.box(S, Vector3(2.42, Y1 - Y0 - 0.1, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, ym, 5.48)), 0.01)
	_body = PAINT
	# its frame: rails top and bottom, posts at its corners
	for s: float in [1.0, -1.0]:
		_use(GALV, Color(0.47, 0.48, 0.49), 0.55)
		k.box(S, Vector3(0.1, 0.13, 11.0), Transform3D(Basis.IDENTITY, Vector3(s * 1.2, Y1 - 0.03, 0.0)), 0.02)
		k.box(S, Vector3(0.1, 0.18, 11.0), Transform3D(Basis.IDENTITY, Vector3(s * 1.2, Y0 - 0.02, 0.0)), 0.02)
		for z: float in [5.45, -5.45]:
			k.box(S, Vector3(0.12, Y1 - Y0, 0.12), Transform3D(Basis.IDENTITY, Vector3(s * 1.19, ym, z)), 0.02)
		k.small = true
		for q in 9:
			_use(LENS, Color(0.9, 0.42, 0.05), 0.0)
			k.box(S, Vector3(0.02, 0.05, 0.11), Transform3D(Basis.IDENTITY, Vector3(s * 1.257, Y0, -4.8 + 1.2 * float(q))), 0.006)
		k.small = false
	# under it: its two rails and their cross members, legs down, wheels in pairs
	_use(PAINT, Color(0.1, 0.1, 0.105), 0.7, 0.5)
	for x: float in [-0.52, 0.52]:
		k.box(S, Vector3(0.14, 0.3, 10.6), Transform3D(Basis.IDENTITY, Vector3(x, 0.96, 0.0)), 0.01)
	for q in 12:
		k.box(S, Vector3(2.3, 0.1, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.08, -5.0 + 0.9 * float(q))), 0.0)
	for s: float in [1.0, -1.0]:
		k.box(S, Vector3(0.13, 0.62, 0.13), Transform3D(Basis.IDENTITY, Vector3(s * 0.86, 0.72, 2.6)), 0.01)
		k.box(S, Vector3(0.1, 0.5, 0.1), Transform3D(Basis.IDENTITY, Vector3(s * 0.86, 0.27, 2.6)), 0.0)
		k.box(S, Vector3(0.3, 0.03, 0.26), Transform3D(Basis.IDENTITY, Vector3(s * 0.86, 0.02, 2.6)), 0.0)
		k.rod(S, Vector3(s * 0.86, 0.75, 2.6), Vector3(s * 0.5, 0.9, 1.6), 0.03)
		for z: float in [-4.4, -3.1]:
			_wheel(Vector3(s * 1.06, 0.5, z), s, 0.5, 0.29, 0.0, true)
			_wheel(Vector3(s * 0.73, 0.5, z), s, 0.5, 0.27, 0.0, true)
			_use(PAINT, Color(0.1, 0.1, 0.105), 0.7, 0.5)
		k.box(S, Vector3(0.62, 0.5, 0.02), Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(s * 0.9, 0.62, -5.12)), 0.0)
	for z: float in [-4.4, -3.1]:
		k.rod(S, Vector3(-1.0, 0.5, z), Vector3(1.0, 0.5, z), 0.075, -1.0, 8)
	# a rack of pallets slung under its middle, a bar across its tail
	_use(CLOTH, Color(0.42, 0.36, 0.28), 0.5, 0.55)
	for q in 4:
		k.box(S, Vector3(1.9, 0.03, 0.11), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, -0.9 + 0.3 * float(q))), 0.0)
	_use(GALV, Color(0.5, 0.5, 0.5), 0.6)
	k.box(S, Vector3(2.3, 0.1, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, -5.4)), 0.015)
	for x: float in [-0.7, 0.7]:
		k.beam(S, Vector3(x, 0.6, -5.38), Vector3(x, 1.0, -5.2), 0.07, 0.07, 0.0)
	for s: float in [1.0, -1.0]:
		_use(LENS, Color(0.6, 0.02, 0.015), 0.0)
		k.box(S, Vector3(0.36, 0.11, 0.05), Transform3D(Basis.IDENTITY, Vector3(s * 0.94, 0.78, -5.44)), 0.012)
	# its load, up to the doors: cartons on pallets, one stack slumped out
	for ix in 3:
		for iy in 4:
			if ix == 2 and iy == 3:
				continue
			var tone := _rng.randf_range(0.75, 1.1)
			_use(CLOTH, Color(0.46 * tone, 0.36 * tone, 0.25 * tone), _rng.randf(), 0.42 + 0.1 * float(iy))
			k.box(S, Vector3(0.74, 0.6, 0.7), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05)), Vector3(-0.78 + 0.78 * float(ix), 1.6 + 0.61 * float(iy), -4.98 + _rng.randf_range(-0.06, 0.06))), 0.012)
	_use(TRIM, Color(0.02, 0.02, 0.02), 0.5, 0.15)
	k.box(S, Vector3(2.36, Y1 - Y0 - 0.12, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, ym, -4.6)), 0.0)
	# its doors: one shut on its bars, one swung round
	_door(Transform3D(Basis.IDENTITY, Vector3(-0.6, ym, -5.49)))
	_door(Transform3D(Basis(Vector3.UP, -1.75), Vector3(1.24, ym, -5.5)) * Transform3D(Basis.IDENTITY, Vector3(-0.6, 0.0, 0.0)))
	k.frame = f0

func _door(xf: Transform3D) -> void:
	_paint = Color(0.52, 0.54, 0.54)
	_gone = 0.38
	_skin()
	k.box(S, Vector3(1.18, 2.58, 0.045), xf, 0.01)
	_use(GALV, Color(0.55, 0.56, 0.57), 0.45)
	for x: float in [-0.32, 0.3]:
		k.rod(S, xf * Vector3(x, -1.32, -0.045), xf * Vector3(x, 1.32, -0.045), 0.017)
		k.small = true
		for y: float in [-1.0, -0.2, 0.7]:
			k.box(S, Vector3(0.1, 0.05, 0.05), xf.translated_local(Vector3(x, y, -0.035)), 0.006)
		k.beam(S, xf * Vector3(x, -0.42, -0.07), xf * Vector3(x + 0.3, -0.42, -0.07), 0.018, 0.045, 0.0)
		k.small = false
	k.small = true
	for y: float in [-1.05, -0.35, 0.35, 1.05]:
		k.box(S, Vector3(0.24, 0.07, 0.03), xf.translated_local(Vector3(0.5, y, -0.03)), 0.006)
	k.small = false

# Its tractor at xf, burnt to its steel: the cab a cage with the roof sagging in
# it, its glass gone, its tyres off their rims.
func tractor(xf: Transform3D) -> void:
	var f0 := k.frame
	k.frame = f0 * xf
	_rng.seed = 189
	_body = BURNT
	_gone = 0.7
	k.small = false
	_skin(0.6)
	for x: float in [-0.46, 0.46]:
		k.box(S, Vector3(0.12, 0.28, 6.1), Transform3D(Basis.IDENTITY, Vector3(x, 0.86, -0.05)), 0.01)
	for z: float in [-3.0, -1.8, -0.6, 0.5, 2.6]:
		k.box(S, Vector3(0.86, 0.16, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, z)), 0.0)
	# the plate the trailer rode on, its jaws
	k.cyl(S, 0.48, 0.48, 0.07, Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0.0, 1.12, -1.7)), 18)
	k.box(S, Vector3(0.7, 0.05, 0.5), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.0, 1.07, -2.2)), 0.0)
	for s: float in [1.0, -1.0]:
		for z: float in [-1.2, -2.4]:
			_wheel(Vector3(s * 1.05, 0.5, z), s, 0.5, 0.28, 0.0, true)
			_wheel(Vector3(s * 0.73, 0.5, z), s, 0.5, 0.26, 0.0, true)
		_wheel(Vector3(s * 1.03, 0.5, 2.0), s, 0.5, 0.29, 0.22)
		_skin(0.75)
		# the guards over its wheels
		for w: Array in [[-1.2, 0.62], [-2.4, 0.62], [2.0, 0.64]]:
			for q in 7:
				var a0 := PI * (0.08 + 0.12 * float(q))
				var a1 := PI * (0.08 + 0.12 * float(q + 1))
				var r: float = w[1]
				k.beam(S, Vector3(s * 0.92, 0.5 + sin(a0) * r, float(w[0]) + cos(a0) * r), Vector3(s * 0.92, 0.5 + sin(a1) * r, float(w[0]) + cos(a1) * r), 0.5, 0.02, 0.0)
	# its tank in its straps, its battery box
	k.cyl(S, 0.32, 0.32, 1.25, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.92, 0.78, 0.35)), 18)
	for z: float in [0.0, 0.7]:
		k.cyl(S, 0.332, 0.332, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.92, 0.78, z)), 18)
	k.box(S, Vector3(0.5, 0.46, 0.8), Transform3D(Basis.IDENTITY, Vector3(0.92, 0.78, 0.3)), 0.02)
	# the cab: its floor, its back, its sides to the windows, its nose
	const W := 1.2
	const Z0 := 0.86
	const Z1 := 2.98
	k.box(S, Vector3(2.36, 0.08, Z1 - Z0), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.28, (Z0 + Z1) * 0.5)), 0.0)
	k.box(S, Vector3(2.4, 2.1, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.32, Z0)), 0.02)
	for s: float in [1.0, -1.0]:
		_skin(0.9)
		k.box(S, Vector3(0.06, 1.12, 1.02), Transform3D(Basis.IDENTITY, Vector3(s * W, 1.84, 2.32)), 0.02)      # (a door)
		k.box(S, Vector3(0.06, 1.12, 0.88), Transform3D(Basis.IDENTITY, Vector3(s * W, 1.84, 1.33)), 0.02)
		k.box(S, Vector3(0.06, 1.05, 0.62), Transform3D(Basis.IDENTITY, Vector3(s * W, 2.86, 1.2)), 0.02)
		k.box(S, Vector3(0.06, 1.0, 0.16), Transform3D(Basis.IDENTITY, Vector3(s * W, 1.78, 2.92)), 0.02)
		k.beam(S, Vector3(s * W, 2.36, Z1 - 0.02), Vector3(s * (W - 0.09), 3.42, Z1 - 0.34), 0.1, 0.09, 0.015)       # (its pillars)
		k.beam(S, Vector3(s * W, 2.36, 1.8), Vector3(s * (W - 0.05), 3.42, 1.76), 0.07, 0.1, 0.015, Vector3.BACK)
		k.beam(S, Vector3(s * (W - 0.07), 3.42, Z1 - 0.34), Vector3(s * (W - 0.07), 3.4, Z0), 0.1, 0.09, 0.02)
		k.box(S, Vector3(0.34, 0.05, 0.42), Transform3D(Basis.IDENTITY, Vector3(s * 1.08, 0.62, 2.72)), 0.01)        # (its steps)
		k.box(S, Vector3(0.3, 0.05, 0.4), Transform3D(Basis.IDENTITY, Vector3(s * 1.1, 0.98, 2.72)), 0.01)
		k.small = true
		k.rod(S, Vector3(s * 1.27, 2.45, 2.82), Vector3(s * 1.27, 3.2, 2.72), 0.018)
		k.box(S, Vector3(0.07, 0.42, 0.2), Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 1.42, 2.9, 2.86)), 0.02)
		k.box(S, Vector3(0.03, 0.03, 0.16), Transform3D(Basis.IDENTITY, Vector3(s * 1.24, 2.2, 1.95)), 0.0)
		k.small = false
	# its roof, sagged where the fire was, its visor hanging
	for i in 4:
		for j in 6:
			var p := PackedVector3Array()
			for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
				var u := (float(j) + c.x) / 6.0
				var v := (float(i) + c.y) / 4.0
				p.append(Vector3(lerpf(-W + 0.06, W - 0.06, u), 3.46 - 0.3 * sin(u * PI) * sin(v * PI) - 0.05 * sin(u * 9.0 + v * 5.0), lerpf(Z0, Z1 - 0.32, v)))
			_skin(1.0)
			k.quad(S, p[0], p[1], p[2], p[3])
			_skin(0.25)
			k.quad(S, p[3], p[2], p[1], p[0])
	_skin(0.8)
	k.box(S, Vector3(2.2, 0.03, 0.3), Transform3D(Basis(Vector3.BACK, 0.05) * Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 3.36, 2.86)), 0.0)
	# the nose: panel, its grille's slot, the sockets its lamps were in, the bumper hung off one end
	k.box(S, Vector3(2.34, 0.5, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.12, Z1)), 0.02)
	k.box(S, Vector3(2.3, 0.14, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, Z1)), 0.02)
	_use(TRIM, Color(0.012, 0.012, 0.012), 0.5, 0.2)
	k.kind = Vector2(9.0, 0.5)
	k.box(S, Vector3(2.2, 0.56, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.62, Z1 - 0.05)), 0.0)
	_skin(0.8)
	for q in 5:
		k.box(S, Vector3(1.5, 0.035, 0.05), Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03)), Vector3(0.0, 1.44 + 0.09 * float(q), Z1)), 0.006)
	for s: float in [1.0, -1.0]:
		k.cyl(S, 0.15, 0.13, 0.1, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.93, 1.62, Z1 - 0.02)), 14)
	k.box(S, Vector3(2.44, 0.36, 0.16), Transform3D(Basis(Vector3.BACK, 0.07), Vector3(0.02, 0.9, Z1 + 0.05)), 0.04)
	# inside it: the seats down to their springs, the wheel's hoop, the dash gone to a bar
	_skin(0.35)
	k.box(S, Vector3(2.2, 0.16, 0.2), Transform3D(Basis(Vector3.BACK, 0.04), Vector3(0.0, 2.24, 2.72)), 0.02)
	for s: float in [0.62, -0.62]:
		for q in 5:
			k.rod(S, Vector3(s - 0.24 + 0.12 * float(q), 1.7, 1.3), Vector3(s - 0.24 + 0.12 * float(q), 2.5, 1.12), 0.012, -1.0, 4)
			k.rod(S, Vector3(s - 0.24 + 0.12 * float(q), 1.7, 1.3), Vector3(s - 0.24 + 0.12 * float(q), 1.72, 1.8), 0.012, -1.0, 4)
		k.rod(S, Vector3(s - 0.26, 2.5, 1.12), Vector3(s + 0.26, 2.5, 1.12), 0.02)
		k.box(S, Vector3(0.44, 0.34, 0.44), Transform3D(Basis.IDENTITY, Vector3(s, 1.48, 1.52)), 0.0)
	var hoop := PackedVector3Array()
	var wh := Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(-0.62, 2.3, 2.42))
	for j in 13:
		var a := TAU * float(j) / 12.0
		hoop.append(wh * Vector3(cos(a) * 0.23, sin(a) * 0.23, 0.0))
	k.tube(S, hoop, 0.012, -1.0, 4)
	# its stacks behind it
	for s: float in [0.95, -0.95]:
		k.cyl(S, 0.08, 0.08, 2.5, Transform3D(Basis(Vector3.BACK, 0.05 * s), Vector3(s, 2.35, 0.66)), 10)
		k.cyl(S, 0.105, 0.105, 1.0, Transform3D(Basis(Vector3.BACK, 0.05 * s), Vector3(s, 2.3, 0.66)), 10)
	_body = PAINT
	k.frame = f0
