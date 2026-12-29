extends RefCounted
# ---------------------------------------------------------------------------
# The Rooftops' towers. roof_art.gd says where each stands, how wide and how
# high; here each is made solid and given a front of its own: a brick hotel
# with a copper-roofed turret at its corner (A), a stepped tower of the twenties
# (B), raw concrete (C), a glass office (D), a department store (E), a loft (F),
# a tenement (G), white glazed brick (H), a honeycomb of cast frames (I), a party
# wall (J), green tile (K), a flatiron (L) and a round one ringed with balconies
# (M). Their windows are drawn on the flat by roof_facade.gdshader; what stands
# off the wall near enough to be looked at (cornices, piers, sills, fire
# escapes) is really there. Nothing under the roofs is solid: the old band down
# there caught you as you fell, short of the void.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/roof_kit.gd")
const FACADE = preload("res://scripts/roof_facade.gdshader")
const LOW := -50.0
const M = Kit.MASON
const S = Kit.STEEL

var a: RefCounted            # roof_art.gd
var k: Kit
var _mats := 100

func _init(art: RefCounted) -> void:
	a = art
	k = art.kit

# ---- what they share ----

func _front(d: Dictionary) -> int:
	var m := ShaderMaterial.new()
	m.shader = FACADE
	a.dress(m)
	for q in d:
		m.set_shader_parameter(q, d[q])
	if a.gale:
		m.set_shader_parameter("broken", float(d.get("broken", 0.05)) * 2.5)
		m.set_shader_parameter("lit", float(d.get("lit", 0.03)) * 0.5)
	_mats += 1
	k.mats[_mats] = m
	return _mats

func _paint(c: Color, open := 1.0) -> void:
	k.col = Color(c.r, c.g, c.b, open)

# A tower's solid core (from 0: under that nothing is met) and its deck.
func _core(place: int, plan: PackedVector2Array, h: float, deck: int, tint: Color, square := true) -> void:
	k.place = place
	if square:
		var lo := plan[3]
		var hi := plan[1]
		var c := (lo + hi) * 0.5
		var sz := (hi - lo).abs()
		a.fk.collide_box(Vector3(sz.x, h, sz.y), Transform3D(Basis.IDENTITY, Vector3(c.x, h * 0.5, c.y)))
		a.fk.collide_box(Vector3(sz.x + 0.5, 0.5, sz.y + 0.5), Transform3D(Basis.IDENTITY, Vector3(c.x, h - 0.25, c.y)))
	else:
		for e: Array in [[plan, 0.0], [Kit.grown(plan, 0.25), h - 0.5]]:
			var pts := PackedVector3Array()
			for p: Vector2 in e[0]:
				pts.append(Vector3(p.x, e[1], p.y))
				pts.append(Vector3(p.x, h, p.y))
			a.fk.collide_hull(pts)
	k.of(float(deck), a.dice(place * 7, 1.0).randf())
	k.col = tint
	k.lid(Kit.DECK, plan, h)

# The low kerb round a roof's edge: seen, never caught on, and cut through where
# a way on or off the roof crosses it (roof_art.gd WAYS_OFF).
func _kerb(plan: PackedVector2Array, h: float, metal: Color, curved := false) -> void:
	k.of(5.0, 0.4)
	_paint(metal)
	k.band_cut(M, plan, PackedVector2Array([Vector2(0.27, -0.20), Vector2(0.29, 0.09), Vector2(0.24, 0.11), Vector2(-0.26, 0.10), Vector2(-0.28, 0.0)]), h, a.WAYS_OFF.filter(func(g: Array) -> bool: return absf(float(g[2]) - h) < 0.1), curved)

# A run of cornice under it: `out` how far it stands, `tall` how deep it is.
func _cornice(plan: PackedVector2Array, h: float, kind: float, c: Color, out: float, tall: float, curved := false) -> void:
	k.of(kind, 0.3)
	_paint(c)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -tall), Vector2(0.07, -tall), Vector2(0.09, -tall * 0.86), Vector2(0.05, -tall * 0.80), Vector2(0.05, -tall * 0.46),
		Vector2(out * 0.45, -tall * 0.40), Vector2(out * 0.62, -tall * 0.34), Vector2(out, -tall * 0.32), Vector2(out, -tall * 0.16), Vector2(out * 0.86, -tall * 0.10),
		Vector2(out * 0.92, -0.05), Vector2(0.0, -0.02)]), h, curved)

func _brackets(plan: PackedVector2Array, h: float, kind: float, c: Color, out: float, tall: float, step: float, sides: Array) -> void:
	k.of(kind, 0.6)
	_paint(c, 0.75)
	for i: int in sides:
		for t: Transform3D in Kit.along(plan, i, step, 0.55, h):
			k.box(M, Vector3(0.17, tall * 0.40, out * 0.72), t * Transform3D(Basis.IDENTITY, Vector3(0.0, -tall * 0.55, out * 0.36)), 0.03)
			k.box(M, Vector3(0.13, tall * 0.26, out * 0.34), t * Transform3D(Basis.IDENTITY, Vector3(0.0, -tall * 0.82, out * 0.17)), 0.03)

func _belt(plan: PackedVector2Array, y: float, kind: float, c: Color, out := 0.10, tall := 0.28, curved := false, sides: Array = []) -> void:
	k.of(kind, 0.5)
	_paint(c)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -tall), Vector2(out * 0.7, -tall * 0.82), Vector2(out, -tall * 0.55), Vector2(out, -0.03), Vector2(0.0, 0.0)]), y, curved, sides)

# Piers standing off the wall at every bay's edge.
func _piers(plan: PackedVector2Array, bay: float, w: float, out: float, top: float, low: float, kind: float, c: Color, sides: Array = [0, 1, 2, 3], every := 1) -> void:
	k.of(kind, 0.2)
	_paint(c)
	for i: int in sides:
		var n := maxi(1, roundi(plan[i].distance_to(plan[(i + 1) % plan.size()]) / bay))
		var ts := Kit.along(plan, i, plan[i].distance_to(plan[(i + 1) % plan.size()]) / float(n), 0.0, 0.0)
		for q in range(0, ts.size(), every):
			var t := ts[q]
			var inset := 0.0
			if q == 0:
				inset = w * 0.5
			elif q == ts.size() - 1:
				inset = -w * 0.5
			var f := t * Transform3D(Basis.IDENTITY, Vector3(inset, 0.0, 0.0))
			var x := w * 0.5
			k.frame = f
			for e: Array in [[Vector3(-x, 0, out), Vector3(x, 0, out), w], [Vector3(x, 0, out), Vector3(x, 0, 0), out], [Vector3(-x, 0, 0), Vector3(-x, 0, out), out]]:
				var p: Vector3 = e[0]
				var r: Vector3 = e[1]
				k.quad(M, Vector3(p.x, low, p.z), Vector3(r.x, low, r.z), Vector3(r.x, top, r.z), Vector3(p.x, top, p.z),
					Vector2(0.0, top - low), Vector2(e[2], top - low), Vector2(e[2], 0.0), Vector2.ZERO)
			k.quad(M, Vector3(-x, top, out), Vector3(x, top, out), Vector3(x, top, 0.0), Vector3(-x, top, 0.0), Vector2.ZERO, Vector2(w, 0.0), Vector2(w, out), Vector2(0.0, out))
	k.frame = Transform3D()

# Long and short stones up its corners.
func _quoins(plan: PackedVector2Array, top: float, low: float, c: Color, corners: Array) -> void:
	k.of(1.0, 0.5)
	for i: int in corners:
		var p := plan[i]
		var a0 := Kit.outward(plan, (i + plan.size() - 1) % plan.size())
		var a1 := Kit.outward(plan, i)
		var y := top
		var q := 0
		while y > low:
			var l0 := 0.86 if q % 2 == 0 else 0.52
			var l1 := 0.52 if q % 2 == 0 else 0.86
			_paint(c * (0.92 + 0.12 * float((q * 7 + i) % 5) / 4.0))
			var mid := p + (a1 * -1.0) * (l0 * 0.5 - 0.05) + (a0 * -1.0) * (l1 * 0.5 - 0.05)
			var size := Vector3(absf(a1.x) * l0 + absf(a0.x) * l1, 0.44, absf(a1.y) * l0 + absf(a0.y) * l1)
			k.box(M, size, Transform3D(Basis.IDENTITY, Vector3(mid.x, y - 0.24, mid.y)), 0.02)
			y -= 0.48
			q += 1

# A fire escape down side i, its middle `u` along it: grated landings at each
# storey from `first` down, ladders from one to the next, turn about.
func _escape(plan: PackedVector2Array, i: int, u: float, first: float, storey: float, count: int) -> void:
	var p := plan[i]
	var d := (plan[(i + 1) % plan.size()] - p).normalized()
	var n := Kit.outward(plan, i)
	var bs := Basis(Vector3(d.x, 0.0, d.y), Vector3.UP, Vector3(n.x, 0.0, n.y))
	var keep := k.frame
	const W := 4.6
	const D := 1.15
	for q in count:
		k.frame = Transform3D(bs, Vector3(p.x + d.x * u, first - storey * float(q), p.y + d.y * u))
		k.of(2.0, 0.6)
		k.col = Color(0.55, 0.5, 0.5, 0.8)
		var hole := -1.0 if q % 2 == 0 else 1.0                 # (the end its ladder comes up through)
		for s in 14:                                             # the grating
			var x := -W * 0.5 + W * (float(s) + 0.5) / 14.0
			if x * hole > W * 0.5 - 0.95 and q > 0:
				continue
			k.box(S, Vector3(0.05, 0.035, D), Transform3D(Basis.IDENTITY, Vector3(x, 0.0, D * 0.5)), 0.0)
		for z: float in [0.03, D]:
			k.box(S, Vector3(W, 0.09, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.03, z)), 0.0)
		for x: float in [-W * 0.5, W * 0.5]:
			k.box(S, Vector3(0.05, 0.09, D), Transform3D(Basis.IDENTITY, Vector3(x, -0.03, D * 0.5)), 0.0)
			k.rod(S, Vector3(x * 0.92, -0.05, D - 0.06), Vector3(x * 0.92, -0.85, 0.03), 0.022, -1.0, 4)    # its brackets
			k.rod(S, Vector3(x, 0.0, D), Vector3(x, 1.02, D), 0.022, -1.0, 5)
			for y: float in [0.52, 1.0]:
				k.rod(S, Vector3(x, y, 0.0), Vector3(x, y, D), 0.018, -1.0, 4)
		for y: float in [0.52, 1.0]:
			k.rod(S, Vector3(-W * 0.5, y, D), Vector3(W * 0.5, y, D), 0.018, -1.0, 4)
		k.small = true
		for s in 15:
			var x := -W * 0.5 + W * float(s) / 14.0
			k.rod(S, Vector3(x, 0.0, D), Vector3(x, 1.0, D), 0.009, -1.0, 3)
		k.small = false
		if q + 1 < count:                                         # the ladder down to the next
			var x0 := -hole * (W * 0.5 - 0.5)
			var x1 := x0 + hole * 1.7
			for z: float in [0.34, 0.86]:
				k.beam(S, Vector3(x0, 0.0, z), Vector3(x1, -storey, z), 0.035, 0.10, 0.0)
			for s in 11:
				var t := (float(s) + 0.5) / 11.0
				k.box(S, Vector3(0.20, 0.025, 0.50), Transform3D(Basis.IDENTITY, Vector3(lerpf(x0, x1, t), -storey * t, 0.60)), 0.0)
	k.frame = keep

# Air conditioners hung out of windows, `cell` the front's bay and storey, `sill`
# how far under a storey's line its windows end.
func _coolers(key: int, plan: PackedVector2Array, sides: Array, cell: Vector2, top: float, sill: float, share: float, storeys := 5) -> void:
	var keep := k.frame
	for i: int in sides:
		var len := plan[i].distance_to(plan[(i + 1) % plan.size()])
		var n := roundi(len / cell.x)
		var ts := Kit.along(plan, i, len / float(n), len / float(n) * 0.5, 0.0)
		for r in storeys:
			for q in ts.size():
				var rng: RandomNumberGenerator = a.dice(key + i * 31 + r * 7, float(q))
				if rng.randf() > share:
					continue
				k.frame = ts[q] * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(0.02, 0.07)), Vector3(rng.randf_range(-0.06, 0.06), top - cell.y * float(r) - sill + 0.24, 0.16))
				k.of(1.0, rng.randf_range(0.2, 0.9))
				k.col = Color(0.60, 0.60, 0.56)
				k.box(S, Vector3(0.66, 0.42, 0.62), Transform3D.IDENTITY, 0.02)
				k.small = true
				k.of(2.0, 0.5)
				k.col = Color(0.12, 0.12, 0.12)
				for s in 6:
					k.box(S, Vector3(0.54, 0.02, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.13 + 0.052 * float(s), 0.315)), 0.0)
				k.small = false
	k.frame = keep

# ---- one by one ----

func all(t: Dictionary) -> void:
	hotel(1, t["A"])
	deco(2, t["B"])
	concrete(3, t["C"])
	office(4, t["D"])
	store(5, t["E"], t["cabin"])
	loft(6, t["F"])
	tenement(7, t["G"])
	glazed(8, t["H"])
	honeycomb(9, t["I"])
	party(10, t["J"])
	tile(11, t["K"])
	flatiron(12, t["L"])
	drum(13, t["M"])

static func _plan(t: Array) -> PackedVector2Array:
	return Kit.rect(t[0], t[1], t[2], t[3])

const LIME := Color(0.70, 0.665, 0.60)
const LEAD := Color(0.40, 0.41, 0.43)
const COPPER := Color(0.36, 0.55, 0.47)

func hotel(at: int, t: Array) -> void:                                   # A
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 1, Color(1, 1, 1))
	var cell := Vector2(2.5, 3.35)
	k.walls(_front({"wall_kind": 0, "wall_col": Color(0.47, 0.265, 0.205), "trim_kind": 1, "trim_col": LIME, "cell": cell, "head": 1.75, "win": Vector4(0.54, 0.98, 0.0, 0.05),
		"arch": 0.54, "surround": 0.15, "reveal": 0.24, "sash": 0, "frame_col": Color(0.26, 0.25, 0.22), "seed": 1.0, "lit": 0.035}), plan, h, LOW, cell.x)
	_kerb(plan, h, LEAD)
	_cornice(plan, h, 1.0, LIME, 0.72, 1.25)
	_brackets(plan, h, 1.0, LIME, 0.72, 1.25, 1.25, [0, 1, 2, 3])
	_belt(plan, h - 1.75 - cell.y, 1.0, LIME, 0.13, 0.34)
	_belt(plan, h - 1.75 - cell.y * 4.0, 1.0, LIME, 0.13, 0.34)
	_quoins(plan, h - 1.3, -8.0, LIME, [0, 1, 2])
	_escape(plan, 1, 17.5, h - 1.75 - cell.y + 0.55, cell.y, 6)
	# the turret at its outer corner, round and copper-roofed
	var c := Vector2(t[0] - t[2] * 0.5, t[1] - t[3] * 0.5)
	var round_ := PackedVector2Array()
	for q in 28:
		var ang := -TAU * float(q) / 28.0
		round_.append(c + Vector2(cos(ang), sin(ang)) * 3.3)
	k.place = at * 4 + 2
	var top := h + 4.4
	k.walls(_front({"wall_kind": 0, "wall_col": Color(0.47, 0.265, 0.205), "trim_kind": 1, "trim_col": LIME, "cell": Vector2(2.07, 3.35), "head": 1.0, "win": Vector4(0.48, 1.05, 0.0, 0.05),
		"arch": 0.48, "surround": 0.15, "reveal": 0.22, "sash": 0, "frame_col": Color(0.26, 0.25, 0.22), "seed": 1.4, "lit": 0.0}), round_, top, LOW, 2.07, true)
	_cornice(round_, top, 1.0, LIME, 0.5, 0.95, true)
	_belt(round_, h + 0.35, 1.0, LIME, 0.14, 0.36, true)
	k.of(5.0, 0.7)
	_paint(COPPER)
	var seat := Transform3D(Basis.IDENTITY, Vector3(c.x, top, c.y))
	k.turned(M, PackedVector2Array([Vector2(3.72, -0.06), Vector2(3.66, 0.10), Vector2(3.30, 0.42), Vector2(3.12, 1.10), Vector2(2.70, 2.05), Vector2(2.02, 2.95), Vector2(1.18, 3.62),
		Vector2(0.55, 3.98), Vector2(0.52, 4.35), Vector2(0.66, 4.42), Vector2(0.60, 4.55), Vector2(0.24, 5.2), Vector2(0.05, 6.4), Vector2(0.0, 6.4)]), seat, 32)
	for q in 16:                                                          # the standing seams of its copper
		var ang := TAU * float(q) / 16.0
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var pts := PackedVector3Array()
		for e: Vector2 in [Vector2(3.34, 0.42), Vector2(3.15, 1.10), Vector2(2.73, 2.05), Vector2(2.05, 2.95), Vector2(1.20, 3.62), Vector2(0.56, 3.98)]:
			pts.append(seat.origin + out * e.x + Vector3.UP * e.y)
		k.tube(M, pts, 0.035, 0.03, 4)
	a.fk.collide_cyl(3.35, top + 2.0, Transform3D(Basis.IDENTITY, Vector3(c.x, (top + 2.0) * 0.5, c.y)))

func deco(at: int, t: Array) -> void:                                    # B
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 0, Color(1, 1, 1))
	var cell := Vector2(26.0 / 12.0, 3.6)
	var look := {"wall_kind": 1, "wall_col": Color(0.69, 0.645, 0.565), "span_kind": 5, "span_col": Color(0.16, 0.135, 0.10), "trim_col": Color(0.60, 0.56, 0.49), "cell": cell, "head": 2.2,
		"win": Vector4(0.60, 1.05, 0.0, 0.0), "surround": 0.0, "reveal": 0.32, "sash": 0, "frame_col": Color(0.17, 0.145, 0.10), "seed": 2.0, "lit": 0.03}
	var stone := Color(0.71, 0.665, 0.585)
	k.walls(_front(look), plan, h, LOW, cell.x)
	_kerb(plan, h, LEAD)
	_piers(plan, cell.x, 0.52, 0.24, h - 1.05, LOW, 1.0, stone)
	_frieze(plan, h, stone, [0, 1, 2, 3], cell.x)
	# and the tower behind it, stepping up out of the block
	var x: float = t[0]
	var z0: float = t[1] - t[3] * 0.5
	k.place = at * 4 + 2
	for e: Array in [[16.25, 14.0, -7.0, h, 33.0], [11.92, 9.75, -7.6, 33.0, 43.5], [7.58, 6.5, -7.9, 43.5, 50.0]]:
		var p := Kit.rect(x, z0 + float(e[2]) - 0.02, e[0], e[1])
		var top: float = e[4]
		var low: float = LOW if e[3] == h else float(e[3]) - 0.5
		look["seed"] = 2.0 + top * 0.01
		k.walls(_front(look), p, top, low, cell.x)
		_piers(p, cell.x, 0.52, 0.26, top + 0.35, low, 1.0, stone)
		_frieze(p, top, stone, [0, 1, 2, 3], cell.x)
		k.of(6.0, 0.5)
		_paint(Color(0.16, 0.16, 0.17))
		k.lid(M, p, top - 0.02)
		a.solid(Vector3(e[0], top - maxf(0.0, low), e[1]), Vector3(x, (top + maxf(0.0, low)) * 0.5, z0 + float(e[2])))
	# its crown: stepped fins round a lantern, and the mast
	var c := Vector3(x, 50.0, z0 - 7.9)
	k.of(1.0, 0.5)
	for q in 3:
		_paint(stone * (1.0 - 0.05 * float(q)))
		var w := 5.2 - 1.45 * float(q)
		k.box(M, Vector3(w, 1.5, w * 0.86), Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.7 + 1.45 * float(q), 0.0)), 0.06)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(M, Vector3(0.42, 2.3, 0.42), Transform3D(Basis.IDENTITY, c + Vector3(sx * (w * 0.5 - 0.1), 0.95 + 1.45 * float(q), sz * (w * 0.43 - 0.1))), 0.05)
	k.of(1.0, 0.5)
	k.col = Color(0.62, 0.63, 0.65)
	k.turned(S, PackedVector2Array([Vector2(0.85, 0.0), Vector2(0.55, 0.9), Vector2(0.50, 1.6), Vector2(0.24, 2.2), Vector2(0.20, 5.0), Vector2(0.10, 5.2), Vector2(0.07, 9.6), Vector2(0.0, 9.6)]),
		Transform3D(Basis.IDENTITY, c + Vector3(0.0, 5.0, 0.0)), 12)
	a.beacon(c + Vector3(0.0, 14.8, 0.0), 0.24)

# A band of chevrons cut in stone under a flat coping, a stepped cap on every pier.
func _frieze(plan: PackedVector2Array, h: float, c: Color, sides: Array, bay: float) -> void:
	k.of(1.0, 0.4)
	_paint(c)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.30), Vector2(0.10, -1.26), Vector2(0.10, -1.14), Vector2(0.04, -1.10), Vector2(0.04, -0.34), Vector2(0.14, -0.28), Vector2(0.22, -0.24), Vector2(0.22, -0.06), Vector2(0.0, -0.03)]), h)
	var keep := k.frame
	for i: int in sides:
		var len := plan[i].distance_to(plan[(i + 1) % plan.size()])
		var n := maxi(1, roundi(len / bay))
		for f: Transform3D in Kit.along(plan, i, len / float(n), len / float(n) * 0.5, h - 0.72):
			k.frame = f
			for s: float in [-1.0, 1.0]:
				for q in 2:
					k.box(M, Vector3(0.82, 0.10, 0.09), Transform3D(Basis(Vector3.BACK, s * -0.62), Vector3(s * 0.33, 0.12 - 0.26 * float(q), 0.06)), 0.015)
		for f: Transform3D in Kit.along(plan, i, len / float(n), 0.26, h):
			k.frame = f
			k.box(M, Vector3(0.62, 1.08, 0.30), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.60, 0.13)), 0.03)
			k.box(M, Vector3(0.44, 0.26, 0.26), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.12, 0.13)), 0.03)
	k.frame = keep

func concrete(at: int, t: Array) -> void:                                # C
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 2, Color(1, 1, 1))
	var grey := Color(0.60, 0.585, 0.555)
	k.walls(_front({"wall_kind": 2, "wall_col": grey, "trim_col": grey, "cell": Vector2(4.0, 3.5), "head": 1.15, "win": Vector4(2.02, 0.78, 0.0, 0.18), "surround": 0.0, "reveal": 0.62,
		"sash": 4, "frame_col": Color(0.13, 0.13, 0.13), "seed": 3.0, "lit": 0.03, "broken": 0.08}), plan, h, LOW, 4.0)
	_kerb(plan, h, Color(0.45, 0.45, 0.45))
	# storeys hung out over the glass, and the fins between them
	k.of(2.0, 0.4)
	for q in 8:
		_paint(grey * (0.97 - 0.05 * float(q)))
		k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.62), Vector2(0.24, -1.62), Vector2(0.52, -1.40), Vector2(0.52, -0.34), Vector2(0.40, -0.22), Vector2(0.0, -0.20)]), h - 3.5 * float(q) + (0.17 if q > 0 else 0.0))
	_piers(plan, 4.0, 0.42, 0.60, h - 0.35, -14.0, 2.0, grey * 0.95)
	# its stair and lift, a blind shaft up its far side
	k.place = at * 4 + 2
	var x: float = t[0] + t[2] * 0.5 + 2.6
	var shaft := Kit.rect(x, t[1] + 1.0, 4.6, 8.4)
	k.of(2.0, 0.7)
	_paint(grey * 0.93)
	k.walls(M, shaft, h + 7.2, LOW)
	k.of(6.0, 0.5)
	_paint(Color(0.17, 0.17, 0.18))
	k.lid(M, shaft, h + 7.18)
	k.of(2.0, 0.7)
	for q in 9:                                                             # slots up it
		_paint(Color(0.05, 0.05, 0.055), 0.4)
		k.box(M, Vector3(0.24, 1.9, 0.34), Transform3D(Basis.IDENTITY, Vector3(x + (1.1 if q % 2 == 0 else -1.1), h + 5.2 - 3.5 * float(q), t[1] + 1.0 + 4.12)), 0.0)
		k.box(M, Vector3(0.34, 1.9, 0.24), Transform3D(Basis.IDENTITY, Vector3(x - 2.22, h + 5.2 - 3.5 * float(q), t[1] + 2.6)), 0.0)
	_paint(grey)
	k.band(M, shaft, PackedVector2Array([Vector2(0.0, -0.55), Vector2(0.16, -0.50), Vector2(0.16, 0.16), Vector2(-0.22, 0.16), Vector2(-0.22, 0.0)]), h + 7.2)
	a.solid(Vector3(4.6, h + 7.2, 8.4), Vector3(x, (h + 7.2) * 0.5, t[1] + 1.0))

func office(at: int, t: Array) -> void:                                  # D
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 3, Color(1, 1, 1))
	var cell := Vector2(28.0 / 18.0, 3.6)
	k.walls(_front({"wall_kind": 5, "wall_col": Color(0.33, 0.35, 0.36), "span_kind": 5, "span_col": Color(0.13, 0.27, 0.29), "trim_col": Color(0.3, 0.3, 0.3), "cell": cell, "head": 1.05,
		"win": Vector4(0.745, 1.18, 0.0, -0.36), "surround": 0.0, "reveal": 0.07, "sash": 2, "frame_col": Color(0.36, 0.37, 0.38), "seed": 4.0, "lit": 0.03, "broken": 0.05, "boarded": 0.012}), plan, h, LOW, cell.x)
	_kerb(plan, h, Color(0.52, 0.53, 0.54))
	k.of(5.0, 0.3)
	_paint(Color(0.47, 0.485, 0.50))
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.17, -1.0), Vector2(0.17, -0.02), Vector2(0.0, 0.0)]), h)
	_piers(plan, cell.x, 0.085, 0.17, h - 1.0, LOW, 5.0, Color(0.50, 0.515, 0.53))
	for q in 5:
		_belt(plan, h - 1.05 - cell.y * float(q) - 0.02, 5.0, Color(0.42, 0.435, 0.45), 0.06, 0.10)

func store(at: int, t: Array, cabin: Array) -> void:                     # E, and its upper storey
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 2, Color(1, 1, 1))
	var stone := Color(0.63, 0.585, 0.52)
	k.walls(_front({"wall_kind": 1, "wall_col": stone, "span_kind": 5, "span_col": Color(0.115, 0.15, 0.13), "trim_col": stone, "cell": Vector2(5.0, 4.3), "head": 1.9, "win": Vector4(1.85, 1.62, 0.0, 0.0),
		"surround": 0.0, "reveal": 0.42, "sash": 1, "frame_col": Color(0.12, 0.155, 0.135), "seed": 5.0, "lit": 0.03, "broken": 0.10}), plan, h, LOW, 5.0)
	_kerb(plan, h, LEAD)
	_cornice(plan, h, 1.0, stone, 0.58, 1.35)
	_brackets(plan, h, 1.0, stone, 0.58, 1.35, 0.72, [0, 1, 2, 3])
	_piers(plan, 5.0, 0.95, 0.30, h - 1.25, LOW, 1.0, stone)
	for i in 4:                                                             # the piers' capitals
		for f: Transform3D in Kit.along(plan, i, 5.0, 0.475, h - 1.25):
			k.of(1.0, 0.2)
			_paint(stone)
			k.box(M, Vector3(1.12, 0.16, 0.44), f * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.10, 0.19)), 0.03)
			k.box(M, Vector3(1.04, 0.10, 0.38), f * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.44, 0.17)), 0.03)
	# the upper storey: a workshop of brick and iron-framed glass over the store
	k.place = at * 4 + 2
	var up := _plan(cabin)
	var top: float = cabin[4]
	a.fk.collide_box(Vector3(cabin[2], top, cabin[3]), Transform3D(Basis.IDENTITY, Vector3(cabin[0], top * 0.5, cabin[1])))
	a.fk.collide_box(Vector3(float(cabin[2]) + 0.5, 0.5, float(cabin[3]) + 0.5), Transform3D(Basis.IDENTITY, Vector3(cabin[0], top - 0.25, cabin[1])))
	k.walls(_front({"wall_kind": 0, "wall_col": Color(0.40, 0.25, 0.20), "trim_kind": 1, "trim_col": stone, "cell": Vector2(22.0 / 6.0, 4.0), "head": 0.0, "win": Vector4(1.30, 0.98, 0.0, 0.02),
		"surround": 0.12, "reveal": 0.20, "sash": 1, "frame_col": Color(0.12, 0.155, 0.135), "seed": 5.5, "lit": 0.0, "broken": 0.16, "boarded": 0.12}), up, top, h, 22.0 / 6.0)
	k.of(float(1), a.dice(at * 7 + 2, 1.0).randf())
	k.col = Color.WHITE
	k.lid(Kit.DECK, up, top)
	_kerb(up, top, LEAD)
	k.of(0.0, 0.4)
	_paint(Color(0.40, 0.25, 0.20))
	k.band(M, up, PackedVector2Array([Vector2(0.0, -0.62), Vector2(0.07, -0.58), Vector2(0.07, -0.40), Vector2(0.15, -0.36), Vector2(0.15, -0.03), Vector2(0.0, 0.0)]), top)
	k.of(1.0, 0.4)
	_paint(stone)
	k.band(M, up, PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.09, 0.42), Vector2(0.0, 0.48)]), h)

func loft(at: int, t: Array) -> void:                                    # F
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 1, Color(1, 1, 1))
	var brick := Color(0.40, 0.205, 0.155)
	var cell := Vector2(24.0 / 6.0, 3.7)
	k.walls(_front({"wall_kind": 0, "wall_col": brick, "trim_kind": 2, "trim_col": Color(0.52, 0.50, 0.46), "cell": cell, "head": 1.6, "win": Vector4(1.42, 1.26, 0.0, 0.0), "surround": 0.10, "reveal": 0.22,
		"sash": 1, "frame_col": Color(0.13, 0.12, 0.12), "seed": 6.0, "lit": 0.03, "broken": 0.15, "boarded": 0.05}), plan, h, LOW, cell.x)
	_kerb(plan, h, Color(0.50, 0.48, 0.44))
	_piers(plan, cell.x, 0.72, 0.17, h - 1.06, LOW, 0.0, brick)
	k.of(0.0, 0.4)
	_paint(brick * 0.95)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.12), Vector2(0.17, -1.06), Vector2(0.17, -0.62), Vector2(0.24, -0.58), Vector2(0.24, -0.02), Vector2(0.0, 0.0)]), h)
	var keep := k.frame
	for i in 4:                                                             # brick corbels under it
		for f: Transform3D in Kit.along(plan, i, 0.45, 0.3, h - 0.62):
			k.frame = f
			k.box(M, Vector3(0.20, 0.30, 0.09), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.14, 0.205)), 0.0)
	k.frame = keep
	# iron ties through its walls
	k.of(2.0, 0.5)
	k.col = Color(0.5, 0.5, 0.5)
	for i in 4:
		for r in 3:
			for f: Transform3D in Kit.along(plan, i, cell.x, cell.x, h - 1.6 - 3.7 * float(r) - 0.05):
				k.cyl(S, 0.17, 0.17, 0.05, f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.20)), 8)
	_escape(plan, 3, 12.0, h - 1.6 - 3.7 + 0.55, 3.7, 6)

func tenement(at: int, t: Array) -> void:                                # G
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 1, Color(1, 1, 1))
	var brick := Color(0.50, 0.37, 0.265)
	var cell := Vector2(2.6, 3.1)
	k.walls(_front({"wall_kind": 0, "wall_col": brick, "trim_kind": 1, "trim_col": Color(0.60, 0.55, 0.48), "cell": cell, "head": 1.45, "win": Vector4(0.47, 0.84, 0.0, 0.03), "surround": 0.12, "reveal": 0.17,
		"sash": 0, "frame_col": Color(0.42, 0.40, 0.35), "seed": 7.0, "lit": 0.045, "boarded": 0.05}), plan, h, LOW, cell.x)
	_kerb(plan, h, LEAD)
	var tin := Color(0.20, 0.29, 0.245)
	_cornice(plan, h, 5.0, tin, 0.62, 1.05)
	_brackets(plan, h, 5.0, tin, 0.62, 1.05, 1.3, [0, 1, 2, 3])
	_belt(plan, h - 1.45 - cell.y * 2.0, 1.0, Color(0.60, 0.55, 0.48), 0.09, 0.24)
	_coolers(7000, plan, [0, 1, 2, 3], cell, h - 1.45 - 0.03 - cell.y * 0.5, 0.84, 0.17)
	_escape(plan, 2, 13.0, h - 1.45 - cell.y + 0.55, cell.y, 6)

func glazed(at: int, t: Array) -> void:                                  # H
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 0, Color(1, 1, 1))
	var white := Color(0.76, 0.75, 0.70)
	var cell := Vector2(2.5, 3.2)
	k.walls(_front({"wall_kind": 4, "wall_col": white, "trim_kind": 4, "trim_col": Color(0.19, 0.27, 0.36), "cell": cell, "head": 1.4, "win": Vector4(0.62, 0.92, 0.0, 0.03), "surround": 0.10, "reveal": 0.15,
		"sash": 3, "frame_col": Color(0.17, 0.22, 0.28), "seed": 8.0, "lit": 0.035}), plan, h, LOW, cell.x)
	_kerb(plan, h, Color(0.42, 0.45, 0.48))
	k.of(4.0, 0.3)
	_paint(Color(0.19, 0.27, 0.36))
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.95), Vector2(0.06, -0.92), Vector2(0.06, -0.70), Vector2(0.0, -0.68)]), h)
	_paint(white)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.40), Vector2(0.16, -0.30), Vector2(0.20, -0.06), Vector2(0.0, -0.02)]), h)
	_belt(plan, h - 1.4 - cell.y * 3.0, 4.0, Color(0.19, 0.27, 0.36), 0.05, 0.22)
	_coolers(8000, plan, [0, 1, 3], cell, h - 1.4 - 0.03 - cell.y * 0.5, 0.92, 0.10)

func honeycomb(at: int, t: Array) -> void:                               # I
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 3, Color(1, 1, 1))
	var pale := Color(0.665, 0.645, 0.60)
	k.walls(_front({"wall_kind": 2, "wall_col": pale, "trim_kind": 2, "trim_col": pale, "cell": Vector2(2.2, 2.5), "head": 0.9, "win": Vector4(0.88, 0.99, 0.0, 0.0), "surround": 0.04, "reveal": 0.78,
		"sash": 2, "frame_col": Color(0.16, 0.16, 0.16), "seed": 9.0, "lit": 0.03}), plan, h, LOW, 2.2)
	_kerb(plan, h, Color(0.55, 0.55, 0.54))
	k.of(2.0, 0.5)
	_paint(pale)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.80), Vector2(0.20, -0.74), Vector2(0.20, -0.02), Vector2(0.0, 0.0)]), h)

func party(at: int, t: Array) -> void:                                   # J
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 1, Color(1, 1, 1))
	var brick := Color(0.42, 0.285, 0.235)
	var cell := Vector2(2.5, 3.3)
	k.walls(_front({"wall_kind": 0, "wall_col": brick, "trim_kind": 1, "trim_col": Color(0.55, 0.51, 0.45), "cell": cell, "head": 1.4, "win": Vector4(0.46, 0.86, 0.0, 0.03), "surround": 0.10, "reveal": 0.18,
		"sash": 0, "frame_col": Color(0.34, 0.33, 0.30), "seed": 10.0, "lit": 0.03, "blank": 0.38, "boarded": 0.06}), plan, h, LOW, cell.x)
	_kerb(plan, h, LEAD)
	k.of(0.0, 0.4)
	_paint(brick)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.58), Vector2(0.08, -0.55), Vector2(0.08, -0.32), Vector2(0.17, -0.28), Vector2(0.17, -0.02), Vector2(0.0, 0.0)]), h)
	_coolers(10000, plan, [0, 2], cell, h - 1.4 - 0.03 - cell.y * 0.5, 0.86, 0.08)

func tile(at: int, t: Array) -> void:                                    # K
	var plan := _plan(t)
	var h: float = t[4]
	_core(at * 4, plan, h, 0, Color(1, 1, 1))
	var green := Color(0.17, 0.335, 0.285)
	var cream := Color(0.68, 0.63, 0.51)
	k.walls(_front({"wall_kind": 4, "wall_col": green, "trim_kind": 4, "trim_col": cream, "cell": Vector2(2.0, 3.3), "head": 1.5, "win": Vector4(0.60, 1.0, 0.0, 0.0), "surround": 0.10, "reveal": 0.18,
		"sash": 3, "frame_col": Color(0.10, 0.10, 0.095), "seed": 11.0, "lit": 0.05}), plan, h, LOW, 2.0)
	_kerb(plan, h, Color(0.50, 0.46, 0.38))
	k.of(4.0, 0.3)
	_paint(cream)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.20), Vector2(0.06, -1.17), Vector2(0.06, -1.06), Vector2(0.0, -1.04)]), h)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.46), Vector2(0.12, -0.42), Vector2(0.20, -0.26), Vector2(0.20, -0.04), Vector2(0.0, -0.01)]), h)
	var keep := k.frame
	for i in 4:
		for f: Transform3D in Kit.along(plan, i, 1.0, 0.5, h - 0.76):
			k.frame = f
			_paint(cream)
			k.box(M, Vector3(0.30, 0.30, 0.06), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0.0, 0.0, 0.03)), 0.0)
	k.frame = keep

func flatiron(at: int, t: Array) -> void:                                # L
	var plan: PackedVector2Array = t[0]
	var h: float = t[1]
	_core(at * 4, plan, h, 1, Color(1, 1, 1), false)
	var stone := Color(0.735, 0.655, 0.53)
	var cell := Vector2(1.93, 3.5)
	var mat := _front({"wall_kind": 1, "wall_col": stone, "trim_kind": 1, "trim_col": Color(0.75, 0.68, 0.56), "cell": cell, "head": 2.1, "win": Vector4(0.50, 1.06, 0.0, 0.03), "arch": 0.40, "surround": 0.14,
		"reveal": 0.26, "sash": 0, "frame_col": Color(0.17, 0.20, 0.165), "seed": 12.0, "lit": 0.035})
	var n := plan.size()
	var nose := range(1, n - 2)                                   # (its sides: the first and the last but one straight, the last its back)
	k.walls(mat, plan, h, LOW, cell.x, false, [0, n - 2, n - 1])
	k.walls(mat, plan, h, LOW, cell.x, true, nose)
	_kerb(plan, h, LEAD)
	_cornice(plan, h, 1.0, stone, 0.85, 1.6)
	_brackets(plan, h, 1.0, stone, 0.85, 1.6, 0.965, [0, n - 2, n - 1])
	for q in 4:
		_belt(plan, h - 2.1 - cell.y * float([1, 3, 6, 9][q]), 1.0, stone, 0.16, 0.42)

func drum(at: int, t: Array) -> void:                                    # M
	var plan: PackedVector2Array = t[0]
	var h: float = t[1]
	_core(at * 4, plan, h, 2, Color(1, 1, 1), false)
	var pale := Color(0.66, 0.65, 0.625)
	k.walls(_front({"wall_kind": 2, "wall_col": pale, "trim_col": pale, "cell": Vector2(3.3, 3.55), "head": 0.95, "win": Vector4(1.42, 1.22, 0.0, 0.05), "surround": 0.0, "reveal": 0.30, "sash": 3,
		"frame_col": Color(0.15, 0.15, 0.15), "seed": 13.0, "lit": 0.05}), plan, h, LOW, 3.3, true)
	_kerb(plan, h, Color(0.55, 0.55, 0.54), true)
	k.of(2.0, 0.5)
	_paint(pale)
	k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.78), Vector2(0.22, -0.70), Vector2(0.22, -0.02), Vector2(0.0, 0.0)]), h, true)
	# a balcony all round at every floor, a steel rail to it
	for q in 9:
		var y := h - 0.95 - 3.55 * float(q + 1) + 0.12
		k.of(2.0, 0.5)
		_paint(pale * (0.98 - 0.05 * float(q)))
		k.band(M, plan, PackedVector2Array([Vector2(0.0, -0.20), Vector2(1.05, -0.16), Vector2(1.10, -0.12), Vector2(1.10, 0.0), Vector2(0.0, 0.02)]), y, true)
		if q > 5:
			continue
		k.of(5.0, 0.5)
		k.col = Color(0.30, 0.31, 0.32)
		var ring := Kit.grown(plan, 1.02)
		for r: float in [0.52, 1.02]:
			var pts := PackedVector3Array()
			for p in ring:
				pts.append(Vector3(p.x, y + r, p.y))
			pts.append(pts[0])
			k.tube(S, pts, 0.026, 0.026, 4)
		k.small = true
		for i in ring.size():
			for e: float in [0.0, 0.5]:
				var p := ring[i].lerp(ring[(i + 1) % ring.size()], e)
				k.rod(S, Vector3(p.x, y, p.y), Vector3(p.x, y + 1.02, p.y), 0.012, -1.0, 3)
		k.small = false
