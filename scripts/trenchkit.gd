extends RefCounted
# Ground with trenches cut in it (THE EMPLACEMENT's). A trench is a piece: a
# polygon seen from above and the floor in it. The ground is laid in square
# cells with every piece cut out of each; what was cut is that piece's floor;
# and wherever a cut ground edge stands over a floor, the wall between them.
# The three meet vertex for vertex, so there is no crack to see through and no
# lip to trip on, and one concave body per surface is all there is to stand on.
#
# Pieces given first win where they overlap (a trench over the ramp run into
# it, so the ramp's foot can be laid long and nobody sees the join).
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")

var ground := Callable()         # h(x, z): the ground's height
var wear := Callable()           # 0 clean snow .. 1 trodden to mud, at (x, z) (it goes in the ground's vertex colour)
var pieces: Array = []           # {poly, box (Rect2), floor (Callable (x, z) -> y), kind}

func add(poly: PackedVector2Array, floor_at: Callable, kind: String) -> void:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	pieces.append({poly = poly, box = Rect2(lo, hi - lo), floor = floor_at, kind = kind})

# A trench along a line of points, `half` to either side.
func add_line(line: Array, half: float, floor_at: Callable, kind: String) -> void:
	for poly: PackedVector2Array in Geometry2D.offset_polyline(PackedVector2Array(line), half, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
		if not Geometry2D.is_polygon_clockwise(poly):
			add(poly, floor_at, kind)

func add_rect(r: Rect2, floor_at: Callable, kind: String) -> void:
	add(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), floor_at, kind)

# Which piece a point is in (-1: none, it is ground).
func piece_at(p: Vector2) -> int:
	for i in pieces.size():
		var q: Dictionary = pieces[i]
		if (q["box"] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, q["poly"]):
			return i
	return -1

# What you would stand on there: a floor, or the ground.
func top(x: float, z: float) -> float:
	var i := piece_at(Vector2(x, z))
	return float((pieces[i]["floor"] as Callable).call(x, z)) if i >= 0 else float(ground.call(x, z))

# How far a point of the ground is from the nearest piece of these kinds.
func away(p: Vector2, kinds: Array, most := 8.0) -> float:
	var d := most
	for q: Dictionary in pieces:
		if not (q["kind"] in kinds) or not (q["box"] as Rect2).grow(d).has_point(p):
			continue
		var poly: PackedVector2Array = q["poly"]
		if Geometry2D.is_point_in_polygon(p, poly):
			return 0.0
		for i in poly.size():
			d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])))
	return d

# The lengths of wall of the pieces of `kind`: [from, to, the way into the
# trench] each, wherever there is ground beyond the edge (a mouth onto another
# piece is no wall).
func walls(kind: String, least := 0.6) -> Array:
	var out: Array = []
	for i in pieces.size():
		var q: Dictionary = pieces[i]
		if q["kind"] != kind:
			continue
		var poly: PackedVector2Array = q["poly"]
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var l := a.distance_to(b)
			if l < 0.05:
				continue
			var d := (b - a) / l
			var inn := Vector2(-d.y, d.x)                 # (counter-clockwise: the inside is on its left)
			if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + inn * 0.05, poly):
				inn = -inn
			var n := maxi(1, ceili(l / 0.2))
			var from := -1.0
			for s in n + 1:
				var u := (float(s) + 0.5) / float(n)
				var open := s >= n or piece_at(a + d * l * u - inn * 0.08) >= 0 or piece_at(a + d * l * u + inn * 0.08) != i
				if not open and from < 0.0:
					from = float(s) / float(n)
				elif open and from >= 0.0:
					var to := float(s) / float(n)
					if (to - from) * l >= least:
						out.append([a + d * l * from, a + d * l * to, inn])
					from = -1.0
	return out

# Lay it all over `r`, in cells of `step`: {ground, floor, wall} each kind ->
# [verts, normals, colours]. `cells` is set aside for the drawing and standing
# on (draw).
var _sheets := {}

func lay(r: Rect2, step: float) -> void:
	_sheets.clear()
	var nx := ceili(r.size.x / step)
	var nz := ceili(r.size.y / step)
	for j in nz:
		for i in nx:
			var at := r.position + Vector2(i, j) * step
			var cr := Rect2(at, Vector2(step, step))
			var near: Array = []
			for k in pieces.size():
				if cr.intersects(pieces[k]["box"] as Rect2, true):
					near.append(k)
			var rest: Array = [PackedVector2Array([cr.position, Vector2(cr.end.x, cr.position.y), cr.end, Vector2(cr.position.x, cr.end.y)])]
			var cut := false
			for k: int in near:
				var poly: PackedVector2Array = pieces[k]["poly"]
				var left: Array = []
				for c: PackedVector2Array in rest:
					for f: PackedVector2Array in Geometry2D.intersect_polygons(c, poly):
						cut = true
						_flat(f, pieces[k]["floor"], "floor:" + str(pieces[k]["kind"]), false)
					for g: PackedVector2Array in Geometry2D.clip_polygons(c, poly):
						left.append(g)
				rest = left
			for g: PackedVector2Array in rest:
				_flat(g, ground, "ground", true)
				if cut:
					_edges(g)

func _sheet(key: String) -> Array:
	if not _sheets.has(key):
		_sheets[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	return _sheets[key]

func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca := Color.BLACK, cb := Color.BLACK, cc := Color.BLACK) -> void:
	var s := _sheet(key)
	var flip := (b - a).cross(c - a).dot(na + nb + nc) > 0.0       # (Godot's front faces are clockwise)
	var v: PackedVector3Array = s[0]
	var n: PackedVector3Array = s[1]
	var col: PackedColorArray = s[2]
	if flip:
		v.append_array([a, c, b])
		n.append_array([na, nc, nb])
		col.append_array([ca, cc, cb])
	else:
		v.append_array([a, b, c])
		n.append_array([na, nb, nc])
		col.append_array([ca, cb, cc])
	s[0] = v
	s[1] = n
	s[2] = col

func _slope(h: Callable, x: float, z: float) -> Vector3:
	const E := 0.35
	return Vector3(float(h.call(x - E, z)) - float(h.call(x + E, z)), 2.0 * E, float(h.call(x, z - E)) - float(h.call(x, z + E))).normalized()

func _flat(p: PackedVector2Array, h: Callable, key: String, worn: bool) -> void:
	if p.size() < 3 or _area(p) < 0.0004:
		return
	var idx := Geometry2D.triangulate_polygon(p)
	if idx.is_empty():
		for k in range(1, p.size() - 1):
			idx.append_array([0, k, k + 1])
	var v: Array = []
	var n: Array = []
	var c: Array = []
	for q in p:
		v.append(Vector3(q.x, float(h.call(q.x, q.y)), q.y))
		n.append(_slope(h, q.x, q.y))
		c.append(Color(float(wear.call(q.x, q.y)), 0.0, 0.0) if worn and wear.is_valid() else Color.BLACK)
	for k in range(0, idx.size(), 3):
		_tri(key, v[idx[k]], v[idx[k + 1]], v[idx[k + 2]], n[idx[k]], n[idx[k + 1]], n[idx[k + 2]], c[idx[k]], c[idx[k + 1]], c[idx[k + 2]])

# The walls under a cut cell's edges: where there is a floor just past one.
func _edges(p: PackedVector2Array) -> void:
	var mid := Vector2.ZERO
	for q in p:
		mid += q / float(p.size())
	for k in p.size():
		var a := p[k]
		var b := p[(k + 1) % p.size()]
		var l := a.distance_to(b)
		if l < 0.004:
			continue
		var d := (b - a) / l
		var out := Vector2(d.y, -d.x)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.004, p):
			out = -out
		var i := piece_at((a + b) * 0.5 + out * 0.02)
		if i < 0:
			continue
		var fl: Callable = pieces[i]["floor"]
		var ha := float(ground.call(a.x, a.y))
		var hb := float(ground.call(b.x, b.y))
		var fa := minf(float(fl.call(a.x, a.y)), ha)
		var fb := minf(float(fl.call(b.x, b.y)), hb)
		if ha - fa < 0.02 and hb - fb < 0.02:
			continue
		var n := Vector3(out.x, 0.0, out.y)
		var key := "wall:" + str(pieces[i]["kind"])
		var ta := Vector3(a.x, ha, a.y)
		var tb := Vector3(b.x, hb, b.y)
		var la := Vector3(a.x, fa, a.y)
		var lb := Vector3(b.x, fb, b.y)
		# (the colour's green carries how far under the lip it is, for the shader's snow and frost)
		var ca := Color(0.0, clampf((ha - fa) / 4.0, 0.0, 1.0), 0.0)
		var cb := Color(0.0, clampf((hb - fb) / 4.0, 0.0, 1.0), 0.0)
		if ha - fa > 0.001:
			_tri(key, ta, la, lb, n, n, n, Color.BLACK, ca, cb)
		if hb - fb > 0.001:
			_tri(key, ta, lb, tb, n, n, n, Color.BLACK, cb, Color.BLACK)

# Draw every sheet under `scene` and stand each on a body under `region`.
# `finishes` maps a sheet's key to [material, what it sounds like].
func draw(scene: Node, region: Node, finishes: Dictionary) -> void:
	for key: String in _sheets:
		var s: Array = _sheets[key]
		var f: Array = finishes[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s[0]
		arr[Mesh.ARRAY_NORMAL] = s[1]
		arr[Mesh.ARRAY_COLOR] = s[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, f[0])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		scene.add_child(mi)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(s[0])
		var cs := CollisionShape3D.new()
		cs.shape = shape
		Surfaces.tag(cs, f[1])
		var body := StaticBody3D.new()
		body.add_child(cs)
		region.add_child(body)
