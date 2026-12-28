extends RefCounted
# The hunter-killer: a small armed drone that hunts in the air over the
# garrison, built to look like it was made in the same grim world as the men it
# flies with: scuffed olive armour plate over a gunmetal frame, hazard paint
# worn off the duct lips, cable runs, vents.
#
# A raptor's build. A formed armoured hull carries a sensor head on a
# gimbal (one big lens with a red iris, two small ones under it) that turns to
# follow you like a bird's; slung under the head a short rotary gun that turns
# with it; four ducted fans on swept arms, the front pair long like wings and
# the rear pair short, each fan free to tilt and vector its thrust; a pair of
# clawed talons that hang under it when it hovers and fold up when it runs; a
# tail boom with a fin and an amber strobe.
#
# Rigid parts on pivots, not a skin: a machine moves at its joints. The meshes
# are built once and shared by every drone; build() hangs a fresh set of
# pivots on them. Faces -Z, the body pivot at its centre of mass.

const FortKit = preload("res://scripts/fortkit.gd")
const Build = preload("res://scripts/build.gd")

const HEAD_AT := Vector3(0.0, -0.015, -0.42)     # the gimbal, at the nose
const GUN_AT := Vector3(0.0, -0.085, -0.05)      # under the head, in the head's space
const MUZZLE := Vector3(0.0, 0.0, -0.4)          # the barrels' end, in the gun's space
const EYE_AT := Vector3(0.0, 0.012, -0.18)       # the big lens, in the head's space
# the fans: where each sits, and how big (the rear pair are the smaller)
const DUCTS := [[Vector3(0.66, 0.07, -0.34), 1.0], [Vector3(-0.66, 0.07, -0.34), 1.0],
	[Vector3(0.55, 0.05, 0.44), 0.8], [Vector3(-0.55, 0.05, 0.44), 0.8]]
const ARM_ROOTS := [Vector3(0.17, 0.04, -0.14), Vector3(-0.17, 0.04, -0.14), Vector3(0.15, 0.04, 0.24), Vector3(-0.15, 0.04, 0.24)]
const LEGS := [Vector3(0.085, -0.115, -0.02), Vector3(-0.085, -0.115, -0.02)]
const TAIL_AT := Vector3(0.0, 0.04, 0.62)

static var _cache := {}

# ------------------------------------------------------------- the build ----

# Every piece of a drone on its pivots. `mats` names its materials: hull (the
# armour, the one tinted when it is hit), dark (frame, gun, ducts), black
# (blades, grilles), hazard (worn paint), glass (lenses), eye (the iris,
# unshaded), disc (the blur of a spinning fan) and strobe.
static func build(mats: Dictionary, carrier := false) -> Dictionary:
	var m := _meshes(carrier)
	var body := Node3D.new()
	for part: Array in [["hull", "hull"], ["frame", "dark"], ["vents", "black"], ["paint", "hazard"]]:
		_mi(body, m[part[0]], mats[part[1]])
	var head := Node3D.new()
	head.position = HEAD_AT
	body.add_child(head)
	for part: Array in [["head", "hull"], ["head_frame", "dark"], ["lens", "glass"], ["iris", "eye"]]:
		_mi(head, m[part[0]], mats[part[1]])
	var gun := Node3D.new()
	gun.position = GUN_AT
	head.add_child(gun)
	_mi(gun, m["gun"], mats["dark"])
	var barrels := Node3D.new()
	barrels.position = Vector3(0.0, 0.0, -0.07)
	gun.add_child(barrels)
	_mi(barrels, m["barrels"], mats["dark"])
	var ducts: Array = []
	var rotors: Array = []
	for d: Array in DUCTS:
		var duct := Node3D.new()
		duct.position = d[0]
		duct.scale = Vector3.ONE * float(d[1])
		body.add_child(duct)
		_mi(duct, m["duct"], mats["dark"])
		_mi(duct, m["duct_paint"], mats["hazard"])
		var rotor := Node3D.new()
		rotor.position = Vector3(0.0, 0.012, 0.0)
		duct.add_child(rotor)
		_mi(rotor, m["blades"], mats["black"])
		var disc := _mi(duct, m["disc"], mats["disc"])
		disc.position.y = 0.012
		ducts.append(duct)
		rotors.append(rotor)
	var legs: Array = []
	for p: Vector3 in LEGS:
		var leg := Node3D.new()
		leg.position = p
		body.add_child(leg)
		_mi(leg, m["leg"], mats["dark"])
		legs.append(leg)
	var tail := Node3D.new()
	tail.position = TAIL_AT
	body.add_child(tail)
	_mi(tail, m["tail"], mats["dark"])
	var strobe := _mi(tail, m["strobe"], mats["strobe"])
	return {"body": body, "head": head, "gun": gun, "barrels": barrels, "ducts": ducts, "rotors": rotors,
		"legs": legs, "tail": tail, "strobe": strobe}

static func _mi(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	Build.props(mi, {
		mesh = mesh, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(mi)
	return mi

# ------------------------------------------------------------ the meshes ----

static func _meshes(carrier: bool) -> Dictionary:
	if _cache.has(carrier):
		return _cache[carrier]
	var parts := ["hull", "frame", "vents", "paint", "head", "head_frame", "lens", "iris", "gun", "barrels",
		"duct", "duct_paint", "blades", "disc", "leg", "tail", "strobe"]
	var st := {}
	for p in parts:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[p] = t
	_build_hull(st)
	_fairing(st, carrier)
	if carrier:
		_magazine(st)
	_build_head(st)
	_build_gun(st)
	_build_duct(st)
	_build_leg(st["leg"])
	_build_tail(st)
	var meshes := {}
	for p in parts:
		meshes[p] = (st[p] as SurfaceTool).commit()
	_cache[carrier] = meshes
	return meshes

# Separate silhouettes above the rotors. Sloped twin vanes on the scout,
# a high, ribbed cargo shroud on the heavier ochre airframe.
static func _fairing(st: Dictionary, carrier: bool) -> void:
	var hull: SurfaceTool = st["hull"]
	var rail: SurfaceTool = st["frame"]
	var stripe: SurfaceTool = st["paint"]
	for s: float in [-1.0, 1.0]:
		var a := Vector3(0.11 * s, 0.132, -0.118)
		_strut(rail, a, a + Vector3(0, 0, 0.386), 0.026, 0.028)
		if carrier:
			var at := Vector3(s * 0.163, 0.108, 0.054)
			_box(hull, Vector3(0.155, 0.224, 0.511), Transform3D(Basis.IDENTITY, at), 0.038)
			for z: float in [-0.142, 0.142]:
				_box(rail, Vector3(0.167, 0.238, 0.032), Transform3D(Basis.IDENTITY, at + Vector3(0, 0, z)), 0.009)
			for i in 5:
				_box(st["vents"], Vector3(0.109, 0.016, 0.02), Transform3D(Basis(Vector3.RIGHT, 0.34),
					at + Vector3(0, 0.113, (i - 2) * 0.044)), 0.004)
			for i in 3:
				_box(rail, Vector3(0.027, 0.113, 0.009), Transform3D(Basis(Vector3.BACK, -0.54),
					at + Vector3((i - 1) * 0.046, 0.008, -0.256)), 0.002)
		else:
			var mid := Vector3(s * 0.12, 0.167, 0.291)
			var vane := Basis(Vector3.FORWARD, s * 0.42) * Basis(Vector3.RIGHT, 0.48)
			_box(hull, Vector3(0.027, 0.251, 0.186), Transform3D(vane, mid), 0.008)
			_box(stripe, Vector3(0.031, 0.026, 0.179), Transform3D(vane, mid + vane.y * 0.081), 0.005)
		_strut(rail, Vector3(s * 0.132, 0.042, -0.18), Vector3(s * 0.488, 0.075, -0.251), 0.022, 0.02)
		_strut(stripe, Vector3(s * 0.254, 0.071, -0.194), Vector3(s * 0.456, 0.083, -0.242), 0.009, 0.011, 0.003)
		for i in 4:
			_box(st["vents"], Vector3(0.025, 0.081, 0.017), Transform3D(Basis(Vector3.RIGHT, 0.4),
				Vector3(s * 0.229, -0.007, -0.043 + i * 0.041)), 0.004)
	for i in 4:
		_box(rail, Vector3(0.102, 0.021, 0.023), Transform3D(Basis(Vector3.RIGHT, 0.32),
			Vector3(0, 0.174, 0.026 + i * 0.038)), 0.004)

# The carrier's three drums and their release cage share the airframe batches.
static func _magazine(st: Dictionary) -> void:
	var f: SurfaceTool = st["frame"]
	var c := Vector3(0, -0.13, 0.06)
	_box(f, Vector3(0.376, 0.045, 0.346), Transform3D(Basis.IDENTITY, c), 0.019)
	for i in 3:
		var at := c + Vector3.DOWN * (0.045 + i * 0.055)
		_cyl(f, 0.143, 0.15, 0.045, Transform3D(Basis.IDENTITY, at), 32)
		_cyl(st["paint"], 0.151, 0.151, 0.008, Transform3D(Basis.IDENTITY, at), 32)
		_cyl(st["vents"], 0.129, 0.14, 0.014, Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.024), 28)
	for i in 4:
		var rot := Basis(Vector3.UP, PI * 0.25 + i * PI * 0.5)
		var mount := c + rot.z * 0.163
		_box(f, Vector3(0.032, 0.194, 0.028), Transform3D(rot, mount + Vector3.DOWN * 0.086))
		_box(st["vents"], Vector3(0.048, 0.045, 0.058), Transform3D(rot, mount + Vector3.DOWN * 0.168))
		_box(st["hull"], Vector3(0.04, 0.064, 0.038), Transform3D(rot, mount + Vector3.DOWN * 0.029))
		_cyl(f, 0.013, 0.013, 0.012, Transform3D(rot * Basis(Vector3.RIGHT, PI * 0.5), mount + rot.z * 0.029 + Vector3.DOWN * 0.168), 8)
	_cyl(f, 0.055, 0.073, 0.017, Transform3D(Basis.IDENTITY, c + Vector3.DOWN * 0.191), 20)

static func _box(t: SurfaceTool, size: Vector3, xf: Transform3D, bevel := 0.008) -> void:
	FortKit._chamfer(t, size * 0.5, bevel, xf)

static func _cyl(t: SurfaceTool, r0: float, r1: float, h: float, xf: Transform3D, seg := 12) -> void:
	FortKit._frustum(t, r0, r1, h, seg, xf, true, r1 > 0.001)

# A box from a to b (its long axis along the line between them).
static func _strut(t: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, bevel := 0.006) -> void:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	_box(t, Vector3(w, h, d.length()), Transform3D(Basis.looking_at(d, up), (a + b) * 0.5), bevel)

# A cylinder along -Z, centred at `at`.
static func _zcyl(t: SurfaceTool, r0: float, r1: float, h: float, at: Vector3, seg := 12) -> void:
	_cyl(t, r0, r1, h, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at), seg)

# Formed sheet skins. Cross sections [z, half width, half height, centre y]
# progress from nose to tail. Derive normals from both neighbouring sections.
static func loft(t: SurfaceTool, secs: Array) -> void:
	const STEPS := 32
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for s: Array in secs:
		var ring := PackedVector3Array()
		for j in STEPS:
			var a := TAU * j / STEPS
			var u := signf(cos(a)) * pow(absf(cos(a)), 0.62)
			var v := signf(sin(a)) * pow(absf(sin(a)), 0.62)
			ring.append(Vector3(s[1] * u, s[3] + s[2] * v, s[0]))
		rings.append(ring)
	for i in rings.size():
		var ns := PackedVector3Array()
		var r := rings[i]
		for j in STEPS:
			var side := r[(j + 1) % STEPS] - r[j - 1]
			var along := rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
			ns.append(side.cross(along).normalized())
		normals.append(ns)
		if i == 0 or i == rings.size() - 1:
			var n := Vector3.FORWARD if i == 0 else Vector3.BACK
			var c := Vector3(0, secs[i][3], secs[i][0])
			for j in STEPS:
				FortKit._tri(t, c, r[j - 1], r[j], n, n, n, n)
		if i == 0:
			continue
		var prev := rings[i - 1]
		var pn := normals[i - 1]
		for j in STEPS:
			FortKit._tri(t, prev[j - 1], prev[j], r[j], pn[j - 1], pn[j], ns[j], ns[j])
			FortKit._tri(t, prev[j - 1], r[j], r[j - 1], pn[j - 1], ns[j], ns[j - 1], ns[j])

# The hull: a loft (above), and armour laid over it.
static func _build_hull(st: Dictionary) -> void:
	var t: SurfaceTool = st["hull"]
	var secs := [[-0.42, 0.075, 0.062, -0.01], [-0.32, 0.15, 0.1, 0.0], [-0.12, 0.21, 0.13, 0.01],
		[0.1, 0.22, 0.125, 0.015], [0.3, 0.17, 0.1, 0.02], [0.48, 0.085, 0.06, 0.03]]
	loft(t, secs)
	# armour over it: a spine plate, a belly plate, cheek plates at the nose
	_box(t, Vector3(0.11, 0.045, 0.52), Transform3D(Basis(Vector3.RIGHT, 0.02), Vector3(0.0, 0.148, 0.02)), 0.012)
	_box(t, Vector3(0.28, 0.03, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.128, 0.04)), 0.01)
	for sx: float in [1.0, -1.0]:
		_box(t, Vector3(0.03, 0.12, 0.2), Transform3D(Basis(Vector3.UP, sx * 0.32) * Basis(Vector3.FORWARD, sx * 0.25), Vector3(sx * 0.17, 0.02, -0.26)), 0.008)
		_box(t, Vector3(0.022, 0.16, 0.34), Transform3D(Basis(Vector3.FORWARD, sx * 0.12), Vector3(sx * 0.215, 0.0, 0.08)), 0.008)
	# the frame: the arms out to the fans, a cable run down each, the motor mounts
	var f: SurfaceTool = st["frame"]
	for i in 4:
		var a: Vector3 = ARM_ROOTS[i]
		var b: Vector3 = DUCTS[i][0]
		var r: float = 0.245 * float(DUCTS[i][1])
		var b_in := b + (a - b).normalized() * r
		_strut(f, a, b_in, 0.065, 0.045, 0.01)
		_strut(f, a + Vector3(0.0, 0.032, 0.0), b_in + Vector3(0.0, 0.028, 0.0), 0.018, 0.016, 0.004)
		_box(f, Vector3(0.085, 0.07, 0.085), Transform3D(Basis.looking_at(b - a, Vector3.UP), a), 0.012)
		# Forked root, lower brace and a removable coupling at the duct.
		var lug := a + Vector3(0, -0.075, signf(a.z) * 0.065)
		_strut(t, lug, b_in, 0.041, 0.032)
		_strut(f, a, lug, 0.036, 0.035)
		_box(t, Vector3(0.093, 0.071, 0.092), Transform3D(Basis.looking_at(b - a, Vector3.UP), b_in), 0.014)
		_cyl(f, 0.016, 0.014, 0.012, Transform3D(Basis.IDENTITY, b_in + Vector3.UP * 0.038), 8)
		_strut(f, Vector3(a.x, -0.088, a.z * 0.7), Vector3(a.x * 0.65, -0.14, a.z * 0.7), 0.032, 0.025)
	# vents: intakes on the flanks, louvres on the back
	var v: SurfaceTool = st["vents"]
	for sx: float in [1.0, -1.0]:
		_box(v, Vector3(0.03, 0.06, 0.15), Transform3D(Basis.IDENTITY, Vector3(sx * 0.226, -0.02, 0.08)), 0.004)
	for k in 4:
		_box(v, Vector3(0.09, 0.012, 0.03), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 0.176, 0.12 + float(k) * 0.045)), 0.002)
	# worn hazard paint: a band round the hull and a chevron on the spine
	var p: SurfaceTool = st["paint"]
	for sx: float in [1.0, -1.0]:
		_box(p, Vector3(0.006, 0.05, 0.05), Transform3D(Basis(Vector3.FORWARD, sx * 0.12), Vector3(sx * 0.228, 0.04, 0.2)), 0.001)
		_box(p, Vector3(0.006, 0.05, 0.05), Transform3D(Basis(Vector3.FORWARD, sx * 0.12), Vector3(sx * 0.228, 0.04, 0.27)), 0.001)
	_box(p, Vector3(0.112, 0.004, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.172, -0.16)), 0.001)

# The head: an armoured sensor housing, a visor brow over the big lens, the
# two small lenses under it, an antenna stub.
# Elevation bearings and the knurled retaining ring on the moving sensor.
static func camera_mount(st: Dictionary, eye: Vector3, radius: float, width: float) -> void:
	var fr: SurfaceTool = st["head_frame"]
	for side: float in [-1.0, 1.0]:
		var rot := Basis(Vector3.FORWARD, side * PI * 0.5)
		var at := Vector3(side * width, 0, eye.z * 0.4)
		_cyl(fr, radius * 0.8, radius * 0.72, radius * 0.42, Transform3D(rot, at), 24)
		_cyl(st["head"], radius * 0.53, radius * 0.42, radius * 0.1, Transform3D(rot, at + rot.y * radius * 0.23), 16)
	for i in 12:
		var rot := Basis(Vector3.BACK, TAU * i / 12)
		_box(fr, Vector3(0.22, 0.14, 0.31) * radius, Transform3D(rot, eye + (rot.y + Vector3.BACK * 0.1) * radius), radius * 0.04)

static func _build_head(st: Dictionary) -> void:
	camera_mount(st, EYE_AT, 0.066, 0.101)
	var h: SurfaceTool = st["head"]
	_box(h, Vector3(0.17, 0.12, 0.17), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.06)), 0.022)
	_box(h, Vector3(0.19, 0.03, 0.12), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0.0, 0.07, -0.1)), 0.01)
	for sx: float in [1.0, -1.0]:
		_box(h, Vector3(0.025, 0.1, 0.12), Transform3D(Basis(Vector3.UP, sx * 0.18), Vector3(sx * 0.092, -0.005, -0.09)), 0.006)
	var fr: SurfaceTool = st["head_frame"]
	_box(fr, Vector3(0.11, 0.05, 0.09), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 0.04)), 0.01)   # the gimbal yoke
	_zcyl(fr, 0.064, 0.067, 0.042, EYE_AT + Vector3(0.0, 0.0, 0.022), 32)       # the lens bezel
	_cyl(fr, 0.004, 0.002, 0.15, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.05, 0.12, -0.02)), 5)
	var l: SurfaceTool = st["lens"]
	_zcyl(l, 0.054, 0.054, 0.02, EYE_AT + Vector3(0.0, 0.0, 0.003), 32)
	for sx: float in [1.0, -1.0]:
		_zcyl(l, 0.018, 0.018, 0.02, Vector3(sx * 0.048, -0.04, -0.158), 10)
	var ir: SurfaceTool = st["iris"]
	_zcyl(ir, 0.024, 0.024, 0.004, EYE_AT + Vector3(0.0, 0.0, -0.009), 14)
	for sx: float in [1.0, -1.0]:
		_zcyl(ir, 0.006, 0.006, 0.004, Vector3(sx * 0.048, -0.04, -0.17), 8)

# The gun: a short rotary under the head, three barrels on a cluster that spins.
static func _build_gun(st: Dictionary) -> void:
	var g: SurfaceTool = st["gun"]
	_zcyl(g, 0.042, 0.042, 0.15, Vector3.ZERO, 14)
	_box(g, Vector3(0.05, 0.05, 0.08), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.02)), 0.01)
	_box(g, Vector3(0.03, 0.05, 0.09), Transform3D(Basis.IDENTITY, Vector3(0.05, -0.01, 0.02)), 0.008)   # the feed
	var b: SurfaceTool = st["barrels"]
	for k in 3:
		var a := TAU * float(k) / 3.0
		var axis := Vector3(cos(a), sin(a), 0) * 0.021
		_zcyl(b, 0.011, 0.011, 0.33, axis + Vector3.FORWARD * 0.165)
		_zcyl(b, 0.014, 0.014, 0.034, axis + Vector3.FORWARD * 0.307)
	for z: float in [-0.06, -0.15, -0.274]:
		_zcyl(b, 0.035, 0.034, 0.017, Vector3(0, 0, z), 18)
	_zcyl(g, 0.05, 0.047, 0.03, Vector3(0, 0, -0.066), 20)

# A fan: the duct (a lathed ring, its lip flared), the motor hub on two stators,
# four blades on their own pivot, and the disc they blur into.
static func _build_duct(st: Dictionary) -> void:
	var d: SurfaceTool = st["duct"]
	var prof := [Vector2(0.2, -0.045), Vector2(0.229, -0.044), Vector2(0.241, -0.032),
		Vector2(0.245, 0.022), Vector2(0.236, 0.043), Vector2(0.217, 0.052),
		Vector2(0.206, 0.049), Vector2(0.198, 0.032), Vector2(0.2, -0.045)]
	_lathe(d, prof, 40)
	_cyl(d, 0.042, 0.036, 0.075, Transform3D(Basis.IDENTITY, Vector3(0, -0.01, 0)), 24)
	_cyl(d, 0.022, 0.042, 0.019, Transform3D(Basis.IDENTITY, Vector3(0, -0.056, 0)), 20)
	for k in 4:
		var rot := Basis(Vector3.UP, PI * 0.5 * k)
		_strut(d, rot * Vector3(0.024, -0.037, 0.02), rot * Vector3(0.2, -0.032, -0.038), 0.017, 0.012, 0.003)
	_lathe(st["duct_paint"], [Vector2(0.2455, 0.008), Vector2(0.2455, 0.02)], 40)
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI * 0.25)
		_box(d, Vector3(0.039, 0.088, 0.035), Transform3D(turn, turn.z * 0.233), 0.006)
		_box(st["duct_paint"], Vector3(0.044, 0.012, 0.044), Transform3D(turn, turn.z * 0.219 + Vector3.UP * 0.05), 0.003)
	var bl: SurfaceTool = st["blades"]
	_fan(bl, 4, 0.03, 0.194, 0.048)
	_cyl(bl, 0.037, 0.022, 0.023, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), 20)
	_cyl(st["disc"], 0.198, 0.198, 0.002, Transform3D.IDENTITY, 36)

# Swept blades with a steep root pitch that flattens towards the tip.
static func _fan(t: SurfaceTool, count: int, hub: float, tip: float, chord: float) -> void:
	for i in count:
		var rot := Basis(Vector3.UP, TAU * i / count)
		var left := Vector3.ZERO
		var right := Vector3.ZERO
		for j in 7:
			var u := j / 6.0
			var ctr := rot * Vector3(lerpf(hub * 0.83, tip, u), 0, chord * 0.55 * u * u)
			var pitch := lerpf(0.68, 0.18, u)
			var half := rot * Vector3(0, sin(pitch), cos(pitch)) * chord * (0.31 + 0.21 * sin(PI * u))
			if j > 0:
				var n := (right - left).cross(ctr - left).normalized()
				for normal: Vector3 in [n, -n]:
					FortKit._tri(t, left, right, ctr + half, normal, normal, normal, normal)
					FortKit._tri(t, left, ctr + half, ctr - half, normal, normal, normal, normal)
			left = ctr - half
			right = ctr + half

# A surface of revolution about Y from a profile of (radius, height) points,
# both faces drawn (a duct is seen from inside and out). Smooth round the turn
# (each vertex's normal is the profile's, swung to its angle), flat along the
# profile, so a duct reads as a turned ring rather than a polygon.
static func _lathe(t: SurfaceTool, prof: Array, seg: int) -> void:
	for s in seg:
		var a0 := TAU * float(s) / float(seg)
		var a1 := TAU * float(s + 1) / float(seg)
		var r0 := Vector3(cos(a0), 0.0, sin(a0))
		var r1 := Vector3(cos(a1), 0.0, sin(a1))
		for k in prof.size() - 1:
			var p: Vector2 = prof[k]
			var q: Vector2 = prof[k + 1]
			var e := (q - p).normalized()
			var pn := Vector2(e.y, -e.x)            # the profile's outward normal (radius, height)
			var n0 := r0 * pn.x + Vector3(0.0, pn.y, 0.0)
			var n1 := r1 * pn.x + Vector3(0.0, pn.y, 0.0)
			var v00 := r0 * p.x + Vector3(0.0, p.y, 0.0)
			var v01 := r1 * p.x + Vector3(0.0, p.y, 0.0)
			var v10 := r0 * q.x + Vector3(0.0, q.y, 0.0)
			var v11 := r1 * q.x + Vector3(0.0, q.y, 0.0)
			var out := (n0 + n1).normalized()
			FortKit._tri(t, v00, v01, v11, n0, n1, n1, out)
			FortKit._tri(t, v00, v11, v10, n0, n1, n0, out)
			FortKit._tri(t, v00, v01, v11, -n0, -n1, -n1, -out)
			FortKit._tri(t, v00, v11, v10, -n0, -n1, -n0, -out)

# A talon: a strut down from the hull to an ankle, three claws reaching forward
# from it and one back, each claw two curved segments to a point.
static func _build_leg(t: SurfaceTool) -> void:
	_strut(t, Vector3.ZERO, Vector3(0.0, -0.13, 0.04), 0.03, 0.03, 0.006)
	_strut(t, Vector3(0.0, -0.13, 0.04), Vector3(0.0, -0.2, -0.01), 0.024, 0.024, 0.005)
	_box(t, Vector3(0.05, 0.03, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.205, -0.01)), 0.008)
	for c: Array in [[-0.45, 1.0], [0.0, 1.0], [0.45, 1.0], [PI, 0.7]]:
		var yaw: float = c[0]
		var len: float = 0.075 * float(c[1])
		var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var a := Vector3(0.0, -0.215, -0.01)
		var b := a + dir * len * 0.6 + Vector3(0.0, -0.005, 0.0)
		var e := b + dir * len * 0.5 + Vector3(0.0, -0.035, 0.0)
		_strut(t, a, b, 0.016, 0.014, 0.003)
		var d := e - b
		_cyl(t, 0.008, 0.0005, d.length(), Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (b + e) * 0.5), 6)

# The tail: a boom back from the hull, a canted fin over it, a whip antenna,
# and the strobe at its end.
static func _build_tail(st: Dictionary) -> void:
	var t: SurfaceTool = st["tail"]
	_strut(t, Vector3(0.0, 0.0, -0.18), Vector3(0.0, -0.01, 0.2), 0.05, 0.04, 0.008)
	_box(t, Vector3(0.012, 0.13, 0.12), Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0.0, 0.07, 0.12)), 0.003)
	_cyl(t, 0.003, 0.0015, 0.28, Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0.0, 0.07, 0.08)), 5)
	_cyl(st["strobe"], 0.017, 0.012, 0.02, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.015, 0.2)), 10)
