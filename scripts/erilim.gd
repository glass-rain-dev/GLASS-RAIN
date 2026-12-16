extends RefCounted
# THE ERILIM's airframe (2026-12-16, asked for: "flying anti air units ...
# fairly noticeably large", "hoverjets rather than rotors and bulk to store the
# missiles"). Made in the drones' world (drone.gd): scuffed armour plate over a
# gunmetal frame, worn hazard paint. A deep faceted fuselage; along each flank
# a missile bay as long as the fuselage's middle, its face six tubes with the
# warheads showing (each gone as it is fired, back as the bay reloads); four
# lift jets on stub wings, each a shrouded turbine over a nozzle that tilts to
# vector its thrust, a blue plume under it; a sensor ball under the nose with a
# light rotary gun slung under that; twin canted fins and a strobe. About
# 5.3 m across the jets and 4.9 m long: twice and more the hunter's size.
#
# Built once and shared; build() hangs a fresh set of pivots on it, keyed as
# drone.gd's are (body, head, gun, barrels, ducts, rotors, legs, tail, strobe),
# so bot.gd's flight animation and crash drive it unchanged; and its own
# (noses, plumes). Faces -Z, the body pivot at its centre of mass.

const Drone = preload("res://scripts/drone.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Build = preload("res://scripts/build.gd")

const HEAD_AT := Vector3(0.0, -0.5, -1.62)       # the sensor ball's gimbal, under the nose
const GUN_AT := Vector3(0.0, -0.24, -0.04)       # under the ball, in its space
const MUZZLE := Vector3(0.0, 0.0, -0.64)         # the barrels' end, in the gun's space
const EYE_AT := Vector3(0.0, 0.02, -0.3)         # the big lens, in the ball's space
# the jets: where each sits, and how big (the rear pair the smaller)
const JETS := [[Vector3(2.2, 0.0, -0.7), 1.0], [Vector3(-2.2, 0.0, -0.7), 1.0],
	[Vector3(1.95, 0.05, 1.45), 0.85], [Vector3(-1.95, 0.05, 1.45), 0.85]]
const POD_X := 1.12                              # each missile bay's middle off the centre line
const POD := Vector3(0.8, 0.9, 2.4)              # ...its size
const POD_Y := -0.06
const POD_Z := -0.05
const TUBES := [Vector2(-0.19, 0.27), Vector2(0.19, 0.27), Vector2(-0.19, 0.0), Vector2(0.19, 0.0),
	Vector2(-0.19, -0.27), Vector2(0.19, -0.27)]  # the tubes in a bay's face, across and up
const TUBE_N := 12                               # both bays
const TAIL_AT := Vector3(0.0, 0.42, 1.95)
const PLUME_AT := -0.62                          # the nozzle's mouth under a jet's pivot
const SCALE := 1.3                              # the whole of it in the game (bot.gd ERILIM_SCALE): 6.9 m across the jets
const BOX := Vector3(5.0, 1.5, 4.7)              # its body and hit box, round the jets
const WRECK_Y := 0.62                            # the body pivot over the ground, lying wrecked

static var _cache := {}
static var _plume_tex: Texture2D

# Where tube i opens, in the body's space: the bays fire turn about, the left
# bay's first tube, then the right's, down each face.
static func tube_at(i: int) -> Vector3:
	var side := 1.0 if i % 2 == 0 else -1.0
	var t: Vector2 = TUBES[(i / 2) % TUBES.size()]
	return Vector3(side * POD_X + t.x * side, POD_Y + t.y, POD_Z - POD.z * 0.5 - 0.07)

# Every piece on its pivots. `mats` as drone.gd's (hull, dark, black, hazard,
# glass, eye, strobe) and two of its own: hot (a nozzle's glowing mouth) and
# plume (the exhaust under it, additive).
static func build(mats: Dictionary) -> Dictionary:
	var m := _meshes()
	var body := Node3D.new()
	for part: Array in [["hull", "hull"], ["frame", "dark"], ["vents", "black"], ["paint", "hazard"]]:
		Drone._mi(body, m[part[0]], mats[part[1]])
	var head := Node3D.new()
	head.position = HEAD_AT
	body.add_child(head)
	for part: Array in [["head", "hull"], ["head_frame", "dark"], ["lens", "glass"], ["iris", "eye"]]:
		Drone._mi(head, m[part[0]], mats[part[1]])
	var gun := Node3D.new()
	gun.position = GUN_AT
	head.add_child(gun)
	Drone._mi(gun, m["gun"], mats["dark"])
	var barrels := Node3D.new()
	barrels.position = Vector3(0.0, 0.0, -0.12)
	gun.add_child(barrels)
	Drone._mi(barrels, m["barrels"], mats["dark"])
	var ducts: Array = []
	var rotors: Array = []
	var plumes: Array = []
	for j: Array in JETS:
		var duct := Node3D.new()
		duct.position = j[0]
		duct.scale = Vector3.ONE * float(j[1])
		body.add_child(duct)
		Drone._mi(duct, m["nacelle"], mats["dark"])
		Drone._mi(duct, m["nacelle_paint"], mats["hazard"])
		Drone._mi(duct, m["core"], mats["black"])
		Drone._mi(duct, m["hot"], mats["hot"])
		var rotor := Node3D.new()
		rotor.position = Vector3(0.0, 0.14, 0.0)
		duct.add_child(rotor)
		Drone._mi(rotor, m["blades"], mats["dark"])
		var plume := Drone._mi(duct, m["plume"], mats["plume"])
		plume.position.y = PLUME_AT
		ducts.append(duct)
		rotors.append(rotor)
		plumes.append(plume)
	var noses: Array = []
	for i in TUBE_N:
		var n := Drone._mi(body, m["nose"], mats["hazard"])
		n.position = tube_at(i)
		noses.append(n)
	var tail := Node3D.new()
	tail.position = TAIL_AT
	body.add_child(tail)
	Drone._mi(tail, m["tail"], mats["dark"])
	Drone._mi(tail, m["tail_paint"], mats["hazard"])
	var strobe := Drone._mi(tail, m["strobe"], mats["strobe"])
	return {"body": body, "head": head, "gun": gun, "barrels": barrels, "ducts": ducts, "rotors": rotors,
		"legs": [], "tail": tail, "strobe": strobe, "noses": noses, "plumes": plumes}

# The exhaust's falloff: bright where it leaves the nozzle, gone at its tip and
# its sides (a radial gradient from the top middle of the quad).
static func plume_tex() -> Texture2D:
	if _plume_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		Build.props(t, {gradient = g, width = 64, height = 128, fill = GradientTexture2D.FILL_RADIAL,
			fill_from = Vector2(0.5, 0.0), fill_to = Vector2(0.5, 1.0)})
		_plume_tex = t
	return _plume_tex

# ------------------------------------------------------------ the meshes ----

static func _meshes() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var parts := ["hull", "frame", "vents", "paint", "head", "head_frame", "lens", "iris", "gun", "barrels",
		"nacelle", "nacelle_paint", "core", "hot", "blades", "nose", "tail", "tail_paint", "strobe"]
	var st := {}
	for p in parts:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[p] = t
	_fuselage(st)
	_bays(st)
	_wings(st)
	_head(st)
	_gun(st)
	_jet(st)
	_nose(st["nose"])
	_tail(st)
	for p in parts:
		_cache[p] = (st[p] as SurfaceTool).commit()
	_cache["plume"] = _plume_mesh()
	return _cache

# The fuselage: a deep loft, a spine plate and a belly plate over it, cheek
# plates at the nose, a sensor hump on its back with a dark window, armour
# seams, vents over the jets' roots, antennas.
static func _fuselage(st: Dictionary) -> void:
	var h: SurfaceTool = st["hull"]
	Drone.loft(h, [[-2.3, 0.2, 0.16, -0.06], [-1.95, 0.46, 0.34, -0.02], [-1.35, 0.64, 0.5, 0.02],
		[-0.3, 0.72, 0.56, 0.05], [0.9, 0.68, 0.52, 0.06], [1.8, 0.44, 0.36, 0.1], [2.35, 0.24, 0.2, 0.13]])
	Drone._box(h, Vector3(0.38, 0.08, 3.3), Transform3D(Basis(Vector3.RIGHT, 0.02), Vector3(0.0, 0.62, 0.1)), 0.025)
	Drone._box(h, Vector3(1.0, 0.07, 2.7), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.05)), 0.02)
	for sx: float in [1.0, -1.0]:
		Drone._box(h, Vector3(0.08, 0.42, 0.62), Transform3D(Basis(Vector3.UP, sx * 0.34) * Basis(Vector3.FORWARD, sx * 0.22),
			Vector3(sx * 0.5, 0.02, -1.72)), 0.02)
	Drone._box(h, Vector3(0.52, 0.24, 0.8), Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0.0, 0.72, -0.85)), 0.06)
	var f: SurfaceTool = st["frame"]
	var v: SurfaceTool = st["vents"]
	var p: SurfaceTool = st["paint"]
	Drone._box(v, Vector3(0.44, 0.07, 0.05), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.79, -1.24)), 0.01)   # the hump's window
	for z: float in [-1.0, -0.2, 0.6, 1.4]:          # the seams across its back
		Drone._box(f, Vector3(0.9, 0.035, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.57, z)), 0.008)
	for k in 6:                                      # louvres on its back, over the jets' plumbing
		Drone._box(v, Vector3(0.3, 0.025, 0.07), Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0.0, 0.67, 0.55 + float(k) * 0.12)), 0.006)
	for sx: float in [1.0, -1.0]:
		Drone._strut(f, Vector3(sx * 0.12, 0.84, -0.6), Vector3(sx * 0.16, 1.22, -0.42), 0.02, 0.02, 0.004)   # whip antennas
		Drone._box(p, Vector3(0.01, 0.1, 0.36), Transform3D(Basis(Vector3.UP, sx * 0.34) * Basis(Vector3.FORWARD, sx * 0.22),
			Vector3(sx * 0.545, 0.1, -1.72)), 0.003)
	Drone._box(p, Vector3(0.39, 0.01, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.665, -1.5)), 0.003)
	Drone._box(p, Vector3(0.39, 0.01, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.665, -1.3)), 0.003)

# The missile bays: an armoured box along each flank, its face a collar of six
# tubes (a bezel, the dark of the tube), ribs down its side, lids on its top,
# blast vents at its back, a hazard chevron on each of the face's corners.
static func _bays(st: Dictionary) -> void:
	var h: SurfaceTool = st["hull"]
	var f: SurfaceTool = st["frame"]
	var v: SurfaceTool = st["vents"]
	var p: SurfaceTool = st["paint"]
	var face := POD_Z - POD.z * 0.5
	for sx: float in [1.0, -1.0]:
		var c := Vector3(sx * POD_X, POD_Y, POD_Z)
		Drone._box(h, POD, Transform3D(Basis.IDENTITY, c), 0.07)
		Drone._box(f, Vector3(POD.x + 0.06, POD.y + 0.06, 0.09), Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, face - 0.01)), 0.02)
		for t: Vector2 in TUBES:
			var at := Vector3(c.x + t.x * sx, c.y + t.y, face - 0.06)
			Drone._zcyl(f, 0.125, 0.125, 0.05, at, 14)
			Drone._zcyl(v, 0.1, 0.1, 0.012, at + Vector3(0.0, 0.0, -0.03), 14)
		for z: float in [-0.7, -0.2, 0.3, 0.8]:
			Drone._box(f, Vector3(0.03, POD.y + 0.04, 0.06), Transform3D(Basis.IDENTITY, Vector3(c.x + sx * (POD.x * 0.5 + 0.005), c.y, POD_Z + z)), 0.006)
		for z: float in [-0.55, 0.55]:
			Drone._box(f, Vector3(POD.x - 0.12, 0.04, 1.0), Transform3D(Basis.IDENTITY, Vector3(c.x, c.y + POD.y * 0.5 + 0.01, POD_Z + z)), 0.012)
		for k in 4:
			Drone._box(v, Vector3(0.56, 0.05, 0.03), Transform3D(Basis(Vector3.RIGHT, 0.5),
				Vector3(c.x, c.y - 0.24 + float(k) * 0.16, POD_Z + POD.z * 0.5 + 0.012)), 0.006)
		for cy: float in [1.0, -1.0]:
			var corner := Vector3(c.x + sx * (POD.x * 0.5 - 0.06), c.y + cy * (POD.y * 0.5 - 0.06), face - 0.065)
			Drone._box(p, Vector3(0.14, 0.035, 0.012), Transform3D(Basis(Vector3.BACK, sx * cy * 0.785), corner), 0.002)
		Drone._box(p, Vector3(0.012, 0.08, 1.6), Transform3D(Basis.IDENTITY, Vector3(c.x + sx * (POD.x * 0.5 + 0.03), c.y + 0.3, POD_Z)), 0.002)

# Stub wings out to the jets: the front pair off the bays' outer faces, the
# rear pair booms off the fuselage behind them, each with a strut under it to
# the jet's trunnion.
static func _wings(st: Dictionary) -> void:
	var h: SurfaceTool = st["hull"]
	var f: SurfaceTool = st["frame"]
	for sx: float in [1.0, -1.0]:
		Drone._box(h, Vector3(0.46, 0.16, 0.62), Transform3D(Basis.IDENTITY, Vector3(sx * 1.72, 0.0, -0.7)), 0.03)
		Drone._strut(f, Vector3(sx * 1.4, -0.3, -0.45), Vector3(sx * 1.73, -0.02, -0.7), 0.07, 0.06, 0.012)
		Drone._box(h, Vector3(1.05, 0.14, 0.46), Transform3D(Basis(Vector3.FORWARD, sx * -0.04), Vector3(sx * 1.1, 0.06, 1.45)), 0.03)
		Drone._strut(f, Vector3(sx * 0.7, -0.25, 1.3), Vector3(sx * 1.55, 0.05, 1.45), 0.06, 0.05, 0.01)
		Drone._box(f, Vector3(0.06, 0.04, 0.52), Transform3D(Basis.IDENTITY, Vector3(sx * 1.6, 0.1, -0.7)), 0.008)

# The sensor ball: an armoured housing on a yoke, a brow over the big lens and
# its iris, two small lenses beside it.
static func _head(st: Dictionary) -> void:
	var h: SurfaceTool = st["head"]
	Drone._box(h, Vector3(0.52, 0.36, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.06)), 0.08)
	Drone._box(h, Vector3(0.56, 0.06, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0.0, 0.2, -0.16)), 0.02)
	var fr: SurfaceTool = st["head_frame"]
	Drone._box(fr, Vector3(0.3, 0.16, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.05)), 0.03)
	Drone._zcyl(fr, 0.155, 0.155, 0.05, EYE_AT + Vector3(0.0, 0.0, 0.03), 20)
	var l: SurfaceTool = st["lens"]
	Drone._zcyl(l, 0.13, 0.13, 0.03, EYE_AT, 20)
	for sx: float in [1.0, -1.0]:
		Drone._zcyl(l, 0.04, 0.04, 0.03, Vector3(sx * 0.18, -0.08, -0.3), 10)
	var ir: SurfaceTool = st["iris"]
	Drone._zcyl(ir, 0.055, 0.055, 0.006, EYE_AT + Vector3(0.0, 0.0, -0.018), 16)
	for sx: float in [1.0, -1.0]:
		Drone._zcyl(ir, 0.014, 0.014, 0.006, Vector3(sx * 0.18, -0.08, -0.318), 8)

# The gun: a light rotary under the ball, its receiver and feed, three barrels
# on a cluster that spins.
static func _gun(st: Dictionary) -> void:
	var g: SurfaceTool = st["gun"]
	Drone._zcyl(g, 0.075, 0.075, 0.3, Vector3.ZERO, 14)
	Drone._box(g, Vector3(0.09, 0.09, 0.16), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.04)), 0.015)
	Drone._box(g, Vector3(0.06, 0.08, 0.18), Transform3D(Basis.IDENTITY, Vector3(0.09, -0.01, 0.04)), 0.012)
	var b: SurfaceTool = st["barrels"]
	for k in 3:
		var a := TAU * float(k) / 3.0
		Drone._zcyl(b, 0.022, 0.022, 0.5, Vector3(cos(a) * 0.04, sin(a) * 0.04, -0.25), 8)
	Drone._zcyl(b, 0.062, 0.062, 0.03, Vector3(0.0, 0.0, -0.08), 12)
	Drone._zcyl(b, 0.058, 0.058, 0.03, Vector3(0.0, 0.0, -0.45), 12)

# A lift jet: a turned shroud (its lip rolled, an intake over the turbine), a
# hazard band round its middle, trunnions either side, the engine's dark core,
# the turbine's blades (their own pivot), the nozzle under it with its petals
# and its hot mouth.
static func _jet(st: Dictionary) -> void:
	var n: SurfaceTool = st["nacelle"]
	Drone._lathe(n, [Vector2(0.3, -0.36), Vector2(0.3, 0.34), Vector2(0.4, 0.33), Vector2(0.45, 0.22),
		Vector2(0.46, -0.05), Vector2(0.42, -0.3), Vector2(0.34, -0.38), Vector2(0.3, -0.36)], 26)
	for k in 2:
		Drone._box(n, Vector3(0.62, 0.025, 0.035), Transform3D(Basis(Vector3.UP, PI * 0.5 * float(k)), Vector3(0.0, 0.33, 0.0)), 0.006)
	for sx: float in [1.0, -1.0]:
		Drone._cyl(n, 0.08, 0.08, 0.16, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * 0.5, 0.0, 0.0)), 10)
	Drone._cyl(n, 0.24, 0.33, 0.26, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.49, 0.0)), 20)   # (r0 is its foot)
	for k in 8:
		var turn := Basis(Vector3.UP, TAU * float(k) / 8.0)
		Drone._box(n, Vector3(0.1, 0.24, 0.02), Transform3D(turn * Basis(Vector3.RIGHT, 0.16), turn * Vector3(0.0, -0.5, 0.27)), 0.005)
	Drone._lathe(st["nacelle_paint"], [Vector2(0.462, -0.02), Vector2(0.462, 0.07)], 26)
	Drone._cyl(st["core"], 0.29, 0.29, 0.4, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.12, 0.0)), 18)
	Drone._cyl(st["hot"], 0.205, 0.205, 0.01, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.625, 0.0)), 18)
	var bl: SurfaceTool = st["blades"]
	for k in 11:
		var a := TAU * float(k) / 11.0
		Drone._box(bl, Vector3(0.22, 0.008, 0.06), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.5),
			Vector3(cos(a), 0.0, -sin(a)) * 0.17), 0.002)
	Drone._cyl(bl, 0.08, 0.02, 0.09, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)), 12)

# A warhead in its tube: an ogive along -Z from the tube's mouth, a dark band
# at its shoulder (drawn in the same paint: one mesh).
static func _nose(t: SurfaceTool) -> void:
	Drone._zcyl(t, 0.085, 0.075, 0.08, Vector3(0.0, 0.0, -0.04), 12)
	Drone._zcyl(t, 0.075, 0.0, 0.2, Vector3(0.0, 0.0, -0.18), 12)

# The tail: twin canted fins on a boom, a hazard tip on each, the strobe on a
# short mast between them.
static func _tail(st: Dictionary) -> void:
	var t: SurfaceTool = st["tail"]
	Drone._box(t, Vector3(0.34, 0.12, 0.6), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, 0.0)), 0.02)
	for sx: float in [1.0, -1.0]:
		var b := Basis(Vector3.BACK, -sx * 0.38) * Basis(Vector3.RIGHT, -0.32)
		Drone._box(t, Vector3(0.05, 0.78, 0.62), Transform3D(b, Vector3(sx * 0.3, 0.2, 0.1)), 0.012)
		Drone._box(st["tail_paint"], Vector3(0.056, 0.12, 0.5), Transform3D(b, Vector3(sx * 0.3, 0.2, 0.1) + b.y * 0.3), 0.004)
	Drone._strut(t, Vector3(0.0, -0.12, 0.2), Vector3(0.0, 0.22, 0.32), 0.04, 0.04, 0.006)
	Drone._cyl(st["strobe"], 0.04, 0.03, 0.05, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.33)), 10)

# Two crossed quads hanging down a metre from the nozzle's mouth, with the
# texture's coordinates (the plume's falloff is in plume_tex()).
static func _plume_mesh() -> Mesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.23
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var a := -ax * w
		var b := ax * w
		var quad := [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [b + Vector3.DOWN, Vector2(1, 1)],
			[a, Vector2(0, 0)], [b + Vector3.DOWN, Vector2(1, 1)], [a + Vector3.DOWN, Vector2(0, 1)]]
		for q: Array in quad:
			t.set_normal(Vector3.UP)
			t.set_uv(q[1])
			t.add_vertex(q[0])
	return t.commit()
