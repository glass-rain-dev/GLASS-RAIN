extends RefCounted
# What the hospital is built of (hospital.gd, THE RAIN's ground): rooms. Every
# building round the plaza is a stack of cells, a room each, four metres a
# side: its slab, its walls, what stands in it and the front it shows. A
# building that comes down is the same rooms falling, so nothing is ever
# swapped for something else in front of you, and a torn storey is open on the
# rooms behind it.
#
# One shader finishes all of it (hospital.gdshaderinc): a vertex's colour says
# what it is made of (red: one of the kinds below, over 32), how shaded it is
# by what is round it (green) and which of a few variants (blue).
#
# A cell's space: x -2..2, y 0..4 (its slab the first 0.3 of it), z 0 at the
# front, -4 at the back. Its front faces +z.

const W := 4.0
enum {PANEL, TRIM, GLASS, CONC, WALL, FLOOR, CEIL, FRAME, LINEN, CURTAIN, MULLION, ROOF, RAIL, REBAR, LAMP, DOOR, TILE, SIGN, STONE, FAR}
# the cells there are
enum {WARD, WARD_B, CURTAIN_WALL, BALCONY, CORE, GROUND, INNER, INNER_B, ROOF_F, ROOF_I, ENTRY, JOINT, LOBBY, GABLE, CROSS}
const TYPES := 15

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	# Four corners in order round the face, whichever way: it is wound to be
	# seen from the side `nn` points to.
	func quad(a: Vector3, b: Vector3, e: Vector3, d: Vector3, nn: Vector3, kind: int, shade := 1.0, par := 0.0) -> void:
		var i := v.size()
		var col := Color(float(kind) / 32.0, shade, par)
		for p: Vector3 in [a, b, e, d]:
			v.append(p)
			n.append(nn)
			c.append(col)
		if (b - a).cross(e - a).dot(nn) > 0.0:          # (clockwise seen from the front)
			ix.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
		else:
			ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

	# A block. `faces`: what each side is made of (-x, +x, -y, +y, -z, +z), -1 for
	# a side no one can see.
	func box(at: Vector3, size: Vector3, kind: int, shade := 1.0, par := 0.0, faces: Array = [], b := Basis.IDENTITY) -> void:
		var h := size * 0.5
		for f in 6:
			var k: int = kind if faces.is_empty() else int(faces[f])
			if k < 0:
				continue
			var ax := f / 2
			var s := -1.0 if f % 2 == 0 else 1.0
			var nn := Vector3.ZERO
			nn[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var w := Vector3.ZERO
			w[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := nn * h[ax]
			quad(at + b * (o - u - w), at + b * (o + u - w), at + b * (o + u + w), at + b * (o - u + w), b * nn, k, shade, par)

	func rod(a: Vector3, b: Vector3, r: float, kind: int, sides := 6, shade := 1.0) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var y := d.cross(x)
		for k in sides:
			var p := x * cos(TAU * k / sides) + y * sin(TAU * k / sides)
			var q := x * cos(TAU * (k + 1) / sides) + y * sin(TAU * (k + 1) / sides)
			quad(a + p * r, a + q * r, b + q * r, b + p * r, (p + q).normalized(), kind, shade)

	# A sheet of glass, one side out.
	func pane(x0: float, y0: float, x1: float, y1: float, z: float, par := 0.0, kind := GLASS) -> void:
		quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK, kind, 1.0, par)

	func done(mat: Material) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mat)
		return m

static func mesh(ty: int, mat: Material) -> ArrayMesh:
	return parts(ty).done(mat)

# (its faces, four corners to each: hospital_shards.gd cuts them up)
static func parts(ty: int) -> MB:
	var m := MB.new()
	match ty:
		WARD, WARD_B: _ward(m, ty == WARD_B)
		CURTAIN_WALL: _curtain_wall(m)
		BALCONY: _balcony(m)
		CORE: _core(m)
		GROUND: _ground(m)
		INNER, INNER_B: _inner(m, ty == INNER_B)
		ROOF_F: _roof(m, true)
		ROOF_I: _roof(m, false)
		ENTRY: _entry(m)
		JOINT: _joint(m)
		LOBBY: _lobby(m)
		GABLE: _gable(m)
		CROSS: _cross(m)
	return m

# A room without its front: the slab it stands on, its side walls (half of
# each; the next room has the other), the wall at its back and the door in it,
# the ceiling's lamp.
static func _room(m: MB, z0 := 0.0) -> void:
	m.box(Vector3(0.0, 0.15, -2.0 + z0 * 0.5), Vector3(4.0, 0.3, 4.0 + z0), CONC, 0.8, 0.0, [CONC, CONC, CEIL, FLOOR, CONC, TRIM])
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 1.95, 2.15, -2.05), Vector3(0.1, 3.7, 3.9), WALL, 0.72)
	m.box(Vector3(0.0, 2.15, -3.94), Vector3(3.8, 3.7, 0.12), WALL, 0.6)
	m.box(Vector3(0.75, 1.42, -3.86), Vector3(1.25, 2.24, 0.06), DOOR, 0.62)
	m.box(Vector3(0.0, 3.94, -2.0), Vector3(0.62, 0.06, 1.3), LAMP, 1.0)

static func _bed(m: MB, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for s: float in [-1.0, 1.0]:
		m.box(at + b * Vector3(0.0, 0.62, s * 1.02), Vector3(0.94, 0.62, 0.05), FRAME, 0.8, 0.0, [], b)
		for t: float in [-0.4, 0.4]:
			m.box(at + b * Vector3(t, 0.2, s * 0.86), Vector3(0.05, 0.4, 0.05), FRAME, 0.6, 0.0, [], b)
	m.box(at + b * Vector3(0.0, 0.42, 0.0), Vector3(0.9, 0.08, 2.0), FRAME, 0.6, 0.0, [], b)
	m.box(at + b * Vector3(0.0, 0.55, 0.0), Vector3(0.88, 0.18, 1.96), LINEN, 0.9, 0.0, [], b)
	m.box(at + b * Vector3(0.0, 0.69, 0.7), Vector3(0.6, 0.11, 0.36), LINEN, 1.0, 0.3, [], b)
	m.box(at + b * Vector3(0.01, 0.655, -0.35), Vector3(0.93, 0.05, 1.2), LINEN, 0.85, 1.0, [], b)

# The curtain round a bed, drawn half back on its rail.
static func _screen(m: MB, x: float, z0: float, z1: float) -> void:
	m.box(Vector3(x, 3.3, -2.1), Vector3(0.03, 0.03, 3.4), FRAME, 0.8)
	var n := 9
	for i in n:
		var a := lerpf(z0, z1, float(i) / n)
		var b := lerpf(z0, z1, float(i + 1) / n)
		var da := 0.07 * (1.0 if i % 2 == 0 else -1.0)
		var p := Vector3(x + da, 0.75, a)
		var q := Vector3(x - da, 0.75, b)
		var nn := (q - p).cross(Vector3.UP).normalized()
		for s: float in [-1.0, 1.0]:
			m.quad(p, q, q + Vector3(0.0, 2.5, 0.0), p + Vector3(0.0, 2.5, 0.0), nn * s, CURTAIN, 0.8 + 0.2 * float(i % 2))

# The wards: a white band under and over a ribbon of glass that runs on from
# room to room, a blade of pale metal standing out at each slab, a fin at each wall.
static func _ward(m: MB, other: bool) -> void:
	_room(m)
	m.box(Vector3(0.0, 0.73, -0.1), Vector3(4.0, 0.86, 0.2), PANEL)
	m.box(Vector3(0.0, 3.62, -0.1), Vector3(4.0, 0.76, 0.2), PANEL)
	m.pane(-2.0, 1.16, 2.0, 3.24, -0.13, 1.0 if other else 0.0)
	for x: float in ([-0.7, 0.7] if not other else [-1.0, 0.0, 1.0]):
		m.box(Vector3(x, 2.2, -0.08), Vector3(0.05, 2.08, 0.1), MULLION)
	for y: float in [1.17, 3.23]:
		m.box(Vector3(0.0, y, -0.04), Vector3(4.0, 0.05, 0.16), MULLION)
	m.box(Vector3(0.0, 0.14, 0.12), Vector3(4.0, 0.12, 0.52), TRIM)
	m.box(Vector3(-2.0, 2.0, 0.08), Vector3(0.09, 4.0, 0.36), TRIM)
	if other:
		# a day room: two chairs and a table by the glass, a cupboard
		for x: float in [-1.1, 0.5]:
			m.box(Vector3(x, 0.72, -1.2), Vector3(0.62, 0.1, 0.6), CURTAIN, 0.9)
			m.box(Vector3(x, 1.05, -1.48), Vector3(0.62, 0.62, 0.08), CURTAIN, 0.8)
			m.box(Vector3(x, 0.5, -1.2), Vector3(0.5, 0.36, 0.5), FRAME, 0.5)
		m.box(Vector3(-0.3, 0.82, -1.2), Vector3(0.6, 0.05, 0.6), DOOR, 0.9)
		m.box(Vector3(-1.3, 1.3, -3.6), Vector3(1.1, 2.0, 0.5), PANEL, 0.7)
	else:
		_bed(m, Vector3(-0.75, 0.3, -2.3), PI)
		_screen(m, 0.35, -3.5, -2.2)
		m.box(Vector3(-1.62, 0.7, -3.45), Vector3(0.45, 0.8, 0.45), PANEL, 0.75)
		m.rod(Vector3(0.05, 0.3, -3.2), Vector3(0.05, 2.3, -3.2), 0.018, FRAME, 5)

# All glass, floor to floor: the links between the wings.
static func _curtain_wall(m: MB) -> void:
	_room(m)
	m.pane(-2.0, 0.42, 2.0, 4.0, -0.06, 2.0 / 4.0)
	m.box(Vector3(0.0, 0.16, 0.0), Vector3(4.0, 0.52, 0.16), RAIL, 0.9)
	for i in 4:
		m.box(Vector3(-2.0 + i * 1.0, 2.0, 0.02), Vector3(0.055, 4.0, 0.16), MULLION)
	m.box(Vector3(0.0, 1.35, -0.02), Vector3(4.0, 0.045, 0.1), MULLION)
	m.box(Vector3(0.0, 3.1, -0.02), Vector3(4.0, 0.045, 0.1), MULLION)
	for z: float in [-1.4, -2.5]:                       # a corridor's row of seats
		m.box(Vector3(-0.5, 0.74, z), Vector3(2.0, 0.07, 0.5), CURTAIN, 0.8)
		m.box(Vector3(-0.5, 0.52, z), Vector3(1.7, 0.36, 0.08), FRAME, 0.5)

# A balcony cut back into the corner of the tower.
static func _balcony(m: MB) -> void:
	_room(m)
	m.pane(-1.9, 0.3, 1.9, 3.5, -1.35, 0.5)
	m.box(Vector3(0.0, 3.76, -1.3), Vector3(3.8, 0.5, 0.16), PANEL, 0.7)
	for x: float in [-0.62, 0.62]:
		m.box(Vector3(x, 1.9, -1.3), Vector3(0.05, 3.2, 0.1), MULLION)
	m.box(Vector3(0.0, 3.72, -0.55), Vector3(4.0, 0.56, 1.1), PANEL, 0.85, 0.0, [-1, -1, CEIL, -1, -1, PANEL])
	m.box(Vector3(0.0, 0.14, 0.12), Vector3(4.0, 0.12, 0.52), TRIM)
	m.pane(-1.96, 0.34, 1.96, 1.36, 0.02, 0.0, RAIL)
	m.box(Vector3(0.0, 1.39, 0.02), Vector3(4.0, 0.05, 0.07), TRIM)
	m.box(Vector3(-2.0, 2.0, 0.08), Vector3(0.09, 4.0, 0.36), TRIM)

# The stairs' core: blank panels and one slot of glass up the middle.
static func _core(m: MB) -> void:
	_room(m)
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 1.17, 2.0, -0.1), Vector3(1.66, 4.0, 0.2), PANEL, 1.0, 0.5)
	m.pane(-0.34, 0.0, 0.34, 4.0, -0.16, 0.25)
	m.box(Vector3(0.0, 0.12, -0.08), Vector3(0.68, 0.1, 0.12), MULLION)
	for i in 5:                                           # the flight behind it
		m.box(Vector3(-0.8 + i * 0.36, 0.42 + i * 0.36, -2.0), Vector3(0.36, 0.2, 1.6), CONC, 0.7)

# The ground floor: a dark stone foot, tall glass, a deep white fascia.
static func _ground(m: MB) -> void:
	_room(m)
	m.box(Vector3(0.0, 0.3, -0.05), Vector3(4.0, 0.6, 0.34), STONE, 0.9)
	m.pane(-2.0, 0.6, 2.0, 3.3, -0.14, 0.75)
	for i in 4:
		m.box(Vector3(-2.0 + i * 1.0, 1.95, -0.08), Vector3(0.07, 2.7, 0.14), MULLION)
	m.box(Vector3(0.0, 2.62, -0.08), Vector3(4.0, 0.05, 0.1), MULLION)
	m.box(Vector3(0.0, 3.65, 0.02), Vector3(4.0, 0.7, 0.4), PANEL)
	m.box(Vector3(0.0, 3.27, 0.16), Vector3(4.0, 0.06, 0.6), TRIM)
	m.box(Vector3(0.0, 0.75, -1.6), Vector3(2.2, 0.9, 0.6), DOOR, 0.8)

# A room behind the front ones: it has no front, and is not seen until what
# was before it has gone.
static func _inner(m: MB, other: bool) -> void:
	_room(m)
	if other:
		m.box(Vector3(-1.2, 1.3, -3.6), Vector3(1.4, 2.0, 0.5), PANEL, 0.7)
		m.box(Vector3(0.2, 1.0, -1.7), Vector3(1.6, 0.06, 0.8), DOOR, 0.9)
		for x: float in [-0.5, 0.9]:
			m.box(Vector3(x, 0.65, -1.7), Vector3(0.06, 0.7, 0.7), FRAME, 0.6)
	else:
		_bed(m, Vector3(-1.1, 0.3, -2.4), PI)
		_bed(m, Vector3(1.1, 0.3, -2.4), PI)
		_screen(m, 0.0, -3.4, -2.4)

static func _roof(m: MB, front: bool) -> void:
	m.box(Vector3(0.0, 0.15, -2.0), Vector3(4.0, 0.3, 4.0), CONC, 0.9, 0.0, [CONC, CONC, CEIL, ROOF, CONC, PANEL])
	if front:
		m.box(Vector3(0.0, 0.62, -0.1), Vector3(4.0, 0.95, 0.22), PANEL)
		m.box(Vector3(0.0, 1.12, -0.08), Vector3(4.0, 0.07, 0.34), TRIM)
	else:
		m.box(Vector3(0.3, 0.85, -2.1), Vector3(1.7, 1.1, 1.3), PANEL, 0.75, 1.0)
		m.box(Vector3(0.3, 1.42, -2.1), Vector3(1.1, 0.06, 0.9), MULLION, 0.6)

# A way in: two cells wide, two deep, its floor the plaza's own. Glass doors
# slid back to either side, a bench along each wall, a pair of doors at the
# back that do not open.
const ENTRY_W := 7.3           # inside, wall to wall
const ENTRY_IN := 6.6          # from the front to the doors at the back
const ENTRY_TOP := 3.42        # the ceiling
static func _entry(m: MB) -> void:
	var hw := ENTRY_W * 0.5
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * (hw + 0.175), 2.0, -4.0), Vector3(0.35, 4.0, 8.0), WALL, 0.85, 0.5)
		# the front beside the doorway, and the leaf of the door slid back behind it
		m.box(Vector3(s * (hw - 0.2), 1.71, -0.12), Vector3(1.1, 3.42, 0.24), PANEL, 1.0)
		m.pane(minf(s * hw, s * (hw - 1.95)), 0.05, maxf(s * hw, s * (hw - 1.95)), 3.0, -0.4, 0.0, RAIL)
		m.box(Vector3(s * (hw - 1.95), 1.52, -0.4), Vector3(0.07, 3.0, 0.09), MULLION)
		# the bench
		m.box(Vector3(s * (hw - 0.3), 0.44, -3.4), Vector3(0.56, 0.08, 3.2), CURTAIN, 0.9)
		for z: float in [-4.7, -2.1]:
			m.box(Vector3(s * (hw - 0.3), 0.2, z), Vector3(0.4, 0.4, 0.07), FRAME, 0.7)
		m.box(Vector3(s * (hw - 0.03), 1.0, -3.6), Vector3(0.05, 0.14, 5.6), DOOR, 1.0)       # (a rail to walk by)
	m.box(Vector3(0.0, 3.71, -4.0), Vector3(8.0, 0.58, 8.0), CEIL, 0.85, 0.0, [-1, -1, CEIL, CONC, CONC, PANEL])
	m.box(Vector3(0.0, 3.36, 0.12), Vector3(8.0, 0.12, 0.7), TRIM)
	m.box(Vector3(0.0, 3.2, -0.42), Vector3(ENTRY_W, 0.36, 0.12), MULLION, 0.9)            # (the track the doors run in)
	m.box(Vector3(0.0, 3.62, 0.03), Vector3(5.0, 0.2, 0.05), SIGN, 1.0)                    # a line of light over the way in
	m.box(Vector3(0.0, 1.75, -ENTRY_IN - 0.15), Vector3(ENTRY_W, 3.5, 0.3), WALL, 0.8, 0.5)
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 0.82, 1.25, -ENTRY_IN + 0.03), Vector3(1.58, 2.5, 0.08), DOOR, 0.95)
		m.box(Vector3(s * 0.42, 1.6, -ENTRY_IN + 0.08), Vector3(0.3, 0.7, 0.02), MULLION, 0.7)
		m.box(Vector3(s * 0.18, 1.1, -ENTRY_IN + 0.12), Vector3(0.05, 0.5, 0.05), FRAME, 1.0)
	for z: float in [-1.9, -4.6]:
		for x: float in [-1.8, 1.8]:
			m.box(Vector3(x, 3.41, z), Vector3(1.3, 0.04, 0.4), LAMP, 1.0)

# What stands where two buildings meet, a storey of it.
static func _joint(m: MB) -> void:
	m.box(Vector3(0.0, 2.0, -0.6), Vector3(1.6, 4.0, 1.5), PANEL, 0.95, 0.5)
	m.box(Vector3(0.0, 0.14, -0.55), Vector3(1.72, 0.12, 1.7), TRIM)

# The way out to the city, shut: the lobby's tall glass and its doors.
static func _lobby(m: MB) -> void:
	_room(m)
	m.pane(-2.0, 0.0, 2.0, 3.5, -0.3, 0.75)
	for i in 3:
		m.box(Vector3(-2.0 + i * 2.0, 1.75, -0.25), Vector3(0.09, 3.5, 0.16), MULLION)
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x, 1.75, -0.27), Vector3(0.05, 3.5, 0.08), MULLION)
	m.box(Vector3(0.0, 2.55, -0.24), Vector3(4.0, 0.09, 0.12), MULLION)
	m.box(Vector3(0.0, 3.72, 0.3), Vector3(4.0, 0.44, 1.5), PANEL, 1.0, 0.0, [PANEL, PANEL, CEIL, ROOF, PANEL, PANEL])
	m.box(Vector3(0.0, 3.49, 0.3), Vector3(3.0, 0.03, 0.12), LAMP, 1.0)

# The blank side of a building, a room of it, seen past its neighbour.
static func _gable(m: MB) -> void:
	m.box(Vector3(2.1, 2.0, -2.0), Vector3(0.2, 4.0, 4.0), PANEL, 1.0, 0.5)
	m.box(Vector3(2.1, 0.14, -2.0), Vector3(0.36, 0.12, 4.0), TRIM)
	m.quad(Vector3(2.21, 0.5, -2.3), Vector3(2.21, 0.5, -1.7), Vector3(2.21, 3.4, -1.7), Vector3(2.21, 3.4, -2.3), Vector3.RIGHT, RAIL)

# A plain cross of light, high on the tower.
static func _cross(m: MB) -> void:
	for a: Vector3 in [Vector3(3.6, 1.2, 0.3), Vector3(1.2, 3.6, 0.3)]:
		m.box(Vector3(0.0, 2.0, 0.55), a, SIGN)
	m.box(Vector3(0.0, 2.0, 0.3), Vector3(0.5, 0.5, 0.5), MULLION, 0.6)

# ---- the wreckage ----

# A hunk of the building, big enough to be thrown at someone: broken slabs,
# walls and a window or a stair held together by their iron. `v` picks one of
# WRECKS; each is about 2.4 to 3 m across, its middle at the origin.
const WRECKS := 6
# (half-sizes of the block each collides as)
const WRECK_HALF := [Vector3(1.3, 1.0, 1.15), Vector3(1.0, 1.25, 1.0), Vector3(1.5, 1.2, 0.5), Vector3(1.25, 0.95, 1.1), Vector3(1.4, 1.0, 0.8), Vector3(1.35, 0.75, 1.3)]

static func wreck(v: int, mat: Material) -> ArrayMesh:
	var m := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = 4400 + v
	match v:
		0:    # the corner of a room
			_slab(m, r, Vector3(0.0, -0.8, 0.0), Vector3(2.6, 0.34, 2.3), Basis.IDENTITY, [FLOOR, CEIL])
			_slab(m, r, Vector3(-0.05, 0.1, -1.0), Vector3(2.4, 1.7, 0.24), Basis.IDENTITY, [WALL, PANEL])
			_slab(m, r, Vector3(-1.15, -0.1, 0.0), Vector3(0.24, 1.3, 2.0), Basis.IDENTITY, [WALL, WALL])
			_slab(m, r, Vector3(0.5, -0.45, 0.35), Vector3(0.9, 0.5, 0.8), Basis.from_euler(Vector3(0.3, 0.7, 0.2)), [CONC, CONC])
		1:    # a column and what it carried
			m.box(Vector3.ZERO, Vector3(0.72, 2.5, 0.72), CONC, 0.95, 0.3, [], Basis.from_euler(Vector3(0.05, 0.3, 0.03)))
			_slab(m, r, Vector3(0.1, 0.72, 0.1), Vector3(2.0, 0.36, 1.9), Basis.from_euler(Vector3(0.1, 0.2, 0.06)), [FLOOR, CEIL])
			_slab(m, r, Vector3(-0.25, -0.7, 0.0), Vector3(1.6, 0.34, 1.7), Basis.from_euler(Vector3(-0.12, 0.5, 0.1)), [FLOOR, CEIL])
			_slab(m, r, Vector3(0.55, -0.05, -0.4), Vector3(0.8, 0.9, 0.3), Basis.from_euler(Vector3(0.2, 0.5, 0.1)), [WALL, PANEL])
		2:    # a length of the front, its window still in it
			_slab(m, r, Vector3(0.0, -0.75, 0.0), Vector3(3.0, 0.85, 0.42), Basis.IDENTITY, [PANEL, WALL])
			_slab(m, r, Vector3(0.0, 0.95, 0.0), Vector3(2.7, 0.55, 0.4), Basis.IDENTITY, [PANEL, WALL])
			_slab(m, r, Vector3(-1.15, 0.2, 0.0), Vector3(0.6, 1.5, 0.4), Basis.IDENTITY, [PANEL, WALL])
			_slab(m, r, Vector3(1.2, 0.2, 0.0), Vector3(0.5, 1.4, 0.4), Basis.IDENTITY, [PANEL, WALL])
			m.pane(-0.9, -0.35, 0.95, 0.7, 0.06, 0.0, RAIL)
			m.box(Vector3(0.05, 0.18, 0.08), Vector3(0.05, 1.1, 0.1), MULLION)
			_slab(m, r, Vector3(0.1, -1.05, -0.35), Vector3(2.2, 0.3, 0.7), Basis.from_euler(Vector3(0.1, 0.0, 0.03)), [FLOOR, CEIL])
		3:    # three floors gone down onto one another
			for i in 3:
				_slab(m, r, Vector3(r.randf_range(-0.15, 0.15), -0.68 + i * 0.6, r.randf_range(-0.12, 0.12)), Vector3(2.5 - 0.2 * i, 0.34, 2.2 - 0.15 * i),
					Basis.from_euler(Vector3(r.randf_range(-0.1, 0.1), r.randf_range(-0.3, 0.3), r.randf_range(-0.1, 0.1))), [FLOOR, CEIL])
			for i in 4:
				_slab(m, r, Vector3(r.randf_range(-0.8, 0.8), r.randf_range(-0.45, 0.3), r.randf_range(-0.7, 0.7)), Vector3(0.7, 0.45, 0.6),
					Basis.from_euler(Vector3(r.randf(), r.randf(), r.randf()) * 1.2), [CONC, WALL])
		4:    # part of a flight of stairs
			var b := Basis(Vector3.FORWARD, -0.1)
			for i in 6:
				m.box(b * Vector3(-1.15 + i * 0.44, -0.7 + i * 0.27, 0.0), Vector3(0.48, 0.3, 1.45), CONC, 0.95, 0.2, [CONC, CONC, CONC, FLOOR, CONC, CONC], b)
			_slab(m, r, b * Vector3(0.0, -0.32, 0.0), Vector3(2.9, 0.3, 1.3), b * Basis(Vector3.BACK, 0.55), [CONC, CONC])
			for x: float in [-1.0, -0.12, 0.76]:
				m.rod(b * Vector3(x, -0.4 + (x + 1.15) * 0.61, 0.66), b * Vector3(x, 0.5 + (x + 1.15) * 0.61, 0.66), 0.025, FRAME, 5)
			m.rod(b * Vector3(-1.05, 0.55, 0.66), b * Vector3(0.8, 1.68, 0.66), 0.03, FRAME, 5)
		_:    # the edge of the roof
			_slab(m, r, Vector3(0.0, -0.35, 0.0), Vector3(2.7, 0.38, 2.5), Basis.IDENTITY, [ROOF, CEIL])
			_slab(m, r, Vector3(0.0, 0.25, 1.05), Vector3(2.5, 0.95, 0.26), Basis.IDENTITY, [PANEL, PANEL])
			_slab(m, r, Vector3(0.3, 0.0, -0.3), Vector3(1.0, 0.6, 0.8), Basis.from_euler(Vector3(0.2, 0.6, 0.1)), [CONC, CONC])
	# the iron it was hung on, bent and sprung
	var half: Vector3 = WRECK_HALF[v % WRECKS]
	for i in 9:
		var d := Vector3(r.randf_range(-1.0, 1.0), r.randf_range(-0.7, 0.9), r.randf_range(-1.0, 1.0)).normalized()
		var p := d * half * 0.75
		for k in 2:
			var q := p + (d + Vector3(r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.4), r.randf_range(-0.6, 0.6))) * r.randf_range(0.22, 0.42)
			m.rod(p, q, 0.016, REBAR, 4)
			p = q
	return m.done(mat)

# A broken slab: a slab whose rim is not straight, its two broad faces of what
# they were (kinds), the break itself raw concrete.
static func _slab(m: MB, r: RandomNumberGenerator, at: Vector3, size: Vector3, b: Basis, kinds: Array) -> void:
	# the thin way is the way through it; the rim runs round the other two
	var ax := 0
	for i in 3:
		if size[i] < size[ax]:
			ax = i
	var u := (ax + 1) % 3
	var w := (ax + 2) % 3
	var n := 11
	var top: Array[Vector3] = []
	var bot: Array[Vector3] = []
	for i in n:
		var a := TAU * (float(i) + r.randf_range(-0.28, 0.28)) / n
		var c := cos(a)
		var s := sin(a)
		var k := 1.0 / maxf(absf(c), absf(s))                   # (out to the rim of a rectangle)
		k = minf(k, 1.28) * r.randf_range(0.8, 1.0)
		var p := Vector3.ZERO
		p[u] = c * k * size[u] * 0.5
		p[w] = s * k * size[w] * 0.5
		p[ax] = size[ax] * 0.5
		top.append(at + b * p)
		p[ax] = -size[ax] * 0.5
		p[u] *= r.randf_range(0.86, 1.04)
		p[w] *= r.randf_range(0.86, 1.04)
		bot.append(at + b * p)
	var nn := Vector3.ZERO
	nn[ax] = 1.0
	nn = b * nn
	var mt := at + nn * size[ax] * 0.5
	var mb := at - nn * size[ax] * 0.5
	for i in n:
		var j := (i + 1) % n
		_fan(m, mt, top[i], top[j], nn, int(kinds[0]))
		_fan(m, mb, bot[i], bot[j], -nn, int(kinds[1]))
		var e := (top[j] - top[i]).cross(nn)
		if e.dot((top[i] + top[j]) * 0.5 - at) < 0.0:
			e = -e
		m.quad(top[i], top[j], bot[j], bot[i], e.normalized(), CONC, 0.9, 1.0)

static func _fan(m: MB, a: Vector3, b: Vector3, c: Vector3, nn: Vector3, kind: int) -> void:
	var i := m.v.size()
	for p: Vector3 in [a, b, c]:
		m.v.append(p)
		m.n.append(nn)
		m.c.append(Color(float(kind) / 32.0, 0.95, 0.0))
	if (b - a).cross(c - a).dot(nn) > 0.0:
		m.ix.append_array([i, i + 2, i + 1])
	else:
		m.ix.append_array([i, i + 1, i + 2])

# What a heap is made of besides: 0, 1 lumps, 2 a shard of slab, 3 a length of
# beam, 4 iron torn out of its concrete, 5 a sheet of the white front.
const SCRAPS := 6
static func scrap(v: int, mat: Material) -> ArrayMesh:
	var m := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = 9100 + v
	match v:
		0, 1:
			for i in 3:
				_slab(m, r, Vector3(r.randf_range(-0.12, 0.12), -0.16 + 0.16 * i, r.randf_range(-0.12, 0.12)), Vector3(0.9 - 0.14 * i, 0.3, 0.8 - 0.1 * i),
					Basis.from_euler(Vector3(r.randf_range(-0.4, 0.4), r.randf() * 3.0, r.randf_range(-0.4, 0.4))), [CONC, CONC])
		2:
			_slab(m, r, Vector3.ZERO, Vector3(1.9, 0.26, 1.5), Basis.IDENTITY, [FLOOR, CEIL])
		3:
			m.box(Vector3.ZERO, Vector3(0.34, 0.42, 2.6), CONC, 0.95, 0.4)
			for i in 4:
				m.rod(Vector3(-0.1 + 0.07 * i, 0.1 - 0.06 * (i % 2), 1.25), Vector3(-0.2 + 0.14 * i, 0.25 - 0.2 * (i % 2), 1.75), 0.016, REBAR, 4)
		4:
			for i in 9:
				var p := Vector3(r.randf_range(-0.5, 0.5), 0.0, r.randf_range(-0.2, 0.2))
				for k in 3:
					var q := p + Vector3(r.randf_range(-0.22, 0.22), r.randf_range(0.2, 0.42), r.randf_range(-0.22, 0.22))
					m.rod(p, q, 0.014, REBAR, 4)
					p = q
		_:
			_slab(m, r, Vector3.ZERO, Vector3(2.1, 1.3, 0.14), Basis.IDENTITY, [PANEL, WALL])
	return m.done(mat)
