extends "res://scripts/fort_base.gd"
# ---------------------------------------------------------------------------
# The Redoubt's column, stopped on the road through the Homestead's wood
# (home_art.gd): eight-wheeled carriers and lorries of four kinds, two abreast
# and nose to tail from the spruce that came down across the road, past the
# house and back to the map's east edge and beyond it. A man can edge between
# the two files, or one and the next; anyone wider goes round, over, or through
# one of the few ways across (home_land.gd `cuts`). They stopped last night: snow
# lies on every one whose engine has gone cold.
# The lorry and most of what is lying about are the Stronghold's (fort_base.gd).
# ---------------------------------------------------------------------------
const Road = preload("res://scripts/home_land.gd")
const Snow = preload("res://scripts/home_kit.gd")
const WASH := Color(0.60, 0.62, 0.62)      # whitewash, slapped on over the olive
const LONG := 7.45
# nose to tail from the tree eastward, the north file and the south; | a way across (home_land.gd RUNS)
const NORTH := ["plough", "tilt", "|", "apc", "tilt", "down", "|", "ramp", "box", "tilt", "|", "tilt", "tanker", "apc", "|", "flat", "tilt", "ramp", "|", "tilt", "apc", "|", "tanker", "tilt", "|", "apc", "tilt"]
const SOUTH := ["apc", "flat", "|", "tilt", "apc", "tilt", "|", "tilt", "apc", "flat", "|", "apc", "down", "tilt", "|", "apc", "tilt", "tanker", "|", "apc", "flat", "|", "tilt", "apc", "|", "tilt", "tilt"]

var w: Snow                    # the kit again, for the snow on them
var places: Array = []         # every one inside the walls: [where, half its length, its kind]
var _gone := false             # past the walls: drawn, and nothing solid about it
var _said := false

func _init(owner: RefCounted) -> void:
	super(owner)
	w = art.kit
	rng.seed = 7741
	_said = OS.get_environment("CONVOYLOG") == "1"

func solid(size: Vector3, xf: Transform3D, surface := "steel") -> void:
	if not _gone:
		fk.collide_box(size, xf, surface)

# A wheel, plainer than the Stronghold's: there are three hundred of them.
func _wheel(at_: Vector3, side: float, r: float, w: float, steer := 0.0, twin := false, burnt := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, steer) * Basis(Vector3.BACK, -side * PI * 0.5), at_)
	var hw := w * 0.5
	steel(RUBBER, Color.WHITE, 0.5, 0.7)
	k.turned(S, PackedVector2Array([Vector2(r * 0.62, -hw * 0.9), Vector2(r * 0.93, -hw), Vector2(r, -hw * 0.6), Vector2(r, hw * 0.6), Vector2(r * 0.93, hw), Vector2(r * 0.62, hw * 0.9)]), xf, 15)
	if twin and absf(at_.x) < 0.9:
		return                      # (the inner of a pair)
	steel(PAINT, OLIVE * 0.72, 0.16, 0.35)
	var deep := -0.35 if twin else 0.30
	k.turned(S, PackedVector2Array([Vector2(r * 0.64, hw * 0.88), Vector2(r * 0.52, hw * deep), Vector2(r * 0.22, hw * (deep + 0.2)), Vector2(r * 0.18, hw * (deep + 0.5)), Vector2(0.0, hw * (deep + 0.5))]), xf, 12)
	k.small = true
	steel(TRIM, Color(0.02, 0.02, 0.02), 0.5, 0.5)
	for j in 6:
		var a := TAU * float(j) / 6.0
		k.box(S, Vector3(r * 0.12, 0.02, r * 0.12), xf * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * r * 0.36, hw * (deep + 0.12), sin(a) * r * 0.36)), 0.0)
	k.small = false

# ---------------------------------------------------------------- carriers ----

# Its hull: how far along, then half of a section: the belly's edge, up its
# side, out under the guard, its widest, the roof's edge.
const HULL := [
	[-3.62, Vector2(0.86, 0.72), Vector2(0.88, 1.08), Vector2(1.36, 1.10), Vector2(1.40, 1.32), Vector2(1.00, 1.98)],
	[-3.30, Vector2(0.90, 0.50), Vector2(0.90, 1.08), Vector2(1.42, 1.08), Vector2(1.46, 1.32), Vector2(1.04, 2.08)],
	[1.95, Vector2(0.90, 0.50), Vector2(0.90, 1.08), Vector2(1.42, 1.08), Vector2(1.46, 1.32), Vector2(1.04, 2.08)],
	[2.42, Vector2(0.90, 0.50), Vector2(0.90, 1.08), Vector2(1.42, 1.08), Vector2(1.46, 1.29), Vector2(1.00, 1.74)],
	[3.28, Vector2(0.88, 0.62), Vector2(0.88, 1.03), Vector2(1.26, 1.05), Vector2(1.29, 1.19), Vector2(0.90, 1.42)],
	[3.72, Vector2(0.78, 0.84), Vector2(0.78, 0.98), Vector2(1.00, 1.02), Vector2(1.02, 1.10), Vector2(0.82, 1.18)],
]

func _hide(wash: float, t := 1.0, open := 1.0) -> void:
	steel(PAINT, (OLIVE * t * rng.randf_range(0.93, 1.07)).lerp(WASH, wash * rng.randf_range(0.55, 1.0)), 0.26 + 0.30 * wash, open)

# A flat of points at z, counter-clockwise as its front looks at you; `back` it looks behind.
func _flat(z: float, pts: Array, back := false) -> void:
	var p := PackedVector3Array()
	for q: Vector2 in pts:
		p.append(Vector3(q.x, q.y, z))
	if back:
		p.reverse()
	k.face(S, p)

# Where on its leaning side: `z` along it, `t` up the plate; +z is out of it.
static func _lean(s: float, z: float, t: float, out_ := 0.0) -> Transform3D:
	var n := Vector3(s * 0.875, 0.484, 0.0)
	var up := Vector3(-s * 0.484, 0.875, 0.0)
	return Transform3D(Basis(up.cross(n), up, n), Vector3(s * 1.46, 1.32, z) + up * t * 0.868 + n * out_)

# One of its carriers, its nose to +z. `o`: wash 0..1, lit, hot (its engine
# running), ramp (its back let down, a lamp on inside), hatch (one stood open),
# blade (a plough on its nose), turn (its turret's, in degrees).
func carrier(xf: Transform3D, o := {}) -> void:
	k.cell(xf.origin)
	var f0 := k.frame
	k.frame = f0 * xf
	var wash: float = o.get("wash", 0.0)
	var hot: bool = o.get("hot", false)
	var ramp: bool = o.get("ramp", false)
	for i in HULL.size() - 1:
		var p: Array = HULL[i]
		var q: Array = HULL[i + 1]
		var z0: float = p[0]
		var z1: float = q[0]
		for s: float in [-1.0, 1.0]:
			for e in 4:
				_hide(wash if e > 1 else 0.0, [0.45, 0.30, 0.90, 1.0][e], [0.32, 0.15, 0.66, 1.0][e])
				var a: Vector2 = p[e + 1]
				var b: Vector2 = p[e + 2]
				var c: Vector2 = q[e + 1]
				var d: Vector2 = q[e + 2]
				if s > 0.0:
					k.quad(S, Vector3(c.x, c.y, z1), Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(d.x, d.y, z1))
				else:
					k.quad(S, Vector3(-a.x, a.y, z0), Vector3(-c.x, c.y, z1), Vector3(-d.x, d.y, z1), Vector3(-b.x, b.y, z0))
		_hide(wash)
		var r0: Vector2 = p[5]
		var r1: Vector2 = q[5]
		k.quad(S, Vector3(-r1.x, r1.y, z1), Vector3(r1.x, r1.y, z1), Vector3(r0.x, r0.y, z0), Vector3(-r0.x, r0.y, z0))
	var n: Array = HULL[5]
	_hide(wash, 0.92, 0.7)
	_flat(3.72, [Vector2(-n[3].x, n[3].y), n[3], n[4], n[5], Vector2(-n[5].x, n[5].y), Vector2(-n[4].x, n[4].y)])
	_flat(3.72, [Vector2(-n[1].x, n[1].y), n[1], n[2], Vector2(-n[2].x, n[2].y)])
	if ramp:
		_belly(wash)
	else:
		_hide(wash, 0.95, 0.75)
		_flat(-3.62, [Vector2(-1.36, 1.10), Vector2(1.36, 1.10), Vector2(1.40, 1.32), Vector2(1.00, 1.98), Vector2(-1.00, 1.98), Vector2(-1.40, 1.32)], true)
		_flat(-3.62, [Vector2(-0.86, 0.72), Vector2(0.86, 0.72), Vector2(0.88, 1.10), Vector2(-0.88, 1.10)], true)
		for s: float in [-1.0, 1.0]:
			_hide(wash, 1.05, 0.8)
			k.box(S, Vector3(0.62, 1.02, 0.05), Transform3D(Basis.IDENTITY, Vector3(s * 0.33, 1.38, -3.64)), 0.015)
			k.small = true
			steel(PAINT, Color(0.09, 0.09, 0.08), 0.4)
			k.box(S, Vector3(0.05, 0.16, 0.04), Transform3D(Basis.IDENTITY, Vector3(s * 0.09, 1.40, -3.68)), 0.008)
			for y: float in [1.02, 1.74]:
				k.rod(S, Vector3(s * 0.62, y, -3.66), Vector3(s * 0.62, y + 0.12, -3.66), 0.022, -1.0, 6)
			k.box(S, Vector3(0.20, 0.09, 0.05), Transform3D(Basis.IDENTITY, Vector3(s * 0.33, 1.66, -3.675)), 0.01)
			k.small = false
			if rng.randf() < 0.6:
				jerry(Transform3D(Basis.IDENTITY, Vector3(s * 1.02, 1.12, -3.73)))
	# the seams where plate meets plate
	k.small = true
	_hide(wash * 0.7, 1.12)
	for s: float in [-1.0, 1.0]:
		for e: int in [4, 5]:
			var line := PackedVector3Array()
			for p: Array in HULL:
				line.append(Vector3(s * (p[e] as Vector2).x, (p[e] as Vector2).y, p[0]))
			k.tube(S, line, 0.013, -1.0, 4)
	k.small = false
	for z: float in [2.42, 1.10, -1.02, -2.30]:
		for s: float in [-1.0, 1.0]:
			_wheel(Vector3(s * 1.18, 0.53, z), s, 0.54, 0.34, 0.10 if z > 1.0 else 0.0)
	for s: float in [-1.0, 1.0]:
		# a door low in its side between the wheels, ports to fire from, its silencer
		_hide(wash, 1.06)
		k.box(S, Vector3(0.76, 0.66, 0.045), _lean(s, 0.05, 0.48, 0.012), 0.015)
		k.small = true
		steel(PAINT, Color(0.10, 0.10, 0.09), 0.4)
		k.box(S, Vector3(0.05, 0.05, 0.05), _lean(s, 0.05 + 0.26, 0.52, 0.05), 0.01)
		for z: float in [-0.95, -1.75, 0.85]:
			var at_ := _lean(s, z, 0.60, 0.0)
			k.rod(S, at_.origin, at_.origin + at_.basis.z * 0.05, 0.065, -1.0, 9, true)
			k.box(S, Vector3(0.17, 0.07, 0.05), _lean(s, z, 0.83, 0.02), 0.01)
		steel(GALV, Color(0.36, 0.36, 0.36), 0.5)
		k.rod(S, Vector3(s * 1.09, 2.15, -3.0), Vector3(s * 1.09, 2.15, 0.3), 0.014, -1.0, 5)
		for z: float in [-3.0, -1.9, -0.8, 0.3]:
			k.rod(S, Vector3(s * 1.09, 2.15, z), Vector3(s * 1.03, 2.06, z), 0.012, -1.0, 4)
		k.small = false
		steel(RUST, Color(0.5, 0.5, 0.5), 0.6, 0.8)
		var ex := _lean(s, -2.62, 0.62, 0.13)
		k.rod(S, ex.origin + Vector3(0.0, 0.0, 0.42), ex.origin - Vector3(0.0, 0.0, 0.42), 0.105, -1.0, 10, true)
		k.rod(S, ex.origin - Vector3(0.0, 0.0, 0.40), ex.origin + Vector3(s * 0.05, 0.03, -0.80), 0.042, -1.0, 7)
		_hide(wash, 0.85, 0.8)
		k.box(S, Vector3(0.96, 0.30, 0.03), _lean(s, -2.60, 0.62, 0.255), 0.01)
		if rng.randf() < 0.75:
			lozenge(_lean(s, 1.45, 0.50, 0.006), 0.25)
		# lamps on its nose behind their bars
		_hide(wash, 0.9)
		k.rod(S, Vector3(s * 0.98, 1.36, 2.96), Vector3(s * 0.98, 1.36, 3.14), 0.105, -1.0, 11, true)
		steel(LENS, Color(1.0, 0.92, 0.75), 0.9 if o.get("lit", false) else 0.03)
		k.rod(S, Vector3(s * 0.98, 1.36, 3.13), Vector3(s * 0.98, 1.36, 3.155), 0.088, -1.0, 11, true)
		k.small = true
		steel(PAINT, Color(0.10, 0.10, 0.09), 0.4)
		for q: float in [-0.07, 0.07]:
			k.tube(S, PackedVector3Array([Vector3(s * 0.98 + q, 1.20, 3.12), Vector3(s * 0.98 + q, 1.24, 3.22), Vector3(s * 0.98 + q, 1.48, 3.22), Vector3(s * 0.98 + q, 1.50, 3.02)]), 0.010, -1.0, 4)
		steel(LENS, Color(1.0, 0.10, 0.05), 0.9 if o.get("lit", false) else 0.04)
		k.box(S, Vector3(0.12, 0.06, 0.03), Transform3D(Basis.IDENTITY, Vector3(s * 1.20, 1.18, -3.63)), 0.008)
		# two panes to drive by, each with its plate propped over it
		var ws := Transform3D(Basis(Vector3.RIGHT, Vector3(0.0, 0.586, -0.810), Vector3(0.0, 0.810, 0.586)), Vector3(s * 0.46, 1.915, 2.18))
		steel(PAINT, Color(0.12, 0.12, 0.11), 0.4)
		k.box(S, Vector3(0.70, 0.40, 0.03), ws, 0.01)
		steel(GLASS, Color.WHITE, 0.10)
		k.box(S, Vector3(0.58, 0.29, 0.02), ws.translated_local(Vector3(0.0, 0.0, 0.012)), 0.0)
		k.small = false
		_hide(wash)
		k.box(S, Vector3(0.70, 0.36, 0.03), ws * Transform3D(Basis(Vector3.RIGHT, -1.35 if hot else -0.06), Vector3(0.0, 0.20, 0.04 if not hot else 0.02)) * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, 0.02)), 0.008)
	# hatches, one of them stood up perhaps
	for s: float in [-1.0, 1.0]:
		_hide(wash, 1.04)
		var hx := Vector3(s * 0.50, 2.10, 1.46)
		k.cyl(S, 0.34, 0.33, 0.05, Transform3D(Basis.IDENTITY, hx), 16)
		if o.get("hatch", false) and s < 0.0:
			steel(TRIM, Color(0.01, 0.01, 0.01), 0.5, 0.2)
			k.cyl(S, 0.27, 0.27, 0.012, Transform3D(Basis.IDENTITY, hx + Vector3(0.0, 0.03, 0.0)), 16)
			_hide(wash, 1.04)
			k.cyl(S, 0.30, 0.30, 0.05, Transform3D(Basis(Vector3.RIGHT, -1.4), hx + Vector3(0.0, 0.31, -0.33)), 16)
		else:
			k.cyl(S, 0.30, 0.28, 0.05, Transform3D(Basis.IDENTITY, hx + Vector3(0.0, 0.045, 0.0)), 16)
		k.small = true
		steel(PAINT, Color(0.08, 0.08, 0.08), 0.4)
		k.box(S, Vector3(0.18, 0.09, 0.07), Transform3D(Basis.IDENTITY, hx + Vector3(0.0, 0.05, 0.40)), 0.01)
		k.small = false
	# the louvres over its engine
	for z: float in [-2.05, -2.92]:
		_hide(wash, 0.9)
		k.box(S, Vector3(1.50, 0.04, 0.78), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.09, z)), 0.01)
		k.small = true
		steel(PAINT, Color(0.07, 0.07, 0.07), 0.4, 0.6)
		for q in 6:
			k.box(S, Vector3(1.30, 0.03, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 2.115, z - 0.28 + 0.112 * float(q))), 0.0)
		k.small = false
	_turret(float(o.get("turn", 0.0)), wash)
	_lashed(hot)
	if o.get("blade", false):
		_plough()
	# snow
	var deep := 2.1 if gale else 1.0
	if not hot:
		w.pillow(at(0.0, 2.10, -2.35), 1.96, 2.1, 0.13 * deep, xf.origin.x)
		w.pillow(Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(0.0, 1.585, 2.86)), 1.78, 0.80, 0.08 * deep, xf.origin.x + 3.0)
	if not o.get("hatch", false):
		w.pillow(at(0.0, 2.12, 1.45), 1.80, 0.86, 0.08 * deep, xf.origin.x + 5.0)
	w.pillow(at(0.0, 2.50, 0.30), 0.84, 0.80, 0.09 * deep, xf.origin.x + 7.0, 0.02)
	k.frame = f0
	if not _gone:
		var c := PackedVector3Array()
		for s: float in [-1.0, 1.0]:
			for z: float in [-3.62, 1.95]:
				c.append_array([Vector3(s * 1.42, 0.2, z), Vector3(s * 1.46, 1.32, z), Vector3(s * 1.04, 2.09, z)])
			c.append_array([Vector3(s * 1.00, 1.74, 2.42), Vector3(s * 1.46, 1.29, 2.42), Vector3(s * 1.02, 0.25, 3.72), Vector3(s * 1.02, 1.10, 3.72), Vector3(s * 0.82, 1.18, 3.72)])
		fk.collide_hull(c, xf, "steel")
		fk.collide_cyl(0.58, 0.44, xf.translated_local(Vector3(0.0, 2.30, 0.35)), "steel")

# Its back let down: a ramp on the snow, the benches, a lamp on inside.
func _belly(wash: float) -> void:
	_hide(wash, 0.95, 0.75)
	for s: float in [-1.0, 1.0]:
		var side: Array = [Vector2(s * 0.68, 1.10), Vector2(s * 1.36, 1.10), Vector2(s * 1.40, 1.32), Vector2(s * 1.06, 1.88), Vector2(s * 0.68, 1.88)]
		_flat(-3.62, side, s > 0.0)
		_flat(-3.62, [Vector2(s * 0.68, 0.72), Vector2(s * 0.86, 0.72), Vector2(s * 0.88, 1.10), Vector2(s * 0.68, 1.10)], s > 0.0)
	_flat(-3.62, [Vector2(-1.06, 1.88), Vector2(1.06, 1.88), Vector2(1.00, 1.98), Vector2(-1.00, 1.98)], true)
	# inside
	steel(PAINT, Color(0.30, 0.31, 0.27), 0.25, 0.62)
	const Z0 := -3.62
	const Z1 := -1.30
	k.quad(S, Vector3(-0.68, 0.72, Z0), Vector3(0.68, 0.72, Z0), Vector3(0.68, 0.72, Z1), Vector3(-0.68, 0.72, Z1))
	k.quad(S, Vector3(-0.68, 1.88, Z1), Vector3(0.68, 1.88, Z1), Vector3(0.68, 1.88, Z0), Vector3(-0.68, 1.88, Z0))
	k.quad(S, Vector3(0.68, 0.72, Z1), Vector3(-0.68, 0.72, Z1), Vector3(-0.68, 1.88, Z1), Vector3(0.68, 1.88, Z1))
	k.quad(S, Vector3(-0.68, 0.72, Z1), Vector3(-0.68, 0.72, Z0), Vector3(-0.68, 1.88, Z0), Vector3(-0.68, 1.88, Z1))
	k.quad(S, Vector3(0.68, 0.72, Z0), Vector3(0.68, 0.72, Z1), Vector3(0.68, 1.88, Z1), Vector3(0.68, 1.88, Z0))
	for s: float in [-1.0, 1.0]:
		steel(STUFF, Color(0.16, 0.15, 0.12), 0.5, 0.7)
		k.box(S, Vector3(0.36, 0.08, 2.1), Transform3D(Basis.IDENTITY, Vector3(s * 0.49, 1.10, -2.45)), 0.03)
		k.box(S, Vector3(0.08, 0.40, 2.1), Transform3D(Basis.IDENTITY, Vector3(s * 0.64, 1.42, -2.45)), 0.03)
	steel(LENS, Color(1.0, 0.72, 0.42), 0.9)
	k.box(S, Vector3(0.10, 0.03, 0.26), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.855, -2.3)), 0.01)
	if not _gone and not gale:
		art.lamp(k.frame * Vector3(0.0, 1.55, -2.9), WARM, 5.0, 1.3)
	# the ramp
	var rp := Transform3D(Basis(Vector3.RIGHT, -0.46), Vector3(0.0, 0.36, -4.34))
	_hide(wash, 0.9, 0.7)
	k.box(S, Vector3(1.34, 0.06, 1.56), rp, 0.012)
	k.small = true
	steel(PAINT, Color(0.10, 0.10, 0.09), 0.5, 0.6)
	for q in 7:
		k.box(S, Vector3(1.22, 0.03, 0.05), rp.translated_local(Vector3(0.0, 0.04, -0.66 + 0.22 * float(q))), 0.0)
	for s: float in [-1.0, 1.0]:
		k.rod(S, Vector3(s * 0.70, 1.62, -3.64), rp * Vector3(s * 0.64, 0.04, -0.30), 0.012, -1.0, 4)
	k.small = false
	solid(Vector3(1.34, 0.06, 1.56), k.frame * rp)

# A low cone on the roof, a heavy barrel out of it and a light one beside.
func _turret(turn: float, wash: float) -> void:
	var o := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(0.0, 2.08, 0.35))
	_hide(wash, 1.02)
	k.turned(S, PackedVector2Array([Vector2(0.70, 0.0), Vector2(0.68, 0.07), Vector2(0.52, 0.36), Vector2(0.38, 0.43), Vector2(0.0, 0.44)]), o, 14)
	k.box(S, Vector3(0.36, 0.26, 0.34), o * Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0.0, 0.23, 0.56)), 0.04)
	var g := o * Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(-0.03, 0.24, 0.66))
	steel(PAINT, Color(0.085, 0.088, 0.080), 0.3)
	k.rod(S, g.origin, g * Vector3(0.0, 0.0, 0.62), 0.045, -1.0, 9)
	k.rod(S, g * Vector3(0.0, 0.0, 0.62), g * Vector3(0.0, 0.0, 1.72), 0.029, 0.024, 8)
	k.rod(S, g * Vector3(0.0, 0.0, 1.68), g * Vector3(0.0, 0.0, 1.86), 0.040, -1.0, 8, true)
	k.small = true
	k.rod(S, g * Vector3(0.12, 0.0, -0.05), g * Vector3(0.12, 0.0, 0.52), 0.015, -1.0, 6)
	k.box(S, Vector3(0.13, 0.14, 0.16), o.translated_local(Vector3(-0.30, 0.42, 0.20)), 0.02)
	steel(GLASS, Color.WHITE, 0.05)
	k.box(S, Vector3(0.10, 0.08, 0.01), o.translated_local(Vector3(-0.30, 0.43, 0.285)), 0.0)
	# its whip
	steel(PAINT, Color(0.06, 0.06, 0.06), 0.2)
	k.cyl(S, 0.04, 0.03, 0.12, Transform3D(Basis.IDENTITY, Vector3(-0.84, 2.15, -0.75)), 8)
	k.tube(S, PackedVector3Array([Vector3(-0.84, 2.2, -0.75), Vector3(-0.85, 3.2, -0.80), Vector3(-0.90, 4.2, -1.02)]), 0.011, 0.004, 4)
	k.small = false

# What the men have tied to the outside of it.
func _lashed(hot: bool) -> void:
	cloth(CANVAS, DUCK * rng.randf_range(0.75, 1.05), rng.randf())
	var z := -1.12
	k.tube(C, PackedVector3Array([Vector3(-0.92, 2.22, z), Vector3(-0.3, 2.21, z + 0.02), Vector3(0.35, 2.22, z - 0.01), Vector3(0.92, 2.22, z)]), 0.125, -1.0, 9, true)
	k.small = true
	steel(STUFF, CORD, 0.5)
	for x: float in [-0.62, 0.05, 0.6]:
		k.turned(S, PackedVector2Array([Vector2(0.132, -0.02), Vector2(0.137, 0.0), Vector2(0.132, 0.02)]), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 2.22, z)), 10)
	k.small = false
	for q in 2 + rng.randi() % 3:
		steel(STUFF, [Color(0.20, 0.19, 0.14), Color(0.15, 0.16, 0.12), Color(0.24, 0.21, 0.15)][rng.randi() % 3], 0.5)
		var x := -0.72 + 0.44 * float(q)
		k.box(S, Vector3(0.36, 0.30, 0.24), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3(x, 2.24, -0.72)), 0.07)
	if rng.randf() < 0.6:
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		_hide(0.0, 0.9)
		k.box(S, Vector3(0.30, 0.20, 1.0), Transform3D(Basis.IDENTITY, Vector3(s * 1.26, 1.74, 1.05)), 0.02)
	if not hot and rng.randf() < 0.5:
		crate(at(0.55, 2.10, -1.65, 84.0), Vector3(0.62, 0.26, 0.36), rng.randf() < 0.5)

func _plough() -> void:
	var pr := [Vector2(4.02, 0.06), Vector2(3.96, 0.32), Vector2(4.02, 0.62), Vector2(4.20, 0.92)]
	for q in 3:
		_hide(0.0, 0.8, 0.5)
		var a: Vector2 = pr[q]
		var b: Vector2 = pr[q + 1]
		k.beam(S, Vector3(0.0, a.y, a.x), Vector3(0.0, b.y, b.x), 2.96, 0.04, 0.0, Vector3.BACK)
	steel(BRIGHT, Color(0.45, 0.45, 0.46), 0.55, 0.6)
	k.box(S, Vector3(2.98, 0.10, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.09, 4.03)), 0.01)
	for s: float in [-1.0, 1.0]:
		_hide(0.0, 0.7, 0.6)
		k.beam(S, Vector3(s * 0.70, 0.80, 3.60), Vector3(s * 0.90, 0.40, 3.98), 0.12, 0.12, 0.01)
		k.beam(S, Vector3(s * 0.55, 1.05, 3.68), Vector3(s * 0.55, 0.80, 4.06), 0.06, 0.06, 0.01)
	if not _gone:
		solid(Vector3(2.96, 0.9, 0.3), k.frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 4.05)))

# ----------------------------------------------------------------- lorries ----

# Snow on a lorry's canvas (fort_base.gd `_hoops`): it lies to the cloth, thin
# over the hoops, deep in the hollows between, and stops where the cloth turns down.
func _on_canvas(deep: float, sd: float) -> void:
	k.of(0.0, sd)
	k.col = Color.WHITE
	var rows: Array = []
	for j in 23:
		var t := float(j) / 22.0
		var z := lerpf(-3.70, 0.585, t)
		var dip := 0.045 * absf(sin((z + 3.68) / 4.26 * PI * 4.0))
		var row := PackedVector3Array()
		for u: float in [-1.0, -0.94, -0.72, -0.38, 0.0, 0.38, 0.72, 0.94, 1.0]:
			var x := u * (1.02 + 0.09 * Snow.soft(z * 1.9, sd * 3.0 + signf(u) * 5.0))
			var a := absf(x) / (1.0 - dip * 0.8)
			var y := lerpf(3.01, 2.98, a / 0.5) if a < 0.5 else lerpf(2.98, 2.89, (a - 0.5) / 0.47)
			y -= dip * 1.4
			if a > 0.97:
				y = lerpf(2.89 - dip * 1.4, 2.55, (a - 0.97) / 0.20)
			var on := (1.0 - pow(absf(u), 3.4)) * smoothstep(0.0, 0.07, t) * smoothstep(0.0, 0.05, 1.0 - t)
			y += lerpf(-0.02, 0.012 + deep * (0.045 + dip * 2.0) * (1.0 + 0.8 * Snow.soft(x * 1.3 + sd, z * 0.9)), sqrt(on))
			row.append(Vector3(x, y, z))
		rows.append(row)
	rows.reverse()
	w.grid(Snow.SNOW, rows)

# A lorry, its nose to +z: "tilt" its canvas up, "down" the same with its
# tailboard let down, "flat" a load under a sheet, "tanker", "box" a cabin on it.
func haul(xf: Transform3D, what: String, o := {}) -> void:
	k.cell(xf.origin)
	var f0 := k.frame
	k.frame = f0 * xf
	cars._body = Cars.PAINT
	var hot: bool = o.get("hot", false)
	var deep := 2.1 if gale else 1.0
	_running(false)
	match what:
		"tanker":
			_tank()
			w.pillow(at(0.0, 2.88, -1.55), 0.72, 3.5, 0.09 * deep, xf.origin.x)
		"box":
			_cabin(bool(o.get("lit", false)))
			w.pillow(at(0.0, 3.17, -1.57), 2.30, 4.1, 0.15 * deep, xf.origin.x)
		"flat":
			_bed(false, false)
			k.frame = f0
			sheeted(xf * at(0.0, 1.22, -1.55), Vector3(2.0, rng.randf_range(0.95, 1.35), 3.7))
			k.frame = f0 * xf
		_:
			_bed(what == "down", false)
			_hoops(true, false)
			_on_canvas(deep, xf.origin.x)
	_cab(false, bool(o.get("lit", false)))
	steel(LENS, Color(1.0, 0.10, 0.05), 0.9 if o.get("lit", false) else 0.04)
	k.small = true
	for s: float in [-1.0, 1.0]:
		k.box(S, Vector3(0.13, 0.08, 0.03), Transform3D(Basis.IDENTITY, Vector3(s * 0.98, 1.02, -3.74)), 0.01)
	k.small = false
	w.pillow(at(0.0, 2.655, 1.33), 2.0, 0.98, 0.12 * deep, xf.origin.x + 2.0)
	if not hot:
		w.pillow(at(0.0, 1.72, 2.76), 1.16, 1.22, 0.10 * deep, xf.origin.x + 4.0)
		for s: float in [-1.0, 1.0]:
			w.ledge(Vector3(s * 0.93, 1.21, 1.8), Vector3(s * 0.93, 1.21, 2.42), 0.42, 0.07 * deep, xf.origin.x + s)
	k.frame = f0
	var top := 2.92 if what != "flat" else 1.86
	if what == "box":
		top = 3.17
	solid(Vector3(2.4, top - 0.10, 4.4), xf.translated_local(Vector3(0.0, 0.10 + (top - 0.10) * 0.5, -1.53)), "steel" if what in ["tanker", "box"] else "wood")
	solid(Vector3(2.1, 2.55, 1.35), xf.translated_local(Vector3(0.0, 1.38, 1.40)))
	solid(Vector3(2.1, 1.6, 1.5), xf.translated_local(Vector3(0.0, 0.9, 2.75)))

func _tank() -> void:
	var o := Transform3D(Basis(Vector3(1.24, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0)), Vector3(0.0, 2.02, -1.55))
	steel(PAINT, OLIVE * rng.randf_range(0.92, 1.08), 0.34)
	k.turned(S, PackedVector2Array([Vector2(0.0, -2.12), Vector2(0.52, -2.10), Vector2(0.78, -1.98), Vector2(0.84, -1.82), Vector2(0.84, 1.82), Vector2(0.78, 1.98), Vector2(0.52, 2.10), Vector2(0.0, 2.12)]), o, 20)
	steel(PAINT, OLIVE * 0.75, 0.4)
	for y: float in [-1.3, 0.0, 1.3]:
		k.turned(S, PackedVector2Array([Vector2(0.845, y - 0.04), Vector2(0.865, y - 0.03), Vector2(0.865, y + 0.03), Vector2(0.845, y + 0.04)]), o, 20)
		k.box(S, Vector3(1.5, 0.34, 0.16), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.20, -1.55 + y)), 0.02)
	steel(GALV, Color(0.42, 0.42, 0.42), 0.4)
	k.box(S, Vector3(0.62, 0.03, 3.7), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.87, -1.55)), 0.0)
	steel(PAINT, OLIVE * 0.9, 0.4)
	for z: float in [-2.6, -1.0]:
		k.cyl(S, 0.23, 0.21, 0.10, at(0.0, 2.93, z), 14)
	for s: float in [-1.0, 1.0]:
		k.box(S, Vector3(0.34, 0.42, 1.25), Transform3D(Basis.IDENTITY, Vector3(s * 0.98, 0.94, -0.10)), 0.03)
		k.small = true
		steel(GALV, Color(0.40, 0.40, 0.40), 0.5)
		k.rod(S, Vector3(s * 0.24, 0.95, -3.78), Vector3(s * 0.24, 2.92, -3.70), 0.018, -1.0, 5)
		k.small = false
		steel(PAINT, OLIVE * 0.9, 0.4)
	k.small = true
	for q in 6:
		steel(GALV, Color(0.40, 0.40, 0.40), 0.5)
		k.rod(S, Vector3(-0.24, 1.15 + 0.3 * float(q), -3.77), Vector3(0.24, 1.15 + 0.3 * float(q), -3.77), 0.014, -1.0, 5)
	steel(PAINT, Color(0.45, 0.08, 0.05), 0.3)
	k.turned(S, PackedVector2Array([Vector2(0.11, -0.015), Vector2(0.125, 0.0), Vector2(0.11, 0.015)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.62, 1.15, -3.75)), 12)
	k.small = false

# A cabin: whoever talks to the rest of them sits in it.
func _cabin(lit: bool) -> void:
	steel(PAINT, OLIVE * rng.randf_range(0.95, 1.08), 0.26)
	k.box(S, Vector3(2.36, 1.98, 4.22), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.18, -1.57)), 0.07)
	for s: float in [-1.0, 1.0]:
		for q in 6:
			steel(PAINT, OLIVE * 0.9, 0.3)
			k.box(S, Vector3(0.03, 1.86, 0.06), Transform3D(Basis.IDENTITY, Vector3(s * 1.185, 2.18, -3.45 + 0.75 * float(q))), 0.0)
		steel(PAINT, Color(0.10, 0.10, 0.09), 0.3)
		k.box(S, Vector3(0.04, 0.42, 0.62), Transform3D(Basis.IDENTITY, Vector3(s * 1.19, 2.45, -1.95)), 0.01)
		steel(LENS if lit else GLASS, Color(1.0, 0.66, 0.34), 0.30 if lit else 0.05)
		k.box(S, Vector3(0.05, 0.32, 0.52), Transform3D(Basis.IDENTITY, Vector3(s * 1.192, 2.45, -1.95)), 0.0)
		lozenge(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.188, 2.0, -0.40)), 0.30)
	steel(PAINT, OLIVE * 0.98, 0.35)
	k.box(S, Vector3(0.82, 1.66, 0.05), Transform3D(Basis.IDENTITY, Vector3(-0.25, 2.12, -3.70)), 0.015)
	k.box(S, Vector3(0.80, 0.05, 0.34), Transform3D(Basis.IDENTITY, Vector3(-0.25, 0.82, -3.92)), 0.01)
	k.box(S, Vector3(0.80, 0.05, 0.30), Transform3D(Basis.IDENTITY, Vector3(-0.25, 0.48, -4.02)), 0.01)
	k.small = true
	steel(PAINT, Color(0.09, 0.09, 0.09), 0.4)
	k.box(S, Vector3(0.05, 0.14, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.08, 2.05, -3.75)), 0.01)
	for q in 4:
		k.box(S, Vector3(0.44, 0.03, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.75, 2.55 + 0.07 * float(q), -3.70)), 0.0)
	k.small = false
	# its mast, folded along the roof
	steel(GALV, Color(0.38, 0.38, 0.38), 0.4)
	for x: float in [-0.95, -0.86]:
		k.rod(S, Vector3(x, 3.24, -3.75), Vector3(x, 3.26, 2.10), 0.035, 0.026, 7)
	k.tube(S, PackedVector3Array([Vector3(0.95, 3.17, 0.2), Vector3(0.96, 4.3, 0.15), Vector3(1.02, 5.7, -0.05)]), 0.014, 0.004, 4)

# ---------------------------------------------------------------- the jam ----

func build() -> void:
	var to := Road.at_x(94.5)
	_file(1.0, NORTH, Road.first(), to)
	_file(-1.0, SOUTH, Road.first(), to)
	# and back up the hill out of sight
	_gone = true
	_file(1.0, ["tilt", "apc", "tilt", "flat", "tilt"], to + 0.4, Road.at_x(152.0))
	_file(-1.0, ["apc", "tilt", "tilt", "tanker", "tilt"], to + 1.0, Road.at_x(148.0))
	_gone = false
	_trodden()
	_tree()
	_halted()

func _file(side: float, kinds: Array, from: float, to: float) -> void:
	var s := from
	var on_ := rng.randf_range(0.0, Road.SLACK)      # (how far on this file stands, this run of it)
	for what: String in kinds:
		if what == "|":
			s += Road.SLACK + Road.WAY * 2.0
			on_ = rng.randf_range(0.0, Road.SLACK)
			continue
		if s + LONG > to:
			return
		var o := {hot = rng.randf() < 0.34, lit = rng.randf() < 0.26, wash = 0.0 if rng.randf() < 0.6 else rng.randf_range(0.4, 0.8), turn = rng.randf_range(-24.0, 24.0), hatch = rng.randf() < 0.3}
		var heavy := what in ["apc", "plough", "ramp"]
		var out_ := (1.93 if heavy else 1.68) + rng.randf_range(0.0, 0.10)
		var yaw := rng.randf_range(-1.3, 1.3)
		if rng.randf() < 0.18:
			# pulled out to look past the one in front, and stuck there
			out_ += rng.randf_range(0.55, 0.95)
			yaw = -side * rng.randf_range(5.0, 10.0)
		if what == "plough":
			o.merge({blade = true, lit = true, hot = true, wash = 0.0, turn = 0.0}, true)
		elif what == "ramp":
			o["ramp"] = true
		if gale:
			o.merge({hot = false, lit = what == "plough", hatch = false}, true)
		var xf := Road.parked_s(s + on_ + LONG * 0.5 + rng.randf_range(-0.10, 0.10), side * out_, yaw, 5.4 if not heavy else 4.7, 2.2)
		_put(what, xf, o)
		if _said:
			print("CONVOY %s %-6s x %.1f z %.1f  s %.1f" % ["north" if side > 0.0 else "south", what, xf.origin.x, xf.origin.z, s])
		s += Road.SLOT

func _put(what: String, xf: Transform3D, o: Dictionary) -> void:
	if what in ["apc", "plough", "ramp"]:
		carrier(xf, o)
	else:
		haul(xf, what, o)
	if _gone:
		return
	places.append([xf, LONG * 0.5, what])
	# the ground under it: bare, and the snow round it dirty
	for z: float in [-2.6, -0.9, 0.9, 2.6]:
		var p := xf * Vector3(0.0, 0.0, z)
		art.ground.dab(Road.MUD, p.x, p.z, 1.7, 0.55)
	if o.get("lit", false):
		var p := xf * Vector3(0.0, 1.3, 4.0)
		if what == "plough":
			art.spot(p, xf * Vector3(0.0, 0.7, 14.0), Color(1.0, 0.86, 0.62), 24.0, 9.0, 32.0, 1.6)
		else:
			art.lamp(p, Color(1.0, 0.84, 0.60), 5.5, 1.5)
		art.lamp(xf * Vector3(0.0, 1.1, -4.1), Color(1.0, 0.16, 0.08), 3.2, 0.5)
	if o.get("hot", false):
		var tail := xf * (Vector3(1.42, 1.85, -3.3) if what in ["apc", "plough", "ramp"] else Vector3(1.25, 0.6, -0.4))
		_steam(tail, xf.basis * Vector3(0.5, 0.35, -0.8))

# Breath off an engine left running.
func _steam(p: Vector3, way_: Vector3) -> void:
	if gale or not (art.main as Node).has_method("_puff"):
		return
	var c := CPUParticles3D.new()
	var quad: QuadMesh = art.main._puff(Color(0.70, 0.77, 0.88, 0.085), Vector2(0.9, 0.9))
	(quad.material as BaseMaterial3D).disable_receive_shadows = true
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	Build.props(c, {mesh = quad, amount = 14, lifetime = 2.6, position = p, direction = way_.normalized(), spread = 14.0, initial_velocity_min = 0.7, initial_velocity_max = 1.3,
		gravity = Vector3(0.25, 0.42, 0.15), damping_min = 0.4, damping_max = 0.7, scale_amount_min = 0.8, scale_amount_max = 1.9, scale_amount_curve = grow,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visibility_range_end = 55.0, preprocess = 2.0})
	(art.main as Node3D).add_child(c)

# Where they have walked up and down beside it all night.
func _trodden() -> void:
	for side: float in [1.0, -1.0]:
		var pts: Array = []
		var s := Road.at_x(-82.0)
		while s < Road.at_x(94.0):
			pts.append(Road.spot(s, side * rng.randf_range(4.0, 5.1)))
			s += 5.0
		art.ground.trail(Road.TROD, pts, 1.1, 0.8, 0.5)

# The spruce that stopped them: over the road from bank to bank, its crown in
# the wood to the north, one length of it sawn through already.
func _tree() -> void:
	var s := Road.at_x(Road.HEAD) - 1.6
	var root := Road.spot(s - 1.5, -8.6)
	var tip := Road.spot(s + 1.0, 12.5)
	var a := Road.on(root.x, root.y, 0.55)
	var b := Road.on(tip.x, tip.y, 0.85)
	art.fallen.append([a, b, 1])
	var d := (b - a).normalized()
	var l := a.distance_to(b)
	fk.collide_box(Vector3(0.9, 1.15, l), Transform3D(Basis.looking_at(-d, Vector3.UP), (a + b) * 0.5 - Vector3(0.0, 0.10, 0.0)), "wood")
	# (what is under its boughs nobody walks through)
	var mid := a.lerp(b, 0.72)
	fk.collide_box(Vector3(2.6, 1.3, l * 0.5), Transform3D(Basis.looking_at(-d, Vector3.UP), mid), "wood")
	k.cell(a)
	w.ledge(a + Vector3(0.0, 0.33, 0.0) + d * 0.6, a.lerp(b, 0.36) + Vector3(0.0, 0.30, 0.0), 0.62, 0.14, 3.0)
	# its plate of roots, stood on edge
	for q in 15:
		var t := TAU * float(q) / 15.0 + rng.randf_range(-0.2, 0.2)
		var side := d.cross(Vector3.UP).normalized() * cos(t) + Vector3.UP * sin(t)
		var e := a - d * rng.randf_range(0.2, 0.7) + side * rng.randf_range(1.0, 2.1)
		k.of(0.0, rng.randf())
		k.col = Color(1, 1, 1, 0.8)
		k.tube(Snow.LOG, PackedVector3Array([a + side * 0.18, a - d * 0.15 + side * 0.7, e]), 0.13, 0.02, 5)
	k.use(Snow.ROCKS, Color(0.46, 0.37, 0.28), 0.4)
	k.put(Kit.STONE, Kit.stones()[2], Transform3D(Basis.looking_at(-d, Vector3.UP) * Basis.from_scale(Vector3(2.3, 2.1, 0.8)), a - d * 0.15))
	# two lengths off its near side, sawn and rolled clear, and the dust of it
	for e: Array in [[-1.35, 2.9, 24.0], [-0.35, 4.1, -12.0]]:
		var p := Road.spot(s + 3.4 + float(e[0]), -float(e[1]) - 1.6)
		var o := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[2]))), Road.on(p.x, p.y, 0.30))
		k.of(0.0, rng.randf())
		k.col = Color(1, 1, 1, 0.9)
		w.timber_log(o * Vector3(-0.7, 0.0, 0.0), o * Vector3(0.7, 0.0, 0.0), 0.31, 0.30)
		mason(BOARDS, Color(0.66, 0.52, 0.34), 0.3)
		for x: float in [-0.705, 0.705]:
			k.cyl(M, 0.305, 0.305, 0.01, o * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.0, 0.0)), 14)
		solid(Vector3(1.4, 0.6, 0.6), o, "wood")

# What has been set down beside the road since: fires with something to sit on
# round them, fuel, stores for the house.
func _halted() -> void:
	for e: Array in [[-55.5, 6.9, 0.9], [2.5, 7.4, 1.0], [27.5, -7.2, 0.9], [57.0, 7.4, 0.9], [-78.0, -6.8, 0.9]]:
		var p := Road.spot(Road.at_x(e[0]), e[1])
		var c := Road.on(p.x, p.y)
		art.keep(p, 3.4)
		fire(c, e[2])
		art.ground.dab(Road.TROD, p.x, p.y, 3.4, 0.9)
		art.ground.dab(Road.MUD, p.x, p.y, 1.7, 0.8)
		var n := 3
		for q in n:
			var a := TAU * float(q) / float(n) + float(e[0])
			var o := Transform3D(Basis(Vector3.UP, -a), Road.on(p.x + cos(a) * 1.95, p.y + sin(a) * 1.95))
			if q == 1:
				k.of(0.0, rng.randf())
				k.col = Color(1, 1, 1, 0.9)
				k.cell(o.origin)
				w.timber_log(o * Vector3(0.0, 0.24, -0.85), o * Vector3(0.0, 0.24, 0.85), 0.25, 0.23, true, 11)
				solid(Vector3(0.5, 0.5, 1.7), o.translated_local(Vector3(0.0, 0.25, 0.0)), "wood")
			else:
				k.cell(o.origin)
				crate(o, Vector3(0.52, 0.42, 0.86), q == 0)
				solid(Vector3(0.52, 0.42, 0.86), o.translated_local(Vector3(0.0, 0.21, 0.0)), "wood")
	# fuel, by the tanker nearest the house
	for q in 5:
		var p := Road.spot(Road.at_x(-19.0 + 0.72 * float(q)), 5.2 + 0.3 * float(q % 2))
		drum(Transform3D(Basis(Vector3.UP, float(q)), Road.on(p.x, p.y)), DARK, q == 4)

func let_go() -> void:
	super()
	w = null
