extends RefCounted
# Building kit for the fortress map.
#
# The old fort was some two thousand separate box nodes, every one a hard-edged
# cube in one flat colour. This kit builds the same stone as merged geometry:
# every block is chamfered (its edges catch the low sun, which is most of what
# separates masonry from a cube), and everything sharing a material in one
# 48 m cell is one mesh, so the fort can carry ten times the detail (merlons,
# corbels, slits, roofs) for fewer draw calls than the bare boxes cost. The
# collision stays plain boxes and cylinders on one static body.
#
# Also here: boulders, layered pines, grass cards and a dawn sky.
const Build = preload("res://scripts/build.gd")

const CELL := 96.0

const Surfaces = preload("res://scripts/surfaces.gd")

# ------------------------------------------------------------------ batch ----

var _st := {}          # [material, cell] key -> SurfaceTool
var _mat := {}         # key -> material
var _shadow := {}      # key -> casts shadows
var cell := CELL       # merge cell edge; the far city uses one huge cell
static var log_boxes := false      # (a probe's: tools/probes/zfight.gd) every box laid while on...
static var boxes: Array = []       # ...as [size, transform, material]
var body: StaticBody3D
var frame := Transform3D.IDENTITY   # everything laid from here on is laid in this frame (a builder sets it to place a whole piece, turned and moved)
var clip: Array = []   # AABBs (world space) where nothing is laid while it is set: a block or cylinder whose middle is in one is left out (the Stronghold's typhoon: its breach, which main's holes cut the walls' boxes for)

func _init(parent: Node) -> void:
	body = StaticBody3D.new()
	parent.add_child(body)

func _tool(mat: Material, at: Vector3, shadow: bool) -> SurfaceTool:
	var key := "%d|%d|%d|%s" % [mat.get_instance_id(), int(floor(at.x / cell)), int(floor(at.z / cell)), shadow]
	if not _st.has(key):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = t
		_mat[key] = mat
		_shadow[key] = shadow
	return _st[key]

func collide_box(size: Vector3, xf: Transform3D, surface := "") -> CollisionShape3D:
	xf = frame * xf
	var cs := CollisionShape3D.new()
	Surfaces.tag(cs, surface)
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	body.add_child(cs)
	return cs

func collide_cyl(r: float, h: float, xf: Transform3D, surface := "") -> void:
	xf = frame * xf
	var cs := CollisionShape3D.new()
	Surfaces.tag(cs, surface)
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.transform = xf
	body.add_child(cs)

# Unseen, of any shape whose sides nowhere go in: its corners.
func collide_hull(corners: PackedVector3Array, xf := Transform3D.IDENTITY, surface := "") -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	Surfaces.tag(cs, surface)
	var hull := ConvexPolygonShape3D.new()
	hull.points = corners
	cs.shape = hull
	cs.transform = frame * xf
	body.add_child(cs)
	return cs

# A block, its edges chamfered by `bevel` (-1: a share of its thinnest side).
func box(size: Vector3, xf: Transform3D, mat: Material, collide := true, bevel := -1.0, shadow := true) -> void:
	xf = frame * xf
	if _clipped(xf.origin):
		return
	if log_boxes:
		boxes.append([size, xf, mat])
	var b := bevel if bevel >= 0.0 else minf(0.14, minf(size.x, minf(size.y, size.z)) * 0.14)
	_chamfer(_tool(mat, xf.origin, shadow), size * 0.5, b, xf)
	if collide:
		_collide_raw(BoxShape3D.new(), size, xf, mat)

# A cylinder or a frustum (r1 at the top), along its own Y, capped.
func cyl(r0: float, r1: float, h: float, xf: Transform3D, mat: Material, collide := true, seg := 16, shadow := true) -> void:
	xf = frame * xf
	if _clipped(xf.origin):
		return
	_frustum(_tool(mat, xf.origin, shadow), r0, r1, h, seg, xf, true, r1 > 0.001)
	if collide:
		var c := CylinderShape3D.new()
		c.radius = maxf(r0, r1)
		c.height = h
		_collide_raw(c, Vector3.ZERO, xf, mat)

func _clipped(at: Vector3) -> bool:
	for c: AABB in clip:
		if c.has_point(at):
			return true
	return false

# A finished mesh's surfaces (already wound for Godot), moved by `xf`.
func arrays(a: Array, xf: Transform3D, mat: Material, shadow := true) -> void:
	xf = frame * xf
	var t := _tool(mat, xf.origin, shadow)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		idx = a[Mesh.ARRAY_INDEX]
	var nb := xf.basis.inverse().transposed()
	if idx.is_empty():
		for k in v.size():
			t.set_normal((nb * n[k]).normalized())
			t.add_vertex(xf * v[k])
	else:
		for k in idx:
			t.set_normal((nb * n[k]).normalized())
			t.add_vertex(xf * v[k])

# A shape already in world space (box and cyl have applied the frame once).
func _collide_raw(s: Shape3D, size: Vector3, xf: Transform3D, mat: Material) -> void:
	if s is BoxShape3D:
		(s as BoxShape3D).size = size
	var cs := CollisionShape3D.new()
	Surfaces.tag(cs, Surfaces.finish(mat))
	cs.shape = s
	cs.transform = xf
	body.add_child(cs)

func commit(parent: Node, finishes: Dictionary = {}) -> void:
	for key in _st:
		var am: ArrayMesh = (_st[key] as SurfaceTool).commit()
		if am.get_surface_count() == 0:
			continue
		am.surface_set_material(0, finishes.get(_mat[key], _mat[key]))
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadow[key] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	_st.clear()

# --------------------------------------------------------------- geometry ----

# One triangle, wound so its front faces `out` (Godot fronts are clockwise:
# a triangle whose right-hand normal points outward is turned round).
static func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var s := b; b = c; c = s
		var sn := nb; nb = nc; nc = sn
	t.set_normal(na); t.add_vertex(a)
	t.set_normal(nb); t.add_vertex(b)
	t.set_normal(nc); t.add_vertex(c)

# A flat convex polygon with outward normal `n`, points in any order.
static func _poly(t: SurfaceTool, pts: Array, n: Vector3, xf: Transform3D) -> void:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var u: Vector3 = ((pts[0] as Vector3) - c).normalized()
	var w := n.cross(u)
	pts.sort_custom(func(p, q): return atan2((p - c).dot(w), (p - c).dot(u)) < atan2((q - c).dot(w), (q - c).dot(u)))
	var wn := (xf.basis.inverse().transposed() * n).normalized()
	var wo := xf.basis * n
	for k in range(1, pts.size() - 1):
		_tri(t, xf * (pts[0] as Vector3), xf * (pts[k] as Vector3), xf * (pts[k + 1] as Vector3), wn, wn, wn, wo)

# A box with half-extents `h`, every edge cut back by `b`: six faces, twelve
# chamfer strips, eight corner facets.
static func _chamfer(t: SurfaceTool, h: Vector3, b: float, xf: Transform3D) -> void:
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.45)
	if b <= 0.002:
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var pts: Array = []
				for i in [-1.0, 1.0]:
					for j in [-1.0, 1.0]:
						var p := Vector3.ZERO
						p[ax] = sg * h[ax]
						p[(ax + 1) % 3] = i * h[(ax + 1) % 3]
						p[(ax + 2) % 3] = j * h[(ax + 2) % 3]
						pts.append(p)
				_poly(t, pts, n, xf)
		return
	var g := h - Vector3(b, b, b)
	# faces
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var pts: Array = []
			for i in [-1.0, 1.0]:
				for j in [-1.0, 1.0]:
					var p := Vector3.ZERO
					p[ax] = sg * h[ax]
					p[(ax + 1) % 3] = i * g[(ax + 1) % 3]
					p[(ax + 2) % 3] = j * g[(ax + 2) % 3]
					pts.append(p)
			_poly(t, pts, n, xf)
	# edge chamfers: the edge along axis `ax`, at signs (sa, sb) on the other two
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for sa in [-1.0, 1.0]:
			for sb in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[a1] = sa
				n[a2] = sb
				n = n.normalized()
				var pts: Array = []
				for e in [-1.0, 1.0]:
					var p := Vector3.ZERO
					p[ax] = e * g[ax]
					p[a1] = sa * h[a1]
					p[a2] = sb * g[a2]
					pts.append(p)
					var q := Vector3.ZERO
					q[ax] = e * g[ax]
					q[a1] = sa * g[a1]
					q[a2] = sb * h[a2]
					pts.append(q)
				_poly(t, pts, n, xf)
	# corners
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var n := Vector3(sx, sy, sz).normalized()
				_poly(t, [Vector3(sx * h.x, sy * g.y, sz * g.z), Vector3(sx * g.x, sy * h.y, sz * g.z),
					Vector3(sx * g.x, sy * g.y, sz * h.z)], n, xf)

# A frustum along Y (r0 at the foot, r1 at the head), smooth-sided.
static func _frustum(t: SurfaceTool, r0: float, r1: float, h: float, seg: int, xf: Transform3D, cap0: bool, cap1: bool) -> void:
	var nb := xf.basis.inverse().transposed()
	var slope := (r0 - r1) / h
	for s in seg:
		var a0 := TAU * float(s) / float(seg)
		var a1 := TAU * float(s + 1) / float(seg)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var n0 := (nb * (d0 + Vector3(0.0, slope, 0.0))).normalized()
		var n1 := (nb * (d1 + Vector3(0.0, slope, 0.0))).normalized()
		var p00 := xf * (d0 * r0 + Vector3(0.0, -h * 0.5, 0.0))
		var p01 := xf * (d1 * r0 + Vector3(0.0, -h * 0.5, 0.0))
		var p10 := xf * (d0 * r1 + Vector3(0.0, h * 0.5, 0.0))
		var p11 := xf * (d1 * r1 + Vector3(0.0, h * 0.5, 0.0))
		var out := xf.basis * (d0 + d1)
		_tri(t, p00, p01, p10, n0, n1, n0, out)
		if r1 > 0.001:
			_tri(t, p01, p11, p10, n1, n1, n0, out)
		if cap0:
			var cn := (nb * Vector3.DOWN).normalized()
			_tri(t, xf * Vector3(0.0, -h * 0.5, 0.0), p00, p01, cn, cn, cn, xf.basis * Vector3.DOWN)
		if cap1:
			var cn := (nb * Vector3.UP).normalized()
			_tri(t, xf * Vector3(0.0, h * 0.5, 0.0), p10, p11, cn, cn, cn, xf.basis * Vector3.UP)

# ------------------------------------------------------------------ rocks ----

# A boulder: a sphere pushed in and out by noise, flattened, with smooth normals
# recomputed so it reads as weathered stone rather than a ball.
static func rock(sd: int, size: Vector3) -> ArrayMesh:
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.5, height = 1.0, radial_segments = 14, rings = 8})
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	Build.props(n, {seed = sd, frequency = 1.6, fractal_octaves = 3})
	for k in v.size():
		var p := v[k]
		var d := p.normalized() if p.length() > 0.0001 else Vector3.UP
		var bump := 1.0 + n.get_noise_3dv(d * 1.3) * 0.38
		p = d * 0.5 * bump
		p.y = maxf(p.y, -0.18)                 # a flat underside that sits in the ground
		v[k] = p * size
	a[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.set_smooth_group(0)
	st.generate_normals()
	return st.commit()

# --------------------------------------------------------------- the pines ----

# A pine, as one mesh with two surfaces (bark, needles): a tapering trunk with a
# flare at its foot, and six to eight whorls of boughs (redone 2026-12-09,
# asked for: the tiers were smooth cones stacked up, a toy's tree). Each whorl
# is six to eight boughs out from the trunk, each a broad leaf of needles with a
# raised midrib drooping from where it leaves the trunk, overlapping the next,
# some longer, some short, now and then one missing, each whorl turned from the
# last; inside them a dark core (the old skirt, small) so that between the boughs
# you see into the tree, not through it. The needles carry their light in the
# vertex colour: dark at the trunk, bright at the tips and at the top, so the
# tree has depth (the needles' material is copied with vertex colour on; the
# snowy one reads COLOR itself). `h` is its height; `low` where the lowest
# boughs start (a close stand self-prunes its).
static func pine(sd: int, h: float, bark: Material, needles: Material, low := 0.2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	_frustum(tb, 0.035 * h, 0.008 * h, h * 0.92, 8, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.46, 0.0)), false, false)
	_frustum(tb, 0.06 * h, 0.035 * h, h * 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.02, 0.0)), false, false)
	var tn := SurfaceTool.new()
	tn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whorls := rng.randi_range(6, 8)
	var rot := rng.randf() * TAU
	for k in whorls:
		var u := float(k) / float(whorls - 1)
		var y0 := h * lerpf(low, 0.84, pow(u, 0.9))
		var r := h * lerpf(0.29, 0.07, u) * rng.randf_range(0.88, 1.1)
		var lift := lerpf(0.9, 1.08, u)                  # (the top's new growth catches the light)
		# the core: a small dark skirt round the trunk, under the boughs
		tn.set_color(Color(0.34, 0.34, 0.34) * lift)
		_skirt(tn, r * 0.5, h * lerpf(0.2, 0.12, u), Vector3(0.0, y0 - r * 0.12, 0.0), rng.randi(), rng.randf() * TAU)
		var n := rng.randi_range(6, 8) if u < 0.75 else rng.randi_range(5, 6)
		rot += rng.randf_range(0.3, 0.5) * TAU / float(n)
		for b in n:
			if u < 0.7 and rng.randf() < 0.09:
				continue                                    # (a bough gone)
			var a := rot + TAU * (float(b) + rng.randf_range(-0.2, 0.2)) / float(n)
			var L := r * rng.randf_range(0.72, 1.12)
			_bough(tn, Vector3(0.0, y0 + r * 0.22, 0.0), a, L, h * 0.012, lift * rng.randf_range(0.86, 1.1), rng)
	# the leader: a last skirt and a spike
	tn.set_color(Color(0.95, 0.95, 0.95))
	_skirt(tn, h * 0.04, h * 0.12, Vector3(0.0, h * 0.86, 0.0), rng.randi(), 0.0)
	tb.index()
	tn.index()
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	tn.commit(am)
	am.surface_set_material(1, _vcol(needles))
	if OS.get_environment("NOLOD") == "1":
		return am
	# its LODs (a few ms a pine): a far tree is drawn from a halved and halved
	# again copy, so a forest costs about what the stacked cones did
	var im := ImporterMesh.new()
	for i in am.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, am.surface_get_arrays(i), [], {}, am.surface_get_material(i))
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

static var _vcols: Dictionary = {}

# The needles' material with vertex colour on (a copy, made once a material).
static func _vcol(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	if not _vcols.has(m):
		var c := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
		c.vertex_color_use_as_albedo = true
		_vcols[m] = c
	return _vcols[m]

# One bough: from `root` (on the trunk's axis) out along the angle `a` to `L`,
# dropping as it goes, a broad leaf of needles (0.6 of its length across at its
# widest, so a whorl's boughs overlap into one ragged layer) with a raised
# midrib and its edges hung low, so it has a body seen side on, and an
# underside. Dark where it leaves the trunk, bright (`lit`) at its tip.
static func _bough(t: SurfaceTool, root: Vector3, a: float, L: float, trunk: float, lit: float, rng: RandomNumberGenerator) -> void:
	var d := Vector3(cos(a), 0.0, sin(a))
	var s := Vector3(-d.z, 0.0, d.x)                       # across it
	var droop := rng.randf_range(0.34, 0.5)
	var w := L * rng.randf_range(0.55, 0.68)
	var dip := L * 0.13                                    # (its edges hang below the midrib)
	var at := func(f: float, half: float, side: float) -> Vector3:
		var y := -L * droop * pow(f, 1.4) - dip * absf(side) * (1.0 - f * 0.4)
		return root + d * maxf(L * f, trunk) + s * side * half + Vector3(0.0, y, 0.0)
	var p0: Vector3 = at.call(0.0, 0.0, 0.0)
	var p1: Vector3 = at.call(0.42, 0.0, 0.0)
	var p2: Vector3 = at.call(0.74, 0.0, 0.0)
	var p3: Vector3 = at.call(1.0, 0.0, 0.0)
	var l0: Vector3 = at.call(0.0, w * 0.16, -1.0)
	var r0: Vector3 = at.call(0.0, w * 0.16, 1.0)
	var l1: Vector3 = at.call(0.42, w * 0.5 * rng.randf_range(0.82, 1.12), -1.0)
	var r1: Vector3 = at.call(0.42, w * 0.5 * rng.randf_range(0.82, 1.12), 1.0)
	var l2: Vector3 = at.call(0.74, w * 0.36 * rng.randf_range(0.75, 1.15), -1.0)
	var r2: Vector3 = at.call(0.74, w * 0.36 * rng.randf_range(0.75, 1.15), 1.0)
	var up := (d * 0.55 + Vector3(0.0, 0.85, 0.0)).normalized()     # (lit as a canopy, not as facets)
	var nl := (up - s * 0.4).normalized()
	var nr := (up + s * 0.4).normalized()
	var c0 := Color(0.36, 0.36, 0.36) * lit
	var c1 := Color(0.62, 0.62, 0.62) * lit
	var c2 := Color(0.85, 0.85, 0.85) * lit
	var c3 := Color(1.0, 1.0, 1.0) * lit
	var top := Vector3(0.0, 1.0, 0.0)
	_trc(t, p0, l0, p1, up, nl, up, c0, c0, c1, top)
	_trc(t, l0, l1, p1, nl, nl, up, c0, c1, c1, top)
	_trc(t, p0, p1, r0, up, up, nr, c0, c1, c0, top)
	_trc(t, r0, p1, r1, nr, up, nr, c0, c1, c1, top)
	_trc(t, p1, l1, p2, up, nl, up, c1, c1, c2, top)
	_trc(t, l1, l2, p2, nl, nl, up, c1, c2, c2, top)
	_trc(t, p1, p2, r1, up, up, nr, c1, c2, c1, top)
	_trc(t, r1, p2, r2, nr, up, nr, c1, c2, c2, top)
	_trc(t, l2, p3, p2, nl, up, up, c2, c3, c2, top)
	_trc(t, p2, p3, r2, up, up, nr, c2, c3, c2, top)
	var dn := Vector3(0.0, -1.0, 0.0)
	var under := (d * 0.3 + Vector3(0.0, -0.4, 0.0)).normalized()
	var cu := Color(0.26, 0.26, 0.26) * lit
	_trc(t, l0, r0, r1, under, under, under, cu, cu, cu, dn)
	_trc(t, l0, r1, l1, under, under, under, cu, cu, cu, dn)
	_trc(t, l1, r1, r2, under, under, under, cu, cu, cu, dn)
	_trc(t, l1, r2, l2, under, under, under, cu, cu, cu, dn)
	_trc(t, l2, r2, p3, under, under, under, cu, cu, c1 * 0.6, dn)

# _tri with a colour at each corner.
static func _trc(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var sp := b; b = c; c = sp
		var sn := nb; nb = nc; nc = sn
		var sc := cb; cb = cc; cc = sc
	t.set_color(ca); t.set_normal(na); t.add_vertex(a)
	t.set_color(cb); t.set_normal(nb); t.add_vertex(b)
	t.set_color(cc); t.set_normal(nc); t.add_vertex(c)

# One needle tier: a ragged cone whose rim droops and whose underside is a
# shallow dome, so it has thickness from below.
static func _skirt(t: SurfaceTool, r: float, h: float, at: Vector3, sd: int, rot: float) -> void:
	const SEG := 11
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var top := at + Vector3(0.0, h, 0.0)
	var under := at + Vector3(0.0, h * 0.18, 0.0)
	var rim: Array = []
	for s in SEG:
		var a := rot + TAU * float(s) / float(SEG)
		var rr := r * rng.randf_range(0.82, 1.12)
		rim.append(at + Vector3(cos(a) * rr, -h * rng.randf_range(0.0, 0.12), sin(a) * rr))
	for s in SEG:
		var p0: Vector3 = rim[s]
		var p1: Vector3 = rim[(s + 1) % SEG]
		var mid := (p0 + p1) * 0.5 - at
		var out := Vector3(mid.x, 0.0, mid.z).normalized()
		var n0 := (Vector3(p0.x - at.x, 0.0, p0.z - at.z).normalized() + Vector3(0.0, 0.55, 0.0)).normalized()
		var n1 := (Vector3(p1.x - at.x, 0.0, p1.z - at.z).normalized() + Vector3(0.0, 0.55, 0.0)).normalized()
		_tri(t, p0, p1, top, n0, n1, Vector3.UP, out + Vector3(0.0, 0.5, 0.0))
		_tri(t, p0, p1, under, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)

# --------------------------------------------------------------- the grass ----

# A tuft: three cards crossed at 60 degrees, normals turned up so a tuft lights
# like the turf it grows from instead of going black on its far side.
static func tuft_mesh(w: float, h: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * float(k) / 3.0
		var d := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var p := [-d, d, d + Vector3(0.0, h, 0.0), -d + Vector3(0.0, h, 0.0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		# both windings, both with the normal up: a back face drawn by switching
		# culling off would be lit from underneath and go black
		for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
			for i in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[i])
				st.add_vertex(p[i])
	var am := st.commit()
	am.surface_set_material(0, mat)
	return am

# ------------------------------------------------------------------- sky -----

const SKY_SHADER := """
shader_type sky;
uniform vec3 zenith : source_color = vec3(0.16, 0.24, 0.42);
uniform vec3 horizon : source_color = vec3(0.86, 0.62, 0.46);
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.32);
uniform vec3 ground : source_color = vec3(0.14, 0.14, 0.15);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.78, 0.6);
uniform vec3 cloud_dark : source_color = vec3(0.32, 0.33, 0.42);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float coverage = 0.52;
uniform float sun_amt = 1.0;      // how much of the sun shows: its disc, its glow, the light on the clouds (the storm puts it out)

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(smoothstep(-0.02, 0.62, up), 0.7));
	vec3 sd = LIGHT0_DIRECTION;
	float to_sun = max(dot(d, sd), 0.0);
	col += glow * (pow(to_sun, 6.0) * 0.55 + pow(to_sun, 48.0) * 0.6) * smoothstep(-0.1, 0.1, up + 0.05) * sun_amt;
	col += vec3(1.0, 0.9, 0.75) * smoothstep(0.9993, 0.9997, to_sun) * 6.0 * sun_amt;
	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.12) * 0.11 + vec2(TIME * 0.0015, 0.0);
		float n = texture(cloud_noise, uv).r * 0.62 + texture(cloud_noise, uv * 2.7 + 0.31).r * 0.28 + texture(cloud_noise, uv * 7.1).r * 0.1;
		float c = smoothstep(coverage, coverage + 0.22, n) * smoothstep(0.0, 0.16, up);
		float lit = pow(to_sun, 3.0) * 0.8 * sun_amt + 0.25 + (1.0 - n) * 0.3;
		vec3 cc = mix(cloud_dark, cloud_lit, clamp(lit, 0.0, 1.0));
		col = mix(col, cc, c * 0.92);
	}
	col = mix(col, ground, smoothstep(0.0, -0.12, up));
	COLOR = col;
}
"""

static func sky_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SKY_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var n := FastNoiseLite.new()
	Build.props(n, {
		seed = 9137, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.012, fractal_octaves = 5,
	})
	var nt := NoiseTexture2D.new()
	Build.props(nt, {noise = n, width = 512, height = 512, seamless = true})
	m.set_shader_parameter("cloud_noise", nt)
	return m

# ------------------------------------------------------- the storm --------

const RAIN_GLASS := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(0.36, 0.44, 0.54, 0.13);
uniform sampler2D drops : filter_linear_mipmap, repeat_enable;
uniform float flash = 0.0;
uniform float streaks = 1.0;     // how much runs down it (the Penthouse sets these by the storm)
uniform float beads = 1.0;       // ...and how much clings to it
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// the pane's own coordinates: along it, and up
	vec2 uv = vec2(wp.x + wp.z, wp.y);
	float t = TIME;
	// rivulets: noise pulled long and running down, each lane at its own speed
	float lane = texture(drops, vec2(uv.x * 0.9, 0.37)).r;
	float run = texture(drops, vec2(uv.x * 3.1, uv.y * 0.16 + t * (0.25 + lane * 0.35))).r;
	float streak = smoothstep(0.64, 0.8, run);
	// beads clinging to the glass, shifting slowly
	float bead = smoothstep(0.71, 0.76, texture(drops, uv * 1.9 + vec2(0.0, t * 0.015)).r);
	float wet = max(streak * 0.85 * streaks, bead * beads);
	ALBEDO = tint.rgb + vec3(0.18, 0.2, 0.24) * wet + vec3(0.6, 0.66, 0.8) * flash * 0.5;
	ALPHA = clamp(tint.a + wet * 0.22 + flash * 0.12, 0.0, 1.0);
	ROUGHNESS = mix(0.05, 0.015, wet);
	SPECULAR = 0.7;
	EMISSION = vec3(0.55, 0.62, 0.8) * flash * 0.35;
}
"""

static func rain_glass() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = RAIN_GLASS
	var m := ShaderMaterial.new()
	m.shader = sh
	var n := FastNoiseLite.new()
	Build.props(n, {
		seed = 4471, noise_type = FastNoiseLite.TYPE_CELLULAR, frequency = 0.035,
		cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE,
	})
	var nt := NoiseTexture2D.new()
	Build.props(nt, {noise = n, width = 256, height = 256, seamless = true})
	m.set_shader_parameter("drops", nt)
	return m

const STORM_SKY := """
shader_type sky;
uniform vec3 zenith : source_color = vec3(0.008, 0.01, 0.018);
uniform vec3 horizon : source_color = vec3(0.06, 0.055, 0.07);
uniform vec3 city_glow : source_color = vec3(0.5, 0.27, 0.12);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float flash = 0.0;
void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.55, up));
	// the city's sodium glow, bleeding up from below the horizon
	col += city_glow * exp(-max(up + 0.02, 0.0) * 10.0) * 0.55;
	// the cloud deck, lit from beneath by the city and whitened by the strikes
	vec2 uv = d.xz / (abs(up) + 0.18) * 0.07 + vec2(TIME * 0.006, TIME * 0.002);
	float n = texture(cloud_noise, uv).r * 0.65 + texture(cloud_noise, uv * 2.4 + 0.2).r * 0.35;
	float c = smoothstep(0.3, 0.68, n) * smoothstep(-0.04, 0.2, up);
	vec3 cloud = vec3(0.018, 0.02, 0.028) + city_glow * 0.32 * exp(-up * 5.0) + vec3(0.55, 0.6, 0.78) * flash * n;
	col = mix(col, cloud, c);
	col += vec3(0.22, 0.25, 0.33) * flash * smoothstep(-0.05, 0.5, up);
	col = mix(col, vec3(0.02, 0.02, 0.03) + city_glow * 0.06, smoothstep(-0.03, -0.25, up));
	COLOR = col;
}
"""

# The catacombs' sky, seen only up the drowned yard's shaft: a moonlit overcast,
# the cloud deck lit grey-blue from above with darker rents in it, the moon a
# glow behind it, the whole sky whitened by the strikes.
const GRAVE_SKY := """
shader_type sky;
uniform vec3 sky_col : source_color = vec3(0.045, 0.052, 0.075);
uniform vec3 cloud_col : source_color = vec3(0.17, 0.185, 0.235);
uniform vec3 moon_dir = vec3(-0.32, 0.84, -0.44);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float flash = 0.0;
void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 md = normalize(moon_dir);
	float m = max(dot(d, md), 0.0);
	vec2 uv = d.xz / (up + 0.25) * 0.09 + vec2(TIME * 0.012, TIME * 0.004);
	float n = texture(cloud_noise, uv).r * 0.6 + texture(cloud_noise, uv * 2.7 + 0.3).r * 0.4;
	float c = smoothstep(0.32, 0.62, n);
	vec3 col = mix(sky_col, cloud_col * (0.8 + 0.5 * n), c);
	col += vec3(0.32, 0.36, 0.46) * (pow(m, 7.0) * 0.16 + pow(m, 70.0) * 0.5) * (1.0 - c * 0.55);
	col += vec3(0.55, 0.6, 0.78) * flash * (0.35 + 0.65 * n);
	COLOR = col;
}
"""

static func grave_sky() -> ShaderMaterial:
	var m := storm_sky()
	var nt: Variant = m.get_shader_parameter("cloud_noise")
	var sh := Shader.new()
	sh.code = GRAVE_SKY
	m.shader = sh
	m.set_shader_parameter("cloud_noise", nt)
	return m

static func storm_sky() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = STORM_SKY
	var m := ShaderMaterial.new()
	m.shader = sh
	var n := FastNoiseLite.new()
	Build.props(n, {
		seed = 717, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.01, fractal_octaves = 5,
	})
	var nt := NoiseTexture2D.new()
	Build.props(nt, {noise = n, width = 512, height = 512, seamless = true})
	m.set_shader_parameter("cloud_noise", nt)
	return m
