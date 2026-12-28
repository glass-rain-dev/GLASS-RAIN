extends RefCounted
# Dead and drowned trees: bald cypress with buttressed, fluted bases and
# branches dripping Spanish moss (Fallback's valley has them for its broadleaves,
# fallback_art.gd) and bare snags (the Homestead's grounds). It was the Mire's
# kit; the Causeway that stands there now has its own (marsh_kit.gd).
const Build = preload("res://scripts/build.gd")

# ---------------------------------------------------------------- cypress ----

# A bald cypress, as one mesh with two surfaces (bark, moss): a trunk that
# flares into fluted buttresses where it meets the water and narrows up a
# leaning, wandering bole; branches reaching out and sagging at their ends;
# and moss hanging off every branch in long grey-green strands. `h` is its
# height. The bark surface carries no UVs (the material maps in world space);
# the moss does.
static func cypress(sd: int, h: float, bark: Material, moss: Material, leaf: Material, leafy := true) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tm := SurfaceTool.new()
	tm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tl := SurfaceTool.new()
	tl.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the bole's path: a lean and a wander
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(0.01, 0.05)
	var path: Array = []
	var rads: Array = []
	var p := Vector3(0.0, -0.6, 0.0)
	var r_base := h * rng.randf_range(0.03, 0.037)
	var rings := maxi(10, int(h / 0.5))
	var wob := Vector3.ZERO
	var ph := rng.randf() * TAU
	for k in rings + 1:
		var u := float(k) / float(rings)
		path.append(p)
		rads.append(lerpf(r_base, r_base * 0.22, pow(u, 0.7)))
		wob += Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.04
		p += Vector3(0.0, (h * 0.9 + 0.6) / float(rings), 0.0) + lean + wob * 0.12
	const SIDES := 14
	var lobes := rng.randi_range(5, 7)
	var rings_pts: Array = []
	for k in path.size():
		var c: Vector3 = path[k]
		var y := c.y + 0.6
		var flare := 1.0 + 1.5 * exp(-maxf(y, 0.0) / (h * 0.075))       # the swelling at the waterline
		var flute := exp(-maxf(y, 0.0) / (h * 0.11))                     # and the buttresses running up into it
		var ring: Array = []
		for s in SIDES:
			var a := TAU * float(s) / float(SIDES)
			var lobe := pow(maxf(0.0, cos(float(lobes) * a + ph)), 1.5)
			var rr: float = float(rads[k]) * flare * (1.0 + flute * (lobe * 0.9 - 0.25)) * (1.0 + 0.05 * sin(a * 3.0 + float(k) * 0.7))
			ring.append(c + Vector3(cos(a) * rr, 0.0, sin(a) * rr))
		rings_pts.append(ring)
	for k in rings_pts.size() - 1:
		var r0: Array = rings_pts[k]
		var r1: Array = rings_pts[k + 1]
		var c0: Vector3 = path[k]
		var c1: Vector3 = path[k + 1]
		for s in SIDES:
			var a0: Vector3 = r0[s]
			var b0: Vector3 = r0[(s + 1) % SIDES]
			var a1: Vector3 = r1[s]
			var b1: Vector3 = r1[(s + 1) % SIDES]
			_quad(tb, a0, b0, b1, a1, (a0 - c0).normalized(), (b0 - c0).normalized(), (b1 - c1).normalized(), (a1 - c1).normalized())
	var top: Vector3 = path[path.size() - 1]
	var tr: Array = rings_pts[rings_pts.size() - 1]
	for s in SIDES:
		_tri(tb, tr[s], tr[(s + 1) % SIDES], top + Vector3(0.0, 0.2, 0.0), Vector3.UP)
	# limbs out of the upper bole, each with branchlets, sagging at their ends;
	# the crown flat-topped and wide, as an old cypress's is
	var tips: Array = []            # [where, how big a spray]
	var hangs: Array = []           # where moss hangs from
	var nbr := rng.randi_range(8, 12)
	for b in nbr:
		var u := lerpf(0.4, 0.95, (float(b) + rng.randf()) / float(nbr))
		var ki := mini(int(u * float(rings)), rings - 1)
		var root: Vector3 = path[ki]
		var rr0: float = float(rads[ki]) * 0.5
		var yaw := TAU * float(b) / float(nbr) * 2.4 + rng.randf_range(-0.4, 0.4)
		var len := h * rng.randf_range(0.2, 0.32) * (1.2 - u * 0.5)
		var dir := Vector3(cos(yaw), rng.randf_range(0.25, 0.7), sin(yaw)).normalized()
		var pts: Array = [root]
		var q := root
		for j in 5:
			q += dir * (len / 5.0)
			dir = (dir + Vector3(0.0, -0.13, 0.0) + Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18))).normalized()
			pts.append(q)
		_branch(tb, pts, rr0, 0.035)
		tips.append([pts[pts.size() - 1], 1.0])
		for j in range(1, pts.size()):
			hangs.append([pts[j], u])
			if j >= 2 and rng.randf() < 0.75:
				# a branchlet
				var at: Vector3 = pts[j]
				var bd := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 0.5), rng.randf_range(-0.9, 0.9))).normalized()
				var bl := rng.randf_range(0.7, 1.6)
				var mid := at + bd * bl * 0.55
				var end := at + bd * bl + Vector3(0.0, -0.15, 0.0)
				_branch(tb, [at, mid, end], rr0 * 0.35, 0.012)
				tips.append([end, 0.75])
				hangs.append([mid, u])
	# a knot of short limbs at the top, spread flat
	for t in 4:
		var yaw := rng.randf() * TAU
		var e := top + Vector3(cos(yaw) * rng.randf_range(0.6, 1.4), rng.randf_range(0.3, 0.8), sin(yaw) * rng.randf_range(0.6, 1.4))
		_branch(tb, [top - Vector3(0.0, 0.4, 0.0), e], float(rads[rings]) * 0.8, 0.02)
		tips.append([e, 0.9])
	# the foliage: feathery sprays of needles at the ends, fanned out flat
	if leafy:
		for tp in tips:
			var at: Vector3 = tp[0]
			var sz: float = float(tp[1]) * rng.randf_range(1.6, 2.6)
			for c in 3:
				_spray(tl, at + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.2), rng.randf_range(-0.3, 0.3)), sz * rng.randf_range(0.7, 1.0),
					rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
	# the moss: long pale strands off every limb, and a few off the bole
	for hg in hangs:
		if rng.randf() < 0.2:
			continue
		var at: Vector3 = hg[0]
		# never down past head height over the boardwalks: a curtain of it there
		# would hide a man on the planks
		var room := at.y - 5.2
		if room < 0.6:
			continue
		for m in rng.randi_range(2, 4):
			var o := at + Vector3(rng.randf_range(-0.4, 0.4), -0.05, rng.randf_range(-0.4, 0.4))
			_strand(tm, o, minf(rng.randf_range(1.2, 3.6) * (0.7 + 0.5 * float(hg[1])), room), rng.randf_range(0.35, 0.7), rng.randf() * PI)
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	tm.commit(am)
	am.surface_set_material(1, moss)
	if leafy:
		tl.commit(am)
		am.surface_set_material(2, leaf)
	return am

# A spray of needles: a card laid out flat-ish (tilted by `tilt`), turned by
# `yaw`, both faces drawn, its normal up like the canopy it is part of.
static func _spray(t: SurfaceTool, c: Vector3, s: float, yaw: float, tilt: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var p := [c + b * Vector3(-s * 0.5, 0.0, -s * 0.5), c + b * Vector3(s * 0.5, 0.0, -s * 0.5), c + b * Vector3(s * 0.5, 0.0, s * 0.5), c + b * Vector3(-s * 0.5, 0.0, s * 0.5)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
		for i in tri:
			t.set_normal(Vector3.UP)
			t.set_uv(uv[i])
			t.add_vertex(p[i])

# A dead snag: the same bole with no moss, broken off short and splintered,
# a couple of bare limbs.
static func snag(sd: int, h: float, bark: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(0.05, 0.16)
	var pts: Array = []
	var p := Vector3(0.0, -0.5, 0.0)
	for k in 6:
		pts.append(p)
		p += Vector3(0.0, (h + 0.5) / 5.0, 0.0) + lean + Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
	_branch(tb, pts, h * 0.06, h * 0.025)
	var top: Vector3 = pts[pts.size() - 1]
	for s in 5:                                        # the splintered break
		var a := TAU * float(s) / 5.0 + rng.randf()
		_branch(tb, [top - Vector3(0.0, 0.1, 0.0) + Vector3(cos(a), 0.0, sin(a)) * h * 0.02, top + Vector3(cos(a) * 0.05, rng.randf_range(0.2, 0.6), sin(a) * 0.05)], h * 0.012, 0.004)
	for b in rng.randi_range(2, 3):
		var root: Vector3 = pts[rng.randi_range(2, 4)]
		var yaw := rng.randf() * TAU
		var d := Vector3(cos(yaw), rng.randf_range(0.2, 0.8), sin(yaw)).normalized()
		_branch(tb, [root, root + d * h * 0.18, root + d * h * 0.3 + Vector3(0.0, -0.3, 0.0)], h * 0.018, 0.01)
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	return am

# A tapering tube along a polyline (radius r0 at the start, r1 at the end).
static func _branch(t: SurfaceTool, pts: Array, r0: float, r1: float) -> void:
	const SIDES := 6
	var m := pts.size()
	var rings: Array = []
	var ref := Vector3.UP
	for k in m:
		var a: Vector3 = pts[maxi(k - 1, 0)]
		var b: Vector3 = pts[mini(k + 1, m - 1)]
		var d := (b - a).normalized()
		if absf(d.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var x := d.cross(ref).normalized()
		var y := x.cross(d).normalized()
		var r := lerpf(r0, r1, float(k) / float(m - 1))
		var ring: Array = []
		for s in SIDES:
			var ang := TAU * float(s) / float(SIDES)
			ring.append((pts[k] as Vector3) + (x * cos(ang) + y * sin(ang)) * r)
		rings.append(ring)
	for k in m - 1:
		var ra: Array = rings[k]
		var rb: Array = rings[k + 1]
		var ca: Vector3 = pts[k]
		var cb: Vector3 = pts[k + 1]
		for s in SIDES:
			var a0: Vector3 = ra[s]
			var b0: Vector3 = ra[(s + 1) % SIDES]
			var a1: Vector3 = rb[s]
			var b1: Vector3 = rb[(s + 1) % SIDES]
			_quad(t, a0, b0, b1, a1, (a0 - ca).normalized(), (b0 - ca).normalized(), (b1 - cb).normalized(), (a1 - cb).normalized())

# A hanging strand of moss: two crossed cards that narrow and fray toward the
# bottom, both sides drawn, lit from above like the canopy they hang in.
static func _strand(t: SurfaceTool, top: Vector3, len: float, w: float, yaw: float) -> void:
	for k in 2:
		var a := yaw + PI * 0.5 * float(k)
		var d := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var sway := Vector3(cos(a + 1.3), 0.0, sin(a + 1.3)) * len * 0.08
		var p := [top - d, top + d, top + d * 0.35 + Vector3(0.0, -len, 0.0) + sway, top - d * 0.35 + Vector3(0.0, -len, 0.0) + sway]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(0.8, 1), Vector2(0.2, 1)]
		for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
			for i in tri:
				t.set_normal(Vector3.UP)
				t.set_uv(uv[i])
				t.add_vertex(p[i])

# A quad a-b-c-d round a ring (a, b on the lower ring, c over b, d over a),
# as two triangles clockwise seen from outside: Godot's front faces.
static func _quad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	t.set_normal(na); t.add_vertex(a)
	t.set_normal(nb); t.add_vertex(b)
	t.set_normal(nc); t.add_vertex(c)
	t.set_normal(na); t.add_vertex(a)
	t.set_normal(nc); t.add_vertex(c)
	t.set_normal(nd); t.add_vertex(d)

static func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	t.set_normal(n); t.add_vertex(a)
	t.set_normal(n); t.add_vertex(b)
	t.set_normal(n); t.add_vertex(c)
