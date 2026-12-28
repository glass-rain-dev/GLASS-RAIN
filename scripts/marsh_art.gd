extends RefCounted
# ---------------------------------------------------------------------------
# The marsh under the Causeway and the mountains either side of it (main.gd,
# LEVEL 10, says where it runs: MIRE_PATH, mire_pt, mire_half). Its bed and its
# bounds, which are only solid; its banks; the islands of mud and the logs; the
# cypress, dead ones out in it and a crowd of living ones round its edge; the
# reeds; the slopes and what stands on them; and last the water, once
# everything that stands in it is there for it to know of (marsh_kit.gd Ground).
# ---------------------------------------------------------------------------
const Main = preload("res://scripts/main.gd")
const Kit = preload("res://scripts/causeway_kit.gd")
const Marsh = preload("res://scripts/marsh_kit.gd")
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const E = Kit.EARTH
const B = Kit.BARK

var game: Node3D                # main
var fk: RefCounted              # its FortKit: what stops you goes through it
var k: Kit
var water_y := 0.45
var keep: Array = []            # [frame, middle, half x, half z] of what stands in the marsh: nothing grows there
var posts: Array = []           # what breaks the water, round and square (causeway_art.gd's too)
var blocks: Array = []
var trunks: Array = []          # [where, how thick] of every trunk (for the reeds)
var beds: Array = []            # [where, how far round]: reeds, and still water in them
var mats := {}                  # bark, leaf, reed, water
var _nz: FastNoiseLite
var _fine: FastNoiseLite

# ---------------------------------------------------- its bed, its bounds ----

func bed() -> void:
	var L := Main.mire_len()
	# the mud under the water, in slabs along the marsh, running on past both ends
	# under the mountains' feet (a hair apart in height, so their tops never fight)
	var s := -16.0
	var i := 0
	while s <= L + 16.0:
		var sc := clampf(s, 0.0, L)
		var t := Main.mire_dir(sc)
		var at := Main.mire_pt(sc) + Vector3(t.x, 0.0, t.y) * (s - sc)
		fk.collide_box(Vector3(2.0 * (Main.mire_half(sc) + 7.0), 1.0, 6.5), Transform3D(Basis(Vector3.UP, Main.mire_yaw(sc)),
			at + Vector3(0.0, -0.5 - 0.004 * float(i % 2), 0.0)), "mud")
		s += 4.0
		i += 1
	# the bounds: unseen walls along both edges and across both ends (the banks,
	# the trees and the mist close it off; the ends stand over the deck)
	s = 0.0
	while s <= L:
		for side: float in [1.0, -1.0]:
			Surfaces.hide(fk.collide_box(Vector3(2.0, 20.0, 6.5), Transform3D(Basis(Vector3.UP, Main.mire_yaw(s)), Main.mire_pt(s, side * (Main.mire_half(s) + 1.5), 9.0))))
		s += 4.0
	for e in [[-1.5, 0.0], [L + 1.5, L]]:
		var sc: float = e[1]
		var t := Main.mire_dir(sc)
		Surfaces.hide(fk.collide_box(Vector3(2.0 * Main.mire_half(sc) + 10.0, 30.0, 2.0), Transform3D(Basis(Vector3.UP, Main.mire_yaw(sc)),
			Main.mire_pt(sc, 0.0, 14.0) + Vector3(t.x, 0.0, t.y) * (float(e[0]) - sc))))

# ----------------------------------------------------------- the mountains ----

const RUN_ON := 74.0                  # how far the valley goes on past either end before the mountains close it

# How far past the marsh's edge a place lies (less than nothing in it): the
# marsh runs on past both its ends, widening, into the mist.
static func _past(x: float, z: float) -> float:
	var L := Main.mire_len()
	var n := Main.mire_near(Vector3(x, 0.0, z))
	for e: float in [-1.0, 1.0]:
		var sc := 0.0 if e < 0.0 else L
		var c := Main.mire_pt(sc)
		var t := Main.mire_dir(sc) * e
		var on := (x - c.x) * t.x + (z - c.z) * t.y
		if on > 0.0:
			return maxf(absf((x - c.x) * t.y - (z - c.z) * t.x) - Main.mire_half(sc) - on * 0.12, on - RUN_ON)
	return n.z - Main.mire_half(clampf(n.x, 0.0, L))

# How high the ground stands `d` metres past the marsh's edge.
func height(d: float, x: float, z: float) -> float:
	if d < -1.5:
		return -2.0
	if _nz == null:
		_nz = FastNoiseLite.new()
		Build.props(_nz, {seed = 1061, frequency = 0.012, fractal_type = FastNoiseLite.FRACTAL_RIDGED, fractal_octaves = 5})
	var r := 0.5 + 0.5 * _nz.get_noise_2d(x, z)
	var foot := smoothstep(-1.5, 12.0, d) * (9.0 + 4.0 * r)     # the wooded feet, coming steep out of the water
	var flank := smoothstep(6.0, 70.0, d) * (30.0 + 26.0 * r)   # and the mountain behind, ridged
	return -1.0 + foot + flank

# The bank as it is drawn: the same, with the hummocks and runnels of its own foot.
func _shore(d: float, x: float, z: float) -> float:
	if _fine == null:
		_fine = FastNoiseLite.new()
		Build.props(_fine, {seed = 1012, frequency = 0.19, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, fractal_type = FastNoiseLite.FRACTAL_FBM, fractal_octaves = 3})
	var low := 1.0 - smoothstep(3.0, 12.0, d)
	var lift := 1.05 * exp(-pow((d - 1.1) * 0.75, 2.0))          # (a low bank of mud before the slope starts)
	var brow := smoothstep(6.0, 9.0, d) * (1.0 - smoothstep(13.4, 16.4, d))   # (and its brow broken)
	return height(d, x, z) + low * (lift + 0.75 * _fine.get_noise_2d(x, z) * smoothstep(-1.6, 0.6, d)) \
		+ brow * (1.9 * _fine.get_noise_2d(x * 0.5, z * 0.5) + 0.7 * _fine.get_noise_2d(x * 1.7, z * 1.7))

# Both slopes: along the marsh's edge a strip laid close, whose foot is mud and
# dead sedge; behind it one sheet over the whole map, each point raised by how
# far it lies past the edge (so it closes round both ends too).
func mountains() -> void:
	var L := Main.mire_len()
	const OUT := [-1.4, -0.5, 0.2, 0.8, 1.4, 2.1, 3.0, 4.2, 5.6, 7.1, 8.5, 9.9, 11.4, 13.2, 16.5]
	const STEP := 1.5
	var n := int((L + 8.0) / STEP)
	for side: float in [1.0, -1.0]:
		var pts: Array[PackedVector3Array] = []
		for i in n + 1:
			var s := -4.0 + STEP * float(i)
			var sc := clampf(s, 0.0, L)
			var t := Main.mire_dir(sc)
			var row := PackedVector3Array()
			for d: float in OUT:
				var p := Main.mire_pt(sc, side * (Main.mire_half(sc) + d)) + Vector3(t.x, 0.0, t.y) * (s - sc)
				p.y = _shore(d, p.x, p.z) + (0.12 if d > 9.0 else 0.0)
				row.append(p)
			pts.append(row)
		var m := OUT.size()
		var ns: Array[PackedVector3Array] = []
		for i in n + 1:
			var row := PackedVector3Array()
			for j in m:
				var a := pts[mini(i + 1, n)][j] - pts[maxi(i - 1, 0)][j]
				var b := pts[i][mini(j + 1, m - 1)] - pts[i][maxi(j - 1, 0)]
				var nm := a.cross(b)
				row.append((nm if nm.y > 0.0 else -nm).normalized())
			ns.append(row)
		k.small = false
		for i in n:
			for j in m - 1:
				var mat := E if j < 10 else Kit.SLOPE
				var c0 := Color(smoothstep(0.3, 2.4, float(OUT[j])) * (1.0 - 0.75 * smoothstep(4.0, 8.0, float(OUT[j]))), 0.0, 0.0, 1.0)
				k.col = c0
				var a := pts[i][j]
				var b := pts[i][j + 1]
				var c := pts[i + 1][j + 1]
				var d := pts[i + 1][j]
				if (c - a).cross(b - d).y > 0.0:
					k.quad_n(mat, a, d, c, b, ns[i][j], ns[i + 1][j], ns[i + 1][j + 1], ns[i][j + 1])
				else:
					k.quad_n(mat, a, b, c, d, ns[i][j], ns[i][j + 1], ns[i + 1][j + 1], ns[i + 1][j])
	k.col = Color.WHITE
	_sheet()

func _sheet() -> void:
	var L := Main.mire_len()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in Main.mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(110.0, 160.0)
	hi += Vector2(110.0, 160.0)
	const STEP := 4.0
	var nx := int((hi.x - lo.x) / STEP) + 1
	var nz := int((hi.y - lo.y) / STEP) + 1
	var v := PackedVector3Array()
	var past := PackedFloat32Array()
	v.resize(nx * nz)
	past.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := lo.x + float(i) * STEP
			var z := lo.y + float(j) * STEP
			var n := Main.mire_near(Vector3(x, 0.0, z))
			var d := _past(x, z)
			v[j * nx + i] = Vector3(x, height(d, x, z), z)
			past[j * nx + i] = d if n.x > 1.5 and n.x < L - 1.5 else 99.0
	var nm := PackedVector3Array()
	var col := PackedColorArray()
	nm.resize(v.size())
	col.resize(v.size())
	for j in nz:
		for i in nx:
			var hl := v[j * nx + maxi(i - 1, 0)].y
			var hr := v[j * nx + mini(i + 1, nx - 1)].y
			var hd := v[maxi(j - 1, 0) * nx + i].y
			var hu := v[mini(j + 1, nz - 1) * nx + i].y
			nm[j * nx + i] = Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
			col[j * nx + i] = Color(clampf(v[j * nx + i].y / 62.0, 0.0, 1.0), 0.0, 0.0, 1.0)
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			if v[a].y < -1.5 and v[b].y < -1.5 and v[c].y < -1.5 and v[d].y < -1.5:
				continue                      # (under the way: nothing to draw)
			if maxf(maxf(past[a], past[b]), maxf(past[c], past[d])) < 13.0:
				continue                      # (under the strip laid along the edge)
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, k.mats[Kit.SLOPE])
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)

# ------------------------------------------------------- its islands, logs ----

# The mud mounds: low islands of rooty mud, cover from the water (a block, not
# steps: walkable, their navmesh floated a metre over the mud round them and a
# man stood under it for good).
func islands() -> void:
	for e: Array in Main.MIRE_MOUNDS:
		var c := Main.mire_pt(float(e[0]), float(e[1]))
		var b := Basis(Vector3.UP, float(e[2]))
		fk.collide_box(Vector3(5.0, 1.0, 5.0), Transform3D(b, c + Vector3(0.0, 0.4, 0.0)), "mud")
		blocks.append([Transform3D(b, c), 2.7, 2.7])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([31, roundi(float(e[0]))])
		const RINGS := [0.0, 0.7, 1.3, 1.9, 2.35, 2.65, 2.95, 3.4, 4.0]
		const SIDES := 30
		var at: Array[PackedVector3Array] = []
		for r: float in RINGS:
			var row := PackedVector3Array()
			for q in SIDES:
				var a := TAU * float(q) / float(SIDES)
				var d := Vector2(cos(a), sin(a))
				d *= lerpf(1.0, 1.0 / maxf(absf(d.x), absf(d.y)), 0.62)       # (rounder than the block, never much inside it)
				var p := c + b * Vector3(d.x * r, 0.0, d.y * r)
				var h := lerpf(1.0, -0.35, smoothstep(2.35, 3.7, r)) + 0.16 * _bump(p.x * 1.3, p.z * 1.3) * (1.0 - smoothstep(3.2, 4.0, r)) + 0.12 * (1.0 - r / 4.0)
				row.append(Vector3(p.x, h, p.z))
			at.append(row)
		k.small = false
		for j in RINGS.size() - 1:
			for q in SIDES:
				var q1 := (q + 1) % SIDES
				k.col = Color(1.0 - smoothstep(1.9, 3.1, RINGS[j]) * 0.95, 1.0, 0.0, 1.0)
				var n0 := _ring_n(at, j, q)
				var n1 := _ring_n(at, j, q1)
				var n2 := _ring_n(at, j + 1, q1)
				var n3 := _ring_n(at, j + 1, q)
				k.quad_n(E, at[j][q], at[j][q1], at[j + 1][q1], at[j + 1][q], n0, n1, n2, n3)
		# roots over its edge and down into the water
		for q in 9:
			var a := rng.randf() * TAU
			var d := b * Vector3(cos(a), 0.0, sin(a))
			var side := d.cross(Vector3.UP)
			var w := rng.randf_range(-0.5, 0.5)
			_limb([c + d * 1.2 + Vector3(0.0, 0.92, 0.0), c + d * 2.3 + side * w * 0.5 + Vector3(0.0, 1.02, 0.0), c + d * 3.0 + side * w + Vector3(0.0, 0.62, 0.0), c + d * 3.6 + side * w * 1.6 + Vector3(0.0, -0.1, 0.0)], rng.randf_range(0.05, 0.11), 0.02, 0.3, rng)
	k.col = Color.WHITE

func _bump(x: float, z: float) -> float:
	if _fine == null:
		_shore(5.0, x, z)
	return _fine.get_noise_2d(x, z)

static func _ring_n(at: Array[PackedVector3Array], j: int, q: int) -> Vector3:
	var m := at[0].size()
	var out := at[mini(j + 1, at.size() - 1)][q] - at[maxi(j - 1, 0)][q]
	var round_ := at[maxi(j, 1)][(q + 1) % m] - at[maxi(j, 1)][posmod(q - 1, m)]
	var n := out.cross(round_)
	return (n if n.y > 0.0 else -n).normalized()

# A limb of wood along a few points, bent round between them.
func _limb(pts: Array, r0: float, r1: float, bare: float, rng: RandomNumberGenerator, sides := 6) -> void:
	var line := PackedVector3Array()
	var m := pts.size()
	for i in m - 1:
		for q in 3:
			var p: Vector3 = (pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, m - 1)], float(q) / 3.0)
			line.append(p)
	line.append(pts[m - 1])
	k.of(bare, rng.randf())
	k.col = Color.WHITE
	k.tube(B, line, r0, r1, sides, true)

# Logs lying in the water, their limbs broken off short.
func logs() -> void:
	for e: Array in Main.MIRE_LOGS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([32, roundi(float(e[0]))])
		var c := Main.mire_pt(float(e[0]), float(e[1]), 0.0)
		var b := Basis(Vector3.UP, Main.mire_yaw(float(e[0])) + float(e[2]))
		var len := rng.randf_range(4.6, 7.0)
		var r := rng.randf_range(0.28, 0.36)
		k.small = false
		var y0 := water_y + rng.randf_range(-0.12, 0.02)
		var y1 := water_y + rng.randf_range(-0.05, 0.2)
		var x := b.x
		_limb([c - x * len * 0.5 + Vector3(0.0, y0, 0.0), c - x * len * 0.15 + b.z * rng.randf_range(-0.12, 0.12) + Vector3(0.0, lerpf(y0, y1, 0.4), 0.0),
			c + x * len * 0.2 + b.z * rng.randf_range(-0.16, 0.16) + Vector3(0.0, lerpf(y0, y1, 0.7), 0.0), c + x * len * 0.5 + Vector3(0.0, y1, 0.0)], r, r * 0.72, 0.25, rng, 12)
		for q in 5:
			var u := rng.randf_range(-0.42, 0.44)
			var o := c + x * len * u + Vector3(0.0, lerpf(y0, y1, u + 0.5) + r * 0.5, 0.0)
			var d := (Vector3.UP * rng.randf_range(0.4, 1.2) + b.z * rng.randf_range(-1.0, 1.0) + x * rng.randf_range(-0.5, 0.9)).normalized()
			var h := rng.randf_range(0.35, 1.7)
			_limb([o, o + d * h * 0.5 + x * 0.08, o + d * h], r * 0.24, 0.02, 0.6, rng)
		for q in int(len * 1.4):
			posts.append([c + x * len * (float(q) / (len * 1.4) - 0.5), r])
	k.col = Color.WHITE

# -------------------------------------------------------- where things grow ----

# Is this spot clear of the highway and what it dropped, the mounds and the
# pods' ground, and in the marsh (or up its banks, `bank` metres past its
# edge)? `reach` is how high the thing put there stands: under the deck only
# what keeps clear of its girders goes, and nothing tall goes in its line where
# it has fallen either.
func clear(p: Vector3, margin: float, bank := 0.0, reach := 2.0) -> bool:
	for e: Array in keep:
		var l: Vector3 = (e[0] as Transform3D).affine_inverse() * p - (e[1] as Vector3)
		if absf(l.x) < float(e[2]) + margin and absf(l.z) < float(e[3]) + margin:
			return false
	for e: Array in Main.MIRE_MOUNDS:
		var c := Main.mire_pt(float(e[0]), float(e[1]))
		if Vector2(p.x - c.x, p.z - c.z).length() < 3.8 + margin:
			return false
	var n := Main.mire_near(p)
	var L := Main.mire_len()
	var sc := clampf(n.x, 0.0, L)
	if absf(n.y - Main.cw_off(sc)) < Main.CW_W + margin:
		var top := Main.cw_deck(sc)
		if top < 0.0:
			if reach > 6.0:
				return false
		elif top < 4.8 or reach >= top - 1.7:
			return false
	if n.x <= 1.0 or n.x >= L - 1.0:
		return bank > 0.0 and n.z < Main.mire_half(sc) + bank
	return absf(n.y) < Main.mire_half(n.x) - 0.5 - margin + bank

# A spot somewhere on the way (the caller checks it is clear).
static func _somewhere(rng: RandomNumberGenerator) -> Vector3:
	var s := rng.randf_range(3.0, Main.mire_len() - 3.0)
	var w := Main.mire_half(s) - 1.0
	return Main.mire_pt(s, rng.randf_range(-w, w))

# A spot along the way's edges, from just inside it to `out` metres up its
# banks, round its ends too, set on the ground there.
func _edge(rng: RandomNumberGenerator, out := 6.0) -> Vector3:
	var L := Main.mire_len()
	var s := rng.randf_range(-8.0, L + 8.0)
	var sc := clampf(s, 0.0, L)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var w := Main.mire_half(sc)
	var a := side * (w + rng.randf_range(-2.5, out))
	if s != sc:
		a *= rng.randf()                      # (the ends: anywhere across them)
	var t := Main.mire_dir(sc)
	var p := Main.mire_pt(sc, a) + Vector3(t.x, 0.0, t.y) * (s - sc)
	var n := Main.mire_near(p)
	p.y = maxf(0.0, height(n.z - Main.mire_half(clampf(n.x, 0.0, L)), p.x, p.z) - 0.6)
	return p

# -------------------------------------------------------------- the cypress ----

const TREE_H := [17.0, 20.0, 23.0, 15.0, 25.0, 19.0, 16.0, 21.0, 18.0]
const NEAR := 34.0                     # how far each is drawn whole, and then half drawn
const MID := 84.0
const FELL := 0.32                     # (the typhoon: the share of the dead trunks in the marsh that are down)
static var _shapes: Array = []         # each tree at its three distances, once a session

func _trees_made() -> Array:
	if _shapes.is_empty():
		for i in 9:
			var plan := Marsh.cypress_plan(900 + i, TREE_H[i], i < 6 and i != 3, i == 7)
			_shapes.append([Marsh.cypress(plan, 0, null, null), Marsh.cypress(plan, 1, null, null), Marsh.cypress(plan, 2, null, null)])
		for i in 3:
			var plan := Marsh.cypress_plan(950 + i, [8.5, 11.0, 14.5][i], false, true)
			_shapes.append([Marsh.cypress(plan, 0, null, null), Marsh.cypress(plan, 1, null, null), Marsh.cypress(plan, 2, null, null)])
	return _shapes

# Dead ones standing in the marsh, well apart and clear of the highway; a crowd
# of living ones round its edge, where the mist takes them; snags among them;
# knees standing out of the water round every big one.
func trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7070
	var spots: Array = []
	var tries := 0
	while spots.size() < 22 and tries < 3000:
		tries += 1
		var p := _somewhere(rng)
		if clear(p, 3.5, 0.0, 30.0) and not _crowded(spots, p, 9.0):
			spots.append([p, true])
	tries = 0
	while spots.size() < 150 and tries < 6000:
		tries += 1
		var p := _edge(rng)
		if clear(p, 3.0, 7.0, 30.0) and not _crowded(spots, p, 5.5):
			spots.append([p, false])
	var stood: Array = []             # [which shape, where it stands]
	var felled: Array = []            # (the typhoon: trunks in the marsh the gale has down, laid once every one is placed)
	k.small = false
	for e: Array in spots:
		var p: Vector3 = e[0]
		var i := (6 + rng.randi() % 3) if bool(e[1]) else rng.randi() % 6
		var sc := rng.randf_range(0.85, 1.15)
		var yaw := rng.randf() * TAU
		var h: float = TREE_H[i] * sc
		var r := h * 0.028 * 1.35
		if Main._typhoon and bool(e[1]) and game._ty_hash(p) < FELL:
			felled.append([p, i, sc, yaw, h, r])
		else:
			_stand(p, i, sc, yaw, r, stood)
		for j in rng.randi_range(4, 8):                                    # its knees
			var a := rng.randf() * TAU
			var kd := rng.randf_range(r * 2.4, r * 2.4 + 2.5)
			var kp := p + Vector3(cos(a) * kd, 0.0, sin(a) * kd)
			if not clear(kp, 0.3):
				continue
			_knee(kp, rng.randf_range(0.5, 1.0), rng)
	for f: Array in felled:
		if not _fell(f):
			_stand(f[0], f[1], f[2], f[3], f[5], stood)       # (nowhere it could lie: it stands)
	var snags: Array = []
	for e: Array in Main.MIRE_MOUNDS.slice(1, 3):
		snags.append(Main.mire_pt(float(e[0]), float(e[1]) + 1.2, 0.8))     # (one up on a mound)
	tries = 0
	while snags.size() < 18 and tries < 1200:
		tries += 1
		var p := _somewhere(rng)
		if clear(p, 1.2, 0.0, 12.0):
			snags.append(p)
	for p: Vector3 in snags:
		stood.append([9 + (2 if p.y > 0.0 else rng.randi() % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)])
		fk.collide_cyl(0.32, 4.0, Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 2.0, p.z)), "wood")
		trunks.append([Vector3(p.x, 0.0, p.z), 0.8])
		if p.y < 0.1:
			posts.append([p, 0.34])
	_drowned_on(rng, stood)
	_draw_trees(stood)

# The same wood standing in the water on past both ends, thinning into the mist:
# only seen, nobody gets there.
func _drowned_on(rng: RandomNumberGenerator, stood: Array) -> void:
	for end: float in [-1.0, 1.0]:
		var at := 0.0 if end < 0.0 else Main.mire_len()
		var here: Array = []
		var tries := 0
		while here.size() < 21 and tries < 1200:
			tries += 1
			var on := 7.0 + 58.0 * pow(rng.randf(), 1.3)
			var wide := Main.mire_half(at) + on * 0.12
			var a := rng.randf_range(-wide, wide)
			if absf(a - Main.cw_off(at)) < 11.5:
				continue
			var p := Main.mire_pt(at + end * on, a)
			if _crowded(here, p, 6.5):
				continue
			var i := 9 + rng.randi() % 3 if rng.randf() < 0.24 else rng.randi() % 9
			here.append([p])
			stood.append([i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)), p)])
			trunks.append([p, 1.3])
			posts.append([p, 0.34 if i > 8 else 0.85])

static func _crowded(spots: Array, p: Vector3, apart: float) -> bool:
	for e: Array in spots:
		if ((e[0] as Vector3) - p).length() < apart:
			return true
	return false

func _stand(p: Vector3, i: int, sc: float, yaw: float, r: float, stood: Array) -> void:
	stood.append([i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), p)])
	var foot := maxf(p.y, 0.0) + 0.2                             # (one up the bank is solid to the mud: what is under the bank is flat)
	fk.collide_cyl(r, 6.0 + foot, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 3.0 - foot * 0.5, 0.0)), "wood")
	trunks.append([p, r * 2.2])
	if p.y < 0.2:
		posts.append([p, r * 1.5])

# Each tree by itself, so each is drawn at its own distance: whole close to, its
# lesser limbs gone further off, a third drawing of it past that (which throws
# no shadow). Godot draws the ones that are alike together.
func _draw_trees(stood: Array) -> void:
	var made := _trees_made()
	for e: Array in stood:
		var shape: Array = made[int(e[0])]
		for q in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = shape[q]
			mi.transform = e[1]
			for j in mi.mesh.get_surface_count():
				mi.set_surface_override_material(j, mats["bark"] if j == 0 else mats["leaf"])
			mi.visibility_range_begin = [0.0, NEAR, MID][q]
			mi.visibility_range_end = [NEAR, MID, 0.0][q]
			if q == 2:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			game.add_child(mi)

static var _knees: Array = []

# Six cypress knees, each a metre tall and a metre across its foot's radius:
# blunt lumpy pegs, fluted where they come up out of the root, a little crooked.
static func _knees_made() -> Array:
	if not _knees.is_empty():
		return _knees
	const UP := [-0.2, 0.0, 0.12, 0.27, 0.44, 0.61, 0.76, 0.88, 0.96, 1.0]
	const WIDE := [2.5, 2.05, 1.5, 1.15, 0.97, 0.86, 0.75, 0.57, 0.33, 0.02]
	const SIDES := 11
	for q in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7300 + q
		var ph := PackedFloat32Array()
		for j in 5:
			ph.append(rng.randf() * TAU)
		var at := func(j: int, a: float) -> Vector3:
			var u: float = UP[clampi(j, 0, UP.size() - 1)]
			var r: float = float(WIDE[clampi(j, 0, UP.size() - 1)]) * (1.0 + 0.17 * sin(a * 2.0 + ph[0] + u * 2.4) + 0.1 * sin(a * 3.0 + ph[1] - u * 3.5)
				+ 0.3 * pow(1.0 - maxf(u, 0.0), 3.0) * sin(a * 4.0 + ph[2]))
			return Vector3(cos(a) * r + 0.6 * sin(u * 2.7 + ph[3]) * u, u, sin(a) * r + 0.6 * cos(u * 2.2 + ph[4]) * u)
		var sh := Kit.Shape.new()
		for j in UP.size():
			for e in SIDES + 1:
				var a := TAU * float(e) / float(SIDES)
				var nm: Vector3 = ((at.call(j + 1, a) as Vector3) - (at.call(j - 1, a) as Vector3)).cross((at.call(j, a + 0.1) as Vector3) - (at.call(j, a - 0.1) as Vector3))
				sh.v.append(at.call(j, a))
				sh.n.append(Vector3.UP if j == UP.size() - 1 else nm.normalized() * signf(nm.dot(Vector3(cos(a), 0.0, sin(a)))))
				sh.t.append(Vector2(a * 0.11, float(UP[j]) * 0.75))
		var w := SIDES + 1
		for j in UP.size() - 1:
			for e in SIDES:
				var a := j * w + e
				sh.i.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
		_knees.append(sh)
	return _knees

# Knees standing out of the water at p, `h` tall (often two grown together).
func _knee(p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	k.small = true
	k.of(0.12, rng.randf())
	k.col = Color.WHITE
	var r := rng.randf_range(0.075, 0.14)
	var turn := rng.randf() * TAU
	for q in (2 if rng.randf() < 0.45 else 1):
		var hh := h * (1.0 if q == 0 else rng.randf_range(0.45, 0.8))
		var rr := r * (1.0 if q == 0 else 0.8)
		k.put(B, _knees_made()[rng.randi() % 6], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.13, 0.13), rng.randf() * TAU, rng.randf_range(-0.13, 0.13))) * Basis.from_scale(Vector3(rr, hh, rr)),
			p + Vector3(cos(turn), 0.0, sin(turn)) * r * 1.7 * float(q)))
	posts.append([p, r])

# A big cypress down (`f`: [where it stood, its shape, scale, turn, height, its
# standing collision's radius]): laid along the way, the end of it nearest down
# the wind first, a little either side, wherever the whole tree lies clear in
# the water (off the highway, the stones, the edge and every trunk standing);
# its root plate torn up on edge at its foot. False if nowhere would do.
func _fell(f: Array) -> bool:
	var p: Vector3 = f[0]
	var h: float = f[4]
	var rv := h * 0.028                          # (the trunk as drawn: its standing collision was 1.35 times that)
	var t := Main.mire_dir(clampf(Main.mire_near(p).x, 0.0, Main.mire_len()))
	var gale: Vector3 = game._gale_dir()
	var wind := Vector2(gale.x, gale.z)
	var tries: Array = []
	for base: Vector2 in [t, -t]:
		for off: float in [0.0, 0.3, -0.3, 0.55, -0.55]:
			tries.append(base.rotated(off))
	tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.dot(wind) > b.dot(wind))
	for d: Vector2 in tries:
		if not _lies_clear(p, d, h):
			continue
		var d3 := Vector3(d.x, 0.0, d.y)
		var lift := rv * 0.75                    # (sunk a little in the mud)
		var fall := Basis(Vector3.UP.cross(d3).normalized(), PI * 0.5 + 0.03)
		# (the storm strips its crown: laid down with the trunk, the moss made
		# level sheets at wading height)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (_trees_made()[int(f[1])][0] as ArrayMesh).surface_get_arrays(0))
		am.surface_set_material(0, mats["bark"])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.transform = Transform3D(fall * Basis(Vector3.UP, float(f[3])).scaled(Vector3.ONE * float(f[2])), p + Vector3(0.0, lift, 0.0))
		game.add_child(mi)
		var turn := Basis(Vector3.UP, atan2(d.x, d.y))
		# the trunk's collision: a metre high at least (lower, the navmesh would
		# step men onto it and they would stand against it), narrow enough on
		# top that the navmesh lays nothing up there
		var bl := h * 0.55
		var bh := maxf(lift + rv, 1.0)
		fk.collide_box(Vector3(minf(1.5 * rv, 1.1), bh, bl), Transform3D(turn, p + d3 * bl * 0.5 + Vector3(0.0, bh * 0.5, 0.0)), "wood")
		blocks.append([Transform3D(turn, p + d3 * h * 0.36), rv, h * 0.36])
		# the root plate, torn up on edge, mud and roots
		var pr := rv * 3.4
		fk.collide_box(Vector3(pr * 1.6, pr * 1.55, 0.5), Transform3D(turn, p - d3 * 0.35 + Vector3(0.0, pr * 0.78, 0.0)), "wood")
		_root_plate(Transform3D(turn, p - d3 * 0.35 + Vector3(0.0, pr * 0.55, 0.0)), pr)
		for q in range(0, int(h * 0.9), 2):
			trunks.append([p + d3 * float(q), rv * 2.6])   # (the reeds keep off it)
		keep.append([Transform3D(turn, p), Vector3(0.0, 0.0, h * 0.5), 2.6, h * 0.5 + 0.6])   # (the snags, the growth and the next one down keep off it)
		return true
	return false

# Whether a tree `h` tall standing at `p` could lie along `d` clear of
# everything: the bare trunk by 0.6 m, the crown by 0.9.
func _lies_clear(p: Vector3, d: Vector2, h: float) -> bool:
	var d3 := Vector3(d.x, 0.0, d.y)
	var q := 1.2
	while q < h * 0.95:
		var at := p + d3 * q
		var pad := 0.9 if q > h * 0.45 else 0.6
		if not clear(at, pad):
			return false
		for e: Array in trunks:
			if (e[0] as Vector3).distance_to(at) < float(e[1]) * 0.5 + pad:
				return false
		q += 1.0
	return true

# A disc of mud and roots stood on edge at xf, its back (-z) to the hole it came out of.
func _root_plate(xf: Transform3D, r: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([33, roundi(xf.origin.x), roundi(xf.origin.z)])
	k.small = false
	const SIDES := 22
	for face: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for j in 5:
			var u := float(j) / 4.0
			var row := PackedVector3Array()
			for q in SIDES:
				var a := TAU * float(q) / float(SIDES)
				var rr := r * u * (1.0 + 0.16 * sin(a * 5.0 + r) + 0.1 * sin(a * 9.0))
				var p := Vector3(cos(a) * rr, sin(a) * rr, 0.0)
				p.z = face * (0.32 * (1.0 - u * u) + 0.1 * _bump(p.x * 5.0 + face * 9.0, p.y * 5.0))
				row.append(xf * p)
			rows.append(row)
		k.col = Color(0.0, 1.0, 0.0, 0.9)
		for j in 4:
			for q in SIDES:
				var q1 := (q + 1) % SIDES
				if face > 0.0:
					k.quad(E, rows[j][q], rows[j + 1][q], rows[j + 1][q1], rows[j][q1])
				else:
					k.quad(E, rows[j][q1], rows[j + 1][q1], rows[j + 1][q], rows[j][q])
	for q in 34:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), sin(a), 0.0)
		var len := r * rng.randf_range(0.5, 1.15)
		var z := rng.randf_range(-0.35, 0.05)
		var bend := Vector3(-d.y, d.x, 0.0) * rng.randf_range(-0.5, 0.5) * len
		_limb([xf * (d * r * 0.25 + Vector3(0.0, 0.0, z)), xf * (d * r * 0.75 + Vector3(0.0, 0.0, z - 0.12)), xf * (d * (r * 0.75 + len * 0.5) + bend * 0.4 + Vector3(0.0, -0.05, z - 0.2)), xf * (d * (r * 0.6 + len) + bend + Vector3(0.0, -0.25 * len, z - rng.randf_range(0.0, 0.7)))],
			rng.randf_range(0.03, 0.09), 0.01, 0.15, rng, 5)

# --------------------------------------------------------------- the reeds ----

# Beds of them: along the edges where it is shallow, round the islands, the
# trunks and the piers, and a few out in open water; sedge on the mounds and
# the banks.
func growth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var L := Main.mire_len()
	for e: Array in trunks:
		if rng.randf() < 0.62:
			var a := rng.randf() * TAU
			beds.append([(e[0] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * (float(e[1]) + rng.randf_range(0.6, 1.8)), rng.randf_range(0.9, 1.9)])
	for e: Array in Main.MIRE_MOUNDS:
		for q in 5:
			var a := rng.randf() * TAU
			beds.append([Main.mire_pt(float(e[0]), float(e[1])) + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(4.2, 5.6), rng.randf_range(1.0, 2.2)])
	var s := 6.0
	while s < L:
		for side: float in [1.0, -1.0]:
			beds.append([Main.mire_pt(s + rng.randf_range(-3.0, 3.0), Main.cw_off(s) + side * Main.CW_PIER_AT + rng.randf_range(-2.5, 2.5)), 1.3])
		s += Main.CW_PIERS
	s = 2.0
	while s < L:
		for side: float in [1.0, -1.0]:
			if rng.randf() < 0.72:
				var r := rng.randf_range(1.6, 4.2)
				beds.append([Main.mire_pt(s, side * (Main.mire_half(s) - rng.randf_range(0.2, 4.5))), r])
		s += rng.randf_range(3.0, 6.5)
	for q in 46:
		beds.append([_somewhere(rng), rng.randf_range(0.9, 2.8)])
	for q in 34:                                   # (and on past both ends)
		var on := 3.0 + 52.0 * pow(rng.randf(), 1.4)
		var at := -on if q % 2 == 0 else L + on
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		beds.append([Main.mire_pt(at, side * rng.randf_range(9.0, Main.mire_half(clampf(at, 0.0, L)) + 2.0)), rng.randf_range(1.6, 3.6)])
	var xfs: Array = [[], [], [], [], []]
	var cols: Array = [PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray()]
	for e: Array in beds:
		var c: Vector3 = e[0]
		var r: float = e[1]
		var own := rng.randi() % 4                     # (a bed is mostly one kind)
		var tone := rng.randf_range(0.82, 1.14)
		for q in int(3.0 + r * r * 2.7):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var p := c + Vector3(cos(a) * d, 0.0, sin(a) * d)
			if not clear(p, 0.4, 1.6, 68.0) or game._near_pod(p, Main.POD_GRASS_CLEARANCE):
				continue
			var i := own if rng.randf() < 0.8 else rng.randi() % 4
			var sc := rng.randf_range(0.75, 1.2) * (1.0 - 0.3 * d / maxf(r, 0.1))
			(xfs[i] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.88, 1.18), sc)), Vector3(p.x, water_y - 0.28, p.z)))
			var warm := rng.randf_range(-0.08, 0.08)
			(cols[i] as PackedColorArray).append(Color(tone + warm, tone, tone - warm))
	# sedge: on the islands, up the banks
	for e: Array in Main.MIRE_MOUNDS:
		var c := Main.mire_pt(float(e[0]), float(e[1]))
		for q in 70:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 2.9
			var p := c + Vector3(cos(a) * r, 0.0, sin(a) * r)
			_sedge(xfs, cols, Vector3(p.x, 0.88 - 0.4 * smoothstep(2.2, 2.9, r), p.z), rng)
	s = -2.0
	while s < L + 2.0:
		for side: float in [1.0, -1.0]:
			for q in 3:
				var d := rng.randf_range(0.7, 7.5)
				var sc := clampf(s + rng.randf(), 0.0, L)
				var p := Main.mire_pt(sc, side * (Main.mire_half(sc) + d))
				_sedge(xfs, cols, Vector3(p.x, _shore(d, p.x, p.z) - 0.05, p.z), rng)
		s += 0.8
	for i in 5:
		if (xfs[i] as Array).is_empty():
			continue
		var full := Marsh.clump(70 + i, [30, 26, 34, 24, 26][i], [1.75, 1.6, 1.9, 1.8, 0.8][i], [0.34, 0.4, 0.3, 0.34, 0.3][i], [0, 2, 0, 3, 0][i], false, mats["reed"])
		var far := Marsh.clump(70 + i, [30, 26, 34, 24, 26][i], [1.75, 1.6, 1.9, 1.8, 0.8][i], [0.34, 0.4, 0.3, 0.34, 0.3][i], [0, 2, 0, 3, 0][i], true, mats["reed"])
		Marsh.lay(game, full, far, xfs[i], cols[i], 24.0, 26.0, false, 60.0 if i == 4 else 150.0)

# Dead bracken up the banks, in drifts under the trees, thinning toward the brow.
func bracken() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8181
	var L := Main.mire_len()
	var xfs: Array = [[], [], []]
	var cols: Array = [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	var s := -3.0
	while s < L + 3.0:
		for side: float in [1.0, -1.0]:
			for q in 3:
				var d := 1.6 + 12.5 * pow(rng.randf(), 1.9)
				var sc := clampf(s + rng.randf(), 0.0, L)
				var p := Main.mire_pt(sc, side * (Main.mire_half(sc) + d))
				if _bump(p.x * 0.23, p.z * 0.23) + 0.35 * _bump(p.x * 0.8, p.z * 0.8) < -0.13 + 0.022 * d:
					continue
				p.y = _shore(d, p.x, p.z) - 0.04
				var sz := rng.randf_range(1.0, 1.9)
				var i := rng.randi() % 3
				(xfs[i] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sz, sz * rng.randf_range(0.8, 1.1), sz)), p))
				var tone := rng.randf_range(0.8, 1.12)
				(cols[i] as PackedColorArray).append(Color(tone, tone * rng.randf_range(0.93, 1.05), tone * rng.randf_range(0.9, 1.02)))
		s += 0.8
	for i in 3:
		if not (xfs[i] as Array).is_empty():
			Marsh.lay(game, Marsh.bracken(40 + i, false, mats["leaf"]), Marsh.bracken(40 + i, true, mats["leaf"]), xfs[i], cols[i], 24.0, 24.0, false, 78.0)

func _sedge(xfs: Array, cols: Array, p: Vector3, rng: RandomNumberGenerator) -> void:
	if game._near_pod(p, Main.POD_GRASS_CLEARANCE):
		return
	var sc := rng.randf_range(0.6, 1.25)
	(xfs[4] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), p))
	var tone := rng.randf_range(0.7, 1.05)
	(cols[4] as PackedColorArray).append(Color(tone * 1.04, tone, tone * 0.92))

# The wood up the slopes, each tree the least drawing of itself, thinning
# toward the rock.
func woods() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9191
	var L := Main.mire_len()
	var made := _trees_made()
	var xfs: Array = [[], [], []]
	var tries := 0
	var n := 0
	while n < 800 and tries < 3400:
		tries += 1
		var s := rng.randf_range(-70.0, L + 70.0)
		var sc := clampf(s, 0.0, L)
		var d := 7.0 + 62.0 * pow(rng.randf(), 1.35)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := Main.mire_dir(sc)
		var p := Main.mire_pt(sc, side * (Main.mire_half(sc) + d)) + Vector3(t.x, 0.0, t.y) * (s - sc)
		d = _past(p.x, p.z)
		if d < 6.5:
			continue
		p.y = height(d, p.x, p.z) if s != sc or d > 16.5 else _shore(d, p.x, p.z)
		var up := (height(d, p.x + 1.5, p.z) - height(d, p.x - 1.5, p.z)) / 3.0
		if absf(up) > 1.1 or rng.randf() < smoothstep(24.0, 60.0, p.y) * 0.7:
			continue
		var h := rng.randf_range(0.62, 1.05)
		(xfs[n % 3] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h, h * rng.randf_range(0.9, 1.15), h)), p - Vector3(0.0, 0.5, 0.0)))
		n += 1
	for i in 3:
		var mesh: ArrayMesh = (made[[0, 2, 5][i]][2] as ArrayMesh).duplicate()
		mesh.surface_set_material(0, mats["bark"])
		mesh.surface_set_material(1, mats["leaf"])
		Marsh.lay(game, mesh, null, xfs[i], PackedColorArray(), 64.0, 0.0)

# --------------------------------------------------------------- the water ----

# The marsh seen from over it, for its water and everything growing in it.
func ground() -> void:
	var L := Main.mire_len()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in Main.mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(45.0, 45.0)
	hi += Vector2(45.0, 45.0)
	var g := Marsh.Ground.new(lo, hi)
	const STEP := 0.42
	var s := -46.0
	while s < L + 46.0:
		var sc := clampf(s, 0.0, L)
		var o := Main.mire_pt(s)
		var r := Main._cw_right(sc)
		var half := Main.mire_half(sc)
		var mid := Main.cw_off(sc)
		var under: Array = []
		for ds: float in [-7.0, 0.0, 7.0]:
			var top := Main.cw_deck(s + ds)
			under.append(-1.0 if top < 0.0 else maxf(top - 1.3 - water_y, 0.12))
		var a := -half - 7.0
		while a < half + 7.0:
			var sky := 1.0
			for h: float in under:
				if h > 0.0:
					sky -= (sin(atan2(mid + 7.0 - a, h)) - sin(atan2(mid - 7.0 - a, h))) * 0.5 / 3.0
			var bank := half + 0.35 - absf(a)
			sky *= 0.72 + 0.28 * smoothstep(-2.0, 7.0, bank)
			g.put(o.x + r.x * a, o.z + r.z * a, bank, sky, 1.0 - smoothstep(0.0, 4.5, bank), 0.0)
			a += STEP
		s += STEP
	g.shut()
	for e: Array in beds:
		g.hush(e[0], float(e[1]) + 1.2, 0.9)
	for e: Array in posts:
		g.post(e[0], e[1])
	for e: Array in blocks:
		g.block(e[0], e[1], e[2])
	var tex := g.texture()
	var where := Vector4(lo.x, lo.y, g.size().x, g.size().y)
	for m: ShaderMaterial in [mats["water"], mats["bark"], mats["leaf"], mats["reed"]]:
		m.set_shader_parameter("ground", tex)
		m.set_shader_parameter("ground_at", where)

func water() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in Main.mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	var pm := PlaneMesh.new()
	pm.size = hi - lo + Vector2(90.0, 190.0)
	pm.material = mats["water"]
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = pm, position = Vector3((lo.x + hi.x) * 0.5, water_y, (lo.y + hi.y) * 0.5),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	game.add_child(mi)
