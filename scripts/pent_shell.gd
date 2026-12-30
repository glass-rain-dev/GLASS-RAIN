extends RefCounted
# ---------------------------------------------------------------------------
# The Penthouse's shell (pent_art.gd says where it all stands): what is solid of
# it, its floors and walls and ceilings, the ways through them, the glass all
# round it and the round hall in the middle. Each room draws its own side of
# its own walls, so a room out of sight is not drawn at all; the ways between
# them belong to neither (`WAY`).
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/pent_kit.gd")

const WAY := 20                       # the room the doorways are drawn in: always there
const TY := [[2, 4, 7, 9, 12, 13, 15, 17, 18], [1, 3, 5, 8, 9, 11, 12]]      # the bays the typhoon has blown in: the north glass's, the east's
const POOL := Rect2(32.0, -19.5, 14.0, 8.0)
const POOL_DEEP := 1.1
const LIFTS := Rect2(-6.6, 31.6, 13.2, 3.3)
const PORTALS := [-38.0, -28.0, -17.5, -7.5, 7.5, 17.5, 28.0, 38.0]

# what the rooms are done in
const IVORY := Color(0.80, 0.745, 0.65)
const STONE := Color(0.80, 0.71, 0.58)
const BLACK := Color(0.155, 0.150, 0.145)
const GREEN := Color(0.17, 0.29, 0.235)
const BRASS := Color(0.86, 0.68, 0.40)
const BRONZE := Color(0.46, 0.36, 0.26)
const ROSE := Color(0.41, 0.285, 0.215)      # rosewood
const WALNUT := Color(0.44, 0.34, 0.25)
const EBONY := Color(0.20, 0.165, 0.145)
const OXBLOOD := Color(0.42, 0.075, 0.07)
const PRUSSIAN := Color(0.20, 0.32, 0.45)
const GOLD := Color(0.93, 0.74, 0.40)
const SILVER := Color(0.62, 0.64, 0.68)
const TEAL := Color(0.16, 0.38, 0.38)
const PLUM := Color(0.30, 0.10, 0.17)
const WARM := Color(1.0, 0.835, 0.64)         # a lamp's light
const COOL := Color(0.72, 0.84, 1.0)
const SHADE_LAMP := Color(1.0, 0.88, 0.70)

var art: RefCounted
var kit: Kit

func _init(a: RefCounted) -> void:
	art = a
	kit = a.kit

func all() -> void:
	_solids()
	_shades()
	_floors()
	_foyer()
	_gallery()
	_halls()
	_round()
	_library()
	_lounge()
	_dining()
	_kitchen()
	_study()
	_club()
	_bedroom()
	_pool()
	_small()
	_doors()
	_glass()

# ---- what is solid ----

func _cuts(boxes: Array, x0: float, x1: float, z0: float, z1: float) -> Array[Rect2]:
	# what is left of a floor with holes in it, in as few pieces as it goes
	var xs: Array[float] = [x0, x1]
	var zs: Array[float] = [z0, z1]
	for r: Rect2 in boxes:
		xs.append_array([r.position.x, r.end.x])
		zs.append_array([r.position.y, r.end.y])
	xs.sort()
	zs.sort()
	var out: Array[Rect2] = []
	for j in zs.size() - 1:
		if zs[j + 1] - zs[j] < 0.01:
			continue
		var from := INF
		for i in xs.size():
			var open := i == xs.size() - 1
			if not open:
				var c := Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5)
				for r: Rect2 in boxes:
					open = open or r.has_point(c)
			if open and from < INF:
				if xs[i] - from > 0.01:
					out.append(Rect2(from, zs[j], xs[i] - from, zs[j + 1] - zs[j]))
				from = INF
			elif not open and from == INF:
				from = xs[i]
	return out

func _piece(w: Array, a: float, b: float, y0: float, y1: float, dark: bool) -> void:
	if b - a < 0.02 or y1 - y0 < 0.02:
		return
	var t := float(w[2]) - (0.16 if dark else 0.0)
	var c := Vector3((a + b) * 0.5, (y0 + y1) * 0.5, float(w[1]))
	var s := Vector3(b - a, y1 - y0, t)
	if w[0] == "z":
		c = Vector3(c.z, c.y, c.x)
		s = Vector3(s.z, s.y, s.x)
	if dark:
		art.shade(s, c)
	else:
		art.solid(s, c)

# The plan of a piece of the round wall, from one angle to the next: `out` 0 at
# its inner face and 1 at its outer (their doors are as wide as each other, so
# not at the same angles).
func _ring() -> Array:
	var out: Array = []
	var d0 := asin(1.3 / float(art.RING))
	var d1 := asin(1.3 / float(art.RING_OUT))
	var w := asin(float(art.HALL) / float(art.RING))
	for q in 4:
		var o := PI * 0.5 * float(q)
		for s: Array in [[-w, w, -w, w, 6, 4.6], [w, PI * 0.25 - d0, w, PI * 0.25 - d1, 3, 0.0], [PI * 0.25 - d0, PI * 0.25 + d0, PI * 0.25 - d1, PI * 0.25 + d1, 2, art.DOOR], [PI * 0.25 + d0, PI * 0.5 - w, PI * 0.25 + d1, PI * 0.5 - w, 3, 0.0]]:
			for k in int(s[4]):
				var u := float(k) / float(s[4])
				var v := float(k + 1) / float(s[4])
				var i0 := Vector2.from_angle(o + lerpf(s[0], s[1], u)) * float(art.RING)
				var i1 := Vector2.from_angle(o + lerpf(s[0], s[1], v)) * float(art.RING)
				var o0 := Vector2.from_angle(o + lerpf(s[2], s[3], u)) * float(art.RING_OUT)
				var o1 := Vector2.from_angle(o + lerpf(s[2], s[3], v)) * float(art.RING_OUT)
				out.append([PackedVector2Array([i0, i1, o1, o0]), float(s[5])])
	return out

func _prism(plan: PackedVector2Array, y0: float, y1: float) -> void:
	var c := PackedVector3Array()
	for p in plan:
		c.append(Vector3(p.x, y0, p.y))
		c.append(Vector3(p.x, y1, p.y))
	art.fk.collide_hull(c)

func _solids() -> void:
	var top: float = art.TOP
	for w: Array in art.WALLS:
		var g: Array = (w[5] as Array).duplicate()
		g.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var at := float(w[3])
		for o: Array in g:
			_piece(w, at, float(o[0]) - float(o[1]), 0.0, top, false)
			_piece(w, float(o[0]) - float(o[1]), float(o[0]) + float(o[1]), float(o[2]), top, false)
			at = float(o[0]) + float(o[1])
		_piece(w, at, float(w[4]), 0.0, top, false)
	for r: Array in _ring():
		_prism(r[0], float(r[1]), 12.4)
	# the roof, the pod's holes left in it (each hole's own piece is its own: `_plug`)
	var over: Array = [Rect2(-9.5, -9.5, 19.0, 19.0)]
	over.append_array(art.HOLES)
	for r in _cuts(over, -50.6, 50.6, -35.6, 35.6):
		art.solid(Vector3(r.size.x, 0.6, r.size.y), Vector3(r.get_center().x, top + 0.3, r.get_center().y))
	for q in 4:
		var c := Vector2(9.5, 9.5).rotated(PI * 0.5 * float(q))
		for k in 6:
			var a := PI * 0.5 * (float(q) + float(k) / 6.0)
			_prism(PackedVector2Array([c, Vector2.from_angle(a) * 9.5, Vector2.from_angle(a + PI / 12.0) * 9.5]), top, top + 0.6)
	art.solid(Vector3(20.0, 0.5, 20.0), Vector3(0.0, 12.65, 0.0))
	# the floor, and the pool sunk in it
	for r in _cuts([POOL], -50.6, 50.6, -35.6, 35.6):
		art.solid(Vector3(r.size.x, 1.6, r.size.y), Vector3(r.get_center().x, -0.8, r.get_center().y))
	art.solid(Vector3(POOL.size.x, 0.5, POOL.size.y), Vector3(POOL.get_center().x, -POOL_DEEP - 0.25, POOL.get_center().y))
	# the glass, whole or blown in (nobody goes out of it either way)
	for sg: float in [-1.0, 1.0]:
		art.solid(Vector3(0.3, 7.2, 70.6), Vector3(50.15 * sg, 3.6, 0.0), "glass")
		art.solid(Vector3(100.6, 7.2, 0.3), Vector3(0.0, 3.6, 35.15 * sg), "glass")
	# the ceilings that hang lower than the roof
	art.solid(Vector3(6.8, 2.4, 15.6), Vector3(0.0, 5.8, 16.7))
	art.solid(Vector3(6.8, 2.4, 17.6), Vector3(0.0, 5.8, -17.7))
	art.solid(Vector3(42.0, 2.4, 6.8), Vector3(-29.0, 5.8, 0.0))
	art.solid(Vector3(42.0, 2.4, 6.8), Vector3(29.0, 5.8, 0.0))

func _shades() -> void:
	var top: float = art.TOP
	for w: Array in art.WALLS:
		var g: Array = (w[5] as Array).duplicate()
		g.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var at := float(w[3])
		for o: Array in g:
			_piece(w, at, float(o[0]) - float(o[1]), 0.0, top, true)
			_piece(w, float(o[0]) - float(o[1]), float(o[0]) + float(o[1]), float(o[2]), top, true)
			at = float(o[0]) + float(o[1])
		_piece(w, at, float(w[4]), 0.0, top, true)
	kit.room = art.OUTSIDE
	for r: Array in _ring():
		kit.block(Kit.SHADE, kit.grown(_other_way(r[0]), -0.08), float(r[1]), 10.2)
	var over: Array = [Rect2(-9.5, -9.5, 19.0, 19.0)]
	over.append_array(art.HOLES)
	for r in _cuts(over, -50.2, 50.2, -35.2, 35.2):
		art.shade(Vector3(r.size.x, 0.4, r.size.y), Vector3(r.get_center().x, top + 0.32, r.get_center().y))
	for q in 4:
		var c := Vector2(9.7, 9.7).rotated(PI * 0.5 * float(q))
		for k in 6:
			var a := PI * 0.5 * (float(q) + float(k) / 6.0)
			kit.block(Kit.SHADE, _other_way(PackedVector2Array([c, Vector2.from_angle(a) * 9.4, Vector2.from_angle(a + PI / 12.0) * 9.4])), top + 0.12, top + 0.52)

# (a thing's own plan, its outside on your right as you go round it)
static func _other_way(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	if not Geometry2D.is_polygon_clockwise(q):
		q.reverse()
	return q

# ---- laid by the room ----

func _in(room: int) -> void:
	kit.room = room
	kit.frame = Transform3D()
	kit.heavy = false
	kit.small = false

func _wall(room: int, low: float, top: float, k: int, c: Color, chance := 0.5, sides: Array = []) -> void:
	var p: Array = art.plan_of(room)
	kit.use(k, c, chance)
	kit.wall(Kit.SOLID, p[0], top, low, art.ways_of(room), p[1], sides)

func _trim(room: int, y: float, sec: PackedVector2Array, k: int, c: Color, sides: Array = [], cut := true) -> void:
	var p: Array = art.plan_of(room)
	kit.use(k, c, 0.4)
	kit.trim(Kit.SOLID, p[0], sec, y, art.ways_of(room) if cut else [], p[1], sides)

func _lid(room: int, y: float, k: int, c: Color, hole := Rect2()) -> void:
	kit.use(k, c, 0.5)
	kit.sheet(Kit.SOLID, art.plan_of(room)[0], y, true, hole)

# A skirting `h` tall: a flat face, a bead and a hollow over it.
static func skirt(h: float, out := 0.06) -> PackedVector2Array:
	return PackedVector2Array([Vector2(out, 0.0), Vector2(out, h - 0.075), Vector2(out * 0.55, h - 0.06), Vector2(out * 0.62, h - 0.035), Vector2(out * 0.35, h - 0.01), Vector2(0.0, h)])

# A cornice hung `h` down the wall and `w` out over the room.
static func cornice(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, -h), Vector2(w * 0.12, -h * 0.98), Vector2(w * 0.12, -h * 0.84), Vector2(w * 0.20, -h * 0.80), Vector2(w * 0.24, -h * 0.62), Vector2(w * 0.36, -h * 0.44),
		Vector2(w * 0.56, -h * 0.30), Vector2(w * 0.60, -h * 0.22), Vector2(w * 0.86, -h * 0.20), Vector2(w * 0.88, -h * 0.06), Vector2(w, -h * 0.04), Vector2(w, 0.0)])

static func fillet(h: float, out: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, 0.0), Vector2(out, 0.0), Vector2(out, h), Vector2(0.0, h)])

# A ledge with a line of light hidden along the back of it: `y` its top, `w` how
# far out, the wall over it lit up to `up` metres.
func _cove(plan: PackedVector2Array, y: float, w: float, up: float, c: Color, body: Array, strength := 1.0, soft := PackedByteArray(), sides: Array = []) -> void:
	kit.use(body[0], body[1], 0.5)
	kit.trim(Kit.SOLID, plan, PackedVector2Array([Vector2(0.0, -0.36), Vector2(w * 0.22, -0.34), Vector2(w * 0.30, -0.24), Vector2(w * 0.62, -0.15), Vector2(w * 0.66, -0.10), Vector2(w, -0.10), Vector2(w, 0.05), Vector2(w - 0.05, 0.05), Vector2(w - 0.05, -0.05), Vector2(0.0, -0.05)]), y, [], soft, sides)
	kit.use(2, c, strength)
	kit.trim(Kit.GLOW, plan, PackedVector2Array([Vector2(0.004, -0.05), Vector2(0.004, up)]), y, [], soft, sides, PackedFloat32Array([0.0, up + 0.05]))

# A tray let up into a ceiling: from `y` to `top` over a plan, a cove round its
# foot and `k` its own ceiling (unless `open`). The plan as a room's.
func _tray(plan: PackedVector2Array, y: float, top: float, rim: Array, side: Array, over: Array, glow: float, open := false) -> void:
	kit.use(side[0], side[1], 0.5)
	kit.wall(Kit.SOLID, plan, top, y)
	if glow > 0.0:
		_cove(plan, y + 0.14, 0.26, top - y - 0.14, side[1], rim, glow)
	else:
		kit.use(rim[0], rim[1], 0.5)
		kit.trim(Kit.SOLID, plan, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.10, -0.02), Vector2(0.10, 0.10), Vector2(0.03, 0.14), Vector2(0.0, 0.14)]), y)
	if not open:
		kit.use(over[0], over[1], 0.5)
		kit.sheet(Kit.SOLID, plan, top, true)

# What is over a place the pod comes in at: laid by `build` with a kit of its
# own, under the node main.gd frees as it comes through, and solid; the broken
# edge of the roof round it is there underneath all the while.
func _plug(at: int, low: float, build: Callable) -> void:
	var r: Rect2 = art.HOLES[at]
	var top: float = art.TOP
	var plan := kit.hall(r.position.x, r.end.x, r.position.y, r.end.y)
	var keep := kit
	var node: Node3D
	if art.main.has_method("_hole_begin"):
		art.main.call("_hole_begin", r, low)
		node = (art.main.get("_holes") as Array).back()["node"]
	else:
		node = Node3D.new()
		art.nav.add_child(node)
	# the roof as it is once that has gone: broken concrete, its rods, the plaster hanging
	var room := kit.room
	# (it lies back of the ceiling's edge, where the ceiling hides it)
	var torn := kit.grown(plan, -0.42)
	kit.use(Kit.CONCRETE, Color(0.40, 0.385, 0.36), 0.5)
	kit.wall(Kit.SOLID, torn, art.ROOF + 0.5, low + 0.01)
	var rng: RandomNumberGenerator = art.roll(Vector3(r.position.x, 7.0, r.position.y), 3)
	for i in 4:
		var a := torn[i]
		var b := torn[(i + 1) % 4]
		var n := kit.outward(plan, i)
		var len := a.distance_to(b)
		var s := 0.35
		while s < len - 0.3:
			var p := a.lerp(b, s / len)
			var out := rng.randf_range(0.10, 0.40)
			var y := top + rng.randf_range(0.12, 0.5)
			kit.use(Kit.IRON, Color(0.34, 0.24, 0.17), rng.randf())
			kit.tube(Kit.SOLID, PackedVector3Array([Vector3(p.x, y, p.y), Vector3(p.x + n.x * out * 0.6, y - 0.03, p.y + n.y * out * 0.6),
				Vector3(p.x + n.x * out, y - rng.randf_range(0.05, 0.4), p.y + n.y * out)]), 0.013, 0.013, 5)
			s += rng.randf_range(0.22, 0.75)
	for q in 26:
		var i := rng.randi() % 4
		var p := torn[i].lerp(torn[(i + 1) % 4], rng.randf_range(0.04, 0.96)) + kit.outward(plan, i) * rng.randf_range(0.0, 0.06)
		kit.broken(Kit.CONCRETE, Color(0.44, 0.42, 0.39), Vector3(rng.randf_range(0.3, 0.62), rng.randf_range(0.2, 0.5), rng.randf_range(0.2, 0.44)), Vector3(p.x, low + rng.randf_range(0.3, 0.8), p.y), rng)
	kit = Kit.new()
	kit.mats = art.mats
	kit.room = room
	art.kit = kit
	art.over = node
	build.call(plan)
	art.over = null
	art.kit = keep
	art.plugs.append([kit, node])
	kit = keep
	# and what stops you, and the light
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(r.size.x, art.ROOF - low, r.size.y)
	cs.shape = bs
	cs.position = Vector3(r.get_center().x, (art.ROOF + low) * 0.5, r.get_center().y)
	body.add_child(cs)
	node.add_child(body)
	var dark := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r.size.x, 0.4, r.size.y)
	dark.mesh = bm
	dark.position = Vector3(r.get_center().x, top + 0.32, r.get_center().y)
	bm.material = art.mats[Kit.SOLID]          # (what main.gd `_open_hole` scatters round the pod is made of this)
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.add_child(dark)

# ---- the floors ----

func _floors() -> void:
	var f := {
		art.FOYER: [0, BLACK], art.GALLERY: [7, Color(0.76, 0.71, 0.62)], art.ROUND: [1, Color(0.13, 0.13, 0.13)],
		art.NORTH: [8, Color(0.36, 0.33, 0.29)], art.SOUTH: [8, Color(0.36, 0.33, 0.29)], art.WEST: [8, Color(0.36, 0.33, 0.29)], art.EAST: [8, Color(0.36, 0.33, 0.29)],
		art.LIBRARY: [2, Color(0.46, 0.335, 0.235)], art.LOUNGE: [2, Color(0.42, 0.315, 0.235)], art.DINING: [3, Color(0.25, 0.185, 0.155)],
		art.KITCHEN: [4, Color.WHITE], art.STUDY: [3, Color(0.33, 0.24, 0.18)], art.CLUB: [5, Color(0.33, 0.085, 0.105)], art.BEDROOM: [5, Color(0.58, 0.62, 0.69)],
		art.POOL: [6, Color(0.70, 0.665, 0.60)], art.PANTRY: [4, Color.WHITE], art.COLD: [4, Color.WHITE], art.DRESSING: [5, Color(0.56, 0.54, 0.52)], art.BAR: [3, Color(0.25, 0.175, 0.14)],
	}
	for room: int in f:
		_in(room)
		kit.use(f[room][0], f[room][1], 0.0)
		kit.sheet(Kit.FLOOR, art.plan_of(room)[0], 0.0, false, POOL if room == art.POOL else Rect2())
	# in each doorway, a slab of the foyer's marble between two strips of brass
	_in(WAY)
	for w: Array in art.ways:
		var at: Vector2 = w[0]
		var h := float(w[1])
		var t := float(w[4]) * 0.5 + 0.012          # (over the floors' edges either side, or there is a crack of the night along them)
		var b := Rect2(at.x - h, at.y - t, h * 2.0, t * 2.0) if w[5] == "x" else Rect2(at.x - t, at.y - h, t * 2.0, h * 2.0)
		kit.use(Kit.NERO, BLACK, fposmod(at.x * 0.13 + at.y * 0.31, 1.0))
		kit.sheet(Kit.SOLID, kit.hall(b.position.x, b.end.x, b.position.y, b.end.y), 0.004)
		for e: float in [-1.0, 1.0]:
			if w[5] == "x":
				_lip(Vector2(b.position.x, at.y + t * e), Vector2(b.end.x, at.y + t * e), Vector2(0.0, e))
			else:
				_lip(Vector2(at.x + t * e, b.position.y), Vector2(at.x + t * e, b.end.y), Vector2(e, 0.0))
	for q in 4:
		var a := PI * (0.25 + 0.5 * float(q))
		var u := Vector2.from_angle(a)
		var v := Vector2(-u.y, u.x)
		var r0: float = sqrt(float(art.RING) * float(art.RING) - 1.69)
		var r1: float = sqrt(float(art.RING_OUT) * float(art.RING_OUT) - 1.69)
		kit.use(Kit.NERO, BLACK, 0.3 * float(q))
		kit.sheet(Kit.SOLID, PackedVector2Array([u * (r0 - 0.012) - v * 1.3, u * (r1 + 0.012) - v * 1.3, u * (r1 + 0.012) + v * 1.3, u * (r0 - 0.012) + v * 1.3]), 0.004)
		_lip(u * (r0 - 0.012) - v * 1.3, u * (r0 - 0.012) + v * 1.3, -u)
		_lip(u * (r1 + 0.012) - v * 1.3, u * (r1 + 0.012) + v * 1.3, u)

# The edge of a slab laid a hair over the floor: shut, or from across the room it
# is a line of the night.
func _lip(a: Vector2, b: Vector2, n: Vector2) -> void:
	kit.facet(Kit.SOLID, Vector3(a.x, -0.02, a.y), Vector3(b.x, -0.02, b.y), Vector3(b.x, 0.004, b.y), Vector3(a.x, 0.004, a.y), Vector3(n.x, 0.0, n.y),
		Vector2(0.0, 0.024), Vector2(a.distance_to(b), 0.024), Vector2(a.distance_to(b), 0.0), Vector2(0.0, 0.0))

# ---- the foyer: a hundred metres of black marble and pale stone, end to end ----

func _foyer() -> void:
	_in(art.FOYER)
	_wall(art.FOYER, 0.0, 7.0, Kit.TRAVERTINE, STONE, 0.3, [0])
	_trim(art.FOYER, 0.0, skirt(0.62, 0.07), Kit.NERO, BLACK, [0])
	_trim(art.FOYER, 0.62, fillet(0.03, 0.045), Kit.BRASS, BRASS, [0])
	_trim(art.FOYER, 4.95, fillet(0.045, 0.05), Kit.BRASS, BRASS, [0])
	_trim(art.FOYER, 5.10, fillet(0.045, 0.05), Kit.BRASS, BRASS, [0])
	var hole: Rect2 = art.HOLES[2]
	var last: float = -art.W
	for i in PORTALS.size() + 1:
		var x: float = PORTALS[i] if i < PORTALS.size() else art.W
		var x0 := last + (0.0 if i == 0 else 0.62)
		var x1 := x - (0.0 if i == PORTALS.size() else 0.62)
		if i < PORTALS.size():
			_portal(x)
		# the ceiling of the bay: a tray, light welling up round it
		var t := Rect2(x0 + 0.9, 26.1, x1 - x0 - 1.8, 7.7)
		if i == 0:
			t = hole
		var bay := kit.hall(x0, x1, 25.1, art.D)
		kit.use(Kit.PLASTER, IVORY, 0.5)
		kit.sheet(Kit.SOLID, bay, 6.45, true, t)
		if i == 0:
			_plug(2, 6.45, func(p: PackedVector2Array) -> void: _tray(p, 6.45, 7.05, [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], 0.9))
		else:
			_tray(kit.hall(t.position.x, t.end.x, t.position.y, t.end.y), 6.45, 7.05, [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], 0.9)
		last = x
	_lifts()

# A pier of black marble against the wall, a fluted column before the glass, and
# the beam between them.
func _portal(x: float) -> void:
	var z0 := 25.1
	kit.heavy = true
	kit.use(Kit.NERO, BLACK, fposmod(x * 0.37, 1.0))
	var pier := kit.rect(x, z0 + 0.28, 1.10, 0.56)
	kit.block(Kit.SOLID, pier, 0.0, 6.0, false, false)
	kit.use(Kit.BRASS, BRASS, 0.5)
	for sx: float in [-0.34, 0.34]:
		kit.box(Kit.SOLID, Vector3(0.035, 5.1, 0.03), Transform3D(Basis.IDENTITY, Vector3(x + sx, 3.2, z0 + 0.57)), 0.008)
	kit.band(Kit.SOLID, pier, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.02), Vector2(0.05, 0.09), Vector2(0.0, 0.11)]), 5.86)
	art.solid(Vector3(1.10, 6.0, 0.56), Vector3(x, 3.0, z0 + 0.28))
	_column(Vector3(x, 0.0, 33.55), 0.46, 6.0, Kit.NERO, BLACK)
	kit.heavy = true
	kit.use(Kit.NERO, BLACK, fposmod(x * 0.21, 1.0))
	kit.box(Kit.SOLID, Vector3(1.24, 1.05, art.D - z0), Transform3D(Basis.IDENTITY, Vector3(x, 6.52, (z0 + float(art.D)) * 0.5)), 0.03)
	kit.use(Kit.BRASS, BRASS, 0.5)
	for sx: float in [-0.625, 0.625]:
		kit.box(Kit.SOLID, Vector3(0.03, 0.05, art.D - z0), Transform3D(Basis.IDENTITY, Vector3(x + sx, 6.12, (z0 + float(art.D)) * 0.5)), 0.008)
	kit.heavy = false

# A fluted column, its foot and head turned; solid.
func _column(at: Vector3, r: float, h: float, k: int, c: Color, metal := BRASS) -> void:
	kit.heavy = true
	var f := Transform3D(Basis.IDENTITY, at)
	kit.use(k, c, fposmod(at.x * 0.31 + at.z * 0.17, 1.0))
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 1.42, 0.0), Vector2(r * 1.42, 0.16), Vector2(r * 1.34, 0.20), Vector2(r * 1.30, 0.26), Vector2(r * 1.16, 0.30)]), f, 28)
	kit.shaft(Kit.SOLID, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.36, 0.0)), r, r * 0.93, h - 0.86, 20, r * 0.075)
	kit.use(Kit.BRASS, metal, 0.5)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 1.16, 0.28), Vector2(r * 1.20, 0.30), Vector2(r * 1.20, 0.36), Vector2(r * 1.04, 0.40)]), f, 28)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(r * 0.94, h - 0.52), Vector2(r * 1.10, h - 0.50), Vector2(r * 1.10, h - 0.44), Vector2(r * 1.0, h - 0.42), Vector2(r * 1.02, h - 0.32), Vector2(r * 1.22, h - 0.12), Vector2(r * 1.36, h - 0.07), Vector2(r * 1.36, h)]), f, 28)
	kit.heavy = false
	art.fk.collide_cyl(r * 1.12, h, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h * 0.5, 0.0)))

# The lifts: a block of black marble standing against the glass, square on to
# the way in, three pairs of bronze doors in it.
func _lifts() -> void:
	var c := LIFTS.get_center()
	var plan := kit.rect(c.x, c.y, LIFTS.size.x, LIFTS.size.y)
	art.solid(Vector3(LIFTS.size.x, 7.0, LIFTS.size.y), Vector3(c.x, 3.5, c.y))
	art.shade(Vector3(LIFTS.size.x - 0.2, 7.0, LIFTS.size.y - 0.2), Vector3(c.x, 3.5, c.y))
	kit.use(Kit.NERO, BLACK, 0.62)
	kit.walls(Kit.SOLID, plan, 6.45, 0.0)
	kit.use(Kit.BRASS, BRASS, 0.5)
	kit.band(Kit.SOLID, plan, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.09, 0.03), Vector2(0.09, 0.14), Vector2(0.03, 0.2), Vector2(0.0, 0.2)]), 5.6)
	kit.band(Kit.SOLID, plan, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.05, 0.05), Vector2(0.0, 0.05)]), 0.5)
	for q in 3:
		var x := (float(q) - 1.0) * 4.1
		var at := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(x, 0.0, LIFTS.position.y))
		kit.use(Kit.BRASS, BRASS, 0.3)
		kit.surround(Kit.SOLID, at, 1.15, 3.3, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.10), Vector2(0.10, 0.10), Vector2(0.13, 0.07), Vector2(0.24, 0.07), Vector2(0.27, 0.0)]))
		for sx: float in [-1.0, 1.0]:
			_lift_door(at * Transform3D(Basis.IDENTITY, Vector3(0.575 * sx, 0.0, 0.02)), sx)
		# the pointer over it, on a half circle
		kit.use(Kit.BRASS, BRASS, 0.6)
		for k in 13:
			var a := PI * float(k) / 12.0
			kit.box(Kit.SOLID, Vector3(0.018, 0.10 if k % 3 == 0 else 0.055, 0.02), at * Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(cos(a) * 0.52, 4.0 + sin(a) * 0.52, 0.02)), 0.0)
		kit.beam(Kit.SOLID, at * Vector3(0.0, 4.0, 0.035), at * Vector3(cos(1.1 + float(q) * 0.6) * 0.46, 4.0 + sin(1.1 + float(q) * 0.6) * 0.46, 0.035), 0.03, 0.012, 0.0)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.07, 0.04), Vector2(0.0, 0.06)]), at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 4.0, 0.0)), 14)
	for x: float in [-6.12, -2.05, 2.05, 6.12]:
		_torch_leaf(Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(x, 2.55, LIFTS.position.y)))

# One leaf of a lift's doors: bronze, a palm of rays standing up it.
func _lift_door(at: Transform3D, sx: float) -> void:
	kit.use(Kit.BRONZE, Color(0.66, 0.53, 0.38), 0.4 + 0.1 * sx)
	kit.card(Kit.SOLID, at, 1.14, 3.3)
	kit.use(Kit.BRASS, BRASS, 0.5)
	var o := Vector3(-0.57 * sx, 0.12, 0.0)
	for k in 7:
		var a := deg_to_rad(8.0 + 13.0 * float(k))
		var d := Vector3(cos(a) * sx, sin(a), 0.0)
		var len := minf(1.08 / maxf(absf(d.x), 0.001), 3.05 / maxf(d.y, 0.001))
		kit.beam(Kit.SOLID, at * (o + d * 0.42), at * (o + d * len), 0.026, 0.022, 0.006, at.basis.z)
	for r: float in [0.40, 0.78, 1.10, 2.0]:
		var pts := PackedVector3Array()
		for k in 13:
			var a := deg_to_rad(90.0 * float(k) / 12.0)
			var p := Vector3(cos(a) * r * sx, sin(a) * r, 0.008)
			if absf(p.x) <= 1.1:
				pts.append(at * (o + p))
		kit.tube(Kit.SOLID, pts, 0.014, 0.014, 5)
	kit.beam(Kit.SOLID, at * Vector3(-0.565 * sx, 0.0, 0.01), at * Vector3(-0.565 * sx, 3.3, 0.01), 0.02, 0.03, 0.0, at.basis.z)

# ---- the gallery ----

func _gallery() -> void:
	_in(art.GALLERY)
	_wall(art.GALLERY, 0.0, 7.0, Kit.PLASTER, Color(0.78, 0.755, 0.70), 0.2, [2])
	_trim(art.GALLERY, 0.0, fillet(0.24, 0.03), Kit.BRONZE, BRONZE, [2])
	_trim(art.GALLERY, 5.1, fillet(0.05, 0.04), Kit.BRONZE, BRONZE, [2])
	# overhead: beams across it, and between them panes of opal glass with the light behind them
	var x: float = -art.W
	var n := 0
	while x < art.W - 0.1:
		var x1: float = minf(x + 4.985, art.W)
		var mid := (x + x1) * 0.5
		kit.use(Kit.PLASTER, IVORY, 0.4)
		var bay := kit.hall(x, x1, -art.D, -27.1)
		var t := Rect2(x + 0.55, -33.2, x1 - x - 1.1, 4.5)
		kit.sheet(Kit.SOLID, bay, 6.6, true, t)
		var tray := kit.hall(t.position.x, t.end.x, t.position.y, t.end.y)
		kit.wall(Kit.SOLID, tray, 6.95, 6.592)              # (a hair past the plaster: edge to edge there was a line of night between them)
		var out: bool = art.dark(Vector3(mid, 6.0, -31.0), 0.5)
		kit.use(3, Color(1.0, 0.90, 0.74), 0.0 if out else 0.62)
		kit.sheet(Kit.GLOW, tray, 6.93, true)
		kit.use(Kit.BRONZE, BRONZE, 0.5)
		for k in 4:
			var xx := t.position.x + t.size.x * float(k) / 3.0
			kit.box(Kit.SOLID, Vector3(0.05, 0.09, t.size.y), Transform3D(Basis.IDENTITY, Vector3(xx, 6.88, -30.95)), 0.0)
		for k in 4:
			kit.box(Kit.SOLID, Vector3(t.size.x, 0.09, 0.05), Transform3D(Basis.IDENTITY, Vector3(mid, 6.88, t.position.y + t.size.y * float(k) / 3.0)), 0.0)
		kit.use(Kit.PLASTER, IVORY, 0.4)
		if n > 0:
			kit.box(Kit.SOLID, Vector3(0.42, 0.45, 7.75), Transform3D(Basis.IDENTITY, Vector3(x, 6.42, -30.97)), 0.03)
		x = x1
		n += 1

# ---- the four halls off the round one ----

func _halls() -> void:
	for h: Array in [[art.NORTH, [1, 3], Vector3(0.0, 0.0, -17.8), 17.0, true], [art.SOUTH, [1, 3], Vector3(0.0, 0.0, 16.8), 15.0, true], [art.WEST, [0, 2], Vector3(-29.575, 0.0, 0.0), 40.55, false], [art.EAST, [0, 2], Vector3(29.575, 0.0, 0.0), 40.55, false]]:
		var room: int = h[0]
		_in(room)
		_wall(room, 0.42, 3.72, Kit.VENEER, ROSE, 0.1 * float(room), h[1])
		_wall(room, 3.72, 4.6, Kit.PLASTER, IVORY, 0.3, h[1])
		_trim(room, 0.0, skirt(0.42, 0.06), Kit.NERO, BLACK, h[1])
		_trim(room, 0.42, fillet(0.03, 0.035), Kit.BRASS, BRASS, h[1])
		_trim(room, 3.69, fillet(0.05, 0.05), Kit.BRASS, BRASS, h[1])
		var plan: PackedVector2Array = art.plan_of(room)[0]
		var ways: Array = art.ways_of(room)
		# the light: a ledge down either side, the ceiling lit off it and coming down to it in a curve
		var f := Transform3D(Basis(Vector3.UP, 0.0 if h[4] else PI * 0.5), h[2])
		var L := float(h[3])
		kit.frame = f
		for sg: float in [-1.0, 1.0]:
			kit.use(Kit.PLASTER, IVORY, 0.4)
			var sec := PackedVector2Array([Vector2(3.4, 3.92), Vector2(3.10, 3.92), Vector2(2.98, 3.98), Vector2(2.92, 4.10), Vector2(2.92, 4.18), Vector2(2.98, 4.18)])
			for q in sec.size() - 1:
				var a := Vector3(sec[q].x * sg, sec[q].y, -L * 0.5)
				var b := Vector3(sec[q + 1].x * sg, sec[q + 1].y, -L * 0.5)
				var e := Vector3(0.0, 0.0, L)
				var nn := Vector3(-sg * absf(sec[q + 1].y - sec[q].y), -absf(sec[q].x - sec[q + 1].x), 0.0).normalized()
				kit.facet(Kit.SOLID, a, b, b + e, a + e, nn, Vector2(0, sec[q].x), Vector2(0, sec[q + 1].x), Vector2(L, sec[q + 1].x), Vector2(L, sec[q].x))
			kit.use(2, IVORY, 0.85)
			var run := 0.0
			for q in 8:
				var a0 := PI * 0.5 * float(q) / 8.0
				var a1 := PI * 0.5 * float(q + 1) / 8.0
				var p0 := Vector3((3.40 - (1.0 - cos(a0)) * 1.5) * sg, 4.05 + sin(a0) * 0.55, -L * 0.5)
				var p1 := Vector3((3.40 - (1.0 - cos(a1)) * 1.5) * sg, 4.05 + sin(a1) * 0.55, -L * 0.5)
				var e := Vector3(0.0, 0.0, L)
				var s := p0.distance_to(p1)
				kit.facet(Kit.GLOW, p0, p1, p1 + e, p0 + e, Vector3(-sg * (p1.y - p0.y), -absf(p1.x - p0.x), 0.0).normalized(), Vector2(0, run), Vector2(0, run + s), Vector2(L, run + s), Vector2(L, run))
				run += s
		# each end of it, as it is seen from the room it opens to: the ledges shut, and black marble filling the corners over the curve
		for e: float in [-1.0, 1.0]:
			for sg: float in [-1.0, 1.0]:
				var z := L * 0.5 * e
				var ledge := PackedVector3Array()
				for p: Vector2 in [Vector2(3.4, 3.92), Vector2(3.10, 3.92), Vector2(2.98, 3.98), Vector2(2.92, 4.10), Vector2(2.92, 4.18)]:
					ledge.append(Vector3(p.x * sg, p.y, z))
				var over := PackedVector3Array()
				for q in 9:
					var a0 := PI * 0.5 * float(q) / 8.0
					over.append(Vector3((3.40 - (1.0 - cos(a0)) * 1.5) * sg, 4.05 + sin(a0) * 0.55, z + 0.003 * e))
				over.append(Vector3(1.9 * sg, 4.63, z + 0.003 * e))
				if sg * e > 0.0:
					ledge.reverse()
					over.reverse()
				ledge.insert(0, Vector3(3.4 * sg, 4.18, z))
				over.insert(0, Vector3(3.4 * sg, 4.63, z + 0.003 * e))
				kit.use(Kit.PLASTER, IVORY, 0.4)
				kit.face(Kit.SOLID, ledge)
				kit.use(Kit.NERO, BLACK, 0.3)
				kit.face(Kit.SOLID, over)
		kit.use(Kit.PLASTER, IVORY, 0.4)
		kit.facet(Kit.SOLID, Vector3(-1.9, 4.6, -L * 0.5), Vector3(1.9, 4.6, -L * 0.5), Vector3(1.9, 4.6, L * 0.5), Vector3(-1.9, 4.6, L * 0.5), Vector3.DOWN, Vector2(0, 0), Vector2(3.8, 0), Vector2(3.8, L), Vector2(0, L))
		# ribs across it, and a pilaster of pale stone under each with a lamp on it
		var k := roundi(L / 5.2)
		for q in k + 1:
			var z := -L * 0.5 + L * float(q) / float(k)
			if q == 0 or q == k:
				continue
			kit.frame = f
			kit.use(Kit.PLASTER, IVORY, 0.4)
			kit.box(Kit.SOLID, Vector3(5.86, 0.10, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, 4.56, z)), 0.02)
			for sg: float in [-1.0, 1.0]:
				var at := f * Vector3(3.4 * sg, 0.0, z)
				var near := false
				for w: Array in ways:
					near = near or (w[0] as Vector2).distance_to(Vector2(at.x, at.z)) < float(w[1]) + 0.75
				if near:
					continue
				kit.use(Kit.TRAVERTINE, STONE, 0.2 + 0.1 * float(q))
				kit.box(Kit.SOLID, Vector3(0.13, 3.24, 0.62), Transform3D(Basis.IDENTITY, Vector3(3.36 * sg, 2.07, z)), 0.02)
				_sconce(f * Transform3D(Basis(Vector3.UP, -PI * 0.5 * sg), Vector3(3.29 * sg, 2.55, z)))
		kit.frame = Transform3D()

# A lamp on a wall: three leaves of alabaster in a brass cup, light going up and
# down the stone behind it.
func _sconce(at: Transform3D, strength := 1.0) -> void:
	var f := kit.frame
	kit.frame = Transform3D()
	var out: bool = art.dark(at.origin)
	kit.use(Kit.BRASS, BRASS, 0.5)
	kit.box(Kit.SOLID, Vector3(0.12, 0.62, 0.03), at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.015)), 0.01)
	kit.box(Kit.SOLID, Vector3(0.34, 0.05, 0.16), at * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, 0.10)), 0.015)
	kit.use(1, Color(1.0, 0.84, 0.64), 0.0 if out else 1.35)
	for q in 3:
		var x := (float(q) - 1.0) * 0.115
		var h := 0.52 if q == 1 else 0.38
		kit.box(Kit.GLOW, Vector3(0.10, h, 0.05), at * Transform3D(Basis.IDENTITY, Vector3(x, -0.155 + h * 0.5, 0.13 if q == 1 else 0.10)), 0.012)
	kit.frame = f
	if not out:
		(art.lamp(at * Vector3(0.0, 0.15, 0.72), WARM, 0.62 * strength, 5.8) as Light3D).light_specular = 0.35

# ---- the round hall ----

func _round() -> void:
	_in(art.ROUND)
	var p: Array = art.plan_of(art.ROUND)
	var plan: PackedVector2Array = p[0]
	var soft: PackedByteArray = p[1]
	_wall(art.ROUND, 0.5, 4.9, Kit.VERDE, GREEN, 0.4)
	_trim(art.ROUND, 0.0, skirt(0.5, 0.08), Kit.NERO, BLACK)
	_trim(art.ROUND, 0.5, fillet(0.035, 0.05), Kit.BRASS, BRASS)
	# the ring over the openings: black, brass, and the light that goes up the drum
	kit.use(Kit.NERO, BLACK, 0.8)
	kit.trim(Kit.SOLID, plan, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.10, 0.0), Vector2(0.10, 0.34), Vector2(0.18, 0.40), Vector2(0.18, 0.62)]), 4.72, [], soft)
	kit.use(Kit.BRASS, BRASS, 0.5)
	kit.trim(Kit.SOLID, plan, PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.13, 0.0), Vector2(0.13, 0.05), Vector2(0.10, 0.05)]), 4.72, [], soft)
	kit.trim(Kit.SOLID, plan, PackedVector2Array([Vector2(0.18, 0.0), Vector2(0.30, 0.04), Vector2(0.42, 0.20), Vector2(0.44, 0.34), Vector2(0.40, 0.34), Vector2(0.38, 0.22), Vector2(0.0, 0.22)]), 5.34, [], soft)
	# the drum: tall flutes of pale plaster, lit from under
	var big := kit.arc(Vector2.ZERO, art.RING, 0.0, TAU, 96)
	big.remove_at(96)
	for i in 96:
		var a := big[i]
		var b := big[(i + 1) % 96]
		var n := -(a + b).normalized()
		var m := (a + b) * 0.5
		kit.use(7, Color(IVORY, 0.43), 0.42)
		kit.fluted(Kit.GLOW, Transform3D(Basis(Vector3(n.y, 0.0, -n.x), Vector3.UP, Vector3(n.x, 0.0, n.y)), Vector3(m.x, 5.5, m.y)), a.distance_to(b) + 0.002, 4.3, 1, 0.13, false, 0.16)
	# its ceiling, coming in by steps to the glass
	var steps := [[8.8, 9.8], [7.6, 10.05], [6.9, 10.3], [6.2, 10.6]]
	for q in steps.size():
		var r0: float = steps[q][0]
		var y: float = steps[q][1]
		var r1: float = steps[q + 1][0] if q + 1 < steps.size() else 5.7
		kit.use(Kit.GILT if q == 2 else Kit.PLASTER, GOLD if q == 2 else IVORY, 0.5)
		for i in 64:
			var a := Vector2.from_angle(TAU * float(i) / 64.0)
			var b := Vector2.from_angle(TAU * float(i + 1) / 64.0)
			kit.facet(Kit.SOLID, Vector3(a.x * r0, y, a.y * r0), Vector3(b.x * r0, y, b.y * r0), Vector3(b.x * r1, y, b.y * r1), Vector3(a.x * r1, y, a.y * r1), Vector3.DOWN,
				a * r0, b * r0, b * r1, a * r1)
			var y1: float = steps[q + 1][1] if q + 1 < steps.size() else 11.1
			var na := Vector3(-a.x, 0.0, -a.y)
			kit.facet(Kit.SOLID, Vector3(a.x * r1, y, a.y * r1), Vector3(b.x * r1, y, b.y * r1), Vector3(b.x * r1, y1, b.y * r1), Vector3(a.x * r1, y1, a.y * r1), na,
				Vector2(float(i) * 0.5, 0.3), Vector2(float(i) * 0.5 + 0.5, 0.3), Vector2(float(i) * 0.5 + 0.5, 0.0), Vector2(float(i) * 0.5, 0.0))
	# the lantern: bronze ribs over the hole (their shadow on the drum was a scribble: they throw none)
	kit.use(Kit.BRONZE, BRONZE, 0.5)
	for i in 16:
		var a := Vector2.from_angle(TAU * float(i) / 16.0)
		var pts := PackedVector3Array()
		for k in 7:
			var u := float(k) / 6.0
			var r := 5.7 * cos(u * PI * 0.5 * 0.86)
			pts.append(Vector3(a.x * r, 11.1 + 1.25 * sin(u * PI * 0.5 * 0.86) / sin(PI * 0.43), a.y * r))
		kit.tube(Kit.SOLID, pts, 0.055, 0.04, 5)
	for r: float in [5.7, 4.1, 2.3, 0.95]:
		var u := acos(r / 5.7) / (PI * 0.5 * 0.86)
		var pts := PackedVector3Array()
		for k in 49:
			var a := TAU * float(k) / 48.0
			pts.append(Vector3(cos(a) * r, 11.1 + 1.25 * sin(u * PI * 0.5 * 0.86) / sin(PI * 0.43), sin(a) * r))
		kit.tube(Kit.SOLID, pts, 0.045, 0.045, 5)
	kit.heavy = false
	# its four mouths, lined in black marble as far as the halls behind them
	kit.room = WAY
	for q in 4:
		kit.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 * float(q)), Vector3.ZERO)
		var under := kit.arc(Vector2.ZERO, art.RING, PI * 0.5 + asin(3.4 / float(art.RING)), PI * 0.5 - asin(3.4 / float(art.RING)), 8)
		under.append_array([Vector2(3.4, 9.3), Vector2(-3.4, 9.3)])
		kit.use(Kit.NERO, BLACK, 0.15 + 0.2 * float(q))
		kit.sheet(Kit.SOLID, under, 0.0)
		kit.sheet(Kit.SOLID, under, 4.62, true)
		for i in 8:                              # (over it, up behind the ring's foot: the wall is cut a hand higher than this is lined, and that was a slit to the sky)
			var a := under[i]
			var b := under[i + 1]
			kit.facet(Kit.SOLID, Vector3(a.x, 4.62, a.y), Vector3(b.x, 4.62, b.y), Vector3(b.x, 4.75, b.y), Vector3(a.x, 4.75, a.y), Vector3(-(a.x + b.x), 0.0, -(a.y + b.y)).normalized(),
				Vector2(a.x, 0.13), Vector2(b.x, 0.13), Vector2(b.x, 0.0), Vector2(a.x, 0.0))
		for sg: float in [-1.0, 1.0]:
			kit.facet(Kit.SOLID, Vector3(3.4 * sg, 0.0, 7.88), Vector3(3.4 * sg, 0.0, 9.3), Vector3(3.4 * sg, 4.62, 9.3), Vector3(3.4 * sg, 4.62, 7.88), Vector3(-sg, 0.0, 0.0), Vector2(0.0, 4.62), Vector2(1.42, 4.62), Vector2(1.42, 0.0), Vector2(0.0, 0.0))
		kit.use(Kit.BRASS, BRASS, 0.5)
		kit.surround(Kit.SOLID, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 9.27)), 3.36, 4.58, PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.05), Vector2(0.06, 0.05), Vector2(0.06, 0.0)]))
	kit.frame = Transform3D()
	kit.room = art.ROUND
	# a pair of tall bronze leaves of light each side of every opening
	for q in 4:
		for sg: float in [-1.0, 1.0]:
			var a := PI * 0.5 * float(q) + sg * deg_to_rad(31.0)
			var n := Vector2.from_angle(a)
			_torch_leaf(Transform3D(Basis(Vector3(-n.y, 0.0, n.x), Vector3.UP, Vector3(-n.x, 0.0, -n.y)), Vector3(n.x * 8.56, 2.2, n.y * 8.56)))

# A tall lamp on the round wall: a fan of glass blades rising out of a bronze stem.
func _torch_leaf(at: Transform3D) -> void:
	var out: bool = art.dark(at.origin, 0.4)
	kit.use(Kit.BRONZE, BRONZE, 0.5)
	kit.beam(Kit.SOLID, at * Vector3(0.0, -1.05, 0.05), at * Vector3(0.0, 0.05, 0.12), 0.09, 0.06, 0.015, at.basis.z)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.09, 0.03), Vector2(0.17, 0.12), Vector2(0.17, 0.15), Vector2(0.0, 0.15)]), at * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.16)), 16)
	kit.use(1, Color(1.0, 0.85, 0.66), 0.0 if out else 0.95)
	for q in 5:
		var a := (float(q) - 2.0) * 0.17
		var h := 0.98 - absf(float(q) - 2.0) * 0.17
		kit.box(Kit.GLOW, Vector3(0.10, h, 0.022), at * Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a) * h * 0.52, 0.10 + cos(a) * h * 0.5, 0.16 + 0.012 * float(q % 2))), 0.006)
	if not out:
		art.lamp(at * Vector3(0.0, 0.55, 0.72), WARM, 1.0, 6.5)

# ---- the library ----

func _library() -> void:
	_in(art.LIBRARY)
	_wall(art.LIBRARY, 0.0, 7.0, Kit.VENEER, WALNUT, 0.7, [0, 1, 2])
	_trim(art.LIBRARY, 0.0, skirt(0.30), Kit.TIMBER, EBONY, [0, 1, 2])
	var x0: float = -art.W
	kit.use(Kit.PLASTER, IVORY, 0.4)
	kit.sheet(Kit.SOLID, art.plan_of(art.LIBRARY)[0], 6.55, true, Rect2(x0 + 2.06, 6.36, 18.88, 15.78))
	# coffers of walnut
	var nx := 6
	var nz := 5
	for i in nx:
		for j in nz:
			var a := Vector2(x0 + 2.2 + 18.6 * float(i) / float(nx), 6.5 + 15.5 * float(j) / float(nz))
			var c := kit.hall(a.x + 0.14, a.x + 18.6 / float(nx) - 0.14, a.y + 0.14, a.y + 15.5 / float(nz) - 0.14)
			kit.use(Kit.VENEER, WALNUT, 0.2)
			kit.wall(Kit.SOLID, c, 6.95, 6.522)        # (a hair past the beams' undersides)
			kit.trim(Kit.SOLID, c, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.09, 0.05), Vector2(0.03, 0.12), Vector2(0.0, 0.12)]), 6.62)
			kit.use(Kit.PLASTER, IVORY, 0.4)
			kit.sheet(Kit.SOLID, c, 6.93, true)
	kit.use(Kit.VENEER, WALNUT, 0.4)
	for i in nx + 1:
		var x := x0 + 2.2 + 18.6 * float(i) / float(nx)
		kit.sheet(Kit.SOLID, kit.hall(x - 0.14, x + 0.14, 6.36, 22.14), 6.53, true)
	for j in nz + 1:
		var z := 6.5 + 15.5 * float(j) / float(nz)
		kit.sheet(Kit.SOLID, kit.hall(x0 + 2.06, x0 + 20.94, z - 0.14, z + 0.14), 6.528, true)
	kit.walls(Kit.SOLID, _other_way(kit.hall(x0 + 2.06, x0 + 20.94, 6.36, 22.14)), 6.56, 6.522)
	_trim(art.LIBRARY, 6.55, cornice(0.34, 0.42), Kit.VENEER, WALNUT, [0, 1, 2], false)

# ---- the lounge ----

func _lounge() -> void:
	_in(art.LOUNGE)
	_wall(art.LOUNGE, 0.0, 1.05, Kit.VENEER, ROSE, 0.3)
	_wall(art.LOUNGE, 1.05, 7.0, Kit.PLASTER, Color(0.56, 0.64, 0.62), 0.7)
	_trim(art.LOUNGE, 0.0, skirt(0.30), Kit.TIMBER, EBONY)
	_trim(art.LOUNGE, 1.02, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.02), Vector2(0.05, 0.05), Vector2(0.05, 0.09), Vector2(0.0, 0.11)]), Kit.VENEER, ROSE)
	_trim(art.LOUNGE, 5.4, fillet(0.04, 0.03), Kit.BRASS, BRASS, [], false)
	_trim(art.LOUNGE, 6.4, cornice(0.5, 0.55), Kit.PLASTER, IVORY, [], false)
	var h: Rect2 = art.HOLES[0]
	_lid(art.LOUNGE, 6.4, Kit.PLASTER, IVORY, h)
	_plug(0, 6.4, func(p: PackedVector2Array) -> void:
		_tray(p, 6.4, 7.0, [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], [Kit.PLASTER, IVORY], 1.1)
		# leaves of gold laid out from its middle
		var c := h.get_center()
		for q in 32:
			var a := TAU * float(q) / 32.0
			var d := Vector2.from_angle(a)
			var len := minf(5.2 / maxf(absf(d.x), 0.001), 5.2 / maxf(absf(d.y), 0.001)) * (0.98 if q % 2 == 0 else 0.62)
			kit.use(Kit.GILT, GOLD, 0.4)
			kit.beam(Kit.SOLID, Vector3(c.x + d.x * 1.3, 6.985, c.y + d.y * 1.3), Vector3(c.x + d.x * len, 6.985, c.y + d.y * len), 0.055, 0.03, 0.0)
		kit.use(1, Color(1.0, 0.84, 0.62), 0.0 if art.gale else 1.5)
		kit.turned(Kit.GLOW, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.04), Vector2(1.0, 0.16), Vector2(1.22, 0.30)]), Transform3D(Basis.IDENTITY, Vector3(c.x, 6.52, c.y)), 40)
		kit.use(Kit.BRASS, BRASS, 0.4)
		kit.turned(Kit.SOLID, PackedVector2Array([Vector2(1.18, 0.27), Vector2(1.26, 0.27), Vector2(1.28, 0.33), Vector2(1.18, 0.36)]), Transform3D(Basis.IDENTITY, Vector3(c.x, 6.52, c.y)), 40)
		if not art.gale:
			art.lamp(Vector3(c.x, 6.0, c.y), WARM, 2.0, 12.0))
	# tall panels, a line of brass let in round each
	_panels(art.LOUNGE, 1.45, 5.15, 2.6, 0.55)

# Lines of brass (or `k`) let into the walls of a room as panels, from y0 to y1,
# each about `wide`, `apart` between them, wherever there is wall for one.
# (`between`: asked to lay something at the foot of the wall between one and the next)
func _panels(room: int, y0: float, y1: float, wide: float, apart: float, k := Kit.BRASS, c := BRASS, face := -1, face_col := IVORY, sides: Array = [], between := Callable()) -> void:
	var p: Array = art.plan_of(room)
	var plan: PackedVector2Array = p[0]
	var ways: Array = art.ways_of(room)
	for i in plan.size():
		if p[1].size() > 0 and p[1][i] == 1 and p[1][(i + 1) % plan.size()] == 1:
			continue
		if not sides.is_empty() and not sides.has(i):
			continue
		for s: Array in kit._left(plan, i, ways, 0.0, y1):
			var a := float(s[0]) + 0.45
			var b := float(s[1]) - 0.45
			if b - a < 0.7:
				continue
			var n := maxi(1, roundi((b - a + apart) / (wide + apart)))
			var w := (b - a - apart * float(n - 1)) / float(n)
			var d := (plan[(i + 1) % plan.size()] - plan[i]).normalized()
			var o := kit.outward(plan, i)
			for q in n:
				var m := plan[i] + d * (a + w * (float(q) + 0.5) + float(q) * apart)
				var at := Transform3D(Basis(Vector3(d.x, 0.0, d.y), Vector3.UP, Vector3(o.x, 0.0, o.y)), Vector3(m.x, (y0 + y1) * 0.5, m.y))
				if face >= 0:
					kit.use(face, face_col, fposmod(m.x * 0.17 + m.y * 0.29, 1.0))
					kit.panel(Kit.SOLID, at, w - 0.10, y1 - y0 - 0.10, 0.02, 0.03)
				kit.use(k, c, 0.5)
				kit.framed(Kit.SOLID, at, w, y1 - y0, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.032), Vector2(0.045, 0.032), Vector2(0.065, 0.014), Vector2(0.07, 0.0)]))
				if between.is_valid() and q < n - 1:
					var g := m + d * (w + apart) * 0.5
					between.call(Transform3D(at.basis, Vector3(g.x, 0.0, g.y)))

# ---- the dining room ----

func _dining() -> void:
	_in(art.DINING)
	_wall(art.DINING, 0.0, 7.0, Kit.LACQUER, OXBLOOD, 0.3)
	_trim(art.DINING, 0.0, skirt(0.34), Kit.LACQUER, Color(0.10, 0.07, 0.07))
	_trim(art.DINING, 0.34, fillet(0.03, 0.035), Kit.BRASS, BRASS)
	_trim(art.DINING, 5.2, fillet(0.05, 0.04), Kit.BRASS, BRASS, [], false)
	_panels(art.DINING, 0.9, 4.9, 2.2, 1.0, Kit.BRASS, BRASS, Kit.MIRROR, Color(0.50, 0.47, 0.44), [], func(f: Transform3D) -> void: _sconce(f * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.75, 0.0)), 1.25))
	# overhead: gold, going up by steps to the middle
	var plan: PackedVector2Array = art.plan_of(art.DINING)[0]
	kit.use(Kit.PLASTER, Color(0.30, 0.10, 0.09), 0.4)
	kit.sheet(Kit.SOLID, plan, 5.6, true, Rect2(-24.2, -24.8, 18.6, 13.0))
	var r := Rect2(-24.2, -24.8, 18.6, 13.0)
	for q in 5:
		var in_ := 0.85 * float(q)
		var y := 5.6 + 0.27 * float(q)
		var c := kit.hall(r.position.x + in_, r.end.x - in_, r.position.y + in_, r.end.y - in_)
		var last := q == 4
		kit.use(Kit.GILT, GOLD, 0.3)
		kit.trim(Kit.SOLID, c, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.04), Vector2(0.0, 0.05)]), y)
		kit.use(7, Color(GOLD, 0.0235), 0.55)
		kit.wall(Kit.GLOW, c, y + 0.27, y + 0.035)
		kit.use(Kit.GILT, GOLD, 0.2 * float(q))
		kit.sheet(Kit.SOLID, c, y + 0.27, true, Rect2() if last else Rect2(r.position.x + in_ + 0.85, r.position.y + in_ + 0.85, r.size.x - 2.0 * in_ - 1.7, r.size.y - 2.0 * in_ - 1.7))

# ---- the kitchen ----

func _kitchen() -> void:
	_in(art.KITCHEN)
	var sides := [0, 1, 2, 3, 4, 5, 6]
	_wall(art.KITCHEN, 0.0, 3.3, Kit.TILE, Color(0.86, 0.86, 0.83), 0.2, sides)
	_wall(art.KITCHEN, 3.3, 7.0, Kit.PLASTER, Color(0.78, 0.77, 0.73), 0.2, sides)
	_trim(art.KITCHEN, 0.0, fillet(0.22, 0.03), Kit.TILE, Color(0.10, 0.10, 0.10), sides)
	_trim(art.KITCHEN, 3.27, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.035, 0.0), Vector2(0.035, 0.12), Vector2(0.015, 0.15), Vector2(0.0, 0.15)]), Kit.TILE, Color(0.10, 0.22, 0.18), sides, false)
	kit.use(Kit.PLASTER, Color(0.80, 0.79, 0.75), 0.4)
	var plan: PackedVector2Array = art.plan_of(art.KITCHEN)[0]
	var low := plan.duplicate()
	for i in low.size():
		if low[i].x < -49.0:
			low[i].x = -48.2
	kit.sheet(Kit.SOLID, low, 4.9, true)
	kit.facet(Kit.SOLID, Vector3(-48.2, 4.9, -26.3), Vector3(-48.2, 4.9, -4.2), Vector3(-48.2, 7.0, -4.2), Vector3(-48.2, 7.0, -26.3), Vector3.LEFT, Vector2(0, 2.1), Vector2(22, 2.1), Vector2(22, 0), Vector2(0, 0))
	kit.sheet(Kit.SOLID, kit.hall(-art.W, -48.2, -26.3, -4.2), 7.0, true)

# ---- the study ----

func _study() -> void:
	_in(art.STUDY)
	_wall(art.STUDY, 0.0, 7.0, Kit.PLASTER, PRUSSIAN, 0.3)
	_trim(art.STUDY, 0.0, skirt(0.36), Kit.TIMBER, EBONY)
	_trim(art.STUDY, 5.55, fillet(0.05, 0.04), Kit.BRASS, BRASS, [], false)
	var p: Array = art.plan_of(art.STUDY)
	_cove(p[0], 6.28, 0.42, 0.68, Color(0.55, 0.66, 0.80), [Kit.GILT, GOLD], 0.0 if art.dark(Vector3(14.0, 6.0, 14.0), 0.7) else 0.85, p[1])
	_lid(art.STUDY, 6.98, Kit.STARS, Color(0.19, 0.31, 0.50))
	_panels(art.STUDY, 0.75, 5.25, 2.4, 0.6, Kit.BRASS, BRASS, Kit.VELVET, Color(0.19, 0.33, 0.49), [], func(f: Transform3D) -> void: _sconce(f * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.95, 0.0)), 1.15))

# ---- the club ----

func _club() -> void:
	_in(art.CLUB)
	var sides := [0, 2, 3, 4, 5]
	_wall(art.CLUB, 1.0, 5.6, Kit.QUILT, TEAL, 0.4, sides)
	_wall(art.CLUB, 0.0, 1.0, Kit.LACQUER, Color(0.09, 0.075, 0.075), 0.4, sides)
	_trim(art.CLUB, 0.98, fillet(0.045, 0.045), Kit.BRASS, BRASS, sides)
	_trim(art.CLUB, 0.0, fillet(0.16, 0.03), Kit.BRASS, BRASS, sides)
	var h: Rect2 = art.HOLES[1]
	var plan: PackedVector2Array = (art.plan_of(art.CLUB)[0] as PackedVector2Array).duplicate()
	plan[1].x = 48.4
	plan[2].x = 48.4
	kit.use(Kit.LACQUER, Color(0.13, 0.085, 0.10), 0.4)
	kit.sheet(Kit.SOLID, plan, 5.6, true, h)
	kit.facet(Kit.SOLID, Vector3(48.4, 5.6, 4.2), Vector3(48.4, 5.6, 14.8), Vector3(48.4, 7.0, 14.8), Vector3(48.4, 7.0, 4.2), Vector3.RIGHT, Vector2(0, 1.4), Vector2(10.6, 1.4), Vector2(10.6, 0), Vector2(0, 0))
	kit.sheet(Kit.SOLID, kit.hall(48.4, art.W, 4.2, 14.8), 7.0, true)
	for e: Array in [[4.2, 1.0], [14.8, -1.0]]:
		kit.facet(Kit.SOLID, Vector3(48.4, 5.6, e[0]), Vector3(art.W, 5.6, e[0]), Vector3(art.W, 7.0, e[0]), Vector3(48.4, 7.0, e[0]), Vector3(0.0, 0.0, e[1]), Vector2(0, 1.4), Vector2(1.45, 1.4), Vector2(1.45, 0), Vector2(0, 0))
	_trim(art.CLUB, 5.6, cornice(0.3, 0.36), Kit.GILT, GOLD, [0, 2, 3, 4, 5], false)
	_plug(1, 5.6, func(p: PackedVector2Array) -> void:
		_tray(p, 5.6, 6.7, [Kit.GILT, GOLD], [Kit.PLASTER, Color(0.90, 0.52, 0.42)], [Kit.MIRROR, Color(0.55, 0.50, 0.48)], 2.0)
		if art.furnish != null:
			if not art.gale:
				art.furnish.call("ball", Vector3(h.get_center().x, 6.7, h.get_center().y)))
	art.solid(Vector3(23.4, 1.4, 8.7), Vector3(38.1, 6.3, 8.55))
	art.solid(Vector3(4.0, 1.4, 11.4), Vector3(28.4, 6.3, 18.6))
	art.solid(Vector3(2.4, 1.4, 11.4), Vector3(42.8, 6.3, 18.6))

# ---- the bedroom ----

func _bedroom() -> void:
	_in(art.BEDROOM)
	_wall(art.BEDROOM, 0.0, 1.0, Kit.LACQUER, Color(0.60, 0.65, 0.72), 0.4)
	_wall(art.BEDROOM, 1.0, 7.0, Kit.SILK, Color(0.50, 0.58, 0.68), 0.4)
	_trim(art.BEDROOM, 0.0, skirt(0.30), Kit.LACQUER, Color(0.66, 0.69, 0.74))
	_trim(art.BEDROOM, 0.98, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.02), Vector2(0.045, 0.05), Vector2(0.0, 0.08)]), Kit.CHROME, SILVER)
	_trim(art.BEDROOM, 6.3, cornice(0.5, 0.5), Kit.PLASTER, Color(0.72, 0.75, 0.79), [], false)
	var t := Rect2(12.2, -23.6, 11.4, 12.6)
	_lid(art.BEDROOM, 6.3, Kit.PLASTER, Color(0.72, 0.75, 0.79), t)
	_tray(kit.hall(t.position.x, t.end.x, t.position.y, t.end.y), 6.3, 6.95, [Kit.PLASTER, Color(0.72, 0.75, 0.79)], [Kit.PLASTER, Color(0.72, 0.75, 0.80)], [Kit.GILT, Color(0.74, 0.78, 0.85)], 1.1)

# ---- the pool ----

func _pool() -> void:
	_in(art.POOL)
	_wall(art.POOL, 0.0, 4.64, Kit.VERDE, GREEN, 0.1, [0, 2, 3])      # (parted for the band of mosaic: laid over it, the two flickered)
	_wall(art.POOL, 5.02, 6.9, Kit.VERDE, GREEN, 0.1, [0, 2, 3])
	_trim(art.POOL, 0.0, skirt(0.4, 0.05), Kit.NERO, BLACK, [0, 2, 3])
	_trim(art.POOL, 4.6, fillet(0.06, 0.05), Kit.BRASS, BRASS, [0, 2, 3], false)
	_trim(art.POOL, 5.0, fillet(0.06, 0.05), Kit.BRASS, BRASS, [0, 2, 3], false)
	_wall(art.POOL, 4.64, 5.02, Kit.MOSAIC, Color(0.20, 0.42, 0.42), 0.1, [0, 2, 3])
	# overhead: gold mosaic in deep coffers
	var plan: PackedVector2Array = art.plan_of(art.POOL)[0]
	var x0 := 26.4
	var z0 := -26.3
	var nx := 6
	var nz := 5
	var sx: float = (float(art.W) - x0) / float(nx)
	var sz := 22.1 / float(nz)
	kit.use(Kit.PLASTER, Color(0.62, 0.67, 0.62), 0.4)
	for i in nx:
		for j in nz:
			var a := Vector2(x0 + sx * float(i), z0 + sz * float(j))
			var c := kit.hall(a.x + 0.35, a.x + sx - 0.35, a.y + 0.35, a.y + sz - 0.35)
			kit.use(Kit.PLASTER, Color(0.62, 0.67, 0.62), 0.4)
			kit.wall(Kit.SOLID, c, 6.95, 6.45)
			kit.use(Kit.BRASS, BRASS, 0.4)
			kit.trim(Kit.SOLID, c, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.05, 0.05), Vector2(0.0, 0.07)]), 6.47)
			kit.use(Kit.GILT, GOLD, fposmod(float(i * 3 + j) * 0.37, 1.0))
			kit.sheet(Kit.SOLID, c, 6.94, true)
	kit.use(Kit.PLASTER, Color(0.62, 0.67, 0.62), 0.4)
	for i in nx + 1:
		var x := x0 + sx * float(i)
		kit.sheet(Kit.SOLID, kit.hall(maxf(x - 0.35, x0), minf(x + 0.35, art.W), z0, z0 + 22.1), 6.45, true)
	for j in nz + 1:
		var z := z0 + sz * float(j)
		for i in nx:
			kit.sheet(Kit.SOLID, kit.hall(x0 + sx * float(i) + 0.35, x0 + sx * float(i + 1) - 0.35, maxf(z - 0.35, z0), minf(z + 0.35, z0 + 22.1)), 6.45, true)
	# the basin: its sides, its floor, the lip round it, and steps down at either end
	var c := POOL.get_center()
	var basin := kit.hall(POOL.position.x, POOL.end.x, POOL.position.y, POOL.end.y)
	kit.use(11, Color(0.16, 0.42, 0.44), 0.0)
	kit.walls(Kit.FLOOR, basin, 0.0, -POOL_DEEP)
	kit.use(11, Color(0.20, 0.50, 0.52), 1.0)
	kit.sheet(Kit.FLOOR, basin, -POOL_DEEP)
	kit.use(Kit.TRAVERTINE, Color(0.86, 0.82, 0.74), 0.5)
	kit.trim(Kit.SOLID, basin, PackedVector2Array([Vector2(0.08, -0.10), Vector2(0.08, 0.02), Vector2(0.05, 0.05), Vector2(-0.45, 0.05), Vector2(-0.48, 0.0)]), 0.0)
	for e: float in [-1.0, 1.0]:
		for q in 4:
			var x := c.x + e * (POOL.size.x * 0.5 - 0.42 * (float(q) + 0.5))
			var y := -POOL_DEEP * float(q + 1) / 5.0
			art.solid(Vector3(0.42, y + POOL_DEEP, 2.6), Vector3(x, (y - POOL_DEEP) * 0.5, c.y))
			kit.use(11, Color(0.30, 0.55, 0.55), 0.0)
			kit.box(Kit.FLOOR, Vector3(0.42, y + POOL_DEEP, 2.6), Transform3D(Basis.IDENTITY, Vector3(x, (y - POOL_DEEP) * 0.5, c.y)), 0.015)

# ---- the small rooms ----

func _small() -> void:
	for r: Array in [[art.PANTRY, Kit.VENEER, WALNUT, 3.9, Kit.PLASTER, IVORY], [art.COLD, Kit.TILE, Color(0.80, 0.83, 0.82), 3.8, Kit.CHROME, SILVER],
			[art.DRESSING, Kit.LACQUER, Color(0.64, 0.60, 0.56), 4.4, Kit.PLASTER, Color(0.76, 0.74, 0.71)], [art.BAR, Kit.VENEER, EBONY.lightened(0.12), 4.4, Kit.GILT, GOLD]]:
		var room: int = r[0]
		_in(room)
		var sides := [0, 2, 3] if room == art.BAR else [0, 1, 2, 3]
		_wall(room, 0.0, r[3], r[1], r[2], 0.3, sides)
		_trim(room, 0.0, skirt(0.24, 0.045), Kit.NERO if room != art.COLD else Kit.TILE, BLACK, sides)
		_trim(room, r[3], cornice(0.2, 0.26), r[1], r[2], sides, false)
		var plan: PackedVector2Array = (art.plan_of(room)[0] as PackedVector2Array).duplicate()
		if room == art.BAR:
			plan[1].x = 48.8
			plan[2].x = 48.8
			kit.use(Kit.VENEER, EBONY, 0.4)
			kit.facet(Kit.SOLID, Vector3(48.8, 4.4, 15.2), Vector3(48.8, 4.4, 24.3), Vector3(48.8, 7.0, 24.3), Vector3(48.8, 7.0, 15.2), Vector3.RIGHT, Vector2(0, 2.6), Vector2(9.1, 2.6), Vector2(9.1, 0), Vector2(0, 0))
			kit.sheet(Kit.SOLID, kit.hall(48.8, art.W, 15.2, 24.3), 7.0, true)
			for e: Array in [[15.2, 1.0], [24.3, -1.0]]:
				kit.facet(Kit.SOLID, Vector3(48.8, 4.4, e[0]), Vector3(art.W, 4.4, e[0]), Vector3(art.W, 7.0, e[0]), Vector3(48.8, 7.0, e[0]), Vector3(0.0, 0.0, e[1]), Vector2(0, 2.6), Vector2(1.05, 2.6), Vector2(1.05, 0), Vector2(0, 0))
		kit.use(r[4], r[5], 0.4)
		kit.sheet(Kit.SOLID, plan, r[3], true)
		var b := Rect2(plan[0], plan[2] - plan[0])
		art.solid(Vector3(b.size.x, 7.0 - float(r[3]), b.size.y), Vector3(b.get_center().x, (7.0 + float(r[3])) * 0.5, b.get_center().y))

# ---- the ways through ----

func _doors() -> void:
	for w: Array in art.ways:
		var at: Vector2 = w[0]
		var wide := float(w[1]) > 2.0
		var b := Basis.IDENTITY if w[5] == "x" else Basis(Vector3.UP, PI * 0.5)
		_way(Transform3D(b, Vector3(at.x, 0.0, at.y)), float(w[1]), float(w[3]), float(w[4]), wide, float(w[4]) < 0.5)
	for q in 4:
		# out of the round hall, on the slant
		var a := PI * (0.25 + 0.5 * float(q))
		var u := Vector2.from_angle(a)
		var r0: float = sqrt(float(art.RING) * float(art.RING) - 1.69)
		var r1: float = sqrt(float(art.RING_OUT) * float(art.RING_OUT) - 1.69)
		var m := u * (r0 + r1) * 0.5
		_way(Transform3D(Basis(Vector3(u.y, 0.0, -u.x), Vector3.UP, Vector3(u.x, 0.0, u.y)), Vector3(m.x, 0.0, m.y)), 1.3, art.DOOR, r1 - r0, false, false)

# A way through a wall `thick` through: `at` the middle of its foot, x along the
# wall. Lined in wood with a line of brass let into it, framed on both faces.
func _way(at: Transform3D, half: float, head: float, thick: float, wide: bool, plain: bool) -> void:
	_in(WAY)
	var t := thick * 0.5
	var lining := [Kit.NERO, BLACK] if wide else ([Kit.VENEER, ROSE] if not plain else [Kit.TIMBER, EBONY])
	kit.use(lining[0], lining[1], fposmod(at.origin.x * 0.19 + at.origin.z * 0.23, 1.0))
	for sg: float in [-1.0, 1.0]:
		kit.facet(Kit.SOLID, at * Vector3(half * sg, 0.0, -t), at * Vector3(half * sg, 0.0, t), at * Vector3(half * sg, head, t), at * Vector3(half * sg, head, -t), at.basis * Vector3(-sg, 0.0, 0.0),
			Vector2(0.0, head), Vector2(thick, head), Vector2(thick, 0.0), Vector2(0.0, 0.0))
	kit.facet(Kit.SOLID, at * Vector3(-half, head, -t), at * Vector3(half, head, -t), at * Vector3(half, head, t), at * Vector3(-half, head, t), Vector3.DOWN,
		Vector2(0.0, 0.0), Vector2(0.0, half * 2.0), Vector2(thick, half * 2.0), Vector2(thick, 0.0))
	var sec := PackedVector2Array([Vector2(0.0, -0.01), Vector2(0.0, 0.075), Vector2(0.03, 0.085), Vector2(0.17, 0.085), Vector2(0.19, 0.06), Vector2(0.24, 0.05), Vector2(0.27, 0.0)])
	if plain:
		sec = PackedVector2Array([Vector2(0.0, -0.01), Vector2(0.0, 0.045), Vector2(0.13, 0.045), Vector2(0.15, 0.0)])
	elif wide:
		sec = PackedVector2Array([Vector2(0.0, -0.01), Vector2(0.0, 0.14), Vector2(0.42, 0.14), Vector2(0.46, 0.08), Vector2(0.56, 0.06), Vector2(0.60, 0.0)])
	for e in 2:
		var f := at * Transform3D(Basis(Vector3.UP, PI * float(e)), Vector3(0.0, 0.0, t if e == 0 else -t))
		kit.use(Kit.NERO if wide else lining[0], BLACK if wide else lining[1], 0.3 + 0.2 * float(e))
		kit.surround(Kit.SOLID, f, half, head, sec)
		kit.use(Kit.BRASS, BRASS, 0.5)
		kit.surround(Kit.SOLID, f, half + 0.001, head, PackedVector2Array([Vector2(-0.014, 0.0), Vector2(-0.014, sec[1].y + 0.012), Vector2(0.018, sec[1].y + 0.012), Vector2(0.018, sec[1].y - 0.02)]))
	if wide or plain or head < 3.3:
		return
	# its leaves, folded back flat in the thickness of the wall
	for sg: float in [-1.0, 1.0]:
		var f := at * Transform3D(Basis(Vector3.UP, -PI * 0.5 * sg), Vector3((half - 0.005) * sg, 0.0, 0.0))
		kit.use(Kit.LACQUER, Color(0.10, 0.085, 0.08), 0.5)
		kit.panel(Kit.SOLID, f * Transform3D(Basis.IDENTITY, Vector3(0.0, head * 0.5, 0.0)), thick - 0.10, head - 0.08, 0.035, 0.02)
		kit.use(Kit.BRASS, BRASS, 0.5)
		for y: float in [0.55, head - 0.55]:
			kit.box(Kit.SOLID, Vector3(thick - 0.2, 0.03, 0.012), f * Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.040)), 0.0)
		kit.rod(Kit.SOLID, f * Vector3(0.18, 1.0, 0.10), f * Vector3(0.18, 1.9, 0.10), 0.018, 0.018, 8, true)
		for y: float in [1.08, 1.82]:
			kit.rod(Kit.SOLID, f * Vector3(0.18, y, 0.02), f * Vector3(0.18, y, 0.10), 0.012, 0.012, 6)

# ---- the glass ----

# All round it: a bay every five metres, bronze between them, and over each
# bay's transom a half sun of bronze bars.
func _glass() -> void:
	for s in 4:
		var long := s < 2                                   # north and south; then west and east
		var n := 20 if long else 14
		for q in n:
			var along := (-47.5 if long else -32.5) + 5.0 * float(q)
			var at := Transform3D(Basis.IDENTITY, Vector3(along, 0.0, -35.0))
			if s == 1:
				at = Transform3D(Basis(Vector3.UP, PI), Vector3(along, 0.0, 35.0))
			elif s == 2:
				at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-50.0, 0.0, along))
			elif s == 3:
				at = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(50.0, 0.0, along))
			var in_ := at * Vector3(0.0, 0.0, 1.0)
			_in(art.room_at(Vector2(in_.x, in_.z)))
			if s == 1 and absf(along) < 5.0:
				continue                                    # (the lifts stand there)
			var gone: bool = art.gale and ((s == 0 and TY[0].has(q)) or (s == 3 and TY[1].has(q)))
			_bay(at, gone)
	_in(WAY)
	kit.heavy = true
	kit.use(Kit.BRONZE, BRONZE, 0.5)
	for q in 4:
		kit.box(Kit.SOLID, Vector3(0.42, 7.0, 0.42), Transform3D(Basis.IDENTITY, Vector3(50.0 * (1.0 if q % 2 == 0 else -1.0), 3.5, 35.0 * (1.0 if q < 2 else -1.0))), 0.03)
	kit.heavy = false

func _bay(at: Transform3D, gone: bool) -> void:
	const TRANSOM := 5.05
	kit.heavy = true
	kit.use(Kit.BRONZE, BRONZE, 0.5)
	kit.box(Kit.SOLID, Vector3(0.17, 7.0, 0.30), at * Transform3D(Basis.IDENTITY, Vector3(-2.5, 3.5, 0.10)), 0.02)
	kit.box(Kit.SOLID, Vector3(0.075, TRANSOM, 0.16), at * Transform3D(Basis.IDENTITY, Vector3(0.0, TRANSOM * 0.5, 0.05)), 0.012)
	kit.box(Kit.SOLID, Vector3(5.0, 0.13, 0.20), at * Transform3D(Basis.IDENTITY, Vector3(0.0, TRANSOM, 0.06)), 0.015)
	kit.box(Kit.SOLID, Vector3(5.0, 0.16, 0.24), at * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.94, 0.06)), 0.015)
	# the half sun
	for q in 9:
		var a := PI * float(q + 1) / 10.0
		var d := Vector3(cos(a), sin(a), 0.0)
		var len := minf(2.42 / maxf(absf(d.x), 0.001), 1.84 / d.y)
		kit.beam(Kit.SOLID, at * (Vector3(0.0, TRANSOM, 0.02) + d * 0.46), at * (Vector3(0.0, TRANSOM, 0.02) + d * len), 0.04, 0.07, 0.0, at.basis.z)
	for r: float in [0.46, 1.32]:
		var last := Vector3.ZERO
		for q in 13:
			var a := PI * float(q) / 12.0
			var p := at * Vector3(cos(a) * r, TRANSOM + sin(a) * r, 0.02)
			if q > 0:
				kit.beam(Kit.SOLID, last, p, 0.045, 0.07, 0.0, at.basis.z)
			last = p
	# a sill of black marble, a grille of brass let into the floor behind it
	kit.use(Kit.NERO, BLACK, 0.5)
	kit.box(Kit.SOLID, Vector3(5.0, 0.30, 0.34), at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.12)), 0.015)
	kit.heavy = false
	kit.use(Kit.BRASS, BRASS, 0.5)
	kit.box(Kit.SOLID, Vector3(5.0, 0.02, 0.05), at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.27)), 0.0)
	kit.small = true
	kit.use(Kit.IRON, Color(0.10, 0.09, 0.08), 0.5)
	kit.quad(Kit.SOLID, at * Vector3(-2.3, 0.003, 0.78), at * Vector3(2.3, 0.003, 0.78), at * Vector3(2.3, 0.003, 0.46), at * Vector3(-2.3, 0.003, 0.46))
	kit.use(Kit.BRASS, BRASS, 0.5)
	for q in 30:
		var x := -2.3 + 4.6 * (float(q) + 0.5) / 30.0
		kit.box(Kit.SOLID, Vector3(0.022, 0.016, 0.32), at * Transform3D(Basis.IDENTITY, Vector3(x, 0.006, 0.62)), 0.0)
	kit.small = false
	if gone:
		return
	# the panes: UV metres across the bay and up, so the water knows where the bars are
	kit.use(0, Color.WHITE, fposmod(at.origin.x * 0.137 + at.origin.z * 0.071, 1.0))
	for p: Array in [[-2.42, -0.04, 0.30, TRANSOM - 0.06], [0.04, 2.42, 0.30, TRANSOM - 0.06], [-2.42, 2.42, TRANSOM + 0.06, 6.86]]:
		kit.quad(Kit.PANE, at * Vector3(p[0], p[2], 0.0), at * Vector3(p[1], p[2], 0.0), at * Vector3(p[1], p[3], 0.0), at * Vector3(p[0], p[3], 0.0),
			Vector2(p[0], p[2]), Vector2(p[1], p[2]), Vector2(p[1], p[3]), Vector2(p[0], p[3]))
