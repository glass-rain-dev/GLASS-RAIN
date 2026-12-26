extends RefCounted
# ---------------------------------------------------------------------------
# What the slums are put together from. A handful of shapes (SHAPES), each made
# once, and thousands of them laid wherever slum.gd says: a sheet of iron is
# ten waves wide whatever size it is cut to, a plank is a box. `put` lays one;
# `commit` gathers them by shape and by the piece of ground they stand on
# (PATCH) and draws each lot in one go. What stops you is made apart, plainly:
# `hull` a lump with flat sides, `slab` a box.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const FK = preload("res://scripts/fortkit.gd")
const PIECE = preload("res://scripts/slum_piece.gdshader")
const SHEET_LOOK = preload("res://scripts/slum_sheet.gdshader")
const CLOTH_LOOK = preload("res://scripts/slum_cloth.gdshader")

enum {SHEET, BOX, ROD, DRUM, TYRE, BAG, LUMP, TANK, DISH, CHAIR, BALL, TARP, HANG}
# what a piece is made of (slum.gdshaderinc)
enum {TIN, ZINC, PLATE, BOARD, PLY, STUCCO, BLOCK, PLASTIC, RUBBER, CARD, LINO, CEILING, ENAMEL, GLOW, EARTH, CLOTH, CONCRETE}
const SOUNDS := {TIN: "steel", ZINC: "steel", PLATE: "steel", BOARD: "wood", PLY: "wood", EARTH: "earth", ENAMEL: "steel"}
const PATCH := 24.0
const BAKE := 1 << 20        # a layer nothing in play is on: what is there only keeps the navmesh out (slum.gd)

class Bin:
	var data := PackedFloat32Array()
	var n := 0
	var lo := Vector3(1e6, 1e6, 1e6)
	var hi := Vector3(-1e6, -1e6, -1e6)

static var _made := {}       # shape -> its mesh, once a session

var bins := {}               # Vector3i(shape, patch x, patch z) -> Bin
var frame := Transform3D()   # where a whole thing being built stands
var region: Node3D           # its solids go under this (the navmesh reads them)
var piece: ShaderMaterial
var sheet_mat: ShaderMaterial
var cloth: ShaderMaterial
var count := 0
var mats: Array[ShaderMaterial] = []
var _bodies := {}            # patch -> its StaticBody3D
var _seed := 0
var adrift := -1.0           # 0 to 1: what is put down now is afloat, and heaves together on that beat (slum_storm.gd)

func _init(nav: Node3D) -> void:
	region = nav
	piece = own(PIECE)
	sheet_mat = own(SHEET_LOOK)
	cloth = own(CLOTH_LOOK)

# A material of the slums', that knows its light and how wet it is.
func own(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("grain", Tex.masonry_grain())
	mats.append(m)
	return m

func every(name: String, value: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(name, value)

func light_by(pic: Texture3D, at: Vector3, size: Vector3) -> void:
	every("light_map", pic)
	every("light_at", at)
	every("light_size", size)

# ---- laying a piece ----

func put(shape: int, xf: Transform3D, col: Color, kind: float, worn := 0.5, more := 0.0) -> void:
	xf = frame * xf
	var o := xf.origin
	var key := Vector3i(shape, floori(o.x / PATCH), floori(o.z / PATCH))
	var b: Bin = bins.get(key)
	if b == null:
		b = Bin.new()
		bins[key] = b
	_seed += 1
	var x := xf.basis.x
	var y := xf.basis.y
	var z := xf.basis.z
	b.data.append_array(PackedFloat32Array([x.x, y.x, z.x, o.x, x.y, y.y, z.y, o.y, x.z, y.z, z.z, o.z,
		col.r, col.g, col.b, 1.0 if adrift < 0.0 else 2.0 + adrift, float(_seed % 997) * 0.317, kind, worn, more]))
	b.n += 1
	b.lo = b.lo.min(o)
	b.hi = b.hi.max(o)
	count += 1

# A block of a size, its middle at xf.
func box(size: Vector3, xf: Transform3D, col: Color, kind: int, worn := 0.5, more := 0.0) -> void:
	if FK.log_boxes:
		FK.boxes.append([size, frame * xf, piece])      # (tools/probes/zfight.gd)
	put(BOX, Transform3D(Basis(xf.basis.x * size.x, xf.basis.y * size.y, xf.basis.z * size.z), xf.origin), col, float(kind), worn, more)

# A length of timber or bar from a to b, `w` wide and `h` deep, its depth as near `up` as it goes.
func beam(a: Vector3, b: Vector3, w: float, h: float, col: Color, kind := BOARD, worn := 0.5, more := 0.0, up := Vector3.UP) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	d /= l
	var x := up.cross(d)
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT.cross(d)
	x = x.normalized()
	put(BOX, Transform3D(Basis(x * w, d * l, x.cross(d) * h), (a + b) * 0.5), col, float(kind), worn, more)

# A pole or a pipe.
func rod(a: Vector3, b: Vector3, r: float, col: Color, kind := PLATE, worn := 0.5, more := 0.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	d /= l
	var x := (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
	put(ROD, Transform3D(Basis(x * r * 2.0, d * l, x.cross(d) * r * 2.0), a), col, float(kind), worn, more)

# A sheet of iron: its foot's middle at `foot`, `along` its length, facing `out`.
func sheet(foot: Vector3, along: Vector3, out: Vector3, w: float, col: Color, kind := TIN, worn := 0.5) -> void:
	var l := along.length()
	if l < 0.05:
		return
	var y := along / l
	var x := y.cross(out).normalized()
	put(SHEET, Transform3D(Basis(x * w, along, x.cross(y) * 0.018), foot), col, float(kind), worn)

# A cloth pulled out flat between corners: `a` one, `x` and `z` its two sides,
# sagging `sag` in the middle.
func tarp(a: Vector3, x: Vector3, z: Vector3, col: Color, sag := 0.25, worn := 0.5, loose := 1.0) -> void:
	put(TARP, Transform3D(Basis(x, z.cross(x).normalized(), z), a), col, maxf(sag, 0.002), worn, loose)

# A cloth hung from its top edge, from a to b, `drop` long.
func hang(a: Vector3, b: Vector3, drop: float, col: Color, worn := 0.4, loose := 1.0) -> void:
	var x := b - a
	put(HANG, Transform3D(Basis(x, Vector3.UP * drop, x.cross(Vector3.UP).normalized()), a), col, 0.0, worn, loose)

# ---- what stops you ----

func body(at: Vector3) -> StaticBody3D:
	var key := Vector2i(floori(at.x / PATCH), floori(at.z / PATCH))
	if not _bodies.has(key):
		var b := StaticBody3D.new()
		region.add_child(b)
		_bodies[key] = b
	return _bodies[key]

# A lump with flat sides, from its corners.
func hull(pts: PackedVector3Array, sound := "") -> CollisionShape3D:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var own := PackedVector3Array()
	for p in pts:
		own.append(p - c)
	var shape := ConvexPolygonShape3D.new()
	shape.points = own
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = c
	Surfaces.tag(cs, sound)
	body(c).add_child(cs)
	return cs

func slab(size: Vector3, xf: Transform3D, sound := "") -> CollisionShape3D:
	xf = frame * xf
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	Surfaces.tag(cs, sound)
	body(xf.origin).add_child(cs)
	return cs

# ---- drawn ----

func commit(parent: Node3D) -> void:
	for key: Vector3i in bins:
		var b: Bin = bins[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = shape_mesh(key.x)
		mm.instance_count = b.n
		mm.buffer = b.data
		mm.custom_aabb = AABB(b.lo - Vector3.ONE * 4.0, b.hi - b.lo + Vector3.ONE * 8.0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = sheet_mat if key.x == SHEET else (cloth if key.x >= TARP else piece)
		parent.add_child(mi)
	bins.clear()

# ---------------------------------------------------------------- shapes ----

class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	func at(p: Vector3, nn: Vector3, t := Vector2.ZERO) -> int:
		v.append(p)
		n.append(nn)
		uv.append(t)
		return v.size() - 1

	# a triangle wound to face its normals
	func tri(a: int, b: int, c: int) -> void:
		if (v[b] - v[a]).cross(v[c] - v[a]).dot(n[a] + n[b] + n[c]) > 0.0:
			idx.append_array([a, c, b])
		else:
			idx.append_array([a, b, c])

	func quad(p: Array, nn: Vector3) -> void:
		var b := v.size()
		for q: Vector3 in p:
			at(q, nn)
		tri(b, b + 1, b + 2)
		tri(b, b + 2, b + 3)

	func block(c: Vector3, h: Vector3) -> void:
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = h[(ax + 1) % 3]
				var w := Vector3.ZERO
				w[(ax + 2) % 3] = h[(ax + 2) % 3]
				var o := c + nn * h[ax]
				quad([o - u - w, o + u - w, o + u + w, o - u + w], nn)

	# a shape turned on a wheel: `sec` its outline, (radius, height) from the bottom up
	func lathe(sec: Array, sides: int, soft := true) -> void:
		for k in sec.size() - 1:
			var a: Vector2 = sec[k]
			var b: Vector2 = sec[k + 1]
			var d := b - a
			var sn := Vector2(d.y, -d.x).normalized()
			var base := v.size()
			for s in sides + 1:
				var t := TAU * float(s) / float(sides)
				var dir := Vector3(cos(t), 0.0, sin(t))
				var nn := (dir * sn.x + Vector3.UP * sn.y).normalized()
				at(dir * a.x + Vector3.UP * a.y, nn, Vector2(float(s) / float(sides), a.y))
				at(dir * b.x + Vector3.UP * b.y, nn, Vector2(float(s) / float(sides), b.y))
			for s in sides:
				var i := base + s * 2
				if a.x > 0.0001:
					tri(i, i + 2, i + 1)
				if b.x > 0.0001:
					tri(i + 1, i + 2, i + 3)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

static func shape_mesh(k: int) -> ArrayMesh:
	if _made.has(k):
		return _made[k]
	var s := Shape.new()
	match k:
		SHEET:
			# two faces a wave: a peak and a trough, and the shader rounds them off
			for i in 21:
				var x := float(i) / 20.0 - 0.5
				var z := 0.5 if i % 2 == 0 else -0.5
				s.at(Vector3(x, 0.0, z), Vector3(0.0, 0.0, 1.0), Vector2(x + 0.5, 0.0))
				s.at(Vector3(x, 1.0, z), Vector3(0.0, 0.0, 1.0), Vector2(x + 0.5, 1.0))
			for i in 20:
				s.tri(i * 2, i * 2 + 1, i * 2 + 2)
				s.tri(i * 2 + 1, i * 2 + 3, i * 2 + 2)
		BOX:
			s.block(Vector3.ZERO, Vector3.ONE * 0.5)
		ROD:
			s.lathe([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.0, 1.0)], 8)
		DRUM:
			# a 200 litre drum, one across and one tall
			s.lathe([Vector2(0.0, 0.03), Vector2(0.47, 0.03), Vector2(0.5, 0.0), Vector2(0.5, 0.02), Vector2(0.49, 0.03), Vector2(0.49, 0.32), Vector2(0.505, 0.335),
				Vector2(0.505, 0.345), Vector2(0.49, 0.36), Vector2(0.49, 0.64), Vector2(0.505, 0.655), Vector2(0.505, 0.665), Vector2(0.49, 0.68), Vector2(0.49, 0.97),
				Vector2(0.5, 0.98), Vector2(0.5, 1.0), Vector2(0.47, 0.975), Vector2(0.0, 0.975)], 16)
		TYRE:
			# lying flat, one across, its width its height
			s.lathe([Vector2(0.28, 0.1), Vector2(0.3, 0.02), Vector2(0.4, 0.0), Vector2(0.47, 0.06), Vector2(0.5, 0.2), Vector2(0.5, 0.8), Vector2(0.47, 0.94), Vector2(0.4, 1.0),
				Vector2(0.3, 0.98), Vector2(0.28, 0.9), Vector2(0.33, 0.8), Vector2(0.33, 0.2), Vector2(0.28, 0.1)], 14)
		BAG:
			_bag(s)
		LUMP:
			_lump(s)
		TANK:
			# the blue water tank on every roof: one across, one tall
			s.lathe([Vector2(0.0, 0.0), Vector2(0.44, 0.0), Vector2(0.47, 0.03), Vector2(0.47, 0.2), Vector2(0.5, 0.23), Vector2(0.5, 0.29), Vector2(0.47, 0.32), Vector2(0.47, 0.5),
				Vector2(0.5, 0.53), Vector2(0.5, 0.59), Vector2(0.47, 0.62), Vector2(0.47, 0.76), Vector2(0.42, 0.84), Vector2(0.26, 0.92), Vector2(0.24, 0.92), Vector2(0.24, 0.98),
				Vector2(0.2, 1.0), Vector2(0.0, 1.0)], 14)
		DISH:
			var sec := []
			for i in 6:
				var r := 0.5 * float(i) / 5.0
				sec.append(Vector2(r, r * r * 0.62))
			for i in 6:
				var r := 0.5 * float(5 - i) / 5.0
				sec.append(Vector2(r, r * r * 0.62 + 0.02))
			s.lathe(sec, 14)
		CHAIR:
			_chair(s)
		BALL:
			var sec := []
			for i in 7:
				var t := PI * float(i) / 6.0
				sec.append(Vector2(0.5 * sin(t), -0.5 * cos(t)))
			s.lathe(sec, 10)
		TARP:
			for j in 9:
				for i in 9:
					s.at(Vector3(float(i) / 8.0, 0.0, float(j) / 8.0), Vector3.UP, Vector2(float(i) / 8.0, float(j) / 8.0))
			for j in 8:
				for i in 8:
					var q := j * 9 + i
					s.tri(q, q + 1, q + 9)
					s.tri(q + 1, q + 10, q + 9)
		HANG:
			for j in 6:
				for i in 7:
					s.at(Vector3(float(i) / 6.0, -float(j) / 5.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector2(float(i) / 6.0, float(j) / 5.0))
			for j in 5:
				for i in 6:
					var q := j * 7 + i
					s.tri(q, q + 1, q + 7)
					s.tri(q + 1, q + 8, q + 7)
	var m := s.mesh()
	_made[k] = m
	return m

# A full sack on its side: a box gone soft.
static func _bag(s: Shape) -> void:
	for j in 7:
		var b := PI * (float(j) / 6.0 - 0.5)
		for i in 11:
			var a := TAU * float(i) / 10.0
			var d := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
			var p := Vector3(signf(d.x) * pow(absf(d.x), 0.55), signf(d.y) * pow(absf(d.y), 0.75), signf(d.z) * pow(absf(d.z), 0.6)) * 0.5
			s.at(p, Vector3(d.x, d.y * 1.4, d.z).normalized())
	for j in 6:
		for i in 10:
			var q := j * 11 + i
			if j > 0:
				s.tri(q, q + 1, q + 11)
			if j < 5:
				s.tri(q + 1, q + 12, q + 11)

# A broken lump of something: twenty flat faces.
static func _lump(s: Shape) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in pts.size():
		pts[i] = (pts[i] as Vector3).normalized() * rng.randf_range(0.36, 0.56)
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	for k in range(0, f.size(), 3):
		var a: Vector3 = pts[f[k]]
		var b: Vector3 = pts[f[k + 1]]
		var c: Vector3 = pts[f[k + 2]]
		var nn := (b - a).cross(c - a).normalized()
		if nn.dot(a + b + c) < 0.0:
			nn = -nn
		var base := s.at(a, nn)
		s.at(b, nn)
		s.at(c, nn)
		s.tri(base, base + 1, base + 2)

# The one plastic chair there is in all the world: a metre across is a metre,
# its seat 0.44 up, its back slotted.
static func _chair(s: Shape) -> void:
	s.block(Vector3(0.0, 0.43, 0.02), Vector3(0.23, 0.014, 0.22))
	for x: float in [-0.2, 0.2]:
		s.block(Vector3(x * 1.08, 0.215, -0.19), Vector3(0.024, 0.215, 0.024))
		s.block(Vector3(x * 1.08, 0.215, 0.2), Vector3(0.024, 0.215, 0.024))
		s.block(Vector3(x * 1.18, 0.64, 0.02), Vector3(0.026, 0.013, 0.2))
		s.block(Vector3(x * 1.18, 0.53, -0.16), Vector3(0.018, 0.11, 0.02))
		s.block(Vector3(x * 1.12, 0.64, 0.225), Vector3(0.024, 0.21, 0.016))
	s.block(Vector3(0.0, 0.83, 0.24), Vector3(0.235, 0.035, 0.014))
	for k in 5:
		s.block(Vector3(-0.15 + 0.075 * float(k), 0.62, 0.235), Vector3(0.018, 0.19, 0.008))
