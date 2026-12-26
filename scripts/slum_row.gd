extends RefCounted
# ---------------------------------------------------------------------------
# The only things in the slums anyone ever drew a plan for: a row of four shops
# along the street, block and plaster, bleached all but white. From the west: a
# plasma and gene donation clinic, a bail bondsman, a genes market, and a foods
# market that shut for good. Each is a room or two to fight through, with a way
# in off the street and another out of its back into the hill. The shacks have
# been built on their roofs (slum.gd).
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const Stuff = preload("res://scripts/slum_stuff.gd")
const Signs = preload("res://scripts/slum_signs.gd")
const Light = preload("res://scripts/slum_light.gd")
const Surfaces = preload("res://scripts/surfaces.gd")

const FRONT := 24.0
const BACK := 12.0
const HIGH := 4.0            # a shop's ceiling
const ROOF := 6.0
const LIP := 6.95            # the top of the front, over the roofs behind it
const T := 0.3               # a wall

const MINT := Color("b4d2cc")
const STRAW := Color("dcca9c")
const SKY := Color("b2c6d8")
const SALMON := Color("dcb4a2")
const STEEL := Color("9aa0a2")

var kit: Kit
var stuff: Stuff
var signs: Signs
var light: Light
var game: Node3D
var gale := false
var rng := RandomNumberGenerator.new()

func _init(of: Node3D, k: Kit, s: Stuff, g: Signs, l: Light, storm: bool, sd: int) -> void:
	game = of
	kit = k
	stuff = s
	signs = g
	light = l
	gale = storm
	rng.seed = sd

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]

func box(size: Vector3, p: Vector3, col: Color, kind: int, worn := 0.4, more := 0.0, turn := Basis()) -> void:
	kit.box(size, Transform3D(turn, p), col, kind, worn, more)

func stop(size: Vector3, p: Vector3, sound := "", turn := Basis()) -> CollisionShape3D:
	return kit.slab(size, Transform3D(turn, p), sound)

# A wall from a to b on the ground plan (x, z), `y0` to `y1`, with holes in it:
# [from, to (along it), their foot, their head]. `outer` is the paint on its
# right hand side going from a to b, `inner` on its left.
func wall(a: Vector2, b: Vector2, y0: float, y1: float, holes: Array, outer: Color, inner: Color, worn := 0.4, thick := T, kind_in := Kit.STUCCO) -> void:
	var d := (b - a)
	var len := d.length()
	d /= len
	var side := Vector3(-d.y, 0.0, d.x)              # to its right, seen from over it
	var turn := Basis(Vector3(d.x, 0.0, d.y), Vector3.UP, side)
	var piece := func(u0: float, u1: float, v0: float, v1: float) -> void:
		if u1 - u0 < 0.02 or v1 - v0 < 0.02:
			return
		var m := a + d * (u0 + u1) * 0.5
		var p := Vector3(m.x, (v0 + v1) * 0.5, m.y)
		box(Vector3(u1 - u0, v1 - v0, thick * 0.5), p + side * thick * 0.25, outer, Kit.STUCCO, worn, 1.0, turn)
		box(Vector3(u1 - u0, v1 - v0, thick * 0.5), p - side * thick * 0.25, inner, kind_in, worn, 0.0, turn)
		stop(Vector3(u1 - u0, v1 - v0, thick), p, "", turn)
	holes = holes.duplicate()
	holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var at := 0.0
	for h: Array in holes:
		piece.call(at, h[0], y0, y1)
		piece.call(h[0], h[1], y0, h[2])
		piece.call(h[0], h[1], h[3], y1)
		at = h[1]
	piece.call(at, len, y0, y1)

# A hole somebody knocked: the edge of it broken block, with the bars bent back.
func broken(a: Vector3, across: Vector3, w: float, y0: float, y1: float, out: Vector3) -> void:
	var up := Vector3.UP
	for s: float in [-1.0, 1.0]:
		var y := y0
		while y < y1:
			var h := minf(0.2, y1 - y)
			var n := f(0.02, 0.34) * (1.0 if y > y0 + 0.4 else 1.5)
			box(Vector3(n, h - 0.012, T - 0.04), a + across * s * (w * 0.5 - n * 0.5) + up * (y + h * 0.5), Color("a39c8e"), Kit.CONCRETE, 0.8, 0.0, Basis(across, up, across.cross(up)))
			y += h
	var x := -w * 0.5
	while x < w * 0.5:
		var n := f(0.25, 0.45)
		var h := f(0.03, 0.3)
		box(Vector3(n, h, T - 0.05), a + across * (x + n * 0.5) + up * (y1 - h * 0.5), Color("a39c8e"), Kit.CONCRETE, 0.8, 0.0, Basis(across, up, across.cross(up)))
		if rng.randf() < 0.4:
			var o := a + across * (x + n * 0.5) + up * (y1 - h)
			kit.rod(o, o - up * f(0.15, 0.4) + out * f(-0.25, 0.25) + across * f(-0.1, 0.1), 0.007, Color("7a4a30"), Kit.PLATE, 1.0)
		x += n
	for k in 14:
		var s := f(0.1, 0.34)
		kit.put(Kit.LUMP, Transform3D(Basis.from_euler(Vector3(f(0, 6), f(0, 6), f(0, 6))) * Basis.from_scale(Vector3(s, s * 0.7, s)), a + across * f(-w * 0.75, w * 0.75) + out * f(-0.9, 0.9) + up * (y0 + s * 0.2)), Color("a8a194"), Kit.CONCRETE, 0.8)

# Glass in an opening: whole, or what is left of it in the frame.
func pane(a: Vector3, across: Vector3, w: float, y0: float, y1: float, whole: bool, bays := 2) -> void:
	var up := Vector3.UP
	var turn := Basis(across, up, across.cross(up))
	var alu := Color("a8a49a")
	for k in bays + 1:
		var x := -w * 0.5 + w * float(k) / float(bays)
		box(Vector3(0.06, y1 - y0, 0.09), a + across * x + up * (y0 + y1) * 0.5, alu, Kit.ENAMEL, 0.7, 0.0, turn)
	for y: float in [y0 + 0.03, y1 - 0.03]:
		box(Vector3(w, 0.06, 0.09), a + up * y, alu, Kit.ENAMEL, 0.7, 0.0, turn)
	for k in bays:
		var x0 := -w * 0.5 + w * float(k) / float(bays) + 0.03
		var x1 := x0 + w / float(bays) - 0.06
		if whole:
			_glass.append([a + across * (x0 + x1) * 0.5 + up * (y0 + y1) * 0.5, across * (x1 - x0), up * (y1 - y0 - 0.1), 0.0])
			continue
		# teeth of it round the frame
		for t in 9:
			var u := f(0.0, 1.0)
			var s := f(0.1, 0.42)
			var e := t % 4
			var p := a + across * lerpf(x0, x1, u) + up * (y0 + 0.05)
			var dirn := up
			if e == 1:
				p = a + across * lerpf(x0, x1, u) + up * (y1 - 0.05)
				dirn = -up
			elif e == 2:
				p = a + across * x0 + up * lerpf(y0, y1, u)
				dirn = across
			elif e == 3:
				p = a + across * x1 + up * lerpf(y0, y1, u)
				dirn = -across
			_teeth.append([p, dirn * s, dirn.cross(across.cross(up)) * f(0.12, 0.3)])
	if whole:
		stop(Vector3(w, y1 - y0, 0.06), a + up * (y0 + y1) * 0.5, "glass", turn)

var _glass := []             # [middle, across, up, how dirty]
var _teeth := []             # [root, point, half its width]

# Bars over an opening: a round goes between them, a man does not.
func bars(a: Vector3, across: Vector3, w: float, y0: float, y1: float, gap := 0.14) -> void:
	var n := int(w / gap)
	for k in n + 1:
		var p := a + across * (-w * 0.5 + w * float(k) / float(n))
		kit.rod(p + Vector3.UP * y0, p + Vector3.UP * y1, 0.011, Color("4a443c"), Kit.PLATE, 0.85)
	for y: float in [y0 + 0.1, (y0 + y1) * 0.5, y1 - 0.1]:
		kit.beam(a - across * w * 0.5 + Vector3.UP * y, a + across * w * 0.5 + Vector3.UP * y, 0.012, 0.045, Color("4a443c"), Kit.PLATE, 0.85)
	Surfaces.hide(stop(Vector3(w, y1 - y0, 0.06), a + Vector3.UP * (y0 + y1) * 0.5, "steel", Basis(across, Vector3.UP, across.cross(Vector3.UP))))

# A roller shutter let down from `y1` to `y0`.
func shutter(a: Vector3, across: Vector3, w: float, y0: float, y1: float, col: Color, bent := 0.0) -> void:
	var turn := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	box(Vector3(w + 0.1, 0.34, 0.36), a + Vector3.UP * (y1 + 0.17), STEEL, Kit.PLATE, 0.8, 0.0, turn)
	var y := y1
	var n := 0
	while y > y0 + 0.02:
		var h := minf(0.1, y - y0)
		var lean := bent * float(n) * 0.012
		box(Vector3(w - 0.04, h - 0.006, 0.022), a + Vector3.UP * (y - h * 0.5) + turn.z * (lean + 0.006 * float(n % 2)), col, Kit.PLATE, 0.7, 0.0, turn.rotated(turn.x, lean * 0.4))
		y -= h
		n += 1
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.06, y1, 0.09), a + across * s * w * 0.5 + Vector3.UP * y1 * 0.5, STEEL, Kit.PLATE, 0.8, 0.0, turn)
	if y1 - y0 > 0.1:
		stop(Vector3(w, y1 - y0, 0.1), a + Vector3.UP * (y0 + y1) * 0.5, "steel", turn)

func floor_of(x0: float, x1: float, col: Color, check: float, worn: float) -> void:
	box(Vector3(x1 - x0, 0.06, FRONT - BACK), Vector3((x0 + x1) * 0.5, -0.018, (FRONT + BACK) * 0.5), col, Kit.LINO, worn, check)
	stop(Vector3(x1 - x0, 1.0, FRONT - BACK), Vector3((x0 + x1) * 0.5, -0.49, (FRONT + BACK) * 0.5))

# Its ceiling, less the tiles that have come down: under it is dark, and wires.
func ceiling(x0: float, x1: float, gone: float, worn: float) -> void:
	var nx := int((x1 - x0) / 1.22)
	var nz := int((FRONT - BACK) / 1.22)
	var sx := (x1 - x0) / float(nx)
	var sz := (FRONT - BACK) / float(nz)
	for j in nz:
		var from := 0
		for i in nx + 1:
			var hole := i == nx or rng.randf() < gone
			if not hole:
				continue
			if i > from:
				box(Vector3(sx * float(i - from), 0.05, sz), Vector3(x0 + sx * float(from + i) * 0.5, HIGH + 0.025, BACK + sz * (float(j) + 0.5)), Color("cfcdc2"), Kit.CEILING, worn)
			if i < nx:
				# a tile hung by one edge, or a loop of wire
				var p := Vector3(x0 + sx * (float(i) + 0.5), HIGH, BACK + sz * (float(j) + 0.5))
				if rng.randf() < 0.5:
					box(Vector3(0.58, 0.58, 0.018), p + Vector3(f(-0.3, 0.3), -0.24, 0.0), Color("b8b4a4"), Kit.CEILING, 1.0, 0.0, Basis.from_euler(Vector3(f(-0.3, 0.3), f(0.0, 3.0), 0.0)))
				if rng.randf() < 0.7:
					stuff.cable(p + Vector3(-sx * 0.4, 0.2, f(-0.4, 0.4)), p + Vector3(sx * 0.4, 0.2, f(-0.4, 0.4)), f(0.25, 0.7), 0.008)
			from = i + 1
	box(Vector3(x1 - x0, 0.05, FRONT - BACK), Vector3((x0 + x1) * 0.5, 5.4, (FRONT + BACK) * 0.5), Color("2c2a27"), Kit.CONCRETE, 0.8)
	stop(Vector3(x1 - x0, ROOF - 0.15 - HIGH, FRONT - BACK), Vector3((x0 + x1) * 0.5, (HIGH + ROOF - 0.15) * 0.5, (FRONT + BACK) * 0.5))

# The fluorescent panels, `on` of them still going.
func panels(list: Array, on: float) -> void:
	for p: Vector2 in list:
		var lit := rng.randf() < on
		var at := Vector3(p.x, HIGH - 0.012, p.y)
		box(Vector3(1.2, 0.03, 0.6), at, Color(0.86, 0.97, 1.0) if lit else Color("8f8f88"), Kit.GLOW if lit else Kit.PLASTIC, 0.2, 2.6)
		box(Vector3(1.28, 0.022, 0.68), at + Vector3(0.0, 0.008, 0.0), Color("c9c9c2"), Kit.ENAMEL, 0.6)
		if lit:
			light.bulb(at - Vector3.UP * 0.35, 1.0, true)

# The front of a shop over its openings: a band for its name, a brow to keep the
# sun off, and the block front carried up past the roof.
func face_of(x0: float, x1: float, col: Color, holes: Array, inner: Color, brow := 0.9) -> void:
	wall(Vector2(x1, FRONT - T * 0.5), Vector2(x0, FRONT - T * 0.5), 0.0, ROOF, _turned(holes, x1 - x0), Color(col), inner, 0.45)
	var w := x1 - x0
	var mid := (x0 + x1) * 0.5
	box(Vector3(w, LIP - ROOF, 0.26), Vector3(mid, (LIP + ROOF) * 0.5, FRONT - 0.13), col, Kit.STUCCO, 0.5, 1.0)
	stop(Vector3(w, LIP - ROOF, 0.26), Vector3(mid, (LIP + ROOF) * 0.5, FRONT - 0.13))
	box(Vector3(w + 0.08, 0.07, 0.42), Vector3(mid, LIP + 0.02, FRONT - 0.13), col.lightened(0.2), Kit.CONCRETE, 0.6)
	if brow > 0.0:
		box(Vector3(w, 0.13, brow), Vector3(mid, 3.62, FRONT + brow * 0.5), col.lightened(0.15), Kit.CONCRETE, 0.7)
		stop(Vector3(w, 0.13, brow), Vector3(mid, 3.62, FRONT + brow * 0.5))
		box(Vector3(w, 0.05, 0.05), Vector3(mid, 3.53, FRONT + brow - 0.05), col.darkened(0.2), Kit.CONCRETE, 0.7)

# Holes given from the west, for a wall run from the east.
static func _turned(holes: Array, len: float) -> Array:
	var out := []
	for h: Array in holes:
		out.append([len - h[1], len - h[0], h[2], h[3]])
	return out

# A board with a name on it, stood off the front.
func board(name: String, x: float, y: float, wide: float, tall: float, fade: float, worn: float) -> void:
	box(Vector3(wide + 0.16, tall + 0.14, 0.12), Vector3(x, y, FRONT + 0.07), Color("8f8a7e"), Kit.PLATE, 0.8)
	signs.put(name, Vector3(x, y, FRONT + 0.137), Vector3(0.0, 0.0, 1.0), wide, fade, worn)

func build() -> void:
	_clinic(-33.0, -15.0)
	_bail(-12.0, -3.0)
	_genes(-3.0, 9.0)
	_foods(12.0, 30.0)
	_roofs()

# What is on their backs and roofs besides shacks.
func _roofs() -> void:
	for r: Array in [[-33.0, -15.0], [-12.0, 9.0], [12.0, 30.0]]:
		var w: float = r[1] - r[0]
		var mid: float = (r[0] + r[1]) * 0.5
		box(Vector3(w, 0.05, FRONT - BACK), Vector3(mid, ROOF - 0.02, (FRONT + BACK) * 0.5), Color("5a5651"), Kit.CONCRETE, 1.0)
		for z: float in [BACK + 0.13]:
			var x: float = r[0]
			while x < r[1] - 0.1:
				var n := minf(f(1.6, 3.2), r[1] - x)
				if rng.randf() < 0.5:
					box(Vector3(n, 0.22, 0.24), Vector3(x + n * 0.5, ROOF + 0.09, z), Color("a8a294"), Kit.CONCRETE, 0.9)
				x += n
	# rainwater down the fronts, wires along them
	for x: float in [-32.7, -15.3, -11.7, 8.7, 12.3, 29.7]:
		kit.rod(Vector3(x, 0.1, FRONT + 0.06), Vector3(x, ROOF + 0.1, FRONT + 0.06), 0.05, Color("b8b2a2"), Kit.PLATE, 0.8)
		for y: float in [1.2, 2.8, 4.6]:
			box(Vector3(0.14, 0.05, 0.05), Vector3(x, y, FRONT + 0.03), Color("8f8a7e"), Kit.PLATE, 0.8)
	stuff.cable(Vector3(-33.0, 5.7, FRONT + 0.03), Vector3(-15.0, 5.74, FRONT + 0.03), 0.05, 0.014)
	stuff.cable(Vector3(-12.0, 5.78, FRONT + 0.03), Vector3(9.0, 5.72, FRONT + 0.03), 0.06, 0.014)

# ------------------------------------------------------------- the clinic ----

const CLINIC_IN := Color("c2d6d2")

func _clinic(x0: float, x1: float) -> void:
	floor_of(x0, x1, Color("b8c4c0"), 0.7, 0.5)
	ceiling(x0, x1, 0.05 if not gale else 0.2, 0.6)
	var holes := [[0.8, 5.0, 0.55, 3.2], [5.8, 8.2, 0.0, 3.1], [9.0, 12.8, 0.55, 3.2], [13.6, 17.2, 0.55, 3.2]]
	face_of(x0, x1, MINT, holes, CLINIC_IN)
	var z := FRONT - 0.15
	pane(Vector3(x0 + 2.9, 0.0, z), Vector3.RIGHT, 4.2, 0.55, 3.2, not gale, 3)
	pane(Vector3(x0 + 10.9, 0.0, z), Vector3.RIGHT, 3.8, 0.55, 3.2, false, 3)
	pane(Vector3(x0 + 15.4, 0.0, z), Vector3.RIGHT, 3.6, 0.55, 3.2, true, 3)
	_doors(Vector3(x0 + 7.0, 0.0, z), 2.4, 3.1)
	board("clinic", x0 + 9.0, 4.78, 14.2, 1.33, 0.62, 0.1)
	# back, sides
	wall(Vector2(x0, BACK + T * 0.5), Vector2(x1, BACK + T * 0.5), 0.0, ROOF, [[12.1, 14.3, 0.0, 3.1]], MINT, CLINIC_IN, 0.6)
	wall(Vector2(x0 + T * 0.5, FRONT - T), Vector2(x0 + T * 0.5, BACK + T), 0.0, ROOF, [], MINT, CLINIC_IN, 0.55)
	wall(Vector2(x1 - T * 0.5, BACK + T), Vector2(x1 - T * 0.5, FRONT - T), 0.0, ROOF, [[4.4, 6.6, 0.0, 3.1]], MINT, CLINIC_IN, 0.55)
	signs.put("exit", Vector3(x1 - T - 0.03, 3.42, 17.8), Vector3(-1.0, 0.0, 0.0), 0.62, 0.2, 0.0, 0.0 if gale else 2.4)
	signs.put("noentry", Vector3(x0 + 13.2, 3.36, BACK + T + 0.02), Vector3(0.0, 0.0, 1.0), 1.1, 0.4, 0.1)
	# the wall between the waiting room and the beds: two ways through it, and
	# windows for the desk to keep an eye on them
	var pz := 18.2
	wall(Vector2(x0 + T, pz), Vector2(x1 - T, pz), 0.0, HIGH, [[3.2, 5.8, 0.0, 3.1], [7.0, 9.4, 1.05, 2.7], [10.2, 12.6, 1.05, 2.7], [14.0, 16.4, 0.0, 3.1]], CLINIC_IN, CLINIC_IN, 0.4, 0.16)
	for x: float in [x0 + T + 8.2, x0 + T + 11.4]:
		pane(Vector3(x, 0.0, pz), Vector3.RIGHT, 2.4, 1.05, 2.7, false, 2)
	# a rail of blue round the walls at the height of a trolley
	for q: Array in [[x0 + 0.33, x0 + 3.4, pz + 0.1], [x0 + 6.2, x0 + 14.2, pz + 0.1], [x0 + 6.2, x0 + 14.2, pz - 0.1], [x0 + 0.33, x0 + 11.9, BACK + T + 0.02], [x0 + 14.5, x1 - 0.33, BACK + T + 0.02]]:
		box(Vector3(q[1] - q[0], 0.16, 0.03), Vector3((q[0] + q[1]) * 0.5, 0.92, q[2]), Color("5a8aa0"), Kit.PLASTIC, 0.6)
	_waiting(x0, x1, pz)
	_beds(x0, x1, pz)
	panels([Vector2(x0 + 3.2, 21.2), Vector2(x0 + 7.0, 21.2), Vector2(x0 + 11.0, 21.2), Vector2(x0 + 15.0, 21.2),
		Vector2(x0 + 2.6, 15.2), Vector2(x0 + 6.0, 15.2), Vector2(x0 + 9.4, 15.2), Vector2(x0 + 12.8, 15.2), Vector2(x0 + 16.0, 15.2)], 0.78 if not gale else 0.25)

# A pair of glass doors, stood open.
func _doors(at: Vector3, w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		var hinge := at + Vector3(s * w * 0.5, 0.0, -0.1)
		var arm := Vector3(-s * 0.16, 0.0, -1.0).normalized()
		var lw := w * 0.5 - 0.04
		var turn := Basis(arm, Vector3.UP, arm.cross(Vector3.UP))
		for x: float in [0.03, lw - 0.03]:
			box(Vector3(0.06, h - 0.1, 0.045), hinge + arm * x + Vector3.UP * h * 0.5, Color("a8a49a"), Kit.ENAMEL, 0.7, 0.0, turn)
		for y: float in [0.1, 1.05, h - 0.09]:
			box(Vector3(lw, 0.09, 0.045), hinge + arm * lw * 0.5 + Vector3.UP * y, Color("a8a49a"), Kit.ENAMEL, 0.7, 0.0, turn)
		if s < 0.0 and not gale:
			_glass.append([hinge + arm * lw * 0.5 + Vector3.UP * h * 0.5, arm * (lw - 0.1), Vector3.UP * (h - 0.2), 0.0])
	box(Vector3(w, 0.08, 0.1), at + Vector3.UP * (h - 0.02), Color("a8a49a"), Kit.ENAMEL, 0.7)

func _waiting(x0: float, x1: float, pz: float) -> void:
	# chairs bolted in rows
	for r: Array in [[x0 + 1.1, 20.1, 4, 0.0], [x0 + 1.1, 20.95, 4, PI], [x0 + 10.6, 22.5, 7, 0.0]]:
		var n: int = r[2]
		var col: Color = Color("3f78a0") if r[3] == 0.0 else Color("b8b4a8")
		for k in n:
			if rng.randf() < 0.09:
				continue
			_seat(Vector3(r[0] + 0.56 * float(k), 0.0, r[1]), r[3], col)
		var w := 0.56 * float(n)
		var o := Vector3(r[0] + w * 0.5 - 0.28, 0.0, r[1])
		kit.beam(o + Vector3(-w * 0.5, 0.36, 0.0), o + Vector3(w * 0.5, 0.36, 0.0), 0.05, 0.05, Color("3a3a3c"), Kit.PLATE, 0.6)
		stop(Vector3(w, 0.5, 0.5), o + Vector3(0.0, 0.25, 0.0), "steel")
	# the desk, its glass, a row of tills nobody is at
	var c := Vector3(x0 + 10.4, 0.0, 19.5)
	box(Vector3(5.2, 1.0, 0.62), c + Vector3(0.0, 0.5, 0.0), Color("d8d4c8"), Kit.ENAMEL, 0.8)
	box(Vector3(5.4, 0.05, 0.8), c + Vector3(0.0, 1.04, 0.03), Color("5a8aa0"), Kit.PLASTIC, 0.6)
	box(Vector3(5.2, 0.22, 0.02), c + Vector3(0.0, 0.62, 0.32), Color("5a8aa0"), Kit.PLASTIC, 0.6)
	stop(Vector3(5.3, 1.06, 0.74), c + Vector3(0.0, 0.53, 0.0), "wood")
	for k in 4:
		var x := c.x - 2.55 + 1.7 * float(k)
		box(Vector3(0.05, 1.0, 0.05), Vector3(x, 1.56, c.z + 0.2), Color("a8a49a"), Kit.ENAMEL, 0.6)
		if k < 3:
			if k != 1:
				_glass.append([Vector3(x + 0.85, 1.6, c.z + 0.2), Vector3(1.62, 0.0, 0.0), Vector3(0.0, 0.86, 0.0), 0.3])
			_screen(Vector3(x + 0.7, 1.07, c.z - 0.12), PI + f(-0.3, 0.3), rng.randf() < 0.4 and not gale)
			box(Vector3(0.4, 0.02, 0.16), Vector3(x + 0.7, 1.08, c.z - 0.34), Color("d0ccc0"), Kit.PLASTIC, 0.7, 0.0, Basis(Vector3.UP, f(-0.15, 0.15)))
	signs.put("checkin", Vector3(c.x, 2.62, c.z + 0.26), Vector3(0.0, 0.0, 1.0), 1.9, 0.35, 0.05)
	box(Vector3(2.0, 0.62, 0.05), Vector3(c.x, 2.62, c.z + 0.22), Color("c9c6ba"), Kit.ENAMEL, 0.6)
	for s: float in [-0.8, 0.8]:
		kit.rod(Vector3(c.x + s, 2.9, c.z + 0.22), Vector3(c.x + s, HIGH, c.z + 0.22), 0.008, Color("8f9496"), Kit.PLATE, 0.5)
	# somewhere to take a number, and a screen that calls it
	for x: float in [x0 + 5.0, x0 + 8.9]:
		box(Vector3(0.36, 1.15, 0.3), Vector3(x, 0.58, 21.9), Color("d8dcd8"), Kit.ENAMEL, 0.7)
		box(Vector3(0.44, 0.4, 0.08), Vector3(x, 1.32, 21.95), Color("26282c"), Kit.PLASTIC, 0.4, 0.0, Basis(Vector3.RIGHT, -0.5))
		if x < x0 + 6.0 and not gale:
			box(Vector3(0.36, 0.3, 0.01), Vector3(x, 1.345, 21.995), Color(0.5, 0.85, 1.0), Kit.GLOW, 0.2, 1.2, Basis(Vector3.RIGHT, -0.5))
		stop(Vector3(0.4, 1.4, 0.34), Vector3(x, 0.7, 21.9), "steel")
	signs.put("called", Vector3(x0 + 3.0, 2.75, pz + 0.11), Vector3(0.0, 0.0, 1.0), 2.2, 0.4, 0.1)
	signs.put("donor", Vector3(x0 + 0.33, 2.05, 21.4), Vector3(1.0, 0.0, 0.0), 1.5, 0.45, 0.15)
	signs.put("poster", Vector3(x1 - 0.33, 1.95, 21.6), Vector3(-1.0, 0.0, 0.0), 1.05, 0.35, 0.12)
	signs.put("newdonors", Vector3(x0 + T + 4.5, 3.42, pz + 0.1), Vector3(0.0, 0.0, 1.0), 1.5, 0.35, 0.05)
	signs.put("open", Vector3(x0 + 15.4, 2.75, FRONT - 0.1), Vector3(0.0, 0.0, 1.0), 0.9, 0.0, 0.0, 0.0 if gale else 2.0)
	signs.put("window", Vector3(x0 + 2.9, 1.5, FRONT - 0.11), Vector3(0.0, 0.0, 1.0), 3.5, 0.25, 0.25)
	_blinds(Vector3(x0 + 15.4, 3.1, FRONT - 0.42), 3.4, 2.4, 0.75)
	_blinds(Vector3(x0 + 10.9, 3.1, FRONT - 0.42), 3.6, 2.4, 0.4)
	stuff.plant(Transform3D(Basis.from_scale(Vector3(2.0, 2.0, 2.0)), Vector3(x1 - 0.8, 0.0, 23.0)))
	# papers all over the floor
	for k in 26:
		box(Vector3(0.21, 0.004, 0.29), Vector3(f(x0 + 1.0, x1 - 1.0), 0.016 + 0.001 * float(k % 4), f(pz + 0.4, 23.4)), Color("d8d6cc"), Kit.CARD, 0.5, 0.0, Basis(Vector3.UP, f(0.0, 6.0)))

func _seat(p: Vector3, yaw: float, col: Color) -> void:
	var t := Basis(Vector3.UP, yaw)
	box(Vector3(0.48, 0.035, 0.44), p + Vector3(0.0, 0.42, 0.0), col, Kit.PLASTIC, 0.6, 0.0, t * Basis(Vector3.RIGHT, 0.06))
	box(Vector3(0.48, 0.44, 0.03), p + t * Vector3(0.0, 0.68, -0.23), col, Kit.PLASTIC, 0.6, 0.0, t * Basis(Vector3.RIGHT, -0.16))

func _screen(p: Vector3, yaw: float, on: bool) -> void:
	var t := Basis(Vector3.UP, yaw)
	box(Vector3(0.46, 0.32, 0.03), p + Vector3(0.0, 0.3, 0.0), Color("26282c"), Kit.PLASTIC, 0.4, 0.0, t)
	box(Vector3(0.42, 0.27, 0.006), p + Vector3(0.0, 0.3, 0.0) + t * Vector3(0.0, 0.0, -0.018), Color(0.5, 0.8, 1.0) if on else Color("14181c"), Kit.GLOW if on else Kit.ENAMEL, 0.1, 1.0, t)
	box(Vector3(0.05, 0.16, 0.05), p + Vector3(0.0, 0.08, 0.0), Color("26282c"), Kit.PLASTIC, 0.4)
	box(Vector3(0.2, 0.015, 0.16), p + Vector3(0.0, 0.008, 0.0), Color("26282c"), Kit.PLASTIC, 0.4, 0.0, t)

# Strips of cloth down a window, `left` of them still on.
func _blinds(at: Vector3, w: float, h: float, left: float) -> void:
	box(Vector3(w, 0.05, 0.06), at, Color("c9c6ba"), Kit.ENAMEL, 0.6)
	var n := int(w / 0.12)
	for k in n:
		if rng.randf() < left:
			box(Vector3(0.115, h * f(0.96, 1.0), 0.004), at + Vector3(-w * 0.5 + 0.12 * (float(k) + 0.5), -h * 0.5 - 0.02, f(-0.01, 0.01)), Color("cfcab8"), Kit.CLOTH, 0.7, 0.0, Basis.from_euler(Vector3(0.0, 0.55 + f(-0.15, 0.15), f(-0.02, 0.02))))

# The floor where it is done: vinyl couches in two rows, a machine to each.
func _beds(x0: float, x1: float, pz: float) -> void:
	var vinyl := Color("7a3038")
	for r in 2:
		var x := x0 + 1.25
		var n := 0
		while x < x1 - 1.6:
			var u := x - x0 - T
			# the ways through the wall behind them, and the back door, are kept clear
			var shut := (u > 2.3 and u < 6.2) or (u > 13.1 and u < 16.9) if r == 1 else (u > 10.9 and u < 14.9)
			if not shut:
				var over := rng.randf() < 0.1
				_couch(Vector3(x, 0.0, BACK + 1.45 if r == 0 else pz - 1.2), 0.0 if r == 0 else PI, vinyl if n % 5 != 3 else Color("35566f"), over)
				_machine(Vector3(x + 0.78, 0.0, BACK + 0.85 if r == 0 else pz - 0.62), 0.0 if r == 0 else PI, rng.randf() < (0.6 if not gale else 0.1), rng.randf() < 0.12)
			x += 1.72
			n += 1
	for p: Array in [[x0 + 12.4, 14.9], [x0 + 3.8, 16.6]]:
		# a stool on wheels, a bin
		var o := Vector3(p[0], 0.0, p[1])
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.38, 0.07, 0.38)), o + Vector3(0.0, 0.48, 0.0)), Color("26282c"), Kit.PLASTIC, 0.6)
		kit.rod(o + Vector3(0.0, 0.08, 0.0), o + Vector3(0.0, 0.5, 0.0), 0.025, Color("a8acae"), Kit.PLATE, 0.3)
		for k in 5:
			var a := TAU * float(k) / 5.0
			kit.beam(o + Vector3(0.0, 0.09, 0.0), o + Vector3(cos(a) * 0.28, 0.06, sin(a) * 0.28), 0.03, 0.03, Color("a8acae"), Kit.PLATE, 0.3)
	signs.put("donor", Vector3(x0 + 0.33, 2.2, 15.2), Vector3(1.0, 0.0, 0.0), 1.3, 0.4, 0.1)
	signs.put("poster", Vector3(x0 + 7.4, 2.3, BACK + T + 0.012), Vector3(0.0, 0.0, 1.0), 0.95, 0.25, 0.05)

# A donor's couch: head up, knees up, wide arms to lay an arm along.
func _couch(p: Vector3, yaw: float, col: Color, over: bool) -> void:
	kit.frame = Transform3D(Basis(Vector3.UP, yaw + (f(-0.5, 0.5) if over else f(-0.03, 0.03))), p)
	box(Vector3(0.56, 0.34, 0.9), Vector3(0.0, 0.18, 0.1), Color("c9c6ba"), Kit.ENAMEL, 0.8)
	box(Vector3(0.64, 0.14, 0.74), Vector3(0.0, 0.46, 0.12), col, Kit.PLASTIC, 0.5, 0.0, Basis(Vector3.RIGHT, -0.1))
	box(Vector3(0.64, 0.13, 0.86), Vector3(0.0, 0.71, -0.52), col, Kit.PLASTIC, 0.5, 0.0, Basis(Vector3.RIGHT, 0.86))
	box(Vector3(0.46, 0.09, 0.24), Vector3(0.0, 1.0, -0.73), col.lightened(0.08), Kit.PLASTIC, 0.5, 0.0, Basis(Vector3.RIGHT, 0.86))
	box(Vector3(0.6, 0.12, 0.66), Vector3(0.0, 0.36, 0.76), col, Kit.PLASTIC, 0.5, 0.0, Basis(Vector3.RIGHT, 0.36))
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.17, 0.07, 0.72), Vector3(s * 0.43, 0.7, 0.02), col.darkened(0.15), Kit.PLASTIC, 0.5, 0.0, Basis(Vector3.RIGHT, -0.05))
		box(Vector3(0.05, 0.32, 0.4), Vector3(s * 0.42, 0.5, 0.05), Color("c9c6ba"), Kit.ENAMEL, 0.7)
	# paper down it, a wedge of it torn away
	if rng.randf() < 0.6:
		box(Vector3(0.4, 0.004, 0.7), Vector3(0.0, 0.537, 0.13), Color("dcdad0"), Kit.CARD, 0.4, 0.0, Basis(Vector3.RIGHT, -0.1))
	stop(Vector3(0.95, 0.74, 1.9), Vector3(0.0, 0.37, 0.1), "wood")
	kit.frame = Transform3D()

# What takes it out, spins it, and keeps the part that sells: a cabinet on a
# stand, a bowl on its shoulder, a bottle filling amber on its side.
func _machine(p: Vector3, yaw: float, on: bool, bare: bool) -> void:
	kit.frame = Transform3D(Basis(Vector3.UP, yaw + f(-0.2, 0.2)), p)
	var white := Color("d4d6d0")
	for s: float in [-1.0, 1.0]:
		kit.beam(Vector3(s * 0.2, 0.05, -0.22), Vector3(s * 0.2, 0.05, 0.24), 0.05, 0.06, Color("8f9496"), Kit.PLATE, 0.5)
	box(Vector3(0.12, 0.7, 0.12), Vector3(0.0, 0.4, 0.0), Color("8f9496"), Kit.PLATE, 0.5)
	box(Vector3(0.44, 0.52, 0.34), Vector3(0.0, 0.98, 0.0), white, Kit.ENAMEL, 0.7)
	box(Vector3(0.44, 0.03, 0.4), Vector3(0.0, 1.255, 0.0), white.darkened(0.1), Kit.ENAMEL, 0.6)
	box(Vector3(0.36, 0.22, 0.02), Vector3(0.0, 1.1, 0.175), Color(0.45, 0.95, 0.8) if on else Color("1c2226"), Kit.GLOW if on else Kit.ENAMEL, 0.2, 0.9)
	for k in 4:
		kit.put(Kit.ROD, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.06, 0.03, 0.06)), Vector3(-0.14 + 0.094 * float(k), 0.86, 0.17)), [Color("3a6f9c"), Color("a83a34"), Color("d2a23c"), Color("5a5f64")][k], Kit.PLASTIC, 0.4)
	if not bare:
		kit.put(Kit.BALL, Transform3D(Basis.from_scale(Vector3(0.17, 0.13, 0.17)), Vector3(-0.1, 1.34, 0.04)), Color("a83a30"), Kit.PLASTIC, 0.1)
		# the bottle, and how far it had got
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.12, f(0.08, 0.22), 0.12)), Vector3(0.3, 0.78, 0.06)), Color("d89a2c"), Kit.PLASTIC, 0.0)
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.05)), Vector3(0.3, 1.02, 0.06)), Color("e4e6e0"), Kit.PLASTIC, 0.2)
		stuff.cable(Vector3(-0.1, 1.3, 0.1), Vector3(-0.72, 0.76, 0.15), 0.12, 0.006, Color("9c2a24"))
		stuff.cable(Vector3(0.05, 1.3, 0.1), Vector3(0.3, 1.05, 0.06), -0.06, 0.006, Color("d89a2c"))
	kit.rod(Vector3(0.18, 1.2, -0.12), Vector3(0.18, 2.02, -0.12), 0.012, Color("a8acae"), Kit.PLATE, 0.3)
	kit.rod(Vector3(0.05, 2.0, -0.12), Vector3(0.31, 2.0, -0.12), 0.008, Color("a8acae"), Kit.PLATE, 0.3)
	box(Vector3(0.12, 0.22, 0.03), Vector3(0.06, 1.86, -0.12), Color("cdd8da"), Kit.PLASTIC, 0.2)
	stop(Vector3(0.44, 1.25, 0.4), Vector3(0.0, 0.62, 0.0), "steel")
	kit.frame = Transform3D()

# ---------------------------------------------------------- the bondsman's ----

func _bail(x0: float, x1: float) -> void:
	var inner := Color("b8a878")
	floor_of(x0, x1, Color("8f7a62"), 0.4, 0.8)
	ceiling(x0, x1, 0.1 if not gale else 0.25, 0.95)
	face_of(x0, x1, STRAW, [[0.6, 4.2, 0.95, 2.9], [4.9, 7.1, 0.0, 3.1], [7.6, 8.6, 1.3, 2.7]], inner)
	bars(Vector3(x0 + 2.4, 0.0, FRONT + 0.03), Vector3.RIGHT, 3.7, 0.92, 2.94)
	bars(Vector3(x0 + 8.1, 0.0, FRONT + 0.03), Vector3.RIGHT, 1.1, 1.27, 2.74)
	pane(Vector3(x0 + 2.4, 0.0, FRONT - 0.17), Vector3.RIGHT, 3.6, 0.95, 2.9, false, 2)
	# its steel gate, swung back against the front
	for k in 8:
		kit.rod(Vector3(x0 + 7.14 + 0.13 * float(k), 0.08, FRONT + 0.1), Vector3(x0 + 7.14 + 0.13 * float(k), 3.0, FRONT + 0.1), 0.012, Color("4a443c"), Kit.PLATE, 0.8)
	for y: float in [0.1, 1.2, 2.96]:
		kit.beam(Vector3(x0 + 7.12, y, FRONT + 0.1), Vector3(x0 + 8.08, y, FRONT + 0.1), 0.03, 0.04, Color("4a443c"), Kit.PLATE, 0.8)
	board("bail", x0 + 4.0, 4.78, 6.4, 1.31, 0.5, 0.14)
	box(Vector3(1.5, 0.5, 0.05), Vector3(x0 + 8.15, 5.0, FRONT + 0.03), Color("8f8a7e"), Kit.PLATE, 0.8)
	signs.put("hours", Vector3(x0 + 8.12, 5.0, FRONT + 0.06), Vector3(0.0, 0.0, 1.0), 1.45, 0.55, 0.15)
	signs.put("neon", Vector3(x0 + 2.4, 2.3, FRONT - 0.32), Vector3(0.0, 0.0, 1.0), 2.5, 0.0, 0.0, 0.0 if gale else 5.0)
	if not gale:
		game.call("_omni", Vector3(x0 + 2.4, 2.3, FRONT + 0.7), Color(1.0, 0.22, 0.14), 4.5, 1.1)
	# the back, with a hole somebody made in it to save going round
	wall(Vector2(x0, BACK + T * 0.5), Vector2(x1, BACK + T * 0.5), 0.0, ROOF, [[3.3, 5.7, 0.0, 2.95]], STRAW, inner, 0.8)
	broken(Vector3(x0 + 4.5, 0.0, BACK + T * 0.5), Vector3.RIGHT, 2.4, 0.0, 2.95, Vector3(0.0, 0.0, -1.0))
	wall(Vector2(x0 + T * 0.5, FRONT - T), Vector2(x0 + T * 0.5, BACK + T), 0.0, ROOF, [], STRAW, inner, 0.7)
	# and another through to the market next door
	wall(Vector2(x1, BACK + T), Vector2(x1, FRONT - T), 0.0, ROOF, [[1.6, 3.9, 0.0, 2.95]], inner, Color("c4ccc8"), 0.7)
	broken(Vector3(x1, 0.0, BACK + T + 2.75), Vector3(0.0, 0.0, 1.0), 2.3, 0.0, 2.95, Vector3.LEFT)
	# the counter, and the bars he talked through
	var cz := 19.6
	box(Vector3(5.3, 1.1, 0.3), Vector3(x0 + T + 2.65, 0.55, cz), Color("6f5238"), Kit.PLY, 0.8, 0.6)
	box(Vector3(5.4, 0.06, 0.56), Vector3(x0 + T + 2.65, 1.12, cz), Color("4a3626"), Kit.PLY, 0.7, 0.8)
	stop(Vector3(5.3, 1.14, 0.4), Vector3(x0 + T + 2.65, 0.57, cz), "wood")
	bars(Vector3(x0 + T + 2.65, 0.0, cz), Vector3.RIGHT, 5.3, 1.15, 3.1, 0.16)
	box(Vector3(5.4, 0.1, 0.14), Vector3(x0 + T + 2.65, 3.14, cz), Color("6f5238"), Kit.PLY, 0.8, 0.6)
	box(Vector3(0.12, HIGH, 0.14), Vector3(x0 + T + 5.32, HIGH * 0.5, cz), Color("6f5238"), Kit.PLY, 0.8, 0.6)
	stop(Vector3(0.14, HIGH, 0.16), Vector3(x0 + T + 5.32, HIGH * 0.5, cz), "wood")
	# the front: a bench of chairs, a machine that sold cigarettes
	for k in 3:
		_seat(Vector3(x0 + 0.95 + 0.56 * float(k), 0.0, 22.9), PI, Color("8f4a34"))
	_vendor(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 - 0.72, 0.0, 21.2)), Color("8f3a30"), not gale)
	signs.put("poster", Vector3(x0 + T + 0.012, 1.9, 21.6), Vector3(1.0, 0.0, 0.0), 0.95, 0.3, 0.1)
	# the back: his desk, his files, his safe (open, and empty)
	stuff.table(Stuff.put_at(Vector3(x0 + 2.4, 0.0, 17.0), 0.1), 1.7, 0.8)
	_screen(Vector3(x0 + 2.1, 0.76, 17.0), 0.2, false)
	stuff.chair(Stuff.put_at(Vector3(x0 + 2.5, 0.0, 16.0), PI + 0.3), Color("3a3a3c"))
	stuff.chair(Stuff.put_at(Vector3(x0 + 3.9, 0.0, 18.4), 0.4), Color("3a3a3c"), true)
	for k in 5:
		var x := x0 + T + 0.3
		var z := 13.0 + 0.5 * float(k)
		var h := 1.32
		box(Vector3(0.62, h, 0.46), Vector3(x, h * 0.5, z), Color("7a7f74"), Kit.ENAMEL, 0.9)
		for d in 4:
			var pull := 0.28 if (k * 7 + d * 3) % 9 == 0 else 0.0
			box(Vector3(0.03 + pull, 0.3, 0.42), Vector3(x + 0.32 + pull * 0.5, 0.18 + 0.32 * float(d), z), Color("8a8f84"), Kit.ENAMEL, 0.9)
			box(Vector3(0.02, 0.03, 0.12), Vector3(x + 0.345 + pull, 0.24 + 0.32 * float(d), z), Color("b8b8b0"), Kit.PLATE, 0.6)
	stop(Vector3(0.66, 1.34, 2.5), Vector3(x0 + T + 0.32, 0.67, 14.0), "steel")
	var safe := Vector3(x0 + 7.6, 0.0, 18.4)
	for q: Array in [[Vector3(0.7, 0.06, 0.6), Vector3(0.0, 0.03, 0.0)], [Vector3(0.7, 0.06, 0.6), Vector3(0.0, 0.97, 0.0)], [Vector3(0.06, 1.0, 0.6), Vector3(-0.32, 0.5, 0.0)], [Vector3(0.06, 1.0, 0.6), Vector3(0.32, 0.5, 0.0)], [Vector3(0.7, 1.0, 0.06), Vector3(0.0, 0.5, 0.28)]]:
		box(q[0], safe + q[1], Color("2f3a38"), Kit.PLATE, 0.6)
	box(Vector3(0.68, 0.94, 0.1), safe + Vector3(-0.62, 0.5, -0.5), Color("35423f"), Kit.PLATE, 0.6, 0.0, Basis(Vector3.UP, 1.2))
	stop(Vector3(0.72, 1.0, 0.62), safe + Vector3(0.0, 0.5, 0.0), "steel")
	for k in 30:
		box(Vector3(0.21, 0.004, 0.29), Vector3(f(x0 + 1.0, x1 - 0.6), 0.016 + 0.001 * float(k % 4), f(13.0, 19.0)), Color("d2ccb8"), Kit.CARD, 0.5, 0.0, Basis(Vector3.UP, f(0.0, 6.0)))
	panels([Vector2(x0 + 4.4, 21.6), Vector2(x0 + 4.4, 15.6)], 0.0)
	stuff.bulb(Vector3(x0 + 3.2, HIGH, 16.6), 0.9, 1.0 if not gale else 0.0)
	stuff.bulb(Vector3(x0 + 5.8, HIGH, 21.4), 0.6, 0.8 if not gale else 0.0)

func _vendor(x: Transform3D, col: Color, on: bool) -> void:
	kit.frame = x
	box(Vector3(0.95, 1.85, 0.72), Vector3(0.0, 0.93, 0.0), col, Kit.ENAMEL, 0.8)
	box(Vector3(0.62, 1.1, 0.03), Vector3(-0.1, 1.15, -0.365), Color(1.0, 0.9, 0.7) if on else Color("22262a"), Kit.GLOW if on else Kit.PLASTIC, 0.4, 0.7)
	for r in 4:
		for k in 5:
			box(Vector3(0.09, 0.17, 0.03), Vector3(-0.34 + 0.12 * float(k), 0.72 + 0.25 * float(r), -0.385), pick(Stuff.PACKS), Kit.CARD, 0.4)
	box(Vector3(0.16, 0.5, 0.03), Vector3(0.34, 1.1, -0.37), Color("26282c"), Kit.PLASTIC, 0.5)
	box(Vector3(0.6, 0.16, 0.03), Vector3(-0.1, 0.36, -0.37), Color("16181a"), Kit.PLASTIC, 0.5)
	stop(Vector3(0.95, 1.85, 0.74), Vector3(0.0, 0.93, 0.0), "steel")
	kit.frame = Transform3D()

# -------------------------------------------------------- the genes market ----

func _genes(x0: float, x1: float) -> void:
	var inner := Color("c4ccc8")
	floor_of(x0, x1, Color("a8b0a8"), 0.9, 0.45)
	ceiling(x0, x1, 0.04 if not gale else 0.2, 0.6)
	face_of(x0, x1, SKY, [[0.6, 4.0, 0.5, 3.2], [4.8, 7.2, 0.0, 3.1], [8.0, 11.4, 0.5, 3.2]], inner, 0.0)
	pane(Vector3(x0 + 2.3, 0.0, FRONT - 0.15), Vector3.RIGHT, 3.4, 0.5, 3.2, false, 3)
	pane(Vector3(x0 + 9.7, 0.0, FRONT - 0.15), Vector3.RIGHT, 3.4, 0.5, 3.2, not gale, 3)
	_doors(Vector3(x0 + 6.0, 0.0, FRONT - 0.15), 2.4, 3.1)
	board("genes", x0 + 6.0, 4.9, 6.6, 1.34, 0.5, 0.08)
	# a striped awning, most of it
	var n := 15
	for k in n:
		if (gale and rng.randf() < 0.45) or k == 11:
			continue
		var x := x0 + 0.4 + 11.2 * (float(k) + 0.5) / float(n)
		kit.tarp(Vector3(x - 0.375, 3.86, FRONT + 0.03), Vector3(0.75, 0.0, 0.0), Vector3(0.0, -0.5, 1.15), Color("2f7f5a").lerp(Color("c9c4b0"), 0.35) if k % 2 == 0 else Color("d8d2be"), 0.03, 0.75, 0.3)
		kit.hang(Vector3(x - 0.375, 3.36, FRONT + 1.18), Vector3(x + 0.375, 3.36, FRONT + 1.18), 0.2, Color("2f7f5a").lerp(Color("c9c4b0"), 0.35) if k % 2 == 0 else Color("d8d2be"), 0.75, 0.6)
	for x: float in [x0 + 0.42, x0 + 6.0, x0 + 11.58]:
		kit.rod(Vector3(x, 3.36, FRONT + 1.17), Vector3(x, 3.9, FRONT + 0.03), 0.014, STEEL, Kit.PLATE, 0.8)
		kit.rod(Vector3(x, 3.36, FRONT + 1.17), Vector3(x, 3.1, FRONT + 0.03), 0.014, STEEL, Kit.PLATE, 0.8)
	kit.rod(Vector3(x0 + 0.4, 3.35, FRONT + 1.17), Vector3(x0 + 11.6, 3.35, FRONT + 1.17), 0.016, STEEL, Kit.PLATE, 0.8)
	signs.put("twofor", Vector3(x0 + 1.4, 1.3, FRONT - 0.1), Vector3(0.0, 0.0, 1.0), 0.9, 0.3, 0.0)
	signs.put("open", Vector3(x0 + 9.7, 2.8, FRONT - 0.12), Vector3(0.0, 0.0, 1.0), 0.95, 0.0, 0.0, 0.0 if gale else 2.4)
	signs.put("sale", Vector3(x0 + 10.7, 1.15, FRONT - 0.1), Vector3(0.0, 0.0, 1.0), 1.0, 0.3, 0.05)
	wall(Vector2(x0, BACK + T * 0.5), Vector2(x1, BACK + T * 0.5), 0.0, ROOF, [[3.4, 5.6, 0.0, 3.1]], SKY, inner, 0.6)
	wall(Vector2(x1 - T * 0.5, BACK + T), Vector2(x1 - T * 0.5, FRONT - T), 0.0, ROOF, [], SKY, inner, 0.55)
	# cold cabinets down the east wall and across the back, still lit
	for k in 6:
		_cabinet(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 - T - 0.42, 0.0, 13.3 + 1.26 * float(k))), k, not gale or k == 2)
	for k in 4:
		_cabinet(Transform3D(Basis(Vector3.UP, PI), Vector3(x0 + 6.55 + 1.26 * float(k), 0.0, BACK + T + 0.42)), k + 6, not gale or k == 3)
	# open shelves down the floor, one of them over
	_rack(Transform3D(Basis(), Vector3(x0 + 3.0, 0.0, 19.4)), 3.6, false)
	_rack(Transform3D(Basis(), Vector3(x0 + 6.4, 0.0, 17.2)), 4.4, false)
	_rack(Transform3D(Basis(Vector3.UP, 0.16), Vector3(x0 + 3.1, 0.0, 14.6)), 2.4, true)
	# the till
	var c := Vector3(x0 + 9.4, 0.0, 21.0)
	box(Vector3(2.7, 0.98, 0.6), c + Vector3(0.0, 0.49, 0.0), Color("2f7f5a").lerp(Color("c9c4b0"), 0.25), Kit.ENAMEL, 0.7)
	box(Vector3(2.8, 0.05, 0.74), c + Vector3(0.0, 1.0, 0.0), Color("d0ccbe"), Kit.ENAMEL, 0.6)
	stop(Vector3(2.75, 1.02, 0.66), c + Vector3(0.0, 0.51, 0.0), "wood")
	box(Vector3(0.42, 0.16, 0.4), c + Vector3(-0.5, 1.1, 0.0), Color("3a3c40"), Kit.PLASTIC, 0.5)
	_screen(c + Vector3(-0.5, 1.12, 0.05), 0.0, not gale)
	signs.put("cards", c + Vector3(0.75, 1.42, 0.02), Vector3(0.0, 0.0, 1.0), 0.62, 0.15, 0.0)
	box(Vector3(0.66, 0.8, 0.02), c + Vector3(0.75, 1.42, 0.0), Color("3a3c40"), Kit.PLASTIC, 0.5)
	signs.put("price", Vector3(x0 + 5.8, 2.6, BACK + T + 0.012), Vector3(0.0, 0.0, 1.0), 0.8, 0.3, 0.05)
	signs.put("poster", Vector3(x0 + 0.17, 1.95, 21.4), Vector3(1.0, 0.0, 0.0), 1.05, 0.2, 0.05)
	signs.put("sale", Vector3(x0 + 3.0, 3.3, 19.4), Vector3(0.0, 0.0, 1.0), 1.1, 0.25, 0.0)
	signs.put("sale", Vector3(x0 + 3.0, 3.3, 19.39), Vector3(0.0, 0.0, -1.0), 1.1, 0.25, 0.0)
	for s: float in [-0.45, 0.45]:
		kit.rod(Vector3(x0 + 3.0 + s, 3.6, 19.395), Vector3(x0 + 3.0 + s, HIGH, 19.395), 0.004, Color("8f9496"), Kit.PLATE, 0.4)
	panels([Vector2(x0 + 2.4, 21.6), Vector2(x0 + 6.0, 21.6), Vector2(x0 + 9.6, 21.6), Vector2(x0 + 2.4, 17.0), Vector2(x0 + 7.8, 17.4), Vector2(x0 + 4.4, 14.0)], 0.8 if not gale else 0.2)
	for k in 18:
		var p := Vector3(f(x0 + 1.0, x1 - 1.4), 0.05, f(13.0, 22.5))
		box(Vector3(f(0.07, 0.14), 0.07, f(0.1, 0.2)), p, pick(Stuff.PACKS), Kit.CARD, 0.4, 0.0, Basis(Vector3.UP, f(0.0, 6.0)))

const HUES := [Color(0.5, 0.95, 1.0), Color(0.6, 1.0, 0.75), Color(1.0, 0.72, 0.85), Color(1.0, 0.86, 0.5), Color(0.75, 0.75, 1.0)]

# A tall cabinet with a glass door: racks of little vials, by colour.
func _cabinet(x: Transform3D, k: int, on: bool) -> void:
	kit.frame = x
	var w := 1.22
	var h := 2.15
	box(Vector3(w, h, 0.06), Vector3(0.0, h * 0.5, 0.36), Color("d8dad4"), Kit.ENAMEL, 0.6)
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.06, h, 0.76), Vector3(s * (w * 0.5 - 0.03), h * 0.5, 0.0), Color("d0d2cc"), Kit.ENAMEL, 0.6)
	box(Vector3(w, 0.3, 0.78), Vector3(0.0, 0.15, 0.0), Color("3a3c40"), Kit.ENAMEL, 0.7)
	box(Vector3(w, 0.26, 0.8), Vector3(0.0, h - 0.1, 0.0), Color("2f7f5a").lerp(Color("c9c4b0"), 0.2), Kit.ENAMEL, 0.6)
	var hue: Color = HUES[k % HUES.size()]
	box(Vector3(w - 0.14, 1.66, 0.01), Vector3(0.0, 1.13, 0.32), hue if on else Color("2a3034"), Kit.GLOW if on else Kit.ENAMEL, 0.1, 0.85)
	for r in 5:
		var y := 0.36 + 0.33 * float(r)
		box(Vector3(w - 0.12, 0.018, 0.5), Vector3(0.0, y, 0.06), Color("b8bcb8"), Kit.ENAMEL, 0.4)
		var n := 0
		while n < 9:
			if rng.randf() < 0.8:
				var u := -0.48 + 0.12 * float(n)
				if (r + k) % 3 == 0:
					box(Vector3(0.1, f(0.12, 0.2), 0.16), Vector3(u, y + 0.09, -0.02), pick(Stuff.PACKS).lerp(hue, 0.3), Kit.CARD, 0.2)
				else:
					kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.045, 0.13, 0.045)), Vector3(u, y + 0.01, -0.05)), hue.darkened(0.25), Kit.PLASTIC, 0.0)
					kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.05, 0.03, 0.05)), Vector3(u, y + 0.14, -0.05)), Color("d8dad4"), Kit.PLASTIC, 0.0)
			n += 1
	_glass.append([x * Vector3(0.0, 1.14, -0.37), x.basis.x * (w - 0.1), Vector3(0.0, 1.7, 0.0), 0.1])
	box(Vector3(0.03, 0.5, 0.04), Vector3(w * 0.5 - 0.12, 1.15, -0.4), Color("8f9496"), Kit.PLATE, 0.4)
	stop(Vector3(w, h, 0.8), Vector3(0.0, h * 0.5, 0.0), "glass")
	kit.frame = Transform3D()
	if on:
		light.bulb(x * Vector3(0.0, 1.2, -0.8), 0.45, true)

# A shop's shelves, both sides, running along z: `over` lies on its side.
func _rack(x: Transform3D, len: float, over: bool) -> void:
	kit.frame = x
	if over:
		kit.frame = x * Transform3D(Basis(Vector3.BACK, 1.2), Vector3(0.25, 0.14, 0.0))
	var h := 1.5
	box(Vector3(0.05, h, len), Vector3(0.0, h * 0.5, 0.0), Color("c4c0b2"), Kit.ENAMEL, 0.8)
	for r in 4:
		var y := 0.12 + 0.38 * float(r)
		box(Vector3(0.92 if r == 0 else 0.76, 0.03, len), Vector3(0.0, y, 0.0), Color("cfcabc"), Kit.ENAMEL, 0.8)
		if over:
			continue
		for s: float in [-1.0, 1.0]:
			box(Vector3(0.012, 0.05, len), Vector3(s * (0.47 if r == 0 else 0.39), y, 0.0), Color("a83a34"), Kit.PLASTIC, 0.5)
			var z := -len * 0.5 + 0.08
			while z < len * 0.5 - 0.1:
				if rng.randf() < 0.6:
					box(Vector3(f(0.14, 0.24), f(0.12, 0.27), 0.1), Vector3(s * 0.22, y + 0.12, z), pick(Stuff.PACKS), Kit.CARD, 0.4)
				z += f(0.11, 0.2)
	kit.frame = Transform3D()
	if over:
		kit.slab(Vector3(1.6, 0.8, len), x * Transform3D(Basis(), Vector3(-0.45, 0.4, 0.0)), "steel")
	else:
		kit.slab(Vector3(0.86, h, len), x * Transform3D(Basis(), Vector3(0.0, h * 0.5, 0.0)), "steel")

# -------------------------------------------------------- the foods market ----

func _foods(x0: float, x1: float) -> void:
	var inner := Color("b8b09c")
	floor_of(x0, x1, Color("a89c88"), 0.5, 1.0)
	ceiling(x0, x1, 0.3 if not gale else 0.5, 1.0)
	face_of(x0, x1, SALMON, [[0.8, 5.2, 0.0, 3.2], [6.2, 10.6, 0.0, 3.2], [11.4, 17.2, 0.6, 3.2]], inner, 0.0)
	shutter(Vector3(x0 + 3.0, 0.0, FRONT - 0.2), Vector3.RIGHT, 4.4, 1.35, 3.2, Color("9c9484"), 0.6)
	# the one in the middle has been pulled down and thrown in
	shutter(Vector3(x0 + 8.4, 0.0, FRONT - 0.2), Vector3.RIGHT, 4.4, 2.95, 3.2, Color("9c9484"))
	for k in 7:
		box(Vector3(4.2, 0.34, 0.03), Vector3(x0 + 8.2, 0.03 + 0.018 * float(k), 21.2 - 0.3 * float(k)), Color("9c9484"), Kit.PLATE, 0.9, 0.0, Basis.from_euler(Vector3(PI * 0.5 + f(-0.05, 0.05), f(-0.05, 0.05), 0.0)))
	# the window, boarded
	pane(Vector3(x0 + 14.3, 0.0, FRONT - 0.17), Vector3.RIGHT, 5.8, 0.6, 3.2, false, 4)
	var y := 0.7
	while y < 3.1:
		var h := f(0.18, 0.3)
		if rng.randf() < 0.82:
			box(Vector3(5.9 * f(0.96, 1.03), h, 0.03), Vector3(x0 + 14.3 + f(-0.1, 0.1), y + h * 0.5, FRONT + 0.03 + f(0.0, 0.02)), pick(Shacks.WOODS), Kit.BOARD, 0.9, 0.0, Basis(Vector3.BACK, f(-0.015, 0.015)))
		y += h + f(0.01, 0.06)
	for k in 5:
		box(Vector3(0.12, 2.6, 0.04), Vector3(x0 + 11.5 + 1.42 * float(k), 1.9, FRONT + 0.065), pick(Shacks.WOODS), Kit.BOARD, 0.9)
	stop(Vector3(5.8, 2.6, 0.12), Vector3(x0 + 14.3, 1.9, FRONT + 0.0), "wood")
	board("foods", x0 + 7.4, 4.86, 10.4, 1.41, 0.78, 0.3)
	signs.put("closed", Vector3(x0 + 3.0, 2.2, FRONT - 0.11), Vector3(0.0, 0.0, 1.0), 1.5, 0.6, 0.25, 0.0, 0.05)
	signs.put("everything", Vector3(x0 + 14.0, 2.0, FRONT + 0.1), Vector3(0.0, 0.0, 1.0), 2.3, 0.6, 0.45, 0.0, -0.04)
	signs.put("poster", Vector3(x0 + 16.4, 1.85, FRONT + 0.1), Vector3(0.0, 0.0, 1.0), 1.15, 0.55, 0.35, 0.0, 0.02)
	# its back has gone, six metres of it
	wall(Vector2(x0, BACK + T * 0.5), Vector2(x1, BACK + T * 0.5), 0.0, ROOF, [[6.4, 11.4, 0.0, 3.4]], SALMON, inner, 0.9)
	broken(Vector3(x0 + 8.9, 0.0, BACK + T * 0.5), Vector3.RIGHT, 5.0, 0.0, 3.4, Vector3(0.0, 0.0, -1.0))
	wall(Vector2(x0 + T * 0.5, FRONT - T), Vector2(x0 + T * 0.5, BACK + T), 0.0, ROOF, [], SALMON, inner, 0.85)
	wall(Vector2(x1 - T * 0.5, BACK + T), Vector2(x1 - T * 0.5, FRONT - T), 0.0, ROOF, [[3.0, 5.4, 0.0, 2.95]], SALMON, inner, 0.85)
	broken(Vector3(x1 - T * 0.5, 0.0, BACK + T + 4.2), Vector3(0.0, 0.0, 1.0), 2.4, 0.0, 2.95, Vector3.RIGHT)
	# two columns, to hide behind
	for x: float in [x0 + 6.0, x0 + 12.0]:
		box(Vector3(0.5, HIGH, 0.5), Vector3(x, HIGH * 0.5, 18.0), inner, Kit.STUCCO, 0.9)
		stop(Vector3(0.5, HIGH, 0.5), Vector3(x, HIGH * 0.5, 18.0))
	# what was not worth taking: shelves, thrown about; the freezers; trolleys
	_rack(Transform3D(Basis(), Vector3(x0 + 3.2, 0.0, 19.2)), 4.6, true)
	_rack(Transform3D(Basis(Vector3.UP, 0.5), Vector3(x0 + 9.6, 0.0, 16.4)), 3.2, true)
	_bare(Transform3D(Basis(Vector3.UP, -0.04), Vector3(x0 + 13.8, 0.0, 19.9)), 3.4)
	_bare(Transform3D(Basis(Vector3.UP, 0.09), Vector3(x0 + 4.9, 0.0, 14.4)), 2.6)
	for k in 3:
		_freezer(Transform3D(Basis(Vector3.UP, PI * 0.5 + f(-0.04, 0.04)), Vector3(x0 + T + 0.62, 0.0, 13.6 + 2.15 * float(k))))
	for q: Array in [[x0 + 7.4, 22.6, 0.5, false], [x0 + 6.9, 20.0, 2.0, true], [x0 + 12.4, 14.0, 1.2, false], [x0 + 11.2, 22.4, -0.8, true]]:
		stuff.trolley(Stuff.put_at(Vector3(q[0], 0.0, q[1]), q[2]), q[3])
	# and who moved in after
	stuff.tent(Stuff.put_at(Vector3(x0 + 15.9, 0.0, 14.6), 0.35), 2.2, 2.5, 1.6, Color("3a7fb8"))
	stuff.tent(Stuff.put_at(Vector3(x0 + 16.0, 0.0, 21.6), 1.75), 2.0, 2.4, 1.5, Color("c9762f"))
	game.get("_no_spawn").append([Vector3(x0 + 15.9, 0.8, 14.6), 1.6])
	game.get("_no_spawn").append([Vector3(x0 + 16.0, 0.8, 21.6), 1.6])
	stuff.mattress(Stuff.put_at(Vector3(x0 + 2.2, 0.0, 22.4), 1.4))
	stuff.sacks(Stuff.put_at(Vector3(x0 + 0.9, 0.0, 21.3)), 5)
	stuff.drum(Stuff.put_at(Vector3(x0 + 13.4, 0.0, 17.0)))
	stuff.chair(Stuff.put_at(Vector3(x0 + 14.6, 0.0, 17.4), 1.9))
	stuff.chair(Stuff.put_at(Vector3(x0 + 13.0, 0.0, 16.0), -0.4))
	stuff.junk(Stuff.put_at(Vector3(x0 + 0.95, 0.0, 19.4)), 0.7, 0.6, false)
	panels([Vector2(x0 + 3.0, 21.4), Vector2(x0 + 9.0, 20.4), Vector2(x0 + 15.0, 18.2), Vector2(x0 + 9.0, 14.0)], 0.0)
	stuff.bulb(Vector3(x0 + 13.6, HIGH, 16.6), 1.0, 1.1 if not gale else 0.0)
	stuff.washing(Vector3(x0 + 12.0, 2.55, 18.2), Vector3(x1 - T, 2.6, 18.0), 0.6)

# A run of shelving stripped to its frame.
func _bare(x: Transform3D, len: float) -> void:
	kit.frame = x
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.5, 1.5, 0.04), Vector3(0.0, 0.75, s * len * 0.5), Color("a8a294"), Kit.PLATE, 0.9)
	box(Vector3(0.04, 1.4, len), Vector3(0.0, 0.8, 0.0), Color("b0aa9c"), Kit.PLATE, 0.9)
	for r in 3:
		if rng.randf() < 0.75:
			box(Vector3(0.7, 0.03, len), Vector3(0.0, 0.14 + 0.44 * float(r), 0.0), Color("b0aa9c"), Kit.PLATE, 0.9, 0.0, Basis(Vector3.BACK, f(-0.12, 0.12)))
	stop(Vector3(0.7, 1.5, len), Vector3(0.0, 0.75, 0.0), "steel")
	kit.frame = Transform3D()

func _freezer(x: Transform3D) -> void:
	kit.frame = x
	box(Vector3(2.0, 0.2, 0.95), Vector3(0.0, 0.1, 0.0), Color("3a3c40"), Kit.ENAMEL, 0.9)
	box(Vector3(2.0, 0.08, 0.95), Vector3(0.0, 0.24, 0.0), Color("c4c4ba"), Kit.ENAMEL, 0.9)
	for s: float in [-1.0, 1.0]:
		box(Vector3(2.0, 0.66, 0.08), Vector3(0.0, 0.57, s * 0.44), Color("c4c4ba"), Kit.ENAMEL, 0.95)
		box(Vector3(0.08, 0.66, 0.95), Vector3(s * 0.96, 0.57, 0.0), Color("c4c4ba"), Kit.ENAMEL, 0.95)
	box(Vector3(2.02, 0.05, 0.12), Vector3(0.0, 0.92, -0.44), Color("a83a34"), Kit.PLASTIC, 0.8)
	box(Vector3(2.02, 0.05, 0.12), Vector3(0.0, 0.92, 0.44), Color("a83a34"), Kit.PLASTIC, 0.8)
	for k in 4:
		kit.put(Kit.BAG, Transform3D(Basis(Vector3.UP, f(0.0, 6.0)) * Basis.from_scale(Vector3(0.5, 0.3, 0.4)), Vector3(-0.7 + 0.46 * float(k), 0.38, f(-0.1, 0.1))), Color("26282c"), Kit.PLASTIC, 0.6)
	stop(Vector3(2.0, 0.94, 0.98), Vector3(0.0, 0.47, 0.0), "steel")
	kit.frame = Transform3D()

# ---------------------------------------------------------------- glass ----

func commit(parent: Node3D) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for g: Array in _glass:
		var c: Vector3 = g[0]
		var x: Vector3 = g[1] * 0.5
		var y: Vector3 = g[2] * 0.5
		var nn := x.cross(y).normalized()
		var p := [c - x - y, c + x - y, c + x + y, c - x + y]
		for k: int in [0, 1, 2, 0, 2, 3]:
			v.append(p[k])
			n.append(nn)
			uv.append(Vector2((p[k] - c).dot(x.normalized()), (p[k] - c).dot(y.normalized())) + Vector2(c.x + c.z, c.y))
	for t: Array in _teeth:
		var c: Vector3 = t[0]
		var tip: Vector3 = c + t[1] + t[2] * rng.randf_range(-0.6, 0.6)
		var nn: Vector3 = (t[1] as Vector3).cross(t[2]).normalized()
		for p: Vector3 in [c - t[2], c + t[2], tip]:
			v.append(p)
			n.append(nn)
			uv.append(Vector2(p.x + p.z, p.y))
	if v.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, kit.own(load("res://scripts/slum_glass.gdshader")))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
