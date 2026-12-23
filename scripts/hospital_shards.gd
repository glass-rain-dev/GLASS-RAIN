extends Node3D
# The hospital broken into shards, for THE RAIN's last stage (2026-12-22, asked
# for: hung there a room at a time it was "entirely too cubic and square").
#
# Every front of it, and every blank side, is cracked as glass is: right through
# from where it was struck (`_strike`), from the corners that turn inward
# (`_convex`), and each piece across again until it is small enough (`_crack`),
# never square on to the walls. What is on a shard is what was there: the rooms'
# own fronts (hospital_kit.gd), cut along the cracks (`_cut`), so nothing changes
# in front of you as they take the rooms' place. Behind that it is broken
# concrete, its floors showing in it, iron sticking out of it (`_back`). Each
# hangs its own way (`_hang`): out from the wall, and tipped back from where it
# was struck, the less the further off that was.
#
# It is all cut while he is at his first bar, a little of it a frame (`BUDGET`);
# `finish` does what is left of it there and then. Where each is, how it is
# turned and how red it is are five texels of one small picture, so a building of
# a hundred pieces is still drawn at once (hospital.gdshaderinc, SHARDS). What
# he does with them is hospital_risen.gd's.

const Hos = preload("res://scripts/hospital.gd")
const Kit = preload("res://scripts/hospital_kit.gd")
const Build = preload("res://scripts/build.gd")

const BUDGET := 1200                    # (us a frame)
const TEXELS := 5
const SEAM := 1.9                       # how far in behind the fronts the light is
const SOFT := 0.9                       # ...and how far in from its edge it is all there
const PIECE := Vector2(5.0, 25.0)       # how big they come, in square metres: where it was struck, and far from there
const SIDE := Vector2(9.0, 36.0)        # ...and on the blank sides
# how far in the front of a room goes, before it is only broken concrete
const DEEP := {Kit.BALCONY: 1.42, Kit.JOINT: 1.6, Kit.LOBBY: 0.36, Kit.GROUND: 0.3, Kit.CROSS: 9.0}
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)

class Shard:
	var id := 0
	var b := 0                          # its building
	var front := true                   # of the front of it, not a blank side
	var at: Vector3                     # its middle, in its building's own space
	var tip: Vector3                    # from there to its sharpest corner
	var reach := 1.0                    # how far off the furthest of it is
	var area := 0.0
	var top := 0.0                      # how high it goes
	var out: Vector3                    # the way it faces
	var thin := 1.0                     # half its narrow way across, or about that
	# (what it is cut by)
	var mid: Vector2                    # its middle, on its face
	var poly: PackedVector2Array        # round it, anticlockwise
	var box: Rect2
	var sides: PackedVector3Array       # the way out over each side, and how far off that is
	var broke: PackedByteArray          # ...and whether it is a crack, or an edge the building always had
	var near := 0.0                     # how near it is to where the place was struck: 1 there, 0 far from it
	var deep := 1.0

class Face:
	var b := 0
	var front := true
	var xf := Transform3D.IDENTITY      # its own space (along it, up it, out of it) into its building's
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var round: PackedVector2Array       # its outline, anticlockwise
	var cells: Array = []               # the rooms on it: [type, its own space into the face's, its number, its lamps]
	var struck: Array[Vector2] = []
	var todo: Array = []                # what of it is still to be broken
	var shards: Array[Shard] = []
	var r := RandomNumberGenerator.new()

class Out:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var c2 := PackedFloat32Array()
	var c3 := PackedFloat32Array()
	var ix := PackedInt32Array()
	var lv := PackedVector3Array()      # the light behind them
	var lc := PackedFloat32Array()
	var li := PackedInt32Array()

var hos: Node3D
var all: Array[Shard] = []
var of: Array = []                      # building -> its shards
var ready_now := false
var mat: ShaderMaterial
var seam: ShaderMaterial
var _faces: Array[Face] = []
var _face := 0
var _phase := 0                         # 0 cracking it, 1 cutting its rooms, 2 the backs of its shards
var _i := 0
var _out: Array = []
var _kinds := {}
var _data := PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _dirty := false
var _mi: Array = []                     # building -> [the shards, the light behind them]

func begin(of_the: Node3D) -> void:
	hos = of_the
	process_priority = 10               # (after whoever moves them)
	mat = ShaderMaterial.new()
	mat.shader = load("res://scripts/hospital_shard.gdshader")
	mat.set_shader_parameter("grain", hos._mat.get_shader_parameter("grain"))
	seam = ShaderMaterial.new()
	seam.shader = load("res://scripts/rain_seam.gdshader")
	var fronts: Array[Face] = []
	for b in Hos.BUILDINGS.size():
		of.append([])
		_out.append(Out.new())
		_mi.append([])
		var f := Face.new()
		f.b = b
		_outline(f)
		fronts.append(f)
	var sides := {}
	for c: Hos.Cell in hos._all:
		if not covers(c):
			continue
		var xf := Hos._xf(c.at.x).affine_inverse() * c.home
		var f := fronts[c.at.x]
		if c.ty == Kit.GABLE:
			f = _side(sides, c.at.x, xf)
		f.cells.append([c.ty, f.xf.affine_inverse() * xf, c.num, c.lit0])
	for f in fronts:
		_faces.append(f)
		for g: Face in sides.values():
			if g.b == f.b:
				g.round = PackedVector2Array([g.lo, Vector2(g.hi.x, g.lo.y), g.hi, Vector2(g.lo.x, g.hi.y)])
				_faces.append(g)
	for i in _faces.size():
		_faces[i].r.seed = 2206 + 37 * i

# Whether a room is one of those the shards are the outside of. (Not a link's
# ends: they are in behind the posts at its corners, and no one sees them.)
static func covers(c: Hos.Cell) -> bool:
	return c.shown0 and not c.ty in [Kit.ENTRY, Kit.ROOF_I, Kit.INNER, Kit.INNER_B] \
		and not (c.ty == Kit.GABLE and str(Hos.BUILDINGS[c.at.x]["skin"]) == "link")

# Round the front of a building, anticlockwise: its doorways are not part of it.
func _outline(f: Face) -> void:
	var d: Dictionary = Hos.BUILDINGS[f.b]
	var tall: Array = d["tall"]
	var n := tall.size()
	var w := n * 2.0
	var ear := 1.1 if str(d["skin"]) == "link" else 0.0       # (the posts at a link's corners)
	var p := PackedVector2Array([Vector2(-w - ear, 0.0)])
	for way: int in d.get("ways", []):
		var x := way * 4.0 - w
		p.append_array(PackedVector2Array([Vector2(x, 0.0), Vector2(x, 4.0), Vector2(x + 8.0, 4.0), Vector2(x + 8.0, 0.0)]))
	p.append(Vector2(w + ear, 0.0))
	if ear > 0.0:
		p.append_array(PackedVector2Array([Vector2(w + ear, tall[n - 1] * 4.0), Vector2(w, tall[n - 1] * 4.0)]))
	var top: float = tall[n - 1] * 4.0 + 1.15
	p.append(Vector2(w, top))
	for col in range(n - 2, -1, -1):
		var t: float = tall[col] * 4.0 + 1.15
		if t != top:
			var x := (col + 1) * 4.0 - w
			p.append_array(PackedVector2Array([Vector2(x, top), Vector2(x, t)]))
			top = t
	p.append(Vector2(-w, top))
	if ear > 0.0:
		p.append_array(PackedVector2Array([Vector2(-w, tall[0] * 4.0), Vector2(-w - ear, tall[0] * 4.0)]))
	f.round = p
	for q in p:
		f.lo = f.lo.min(q)
		f.hi = f.hi.max(q)

func _side(sides: Dictionary, b: int, xf: Transform3D) -> Face:
	var out := xf.basis.x                                       # (a gable's panel is on its cell's right)
	var x := (xf * Vector3(2.2, 0.0, 0.0)).x
	var key := Vector3i(b, roundi(x * 10.0), roundi(out.x))
	var f: Face = sides.get(key)
	if f == null:
		f = Face.new()
		f.b = b
		f.front = false
		f.xf = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(x, 0.0, 0.0))
		sides[key] = f
	for q: Vector3 in [Vector3(2.2, 0.0, 0.0), Vector3(2.2, 4.0, -4.0)]:
		var l := f.xf.affine_inverse() * xf * q
		f.lo = f.lo.min(Vector2(l.x, l.y))
		f.hi = f.hi.max(Vector2(l.x, l.y))
	return f

func _process(_delta: float) -> void:
	if not ready_now:
		var t0 := Time.get_ticks_usec()
		while not ready_now and Time.get_ticks_usec() - t0 < BUDGET:
			_step()
	elif _dirty:
		_dirty = false
		_img.set_data(TEXELS, all.size(), false, Image.FORMAT_RGBAF, _data.to_byte_array())
		_tex.update(_img)

func finish() -> void:
	while not ready_now:
		_step()

func _step() -> void:
	if _face >= _faces.size():
		_img = Image.create_from_data(TEXELS, all.size(), false, Image.FORMAT_RGBAF, _data.to_byte_array())
		_tex = ImageTexture.create_from_image(_img)
		mat.set_shader_parameter("shards", _tex)
		seam.set_shader_parameter("shards", _tex)
		_faces.clear()
		_kinds.clear()
		ready_now = true
		return
	var f := _faces[_face]
	match _phase:
		0:
			if f.struck.is_empty():
				_start(f)
			elif _crack(f):
				_phase = 1
				_i = 0
		1:
			if _i < f.cells.size():
				_cut(f, f.cells[_i])
				_i += 1
			else:
				_phase = 2
				_i = 0
		_:
			if _i < f.shards.size():
				_back(f, f.shards[_i])
				_i += 1
			else:
				_phase = 0
				_face += 1
				if _face >= _faces.size() or _faces[_face].b != f.b:
					_done(f.b)

# ==== the cracks ====

static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	var q := p[p.size() - 1]
	for w in p:
		a += q.cross(w)
		q = w
	return a * 0.5

static func _middle(p: PackedVector2Array) -> Vector2:
	var m := Vector2.ZERO
	var a := 0.0
	var q := p[p.size() - 1]
	for w in p:
		var c := q.cross(w)
		a += c
		m += (q + w) * c
		q = w
	return m / (3.0 * a) if absf(a) > 1e-6 else p[0]

# What of it is on the near side of a line (n.p <= d).
static func _half(p: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a := p[p.size() - 1]
	var da := n.dot(a) - d
	for b in p:
		var db := n.dot(b) - d
		if (da > 0.0) != (db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
		if db <= 0.0:
			out.append(b)
		a = b
		da = db
	return out

# The outline cracked from every corner of it that turns inward (over a
# doorway, where the roof steps), until none of the pieces has one.
func _convex(f: Face) -> Array:
	var out := []
	var todo: Array = [f.round]
	while not todo.is_empty():
		var p: PackedVector2Array = todo.pop_back()
		var n := p.size()
		var i := -1
		for j in n:
			if (p[j] - p[(j + n - 1) % n]).cross(p[(j + 1) % n] - p[j]) < -1e-3:
				i = j
				break
		if i < 0:
			out.append(p)
			continue
		# (its two walls, run on into the building: the crack goes somewhere between them)
		var d0 := (p[i] - p[(i + n - 1) % n]).normalized()
		var d1 := (p[i] - p[(i + 1) % n]).normalized()
		var d := d0.lerp(d1, f.r.randf_range(0.24, 0.76)).normalized()
		var best := INF
		var hit := -1
		for j in n:
			if j == i or (j + 1) % n == i:
				continue
			var a := p[j]
			var e := p[(j + 1) % n] - a
			var c := d.cross(e)
			if absf(c) < 1e-6:
				continue
			var t := (a - p[i]).cross(e) / c
			var u := (a - p[i]).cross(d) / c
			if t > 1e-3 and u >= -1e-6 and u <= 1.0 + 1e-6 and t < best:
				best = t
				hit = j
		if hit < 0:
			out.append(p)
			continue
		var x := p[i] + d * best
		var one := PackedVector2Array([x])
		var j := (hit + 1) % n
		while j != i:
			one.append(p[j])
			j = (j + 1) % n
		one.append(p[i])
		var two := PackedVector2Array([p[i]])
		j = (i + 1) % n
		while j != (hit + 1) % n:
			two.append(p[j])
			j = (j + 1) % n
		two.append(x)
		todo.append(one)
		todo.append(two)
	return out

# Where it was struck, and the cracks that go right through from there.
func _start(f: Face) -> void:
	var parts := _convex(f)
	var whole := 0.0
	for p: PackedVector2Array in parts:
		whole += _area(p)
	var size := f.hi - f.lo
	for i in 1 + int(whole / 620.0):
		for tries in 30:
			var s := f.lo + size * Vector2(f.r.randf_range(0.16, 0.84), f.r.randf_range(0.3, 0.86))
			var on := parts.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(s, p))
			if on and f.struck.all(func(o: Vector2) -> bool: return o.distance_to(s) > 13.0):
				f.struck.append(s)
				break
	if f.struck.is_empty():
		f.struck.append((f.lo + f.hi) * 0.5)
	for s in f.struck:
		parts = _strike(f, parts, s, 4 if f.front and whole > 300.0 else 3)
	f.todo = parts

func _strike(f: Face, parts: Array, s: Vector2, lines: int) -> Array:
	var out := []
	var mine := []
	for p: PackedVector2Array in parts:
		(mine if mine.is_empty() and Geometry2D.is_point_in_polygon(s, p) else out).append(p)
	var a := f.r.randf() * PI
	for i in lines:
		a += PI / lines * f.r.randf_range(0.65, 1.35)
		var n := Vector2.from_angle(a)
		var next := []
		for p: PackedVector2Array in mine:
			var x := _half(p, n, n.dot(s))
			var y := _half(p, -n, -n.dot(s))
			if x.size() < 3 or y.size() < 3 or _area(x) < 0.2 or _area(y) < 0.2:
				next.append(p)
			else:
				next.append(x)
				next.append(y)
		mine = next
	out.append_array(mine)
	return out

# How good a shard it makes: splinters and slivers are not, three sides or four are.
static func _worth(p: PackedVector2Array) -> float:
	var n := p.size()
	var round := 0.0
	var sharp := PI
	for i in n:
		var a := p[(i + n - 1) % n] - p[i]
		var b := p[(i + 1) % n] - p[i]
		round += b.length()
		sharp = minf(sharp, absf(a.angle_to(b)))
	var thin := 2.0 * _area(p) / maxf(round, 0.01)
	return -maxf(0.6 - thin, 0.0) * 6.0 - maxf(0.36 - sharp, 0.0) * 5.0 + (0.4 if n == 3 else 0.25 if n == 4 else 0.0)

# One more crack; true once there is nothing left to break.
func _crack(f: Face) -> bool:
	if f.todo.is_empty():
		return true
	var p: PackedVector2Array = f.todo.pop_back()
	var ar := _area(p)
	var c := _middle(p)
	var near := INF
	for s in f.struck:
		near = minf(near, s.distance_to(c))
	var size := PIECE if f.front else SIDE
	if ar <= lerpf(size.x, size.y, smoothstep(1.0, 15.0, near)) * f.r.randf_range(0.6, 1.5):
		_keep(f, p)
		return f.todo.is_empty()
	# across its long way, slanted, the best of a few
	var ways := Vector2.RIGHT
	for a in p:
		for b in p:
			if a.distance_squared_to(b) > ways.length_squared():
				ways = b - a
	var best := -INF
	var one: PackedVector2Array
	var two: PackedVector2Array
	for i in 8:
		var o := c + Vector2(f.r.randf_range(-1.0, 1.0), f.r.randf_range(-1.0, 1.0)) * sqrt(ar) * 0.17
		var n := ways.normalized().rotated(f.r.randfn(0.0, 0.5))
		var x := _half(p, n, n.dot(o))
		var y := _half(p, -n, -n.dot(o))
		if x.size() < 3 or y.size() < 3:
			continue
		var square := absf(sin(2.0 * n.angle()))                # (0 straight along a floor or up a wall)
		var w := _worth(x) + _worth(y) - absf(_area(x) / ar - 0.5) * 1.3 - maxf(0.42 - square, 0.0) * 2.4 + f.r.randf() * 0.3
		if w > best:
			best = w
			one = x
			two = y
	if best < -2.6:
		_keep(f, p)
	else:
		f.todo.append(one)
		f.todo.append(two)
	return f.todo.is_empty()

func _keep(f: Face, q: PackedVector2Array) -> void:
	var p := PackedVector2Array()
	for i in q.size():
		var a := q[(i + q.size() - 1) % q.size()]
		var b := q[i]
		var c := q[(i + 1) % q.size()]
		if b.distance_to(c) > 0.01 and absf((b - a).normalized().cross((c - b).normalized())) > 0.004:
			p.append(b)
	if p.size() < 3 or _area(p) < 0.02:
		return
	var s := Shard.new()
	s.id = all.size()
	s.b = f.b
	s.front = f.front
	s.poly = p
	s.mid = _middle(p)
	s.area = _area(p)
	s.deep = clampf(sqrt(s.area) * f.r.randf_range(0.2, 0.32), 0.45, 1.25)
	s.at = f.xf * Vector3(s.mid.x, s.mid.y, -s.deep * 0.35)
	s.out = f.xf.basis.z
	s.box = Rect2(p[0], Vector2.ZERO)
	var round := 0.0
	var sharp := INF
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var e := b - a
		var n := Vector2(e.y, -e.x).normalized()
		s.sides.append(Vector3(n.x, n.y, n.dot(a)))
		s.broke.append(int(not _edge(f, a.lerp(b, 0.3), a.lerp(b, 0.7))))
		s.box = s.box.expand(a)
		s.reach = maxf(s.reach, a.distance_to(s.mid))
		round += e.length()
		var turn := absf((p[(i + p.size() - 1) % p.size()] - a).angle_to(e))
		if turn < sharp:
			sharp = turn
			s.tip = f.xf.basis * Vector3(a.x - s.mid.x, a.y - s.mid.y, 0.0)
	s.thin = 2.0 * s.area / round
	s.top = s.box.end.y
	all.append(s)
	f.shards.append(s)
	of[f.b].append(s)
	_data.append_array(PackedFloat32Array([s.at.x, s.at.y, s.at.z, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0]))
	_hang(f, s)

# (whether that much of a side of it runs along the outline)
static func _edge(f: Face, a: Vector2, b: Vector2) -> bool:
	for i in f.round.size():
		var p := f.round[i]
		var q := f.round[(i + 1) % f.round.size()]
		if Geometry2D.get_closest_point_to_segment(a, p, q).distance_to(a) < 0.02 and Geometry2D.get_closest_point_to_segment(b, p, q).distance_to(b) < 0.02:
			return true
	return false

# How it hangs: out of the wall, the side of it nearest where it was struck out
# the furthest, and drawn in from its neighbours; little things more than great.
func _hang(f: Face, s: Shard) -> void:
	var from := f.struck[0]
	for q in f.struck:
		if q.distance_to(s.mid) < from.distance_to(s.mid):
			from = q
	var off := s.mid - from
	var burst := exp(-off.length() / 8.0)
	s.near = burst
	var up := lerpf(0.3, 1.0, smoothstep(3.0, 9.0, s.mid.y))        # (kept in to the wall where you can walk up to it)
	var out := (0.05 + 0.95 * pow(f.r.randf(), 1.6) + 1.7 * burst * f.r.randf_range(0.45, 1.2)) * up
	var e := off.normalized() if off.length() > 0.1 else Vector2.RIGHT
	var tip := minf(0.035 + 0.17 * burst + 0.05 * f.r.randf(), 0.85 / s.reach) * up
	var lean := Vector3(-e.y, e.x, 0.0) * tip + Vector3(f.r.randf_range(-1.0, 1.0), f.r.randf_range(-1.0, 1.0), f.r.randf_range(-1.6, 1.6)) * minf(0.045, 0.16 / s.reach)
	var gap := 0.03 + 0.15 * burst + 0.09 * f.r.randf()
	var move := f.xf.basis * Vector3(f.r.randf_range(-0.05, 0.05), f.r.randf_range(-0.05, 0.05), out)
	var askew := f.xf.basis * lean
	_data.append_array(PackedFloat32Array([move.x, move.y, move.z, 1.0, askew.x, askew.y, askew.z, clampf(gap / maxf(s.thin, 0.1), 0.02, 0.3)]))

# ==== what is on them ====

# What a kind of room shows of itself from outside.
func _kind(ty: int) -> Array:
	if not _kinds.has(ty):
		var m: Kit.MB = Kit.parts(ty)
		_kinds[ty] = [m.v, m.n, m.c]
	return _kinds[ty]

static func _clip(p: PackedVector3Array, e: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := p[p.size() - 1]
	var da := e.x * a.x + e.y * a.y - e.z
	for b in p:
		var db := e.x * b.x + e.y * b.y - e.z
		if (da > 0.0) != (db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
		if db <= 0.0:
			out.append(b)
		a = b
		da = db
	return out

static func _clip_deep(p: PackedVector3Array, z: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := p[p.size() - 1]
	for b in p:
		if (a.z < z) != (b.z < z):
			out.append(a.lerp(b, (z - a.z) / (b.z - a.z)))
		if b.z >= z:
			out.append(b)
		a = b
	return out

# (a face shut in between one room and the next)
static func _shut(x: float, lo: float, hi: float) -> bool:
	return absf(x - roundf(x * 0.25) * 4.0) < 0.004 and x > lo + 0.01 and x < hi - 0.01

# One room's front, shared out over the shards that cross it.
func _cut(f: Face, cell: Array) -> void:
	var ty: int = cell[0]
	var to: Transform3D = cell[1]
	var back := to.affine_inverse()
	var kind := _kind(ty)
	var v: PackedVector3Array = to * (kind[0] as PackedVector3Array)
	var nn: PackedVector3Array = kind[1]
	var cc: PackedColorArray = kind[2]
	var deep: float = DEEP.get(ty, 0.22)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var keep := PackedInt32Array()
	for i in range(0, v.size(), 4):
		var n := to.basis * nn[i]
		if n.z < -0.5 or maxf(maxf(v[i].z, v[i + 1].z), maxf(v[i + 2].z, v[i + 3].z)) < 0.005 - deep:
			continue
		if absf(n.x) > 0.5 and _shut(v[i].x, f.lo.x, f.hi.x):
			continue
		if absf(n.y) > 0.5 and _shut(v[i].y, f.lo.y - 9.0, f.hi.y):
			continue
		keep.append(i)
		for j in 4:
			var q := Vector2(v[i + j].x, v[i + j].y)
			lo = lo.min(q)
			hi = hi.max(q)
	if keep.is_empty():
		return
	var o: Out = _out[f.b]
	# (the broken concrete behind it, seen where the front or the glass has gone)
	var behind := PackedVector3Array()
	if ty != Kit.CROSS and ty != Kit.JOINT:
		var z := -deep - 0.02
		var a := Vector2(maxf(lo.x, f.lo.x), maxf(lo.y, f.lo.y))
		var b := Vector2(minf(hi.x, f.hi.x), minf(hi.y, f.hi.y))
		a.x = roundf(a.x)                      # (the room's own four metres, without what stands out past them)
		b.x = roundf(b.x)
		behind = PackedVector3Array([Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z)])
	for s in f.shards:
		if s.box.position.x > hi.x or s.box.end.x < lo.x or s.box.position.y > hi.y or s.box.end.y < lo.y:
			continue
		var cuts := PackedVector3Array()
		var by := []
		var miss := false
		for i in s.sides.size():
			var e := s.sides[i]
			var far := maxf(e.x * lo.x, e.x * hi.x) + maxf(e.y * lo.y, e.y * hi.y) - e.z
			if minf(e.x * lo.x, e.x * hi.x) + minf(e.y * lo.y, e.y * hi.y) - e.z > -1e-4:
				miss = true
				break
			if far > 1e-4:
				cuts.append(e)
			if far > -0.8 and s.broke[i] == 1:
				by.append([far, e])
		if miss:
			continue
		if by.size() > 4:
			by.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		var c2 := PackedFloat32Array([0.0, 99.0, 0.0, 99.0])
		var c3 := c2.duplicate()
		for i in mini(by.size(), 4):
			var e: Vector3 = by[i][1]
			var on := c2 if i < 2 else c3
			on[(i % 2) * 2] = atan2(e.y, e.x)
			on[(i % 2) * 2 + 1] = e.z - e.x * s.mid.x - e.y * s.mid.y
			if i < 2:
				c2 = on
			else:
				c3 = on
		var c1 := PackedFloat32Array([s.id, cell[3], s.thin, 0.0])
		for i in keep:
			var p := v.slice(i, i + 4)
			var n := to.basis * nn[i]
			var flip := (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
			if minf(minf(p[0].z, p[1].z), minf(p[2].z, p[3].z)) < -deep:
				p = _clip_deep(p, -deep)
			for e in cuts:
				if p.size() < 3:
					break
				p = _clip(p, e)
			if p.size() >= 3:
				_add(o, f, s, p, n, cc[i], back, cell[2], flip, c1, c2, c3)
		if not behind.is_empty():
			var p := behind
			for e in cuts:
				if p.size() < 3:
					break
				p = _clip(p, e)
			if p.size() >= 3:
				c1[3] = 2.0
				_add(o, f, s, p, Vector3.BACK, Color(float(Kit.CONC) / 32.0, 0.5, 0.0), back, cell[2], true, c1, c2, c3)

func _add(o: Out, f: Face, s: Shard, p: PackedVector3Array, n: Vector3, col: Color, own: Transform3D, num: float, flip: bool,
		c1: PackedFloat32Array, c2: PackedFloat32Array, c3: PackedFloat32Array) -> void:
	var i0 := o.v.size()
	var nb := f.xf.basis * n
	for q in p:
		o.v.append(f.xf * q - s.at)
		o.n.append(nb)
		o.c.append(col)
		o.uv.append(Vector2(q.x - s.mid.x, q.y - s.mid.y))
		o.uv2.append(Vector2(-q.z, 0.0))
		var l := own * q
		o.c0.append(l.x)
		o.c0.append(l.y)
		o.c0.append(l.z)
		o.c0.append(num)
		o.c1.append_array(c1)
		o.c2.append_array(c2)
		o.c3.append_array(c3)
	for k in range(1, p.size() - 1):                 # (clockwise seen from the front)
		o.ix.append(i0)
		o.ix.append(i0 + (k + 1 if flip else k))
		o.ix.append(i0 + (k if flip else k + 1))

# ==== what is behind that ====

const NONE := [0.0, 99.0, 0.0, 99.0]

func _back(f: Face, s: Shard) -> void:
	var o: Out = _out[s.b]
	var r := f.r
	var c1 := PackedFloat32Array([s.id, 0.0, s.thin, 1.0])
	var c2 := PackedFloat32Array(NONE)
	# the thickness of the wall, broken unevenly all round, and rough behind
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var n := s.poly.size()
	for i in n:
		var p := s.poly[i]
		var q := s.poly[(i + 1) % n]
		var m := maxi(1, ceili(p.distance_to(q) / 2.3))
		for j in m:
			var w := p.lerp(q, (j + (0.0 if j == 0 else r.randf_range(-0.26, 0.26))) / m)
			var e := w - s.mid
			a.append(Vector3(w.x, w.y, 0.0))
			var k := r.randf_range(0.8, 0.99)
			b.append(Vector3(s.mid.x + e.x * k, s.mid.y + e.y * k, -s.deep * r.randf_range(0.5, 1.0)))
	var end := Vector3(s.mid.x + r.randf_range(-0.4, 0.4) * s.thin, s.mid.y + r.randf_range(-0.4, 0.4) * s.thin, -s.deep * r.randf_range(0.95, 1.2))
	var heart := Vector3(s.mid.x, s.mid.y, -s.deep * 0.3)
	for i in a.size():
		var j := (i + 1) % a.size()
		_tri(o, f, s, a[i], a[j], b[j], heart, 0.95, c1, c2, c2)
		_tri(o, f, s, a[i], b[j], b[i], heart, 0.95, c1, c2, c2)
		_tri(o, f, s, b[i], b[j], end, heart, 0.6, c1, c2, c2)
	# what of the building is still on the back of it: ends of its floors, of the
	# walls between its rooms, and the iron it all hung on, out into the crack
	c1[3] = 4.0
	if s.area > 2.5:
		for lv in range(floori(s.box.position.y / 4.0), ceili(s.box.end.y / 4.0) + 1):
			var x := _across(s, lv * 4.0 + 0.14, false)
			if lv > 0 and x.y - x.x > 0.9:
				_stub(o, f, s, x, lv * 4.0, 0.3, false, Vector2(0.7, 2.05), Kit.FLOOR, Kit.CEIL, c1, c2)
		var w0 := f.lo.x + (1.1 if f.front and str(Hos.BUILDINGS[f.b]["skin"]) == "link" else 0.0)
		for i in range(floori((s.box.position.x - w0) / 4.0), ceili((s.box.end.x - w0) / 4.0) + 1):
			var y := _across(s, w0 + i * 4.0, true)
			if y.y - y.x < 0.9 or r.randf() < 0.25:
				continue
			for lv in range(floori(y.x / 4.0), ceili(y.y / 4.0)):
				var part := Vector2(maxf(y.x, lv * 4.0 + 0.3), minf(y.y, lv * 4.0 + 4.0))
				if part.y - part.x > 0.6:
					_stub(o, f, s, part, w0 + i * 4.0 - 0.08, 0.16, true, Vector2(0.5, 1.7), Kit.WALL, Kit.WALL, c1, c2)
	if s.front and s.area > 5.0:
		for i in r.randi_range(1, 3):
			var k := r.randi() % a.size()
			var from := b[k].lerp(b[(k + 1) % b.size()], r.randf()) * Vector3(1.0, 1.0, 0.7)
			var way := Vector3(from.x - s.mid.x, from.y - s.mid.y, 0.0).normalized()
			from -= way * 0.25
			var elbow := from + (way + Vector3(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4), r.randf_range(-0.3, 0.5))) * r.randf_range(0.4, 0.7)
			_rod(o, f, s, from, elbow, c1, c2)
			_rod(o, f, s, elbow, elbow + (way + Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-1.1, 0.5), r.randf_range(-0.5, 0.8))) * r.randf_range(0.25, 0.5), c1, c2)
	# and the splinters of it
	c1[3] = 3.0
	for i in r.randi_range(1, 2 if not s.front else 3):
		var k := r.randi() % a.size()
		var w := a[k].lerp(a[(k + 1) % a.size()], r.randf())
		var way := Vector3(w.x - s.mid.x, w.y - s.mid.y, 0.0).normalized()
		var mid := Vector3(w.x, w.y, -r.randf_range(0.35, 0.8)) - way * 0.35
		var go := f.xf.basis * (way * r.randf_range(0.1, 0.5) + Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3), r.randf_range(0.7, 2.2) * lerpf(0.45, 1.0, smoothstep(3.0, 9.0, w.y))))
		var at := f.xf * mid - s.at
		var size := r.randf_range(0.12, 0.42)
		var p := []
		for d: Vector3 in [Vector3(0.0, 1.0, 0.1), Vector3(-0.8, -0.6, 0.4), Vector3(0.8, -0.5, 0.3), Vector3(0.0, -0.2, -0.7)]:
			p.append(mid + (d + Vector3(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4), r.randf_range(-0.3, 0.3))) * size)
		var of_what: int = [Kit.PANEL, Kit.PANEL, Kit.CONC, Kit.TILE, Kit.RAIL][r.randi() % 5]
		for t: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
			_tri(o, f, s, p[t[0]], p[t[1]], p[t[2]], mid, 1.0, c1, PackedFloat32Array([go.x, go.y, go.z, 0.0]), PackedFloat32Array([at.x, at.y, at.z, 0.0]), of_what)
	_glow(o, f, s)

func _tri(o: Out, f: Face, s: Shard, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, shade: float,
		c1: PackedFloat32Array, c2: PackedFloat32Array, c3: PackedFloat32Array, kind := Kit.CONC) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var flip := n.dot((a + b + c) / 3.0 - inside) > 0.0
	_add(o, f, s, PackedVector3Array([a, b, c]), n if flip else -n, Color(float(kind) / 32.0, shade, 0.0), f.xf, fmod(s.id * 0.381966, 1.0), flip, c1, c2, c3)

# How much of a line along it is on the shard: level at that height, or up at
# that far along (`up`).
static func _across(s: Shard, at: float, up: bool) -> Vector2:
	var lo := INF
	var hi := -INF
	for i in s.poly.size():
		var p := s.poly[i]
		var q := s.poly[(i + 1) % s.poly.size()]
		if up:
			p = Vector2(p.y, p.x)
			q = Vector2(q.y, q.x)
		if (p.y > at) != (q.y > at):
			var x := lerpf(p.x, q.x, (at - p.y) / (q.y - p.y))
			lo = minf(lo, x)
			hi = maxf(hi, x)
	return Vector2(lo, hi) if hi > lo else Vector2.ZERO

# The end of a floor (or, `up`, of a wall) still on the back of a shard, broken
# off unevenly: from x.x to x.y along it, `thick` through from `at`.
func _stub(o: Out, f: Face, s: Shard, x: Vector2, at: float, thick: float, up: bool, out: Vector2, over: int, under: int, c1: PackedFloat32Array, c2: PackedFloat32Array) -> void:
	var r := f.r
	x += Vector2(1.0, -1.0) * minf(0.16, (x.y - x.x) * 0.1)
	var n := clampi(ceili((x.y - x.x) / 1.5), 2, 7)
	var from := -s.deep * 0.35
	var row := []
	for i in n + 1:
		var u := (i + (0.0 if i == 0 or i == n else r.randf_range(-0.3, 0.3))) / n
		var z := -lerpf(out.x, out.y, r.randf()) * (0.62 if i == 0 or i == n else 1.0)
		row.append(Vector2(lerpf(x.x, x.y, u), minf(z, from - 0.12)))
	var own := Transform3D(Basis.IDENTITY, Vector3(0.0, -4.0 * floorf((x.x if up else at) / 4.0 + 0.01), 0.0))
	var put := func(p: Array, nn: Vector3, kind: int) -> void:
		var v := PackedVector3Array()
		for q: Vector3 in p:
			v.append(Vector3(q.y, q.x, q.z) if up else q)
		var m := Vector3(nn.y, nn.x, nn.z) if up else nn
		_add(o, f, s, v, m, Color(float(kind) / 32.0, 0.9, 0.0), own, fmod(s.id * 0.381966 + at * 0.13, 1.0), (v[1] - v[0]).cross(v[2] - v[0]).dot(m) > 0.0, c1, c2, c2)
	for i in n:
		var p: Vector2 = row[i]
		var q: Vector2 = row[i + 1]
		put.call([Vector3(p.x, at + thick, from), Vector3(q.x, at + thick, from), Vector3(q.x, at + thick, q.y), Vector3(p.x, at + thick, p.y)], Vector3.UP, over)
		put.call([Vector3(p.x, at, from), Vector3(q.x, at, from), Vector3(q.x, at, q.y), Vector3(p.x, at, p.y)], Vector3.DOWN, under)
		put.call([Vector3(p.x, at, p.y), Vector3(q.x, at, q.y), Vector3(q.x, at + thick, q.y), Vector3(p.x, at + thick, p.y)], Vector3(q.y - p.y, 0.0, p.x - q.x).normalized(), Kit.CONC)
	for i: int in [0, n]:
		var p: Vector2 = row[i]
		put.call([Vector3(p.x, at, from), Vector3(p.x, at, p.y), Vector3(p.x, at + thick, p.y), Vector3(p.x, at + thick, from)], Vector3.LEFT if i == 0 else Vector3.RIGHT, Kit.CONC)

func _rod(o: Out, f: Face, s: Shard, a: Vector3, b: Vector3, c1: PackedFloat32Array, c2: PackedFloat32Array) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized() * 0.032
	var y := d.cross(x)
	for k in 3:
		var p := x * cos(TAU * k / 3.0) + y * sin(TAU * k / 3.0)
		var q := x * cos(TAU * (k + 1) / 3.0) + y * sin(TAU * (k + 1) / 3.0)
		var n := (p + q).normalized()
		_add(o, f, s, PackedVector3Array([a + p, a + q, b + q, b + p]), n, Color(float(Kit.REBAR) / 32.0, 1.0, 0.0), f.xf, 0.5,
			(q - p).cross(b - a).dot(n) > 0.0, c1, c2, c2)

# The light behind it: a sheet a little wider than it is, that goes from nothing
# at its edge to all of it `SOFT` in. Its neighbour's does the same from the
# other side, so along a crack the two make one light; and where the neighbour
# has gone it only fades.
func _glow(o: Out, f: Face, s: Shard) -> void:
	var i0 := o.lv.size()
	var n := s.sides.size()
	for ring in 2:
		for i in n:
			var u := Vector2(s.sides[(i + n - 1) % n].x, s.sides[(i + n - 1) % n].y)
			var w := Vector2(s.sides[i].x, s.sides[i].y)
			var out := (u + w).normalized()
			var p := s.poly[i]
			if ring == 0:
				p += out * SOFT * 0.5 / maxf(out.dot(w), 0.42)
			else:
				p = p.move_toward(s.mid, minf(SOFT * 0.5 / maxf(out.dot(w), 0.42), p.distance_to(s.mid) * 0.8))
			p = p.clamp(Vector2(f.lo.x + 0.35, f.lo.y), Vector2(f.hi.x - 0.35, f.hi.y - 0.45))
			o.lv.append(f.xf * Vector3(p.x, p.y, -SEAM))
			o.lc.append_array(PackedFloat32Array([s.id, s.near, ring, 0.0]))
	for i in n:
		var j := (i + 1) % n
		o.li.append_array(PackedInt32Array([i0 + i, i0 + n + j, i0 + j, i0 + i, i0 + n + i, i0 + n + j]))
	for i in range(1, n - 1):
		o.li.append_array(PackedInt32Array([i0 + n, i0 + n + i + 1, i0 + n + i]))

# A building's worth of it is one thing to draw.
func _done(b: int) -> void:
	var o: Out = _out[b]
	_out[b] = null
	var pair := []
	for k in 2:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var m := ArrayMesh.new()
		if k == 0:
			a[Mesh.ARRAY_VERTEX] = o.v
			a[Mesh.ARRAY_NORMAL] = o.n
			a[Mesh.ARRAY_COLOR] = o.c
			a[Mesh.ARRAY_TEX_UV] = o.uv
			a[Mesh.ARRAY_TEX_UV2] = o.uv2
			a[Mesh.ARRAY_CUSTOM0] = o.c0
			a[Mesh.ARRAY_CUSTOM1] = o.c1
			a[Mesh.ARRAY_CUSTOM2] = o.c2
			a[Mesh.ARRAY_CUSTOM3] = o.c3
			a[Mesh.ARRAY_INDEX] = o.ix
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FORMAT)
		else:
			a[Mesh.ARRAY_VERTEX] = o.lv
			a[Mesh.ARRAY_CUSTOM0] = o.lc
			a[Mesh.ARRAY_INDEX] = o.li
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = m, material_override = mat if k == 0 else seam, transform = Hos._xf(b), visible = false, custom_aabb = _box(b)})
		if k == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		pair.append(mi)
	_mi[b] = pair

# (what they are drawn from is laid about each one's own middle: it says nothing of where they are)
func _box(b: int) -> AABB:
	var d: Dictionary = Hos.BUILDINGS[b]
	var w: float = d["tall"].size() * 2.0 + 4.0
	return AABB(Vector3(-w, -2.0, -int(d["rows"]) * 4.0 - 4.0), Vector3(w * 2.0, int(d["tall"].max()) * 4.0 + 8.0, int(d["rows"]) * 4.0 + 10.0))

# ==== where they are ====

func put_up(on: bool) -> void:
	for p: Array in _mi:
		for mi: MeshInstance3D in p:
			mi.visible = on

# (one of them, for good)
func bury(s: Shard) -> void:
	_data[s.id * TEXELS * 4 + 3] = 0.0
	light(s, 0.0)

# A building's go a long way from it: it is drawn wherever they are.
func wide(b: int, on: bool) -> void:
	(_mi[b][0] as MeshInstance3D).custom_aabb = AABB(Vector3(-70.0, -8.0, -70.0), Vector3(140.0, 98.0, 140.0)) if on else _box(b)

func apart(b: int, k: float) -> void:
	(_mi[b][0] as MeshInstance3D).set_instance_shader_parameter("loose", k)

# Its middle, how it is turned from the way it stood, and how big, in its building's own space.
func place(s: Shard, at: Vector3, q: Quaternion, size: float) -> void:
	var i := s.id * TEXELS * 4
	_data[i] = at.x
	_data[i + 1] = at.y
	_data[i + 2] = at.z
	_data[i + 3] = size
	_data[i + 4] = q.x
	_data[i + 5] = q.y
	_data[i + 6] = q.z
	_data[i + 7] = q.w
	_dirty = true

func where(s: Shard) -> Transform3D:
	var i := s.id * TEXELS * 4
	return Transform3D(Basis(Quaternion(_data[i + 4], _data[i + 5], _data[i + 6], _data[i + 7])).scaled(Vector3.ONE * _data[i + 3]), Vector3(_data[i], _data[i + 1], _data[i + 2]))

# How red, how much of its glass has gone, whether its lamps burn.
func look(s: Shard, hot: float, broken := 0.0, lamps := 1.0) -> void:
	var i := s.id * TEXELS * 4 + 8
	_data[i] = hot
	_data[i + 1] = broken
	_data[i + 2] = lamps
	_dirty = true

func light(s: Shard, k: float) -> void:
	_data[s.id * TEXELS * 4 + 11] = k
	_dirty = true

# How much of the way it hung there it still has.
func held(s: Shard, k: float) -> void:
	_data[s.id * TEXELS * 4 + 15] = k
	_dirty = true

func home(s: Shard) -> void:
	place(s, s.at, Quaternion.IDENTITY, 1.0)
	look(s, 0.0)
	light(s, 1.0)
	held(s, 1.0)

# One of them and its light, for the map's rehearsal (main.gd _rehearse_fx).
static func pose(root: Node3D, at: Vector3) -> void:
	var img := Image.create_from_data(TEXELS, 1, false, Image.FORMAT_RGBAF, PackedFloat32Array([
		0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.5, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.05]).to_byte_array())
	var tex := ImageTexture.create_from_image(img)
	for k in 2:
		var v := PackedVector3Array([Vector3(-0.6, 0.0, 0.0), Vector3(0.0, 1.2, 0.0), Vector3(0.6, 0.0, 0.0)])
		var none := PackedFloat32Array()
		none.resize(12)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_CUSTOM0] = none
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
		if k == 0:
			a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
			a[Mesh.ARRAY_COLOR] = PackedColorArray([Color(0.0, 1.0, 0.0), Color(0.0, 1.0, 0.0), Color(0.0, 1.0, 0.0)])
			a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			a[Mesh.ARRAY_CUSTOM1] = none
			a[Mesh.ARRAY_CUSTOM2] = none
			a[Mesh.ARRAY_CUSTOM3] = none
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FORMAT if k == 0 else Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var sm := ShaderMaterial.new()
		sm.shader = load("res://scripts/hospital_shard.gdshader") if k == 0 else load("res://scripts/rain_seam.gdshader")
		sm.set_shader_parameter("shards", tex)
		if k == 1:
			sm.set_shader_parameter("light", 1.0)
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = m, material_override = sm})
		if k == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = at + Vector3(-1.0 + 2.0 * k, 1.0, 1.0)
