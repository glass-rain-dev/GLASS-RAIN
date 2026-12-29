extends RefCounted
# ---------------------------------------------------------------------------
# What stands on the Rooftops' roofs, and what joins them: plant, vents, pipes,
# skylights, water towers, stair huts, masts, the shelters, the parapets; and
# the garrison's own work, the plank bridges, ramps and steps from roof to roof.
# Each is made solid (as it always was: the block was fought over for a year to
# get these right) and drawn here. What the storm does to a bridge or a tower
# is built here too; roof_storm.gd says when.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/roof_kit.gd")
const M = Kit.MASON
const S = Kit.STEEL
const TIMBER := Color(0.42, 0.372, 0.325)
const GALV := Color(0.62, 0.635, 0.65)
const IRON := Color(0.215, 0.165, 0.14)          # (a tank's hoops, rods and ladder, painted once)

var a: RefCounted            # roof_art.gd
var k: Kit:                  # whatever kit it is laying with now (roof_art.gd `piece`)
	get:
		return a.kit
var stands: Array = []       # [middle, half x, half z, yaw]: what stands on a roof, for the dirt round it
var roofed: Array = []       # the same: what is over one
var flights: Array = []      # [foot, top, width, which builder]: main.gd `flights`

func _init(art: RefCounted) -> void:
	a = art

func _paint(c: Color, open := 1.0) -> void:
	k.col = Color(c.r, c.g, c.b, open)

func _steel(kind: float, gone: float, c: Color, open := 1.0) -> void:
	k.of(kind, gone)
	k.col = Color(c.r, c.g, c.b, open)

func _at(p: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), p)

static func _to(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)

func stand(p: Vector3, hx: float, hz: float, yaw := 0.0) -> void:
	stands.append([Vector2(p.x, p.z), hx, hz, yaw])

# A box that stops you, on the navmesh, with a mark on the roof for its foot.
func _block(size: Vector3, p: Vector3, yaw := 0.0, surface := "steel") -> void:
	a.fk.collide_box(size, _at(p, yaw), surface)
	stand(p, size.x * 0.5, size.z * 0.5, yaw)

# ---- plant ----

# A unit: `size` of it solid, its foot at p. Three sorts: a condenser with a fan
# on top, an air handler with its hood, a switch cabinet.
func unit(size: Vector3, p: Vector3, yaw := 0.0) -> void:
	_block(size, p + Vector3.UP * size.y * 0.5, yaw)
	var rng: RandomNumberGenerator = a.roll(p, 1)
	var sort := rng.randi() % 5
	var keep := k.frame
	k.frame = _at(p, yaw)
	var gone := rng.randf_range(0.15, 0.75)
	var shade: Color = [Color(0.475, 0.48, 0.465), Color(0.40, 0.43, 0.41), Color(0.51, 0.475, 0.40)][rng.randi() % 3]
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	# feet: two channels it was craned in on
	_steel(1.0, 0.7, GALV * 0.8)
	for z: float in [-hz + 0.18, hz - 0.18]:
		k.box(S, Vector3(size.x + 0.16, 0.12, 0.12), _to(Vector3(0.0, 0.06, z)), 0.0)
	var y0 := 0.12
	var tall := size.y - y0
	_steel(0.0, gone * 0.75, shade, 0.88)
	if sort < 3:
		# the casing: a frame at its corners, coils set back behind louvres on all four sides
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(S, Vector3(0.12, tall, 0.12), _to(Vector3(sx * (hx - 0.06), y0 + tall * 0.5, sz * (hz - 0.06))), 0.015)
		k.box(S, Vector3(size.x, 0.10, size.z), _to(Vector3(0.0, y0 + 0.05, 0.0)), 0.015)
		k.box(S, Vector3(size.x, 0.16, size.z), _to(Vector3(0.0, size.y - 0.08, 0.0)), 0.025)
		_steel(9.0, 0.4, Color(0.07, 0.072, 0.075), 0.7)
		k.box(S, Vector3(size.x - 0.14, tall - 0.2, size.z - 0.14), _to(Vector3(0.0, y0 + tall * 0.5, 0.0)), 0.0)
		_steel(0.0, gone * 0.65, shade * 0.92, 0.9)
		var blind := rng.randi() % 4                                  # (one side a panel, its door and handle)
		for f in 4:
			var out := Basis(Vector3.UP, PI * 0.5 * float(f))
			var wide := (size.x if f % 2 == 0 else size.z) - 0.24
			var deep := (hz if f % 2 == 0 else hx)
			if f == blind:
				k.box(S, Vector3(wide, tall - 0.28, 0.03), Transform3D(out, out * Vector3(0.0, y0 + tall * 0.5, deep - 0.05)), 0.01)
				_steel(5.0, 0.3, Color(0.3, 0.3, 0.3))
				k.box(S, Vector3(0.04, 0.16, 0.05), Transform3D(out, out * Vector3(wide * 0.36, y0 + tall * 0.5, deep - 0.02)), 0.01)
				_steel(0.0, gone * 0.65, shade * 0.92, 0.9)
				continue
			var n := int((tall - 0.3) / 0.075)
			for q in n:
				k.box(S, Vector3(wide, 0.012, 0.075), Transform3D(out * Basis(Vector3.RIGHT, 0.6), out * Vector3(0.0, y0 + 0.17 + 0.075 * float(q), deep - 0.055)), 0.0)
		# the fan in its shroud, under a guard
		var r := minf(hx, hz) * 0.80
		_steel(0.0, gone * 0.75, shade)
		k.turned(S, PackedVector2Array([Vector2(r + 0.02, 0.0), Vector2(r, 0.10), Vector2(r - 0.03, 0.10), Vector2(r - 0.03, -0.12)]), _to(Vector3(0.0, size.y, 0.0)), 24)
		_steel(9.0, 0.2, Color(0.02, 0.02, 0.022), 0.4)
		k.cyl(S, r - 0.03, r - 0.03, 0.01, _to(Vector3(0.0, size.y + 0.012, 0.0)), 24)
		_steel(9.0, 0.5, Color(0.10, 0.10, 0.105))
		var spun := rng.randf() * TAU
		for q in 4:
			var b := Basis(Vector3.UP, spun + PI * 0.5 * float(q))
			k.box(S, Vector3(r * 0.86, 0.012, r * 0.42), Transform3D(b * Basis(Vector3.RIGHT, 0.32), Vector3(0.0, size.y + 0.05, 0.0) + b * Vector3(r * 0.5, 0.0, 0.0)), 0.0)
		k.cyl(S, 0.11, 0.09, 0.10, _to(Vector3(0.0, size.y + 0.06, 0.0)), 10)
		k.small = true
		_steel(5.0, 0.5, Color(0.42, 0.42, 0.42))
		for q in 6:
			_hoop(Vector3(0.0, size.y + 0.105 + 0.02 * (1.0 - float(q) / 6.0), 0.0), r * (float(q) + 1.0) / 6.0, 0.007, 24)
		for q in 4:
			var d := Vector3(cos(PI * 0.25 * float(q)), 0.0, sin(PI * 0.25 * float(q))) * r
			k.rod(S, Vector3(0.0, size.y + 0.12, 0.0) - d, Vector3(0.0, size.y + 0.12, 0.0) + d, 0.007, -1.0, 4)
		k.small = false
	elif sort == 3:
		# an air handler: panels screwed to a frame, a rain hood, a duct into the roof
		k.box(S, Vector3(size.x, tall, size.z), _to(Vector3(0.0, y0 + tall * 0.5, 0.0)), 0.03)
		for sx: float in [-0.25, 0.25]:
			_steel(0.0, gone, shade * 1.06)
			k.box(S, Vector3(size.x * 0.46, tall - 0.22, 0.03), _to(Vector3(size.x * sx, y0 + tall * 0.5, hz + 0.01)), 0.012)
			_steel(5.0, 0.3, Color(0.25, 0.25, 0.25))
			k.box(S, Vector3(0.035, 0.18, 0.05), _to(Vector3(size.x * sx * 0.2, y0 + tall * 0.5, hz + 0.045)), 0.01)
		_steel(0.0, gone, shade)
		k.quad(S, Vector3(-hx - 0.34, size.y - 0.52, -hz + 0.1), Vector3(-hx - 0.34, size.y - 0.52, hz - 0.1), Vector3(-hx, size.y - 0.12, hz - 0.1), Vector3(-hx, size.y - 0.12, -hz + 0.1))
		for z: float in [-1.0, 1.0]:
			var zz := z * (hz - 0.1)
			var tri := [Vector3(-hx, size.y - 0.12, zz), Vector3(-hx - 0.34, size.y - 0.52, zz), Vector3(-hx, size.y - 0.52, zz)]
			if z > 0.0:
				k.tri(S, tri[0], tri[1], tri[2])
			else:
				k.tri(S, tri[0], tri[2], tri[1])
	else:
		# switchgear: a cabinet, a ribbed cooler on its back, conduits
		k.box(S, Vector3(size.x, tall, size.z), _to(Vector3(0.0, y0 + tall * 0.5, 0.0)), 0.02)
		k.box(S, Vector3(size.x + 0.10, 0.05, size.z + 0.10), _to(Vector3(0.0, size.y - 0.02, 0.0)), 0.015)
		for q in 3:
			var x := lerpf(-hx, hx, (float(q) + 0.5) / 3.0)
			k.box(S, Vector3(size.x / 3.0 - 0.05, tall - 0.2, 0.03), _to(Vector3(x, y0 + tall * 0.5 - 0.02, hz + 0.01)), 0.01)
		_steel(9.0, 0.5, Color(0.08, 0.08, 0.085))
		for q in 9:
			k.box(S, Vector3(0.03, tall * 0.7, 0.12), _to(Vector3(lerpf(-hx + 0.15, hx - 0.15, float(q) / 8.0), y0 + tall * 0.5, -hz - 0.05)), 0.0)
		k.small = true
		for q in 3:
			_steel(7.0, 0.1, Color(0.85, 0.66, 0.10))
			k.box(S, Vector3(0.16, 0.14, 0.006), _to(Vector3(lerpf(-hx, hx, (float(q) + 0.5) / 3.0), y0 + tall * 0.72, hz + 0.03)), 0.0)
		k.small = false
	# its line into the roof
	_steel(1.0, 0.4, GALV * 0.7)
	var side := hx + 0.05
	k.tube(S, PackedVector3Array([Vector3(side - 0.05, y0 + 0.42, -hz * 0.6), Vector3(side + 0.07, y0 + 0.42, -hz * 0.6), Vector3(side + 0.12, y0 + 0.36, -hz * 0.6), Vector3(side + 0.12, 0.0, -hz * 0.6)]), 0.028, -1.0, 6)
	k.frame = keep

func _hoop(p: Vector3, r: float, thick: float, parts := 20, mat := S) -> void:
	var pts := PackedVector3Array()
	for q in parts + 1:
		var t := TAU * float(q) / float(parts)
		pts.append(p + Vector3(cos(t) * r, 0.0, sin(t) * r))
	k.tube(mat, pts, thick, thick, 4)

# A hooded vent, 0.8 square and a metre high.
func vent(p: Vector3) -> void:
	_block(Vector3(0.8, 1.0, 0.8), p + Vector3.UP * 0.5)
	var rng: RandomNumberGenerator = a.roll(p, 2)
	var keep := k.frame
	k.frame = _to(p)
	k.of(6.0, 0.4)
	_paint(Color(0.17, 0.17, 0.18))
	k.box(M, Vector3(0.86, 0.34, 0.86), _to(Vector3(0.0, 0.16, 0.0)), 0.04)
	_steel(0.0, rng.randf_range(0.15, 0.55), GALV * 0.70)
	if rng.randf() < 0.5:
		k.turned(S, PackedVector2Array([Vector2(0.31, 0.3), Vector2(0.31, 0.86), Vector2(0.27, 0.86)]), Transform3D.IDENTITY, 18)
		k.turned(S, PackedVector2Array([Vector2(0.46, 0.84), Vector2(0.50, 0.90), Vector2(0.45, 1.02), Vector2(0.27, 1.14), Vector2(0.06, 1.19), Vector2(0.0, 1.19)]), Transform3D.IDENTITY, 20)
		_steel(9.0, 0.3, Color(0.03, 0.03, 0.03), 0.5)
		k.cyl(S, 0.45, 0.45, 0.01, _to(Vector3(0.0, 0.845, 0.0)), 18)
	else:
		k.box(S, Vector3(0.62, 0.60, 0.62), _to(Vector3(0.0, 0.62, 0.0)), 0.02)
		_steel(9.0, 0.4, Color(0.05, 0.05, 0.055), 0.6)
		k.box(S, Vector3(0.64, 0.30, 0.5), _to(Vector3(0.0, 0.70, 0.0)), 0.0)
		k.box(S, Vector3(0.5, 0.30, 0.64), _to(Vector3(0.0, 0.70, 0.0)), 0.0)
		_steel(0.0, 0.4, GALV * 0.66)
		for q in 4:
			for f in 4:
				var out := Basis(Vector3.UP, PI * 0.5 * float(f))
				k.box(S, Vector3(0.52, 0.012, 0.09), Transform3D(out * Basis(Vector3.RIGHT, 0.6), out * Vector3(0.0, 0.58 + 0.075 * float(q), 0.32)), 0.0)
		k.box(S, Vector3(0.84, 0.04, 0.84), _to(Vector3(0.0, 0.98, 0.0)), 0.015)
		k.quad(S, Vector3(-0.42, 1.0, 0.42), Vector3(0.42, 1.0, 0.42), Vector3(0.42, 1.10, 0.0), Vector3(-0.42, 1.10, 0.0))
		k.quad(S, Vector3(0.42, 1.0, -0.42), Vector3(-0.42, 1.0, -0.42), Vector3(-0.42, 1.10, 0.0), Vector3(0.42, 1.10, 0.0))
	k.frame = keep

# Pipes run along the roof on sleepers, up out of it at one end and down at the
# other. (Stepped through, not over: a man walking into its end stood there.)
func pipes(p: Vector3, q: Vector3) -> void:
	var keep := k.frame
	var d := (q - p).normalized()
	var side := Vector3(-d.z, 0.0, d.x)
	var n := maxi(2, roundi(p.distance_to(q) / 2.1))
	for i in n + 1:
		var c := p.lerp(q, float(i) / float(n))
		k.of(7.0, float(i) * 0.13)
		_paint(TIMBER * 0.7)
		k.beam(M, c - side * 0.32 + Vector3.UP * 0.05, c + side * 0.32 + Vector3.UP * 0.05, 0.12, 0.10, 0.01)
		_steel(2.0, 0.5, Color(0.5, 0.5, 0.5))
		k.box(S, Vector3(0.05, 0.02, 0.05), _to(c + Vector3.UP * 0.11), 0.0)
	for e: Array in [[-0.15, 0.095, 1.0, GALV], [0.13, 0.055, 2.0, Color(0.6, 0.55, 0.5)], [0.25, 0.03, 9.0, Color(0.10, 0.10, 0.10)]]:
		var off := side * float(e[0]) + Vector3.UP * (0.10 + float(e[1]))
		var r: float = e[1]
		_steel(e[2], 0.45, e[3])
		k.tube(S, PackedVector3Array([p + side * float(e[0]) + Vector3.DOWN * 0.05, p + off - Vector3.UP * r * 1.2, p + off - Vector3.UP * r * 0.35 + d * r * 0.35, p + off + d * r * 1.2,
			q + off - d * r * 1.2, q + off - Vector3.UP * r * 0.35 - d * r * 0.35, q + off - Vector3.UP * r * 1.2, q + side * float(e[0]) + Vector3.DOWN * 0.05]), r, r, 9)
		if r > 0.09:                                         # (lagged, in lengths, a band at each join)
			for i in n * 2:
				var c := p.lerp(q, (float(i) + 0.5) / float(n * 2)) + off
				k.cyl(S, r + 0.006, r + 0.006, 0.04, Transform3D(Basis(side, d, side.cross(d)), c), 9, false)
	k.frame = keep

# A skylight: a kerb 2.2 square and 0.9 high, a ridge of wired glass over it.
func skylight(p: Vector3) -> void:
	_block(Vector3(2.2, 0.9, 2.2), p + Vector3.UP * 0.45, 0.0, "")
	var rng: RandomNumberGenerator = a.roll(p, 3)
	var keep := k.frame
	k.frame = _to(p)
	k.of(3.0, rng.randf())
	_paint(Color(0.44, 0.42, 0.39))
	k.box(M, Vector3(2.2, 0.86, 2.2), _to(Vector3(0.0, 0.43, 0.0)), 0.03)
	_steel(0.0, 0.5, GALV * 0.55)
	k.band(S, Kit.rect(0.0, 0.0, 2.2, 2.2), PackedVector2Array([Vector2(0.02, -0.16), Vector2(0.05, -0.15), Vector2(0.05, 0.02), Vector2(-0.10, 0.03)]), 0.88)
	for sx: float in [-1.0, 1.0]:
		var lo0 := Vector3(sx * 1.04, 0.92, -1.04)
		var lo1 := Vector3(sx * 1.04, 0.92, 1.04)
		var hi0 := Vector3(0.0, 1.46, -1.04)
		var hi1 := Vector3(0.0, 1.46, 1.04)
		k.of(12.0, rng.randf())
		_paint(Color(0.030, 0.038, 0.042))
		if sx > 0.0:
			k.quad(M, lo1, lo0, hi0, hi1, Vector2(0, 1.2), Vector2(2.1, 1.2), Vector2(2.1, 0), Vector2.ZERO)
		else:
			k.quad(M, lo0, lo1, hi1, hi0, Vector2(0, 1.2), Vector2(2.1, 1.2), Vector2(2.1, 0), Vector2.ZERO)
		_steel(0.0, 0.7, Color(0.24, 0.28, 0.26))
		for q in 6:
			var z := -1.04 + 2.08 * float(q) / 5.0
			k.beam(S, Vector3(sx * 1.05, 0.93, z), Vector3(0.0, 1.475, z), 0.045, 0.05, 0.0)
		k.beam(S, lo0 + Vector3.UP * 0.01, lo1 + Vector3.UP * 0.01, 0.07, 0.06, 0.0)
	for z: float in [-1.04, 1.04]:                           # its gables
		k.of(12.0, 0.3)
		_paint(Color(0.030, 0.038, 0.042))
		if z > 0.0:
			k.tri(M, Vector3(-1.04, 0.92, z), Vector3(1.04, 0.92, z), Vector3(0.0, 1.46, z))
		else:
			k.tri(M, Vector3(1.04, 0.92, z), Vector3(-1.04, 0.92, z), Vector3(0.0, 1.46, z))
	_steel(0.0, 0.7, Color(0.24, 0.28, 0.26))
	k.beam(S, Vector3(0.0, 1.48, -1.08), Vector3(0.0, 1.48, 1.08), 0.10, 0.06, 0.01)
	k.frame = keep

# A chimney stack on a party wall: brick, corbelled, its pots.
func chimney(p: Vector3, yaw: float, pots: int, high := 2.3) -> void:
	var w := 0.62 * float(pots) + 0.3
	_block(Vector3(w, high, 0.8), p + Vector3.UP * high * 0.5, yaw, "")
	var rng: RandomNumberGenerator = a.roll(p, 4)
	var keep := k.frame
	k.frame = _at(p, yaw)
	k.of(0.0, rng.randf())
	_paint(Color(0.44, 0.31, 0.245))
	k.box(M, Vector3(w, high, 0.8), _to(Vector3(0.0, high * 0.5, 0.0)), 0.015)
	k.box(M, Vector3(w + 0.12, 0.16, 0.92), _to(Vector3(0.0, high - 0.36, 0.0)), 0.015)
	k.box(M, Vector3(w + 0.22, 0.14, 1.02), _to(Vector3(0.0, high - 0.20, 0.0)), 0.015)
	k.of(2.0, 0.4)
	_paint(Color(0.50, 0.48, 0.45))
	k.box(M, Vector3(w + 0.14, 0.09, 0.94), _to(Vector3(0.0, high - 0.04, 0.0)), 0.03)
	for q in pots:
		k.of(4.0, rng.randf())
		_paint(Color(0.55, 0.30, 0.20) * rng.randf_range(0.8, 1.1))
		var x := (float(q) - float(pots - 1) * 0.5) * 0.62
		var tall := rng.randf_range(0.42, 0.80)
		k.turned(M, PackedVector2Array([Vector2(0.20, 0.0), Vector2(0.17, 0.08), Vector2(0.145, tall - 0.12), Vector2(0.18, tall - 0.10), Vector2(0.18, tall), Vector2(0.12, tall), Vector2(0.11, tall - 0.2)]),
			_to(Vector3(x, high, 0.0)), 14)
	k.frame = keep

# ---- the big things ----

# A water tower: a tank of staves on four steel legs, tall enough to walk under.
func water_tower(p: Vector3, legs: float, tank: float) -> void:
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-1.3, 1.3]:
			_block(Vector3(0.3, legs, 0.3), p + Vector3(sx, legs * 0.5, sz))
	a.fk.collide_cyl(1.9, tank, _to(p + Vector3(0.0, legs + tank * 0.5, 0.0)), "wood")
	roofed.append([Vector2(p.x, p.z), 1.7, 1.7, 0.0])
	var keep := k.frame
	k.frame = _to(p)
	_legs([Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)], legs)
	# cross rods, a turnbuckle in the middle of each
	for f in 4:
		var b := Basis(Vector3.UP, PI * 0.5 * float(f))
		_steel(0.0, 0.42, IRON)
		for s: float in [-1.0, 1.0]:
			k.rod(S, b * Vector3(-1.22 * s, 0.35, 1.3), b * Vector3(1.22 * s, legs - 0.35, 1.3 + 0.03 * s), 0.018, -1.0, 5)
		k.box(S, Vector3(0.10, 0.10, 0.05), Transform3D(b * Basis(Vector3.BACK, 0.78), b * Vector3(0.0, legs * 0.5, 1.315)), 0.0)
	_grillage(legs)
	_tank(legs + 0.16, tank - 0.16)
	# its ladder, and the pipe down a leg
	_steel(0.0, 0.42, IRON)
	for sx: float in [-0.2, 0.2]:
		k.rod(S, Vector3(sx, 0.0, 2.06), Vector3(sx, legs + tank + 0.25, 2.06), 0.022, -1.0, 5)
	for q in int((legs + tank) / 0.32):
		k.rod(S, Vector3(-0.2, 0.3 + 0.32 * float(q), 2.06), Vector3(0.2, 0.3 + 0.32 * float(q), 2.06), 0.012, -1.0, 4)
	_steel(1.0, 0.5, GALV * 0.8)
	k.tube(S, PackedVector3Array([Vector3(-1.05, 0.0, -1.3), Vector3(-1.05, legs - 0.42, -1.3), Vector3(-0.92, legs - 0.24, -1.18), Vector3(-0.6, legs - 0.1, -0.85), Vector3(-0.6, legs + 0.2, -0.85)]), 0.075, -1.0, 9)
	k.frame = keep

func _legs(at: Array, legs: float) -> void:
	for c: Vector2 in at:
		_steel(0.0, 0.62, Color(0.205, 0.13, 0.105))
		var q := Vector3(c.x * 1.3, 0.0, c.y * 1.3)
		k.box(S, Vector3(0.26, legs, 0.035), _to(q + Vector3(0.0, legs * 0.5, 0.11)), 0.0)
		k.box(S, Vector3(0.26, legs, 0.035), _to(q + Vector3(0.0, legs * 0.5, -0.11)), 0.0)
		k.box(S, Vector3(0.03, legs, 0.22), _to(q + Vector3(0.0, legs * 0.5, 0.0)), 0.0)
		k.box(S, Vector3(0.44, 0.03, 0.44), _to(q + Vector3(0.0, 0.11, 0.0)), 0.0)
		k.of(2.0, 0.6)
		_paint(Color(0.40, 0.39, 0.37))
		k.box(M, Vector3(0.62, 0.14, 0.62), _to(q + Vector3(0.0, 0.028, 0.0)), 0.03)                 # (over the typhoon's water, never level with it)

# The beams a tank sits on.
func _grillage(y: float) -> void:
	_steel(0.0, 0.62, Color(0.205, 0.13, 0.105))
	for z: float in [-1.3, 1.3]:
		k.box(S, Vector3(3.1, 0.18, 0.14), _to(Vector3(0.0, y - 0.13, z)), 0.0)
	k.of(7.0, 0.4)
	_paint(TIMBER * 0.62, 0.7)
	for q in 7:
		k.box(M, Vector3(0.14, 0.16, 3.5 - 0.25 * absf(float(q) - 3.0)), _to(Vector3((float(q) - 3.0) * 0.52, y + 0.04, 0.0)), 0.01)

# The tank standing on y: staves, hoops closer together toward its foot, a
# boarded cone on it, a hatch.
func _tank(y: float, tall: float) -> void:
	k.of(10.0, 0.3)
	_paint(TIMBER * 0.92)
	k.turned(M, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.90, 0.0), Vector2(1.90, 0.05), Vector2(1.84, tall)]), _to(Vector3(0.0, y, 0.0)), 36)
	_steel(0.0, 0.42, IRON)
	var h := 0.12
	var gap := 0.17
	while h < tall - 0.1:
		_hoop(Vector3(0.0, y + h, 0.0), lerpf(1.90, 1.84, h / tall) + 0.012, 0.017, 32)
		k.box(S, Vector3(0.16, 0.07, 0.05), Transform3D(Basis(Vector3.UP, h * 2.0), Vector3(sin(h * 2.0) * 1.92, y + h, cos(h * 2.0) * 1.92)), 0.0)
		h += gap
		gap *= 1.22
	k.of(6.0, 0.7)
	_paint(Color(0.20, 0.195, 0.195))
	k.turned(M, PackedVector2Array([Vector2(1.80, tall - 0.04), Vector2(2.06, tall - 0.06), Vector2(2.06, tall), Vector2(0.24, tall + 1.22), Vector2(0.20, tall + 1.34), Vector2(0.0, tall + 1.40)]), _to(Vector3(0.0, y, 0.0)), 14)
	_steel(1.0, 0.6, GALV * 0.8)
	k.turned(S, PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.07, 0.25), Vector2(0.13, 0.30), Vector2(0.0, 0.42)]), _to(Vector3(0.0, y + tall + 1.36, 0.0)), 10)

# F's, blown down: two legs standing, two buckled under, the tank rolled off
# onto its side (cover), its cap torn away beside it.
func fallen_tower(p: Vector3) -> void:
	for sz: float in [-1.3, 1.3]:
		_block(Vector3(0.3, 3.0, 0.3), p + Vector3(1.3, 1.5, sz))
	var tank := p + Vector3(-3.6, 1.9, 1.2)
	a.fk.collide_cyl(1.9, 2.8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tank), "wood")
	stand(tank, 1.6, 1.4)
	var keep := k.frame
	k.frame = _to(p)
	_legs([Vector2(1, 1), Vector2(1, -1)], 3.0)
	k.frame = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.15)), p + Vector3(0.5, 0.05, 0.0))
	_grillage(3.0)
	for sz: float in [-1.0, 1.0]:
		k.frame = Transform3D(Basis.from_euler(Vector3(deg_to_rad(sz * 12.0), 0.0, deg_to_rad(74.0))), p + Vector3(-1.05, 0.22, sz * 1.6))
		_steel(0.0, 0.6, IRON)
		k.box(S, Vector3(0.26, 3.0, 0.035), _to(Vector3(0.0, 1.4, 0.11)), 0.0)
		k.box(S, Vector3(0.26, 3.0, 0.035), _to(Vector3(0.0, 1.4, -0.11)), 0.0)
		k.box(S, Vector3(0.03, 3.0, 0.22), _to(Vector3(0.0, 1.4, 0.0)), 0.0)
	k.frame = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tank + Vector3(0.0, 0.0, -1.4))
	k.of(10.0, 0.3)
	_paint(TIMBER * 0.92)
	k.turned(M, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.88, 0.0), Vector2(1.88, 2.8), Vector2(1.78, 2.8), Vector2(1.78, 0.4), Vector2(0.0, 0.4)]), Transform3D.IDENTITY, 36)
	_steel(0.0, 0.42, IRON)
	for h: float in [0.12, 0.32, 0.58, 0.92, 1.4, 2.0, 2.6]:
		_hoop(Vector3(0.0, h, 0.0), 1.895, 0.017, 32)
	# staves sprung off it, lying about
	var rng: RandomNumberGenerator = a.roll(p, 9)
	k.frame = keep
	for q in 9:
		k.of(7.0, rng.randf())
		_paint(TIMBER * 0.9)
		var c := tank + Vector3(rng.randf_range(-3.4, 2.6), -1.85, rng.randf_range(1.5, 4.2))
		k.box(M, Vector3(rng.randf_range(1.4, 2.7), 0.05, 0.15), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(-0.05, 0.05))), c), 0.01)
	k.frame = Transform3D(Basis.from_euler(Vector3(0.42, 0.6, 0.0)), p + Vector3(-6.4, 0.55, 4.6))
	k.of(6.0, 0.7)
	_paint(Color(0.20, 0.195, 0.195))
	k.turned(M, PackedVector2Array([Vector2(1.80, 0.04), Vector2(2.06, 0.0), Vector2(2.06, 0.06), Vector2(0.24, 1.22), Vector2(0.0, 1.36)]), Transform3D.IDENTITY, 14)
	k.turned(M, PackedVector2Array([Vector2(0.24, 1.16), Vector2(2.0, 0.0)]), Transform3D.IDENTITY, 14)
	k.frame = keep

# A stair hut: four walls, a doorway in its south side, a roof.
func hut(p: Vector3, w: float, d: float, h: float, skin: float, c: Color, trim: Color) -> void:
	var rng: RandomNumberGenerator = a.roll(p, 5)
	var keep := k.frame
	k.frame = _to(p)
	for e: Array in [[Vector3(w, h, 0.3), Vector3(0.0, h * 0.5, -d * 0.5)], [Vector3(0.3, h, d), Vector3(-w * 0.5, h * 0.5, 0.0)], [Vector3(0.3, h, d), Vector3(w * 0.5, h * 0.5, 0.0)],
			[Vector3(w * 0.33, h, 0.3), Vector3(-w * 0.335, h * 0.5, d * 0.5)], [Vector3(w * 0.33, h, 0.3), Vector3(w * 0.335, h * 0.5, d * 0.5)]]:
		_block(e[0], p + (e[1] as Vector3), 0.0, "")
		k.of(skin, rng.randf())
		_paint(c)
		k.box(M, e[0], _to(e[1]), 0.012)
	a.fk.collide_box(Vector3(w + 0.4, 0.3, d + 0.4), _to(p + Vector3(0.0, h + 0.15, 0.0)))
	roofed.append([Vector2(p.x, p.z), w * 0.5, d * 0.5, 0.0])
	# the roof: a slab, felt on it, a metal edge and a gutter
	k.of(2.0, 0.3)
	_paint(Color(0.46, 0.45, 0.43))
	k.box(M, Vector3(w + 0.4, 0.22, d + 0.4), _to(Vector3(0.0, h + 0.11, 0.0)), 0.02)
	k.of(6.0, rng.randf())
	_paint(Color(0.17, 0.17, 0.18))
	k.box(M, Vector3(w + 0.36, 0.08, d + 0.36), _to(Vector3(0.0, h + 0.26, 0.0)), 0.02)
	_steel(0.0, 0.5, GALV * 0.50)
	k.band(S, Kit.rect(0.0, 0.0, w + 0.4, d + 0.4), PackedVector2Array([Vector2(0.0, -0.10), Vector2(0.025, -0.10), Vector2(0.03, 0.05), Vector2(-0.06, 0.06)]), h + 0.25)
	k.box(S, Vector3(0.10, 0.09, d + 0.4), _to(Vector3(-w * 0.5 - 0.27, h + 0.12, 0.0)), 0.02)
	k.tube(S, PackedVector3Array([Vector3(-w * 0.5 - 0.27, h + 0.08, d * 0.5 - 0.1), Vector3(-w * 0.5 - 0.24, h - 0.12, d * 0.5 - 0.1), Vector3(-w * 0.5 - 0.20, h - 0.3, d * 0.5 - 0.1),
		Vector3(-w * 0.5 - 0.20, 0.22, d * 0.5 - 0.1), Vector3(-w * 0.5 - 0.30, 0.08, d * 0.5 - 0.1)]), 0.045, -1.0, 7)
	# the doorway: a steel frame, its door hooked back against the wall, a lamp in a cage over it
	var gap := w * 0.17
	_steel(0.0, 0.7, trim)
	for sx: float in [-1.0, 1.0]:
		k.box(S, Vector3(0.07, h - 0.02, 0.36), _to(Vector3(sx * (gap - 0.03), h * 0.5, d * 0.5)), 0.01)
	k.box(S, Vector3(gap * 2.0, 0.10, 0.36), _to(Vector3(0.0, h - 0.05, d * 0.5)), 0.01)
	var leaf := minf(gap * 2.0 - 0.1, w * 0.33 - 0.12)
	_steel(0.0, 0.55, trim * 1.15)
	k.box(S, Vector3(leaf, 2.5, 0.05), Transform3D(Basis(Vector3.UP, 0.05), Vector3(gap + 0.06 + leaf * 0.5, 1.29, d * 0.5 + 0.215)), 0.012)
	k.box(S, Vector3(leaf * 0.72, 0.9, 0.02), Transform3D(Basis(Vector3.UP, 0.05), Vector3(gap + 0.06 + leaf * 0.5, 0.72, d * 0.5 + 0.245)), 0.008)
	k.of(12.0, 0.7)
	_paint(Color(0.028, 0.033, 0.036))
	k.box(M, Vector3(leaf * 0.42, 0.52, 0.02), Transform3D(Basis(Vector3.UP, 0.05), Vector3(gap + 0.06 + leaf * 0.5, 1.95, d * 0.5 + 0.245)), 0.0)
	_steel(5.0, 0.3, Color(0.5, 0.5, 0.5))
	k.rod(S, Vector3(gap + leaf - 0.08, 1.2, d * 0.5 + 0.29), Vector3(gap + leaf - 0.08, 1.44, d * 0.5 + 0.29), 0.014, -1.0, 5)
	_cage(Vector3(0.0, h + 0.02, d * 0.5 + 0.34), Color(1.0, 0.70, 0.38), 1.0)
	a.lamp(p + Vector3(0.0, h - 0.25, d * 0.5 + 0.85), Color(1.0, 0.68, 0.38), 8.0, 1.5)
	# on it: a stack, a dish, a mast of aerials
	_steel(1.0, 0.7, GALV * 0.8)
	k.turned(S, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.12, 0.75), Vector2(0.20, 0.80), Vector2(0.20, 0.86), Vector2(0.0, 1.0)]), _to(Vector3(w * 0.3, h + 0.28, -d * 0.25)), 14)
	dish(Transform3D(Basis(Vector3.UP, rng.randf_range(2.2, 3.8)), Vector3(-w * 0.26, h + 0.30, -d * 0.18)), 0.55)
	_steel(1.0, 0.6, GALV * 0.75)
	k.rod(S, Vector3(w * 0.36, h + 0.28, d * 0.3), Vector3(w * 0.36, h + 2.6, d * 0.3), 0.02, -1.0, 6)
	for q in 5:
		var y := h + 1.7 + 0.2 * float(q)
		k.rod(S, Vector3(w * 0.36 - 0.42 + 0.05 * float(q), y, d * 0.3), Vector3(w * 0.36 + 0.42 - 0.05 * float(q), y, d * 0.3), 0.007, -1.0, 4)
	# inside: a hatch down to the stair, a fuse box and its lines
	_steel(1.0, 0.5, GALV * 0.6)
	k.box(S, Vector3(1.2, 0.04, 1.2), _to(Vector3(0.0, 0.02, -d * 0.5 + 1.0)), 0.01)
	_steel(2.0, 0.5, Color(0.5, 0.5, 0.5))
	for sx: float in [-0.35, 0.35]:
		k.box(S, Vector3(0.16, 0.05, 0.06), _to(Vector3(sx, 0.05, -d * 0.5 + 0.5)), 0.0)
	_steel(0.0, 0.4, Color(0.42, 0.45, 0.43))
	k.box(S, Vector3(0.55, 0.75, 0.16), _to(Vector3(w * 0.22, 1.5, -d * 0.5 + 0.24)), 0.015)
	_steel(1.0, 0.4, GALV * 0.7)
	for q in 3:
		k.rod(S, Vector3(w * 0.22 - 0.15 + 0.15 * float(q), 1.87, -d * 0.5 + 0.2), Vector3(w * 0.22 - 0.15 + 0.15 * float(q), h, -d * 0.5 + 0.2), 0.016, -1.0, 5)
	k.frame = keep

# A lamp in a wire cage, hung out from a wall.
func _cage(p: Vector3, c: Color, on: float) -> void:
	_steel(0.0, 0.5, Color(0.12, 0.12, 0.12))
	k.box(S, Vector3(0.12, 0.08, 0.36), _to(p + Vector3(0.0, 0.02, -0.12)), 0.01)
	k.cyl(S, 0.085, 0.07, 0.09, _to(p + Vector3(0.0, -0.05, 0.0)), 10)
	_steel(8.0, on, c)
	k.turned(S, PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.045, -0.155), Vector2(0.062, -0.10), Vector2(0.058, 0.0)]), _to(p + Vector3(0.0, -0.09, 0.0)), 10)
	k.small = true
	_steel(5.0, 0.4, Color(0.4, 0.4, 0.4))
	for q in 6:
		var t := TAU * float(q) / 6.0
		var o := Vector3(cos(t), 0.0, sin(t))
		k.tube(S, PackedVector3Array([p + o * 0.08 + Vector3.DOWN * 0.09, p + o * 0.092 + Vector3.DOWN * 0.18, p + o * 0.06 + Vector3.DOWN * 0.28, p + Vector3.DOWN * 0.30]), 0.004, -1.0, 3)
	k.small = false

# A dish on a tripod, looking up and away along its frame's -z.
func dish(xf: Transform3D, r: float) -> void:
	var keep := k.frame
	k.frame = k.frame * xf
	_steel(1.0, 0.5, GALV * 0.8)
	for q in 3:
		var t := TAU * float(q) / 3.0
		k.rod(S, Vector3(0.0, r * 1.05, 0.0), Vector3(cos(t) * r * 0.62, 0.0, sin(t) * r * 0.62), 0.016, -1.0, 5)
	var b := Basis(Vector3.RIGHT, -0.95)                                  # (its bowl up +y before, tipped to -z)
	var prof := PackedVector2Array()
	for q in 7:
		var u := float(q) / 6.0
		prof.append(Vector2(r * u, r * 0.30 * u * u))
	_steel(0.0, 0.35, Color(0.62, 0.62, 0.60))
	var seat := Transform3D(b, Vector3(0.0, r * 1.05, 0.0))
	k.turned(S, prof, seat, 20)
	var back := PackedVector2Array()
	for q in range(6, -1, -1):
		var u := float(q) / 6.0
		back.append(Vector2(r * u + (0.012 if q == 6 else 0.0), r * 0.30 * u * u - 0.012))
	k.turned(S, back, seat, 20)
	_steel(0.0, 0.4, Color(0.3, 0.3, 0.3))
	for q in 3:
		var t := TAU * float(q) / 3.0 + 0.5
		k.rod(S, seat * Vector3(cos(t) * r * 0.8, r * 0.19, sin(t) * r * 0.8), seat * Vector3(0.0, r * 0.82, 0.0), 0.009, -1.0, 4)
	k.cyl(S, 0.05, 0.07, 0.12, seat * _to(Vector3(0.0, r * 0.84, 0.0)), 8)
	k.frame = keep

# A guyed mast, lattice, a red lamp at its head.
func mast(p: Vector3, h: float) -> void:
	_block(Vector3(0.18, h, 0.18), p + Vector3.UP * h * 0.5)
	var keep := k.frame
	k.frame = _to(p)
	_steel(1.0, 0.55, GALV * 0.85)
	var legs: Array[Vector3] = []
	for q in 3:
		var t := TAU * float(q) / 3.0
		legs.append(Vector3(cos(t), 0.0, sin(t)) * 0.17)
		k.rod(S, legs[q], legs[q] * 0.75 + Vector3.UP * h, 0.020, -1.0, 6)
	var n := int(h / 0.36)
	for i in n:
		var y0 := h * float(i) / float(n)
		var y1 := h * float(i + 1) / float(n)
		for q in 3:
			var f0 := lerpf(1.0, 0.75, y0 / h)
			var f1 := lerpf(1.0, 0.75, y1 / h)
			k.rod(S, legs[q] * f0 + Vector3.UP * y0, legs[(q + 1) % 3] * f1 + Vector3.UP * y1, 0.008, -1.0, 4)
			k.rod(S, legs[q] * f1 + Vector3.UP * y1, legs[(q + 1) % 3] * f1 + Vector3.UP * y1, 0.008, -1.0, 4)
	# panel aerials round it, a whip, the lamp
	for q in 3:
		var b := Basis(Vector3.UP, TAU * float(q) / 3.0 + 0.5)
		_steel(1.0, 0.5, GALV * 0.8)
		for y: float in [h * 0.70, h * 0.82]:
			k.rod(S, Vector3(0.0, y, 0.0), Vector3(0.0, y, 0.0) + b * Vector3(0.0, 0.0, 0.42), 0.016, -1.0, 5)
		_steel(9.0, 0.35, Color(0.62, 0.62, 0.60))
		k.box(S, Vector3(0.20, h * 0.19, 0.09), Transform3D(b, Vector3(0.0, h * 0.76, 0.0) + b * Vector3(0.0, 0.0, 0.47)), 0.02)
	_steel(1.0, 0.5, GALV * 0.8)
	for y: float in [0.36, 0.52]:
		k.rod(S, Vector3(-0.62, h * y, 0.0), Vector3(0.62, h * y, 0.0), 0.016, -1.0, 5)
		for q in 4:
			k.rod(S, Vector3(-0.55 + 0.37 * float(q), h * y - 0.24, 0.0), Vector3(-0.55 + 0.37 * float(q), h * y + 0.24, 0.0), 0.008, -1.0, 4)
	k.rod(S, Vector3(0.06, h, 0.0), Vector3(0.06, h + 1.5, 0.0), 0.008, 0.003, 4)
	# three guys
	for q in 3:
		var t := TAU * float(q) / 3.0 + 0.4
		var lo := Vector3(cos(t) * h * 0.42, 0.06, sin(t) * h * 0.42)
		_steel(5.0, 0.5, Color(0.35, 0.35, 0.36))
		k.rod(S, Vector3(0.0, h * 0.82, 0.0), lo, 0.008, -1.0, 4)
		_steel(2.0, 0.5, Color(0.5, 0.5, 0.5))
		k.box(S, Vector3(0.18, 0.06, 0.18), _to(lo + Vector3.DOWN * 0.03), 0.0)
	k.frame = keep
	a.beacon(p + Vector3(0.0, h + 0.16, 0.0), 0.13)
	a.lamp(p + Vector3(0.0, h + 0.2, 0.0), Color(1.0, 0.16, 0.10), 6.5, 1.3)

# ---- something to get under ----

# Sheets of tin laid side by side over a frame, no two quite level: `w` along x
# and `d` down the slope along z, seen over `xf`.
func _tin(xf: Transform3D, w: float, d: float, key: int) -> void:
	var keep := k.frame
	k.frame = k.frame * xf
	var n := maxi(1, roundi(w / 0.82))
	for q in n:
		var rng: RandomNumberGenerator = a.dice(key, float(q))
		var x := (float(q) + 0.5) / float(n) * w - w * 0.5
		k.of(8.0, rng.randf())
		_paint([Color(0.50, 0.52, 0.53), Color(0.42, 0.45, 0.46), Color(0.30, 0.37, 0.36)][rng.randi() % 3])
		var over := rng.randf_range(-0.05, 0.10)
		k.box(M, Vector3(w / float(n) + 0.06, 0.018, d + over), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.010, 0.010))),
			Vector3(x, 0.012 * float(q % 2) + 0.012, over * 0.5)), 0.0)
	k.frame = keep

# A shelter on four posts: sort 0 a carport of solar panels, a cabinet at its
# back for cover; 1 tin over a plant unit as high as your chest.
func shelter(p: Vector3, w: float, d: float, yaw: float, sort: int) -> void:
	var tilt := deg_to_rad(5.0 if sort == 0 else 3.0)             # (its +z end down)
	const HIGH := 3.2                                               # (its low edge clears a signalman)
	var b := Basis(Vector3.UP, yaw)
	var deck := Transform3D(b * Basis(Vector3.RIGHT, tilt), p + Vector3.UP * HIGH)
	a.solid(Vector3(w, 0.08, d), deck.origin, deck.basis)
	roofed.append([Vector2(p.x, p.z), w * 0.5, d * 0.5, yaw])
	var rng: RandomNumberGenerator = a.roll(p, 6)
	var keep := k.frame
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var z := sz * (d * 0.5 - 0.35)
			var tall := HIGH - z * tan(tilt) - 0.05
			var c := Vector3(sx * (w * 0.5 - 0.35), tall * 0.5, z)
			_block(Vector3(0.14, tall, 0.14), p + b * c, yaw)
			k.frame = _at(p, yaw)
			_steel(1.0, 0.45, GALV * 0.9)
			k.box(S, Vector3(0.11, tall, 0.11), _to(c), 0.012)
			k.box(S, Vector3(0.30, 0.03, 0.30), _to(Vector3(c.x, 0.015, c.z)), 0.0)
			# a knee to the beam over it
			k.rod(S, Vector3(c.x, tall - 0.62, c.z), Vector3(c.x - sx * 0.55, HIGH - z * tan(tilt) - 0.10, c.z), 0.022, -1.0, 6)
	k.frame = deck
	_steel(1.0, 0.45, GALV * 0.9)
	for z: float in [-d * 0.5 + 0.35, d * 0.5 - 0.35]:
		k.box(S, Vector3(w, 0.11, 0.07), _to(Vector3(0.0, -0.09, z)), 0.01)
	for q in 5:
		k.box(S, Vector3(0.05, 0.06, d), _to(Vector3(lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(q) / 4.0), -0.035, 0.0)), 0.0)
	if sort == 0:
		var nx := maxi(2, roundi(w / 1.12))
		var nz := maxi(2, roundi(d / 1.75))
		for i in nx:
			for j in nz:
				var c := Vector3((float(i) + 0.5) / float(nx) * w - w * 0.5, 0.03, (float(j) + 0.5) / float(nz) * d - d * 0.5)
				k.of(11.0, rng.randf())
				_paint(Color(0.10, 0.14, 0.26))
				k.box(M, Vector3(w / float(nx) - 0.05, 0.035, d / float(nz) - 0.05), _to(c), 0.0)
				_steel(5.0, 0.15, Color(0.62, 0.63, 0.65))
				for e: Array in [[Vector3(w / float(nx) - 0.02, 0.045, 0.03), Vector3(0.0, 0.0, 1.0)], [Vector3(0.03, 0.045, d / float(nz) - 0.02), Vector3(1.0, 0.0, 0.0)]]:
					for s: float in [-1.0, 1.0]:
						k.box(S, e[0], _to(c + (e[1] as Vector3) * s * Vector3(w / float(nx) * 0.5 - 0.022, 0.0, d / float(nz) * 0.5 - 0.022)), 0.0)
		k.frame = _at(p, yaw)
		var cab := Vector3(0.0, 0.55, -d * 0.5 + 0.7)
		_block(Vector3(2.2, 1.1, 0.6), p + b * cab, yaw)
		_steel(0.0, 0.35, Color(0.58, 0.60, 0.58))
		k.box(S, Vector3(2.2, 1.0, 0.6), _to(cab + Vector3.UP * 0.05), 0.02)
		_steel(2.0, 0.4, Color(0.4, 0.4, 0.4))
		k.box(S, Vector3(2.24, 0.10, 0.5), _to(Vector3(cab.x, 0.05, cab.z)), 0.0)
		for q in 4:
			_steel(0.0, 0.3, Color(0.62, 0.64, 0.62))
			k.box(S, Vector3(0.50, 0.84, 0.025), _to(cab + Vector3(-0.81 + 0.54 * float(q), 0.06, 0.305)), 0.008)
			_steel(5.0, 0.3, Color(0.2, 0.2, 0.2))
			k.box(S, Vector3(0.03, 0.12, 0.03), _to(cab + Vector3(-0.62 + 0.54 * float(q), 0.08, 0.33)), 0.0)
		_steel(1.0, 0.4, GALV * 0.75)
		for q in 3:
			k.rod(S, cab + Vector3(-0.2 + 0.2 * float(q), 0.5, -0.2), cab + Vector3(-0.2 + 0.2 * float(q), 2.55, -0.2), 0.02, -1.0, 5)
	else:
		k.frame = Transform3D.IDENTITY
		_tin(deck, w, d, roundi(p.x * 3.0 + p.z))
		k.frame = _at(p, yaw)
		var size := Vector3(w * 0.55, 1.45, 1.3)
		var c := Vector3(-w * 0.18, size.y * 0.5, -d * 0.5 + 0.85)
		_block(size, p + b * c, yaw)
		_steel(0.0, 0.6, Color(0.40, 0.47, 0.44))
		k.box(S, Vector3(size.x, size.y - 0.14, size.z), _to(c + Vector3.UP * 0.07), 0.03)
		_steel(1.0, 0.7, GALV * 0.7)
		k.box(S, Vector3(size.x + 0.1, 0.14, size.z - 0.2), _to(Vector3(c.x, 0.07, c.z)), 0.0)
		for q in 3:
			var x := c.x + size.x * (float(q) - 1.0) * 0.32
			_steel(9.0, 0.4, Color(0.05, 0.05, 0.055), 0.6)
			k.box(S, Vector3(size.x * 0.27, 0.92, 0.02), _to(Vector3(x, 0.80, c.z + size.z * 0.5)), 0.0)
			_steel(0.0, 0.6, Color(0.40, 0.47, 0.44))
			for r in 9:
				k.box(S, Vector3(size.x * 0.27, 0.012, 0.09), Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(x, 0.40 + 0.10 * float(r), c.z + size.z * 0.5 + 0.02)), 0.0)
		# its duct, up through the tin
		_steel(0.0, 0.45, GALV * 0.72)
		var up := HIGH + 0.75 - size.y
		var dx := c.x + size.x * 0.32
		k.box(S, Vector3(0.5, up, 0.5), _to(Vector3(dx, size.y + up * 0.5, c.z)), 0.015)
		a.fk.collide_box(Vector3(0.5, up, 0.5), _at(p + b * Vector3(dx, size.y + up * 0.5, c.z), yaw), "steel")
		for y: float in [size.y + 0.05, size.y + up * 0.5, size.y + up - 0.05]:
			k.box(S, Vector3(0.58, 0.05, 0.58), _to(Vector3(dx, y, c.z)), 0.0)
		k.box(S, Vector3(0.8, 0.05, 0.8), _to(Vector3(dx, size.y + up + 0.22, c.z)), 0.02)
		for sx: float in [-0.2, 0.2]:
			for sz: float in [-0.2, 0.2]:
				k.rod(S, Vector3(dx + sx, size.y + up, c.z + sz), Vector3(dx + sx, size.y + up + 0.22, c.z + sz), 0.012, -1.0, 4)
	k.frame = keep

# E's upper storey throws tin out over the walks east and north of it.
func awnings() -> void:
	for e: Array in [[Vector3(22.75, 17.15, 13.0), 7.6, 3.4, PI * 0.5], [Vector3(10.0, 17.15, 18.35), 20.0, 2.7, 0.0]]:
		var at: Vector3 = e[0]
		var w: float = e[1]
		var d: float = e[2]
		var b := Basis(Vector3.UP, e[3])                               # (its frame: x along the wall, z out from it)
		var xf := Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(5.0)), at)
		a.solid(Vector3(w, 0.07, d), at, xf.basis)
		roofed.append([Vector2(at.x, at.z), w * 0.5, d * 0.5, e[3]])
		k.frame = Transform3D.IDENTITY
		_tin(xf, w, d, roundi(w * 10.0))
		_steel(1.0, 0.6, GALV * 0.8)
		var n := roundi(w / 2.4)
		for q in n + 1:
			var x := lerpf(-w * 0.5 + 0.3, w * 0.5 - 0.3, float(q) / float(n))
			var wall := at + b * Vector3(x, 0.0, -d * 0.5)
			var edge := at + b * Vector3(x, 0.0, d * 0.5 - 0.15) + Vector3.DOWN * (d * 0.5 * sin(deg_to_rad(5.0)) + 0.05)
			k.beam(S, wall + Vector3.UP * (d * 0.5 * sin(deg_to_rad(5.0)) - 0.05), edge, 0.05, 0.08, 0.0)
			k.rod(S, wall + Vector3.DOWN * 0.95, wall.lerp(edge, 0.72) + Vector3.DOWN * 0.02, 0.022, -1.0, 6)
		k.beam(S, at + b * Vector3(-w * 0.5, -d * 0.5 * sin(deg_to_rad(5.0)) - 0.03, d * 0.5 - 0.1), at + b * Vector3(w * 0.5, -d * 0.5 * sin(deg_to_rad(5.0)) - 0.03, d * 0.5 - 0.1), 0.05, 0.07, 0.0)

# A length of parapet as high as your chest, 0.3 thick, along x or z.
func rail(size: Vector3, p: Vector3, skin: float, c: Color, cap: Color) -> void:
	_block(size, p, 0.0, "")
	k.frame = Transform3D.IDENTITY
	var along_x := size.x > size.z
	var shy := 0.0 if along_x else 0.006                 # (where two meet at a corner, one stands a hair inside the other: in one plane they flickered)
	k.of(skin, a.roll(p, 7).randf())
	_paint(c)
	var long := Vector3(0.02, 0.0, 0.0) if along_x else Vector3(-shy * 2.0, 0.0, 0.02)      # (and each runs a hair past the kerb cut to meet it)
	k.box(M, size + long - Vector3(0.0, 0.10, 0.0), _to(p - Vector3(0.0, 0.05, 0.0)), 0.01)
	k.of(1.0, 0.4)
	_paint(cap)
	k.box(M, Vector3(size.x + (0.04 if along_x else 0.128), 0.12, size.z + (0.14 if along_x else 0.04)), _to(p + Vector3.UP * (size.y * 0.5 - 0.055 - shy)), 0.03)
	if skin == 1.0:                                                      # (E's are dressed stone: a sunk panel to every bay)
		var len := size.x if along_x else size.z
		var n := maxi(1, roundi(len / 1.5))
		for q in n:
			var u := (float(q) + 0.5) / float(n) * len - len * 0.5
			for s: float in [-1.0, 1.0]:
				var o := Vector3(u, -0.06, s * 0.155) if along_x else Vector3(s * 0.155, -0.06, u)
				k.of(1.0, 0.7)
				_paint(c * 0.80, 0.8)
				k.box(M, Vector3(len / float(n) - 0.34, 0.56, 0.02) if along_x else Vector3(0.02, 0.56, len / float(n) - 0.34), _to(p + o), 0.0)

# ---- the garrison's carpentry ----

# Boards side by side from a to b (their tops at that line), `w` across, in
# lengths butted where they fall.
func _boards(p: Vector3, q: Vector3, w: float, key: int, cleats := 0.0) -> void:
	var d := q - p
	var len := d.length()
	var z := d / len
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var n := roundi(w / 0.21)
	var bw := w / float(n)
	for i in n:
		var rng: RandomNumberGenerator = a.dice(key, float(i))
		var s := -rng.randf_range(0.0, 2.6)
		while s < len:
			var e := minf(s + 3.9, len)
			var s0 := maxf(s, 0.0)
			if e - s0 > 0.08:
				k.of(7.0, rng.randf())
				_paint(TIMBER * rng.randf_range(0.78, 1.12))
				var c := p + z * (s0 + e) * 0.5 + x * ((float(i) + 0.5) * bw - w * 0.5) - y * 0.0235
				# (laid along: its own x down its length, for the grain)
				k.box(M, Vector3(e - s0, 0.045, bw), Transform3D(Basis(z, y, -x), c), 0.0)
			s += 3.9
	if cleats > 0.0:
		for i in int(len / cleats):
			k.of(7.0, float(i) * 0.37)
			_paint(TIMBER * 0.72)
			k.box(M, Vector3(w - 0.12, 0.028, 0.055), Transform3D(Basis(x, y, z), p + z * (float(i) + 0.5) * cleats + y * 0.012), 0.006)

# A rail along a bridge from p to q (its foot), waist high and solid: posts of
# scaffold tube, and whatever was to hand fixed between them.
func _hoarding(p: Vector3, q: Vector3, out: Vector3) -> void:
	var len := p.distance_to(q)
	var d := (q - p) / len
	var n := maxi(1, roundi(len / 1.9))
	var bay := len / float(n)
	var b := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	for i in n + 1:
		var c := p + d * minf(maxf(bay * float(i), 0.04), len - 0.04)
		_steel(1.0, 0.5, GALV * 0.85)
		k.rod(S, c + out * 0.055 + Vector3.DOWN * 0.30, c + out * 0.055 + Vector3.UP * 1.04, 0.024, -1.0, 7, true)
		k.box(S, Vector3(0.09, 0.07, 0.09), _to(c + out * 0.055 + Vector3.UP * 0.99), 0.012)
	_steel(1.0, 0.5, GALV * 0.85)
	k.rod(S, p + out * 0.02 + Vector3.UP * 1.015, q + out * 0.02 + Vector3.UP * 1.015, 0.024, -1.0, 7, true)
	for i in n:
		var c := p + d * bay * (float(i) + 0.5)
		var rng: RandomNumberGenerator = a.roll(c, 8)
		c += out * 0.007 * float(i % 2)                                # (where one laps the next they would be in one plane)
		var sort := rng.randi() % 6
		var lean := Basis(Vector3.BACK, rng.randf_range(-0.012, 0.012))
		if sort < 3:                                                   # boards on edge
			for r in 4:
				k.of(7.0, rng.randf())
				_paint(TIMBER * rng.randf_range(0.75, 1.15))
				k.box(M, Vector3(bay - 0.03 + rng.randf_range(0.0, 0.16), 0.225, 0.04), Transform3D(b * Basis(Vector3.BACK, rng.randf_range(-0.014, 0.014)), c + Vector3.UP * (0.14 + 0.236 * float(r)) + out * 0.012 * float(r % 2)), 0.006)
		elif sort == 3:                                                # a sheet of tin
			k.of(8.0, rng.randf())
			_paint(Color(0.44, 0.47, 0.48) * rng.randf_range(0.7, 1.05))
			k.box(M, Vector3(bay - 0.02, 0.94, 0.02), Transform3D(b * lean, c + Vector3.UP * 0.50), 0.0)
			k.of(7.0, rng.randf())
			_paint(TIMBER * 0.8)
			for y: float in [0.16, 0.86]:
				k.box(M, Vector3(bay, 0.09, 0.04), Transform3D(b, c + Vector3.UP * y - out * 0.03), 0.006)
		elif sort == 4:                                                # a ply sheet, a door
			k.of(5.0, rng.randf())
			_paint([Color(0.50, 0.42, 0.32), Color(0.33, 0.43, 0.43), Color(0.46, 0.27, 0.22), Color(0.52, 0.49, 0.42)][rng.randi() % 4])
			k.box(M, Vector3(bay - 0.05, 0.93, 0.045), Transform3D(b * lean, c + Vector3.UP * 0.49), 0.008)
			_paint(k.col * 0.8)
			for sx: float in [-0.25, 0.25]:
				k.box(M, Vector3(bay * 0.36, 0.62, 0.055), Transform3D(b * lean, c + Vector3.UP * 0.49 + d * bay * sx), 0.01)
		else:                                                          # sandbags in two courses behind a board
			k.of(7.0, rng.randf())
			_paint(TIMBER * 0.9)
			k.box(M, Vector3(bay - 0.02, 0.24, 0.04), Transform3D(b, c + Vector3.UP * 0.14), 0.006)
			k.box(M, Vector3(bay - 0.02, 0.24, 0.04), Transform3D(b, c + Vector3.UP * 0.84), 0.006)
			k.of(9.0, rng.randf())
			_paint(Color(0.36, 0.38, 0.28))
			k.box(M, Vector3(bay - 0.06, 0.50, 0.03), Transform3D(b * lean, c + Vector3.UP * 0.49), 0.0)

# A pair of lattice girders under a deck from p to q.
func _girders(p: Vector3, q: Vector3, half := 1.02, deep := 0.42) -> void:
	var len := p.distance_to(q)
	if len < 0.6:
		return
	var d := (q - p) / len
	var x := Vector3.UP.cross(d).normalized()
	var n := maxi(2, roundi(len / 0.55))
	_steel(1.0, 0.35, GALV * 0.92)
	for s: float in [-1.0, 1.0]:
		var o := x * half * s
		for y: float in [-0.10, -0.10 - deep]:
			k.rod(S, p + o + Vector3.UP * y, q + o + Vector3.UP * y, 0.026, -1.0, 6, true)
		for i in n:
			var c0 := p + d * len * float(i) / float(n) + o
			var c1 := p + d * len * float(i + 1) / float(n) + o
			var up := i % 2 == 0
			k.rod(S, c0 + Vector3.UP * (-0.10 - (0.0 if up else deep)), c1 + Vector3.UP * (-0.10 - (deep if up else 0.0)), 0.014, -1.0, 5)
	var m := maxi(1, roundi(len / 1.3))
	for i in m + 1:
		var c := p + d * len * float(i) / float(m) + Vector3.DOWN * 0.075
		k.rod(S, c - x * 1.28, c + x * 1.28, 0.024, -1.0, 6, true)

# A plank bridge between two roofs, its deck flush with them. `lap` how far each
# end lies in over its roof. `torn`: a length of its rail on the + side is gone.
func bridge(c: Vector3, len: float, along_x: bool, torn: bool, gap: float, lap: Vector2) -> void:
	var ax := Vector3.RIGHT if along_x else Vector3.BACK
	var side := Vector3.BACK if along_x else Vector3.RIGHT
	a.fk.collide_box(Vector3(len, 0.3, 2.6) if along_x else Vector3(2.6, 0.3, len), _to(c + Vector3(0.0, -0.13, 0.0)), "wood")
	k.frame = Transform3D.IDENTITY
	var p := c - ax * len * 0.5
	var q := c + ax * len * 0.5
	_boards(p + Vector3.UP * 0.02, q + Vector3.UP * 0.02, 2.5, roundi(c.x * 7.0 + c.z * 3.0))
	_girders(p + ax * (lap.x + 0.32), q - ax * (lap.y + 0.32))
	for s: float in [1.0, -1.0]:
		var o := side * 1.22 * s
		var parts: Array = [[-len * 0.5, len * 0.5]]
		if torn and s > 0.0:
			parts = [[-len * 0.5, gap - 2.0], [gap + 2.0, len * 0.5]]
		for e: Array in parts:
			var l: float = e[1] - e[0]
			var mid := c + o + ax * (float(e[0]) + float(e[1])) * 0.5
			a.fk.collide_box(Vector3(l, 1.0, 0.15) if along_x else Vector3(0.15, 1.0, l), _to(mid + Vector3.UP * 0.52), "wood")
			_hoarding(c + o + ax * float(e[0]) + Vector3.UP * 0.02, c + o + ax * float(e[1]) + Vector3.UP * 0.02, side * s)

# A bridge the storm has had: from each end a stub of deck with one rail left on
# it, what broke off hanging into the gap from its splintered edge. `floor`: a
# place under its end where there is no gap, and what broke off lies flat.
func washed(c: Vector3, len: float, along_x: bool) -> void:
	var ax := Vector3.RIGHT if along_x else Vector3.BACK
	var side := Vector3.BACK if along_x else Vector3.RIGHT
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(c.x) * 13.0 + absf(c.z) * 7.0)
	k.frame = Transform3D.IDENTITY
	for s: float in [-1.0, 1.0]:
		var stub := rng.randf_range(2.2, 3.4)
		var end := c + ax * s * len * 0.5
		var mid := end - ax * s * stub * 0.5
		a.fk.collide_box(Vector3(stub, 0.3, 2.6) if along_x else Vector3(2.6, 0.3, stub), _to(mid + Vector3(0.0, -0.13, 0.0)), "wood")
		var rs := side * 1.22 * s
		a.fk.collide_box(Vector3(stub, 1.0, 0.15) if along_x else Vector3(0.15, 1.0, stub), _to(mid + rs + Vector3(0.0, 0.52, 0.0)), "wood")
		var tip := end - ax * s * stub
		var key := roundi(c.x * 7.0 + c.z * 3.0)
		_boards(end + Vector3.UP * 0.02, tip + Vector3.UP * 0.02, 2.5, key)
		_girders(end - ax * s * 1.35, tip - ax * s * 0.35)
		_hoarding(end + rs + Vector3.UP * 0.02, tip + rs + Vector3.UP * 0.02, side * s)
		var inward := -ax * s
		if tip.y > 15.0 and Rect2(-5.0, -10.0, 30.0, 30.0).has_point(Vector2(tip.x, tip.z)):
			for q in 7:                                                  # (D's: its far end is over E's own roof)
				_loose(Vector3(rng.randf_range(-4.2, -1.6), 14.04 + 0.02 * float(q % 3), tip.z + rng.randf_range(-1.8, 1.8)), rng)
			continue
		# the deck that broke off, hung from the edge by what still holds it
		for q in 6:
			var hang := rng.randf_range(1.3, 3.4)
			var ang := deg_to_rad(rng.randf_range(56.0, 84.0))
			var dir := (inward * cos(ang) + Vector3.DOWN * sin(ang)).rotated(Vector3.UP, rng.randf_range(-0.12, 0.12))
			var at := tip + side * (-1.05 + 0.42 * float(q)) + Vector3.UP * -0.03
			k.of(7.0, rng.randf())
			_paint(TIMBER * rng.randf_range(0.75, 1.1))
			var sd := side - dir * side.dot(dir)
			sd = sd.normalized()
			k.box(M, Vector3(hang, 0.045, 0.22), Transform3D(Basis(dir, sd.cross(dir), sd), at + dir * hang * 0.5), 0.006)
		for q in 9:                                                      # splinters off the edge
			var l := rng.randf_range(0.3, 1.0)
			var ang := deg_to_rad(rng.randf_range(-10.0, 26.0))
			var dir := (inward * cos(ang) + Vector3.DOWN * sin(ang)).rotated(Vector3.UP, rng.randf_range(-0.25, 0.25))
			k.of(7.0, rng.randf())
			_paint(TIMBER * 1.25)
			k.beam(M, tip + side * (-1.1 + 0.27 * float(q)) + Vector3.DOWN * 0.02, tip + side * (-1.1 + 0.27 * float(q)) + dir * l, 0.07, 0.03, 0.0)
		_steel(1.0, 0.5, GALV * 0.85)                                    # its tubes, bent down
		for e: float in [0.99, -0.52]:
			var o := rs + Vector3.UP * e if e > 0.0 else side * 1.02 * s + Vector3.UP * e
			k.tube(S, PackedVector3Array([tip + o, tip + o + inward * 0.5 + Vector3.DOWN * 0.10, tip + o + inward * 1.0 + Vector3.DOWN * 0.55, tip + o + inward * 1.25 + Vector3.DOWN * rng.randf_range(1.2, 2.0)]), 0.024, -1.0, 6)

# A plank lying where it fell.
func _loose(p: Vector3, rng: RandomNumberGenerator) -> void:
	k.of(7.0, rng.randf())
	_paint(TIMBER * rng.randf_range(0.7, 1.1))
	k.box(M, Vector3(rng.randf_range(1.5, 2.8), 0.045, 0.22), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf() * TAU, rng.randf_range(-0.03, 0.03))), p), 0.006)

# A plank ramp from roof edge p up (or down) to roof edge q: a sloped deck on
# stringers, a rail down each side, gentle enough that the garrison walks it.
# Its high end tops out 0.7 m short of the edge, out past the cornice, and a
# flat landing level with that roof carries you on (a deck still climbing under
# the cornice is a lip you stop dead against). `skew`: how far along each end
# the roof's edge runs back for each metre across (the two askew to the rest of
# the block): the landing reaches in under it, and the low end has one too.
func ramp(p: Vector3, q: Vector3, width := 2.6, skew := Vector2.ZERO) -> void:
	var flip := p.y > q.y
	var lo := q if flip else p
	var hi := p if flip else q
	var sk_lo := skew.y if flip else skew.x
	var sk_hi := skew.x if flip else skew.y
	var back := Vector3(lo.x - hi.x, 0.0, lo.z - hi.z).normalized()       # (from the high end toward the low)
	var yaw := atan2(-back.x, -back.z)
	k.frame = Transform3D.IDENTITY
	var out_hi := 0.7 + sk_hi * width * 0.5
	var in_hi := 0.3 + sk_hi * width * 0.5
	var top := hi + back * out_hi
	var foot := lo
	_landing(top, hi - back * in_hi, width, yaw)
	if skew != Vector2.ZERO:
		foot = lo - back * (0.55 + sk_lo * width * 0.5)
		_landing(foot, lo + back * (0.3 + sk_lo * width * 0.5), width, yaw)
	flights.append([foot, top, width, "roof_ramp"])
	# the slope between
	var d := top - foot
	var run := Vector2(d.x, d.z).length()
	var pitch := atan2(d.y, run)
	var len := d.length()
	var dir := d / len
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)          # (its +z up the slope)
	var under := 0.3 if skew == Vector2.ZERO else 0.05
	var mid := (foot + top) * 0.5 - Vector3(0.0, 0.15 / cos(pitch), 0.0) - dir * under * 0.5
	a.fk.collide_box(Vector3(width, 0.3, len + under), Transform3D(b, mid), "wood")
	_boards(foot - dir * 0.02, top, width - 0.1, roundi(p.x * 5.0 + p.z * 11.0), 0.46)
	var x := b.x
	k.of(7.0, 0.3)
	_paint(TIMBER * 0.7)
	for s: float in [-1.0, 1.0]:
		k.beam(M, foot + x * s * (width * 0.5 - 0.16) - b.y * 0.16, top + x * s * (width * 0.5 - 0.16) - b.y * 0.16, 0.07, 0.22, 0.01)
	_girders(foot + dir * 0.45 - b.y * 0.20, top - dir * 0.2 - b.y * 0.20, width * 0.5 - 0.42, 0.34)
	for s: float in [1.0, -1.0]:
		var o := x * s * (width * 0.5 - 0.08)
		a.fk.collide_box(Vector3(0.12, 0.12, len), Transform3D(b, mid + dir * under * 0.5 + o + Vector3.UP * 0.95), "wood")
		var n := maxi(2, roundi(len / 1.7))
		for i in n + 1:
			var c := foot.lerp(top, float(i) / float(n)) + o
			if i == 0 or i == n:
				a.fk.collide_box(Vector3(0.1, 0.9, 0.1), _to(c + Vector3.UP * 0.45), "wood")
			_steel(1.0, 0.5, GALV * 0.85)
			k.rod(S, c + Vector3.DOWN * 0.34, c + Vector3.UP * 0.86, 0.024, -1.0, 6, true)
		k.rod(S, foot + o + Vector3.UP * 0.82, top + o + Vector3.UP * 0.82, 0.026, -1.0, 7, true)
		k.rod(S, foot + o + Vector3.UP * 0.44, top + o + Vector3.UP * 0.44, 0.022, -1.0, 6, true)
		k.of(7.0, 0.6)
		_paint(TIMBER * 0.9)
		k.beam(M, foot + o + b.y * 0.10, top + o + b.y * 0.10, 0.035, 0.20, 0.006)

func _landing(p: Vector3, q: Vector3, width: float, yaw: float) -> void:
	var len := Vector2(p.x - q.x, p.z - q.z).length()
	a.fk.collide_box(Vector3(width, 0.3, len), _at((p + q) * 0.5 + Vector3.DOWN * 0.15, yaw), "wood")
	_boards(p + Vector3.UP * 0.004, q + Vector3.UP * 0.004, width - 0.1, roundi(p.x * 3.0 + q.z * 5.0))

# Steps climbing along z from `base` to `top` (dir +1: rising toward the south):
# each a block solid to the ground it climbs from, an even share of the way up,
# a boarded side to it as high as your waist over the tread.
func steps(base: Vector3, dir_z: float, count: int, top: float) -> void:
	var rise := (top - base.y) / float(count)
	const RUN := 0.85
	k.frame = Transform3D.IDENTITY
	var deep := RUN * 1.35
	var from_z := base.z - dir_z * deep * 0.5
	flights.append([Vector3(base.x, base.y, from_z), Vector3(base.x, top, from_z + dir_z * RUN * float(count)), 3.0, "roof_steps"])
	for i in count:
		var bh := rise * float(i + 1) + 0.1
		var p := base + Vector3(0.0, rise * float(i + 1) - bh * 0.5, dir_z * RUN * float(i))
		a.fk.collide_box(Vector3(3.0, bh, deep), _to(p), "wood")
		var y := p.y + bh * 0.5 + (0.008 if i == count - 1 else 0.0)         # (the last lies on the roof it reaches, never in one plane with it)
		var z0 := p.z - dir_z * deep * 0.5                                  # its nosing
		for q in 4:
			k.of(7.0, a.roll(p, q).randf())
			_paint(TIMBER * (0.85 + 0.08 * float(q % 3)))
			k.box(M, Vector3(2.98, 0.045, 0.285), _to(Vector3(p.x, y - 0.0225, z0 + dir_z * (0.14 + 0.29 * float(q)))), 0.006)
		_steel(1.0, 0.4, GALV * 0.8)
		k.box(S, Vector3(2.98, 0.05, 0.03), _to(Vector3(p.x, y - 0.03, z0 - dir_z * 0.012)), 0.006)
		k.of(7.0, a.roll(p, 5).randf())
		_paint(TIMBER * 0.62, 0.8)
		k.box(M, Vector3(2.98, rise + 0.02, 0.03), _to(Vector3(p.x, y - rise * 0.5 - 0.04, z0 + dir_z * 0.03)), 0.0)
		for sx: float in [-1.0, 1.0]:
			a.fk.collide_box(Vector3(0.12, bh + 1.0, deep), _to(p + Vector3(sx * 1.56, 0.5, 0.0)), "wood")
	# its sides, boarded upright and cut to the rake, a plank on edge along the
	# top of them and a tube every step or so holding them up
	var long := RUN * float(count - 1) + deep
	var z_a := base.z - dir_z * deep * 0.5
	var level := RUN * (float(count) - 0.5)                                 # (how far in it is up)
	var rake := func(u: float) -> float:
		return base.y + rise * (clampf(u / RUN, 0.2, float(count) - 0.5) + 0.5) + 0.95
	for sx: float in [-1.0, 1.0]:
		var x := base.x + sx * 1.56
		for q in int(long / 0.235):
			var u := (float(q) + 0.5) * 0.235
			var c := Vector3(x, 0.0, z_a + dir_z * u)
			var rng: RandomNumberGenerator = a.roll(c, 11)
			var hi: float = rake.call(u)
			var lo := base.y - 0.06
			k.of(10.0, rng.randf())
			_paint(TIMBER * rng.randf_range(0.66, 1.02))
			k.box(M, Vector3(0.04, hi - lo, 0.225), _to(Vector3(x, (hi + lo) * 0.5, c.z)), 0.006)
		k.of(7.0, a.roll(Vector3(x, 0.0, z_a), 3).randf())
		_paint(TIMBER * 0.95)
		var knee := Vector3(x, float(rake.call(level)), z_a + dir_z * level)
		k.beam(M, Vector3(x, float(rake.call(0.2 * RUN)), z_a), knee, 0.075, 0.20, 0.008)
		k.beam(M, knee, Vector3(x, knee.y, z_a + dir_z * long), 0.069, 0.20, 0.008)
		_steel(1.0, 0.5, GALV * 0.85)
		for i in count + 1:
			var u := minf(RUN * float(i) + 0.04, long - 0.05)
			var at := Vector3(x + sx * 0.062, 0.0, z_a + dir_z * u)
			k.rod(S, Vector3(at.x, base.y - 0.05, at.z), Vector3(at.x, float(rake.call(u)) + 0.13, at.z), 0.024, -1.0, 6, true)

# A length of a bridge's deck, and of its rail, along x about the origin: what
# goes into the gap when one is washed out (roof_storm.gd). The rail lies flat,
# its top toward -z. `at` is where it stood, for what it is made of.
func deck_bit(len: float, key: int) -> void:
	k.frame = Transform3D.IDENTITY
	var h := Vector3(len * 0.5, 0.0, 0.0)
	_boards(-h, h, 2.5, key)
	_girders(-h, h)

func rail_bit(len: float, at: Vector3) -> void:
	k.frame = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -at)
	var h := Vector3(len * 0.5, 0.0, 0.0)
	_hoarding(at - h + Vector3.DOWN * 0.5, at + h + Vector3.DOWN * 0.5, Vector3.BACK)
	k.frame = Transform3D.IDENTITY

# What the gale strews about: a plank, or a sheet of tin. `alone`: about the
# origin, to be moved (its shade still from where it will lie).
func litter(size: Vector3, p: Vector3, rot: Vector3, tin: bool, alone := false) -> void:
	k.frame = Transform3D(Basis.IDENTITY, -p) if alone else Transform3D.IDENTITY
	var rng: RandomNumberGenerator = a.roll(p, 12)
	k.of(8.0 if tin else 7.0, rng.randf())
	_paint(Color(0.42, 0.44, 0.45) if tin else TIMBER * rng.randf_range(0.75, 1.1))
	k.box(M, size, Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))), p), 0.0 if tin else 0.006)
	k.frame = Transform3D.IDENTITY

# ---- where it all stands ----

# Two pictures of the block from over it for the decks (roof_deck.gdshader):
# how near something stands, and what is under a roof.
const EXTENT := Rect2(-70.0, -75.0, 170.0, 150.0)

func maps(m: ShaderMaterial) -> void:
	for e: Array in [["standing", stands, 0.10, 5], ["covered", roofed, -0.25, 2]]:
		var im := Image.create(1020, 900, false, Image.FORMAT_L8)
		for s: Array in e[1]:
			var c: Vector2 = s[0]
			var hx: float = maxf(s[1] + float(e[2]), 0.1)
			var hz: float = maxf(s[2] + float(e[2]), 0.1)
			var yaw: float = s[3]
			var turned := absf(sin(yaw * 2.0)) > 0.02
			if not turned:
				if absf(cos(yaw)) < 0.5:
					var t := hx
					hx = hz
					hz = t
				im.fill_rect(Rect2i(Vector2i(((c - Vector2(hx, hz) - EXTENT.position) * 6.0).round()), Vector2i((Vector2(hx, hz) * 12.0).round())), Color.WHITE)
			else:                                                         # askew: laid in small squares
				var n := maxi(1, ceili(maxf(hx, hz) / 0.25))
				var cell := minf(hx, hz) / float(maxi(1, ceili(minf(hx, hz) / 0.25)))
				for i in range(-n, n + 1):
					for j in range(-n, n + 1):
						var q := Vector2(float(i), float(j)) * 0.25
						if absf(q.x) <= hx and absf(q.y) <= hz:
							var w := c + Vector2(q.x * cos(yaw) + q.y * sin(yaw), -q.x * sin(yaw) + q.y * cos(yaw))
							im.fill_rect(Rect2i(Vector2i(((w - EXTENT.position) * 6.0).round()) - Vector2i.ONE, Vector2i(3, 3)), Color.WHITE)
		var by: int = e[3]
		im.resize(1020 / by, 900 / by, Image.INTERPOLATE_TRILINEAR)
		im.resize(510, 450, Image.INTERPOLATE_CUBIC)
		m.set_shader_parameter(e[0], ImageTexture.create_from_image(im))
	m.set_shader_parameter("extent", Vector4(EXTENT.position.x, EXTENT.position.y, EXTENT.size.x, EXTENT.size.y))

# A generator on a skid, running: what is left of the light up here is theirs.
func generator(p: Vector3, yaw: float) -> void:
	_block(Vector3(1.5, 0.95, 0.75), p + Vector3.UP * 0.475, yaw)
	var keep := k.frame
	k.frame = _at(p, yaw)
	_steel(2.0, 0.4, Color(0.45, 0.45, 0.45))
	for z: float in [-0.30, 0.30]:
		k.box(S, Vector3(1.56, 0.10, 0.08), _to(Vector3(0.0, 0.05, z)), 0.0)
	_steel(0.0, 0.45, Color(0.62, 0.44, 0.10))
	k.box(S, Vector3(0.82, 0.66, 0.62), _to(Vector3(-0.28, 0.46, 0.0)), 0.04)
	_steel(9.0, 0.4, Color(0.06, 0.06, 0.065), 0.7)
	for z: float in [-0.315, 0.315]:
		k.box(S, Vector3(0.56, 0.36, 0.01), _to(Vector3(-0.28, 0.48, z)), 0.0)
	_steel(0.0, 0.45, Color(0.62, 0.44, 0.10))
	for q in 6:
		for z: float in [-0.325, 0.325]:
			k.box(S, Vector3(0.56, 0.014, 0.03), _to(Vector3(-0.28, 0.33 + 0.06 * float(q), z)), 0.0)
	_steel(9.0, 0.4, Color(0.09, 0.09, 0.10))
	k.cyl(S, 0.24, 0.24, 0.52, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.42, 0.40, 0.0)), 14)
	_steel(0.0, 0.4, Color(0.30, 0.31, 0.32))
	k.box(S, Vector3(0.40, 0.24, 0.34), _to(Vector3(0.46, 0.76, 0.0)), 0.02)
	_steel(8.0, 0.9, Color(0.25, 1.0, 0.35))
	k.box(S, Vector3(0.012, 0.03, 0.03), _to(Vector3(0.665, 0.82, 0.08)), 0.0)
	_steel(2.0, 0.3, Color(0.4, 0.4, 0.4))
	k.tube(S, PackedVector3Array([Vector3(-0.55, 0.78, 0.18), Vector3(-0.55, 1.05, 0.18), Vector3(-0.62, 1.14, 0.18), Vector3(-0.78, 1.18, 0.18)]), 0.035, -1.0, 7)
	_steel(1.0, 0.4, GALV * 0.8)                                     # its cage
	for z: float in [-0.36, 0.36]:
		k.tube(S, PackedVector3Array([Vector3(-0.74, 0.08, z), Vector3(-0.74, 0.90, z), Vector3(-0.68, 0.96, z), Vector3(0.68, 0.96, z), Vector3(0.74, 0.90, z), Vector3(0.74, 0.08, z)]), 0.02, -1.0, 6)
	for x: float in [-0.68, 0.68]:
		k.rod(S, Vector3(x, 0.96, -0.36), Vector3(x, 0.96, 0.36), 0.02, -1.0, 6)
	k.frame = keep

# A landing pad: the lamps sunk round it (its ring and its H are painted by the
# roof's own shader).
func pad(p: Vector3, r: float) -> void:
	k.frame = _to(p)
	for q in 12:
		var t := TAU * float(q) / 12.0
		var c := Vector3(sin(t), 0.0, cos(t)) * (r + 0.75)
		_steel(5.0, 0.4, Color(0.35, 0.35, 0.36))
		k.turned(S, PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.13, 0.035), Vector2(0.0, 0.035)]), _to(c), 10)
		_steel(8.0, 0.0 if a.ty_hash(p + c) < 0.35 else 0.85, Color(0.45, 1.0, 0.60))
		k.turned(S, PackedVector2Array([Vector2(0.075, 0.035), Vector2(0.06, 0.07), Vector2(0.0, 0.08)]), _to(c), 8)
	k.frame = Transform3D.IDENTITY

# What holds up a stair hung off a wall: raking struts from the wall at `foot`
# to under its outer end at `head`, three metres across.
func props(head: Vector3, foot: Vector3) -> void:
	k.frame = Transform3D.IDENTITY
	_steel(2.0, 0.45, Color(0.48, 0.46, 0.45))
	for x: float in [-1.25, 0.0, 1.25]:
		var o := Vector3(x, 0.0, 0.0)
		k.beam(S, foot + o, head + o + Vector3.DOWN * 0.45, 0.14, 0.16, 0.0)
		k.beam(S, Vector3(foot.x, head.y - 0.38, foot.z) + o, head + o + Vector3.DOWN * 0.38, 0.12, 0.16, 0.0)
		k.beam(S, Vector3(foot.x, lerpf(foot.y, head.y, 0.05), foot.z) + o, Vector3(foot.x, head.y - 0.38, lerpf(foot.z, head.z, 0.5)) + o, 0.08, 0.10, 0.0)
	k.beam(S, head + Vector3(-1.6, -0.24, -0.1), head + Vector3(1.6, -0.24, -0.1), 0.16, 0.16, 0.0)
