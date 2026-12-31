extends RefCounted
# ---------------------------------------------------------------------------
# The Homestead's house (home_art.gd): an estate house of the middle of the last
# century, three storeys under a flat roof, that burnt from its east end some
# twenty years ago and has stood open since. The west rooms were only smoked;
# past the stairs its floors run out one after another in torn slabs, and the
# east third is a heap with the trees coming up through it. Ribbon windows and a
# door under a canopy to the south, a chimney up its fieldstone end.
#
# A storey is 4.2 m, 3.9 clear under the floor over it, every door 3.2 or more
# (the garrison's tallest stand 2.76). The floors are laid in cells 3 m across:
# ROWS says how far east each row of them still runs, HOLES what is gone out of
# the middle (each floor's first is a stairwell).
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/home_kit.gd")
const Land = preload("res://scripts/home_land.gd")
const S := Kit.STONE
const M := Kit.STEEL
enum {PAINT, GALV, RUST, RUBBER, GLASS, BRIGHT, BURNT, SIGN, LENS, TRIM, STUFF}     # (causeway_steel.gdshaderinc)
const W := -66.0
const N := -15.0
const E := -6.0
const F := 15.0                # (its front)
const CELL := 3.0
const H := 4.2
const TOP := [0.3, 4.5, 8.7, 12.9]
const THICK := [0.6, 0.3, 0.3, 0.36]
const ROWS := [
	[-6.0, -6.0, -6.0, -6.0, -6.0, -6.0, -6.0, -6.0, -6.0, -6.0],
	[-21.0, -21.0, -24.0, -24.0, -27.0, -21.0, -24.0, -24.0, -21.0, -27.0],
	[-39.0, -33.0, -39.0, -39.0, -39.0, -39.0, -36.0, -36.0, -33.0, -39.0],
	[-42.0, -48.0, -45.0, -48.0, -48.0, -45.0, -42.0, -48.0, -48.0, -45.0],
]
const HOLES := [
	[],
	[[-51.0, -39.0, -3.0, 0.0], [-36.0, -33.0, -12.0, -6.0], [-30.0, -27.0, 9.0, 15.0]],
	[[-63.0, -51.0, 0.0, 3.0], [-42.0, -39.0, -9.0, -3.0]],
	[[-51.0, -45.0, 3.0, 9.0]],
]
# the typhoon: the roof torn back two cells further, and holed twice more
const GALE_BACK := -6.0
const GALE_HOLES := [[-63.0, -57.0, -12.0, -6.0], [-57.0, -51.0, 6.0, 12.0]]
# how high each front still stands along it (x, y)
const SOUTH := [[-66.0, 13.5], [-46.5, 13.5], [-45.0, 12.7], [-42.5, 11.3], [-39.2, 9.4], [-38.8, 8.9], [-35.0, 8.6], [-32.0, 7.3], [-29.5, 6.0], [-27.1, 5.2], [-26.9, 4.7], [-22.0, 4.4], [-18.5, 3.3], [-15.0, 2.3], [-11.0, 1.7], [-8.0, 1.2], [-6.0, 1.0]]
const NORTH := [[-66.0, 13.5], [-43.5, 13.5], [-42.0, 12.4], [-40.0, 10.6], [-39.1, 9.5], [-38.9, 8.9], [-32.0, 8.6], [-28.0, 7.4], [-24.0, 6.0], [-21.1, 5.1], [-20.9, 4.7], [-17.0, 4.0], [-13.0, 2.4], [-9.0, 1.6], [-6.0, 1.3]]
const GALE_SOUTH := -3.0       # (and its fronts broken back so far with it)

const HEARTH := 7.2            # (how far along its west end the chimney stands)

const PALE := Color(0.66, 0.64, 0.585)
const BRICKY := Color(0.52, 0.385, 0.31)
const GREY := Color(0.52, 0.515, 0.50)
const STAIN := Color(0.335, 0.235, 0.165)
const OAK := Color(0.42, 0.315, 0.215)
const FRAME := Color(0.33, 0.36, 0.345)

var art: RefCounted
var k: Kit
var fk: RefCounted
var gale := false
var rng := RandomNumberGenerator.new()
var flights: Array = []
var saplings: Array = []       # [where, how big]: young spruce come up through it since (home_wood.gd plants them)

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	fk = art.fk
	gale = art.gale
	rng.seed = 2611

# ---- what stands ----

static func holes(lv: int, wild: bool) -> Array:
	return HOLES[lv] + GALE_HOLES if wild and lv == 3 else HOLES[lv]

static func in_hole(lv: int, x: float, z: float, wild: bool) -> bool:
	for h: Array in holes(lv, wild):
		if x > float(h[0]) and x < float(h[1]) and z > float(h[2]) and z < float(h[3]):
			return true
	return false

static func reach(lv: int, z: float, wild: bool) -> float:
	return float(ROWS[lv][clampi(int(floor((z - N) / CELL)), 0, 9)]) + (GALE_BACK if wild and lv == 3 else 0.0)

static func stands(lv: int, x: float, z: float, wild: bool) -> bool:
	return x > W and z > N and z < F and x < reach(lv, z, wild) and not in_hole(lv, x, z, wild)

# Whether a floor at (x, z) has another or the roof over it.
static func covered(lv: int, x: float, z: float, wild: bool) -> bool:
	return lv < 3 and stands(lv + 1, x, z, wild)

# How open to the sky it is there, 0 to 1, its edge blurred over a metre and a half.
func sky(lv: int, x: float, z: float) -> float:
	var sum := 0.0
	for q: Vector2 in [Vector2.ZERO, Vector2(1.1, 0.3), Vector2(-1.1, -0.3), Vector2(0.3, 1.1), Vector2(-0.3, -1.1), Vector2(0.8, -0.8), Vector2(-0.8, 0.8)]:
		var p := Vector2(clampf(x + q.x, W + 0.1, E - 0.1), clampf(z + q.y, N + 0.1, F - 0.1))
		sum += 0.0 if covered(lv, p.x, p.y, gale) else 1.0
	return sum / 7.0

# ...as the paint has it: a room in from the weather is dim.
func light(lv: int, x: float, z: float) -> float:
	return lerpf(0.30, 1.0, sky(lv, x, z))

static func burn(x: float) -> float:
	return clampf((x + 60.0) / 44.0, 0.0, 1.0)

static func _along(keys: Array, x: float) -> float:
	for i in range(1, keys.size()):
		if x <= float(keys[i][0]):
			var a: Array = keys[i - 1]
			return lerpf(a[1], keys[i][1], (x - float(a[0])) / maxf(float(keys[i][0]) - float(a[0]), 0.001))
	return keys[keys.size() - 1][1]

# ---- its faces ----

var _ours := true              # (the house's own: the fire has been at it, home_house.gdshader)
func use(kind: int, c: Color, open := 1.0, chance := 0.5) -> void:
	k.of(float(kind), (1.0 if _ours else 0.0) + fposmod(chance, 0.98))
	k.col = Color(c.r, c.g, c.b, open)

func steel(kind: int, c := Color.WHITE, chance := 0.3, open := 1.0) -> void:
	k.of(float(kind), chance)
	k.col = Color(c.r, c.g, c.b, open)

# Wood that was in it when it burnt: charred past where the fire had hold.
func timber(c: Color, x: float, open := 0.6) -> void:
	if burn(x) > 0.36:
		use(Kit.CHAR, Color.WHITE, open, rng.randf())
	else:
		use(Kit.TIMBER, c * rng.randf_range(0.85, 1.08), open, rng.randf())

func solid(size: Vector3, xf: Transform3D, surface := "stone") -> void:
	fk.collide_box(size, xf, surface)

static func at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

func block(kind: int, c: Color, size: Vector3, xf: Transform3D, open := 1.0, hard := true, bevel := 0.02) -> void:
	use(kind, c, open, rng.randf())
	k.box(S, size, xf, bevel)
	if hard:
		solid(size, xf, "wood" if kind in [Kit.BOARD, Kit.CHAR, Kit.CLADDING] else "stone")

# ---- walls ----

static func _gap_at(gaps: Array, s: float) -> Array:
	for g: Array in gaps:
		if s > float(g[0]) and s < float(g[1]):
			return g
	return []

# What of `v` is left once `others` are taken out of it.
static func _less(v: Vector2, others: Array) -> Array:
	var left: Array = [v]
	for o: Vector2 in others:
		var next: Array = []
		for p: Vector2 in left:
			if o.y <= p.x or o.x >= p.y:
				next.append(p)
				continue
			if o.x > p.x + 0.004:
				next.append(Vector2(p.x, o.x))
			if o.y < p.y - 0.004:
				next.append(Vector2(o.y, p.y))
		left = next
	return left

# One storey of wall from a to b, along x at z = `where` (`by_z`: along z at
# x), standing on y, opened by `gaps` ([from, to, sill, head]). `tall` (s) is
# how high it still stands there: broken, it has come away block by block.
# `look` (s, side) is what it shows on its -1 and its +1 side: [kind, colour, how open].
func wall(by_z: bool, where: float, a: float, b: float, y: float, gaps: Array, thick: float, tall: Callable, look: Callable, cuts: Array = []) -> void:
	var marks := {snappedf(a, 0.001): true, snappedf(b, 0.001): true}
	for c: float in cuts:
		if c > a + 0.05 and c < b - 0.05:
			marks[snappedf(c, 0.001)] = true
	var mine: Array = []
	for g: Array in gaps:
		if float(g[0]) >= a - 0.01 and float(g[1]) <= b + 0.01:
			mine.append(g)
			marks[snappedf(g[0], 0.001)] = true
			marks[snappedf(g[1], 0.001)] = true
	var keys := marks.keys()
	keys.sort()
	var ss := PackedFloat32Array()
	for i in keys.size() - 1:
		var s0: float = keys[i]
		var s1: float = keys[i + 1]
		ss.append(s0)
		var n := maxi(1, int((s1 - s0) / 0.4))
		var low := 99.0
		for q in n + 1:
			low = minf(low, tall.call(lerpf(s0, s1, float(q) / float(n))))
		if low < H - 0.01:
			for q in range(1, n):
				ss.append(lerpf(s0, s1, (float(q) + 0.36 * Kit.soft(float(q) * 7.0 + where, s0 * 3.0)) / float(n)))
	ss.append(b)
	var m := ss.size() - 1
	# what stands of each length of it, one thing over another: its foot, its
	# height at the one end and at the other (it is torn off along a slope, and
	# here and there a course drops)
	var spans: Array = []
	for i in m:
		var ta := minf(tall.call(ss[i] + 0.02), H)
		var tb := minf(tall.call(ss[i + 1] - 0.02), H)
		if minf(ta, tb) < H - 0.01:
			var drop := 0.30 * Kit.soft(ss[i] * 11.0, where * 3.0 + y) + (0.2 if Kit.soft(ss[i] * 5.0 + 9.0, where + y) > 0.22 else 0.0)
			ta = clampf(ta - drop, 0.0, H)
			tb = clampf(tb - drop, 0.0, H)
		var sp: Array = []
		var g := _gap_at(mine, (ss[i] + ss[i + 1]) * 0.5)
		var t := minf(ta, tb)
		if g.is_empty():
			if t > 0.05:
				sp.append(Vector3(0.0, ta, tb))
		else:
			if float(g[2]) > 0.0 and t > 0.05:
				sp.append(Vector3(0.0, minf(ta, g[2]), minf(tb, g[2])))
			if t > float(g[3]) + 0.2:
				sp.append(Vector3(g[3], ta, tb))
		spans.append(sp)
	for g: Array in mine:
		var over: Array = []                                  # (which lengths of it still have something over them)
		var whole := true
		for i in m:
			var c := (ss[i] + ss[i + 1]) * 0.5
			if c > float(g[0]) and c < float(g[1]):
				var has: bool = not (spans[i] as Array).is_empty() and absf((spans[i][-1] as Vector3).x - float(g[3])) < 0.01
				over.append([i, has])
				whole = whole and has
		if whole:
			continue
		for q in over.size():
			var held := q < 2 or q > over.size() - 3
			for r in (range(0, q) if q < 2 else range(q + 1, over.size())):
				held = held and bool(over[r][1])
			if bool(over[q][1]) and not held:
				(spans[over[q][0]] as Array).pop_back()
	var h := thick * 0.5
	var p := func(s: float, up: float, out: float) -> Vector3:
		return Vector3(where + out, y + up, s) if by_z else Vector3(s, y + up, where + out)
	for i in m:
		var s0 := ss[i]
		var s1 := ss[i + 1]
		var c := (s0 + s1) * 0.5
		var g := _gap_at(mine, c)
		for sp: Vector3 in spans[i]:
			for side: float in [-1.0, 1.0]:
				var l: Array = look.call(c, side)
				use(l[0], l[1], l[2], where * 0.137 + 0.31 * side)
				# (which end of it is to your left as you look at it)
				var other := (side < 0.0) != by_z
				var u0 := s1 if other else s0
				var u1 := s0 if other else s1
				var h0 := sp.z if other else sp.y
				var h1 := sp.y if other else sp.z
				k.quad(S, p.call(u0, sp.x, side * h), p.call(u1, sp.x, side * h), p.call(u1, h1, side * h), p.call(u0, h0, side * h),
					Vector2(u0, H - sp.x), Vector2(u1, H - sp.x), Vector2(u1, H - h1), Vector2(u0, H - h0))
			var mid: Vector3 = p.call(c, 0.0, 0.0)
			var whole := minf(sp.y, sp.z) > H - 0.01
			if not whole or not covered(maxi(TOP.find(y), 0), mid.x, mid.z, gale):
				var sill := not g.is_empty() and absf(maxf(sp.y, sp.z) - float(g[2])) < 0.01
				use(Kit.CONCRETE if sill else Kit.BROKEN, GREY, 1.0, 0.4)
				var sunk := 0.012 if whole else 0.0          # (clear of the torn edge of the floor beside it)
				_flat(p, s0, s1, sp.y - sunk, sp.z - sunk, h, true, by_z)
			if sp.x > 0.01:
				use(Kit.CONCRETE, GREY * 0.8, 0.55, 0.4)
				_flat(p, s0, s1, sp.x, sp.x, h, false, by_z)
	for i in m + 1:
		var left: Array = []
		var right: Array = []
		if i > 0:
			for sp: Vector3 in spans[i - 1]:
				left.append(Vector2(sp.x, sp.z))
		if i < m:
			for sp: Vector3 in spans[i]:
				right.append(Vector2(sp.x, sp.y))
		var s := ss[i]
		var jamb := false
		for g: Array in mine:
			jamb = jamb or absf(s - float(g[0])) < 0.01 or absf(s - float(g[1])) < 0.01
		for e: Array in [[left, right, 1.0], [right, left, -1.0]]:
			for sp: Vector2 in e[0]:
				for r: Vector2 in _less(sp, e[1]):
					var l: Array = look.call(clampf(s - 0.05 * float(e[2]), a, b), -1.0 if absf(where) > 14.0 and where > 0.0 else 1.0)
					if jamb:
						use(Kit.PLASTER if absf(where) < 14.0 or by_z else Kit.CONCRETE, l[1] if absf(where) < 14.0 or by_z else GREY, maxf(l[2], 0.55), 0.7)
					else:
						use(Kit.BROKEN, Color.WHITE, 1.0, 0.7)
					var o := -h if (float(e[2]) > 0.0) == by_z else h
					k.quad(S, p.call(s, r.x, o), p.call(s, r.x, -o), p.call(s, r.y, -o), p.call(s, r.y, o), Vector2(0.0, H - r.x), Vector2(thick, H - r.x), Vector2(thick, H - r.y), Vector2(0.0, H - r.y))
	# solid, in as few boxes as will do
	var run := {}
	for i in m + 1:
		var seen := {}
		if i < m:
			for sp: Vector3 in spans[i]:
				var key := snappedf(sp.x, 0.01)
				var t := (sp.y + sp.z) * 0.5
				seen[key] = true
				if run.has(key) and absf(float(run[key][2]) - t) < (0.45 if t < H - 0.01 else 0.01):
					var w0: float = float(run[key][1]) - float(run[key][0])
					var w1 := ss[i + 1] - ss[i]
					run[key][2] = (float(run[key][2]) * w0 + t * w1) / (w0 + w1)
					run[key][1] = ss[i + 1]
				else:
					if run.has(key):
						_wall_box(p, by_z, thick, key, run[key])
					run[key] = [ss[i], ss[i + 1], t]
		for key: float in run.keys():
			if not seen.has(key):
				_wall_box(p, by_z, thick, key, run[key])
				run.erase(key)

func _wall_box(p: Callable, by_z: bool, thick: float, lo: float, r: Array) -> void:
	var l: float = float(r[1]) - float(r[0])
	var t: float = float(r[2]) - lo
	solid(Vector3(thick, t, l) if by_z else Vector3(l, t, thick), Transform3D(Basis.IDENTITY, p.call((float(r[0]) + float(r[1])) * 0.5, lo + t * 0.5, 0.0)))

func _flat(p: Callable, s0: float, s1: float, up0: float, up1: float, h: float, top: bool, by_z: bool) -> void:
	var a: Vector3 = p.call(s0, up0, h)
	var b: Vector3 = p.call(s1, up1, h)
	var c: Vector3 = p.call(s1, up1, -h)
	var d: Vector3 = p.call(s0, up0, -h)
	if by_z == top:
		k.quad(S, d, c, b, a, Vector2(d.x, d.z), Vector2(c.x, c.z), Vector2(b.x, b.z), Vector2(a.x, a.z))
	else:
		k.quad(S, a, b, c, d, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z))

# ---- floors ----

# What a room was painted, and what is on its floor.
static func paint(lv: int, x: float, z: float) -> Color:
	if absf(z) < 4.0:
		return [Color(0.50, 0.53, 0.455), Color(0.53, 0.53, 0.47), Color(0.55, 0.52, 0.45)][lv]
	var r := 0 if x < -54.0 else (1 if x < -42.0 else (2 if x < -30.0 else 3))
	var north := [[Color(0.595, 0.565, 0.445), Color(0.33, 0.45, 0.43), Color(0.42, 0.44, 0.31), Color(0.50, 0.49, 0.44)],
		[Color(0.455, 0.485, 0.495), Color(0.56, 0.60, 0.57), Color(0.55, 0.42, 0.375), Color(0.50, 0.49, 0.44)],
		[Color(0.44, 0.40, 0.31), Color(0.52, 0.51, 0.47), Color(0.50, 0.49, 0.44), Color(0.50, 0.49, 0.44)]]
	var south := [[Color(0.555, 0.475, 0.335), Color(0.555, 0.475, 0.335), Color(0.555, 0.475, 0.335), Color(0.52, 0.46, 0.36)],
		[Color(0.56, 0.43, 0.40), Color(0.36, 0.43, 0.38), Color(0.55, 0.52, 0.42), Color(0.50, 0.49, 0.44)],
		[Color(0.47, 0.51, 0.52), Color(0.56, 0.50, 0.36), Color(0.50, 0.49, 0.44), Color(0.50, 0.49, 0.44)]]
	return (north if z < 0.0 else south)[lv][r]

static func underfoot(lv: int, x: float, z: float) -> Array:
	if lv == 3:
		return [Kit.FELT, Color(0.20, 0.20, 0.21)]
	if lv == 1 and z < -4.0 and x > -54.0 and x < -42.0:
		return [Kit.TILE_, Color(0.54, 0.57, 0.54)]
	if (lv > 0 and absf(z) > 4.0) or (z > 4.0 and x < -30.0):
		return [Kit.BOARD, OAK]
	return [Kit.TERRAZZO, Color(0.50, 0.47, 0.41)]

func floors(lv: int) -> void:
	var top: float = TOP[lv]
	var th: float = THICK[lv]
	var nx := 20
	for j in 10:
		var z0 := N + float(j) * CELL
		var zc := z0 + CELL * 0.5
		# what is walked on
		var from := -1
		for i in nx + 1:
			var here := i < nx and stands(lv, W + (float(i) + 0.5) * CELL, zc, gale)
			if here and from < 0:
				from = i
			elif not here and from >= 0:
				var xa := W + float(from) * CELL
				var xb := W + float(i) * CELL
				solid(Vector3(xb - xa, th, CELL), Transform3D(Basis.IDENTITY, Vector3((xa + xb) * 0.5, top - th * 0.5, zc)))
				from = -1
		for i in nx:
			var x0 := W + float(i) * CELL
			var xc := x0 + CELL * 0.5
			if not stands(lv, xc, zc, gale):
				continue
			k.cell(Vector3(xc, top, zc))
			var cut := 1 if j == 6 else (2 if j == 3 else 3)
			for e: Array in ([[0, 3]] if cut == 3 or lv == 3 else [[0, cut], [cut, 3]]):
				var u := underfoot(lv, xc, z0 + 0.5 * float(int(e[0]) + int(e[1])))
				use(u[0], u[1], 1.0, 0.13 + 0.07 * float(lv))
				var rows: Array = []
				var opens: Array = []
				for q in range(int(e[1]), int(e[0]) - 1, -1):
					var row := PackedVector3Array()
					var op := PackedFloat32Array()
					for i_ in 4:
						var p := Vector3(x0 + float(i_), top, z0 + float(q))
						row.append(p)
						op.append(1.0 if lv == 3 else light(lv, p.x, p.z))
					rows.append(row)
					opens.append(op)
				k.grid(S, rows, opens)
			if lv > 0:
				use(Kit.CEILING, Color(0.56, 0.545, 0.50), light(lv - 1, xc, zc) * 0.75, 0.4)
				var y := top - th
				k.quad(S, Vector3(x0, y, z0), Vector3(x0 + CELL, y, z0), Vector3(x0 + CELL, y, z0 + CELL), Vector3(x0, y, z0 + CELL),
					Vector2(x0, z0), Vector2(x0 + CELL, z0), Vector2(x0 + CELL, z0 + CELL), Vector2(x0, z0 + CELL))
			if lv == 0:
				continue
			# its edges, where the next one is gone
			for e: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nb := Vector2(xc + float(e[0]) * CELL, zc + float(e[1]) * CELL)
				if nb.x < W or nb.y < N or nb.y > F or stands(lv, nb.x, nb.y, gale):
					continue
				var o := Vector2(e[0], e[1])
				var t := Vector2(-o.y, o.x)
				var c := Vector2(xc, zc) + o * CELL * 0.5
				var well := lv < 3 and _in(HOLES[lv][0], nb)
				if well:
					_kerb(c - t * CELL * 0.5, c + t * CELL * 0.5, o, top, th, light(lv, c.x, c.y))
				else:
					_torn(c - t * CELL * 0.5, c + t * CELL * 0.5, o, top, th, lv)

static func _in(h: Array, p: Vector2) -> bool:
	return p.x > float(h[0]) and p.x < float(h[1]) and p.y > float(h[2]) and p.y < float(h[3])

# A stairwell's edge: whole.
func _kerb(a: Vector2, b: Vector2, o: Vector2, top: float, th: float, open: float) -> void:
	use(Kit.CONCRETE, GREY, open, 0.3)
	var out := o * 0.05
	k.quad(S, Vector3(b.x + out.x, top - th, b.y + out.y), Vector3(a.x + out.x, top - th, a.y + out.y), Vector3(a.x + out.x, top + 0.02, a.y + out.y), Vector3(b.x + out.x, top + 0.02, b.y + out.y),
		Vector2(0, th), Vector2(CELL, th), Vector2(CELL, 0), Vector2(0, 0))
	k.quad(S, Vector3(a.x, top + 0.02, a.y), Vector3(b.x, top + 0.02, b.y), Vector3(b.x + out.x, top + 0.02, b.y + out.y), Vector3(a.x + out.x, top + 0.02, a.y + out.y))
	k.quad(S, Vector3(b.x, top - th, b.y), Vector3(a.x, top - th, a.y), Vector3(a.x + out.x, top - th, a.y + out.y), Vector3(b.x + out.x, top - th, b.y + out.y))
	k.quad(S, Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(b.x, top + 0.02, b.y), Vector3(a.x, top + 0.02, a.y))

# Where the slab was torn off: it runs on past what still bears by a hand or an
# arm's length, gravel showing in the break, its iron out of it and bent down,
# a joist or two under it burnt to points.
func _torn(a: Vector2, b: Vector2, o: Vector2, top: float, th: float, lv: int) -> void:
	const STEP := 10
	var u := underfoot(lv, a.x - o.x, a.y - o.y)
	var tops := PackedVector3Array()
	var lows := PackedVector3Array()
	for i in STEP + 1:
		var p := a.lerp(b, float(i) / float(STEP))
		var n := 0.5 + 0.5 * Kit.soft(p.x * 2.3 + float(lv) * 31.0, p.y * 2.3)
		var out := 0.05 + 0.62 * n * n + 0.12 * absf(Kit.soft(p.x * 9.0, p.y * 9.0 + 50.0))
		if i == 0 or i == STEP:
			out *= 0.6
		var q := p + o * out
		tops.append(Vector3(q.x, top, q.y))
		var r := p + o * maxf(out - 0.05 - 0.16 * n, -0.02)
		lows.append(Vector3(r.x, top - th * (0.86 + 0.14 * n), r.y))
	for i in STEP:
		var p0 := a.lerp(b, float(i) / float(STEP))
		var p1 := a.lerp(b, float(i + 1) / float(STEP))
		use(u[0], u[1], 1.0, 0.13 + 0.07 * float(lv))
		k.quad(S, Vector3(p0.x, top, p0.y), Vector3(p1.x, top, p1.y), tops[i + 1], tops[i], p0, p1, Vector2(tops[i + 1].x, tops[i + 1].z), Vector2(tops[i].x, tops[i].z))
		use(Kit.SLAB, Color.WHITE, 0.9, 0.5)
		var l := float(i) * 0.3
		k.quad(S, lows[i + 1], lows[i], tops[i], tops[i + 1], Vector2(l + 0.3, th), Vector2(l, th), Vector2(l, 0), Vector2(l + 0.3, 0))
		k.quad(S, Vector3(p1.x, top - th, p1.y), Vector3(p0.x, top - th, p0.y), lows[i], lows[i + 1], p1, p0, Vector2(lows[i].x, lows[i].z), Vector2(lows[i + 1].x, lows[i + 1].z))
	use(Kit.SLAB, Color.WHITE, 0.9, 0.5)
	k.quad(S, lows[0], Vector3(a.x, top - th, a.y), Vector3(a.x, top, a.y), tops[0], Vector2(0.4, th), Vector2(0, th), Vector2(0, 0), Vector2(0.4, 0))
	k.quad(S, Vector3(b.x, top - th, b.y), lows[STEP], tops[STEP], Vector3(b.x, top, b.y), Vector2(0, th), Vector2(0.4, th), Vector2(0.4, 0), Vector2(0, 0))
	k.small = true
	for i in 7:
		steel(RUST, Color(0.7, 0.7, 0.7), 0.5)
		var t := (float(i) + rng.randf_range(0.2, 0.8)) / 7.0
		var p := tops[int(t * float(STEP))].lerp(lows[int(t * float(STEP))], rng.randf_range(0.3, 0.75))
		var l := rng.randf_range(0.15, 1.05) * (1.0 if rng.randf() < 0.7 else 0.4)
		var d := Vector3(o.x, 0.0, o.y)
		var s := Vector3(-o.y, 0.0, o.x) * rng.randf_range(-0.35, 0.35)
		k.tube(M, PackedVector3Array([p - d * 0.05, p + (d + s * 0.4) * l * 0.5 - Vector3(0.0, 0.05 * l, 0.0), p + (d * 0.82 + s) * l - Vector3(0.0, rng.randf_range(0.1, 0.75) * l, 0.0)]), 0.009, -1.0, 4)
	k.small = false
	for i in 2:
		if rng.randf() < 0.75:
			var p := a.lerp(b, 0.27 + 0.46 * float(i))
			use(Kit.CHAR, Color.WHITE, 0.8, rng.randf())
			var l := rng.randf_range(0.5, 1.9)
			var y := top - th - 0.13
			k.tube(S, PackedVector3Array([Vector3(p.x - o.x * 1.2, y, p.y - o.y * 1.2), Vector3(p.x + o.x * l * 0.6, y - 0.03, p.y + o.y * l * 0.6), Vector3(p.x + o.x * l, y - 0.10 * l, p.y + o.y * l)]), 0.115, 0.03, 5, true)
	if sky(lv, a.x + o.x * 1.5, a.y + o.y * 1.5) > 0.5 or lv == 3:
		for i in STEP:
			if rng.randf() < 0.6:
				k.icicles(lows[i], lows[i + 1], 7.0, 0.55, rng)

# ---- the shell ----

func build() -> void:
	for lv in 4:
		floors(lv)
	for lv in 3:
		_fronts(lv)
		_inside(lv)
	_end()
	_roof()
	_canopy()
	_balcony()
	_stairs()
	_ruin()
	_rooms()
	_yard()

func _tall(keys: Array, lv: int) -> Callable:
	var back := GALE_SOUTH if gale and lv == 2 else 0.0
	return func(x: float) -> float:
		var y := _along(keys, x - back)
		if y > 13.0:
			return 99.0
		return y - float(TOP[lv]) + 0.55 * Kit.soft(x * 1.3 + float(lv) * 17.0, float(keys.size())) + 0.3 * Kit.soft(x * 5.0, 9.0)

func _fronts(lv: int) -> void:
	var y: float = TOP[lv]
	for side: float in [1.0, -1.0]:
		var keys: Array = SOUTH if side > 0.0 else NORTH
		var to := reach(lv, side * 14.0, false)
		var gaps: Array = []
		var x0 := W
		while x0 + (5.0 if side > 0.0 else 4.4) <= to:
			var bay := roundi((x0 - W) / 6.0)
			if side > 0.0:
				if lv == 0 and bay == 4:
					gaps.append([x0 + 1.5, x0 + 4.5, 0.0, 3.4])          # the front door
				elif lv == 1 and bay >= 1 and bay <= 3:
					gaps.append([x0 + 1.4, x0 + 4.6, 0.0, 3.3])          # glass doors onto the balcony
				else:
					gaps.append([x0 + 1.0, x0 + 5.0, 1.0, 3.3])
			elif lv == 0 and bay == 2:
				gaps.append([x0 + 2.0, x0 + 4.4, 0.0, 3.4])              # the back door
			else:
				gaps.append([x0 + 2.0, x0 + 4.0, 1.2, 3.0])
			x0 += 6.0
		var tall := _tall(keys, lv)
		var z := side * 14.85
		k.cell(Vector3(-60.0, 0.0, z))
		var cuts: Array = [-54.0, -42.0, -30.0, -18.0]
		var look := func(x: float, s: float) -> Array:
			if s == side:
				return [Kit.BRICKS if lv == 0 else Kit.RENDER, BRICKY if lv == 0 else PALE, 1.0]
			return [Kit.PLASTER, paint(lv, x, side * 14.0), light(lv, x, side * 13.8)]
		# (a cell at a time, or all of it is drawn whenever any is)
		for e: Array in [[W, -42.0], [-42.0, -18.0], [-18.0, E]]:
			var a: float = e[0]
			var b := minf(e[1], to)
			if b - a < 0.1:
				continue
			k.cell(Vector3((a + b) * 0.5, 0.0, z))
			wall(false, z, a, b, y, gaps, 0.3, tall, look, cuts)
		for g: Array in gaps:
			k.cell(Vector3(g[0], 0.0, z))
			_opening(lv, side, g, minf(tall.call(float(g[0]) - 0.2), tall.call(float(g[1]) + 0.2)))
		_dressing(lv, side, to, tall)

# What is round a hole in the front, and what is left of the window in it.
func _opening(lv: int, side: float, g: Array, high: float) -> void:
	var y: float = TOP[lv]
	var a: float = g[0]
	var b: float = g[1]
	var lo: float = g[2]
	var hi: float = g[3]
	var c := (a + b) * 0.5
	var z := side * 15.0
	if lo > 0.0 and high > lo:
		use(Kit.CONCRETE, GREY * 1.1, 1.0, rng.randf())
		k.box(S, Vector3(b - a + 0.24, 0.10, 0.44), Transform3D(Basis.IDENTITY, Vector3(c, y + lo + 0.03, z - side * 0.08)), 0.015)
		k.ledge(Vector3(a - 0.08, y + lo + 0.08, z + side * 0.02), Vector3(b + 0.08, y + lo + 0.08, z + side * 0.02), 0.26, 0.11 * (1.6 if gale else 1.0), a + y)
	if high > hi + 0.3:
		use(Kit.CONCRETE, GREY, 1.0, rng.randf())
		k.box(S, Vector3(b - a + 0.5, 0.20, 0.08), Transform3D(Basis.IDENTITY, Vector3(c, y + hi + 0.10, z + side * 0.03)), 0.0)
		k.icicles(Vector3(a, y + hi, z + side * 0.05), Vector3(b, y + hi, z + side * 0.05), 5.0, 0.42, rng)
	var bn := burn(c)
	if high < hi - 0.2 or (lv == 0 and lo == 0.0 and side > 0.0):
		return
	if lo == 0.0:
		_glass_doors(a, b, y, hi, side * 14.85, bn)
		return
	_window(a, b, y + lo + 0.08, y + hi, side * 14.85, 2 if side > 0.0 else 1, bn, side)

# A steel window, its panes smoked, cracked, starred with frost, mostly gone.
func _window(a: float, b: float, y0: float, y1: float, z: float, n: int, bn: float, side: float) -> void:
	var gone := smoothstep(0.42, 0.72, bn)
	if rng.randf() < gone * 1.1 - 0.05:
		return
	var skin := func() -> void: steel(RUST if bn > 0.45 else PAINT, Color(0.6, 0.6, 0.6) if bn > 0.45 else FRAME, 0.75, 0.9)
	var bend := bn * 0.10
	skin.call()
	k.beam(M, Vector3(a, y0 + 0.03, z), Vector3(b, y0 + 0.03, z), 0.07, 0.06, 0.006)
	k.beam(M, Vector3(a, y1 - 0.03, z), Vector3(b, y1 - 0.03, z), 0.07, 0.06, 0.006)
	var ym := lerpf(y0, y1, 0.70)
	k.tube(M, PackedVector3Array([Vector3(a, ym, z), Vector3((a + b) * 0.5, ym - bend, z + side * bend * 1.5), Vector3(b, ym, z)]), 0.022, -1.0, 4)
	var xs := PackedFloat32Array()
	for i in n + 2:
		var x := lerpf(a, b, float(i) / float(n + 1))
		xs.append(x)
		k.beam(M, Vector3(x, y0, z), Vector3(x + rng.randf_range(-1.0, 1.0) * bend, y1, z), 0.05, 0.07, 0.006, Vector3.BACK)
	for i in n + 1:
		var mid := (xs[i] + xs[i + 1]) * 0.5
		k.beam(M, Vector3(mid, y0, z), Vector3(mid, ym, z), 0.028, 0.04, 0.0, Vector3.BACK)
		for e: Array in [[xs[i], mid, y0, ym], [mid, xs[i + 1], y0, ym], [xs[i], xs[i + 1], ym, y1]]:
			_pane(float(e[0]) + 0.02, float(e[1]) - 0.02, float(e[2]) + 0.03, float(e[3]) - 0.02, z, rng.randf() * (1.0 + bn * 1.5))

func _pane(a: float, b: float, y0: float, y1: float, z: float, luck: float) -> void:
	steel(GLASS, Color.WHITE, clampf(luck, 0.0, 0.9), 0.9)
	if luck < 0.42:
		for s: float in [-1.0, 1.0]:
			k.quad(M, Vector3(a if s > 0.0 else b, y0, z + s * 0.004), Vector3(b if s > 0.0 else a, y0, z + s * 0.004), Vector3(b if s > 0.0 else a, y1, z + s * 0.004), Vector3(a if s > 0.0 else b, y1, z + s * 0.004),
				Vector2(a, y0), Vector2(b, y0), Vector2(b, y1), Vector2(a, y1))
		return
	if luck > 1.05:
		return
	# what the frame still has hold of, all round it, and a hole through the middle
	var w := b - a
	var t := y1 - y0
	var c := Vector2(lerpf(a, b, rng.randf_range(0.35, 0.65)), lerpf(y0, y1, rng.randf_range(0.42, 0.72)))
	var rim := PackedVector2Array()
	var hole := PackedVector2Array()
	var n := 7 + int(4.0 * (w + t))
	for i in n:
		var s := (float(i) + rng.randf_range(-0.3, 0.3)) / float(n) * 2.0 * (w + t)
		var o := Vector2(a + s, y0) if s < w and s >= 0.0 else (Vector2(b, y0 + s - w) if s < w + t and s >= 0.0 else (Vector2(b - (s - w - t), y1) if s < 2.0 * w + t and s >= 0.0 else Vector2(a, y1 - fposmod(s - 2.0 * w - t, t))))
		rim.append(o.clamp(Vector2(a, y0), Vector2(b, y1)))
		var deep := clampf(0.30 + 0.62 * Kit.soft(float(i) * 1.15 + a * 7.0, y0 * 5.0) + rng.randf_range(-0.10, 0.12) + (0.26 if rng.randf() < 0.22 else 0.0), 0.03, 0.80) * clampf(1.5 - luck, 0.35, 1.0)
		if rng.randf() < luck - 0.62:
			deep = 0.0
		hole.append(o.lerp(c, deep))
	k.small = true
	for i in n:
		var e := (i + 1) % n
		for s: float in [-1.0, 1.0]:
			var p0 := Vector3(rim[i].x, rim[i].y, z + s * 0.004)
			var p1 := Vector3(rim[e].x, rim[e].y, z + s * 0.004)
			var p2 := Vector3(hole[e].x, hole[e].y, z + s * 0.004)
			var p3 := Vector3(hole[i].x, hole[i].y, z + s * 0.004)
			if s > 0.0:
				k.quad(M, p0, p1, p2, p3, rim[i], rim[e], hole[e], hole[i])
			else:
				k.quad(M, p1, p0, p3, p2, rim[e], rim[i], hole[i], hole[e])
	k.small = false

func _glass_doors(a: float, b: float, y: float, hi: float, z: float, bn: float) -> void:
	steel(PAINT, FRAME, 0.7, 0.9)
	k.beam(M, Vector3(a, y + hi - 0.04, z), Vector3(b, y + hi - 0.04, z), 0.08, 0.08, 0.006)
	k.beam(M, Vector3(a, y + 2.55, z), Vector3(b, y + 2.55, z), 0.05, 0.06, 0.006)
	for i in 4:
		var x := lerpf(a + 0.03, b - 0.03, float(i) / 3.0)
		k.beam(M, Vector3(x, y, z), Vector3(x, y + hi, z), 0.05, 0.08, 0.006, Vector3.BACK)
	for i in 3:
		_pane(lerpf(a, b, float(i) / 3.0) + 0.05, lerpf(a, b, float(i + 1) / 3.0) - 0.05, y + 2.58, y + hi - 0.08, z, rng.randf() * (1.0 + bn))
	# one leaf hung open, the other off
	var x := lerpf(a, b, 1.0 / 3.0)
	var o := Transform3D(Basis(Vector3.UP, 1.25), Vector3(x, y, z - 0.03))
	for e: Array in [[0.0, 0.0, 0.0, 2.5], [1.0, 0.0, 1.0, 2.5]]:
		k.beam(M, o * Vector3(e[0], e[1] + 0.02, 0.0), o * Vector3(e[2], e[3], 0.0), 0.045, 0.05, 0.004, Vector3.BACK)
	for yy: float in [0.05, 0.85, 2.48]:
		k.beam(M, o * Vector3(0.0, yy, 0.0), o * Vector3(1.0, yy, 0.0), 0.05, 0.045, 0.004)

# Bands of concrete at each floor, dark boards between the windows, pipes.
func _dressing(lv: int, side: float, to: float, tall: Callable) -> void:
	var z := side * 15.0
	var y: float = TOP[lv]
	if lv > 0:
		var x := W - 0.12
		while x < to - 0.3:
			var l := minf(6.0, to - x)
			k.cell(Vector3(x, 0.0, z))
			use(Kit.CONCRETE, GREY * 1.08, 1.0, rng.randf())
			k.box(S, Vector3(l, 0.40, 0.14), Transform3D(Basis.IDENTITY, Vector3(x + l * 0.5, y - 0.17, z + side * 0.05)), 0.015)
			k.icicles(Vector3(x, y - 0.37, z + side * 0.10), Vector3(x + l, y - 0.37, z + side * 0.10), 2.2, 0.34, rng)
			k.ledge(Vector3(x, y + 0.03, z + side * 0.06), Vector3(x + l, y + 0.03, z + side * 0.06), 0.12, 0.06, x)
			x += l
	else:
		# its foot: fieldstone, snow banked against it
		var x := W
		while x < E - 0.5:
			var skip := (side > 0.0 and x > -42.5 and x < -36.5) or (side < 0.0 and x > -54.5 and x < -48.5)
			var h := minf(0.72, float(tall.call(x + 1.5)))
			if not skip and h > 0.2:
				k.cell(Vector3(x, 0.0, z))
				use(Kit.FIELDSTONE, Color(0.50, 0.47, 0.43), 1.0, rng.randf())
				k.box(S, Vector3(3.0, h + 0.3, 0.16), Transform3D(Basis.IDENTITY, Vector3(x + 1.5, 0.3 + (h - 0.3) * 0.5 - 0.0, z + side * 0.06)), 0.02)
			x += 3.0
	var i := 0
	var x0 := W
	while x0 < to - 0.4:
		var a := x0 - 0.86 if side > 0.0 else x0 - 1.8
		var b := x0 + 0.86 if side > 0.0 else x0 + 1.8
		a = maxf(a, W + 0.05)
		b = minf(b, to - 0.05)
		if lv > 0 and float(tall.call(x0)) > 3.7 and float(tall.call(b)) > 3.7:
			k.cell(Vector3(x0, 0.0, z))
			var xx := a
			while xx < b - 0.05:
				var w := minf(0.19, b - xx)
				if rng.randf() > 0.05 + burn(xx) * 0.5:
					use(Kit.CHAR if burn(xx) > 0.5 else Kit.CLADDING, STAIN * rng.randf_range(0.78, 1.15), 1.0, rng.randf())
					var l := 3.72 * (1.0 if rng.randf() > burn(xx) * 0.9 else rng.randf_range(0.35, 0.9))
					k.box(S, Vector3(w - 0.014, l, 0.035), Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.004, 0.004)), Vector3(xx + w * 0.5, y + 3.80 - l * 0.5, z + side * 0.018)), 0.0)
				xx += w
		x0 += 6.0
		i += 1
	if lv == 0:
		for x: float in ([-65.4, -47.6] if side > 0.0 else [-65.4, -43.0]):
			k.cell(Vector3(x, 0.0, z))
			steel(PAINT, Color(0.20, 0.21, 0.20), 0.6)
			var up := 12.3 if side < 0.0 or x < -60.0 else 9.2
			k.rod(M, Vector3(x, 0.35, z + side * 0.20), Vector3(x, up, z + side * 0.20), 0.055, -1.0, 8)
			k.rod(M, Vector3(x, 0.35, z + side * 0.20), Vector3(x + 0.05, 0.22, z + side * 0.42), 0.055, -1.0, 8)
			for q in int(up / 2.1):
				k.box(M, Vector3(0.16, 0.05, 0.16), Transform3D(Basis.IDENTITY, Vector3(x, 1.4 + 2.1 * float(q), z + side * 0.16)), 0.005)
			k.box(M, Vector3(0.24, 0.22, 0.20), Transform3D(Basis.IDENTITY, Vector3(x, up, z + side * 0.20)), 0.02)
			k.icicles(Vector3(x, 0.24, z + side * 0.42), Vector3(x + 0.08, 0.24, z + side * 0.42), 40.0, 0.12, rng)

# The corridor down the middle, the rooms either side of it.
func _inside(lv: int) -> void:
	var y: float = TOP[lv]
	var ri: float = [-24.0, -27.0, -39.0][lv]
	var full: float = [-29.0, -35.5, -46.0][lv]
	var foot: float = [1.7, 1.2, 1.0][lv]
	var ends := func(x: float) -> float:
		if x < full:
			return 99.0
		return lerpf(4.3, foot, clampf((x - full) / (ri - full), 0.0, 1.0)) + 0.6 * Kit.soft(x * 1.7, float(lv) * 9.0)
	for side: float in [-1.0, 1.0]:
		var gaps: Array = []
		for c: float in [-60.0, -48.0, -36.0, -27.0]:
			if lv == 0 and side > 0.0 and c == -36.0:
				gaps.append([-41.0, -31.0, 0.0, 3.4])                    # the living room: open to the hall
			elif c + 1.2 < ri:
				gaps.append([c - 1.2, c + 1.2, 0.0, 3.2])
		var z := side * 4.0
		var look := func(x: float, s: float) -> Array:
			var zz := z + s * 0.6
			return [Kit.PLASTER, paint(lv, x, zz + s), light(lv, x, zz)]
		for e: Array in [[W + 0.4, -42.0], [-42.0, ri]]:
			if float(e[1]) - float(e[0]) < 0.1:
				continue
			k.cell(Vector3((float(e[0]) + float(e[1])) * 0.5, 0.0, z))
			wall(false, z, e[0], e[1], y, gaps, 0.2, ends, look, [-54.0, -42.0, -30.0])
		for g: Array in gaps:
			if float(ends.call(g[1])) > 3.5:
				_casing(false, z, g, y, 0.2)
	for cx: float in [-54.0, -42.0, -30.0]:
		if cx >= ri:
			continue
		var worn := 0.0 if cx < -50.0 else (0.0 if cx < -40.0 and lv < 2 else 1.0)
		var tall := func(z: float) -> float:
			if worn == 0.0:
				return 99.0
			var over := covered(lv, cx, z, gale)
			return (3.7 if over else 2.1) + 1.5 * Kit.soft(z * 0.9 + cx, float(lv) * 5.0) + 0.5 * Kit.soft(z * 4.0, cx)
		var look := func(z: float, s: float) -> Array:
			return [Kit.PLASTER, paint(lv, cx + s, z), light(lv, cx + s * 0.6, z)]
		k.cell(Vector3(cx, 0.0, -9.0))
		wall(true, cx, N + 0.3, -4.1, y, [[-10.6, -8.4, 0.0, 3.2]], 0.2, tall, look)
		_casing(true, cx, [-10.6, -8.4, 0.0, 3.2], y, 0.2, float(tall.call(-9.5)))
		var south: Array = [[6.0, 12.0, 0.0, 3.4]] if lv == 0 and cx == -42.0 else [[8.4, 10.6, 0.0, 3.2]]
		var from := 4.1
		if lv == 1 and cx == -30.0:
			# (the second floor's slab came down through this one: it stood across the way up it)
			from = 9.0
			south = []
		k.cell(Vector3(cx, 0.0, 9.0))
		wall(true, cx, from, F - 0.3, y, south, 0.2, tall, look)
		if not south.is_empty():
			_casing(true, cx, south[0], y, 0.2, float(tall.call(float(south[0][0]))))

# A doorway's casing, painted once; charred where the fire came through it.
func _casing(by_z: bool, where: float, g: Array, y: float, thick: float, high := 9.0) -> void:
	if high < 3.5:
		return
	var a: float = g[0]
	var b: float = g[1]
	var hi: float = g[3]
	var x := where if by_z else (a + b) * 0.5
	var p := func(s: float, up: float, out: float) -> Vector3: return Vector3(where + out, y + up, s) if by_z else Vector3(s, y + up, where + out)
	for side: float in [-1.0, 1.0]:
		var out := side * (thick * 0.5 + 0.012)
		timber(Color(0.60, 0.58, 0.52), x, 0.55)
		var up := Vector3.RIGHT if by_z else Vector3.BACK
		for s: float in [a - 0.05, b + 0.05]:
			if rng.randf() > burn(x) * 0.5:
				k.beam(S, p.call(s, 0.0, out), p.call(s, hi + 0.10, out), 0.11, 0.03, 0.006, up)
		if rng.randf() > burn(x) * 0.6:
			k.beam(S, p.call(a - 0.10, hi + 0.05, out), p.call(b + 0.10, hi + 0.05, out), 0.038, 0.11, 0.006)      # (proud of the two it lies on: in one plane with them, their corners flickered)

# The west end: fieldstone from the ground to the roof, a slit of a window
# either side of the chimney, the hearth in it on the two lower floors.
func _end() -> void:
	k.cell(Vector3(-66.0, 0.0, 0.0))
	for lv in 3:
		var y: float = TOP[lv]
		var gaps: Array = [[-12.0, -10.6, 1.2, 3.0], [10.6, 12.0, 1.2, 3.0]]
		var look := func(z: float, s: float) -> Array:
			if s < 0.0:
				return [Kit.FIELDSTONE, Color(0.56, 0.52, 0.47), 1.0]
			return [Kit.PLASTER, paint(lv, -64.0, z), light(lv, -65.0, z)]
		wall(true, W + 0.2, N, F, y, gaps, 0.4, func(_z: float) -> float: return 99.0, look, [-4.0, 4.0])
		for g: Array in gaps:
			steel(PAINT, FRAME, 0.7, 0.9)
			for z: float in [float(g[0]) + 0.03, 0.5 * (float(g[0]) + float(g[1])), float(g[1]) - 0.03]:
				k.beam(M, Vector3(W + 0.2, y + 1.2, z), Vector3(W + 0.2, y + 3.0, z), 0.05, 0.05, 0.005)
			k.ledge(Vector3(W + 0.13, y + 1.2, g[0]), Vector3(W + 0.13, y + 1.2, g[1]), 0.24, 0.10, y)
	# the chimney
	use(Kit.FIELDSTONE, Color(0.52, 0.485, 0.44), 1.0, 0.33)
	k.box(S, Vector3(1.8, 14.6, 3.4), Transform3D(Basis.IDENTITY, Vector3(W - 0.9, 7.3, HEARTH)), 0.05)
	solid(Vector3(1.8, 14.6, 3.4), Transform3D(Basis.IDENTITY, Vector3(W - 0.9, 7.3, HEARTH)))
	use(Kit.CONCRETE, GREY, 1.0, 0.6)
	k.box(S, Vector3(2.1, 0.22, 3.7), Transform3D(Basis.IDENTITY, Vector3(W - 0.9, 14.68, HEARTH)), 0.03)
	for z: float in [HEARTH - 0.8, HEARTH + 0.8]:
		use(Kit.BRICKS, Color(0.50, 0.30, 0.22), 1.0, 0.2)
		k.cyl(S, 0.27, 0.22, 0.7, Transform3D(Basis.IDENTITY, Vector3(W - 0.9, 15.1, z)), 12)
	k.pillow(Transform3D(Basis.IDENTITY, Vector3(W - 0.9, 14.79, HEARTH)), 2.0, 3.6, 0.16, 4.0)
	for lv in 2:
		var y: float = TOP[lv]
		var x := W + 0.85
		for e: Array in [[Vector3(0.9, 3.1, 0.90), Vector3(x, y + 1.55, HEARTH - 1.25)], [Vector3(0.9, 3.1, 0.90), Vector3(x, y + 1.55, HEARTH + 1.25)], [Vector3(0.9, 1.90, 1.60), Vector3(x, y + 2.15, HEARTH)]]:
			use(Kit.FIELDSTONE, Color(0.52, 0.48, 0.43), 0.42, 0.61)
			k.box(S, e[0], Transform3D(Basis.IDENTITY, e[1]), 0.03)
		solid(Vector3(0.9, 3.1, 3.4), Transform3D(Basis.IDENTITY, Vector3(x, y + 1.55, HEARTH)))
		steel(TRIM, Color(0.012, 0.011, 0.011), 0.5, 0.2)
		k.quad(M, Vector3(W + 0.42, y, HEARTH + 0.8), Vector3(W + 0.42, y, HEARTH - 0.8), Vector3(W + 0.42, y + 1.2, HEARTH - 0.8), Vector3(W + 0.42, y + 1.2, HEARTH + 0.8))
		use(Kit.CONCRETE, GREY * 0.7, 0.4, 0.2)
		k.box(S, Vector3(1.5, 0.10, 3.6), Transform3D(Basis.IDENTITY, Vector3(W + 1.0, y + 0.05, HEARTH)), 0.02)
		timber(OAK * 0.8, -65.0, 0.45)
		k.box(S, Vector3(0.36, 0.16, 3.7), Transform3D(Basis.IDENTITY, Vector3(W + 1.42, y + 1.48, HEARTH)), 0.02)

# The roof: felt under a night's snow, deep eaves round what is left of it, the
# rafters burnt off where it ends.
func _roof() -> void:
	var y: float = TOP[3]
	var far := -42.0 + (GALE_BACK if gale else 0.0)
	var x := W - 1.8
	while x < far:
		var l := minf(4.0, far - x)
		for e: Array in [[F + 0.9, 1.8, 14.0], [N - 0.8, 1.6, -14.0]]:
			var to := reach(3, e[2], gale)
			var ll := minf(l, to - x)
			if ll < 0.2:
				continue
			var z: float = e[0]
			var wide: float = e[1]
			var s := signf(z)
			k.cell(Vector3(x, 0.0, z))
			use(Kit.BOARD, Color(0.50, 0.44, 0.36), 0.62, 0.3)
			k.box(S, Vector3(ll, 0.20, wide), Transform3D(Basis.IDENTITY, Vector3(x + ll * 0.5, y - 0.13, z)), 0.0)
			use(Kit.CHAR if burn(x) > 0.36 else Kit.TIMBER, STAIN, 1.0, rng.randf())
			k.box(S, Vector3(ll, 0.32, 0.07), Transform3D(Basis.IDENTITY, Vector3(x + ll * 0.5, y - 0.12, z + s * wide * 0.5)), 0.01)
			k.icicles(Vector3(x, y - 0.27, z + s * wide * 0.5), Vector3(x + ll, y - 0.27, z + s * wide * 0.5), 6.0, 0.85, rng)
		x += l
	k.cell(Vector3(W - 1.0, 0.0, 0.0))
	use(Kit.BOARD, Color(0.50, 0.44, 0.36), 0.62, 0.3)
	k.box(S, Vector3(1.8, 0.20, F - N), Transform3D(Basis.IDENTITY, Vector3(W - 0.9, y - 0.13, 0.0)), 0.0)
	use(Kit.TIMBER, STAIN, 1.0, 0.4)
	k.box(S, Vector3(0.07, 0.32, F - N + 3.4), Transform3D(Basis.IDENTITY, Vector3(W - 1.8, y - 0.12, 0.1)), 0.01)
	k.icicles(Vector3(W - 1.8, y - 0.27, N - 1.5), Vector3(W - 1.8, y - 0.27, F + 1.7), 5.0, 0.8, rng)
	# what lies on it
	var deep := func(px: float, pz: float) -> float:
		var in_ := minf(minf(px - (W - 1.86), (F + 1.86) - pz), pz - (N - 1.66))
		for q: Vector2 in [Vector2(0.55, 0.0), Vector2(0.0, 0.55), Vector2(0.0, -0.55), Vector2(-0.55, 0.0)]:
			var c := Vector2(clampf(px + q.x, W + 0.05, 0.0), clampf(pz + q.y, N + 0.05, F - 0.05))
			if not stands(3, c.x, c.y, gale):
				in_ = minf(in_, 0.12)
		return (0.30 if not gale else 0.42) * smoothstep(0.0, 0.55, in_) * (0.85 + 0.7 * Kit.soft(px * 0.55, pz * 0.55)) - 0.03
	k.of(0.0, 0.2)
	k.col = Color(1, 1, 1, 1)
	for j in range(-2, 17):
		for i in range(-1, 13):
			var x0 := W + float(i) * 2.0
			var z0 := float(j) * 2.0 - 13.0 - 2.0
			var xc := x0 + 1.0
			var zc := z0 + 1.0
			if xc > far + 1.0 or zc > F + 1.9 or zc < N - 1.7:
				continue
			var cx := clampf(xc, W + 0.05, 0.0)
			var cz := clampf(zc, N + 0.05, F - 0.05)
			if not stands(3, cx, cz, gale) and not stands(3, cx - 1.0, cz, gale):
				continue
			var rows: Array = []
			var ends := minf(far + 0.4, reach(3, cz, gale) + 0.35)
			for q in range(4, -1, -1):
				var row := PackedVector3Array()
				for e in 5:
					var p := Vector2(clampf(x0 + float(e) * 0.5, W - 1.86, ends), clampf(z0 + float(q) * 0.5, N - 1.66, F + 1.86))
					row.append(Vector3(p.x, y + float(deep.call(p.x, p.y)), p.y))
				rows.append(row)
			k.cell(Vector3(xc, 0.0, zc))
			k.grid(Kit.SNOW, rows)
	# a couple of vents, a flue
	for e: Array in [[-58.0, -6.0], [-52.0, 9.0], [-61.5, 7.5]]:
		if not stands(3, e[0], e[1], gale):
			continue
		k.cell(Vector3(e[0], 0.0, e[1]))
		steel(GALV, Color(0.40, 0.41, 0.41), 0.6)
		k.cyl(M, 0.16, 0.16, 1.1, Transform3D(Basis.IDENTITY, Vector3(e[0], y + 0.45, e[1])), 10)
		k.cyl(M, 0.29, 0.10, 0.18, Transform3D(Basis.IDENTITY, Vector3(e[0], y + 1.10, e[1])), 10)

# Over the front door: a thin slab on two pairs of steel legs.
func _canopy() -> void:
	k.cell(Vector3(-39.0, 0.0, 18.0))
	var top := 4.06
	if gale:
		# (torn off its legs and thrown down the front, one of them bent over with it)
		_leg(Vector3(-42.0, 0.0, 20.8), 3.85)
		_leg(Vector3(-36.0, 0.0, 20.8), 1.5)
		steel(PAINT, FRAME * 0.7, 0.6)
		k.rod(M, Vector3(-36.0, 1.5, 20.8), Vector3(-38.0, 2.1, 20.9), 0.07, -1.0, 9, true)
		for e: Array in [[Vector3(3.6, 0.20, 3.0), at(-46.6, 0.20, 17.4, 0.24), 0.05], [Vector3(2.4, 0.20, 2.0), at(-51.4, 0.16, 17.2, -0.56), -0.04]]:
			var xf: Transform3D = (e[1] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, e[2]), Vector3.ZERO)
			block(Kit.CONCRETE, GREY, e[0], xf, 1.0, false)
			k.pillow(xf.translated_local(Vector3(0.0, 0.10, 0.0)), (e[0] as Vector3).x, (e[0] as Vector3).z, 0.3, 3.0)
		return
	use(Kit.CONCRETE, GREY * 1.05, 1.0, 0.4)
	k.box(S, Vector3(7.0, 0.20, 6.2), Transform3D(Basis.IDENTITY, Vector3(-39.0, 3.96, 18.1)), 0.02)
	solid(Vector3(7.0, 0.22, 6.2), Transform3D(Basis.IDENTITY, Vector3(-39.0, 3.95, 18.1)))
	use(Kit.BOARD, STAIN, 0.55, 0.4)
	k.quad(S, Vector3(-42.4, 3.855, 15.1), Vector3(-35.6, 3.855, 15.1), Vector3(-35.6, 3.855, 21.1), Vector3(-42.4, 3.855, 21.1), Vector2(0, 0), Vector2(6.8, 0), Vector2(6.8, 6.0), Vector2(0, 6.0))
	steel(PAINT, FRAME * 0.8, 0.6)
	k.box(M, Vector3(7.06, 0.26, 0.06), Transform3D(Basis.IDENTITY, Vector3(-39.0, 3.95, 21.2)), 0.01)
	for s: float in [-1.0, 1.0]:
		k.box(M, Vector3(0.06, 0.26, 6.2), Transform3D(Basis.IDENTITY, Vector3(-39.0 + s * 3.5, 3.95, 18.1)), 0.01)
		_leg(Vector3(-39.0 + s * 3.0, 0.0, 20.8), 3.85)
		k.icicles(Vector3(-39.0 + s * 3.5, 3.82, 15.2), Vector3(-39.0 + s * 3.5, 3.82, 21.2), 4.0, 0.6, rng)
	k.icicles(Vector3(-42.5, 3.82, 21.22), Vector3(-35.5, 3.82, 21.22), 6.5, 0.75, rng)
	k.pillow(Transform3D(Basis.IDENTITY, Vector3(-39.0, top, 18.15)), 6.95, 6.0, 0.26, 7.0, 0.06)

func _leg(p: Vector3, h: float) -> void:
	steel(PAINT, FRAME * 0.7, 0.6)
	k.rod(M, p, p + Vector3(0.0, h, 0.0), 0.075, -1.0, 10)
	k.cyl(M, 0.16, 0.16, 0.05, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.06, 0.0)), 10)
	fk.collide_cyl(0.08, h, Transform3D(Basis.IDENTITY, p + Vector3(0.0, h * 0.5, 0.0)), "steel")

func _balcony() -> void:
	k.cell(Vector3(-51.0, 0.0, 16.0))
	use(Kit.CONCRETE, GREY * 1.05, 1.0, 0.5)
	k.box(S, Vector3(18.0, 0.28, 2.6), Transform3D(Basis.IDENTITY, Vector3(-51.0, 4.35, 16.3)), 0.02)
	solid(Vector3(18.0, 0.3, 2.6), Transform3D(Basis.IDENTITY, Vector3(-51.0, 4.35, 16.3)))
	k.icicles(Vector3(-60.0, 4.21, 17.58), Vector3(-42.0, 4.21, 17.58), 5.0, 0.7, rng)
	for x: float in [-59.0, -53.0, -47.0, -43.0]:
		steel(RUST, Color(0.55, 0.55, 0.55), 0.6)
		k.beam(M, Vector3(x, 3.55, 15.05), Vector3(x, 4.20, 17.3), 0.08, 0.10, 0.006)
	k.ledge(Vector3(-59.6, 4.49, 17.25), Vector3(-42.4, 4.49, 17.25), 0.55, 0.13 if not gale else 0.3, 3.0)
	rail(Vector3(-60.0, 4.5, 17.5), Vector3(-50.5, 4.5, 17.5), true)
	rail(Vector3(-48.5, 4.5, 17.5), Vector3(-42.0, 4.5, 17.5), true)
	rail(Vector3(-60.0, 4.5, 15.0), Vector3(-60.0, 4.5, 17.5), true)
	rail(Vector3(-42.0, 4.5, 15.0), Vector3(-42.0, 4.5, 17.5), true)
	# (the length of it that went, hung by one end)
	steel(RUST, Color(0.6, 0.6, 0.6), 0.6)
	k.tube(M, PackedVector3Array([Vector3(-50.5, 5.5, 17.5), Vector3(-50.0, 4.9, 17.9), Vector3(-49.3, 3.6, 18.1)]), 0.024, -1.0, 6)
	k.tube(M, PackedVector3Array([Vector3(-50.5, 5.0, 17.5), Vector3(-50.1, 4.3, 17.8), Vector3(-49.7, 3.2, 17.95)]), 0.012, -1.0, 5)

# A rail on a floor from a to b, thin steel, solid to the hip.
func rail(a: Vector3, b: Vector3, snowy := false) -> void:
	var d := b - a
	var l := d.length()
	steel(PAINT, FRAME * 0.75, 0.7)
	for e: Array in [[1.0, 0.024], [0.68, 0.011], [0.40, 0.011], [0.14, 0.011]]:
		k.rod(M, a + Vector3(0.0, e[0], 0.0), b + Vector3(0.0, e[0], 0.0), e[1], -1.0, 6)
	var n := maxi(1, ceili(l / 1.5))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		k.beam(M, p, p + Vector3(0.0, 1.0, 0.0), 0.045, 0.02, 0.0, d.normalized())
	if snowy:
		k.ledge(a + Vector3(0.0, 1.02, 0.0), b + Vector3(0.0, 1.02, 0.0), 0.05, 0.055, a.x + b.z, 0.01)
	solid(Vector3(0.1, 1.05, l), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (a + b) * 0.5 + Vector3(0.0, 0.52, 0.0)), "steel")

# ---- the stairs, and the slabs that have come down where there were none ----

const SINK := 0.15             # (main.gd STAIR_SINK: what is stood on meets the landing flush)
func _walk_up(foot: Vector3, top: Vector3, width: float, thick: float, sink: float) -> void:
	var d := top - foot
	var bs := Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0.0))
	solid(Vector3(width, thick, d.length() + 0.6), Transform3D(bs, foot + d * 0.5 - d.normalized() * 0.3 - Vector3(0.0, sink, 0.0)))
	for i in range(1, 8):
		var h := d.y * float(i) / 8.0 - 0.25
		if h > 0.05:
			var c := foot + Vector3(d.x, 0.0, d.z) * ((float(i) + 0.5) / 8.0)
			solid(Vector3(width - 0.1, h, Vector2(d.x, d.z).length() / 8.0 + 0.02), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(c.x, foot.y + h * 0.5, c.z)))

func _stairs() -> void:
	_flight(Vector3(-39.6, 0.3, -1.5), Vector3(-51.0, 4.5, -1.5), 2.8, 0)
	_flight(Vector3(-50.6, 4.5, 1.5), Vector3(-63.0, 8.7, 1.5), 2.8, 1)
	k.cell(Vector3(-45.0, 0.0, 0.0))
	rail(Vector3(-51.0, 4.5, 0.06), Vector3(-39.0, 4.5, 0.06))
	rail(Vector3(-51.0, 4.5, -3.06), Vector3(-39.0, 4.5, -3.06))
	rail(Vector3(-38.94, 4.5, -3.0), Vector3(-38.94, 4.5, 0.0))
	k.cell(Vector3(-57.0, 0.0, 0.0))
	rail(Vector3(-63.0, 8.7, -0.06), Vector3(-51.0, 8.7, -0.06))
	rail(Vector3(-63.0, 8.7, 3.06), Vector3(-51.0, 8.7, 3.06))
	rail(Vector3(-50.94, 8.7, 0.0), Vector3(-50.94, 8.7, 3.0))
	_fallen(Vector3(-10.5, 0.3, -6.0), Vector3(-24.0, 4.5, -6.0), 5.6, 0)
	_fallen(Vector3(-26.0, 4.5, 6.0), Vector3(-36.0, 8.7, 6.0), 5.4, 1)

func _flight(foot: Vector3, top: Vector3, width: float, lv: int) -> void:
	flights.append([foot, top, width, "stair"])
	_walk_up(foot, top, width, 0.3, SINK)
	k.cell((foot + top) * 0.5)
	var d := top - foot
	var n := roundi(d.y / 0.175)
	var run := Vector3(d.x, 0.0, d.z) / float(n)
	var rise := d.y / float(n)
	var dir := run.normalized()
	var side := dir.cross(Vector3.UP) * width * 0.5
	for i in n:
		var p := foot + run * float(i) + Vector3(0.0, rise * float(i), 0.0)
		var q := p + Vector3(0.0, rise, 0.0)
		var open := light(lv, p.x, p.z)
		use(Kit.TERRAZZO, Color(0.50, 0.47, 0.41), open, 0.2)
		k.quad(S, q - side, q + side, q + side + run, q - side + run, Vector2(0, 0), Vector2(width, 0), Vector2(width, 0.4), Vector2(0, 0.4))
		use(Kit.CONCRETE, GREY * 0.9, open * 0.85, 0.2)
		k.quad(S, p - side, p + side, q + side, q - side, Vector2(0, rise), Vector2(width, rise), Vector2(width, 0), Vector2(0, 0))
		var l := float(i) * run.length()
		use(Kit.PLASTER, paint(lv, p.x, 0.0), open, 0.3)
		var down := Vector3(0.0, foot.y - q.y, 0.0)
		k.quad(S, q + side + down, q + side + run + down, q + side + run, q + side, Vector2(l, -down.y), Vector2(l + run.length(), -down.y), Vector2(l + run.length(), 0), Vector2(l, 0))
		k.quad(S, q - side + run + down, q - side + down, q - side, q - side + run, Vector2(l + run.length(), -down.y), Vector2(l, -down.y), Vector2(l, 0), Vector2(l + run.length(), 0))
		# a strip of brass let into each tread's edge
		k.small = true
		steel(BRIGHT, Color(0.42, 0.33, 0.18), 0.5, open)
		k.box(M, Vector3(width - 0.1, 0.012, 0.035), Transform3D(Basis(side.normalized(), Vector3.UP, side.normalized().cross(Vector3.UP)), q + dir * 0.03), 0.0)
		k.small = false
	for s: float in [-1.0, 1.0]:
		var o := side * s * 0.95
		steel(PAINT, FRAME * 0.75, 0.6, 0.6)
		k.rod(M, foot + o + Vector3(0.0, 1.0, 0.0), top + o + Vector3(0.0, 1.0, 0.0), 0.026, -1.0, 7)
		for i in range(0, n, 2):
			var p := foot + o + run * (float(i) + 0.5) + Vector3(0.0, rise * float(i + 1), 0.0)
			k.rod(M, p, p + Vector3(0.0, 1.0 - rise * 0.5, 0.0), 0.011, -1.0, 5)

# A floor come down at one end and still up at the other: the way up from the
# rubble. What was under it is heaped there.
func _fallen(foot: Vector3, top: Vector3, width: float, lv: int) -> void:
	flights.append([foot, top, width, "est_ramp"])
	var d := top - foot
	var flat := Vector2(d.x, d.z).length()
	var bs := Basis.from_euler(Vector3(-atan2(d.y, flat), atan2(d.x, d.z), 0.0))
	solid(Vector3(width, 0.32, d.length() + 0.4), Transform3D(bs, foot + d * 0.5 - Vector3(0.0, 0.16, 0.0)))
	for i in range(1, 8):
		var h := d.y * float(i) / 8.0 - 0.25
		if h > 0.05:
			var c := foot + Vector3(d.x, 0.0, d.z) * ((float(i) + 0.5) / 8.0)
			solid(Vector3(width - 0.4, h, flat / 8.0 + 0.02), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(c.x, foot.y + h * 0.5, c.z)))
	k.cell((foot + top) * 0.5)
	var dir := d.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	# cracked across in four, each a hair out from the next
	var at_ := func(t: float, s: float, out := 0.0) -> Vector3: return foot + d * t + side * s + up * out
	var parts := [0.0, 0.23, 0.52, 0.78, 1.0]
	for i in 4:
		var t0: float = parts[i]
		var t1: float = parts[i + 1]
		var lift: float = [0.0, 0.012, -0.004, 0.008][i]
		var u := underfoot(lv + 1, -40.0, -8.0 if lv == 0 else 8.0)
		const AC := 8
		var hw := width * 0.5
		var es := PackedFloat32Array()
		for s: float in [-1.0, 1.0]:
			for q in 5:
				es.append(s * (hw + 0.06 + 0.42 * (0.5 + 0.5 * Kit.soft(t0 * 40.0 + float(q) * 1.7, s * 9.0 + float(lv)))))
		for q in 4:
			var a := lerpf(t0 + 0.004, t1 - 0.004, float(q) / 4.0)
			var b := lerpf(t0 + 0.004, t1 - 0.004, float(q + 1) / 4.0)
			use(u[0], u[1], 0.96, 0.2 + 0.1 * float(i))
			var p0: Vector3 = at_.call(a, es[q], lift)
			var p1: Vector3 = at_.call(a, es[q + 5], lift)
			var p2: Vector3 = at_.call(b, es[q + 6], lift)
			var p3: Vector3 = at_.call(b, es[q + 1], lift)
			k.quad(S, p0, p1, p2, p3, Vector2(a * d.length(), es[q]), Vector2(a * d.length(), es[q + 5]), Vector2(b * d.length(), es[q + 6]), Vector2(b * d.length(), es[q + 1]))
			use(Kit.SLAB, Color.WHITE, 0.9, 0.4)
			var dn := up * -0.30
			k.quad(S, p1 + dn, p2 + dn, p2, p1, Vector2(0, 0.3), Vector2(1, 0.3), Vector2(1, 0), Vector2(0, 0))
			k.quad(S, p3 + dn, p0 + dn, p0, p3, Vector2(0, 0.3), Vector2(1, 0.3), Vector2(1, 0), Vector2(0, 0))
			k.quad(S, p1 + dn, p0 + dn, p3 + dn, p2 + dn, Vector2(width, 0), Vector2(0, 0), Vector2(0, 1), Vector2(width, 1))
			if q == 0:
				k.quad(S, p0 + dn, p1 + dn, p1, p0, Vector2(0, 0.3), Vector2(width, 0.3), Vector2(width, 0), Vector2(0, 0))
			if q == 3:
				k.quad(S, p2 + dn, p3 + dn, p3, p2, Vector2(0, 0.3), Vector2(width, 0.3), Vector2(width, 0), Vector2(0, 0))
	var under := up * -0.20
	var hw_ := width * 0.5
	k.quad(S, at_.call(0.01, -hw_) + under, at_.call(0.01, hw_) + under, at_.call(0.99, hw_) + under, at_.call(0.99, -hw_) + under, Vector2(0, 0), Vector2(width, 0), Vector2(width, d.length()), Vector2(0, d.length()))
	# its iron, and the heap under its sides
	k.small = true
	for i in 16:
		steel(RUST, Color(0.7, 0.7, 0.7), 0.5)
		var s := 1.0 if i % 2 == 0 else -1.0
		var p: Vector3 = at_.call(rng.randf_range(0.05, 0.97), s * (width * 0.5 + 0.1), -0.15)
		var l := rng.randf_range(0.3, 1.0)
		k.tube(M, PackedVector3Array([p, p + side * s * l * 0.6, p + side * s * l + Vector3(0.0, -l * rng.randf_range(0.1, 0.6), 0.0) + dir * rng.randf_range(-0.2, 0.2)]), 0.009, -1.0, 4)
	k.small = false
	var last: Array = []
	for s: float in [-1.0, 1.0]:
		var rows: Array = []
		for q in 13:
			var t := float(q) / 12.0
			var row := PackedVector3Array()
			var high: Vector3 = at_.call(t, s * (width * 0.5 - 0.15), -0.28)
			for e in 5:
				var r := float(e) / 4.0
				var out := r * (0.35 + 0.95 * t) * (1.0 + 0.6 * Kit.soft(t * 9.0, s * 7.0))
				row.append(Vector3(high.x, lerpf(maxf(high.y, foot.y), foot.y - 0.05, pow(r, 0.8)) + (0.22 * Kit.soft(t * 21.0, r * 5.0 + s) if e > 0 and e < 4 else 0.0) * t, high.z) + side * s * out)
			rows.append(row)
		last.append(rows[12])
		if s < 0.0:
			rows.reverse()
		use(Kit.BROKEN, Color.WHITE, 0.75, 0.5)
		k.grid(S, rows)
		for q in 16:
			var t := pow(rng.randf(), 0.7)
			var c: Vector3 = at_.call(t, s * (width * 0.5 + rng.randf_range(0.1, 0.9) * (0.4 + t)), 0.0)
			lump(Vector3(c.x, foot.y + rng.randf_range(0.0, 0.45) * maxf(c.y - foot.y - 0.4, 0.0), c.z), rng.randf_range(0.16, 0.42), 0.8)

	# ...and under its high end, from the one side's to the other's
	var shut: Array = []
	var on := Vector3(d.x, 0.0, d.z).normalized()
	for e in 5:
		var row := PackedVector3Array()
		var r := float(e) / 4.0
		for q in 9:
			var a := float(q) / 8.0
			row.append((last[0][e] as Vector3).lerp(last[1][e], a) + on * (0.05 + 0.40 * r) * (1.0 + 0.7 * Kit.soft(a * 6.0, r * 4.0 + float(lv) * 3.0)) * minf(1.0, 4.0 * minf(a, 1.0 - a)))
		shut.append(row)
	use(Kit.BROKEN, Color.WHITE, 0.55, 0.5)
	k.grid(S, shut)

# A piece of the house, whatever way up it fell.
func lump(p: Vector3, s: float, open := 1.0) -> void:
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
	var what := rng.randf()
	if what < 0.40:
		use(Kit.BROKEN, Color.WHITE, open, rng.randf())
		k.box(S, Vector3(s * 1.4, s * 0.72, s * 0.8), Transform3D(turn, p), 0.02)
	elif what < 0.72:
		use(Kit.SLAB, Color.WHITE, open, rng.randf())
		k.put(S, Kit.stones()[rng.randi() % Kit.LUMPS], Transform3D(turn * Basis.from_scale(Vector3(s * 1.3, s * 0.8, s)), p))
	else:
		use(Kit.RENDER if rng.randf() < 0.5 else Kit.CONCRETE, PALE if rng.randf() < 0.5 else GREY, open, rng.randf())
		k.box(S, Vector3(s * 1.7, s * 0.30, s * 1.2), Transform3D(turn, p), 0.01)

# ---- the east end, down ----

func _heap(c: Vector2, w: float, h: float, y: float) -> void:
	var yaw := rng.randf() * TAU
	k.cell(Vector3(c.x, 0.0, c.y))
	var bs := Basis(Vector3.UP, yaw)
	var half := Vector2(w * 0.62, w * 0.50)
	const RN := 13
	var rows: Array = []
	for j in RN + 1:
		var v := float(j) / float(RN) * 2.0 - 1.0
		var row := PackedVector3Array()
		for i in RN + 1:
			var u := float(i) / float(RN) * 2.0 - 1.0
			var e := minf(sqrt(u * u + v * v), 1.42)
			var up := h * pow(maxf(1.0 - e * e, 0.0), 0.8) + 0.30 * Kit.soft(u * 5.0 + c.x, v * 5.0 + c.y) * maxf(1.0 - e, 0.0) * minf(h, 1.5) - 0.10 * smoothstep(0.85, 1.1, e)
			var p := bs * Vector3(u * half.x, 0.0, v * half.y)
			row.append(Vector3(c.x + p.x, y + up, c.y + p.z))
		rows.append(row)
	rows.reverse()
	use(Kit.BROKEN, Color.WHITE, 0.98, rng.randf())
	k.grid(S, rows)
	solid(Vector3(w * 0.66, h * 0.72, w * 0.5), Transform3D(bs, Vector3(c.x, y + h * 0.36, c.y)))
	for i in int(w * w * 1.7):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.05
		var p := bs * Vector3(cos(a) * r * half.x, 0.0, sin(a) * r * half.y)
		lump(Vector3(c.x + p.x, y + h * pow(maxf(1.0 - r * r, 0.0), 0.8) + 0.04, c.y + p.z), rng.randf_range(0.18, 0.55))
	for i in 3:
		var a := Vector3(c.x + rng.randf_range(-0.4, 0.4) * w, y + h * rng.randf_range(0.7, 1.05), c.y + rng.randf_range(-0.3, 0.3) * w)
		var d := Vector3(rng.randf_range(-1.0, 1.0), -rng.randf_range(0.12, 0.42), rng.randf_range(-1.0, 1.0)).normalized()
		beam_down(a - d * rng.randf_range(0.8, 1.6), a + d * rng.randf_range(1.6, 3.4))

# A joist lying where it fell, charred, snow along the top of it.
func beam_down(a: Vector3, b: Vector3, thick := 0.24) -> void:
	use(Kit.CHAR, Color.WHITE, 1.0, rng.randf())
	k.beam(S, a, b, thick * 0.8, thick, 0.02)
	k.ledge(a + Vector3(0.0, thick * 0.5, 0.0), b + Vector3(0.0, thick * 0.5, 0.0), thick * 0.75, 0.07, a.x)

func _ruin() -> void:
	var y: float = TOP[0]
	# what is left of the end wall
	k.cell(Vector3(-6.0, 0.0, 0.0))
	wall(true, E - 0.2, N, F, y, [], 0.3, func(z: float) -> float: return 1.0 + 1.5 * Kit.soft(z * 0.5, 77.0) + 0.6 * Kit.soft(z * 2.3, 3.0) - (1.6 if absf(z + 6.0) < 2.4 or absf(z - 4.0) < 1.6 else 0.0),
		func(_z: float, s: float) -> Array: return [Kit.BRICKS if s > 0.0 else Kit.PLASTER, BRICKY if s > 0.0 else Color(0.5, 0.49, 0.44), 1.0])
	for e: Array in [[Vector2(-20.5, 4.5), 5.0, 1.6], [Vector2(-12.0, 9.5), 6.0, 1.9], [Vector2(-9.0, -12.0), 4.6, 1.4], [Vector2(-22.5, 11.5), 4.0, 1.2],
			[Vector2(-14.5, 1.2), 3.4, 1.0], [Vector2(-7.5, 3.0), 3.0, 0.9], [Vector2(-27.0, -12.6), 3.0, 1.1], [Vector2(-20.0, -12.6), 2.6, 0.8]]:
		_heap(e[0], e[1], e[2], y)
	# a steel beam the heat bent, in two lengths, and one end of a column
	k.cell(Vector3(-15.0, 0.0, 6.0))
	for e: Array in [[Vector3(-18.0, 0.5, 5.6), Vector3(-15.4, 1.0, 6.4), Vector3(-13.2, 2.9, 7.0)], [Vector3(-14.0, 0.45, 5.2), Vector3(-13.4, 2.2, 5.0), Vector3(-13.9, 4.1, 4.4)]]:
		_girder(e[0], e[1], e[2])
	# slabs of the floors that were over it, lying as they landed
	for e: Array in [[at(-17.6, 0.62, 10.6, 0.5), Vector3(3.6, 0.28, 2.6), 0.20, 0.10], [at(-9.6, 0.75, -8.2, 1.2), Vector3(3.0, 0.28, 2.2), -0.24, 0.16], [at(-24.2, 0.55, 13.2, -0.3), Vector3(2.4, 0.28, 1.9), 0.12, -0.2]]:
		var xf: Transform3D = (e[0] as Transform3D) * Transform3D(Basis.from_euler(Vector3(e[2], 0.0, e[3])), Vector3.ZERO)
		var sz: Vector3 = e[1]
		k.cell(xf.origin)
		use(Kit.SLAB, Color.WHITE, 1.0, rng.randf())
		k.box(S, sz, xf, 0.03)
		k.pillow(xf.translated_local(Vector3(0.0, 0.14, 0.0)), sz.x * 0.94, sz.z * 0.94, 0.16, xf.origin.x)
		k.small = true
		for i in 6:
			steel(RUST, Color(0.7, 0.7, 0.7), 0.5)
			var p := xf * Vector3(sz.x * 0.5, 0.0, (float(i) / 5.0 - 0.5) * sz.z * 0.9)
			k.tube(M, PackedVector3Array([p, p + xf.basis.x * 0.3, p + xf.basis.x * 0.5 + Vector3(0.0, rng.randf_range(-0.3, 0.3), 0.0)]), 0.009, -1.0, 4)
		k.small = false
	_stack()
	# smaller stuff between, thinning out westward into the rooms
	for i in 150:
		var p := Vector2(rng.randf_range(-29.0, -6.6), rng.randf_range(-14.2, 14.2))
		if absf(p.y + 6.0) < 3.2 and p.x < -9.0:
			continue
		k.cell(Vector3(p.x, 0.0, p.y))
		lump(Vector3(p.x, y + 0.04, p.y), rng.randf_range(0.10, 0.32), 0.95)
	for i in 14:
		var p := Vector2(rng.randf_range(-28.0, -8.0), rng.randf_range(-13.5, 13.5))
		if absf(p.y + 6.0) < 3.8:
			continue
		k.cell(Vector3(p.x, 0.0, p.y))
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.9, 2.2)
		beam_down(Vector3(p.x - cos(a) * l, y + 0.10, p.y - sin(a) * l), Vector3(p.x + cos(a) * l, y + rng.randf_range(0.10, 0.45), p.y + sin(a) * l), 0.16)
	# drifts in it
	for e: Array in [[-17.5, 13.0, 2.6, 0.7], [-9.5, -4.6, 2.1, 0.55], [-25.2, -0.6, 2.4, 0.5], [-10.8, 13.4, 2.3, 0.7], [-24.6, -9.9, 1.9, 0.45], [-8.0, 6.8, 2.0, 0.6]]:
		k.cell(Vector3(e[0], 0.0, e[1]))
		k.drift(Vector3(e[0], y, e[1]), Vector2(float(e[2]), float(e[2]) * 0.7), float(e[3]) * (1.5 if gale else 1.0), rng.randf() * TAU, e[0])
	for q: Vector2 in [Vector2(-18.0, 8.0), Vector2(-10.0, -1.5), Vector2(-23.0, -9.8), Vector2(-7.5, 11.0), Vector2(-13.0, -13.0), Vector2(-21.0, 13.2), Vector2(-27.5, 5.0), Vector2(-5.0, -8.5), Vector2(-15.4, 14.0)]:
		saplings.append([Vector3(q.x, y - 0.1, q.y), rng.randf_range(0.8, 1.7)])
	for q: Vector2 in [Vector2(-31.5, 1.2), Vector2(-33.6, -13.4)]:
		saplings.append([Vector3(q.x, float(TOP[1]) - 0.1, q.y), rng.randf_range(0.55, 0.8)])

func _girder(a: Vector3, b: Vector3, c: Vector3) -> void:
	var sec := PackedVector2Array([Vector2(-0.11, -0.17), Vector2(0.11, -0.17), Vector2(0.11, -0.145), Vector2(0.012, -0.145), Vector2(0.012, 0.145), Vector2(0.11, 0.145), Vector2(0.11, 0.17), Vector2(-0.11, 0.17), Vector2(-0.11, 0.145), Vector2(-0.012, 0.145), Vector2(-0.012, -0.145), Vector2(-0.11, -0.145)])
	steel(BURNT, Color.WHITE, 0.6)
	const SEG := 9
	var pts := PackedVector3Array()
	for i in SEG + 1:
		var t := float(i) / float(SEG)
		pts.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	for i in SEG:
		var d0 := (pts[mini(i + 1, SEG)] - pts[maxi(i - 1, 0)]).normalized()
		var d1 := (pts[mini(i + 2, SEG)] - pts[i]).normalized()
		var r0 := d0.cross(Vector3.UP).normalized()
		var r1 := d1.cross(Vector3.UP).normalized()
		for q in sec.size():
			var p: Vector2 = sec[q]
			var e: Vector2 = sec[(q + 1) % sec.size()]
			k.quad(M, pts[i] + r0 * p.x + r0.cross(d0) * p.y, pts[i] + r0 * e.x + r0.cross(d0) * e.y, pts[i + 1] + r1 * e.x + r1.cross(d1) * e.y, pts[i + 1] + r1 * p.x + r1.cross(d1) * p.y)
	k.ledge(pts[2] + Vector3(0.0, 0.17, 0.0), pts[6] + Vector3(0.0, 0.17, 0.0), 0.2, 0.06, a.x)

# The chimney that stands in the rubble: the rooms it warmed are gone from round it.
func _stack() -> void:
	k.cell(Vector3(-17.0, 0.0, -12.0))
	var high := 4.2 if gale else 11.0
	use(Kit.BRICKS, BRICKY * 0.92, 1.0, 0.45)
	k.box(S, Vector3(2.4, high, 2.4), Transform3D(Basis.IDENTITY, Vector3(-17.0, 0.3 + high * 0.5, -12.0)), 0.03)
	solid(Vector3(2.4, high, 2.4), Transform3D(Basis.IDENTITY, Vector3(-17.0, 0.3 + high * 0.5, -12.0)))
	# (its head, bricks gone from it)
	for i in 5:
		for j in 5:
			if i in [0, 4] or j in [0, 4]:
				var h := 0.55 * maxf(0.5 + Kit.soft(float(i) * 2.0, float(j) * 2.0 + 30.0) * 1.6, 0.0)
				if h > 0.08:
					use(Kit.BRICKS, BRICKY * 0.9, 1.0, 0.45)
					k.box(S, Vector3(0.46, h, 0.46), Transform3D(Basis.IDENTITY, Vector3(-17.94 + 0.47 * float(i), 0.3 + high + h * 0.5, -12.94 + 0.47 * float(j))), 0.02)
	k.pillow(Transform3D(Basis.IDENTITY, Vector3(-17.0, 0.3 + high + 0.05, -12.0)), 2.0, 2.0, 0.3, 2.0, -0.05)
	# two hearths in it, one over the other; the upper has no floor to it now
	for y: float in ([0.3] if gale else [0.3, 4.5]):
		use(Kit.FIELDSTONE, Color(0.46, 0.43, 0.40), 1.0, 0.2)
		k.box(S, Vector3(0.24, 0.28, 1.9), Transform3D(Basis.IDENTITY, Vector3(-15.75, y + 1.25, -12.0)), 0.03)
		for z: float in [-12.82, -11.18]:
			k.box(S, Vector3(0.22, 1.15, 0.26), Transform3D(Basis.IDENTITY, Vector3(-15.76, y + 0.57, z)), 0.03)
		steel(TRIM, Color(0.012, 0.011, 0.011), 0.5, 0.2)
		k.quad(M, Vector3(-15.79, y, -11.3), Vector3(-15.79, y, -12.7), Vector3(-15.79, y + 1.12, -12.7), Vector3(-15.79, y + 1.12, -11.3))
		k.ledge(Vector3(-15.72, y + 1.39, -12.95), Vector3(-15.72, y + 1.39, -11.05), 0.24, 0.10, y)
	if not gale:
		# where the floors met it
		for y: float in [4.35, 8.55]:
			use(Kit.SLAB, Color.WHITE, 1.0, 0.4)
			k.box(S, Vector3(2.75, 0.24, 2.75), Transform3D(Basis(Vector3.UP, 0.02), Vector3(-17.0, y, -12.0)), 0.0)
	else:
		for e: Array in [[Vector3(3.4, 2.3, 2.3), Vector3(-20.3, 1.45, -12.4), Vector3(0.10, 0.14, -0.07)], [Vector3(3.2, 2.3, 2.3), Vector3(-23.9, 1.4, -13.0), Vector3(-0.09, -0.19, 0.12)]]:
			var xf := Transform3D(Basis.from_euler(e[2]), e[1])
			use(Kit.BRICKS, BRICKY * 0.9, 1.0, 0.45)
			k.box(S, e[0], xf, 0.05)
			solid(e[0], xf)
			k.pillow(xf.translated_local(Vector3(0.0, 1.15, 0.0)), 3.0, 2.1, 0.3, xf.origin.x)

# ---- what is left in the rooms ----

# Cloth hung or lying: rows of points, each row as many, wound like `Kit.grid`; UV along and down it.
func drape(rows: Array, step: Vector2) -> void:
	var n := rows.size()
	var m := (rows[0] as PackedVector3Array).size()
	var ns: Array = []
	for j in n:
		var row := PackedVector3Array()
		for i in m:
			var u: Vector3 = rows[j][mini(i + 1, m - 1)] - rows[j][maxi(i - 1, 0)]
			var v: Vector3 = rows[mini(j + 1, n - 1)][i] - rows[maxi(j - 1, 0)][i]
			row.append(u.cross(v).normalized())
		ns.append(row)
	for j in n - 1:
		for i in m - 1:
			k.quad_n(Kit.CLOTH, rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i], ns[j][i], ns[j][i + 1], ns[j + 1][i + 1], ns[j + 1][i],
				Vector2(i, j) * step, Vector2(i + 1, j) * step, Vector2(i + 1, j + 1) * step, Vector2(i, j + 1) * step)

func cloth(c: Color, open := 0.5, kind := 0) -> void:
	k.of(float(kind), rng.randf())
	k.col = Color(c.r, c.g, c.b, open)

func _rooms() -> void:
	var g: float = TOP[0]
	var f: float = TOP[1]
	var s: float = TOP[2]
	_kitchen(g)
	_table(at(-48.0, g, -9.5, 0.1))
	_sputnik(Vector3(-46.2, g, -6.9))
	_shelves(at(-41.64, g, -12.7, PI * 0.5), false)
	_shelves(at(-34.0, g, -13.6), true)
	_sofa(at(-60.0, g, 8.0, PI * 0.5), Color(0.30, 0.16, 0.09))
	_sofa(at(-56.0, g, 12.4, PI), Color(0.30, 0.16, 0.09))
	_low_table(at(-57.7, g, 9.4, 0.25))
	_piano(at(-48.0, g, 10.0, 0.4))
	_seat(at(-33.5, g, 13.9))
	_sputnik(Vector3(-37.4, g, 6.2))
	_bed(at(-60.0, f, -10.5), 0.5)
	_wardrobe(at(-54.55, f, -13.0, -PI * 0.5), 0.9)
	_bath(f)
	_bed(at(-37.2, f, -12.0, 0.3), 1.0)
	_wardrobe(at(-41.5, f, -6.2, PI * 0.5), 0.0)
	_bed(at(-60.0, f, 10.5, PI), 0.3)
	_wardrobe(at(-65.1, f, 13.3, PI * 0.5), 0.0)
	_sofa(at(-48.5, f, 8.0), Color(0.15, 0.20, 0.17))
	_sofa(at(-46.0, f, 11.5, -0.6), Color(0.15, 0.20, 0.17))
	_shelves(at(-65.32, s, -9.0 + 2.3, PI * 0.5), false)
	_shelves(at(-54.36, s, -6.3, -PI * 0.5), false)
	_desk(at(-60.0, s, -7.6))
	for q in 4:
		_trunk(at(-50.5 + float(q) * 1.3, s, -13.8 + float(q % 2) * 0.9, rng.randf_range(-0.15, 0.15)))
	_bed(at(-48.0, s, 10.5, PI), 0.8)
	_drafting(at(-60.0, s, 11.8))
	# the radiators under the front windows, where they were not wrenched off
	for lv in 3:
		for bay in 7:
			var x := W + 3.0 + 6.0 * float(bay)
			if (lv == 0 and (bay == 4 or bay == 5)) or (lv == 1 and bay in [1, 2, 3]) or x > [-31.0, -35.0, -46.0][lv]:
				continue
			_radiator(at(x + (0.9 if lv != 0 else -0.6), TOP[lv], 14.52))
	# curtains nobody took down
	for e: Array in [[0, -65.1, 0.9], [0, -60.8, 0.7], [0, -54.9, 0.5], [1, -65.1, 0.8], [1, -61.0, 1.0], [2, -65.0, 0.7], [2, -60.8, 0.4], [2, -54.8, 0.8]]:
		_curtain(float(e[1]), float(TOP[e[0]]) + 3.36, 14.56, 0.85, e[2], paint(e[0], e[1], 9.0).lerp(Color(0.35, 0.28, 0.20), 0.45))
	_litter()
	for e: Array in [[-34.5, 0, -9.0, 1.7, 0.42], [-28.5, 0, 12.0, 1.8, 0.5], [-40.5, 1, -6.0, 1.7, 0.34], [-30.0, 1, 0.0, 1.8, 0.4], [-25.5, 1, -12.0, 1.6, 0.4], [-41.0, 2, 12.0, 1.6, 0.36],
			[-48.0, 2, 6.0, 1.9, 0.42], [-43.5, 2, -10.5, 1.6, 0.32]]:
		if in_hole(e[1], e[0], e[2], gale) or not stands(e[1], e[0], e[2], gale):
			continue
		k.cell(Vector3(e[0], 0.0, e[2]))
		k.drift(Vector3(e[0], TOP[e[1]], e[2]), Vector2(float(e[3]), float(e[3]) * 0.75), float(e[4]) * (1.5 if gale else 1.0), rng.randf() * TAU, e[0])

# Three legs or four, splayed and tapered, brass on their ends.
func _legs(xf: Transform3D, w: float, d: float, h: float, r: float, x: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			timber(STAIN * 1.2, x, 0.45)
			k.rod(S, xf * Vector3(sx * w * 0.5, h, sz * d * 0.5), xf * Vector3(sx * (w * 0.5 + 0.04), 0.0, sz * (d * 0.5 + 0.04)), r, r * 0.55, 6)

func _chair(xf: Transform3D, col: Color) -> void:
	k.small = true
	var x := xf.origin.x
	_legs(xf, 0.36, 0.36, 0.45, 0.018, x)
	steel(STUFF, col, 0.6, 0.5)
	k.box(M, Vector3(0.45, 0.05, 0.44), xf.translated_local(Vector3(0.0, 0.47, 0.0)), 0.02)
	for sx: float in [-1.0, 1.0]:
		timber(STAIN * 1.2, x, 0.45)
		k.rod(S, xf * Vector3(sx * 0.18, 0.45, -0.19), xf * Vector3(sx * 0.19, 0.84, -0.27), 0.015, 0.012, 6)
	timber(OAK, x, 0.45)
	k.box(S, Vector3(0.44, 0.15, 0.02), xf * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0.0, 0.78, -0.262)), 0.006)
	k.small = false

func _table(xf: Transform3D) -> void:
	k.cell(xf.origin)
	var x := xf.origin.x
	timber(OAK, x, 0.42)
	k.box(S, Vector3(1.1, 0.045, 2.6), xf.translated_local(Vector3(0.0, 0.74, 0.0)), 0.015)
	timber(STAIN * 1.2, x, 0.42)
	k.box(S, Vector3(0.90, 0.07, 2.2), xf.translated_local(Vector3(0.0, 0.69, 0.0)), 0.006)
	_legs(xf, 0.80, 2.1, 0.70, 0.032, x)
	solid(Vector3(1.1, 0.77, 2.6), xf.translated_local(Vector3(0.0, 0.385, 0.0)), "wood")
	var c := Color(0.36, 0.20, 0.10)
	_chair(xf * at(-0.86, 0.0, -0.6, PI * 0.5 + 0.2), c)
	_chair(xf * at(0.90, 0.0, 0.5, -PI * 0.5 + 0.35), c)
	_chair(xf * at(0.2, 0.0, 1.9, PI - 0.3), c)
	_chair(xf * at(-1.6, 0.22, 1.1, 0.6) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), c)
	_chair(xf * at(1.7, 0.22, -1.5, 2.6) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), c)

# A sputnik light, down from its ceiling: a ball, its arms bent, a bulb on one or two.
func _sputnik(p: Vector3) -> void:
	k.cell(p)
	k.small = true
	steel(BRIGHT, Color(0.36, 0.28, 0.15), 0.6, 0.45)
	var c := p + Vector3(0.0, 0.25, 0.0)
	k.put(M, Kit.stones()[0], Transform3D(Basis.from_scale(Vector3(0.26, 0.26, 0.26)), c))
	for i in 11:
		var d := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.25, 0.9), rng.randf_range(-1.0, 1.0)).normalized()
		var tip := c + d * rng.randf_range(0.45, 0.62)
		tip.y = maxf(tip.y, p.y + 0.03)
		steel(BRIGHT, Color(0.36, 0.28, 0.15), 0.6, 0.45)
		k.tube(M, PackedVector3Array([c, c + d * 0.3, tip]), 0.008, -1.0, 4)
		k.cyl(M, 0.022, 0.022, 0.06, Transform3D(Basis.IDENTITY, tip), 6)
	k.tube(M, PackedVector3Array([c, c + Vector3(0.5, -0.1, 0.4), c + Vector3(1.1, -0.21, 0.5)]), 0.012, -1.0, 5)
	k.small = false

func _shelves(xf: Transform3D, fallen: bool) -> void:
	k.cell(xf.origin)
	var x := xf.origin.x
	var o := xf
	if fallen:
		o = xf * Transform3D(Basis(Vector3.RIGHT, 1.28), Vector3(0.0, 0.26, -0.7))
	for sx: float in [-1.2, -0.4, 0.4, 1.2]:
		timber(OAK * 0.85, x, 0.40)
		k.box(S, Vector3(0.035, 2.4, 0.38), o.translated_local(Vector3(sx, 1.2, 0.0)), 0.004)
	for q in 7:
		timber(OAK * 0.9, x, 0.40)
		var a := Vector3(-1.2, 0.06 + 0.385 * float(q), 0.0)
		var tip := 0.0 if rng.randf() > 0.25 + burn(x) * 0.4 else rng.randf_range(-0.16, 0.16)
		k.box(S, Vector3(2.4, 0.03, 0.36), o * Transform3D(Basis(Vector3.BACK, tip * 0.5), a + Vector3(1.2, 0.0, 0.0)), 0.004)
	timber(OAK * 0.55, x, 0.35)
	k.box(S, Vector3(2.4, 2.36, 0.015), o.translated_local(Vector3(0.0, 1.2, -0.185)), 0.0)
	var hues := [Color(0.24, 0.09, 0.06), Color(0.10, 0.14, 0.11), Color(0.12, 0.11, 0.15), Color(0.32, 0.27, 0.18), Color(0.20, 0.14, 0.08), Color(0.40, 0.37, 0.30)]
	k.small = true
	for q in 6:
		for b in 3:
			if fallen or rng.randf() > 0.72 - burn(x) * 0.4:
				continue
			var u := -1.17 + 0.8 * float(b)
			var to := u + rng.randf_range(0.2, 0.72)
			while u < to:
				var w := rng.randf_range(0.022, 0.055)
				var h := rng.randf_range(0.19, 0.30)
				steel(STUFF, (hues[rng.randi() % 6] as Color) * rng.randf_range(0.6, 1.1), 0.5, 0.4)
				k.box(M, Vector3(w * 0.94, h, 0.19), o * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.03, 0.03)), Vector3(u + w * 0.5, 0.08 + 0.385 * float(q) + h * 0.5, 0.05)), 0.0)
				u += w
	for q in 16:
		var p := xf * Vector3(rng.randf_range(-1.7, 1.7), 0.03, rng.randf_range(0.3, 1.7))
		steel(STUFF, (hues[rng.randi() % 6] as Color) * rng.randf_range(0.6, 1.1), 0.5, 0.4)
		k.box(M, Vector3(rng.randf_range(0.15, 0.2), 0.035, rng.randf_range(0.2, 0.28)), at(p.x, p.y, p.z, rng.randf() * TAU) * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)), Vector3.ZERO), 0.0)
	k.small = false
	solid(Vector3(2.4, 2.4, 0.42), o.translated_local(Vector3(0.0, 1.2, 0.0)), "wood")

func _sofa(xf: Transform3D, c: Color) -> void:
	k.cell(xf.origin)
	var x := xf.origin.x
	timber(STAIN * 1.2, x, 0.45)
	k.box(S, Vector3(2.3, 0.07, 0.82), xf.translated_local(Vector3(0.0, 0.25, 0.0)), 0.01)
	k.box(S, Vector3(2.3, 0.50, 0.04), xf * Transform3D(Basis(Vector3.RIGHT, 0.20), Vector3(0.0, 0.53, 0.40)), 0.01)
	_legs(xf, 2.0, 0.62, 0.22, 0.024, x)
	for sx: float in [-1.0, 1.0]:
		timber(STAIN * 1.2, x, 0.45)
		k.box(S, Vector3(0.07, 0.05, 0.80), xf.translated_local(Vector3(sx * 1.13, 0.60, 0.0)), 0.012)
		k.box(S, Vector3(0.05, 0.36, 0.05), xf.translated_local(Vector3(sx * 1.13, 0.42, -0.34)), 0.006)
		k.box(S, Vector3(0.05, 0.36, 0.05), xf.translated_local(Vector3(sx * 1.13, 0.42, 0.32)), 0.006)
	var worn := burn(x)
	for q in 3:
		var u := -0.74 + 0.74 * float(q)
		if rng.randf() > 0.12 + worn * 0.5:
			steel(STUFF, c * rng.randf_range(0.8, 1.05), 0.75, 0.5)
			k.box(M, Vector3(0.71, 0.15, 0.70), xf * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))), Vector3(u, 0.355, -0.04)), 0.045)
		else:
			k.small = true
			steel(RUST, Color(0.6, 0.6, 0.6), 0.6, 0.4)
			for i in 9:
				k.rod(M, xf * Vector3(u - 0.22 + 0.22 * float(i % 3), 0.28, -0.26 + 0.24 * float(i / 3)), xf * Vector3(u - 0.22 + 0.22 * float(i % 3) + rng.randf_range(-0.04, 0.04), 0.41, -0.26 + 0.24 * float(i / 3)), 0.024, 0.018, 5)
			k.small = false
		if rng.randf() > 0.15 + worn * 0.5:
			steel(STUFF, c * rng.randf_range(0.8, 1.05), 0.75, 0.5)
			k.box(M, Vector3(0.71, 0.42, 0.14), xf * Transform3D(Basis.from_euler(Vector3(0.22, 0.0, rng.randf_range(-0.05, 0.05))), Vector3(u, 0.62, 0.29)), 0.045)
	solid(Vector3(2.3, 0.45, 0.85), xf.translated_local(Vector3(0.0, 0.22, 0.0)), "wood")
	solid(Vector3(2.3, 0.8, 0.2), xf.translated_local(Vector3(0.0, 0.40, 0.40)), "wood")

func _low_table(xf: Transform3D) -> void:
	k.cell(xf.origin)
	timber(OAK * 0.8, xf.origin.x, 0.42)
	k.box(S, Vector3(1.25, 0.035, 0.55), xf.translated_local(Vector3(0.0, 0.40, 0.0)), 0.012)
	_legs(xf, 1.0, 0.38, 0.39, 0.02, xf.origin.x)

# A grand, its lid down on its strings, half of its keys gone.
func _piano(xf: Transform3D) -> void:
	k.cell(xf.origin)
	var edge := PackedVector2Array([Vector2(-0.74, 0.95), Vector2(0.74, 0.95), Vector2(0.74, 0.25), Vector2(0.66, -0.12), Vector2(0.42, -0.42), Vector2(0.24, -0.78), Vector2(0.02, -1.12), Vector2(-0.30, -1.28), Vector2(-0.62, -1.20), Vector2(-0.74, -0.98)])
	var flat := PackedVector2Array()
	for i in range(edge.size() - 1, -1, -1):
		flat.append(Vector2(edge[i].x, edge[i].y))
	var lie := Basis(Vector3.RIGHT, PI * 0.5)          # (its outline is drawn standing: laid down, +y of it is +z)
	use(Kit.CHAR, Color.WHITE, 0.45, 0.4)
	var out := PackedVector2Array()
	for p in edge:
		out.append(Vector2(p.x, p.y))
	out.reverse()
	k.prism(S, out, 0.30, xf * Transform3D(lie, Vector3(0.0, 0.83, 0.0)))
	steel(BRIGHT, Color(0.26, 0.19, 0.09), 0.85, 0.4)
	var in_ := PackedVector2Array()
	for p in out:
		in_.append(p * 0.93)
	k.prism(M, in_, 0.02, xf * Transform3D(lie, Vector3(0.0, 0.985, 0.0)), false)
	k.small = true
	for i in 24:
		steel(BRIGHT, Color(0.35, 0.34, 0.32), 0.7, 0.4)
		var u := -0.62 + 0.052 * float(i)
		k.rod(M, xf * Vector3(u, 1.0, 0.62), xf * Vector3(lerpf(u, -0.55, 0.35), 1.0, 0.62 - lerpf(1.7, 0.6, float(i) / 23.0)), 0.0025, -1.0, 3)
	for i in 36:
		if rng.randf() < 0.3:
			continue
		steel(PAINT, Color(0.50, 0.46, 0.36) if rng.randf() > 0.2 else Color(0.16, 0.12, 0.08), 0.6, 0.45)
		k.box(M, Vector3(0.032, 0.018, 0.13), xf * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.02, 0.10)), Vector3(-0.63 + 0.036 * float(i), 0.795, 1.02)), 0.0)
	k.small = false
	use(Kit.CHAR, Color.WHITE, 0.45, 0.6)
	k.box(S, Vector3(1.46, 0.06, 0.24), xf.translated_local(Vector3(0.0, 0.75, 1.02)), 0.01)
	k.box(S, Vector3(1.30, 0.02, 1.25), xf * Transform3D(Basis.from_euler(Vector3(0.05, 0.35, 0.28)), Vector3(0.25, 1.13, -0.15)), 0.004)
	for q: Vector3 in [Vector3(-0.60, 0.0, 0.80), Vector3(0.60, 0.0, 0.80), Vector3(-0.35, 0.0, -1.0)]:
		use(Kit.CHAR, Color.WHITE, 0.45, rng.randf())
		k.turned(S, PackedVector2Array([Vector2(0.035, 0.0), Vector2(0.05, 0.06), Vector2(0.04, 0.12), Vector2(0.075, 0.55), Vector2(0.085, 0.69)]), xf.translated_local(q), 9)
	solid(Vector3(1.5, 1.02, 2.2), xf.translated_local(Vector3(0.0, 0.51, -0.05)), "wood")

# The long seat built in under the living room's window.
func _seat(xf: Transform3D) -> void:
	k.cell(xf.origin)
	timber(OAK, xf.origin.x, 0.5)
	k.box(S, Vector3(5.0, 0.40, 0.80), xf.translated_local(Vector3(0.0, 0.20, 0.05)), 0.01)
	for q in 5:
		if q == 3:
			continue
		steel(STUFF, Color(0.12, 0.10, 0.085), 0.9, 0.5)
		k.box(M, Vector3(0.95, 0.14, 0.74), xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(-2.0 + float(q), 0.48, 0.0)), 0.04)
	solid(Vector3(5.0, 0.72, 0.85), xf.translated_local(Vector3(0.0, 0.36, 0.03)), "wood")       # (a hand higher than it looks: no step up for them onto the sill behind it)

func _bed(xf: Transform3D, worn: float) -> void:
	k.cell(xf.origin)
	for e: Array in [[-1.02, 1.05], [1.02, 0.70]]:
		var z: float = e[0]
		var h: float = e[1]
		steel(RUST, Color(0.6, 0.6, 0.6), 0.35, 0.5)
		k.tube(M, PackedVector3Array([xf * Vector3(-0.70, 0.0, z), xf * Vector3(-0.70, h - 0.12, z), xf * Vector3(-0.62, h - 0.02, z), xf * Vector3(-0.5, h, z), xf * Vector3(0.5, h, z), xf * Vector3(0.62, h - 0.02, z), xf * Vector3(0.70, h - 0.12, z), xf * Vector3(0.70, 0.0, z)]), 0.020, -1.0, 7)
		k.rod(M, xf * Vector3(-0.70, 0.42, z), xf * Vector3(0.70, 0.42, z), 0.013, -1.0, 6)
		k.small = true
		for q in 6:
			k.rod(M, xf * Vector3(-0.50 + 0.2 * float(q), 0.42, z), xf * Vector3(-0.50 + 0.2 * float(q), h, z), 0.008, -1.0, 5)
		k.small = false
	for sx: float in [-0.70, 0.70]:
		k.beam(M, xf * Vector3(sx, 0.36, -1.02), xf * Vector3(sx, 0.36, 1.02), 0.03, 0.06, 0.0)
	# its springs, and what the mice have left of the mattress
	var rows: Array = []
	for j in 8:
		var row := PackedVector3Array()
		var v := 1.0 - 2.0 * float(j) / 7.0
		for i in 6:
			var u := -1.0 + 2.0 * float(i) / 5.0
			row.append(xf * Vector3(u * 0.66, 0.36 - 0.10 * (1.0 - u * u) * (1.0 - v * v), v * 0.98))
		rows.append(row)
	steel(RUST, Color(0.35, 0.33, 0.32), 0.8, 0.35)
	k.grid(M, rows)
	if worn < 0.95:
		var top: Array = []
		for j in 11:
			var row := PackedVector3Array()
			var v := 1.0 - 2.0 * float(j) / 10.0
			for i in 9:
				var u := -1.0 + 2.0 * float(i) / 8.0
				var e := maxf(pow(absf(u), 6.0), pow(absf(v), 8.0))
				var y := 0.36 + 0.17 * (1.0 - e) - 0.09 * (1.0 - u * u) * (1.0 - v * v) + 0.05 * Kit.soft(u * 4.0 + xf.origin.x, v * 5.0)
				row.append(xf * Vector3(u * 0.67, y - worn * 0.10 * maxf(Kit.soft(u * 3.0 + 50.0, v * 3.0), 0.0) * 3.0, v * 0.96))
			top.append(row)
		steel(STUFF, Color(0.36, 0.33, 0.28) * (1.0 - 0.6 * worn), 0.7, 0.5)
		k.grid(M, top)
	solid(Vector3(1.45, 0.52, 2.08), xf.translated_local(Vector3(0.0, 0.26, 0.0)), "wood")

func _wardrobe(xf: Transform3D, ajar: float) -> void:
	k.cell(xf.origin)
	var x := xf.origin.x
	timber(OAK * 0.8, x, 0.42)
	k.box(S, Vector3(1.30, 0.04, 0.56), xf.translated_local(Vector3(0.0, 2.05, 0.0)), 0.008)
	k.box(S, Vector3(1.30, 0.04, 0.56), xf.translated_local(Vector3(0.0, 0.12, 0.0)), 0.006)
	k.box(S, Vector3(1.26, 1.92, 0.02), xf.translated_local(Vector3(0.0, 1.08, -0.26)), 0.0)
	for sx: float in [-0.64, 0.0, 0.64]:
		k.box(S, Vector3(0.03, 1.92, 0.54), xf.translated_local(Vector3(sx, 1.08, 0.0)), 0.004)
	_legs(xf, 1.1, 0.40, 0.11, 0.024, x)
	for sx: float in [-1.0, 1.0]:
		timber(OAK, x, 0.42)
		var a := ajar * (1.0 if sx > 0.0 else 0.35)
		var hinge := xf * Transform3D(Basis(Vector3.UP, sx * a), Vector3(sx * 0.64, 1.08, 0.275))
		k.box(S, Vector3(0.62, 1.86, 0.022), hinge.translated_local(Vector3(-sx * 0.32, 0.0, 0.0)), 0.006)
		steel(BRIGHT, Color(0.36, 0.28, 0.15), 0.6, 0.4)
		k.box(M, Vector3(0.02, 0.16, 0.03), hinge.translated_local(Vector3(-sx * 0.56, 0.0, 0.025)), 0.004)
	solid(Vector3(1.32, 2.08, 0.58), xf.translated_local(Vector3(0.0, 1.04, 0.0)), "wood")

func _bath(y: float) -> void:
	k.cell(Vector3(-48.0, 0.0, -12.0))
	var xf := at(-47.6, y, -13.4, PI * 0.5)
	const RIM := [[0.0, 0.30, 0.15], [0.10, 0.62, 0.20], [0.30, 0.80, 0.31], [0.52, 0.86, 0.37], [0.60, 0.90, 0.41], [0.605, 0.86, 0.375], [0.50, 0.81, 0.33], [0.28, 0.72, 0.26], [0.20, 0.55, 0.18], [0.19, 0.01, 0.01]]
	var rows: Array = []
	for e: Array in RIM:
		var row := PackedVector3Array()
		for i in 21:
			var a := -TAU * float(i) / 20.0
			var c := cos(a)
			var s := sin(a)
			row.append(xf * Vector3(float(e[2]) * signf(c) * pow(absf(c), 0.8), 0.13 + float(e[0]), float(e[1]) * signf(s) * pow(absf(s), 0.8)))
		rows.append(row)
	steel(PAINT, Color(0.62, 0.62, 0.58), 0.55, 0.5)
	k.grid(M, rows)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			steel(RUST, Color(0.6, 0.6, 0.6), 0.5, 0.4)
			k.tube(M, PackedVector3Array([xf * Vector3(sx * 0.24, 0.22, sz * 0.58), xf * Vector3(sx * 0.33, 0.12, sz * 0.62), xf * Vector3(sx * 0.31, 0.0, sz * 0.64)]), 0.03, 0.02, 6)
	steel(BRIGHT, Color(0.4, 0.4, 0.4), 0.7, 0.45)
	k.tube(M, PackedVector3Array([xf * Vector3(0.0, 0.0, 0.98), xf * Vector3(0.0, 0.85, 0.98), xf * Vector3(0.0, 0.92, 0.90), xf * Vector3(0.0, 0.84, 0.78)]), 0.014, -1.0, 6)
	solid(Vector3(0.82, 0.72, 1.82), xf.translated_local(Vector3(0.0, 0.36, 0.0)))
	# a basin on the wall, its mirror; the pan
	var b := at(-52.6, y, -14.45)
	steel(PAINT, Color(0.62, 0.62, 0.58), 0.5, 0.5)
	k.box(M, Vector3(0.60, 0.16, 0.44), b.translated_local(Vector3(0.0, 0.82, 0.05)), 0.05)
	k.turned(M, PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.09, 0.10), Vector2(0.07, 0.60), Vector2(0.10, 0.76)]), b.translated_local(Vector3(0.0, 0.0, 0.02)), 10)
	steel(TRIM, Color(0.05, 0.05, 0.05), 0.5, 0.4)
	k.box(M, Vector3(0.44, 0.02, 0.28), b.translated_local(Vector3(0.0, 0.895, 0.08)), 0.0)
	steel(GLASS, Color.WHITE, 0.2, 0.5)
	k.box(M, Vector3(0.55, 0.75, 0.012), b * Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0.0, 1.55, -0.22)), 0.0)
	var p := at(-50.9, y, -14.3)
	steel(PAINT, Color(0.62, 0.62, 0.58), 0.5, 0.5)
	k.turned(M, PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.11, 0.12), Vector2(0.17, 0.30), Vector2(0.20, 0.40), Vector2(0.15, 0.40), Vector2(0.09, 0.27)]), p.translated_local(Vector3(0.0, 0.0, 0.20)), 12)
	k.box(M, Vector3(0.44, 0.34, 0.18), p.translated_local(Vector3(0.0, 0.62, -0.16)), 0.03)

func _desk(xf: Transform3D) -> void:
	k.cell(xf.origin)
	var x := xf.origin.x
	timber(OAK, x, 0.45)
	k.box(S, Vector3(1.8, 0.045, 0.9), xf.translated_local(Vector3(0.0, 0.76, 0.0)), 0.012)
	for sx: float in [-1.0, 1.0]:
		timber(OAK * 0.85, x, 0.45)
		k.box(S, Vector3(0.44, 0.60, 0.78), xf.translated_local(Vector3(sx * 0.62, 0.43, 0.0)), 0.008)
		for q in 3:
			var out := 0.30 if sx < 0.0 and q == 1 else 0.0
			timber(OAK * 1.05, x, 0.45)
			k.box(S, Vector3(0.40, 0.17, 0.03 + out), xf.translated_local(Vector3(sx * 0.62, 0.25 + 0.19 * float(q), 0.40 + out * 0.5)), 0.004)
	_chair(xf * at(0.15, 0.0, 1.0, PI + 0.4), Color(0.10, 0.12, 0.10))
	solid(Vector3(1.8, 0.79, 0.9), xf.translated_local(Vector3(0.0, 0.395, 0.0)), "wood")

func _trunk(xf: Transform3D) -> void:
	k.cell(xf.origin)
	steel(STUFF, [Color(0.17, 0.13, 0.08), Color(0.09, 0.11, 0.10), Color(0.20, 0.10, 0.06)][rng.randi() % 3], 0.7, 0.45)
	k.box(M, Vector3(1.0, 0.44, 0.56), xf.translated_local(Vector3(0.0, 0.23, 0.0)), 0.015)
	var lid := xf * (Transform3D(Basis(Vector3.RIGHT, -1.9), Vector3(0.0, 0.46, -0.28)) if rng.randf() < 0.35 else Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, -0.28)))
	k.box(M, Vector3(1.02, 0.17, 0.58), lid.translated_local(Vector3(0.0, 0.085, 0.28)), 0.03)
	k.small = true
	for sx: float in [-0.42, 0.42]:
		timber(OAK * 0.8, xf.origin.x, 0.45)
		k.box(S, Vector3(0.06, 0.46, 0.59), xf.translated_local(Vector3(sx, 0.23, 0.0)), 0.004)
		steel(BRIGHT, Color(0.30, 0.24, 0.14), 0.7, 0.4)
		k.box(M, Vector3(0.07, 0.07, 0.02), xf.translated_local(Vector3(sx, 0.40, 0.29)), 0.004)
	k.small = false
	solid(Vector3(1.0, 0.62, 0.58), xf.translated_local(Vector3(0.0, 0.31, 0.0)), "wood")

func _drafting(xf: Transform3D) -> void:
	k.cell(xf.origin)
	timber(OAK, xf.origin.x, 0.5)
	k.box(S, Vector3(1.6, 0.03, 0.95), xf * Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0.0, 0.92, 0.0)), 0.005)
	steel(SIGN, Color(0.50, 0.46, 0.36), 0.95, 0.5)
	k.box(M, Vector3(0.95, 0.004, 0.62), xf * Transform3D(Basis.from_euler(Vector3(0.32, 0.12, 0.0)), Vector3(-0.1, 0.942, -0.02)), 0.0)
	for sx: float in [-0.65, 0.65]:
		timber(STAIN * 1.2, xf.origin.x, 0.5)
		k.beam(S, xf * Vector3(sx, 0.88, 0.0), xf * Vector3(sx, 0.0, 0.42), 0.05, 0.05, 0.004)
		k.beam(S, xf * Vector3(sx, 0.88, 0.0), xf * Vector3(sx, 0.0, -0.42), 0.05, 0.05, 0.004)
	solid(Vector3(1.6, 0.95, 0.9), xf.translated_local(Vector3(0.0, 0.475, 0.0)), "wood")

func _radiator(xf: Transform3D) -> void:
	k.cell(xf.origin)
	k.small = true
	steel(PAINT, Color(0.50, 0.49, 0.45), 0.5 + 0.4 * burn(xf.origin.x), 0.45)
	for q in 11:
		k.box(M, Vector3(0.05, 0.60, 0.13), xf.translated_local(Vector3(-0.55 + 0.11 * float(q), 0.42, 0.0)), 0.02 if q in [0, 10] else 0.0)
	for y: float in [0.18, 0.64]:
		k.rod(M, xf * Vector3(-0.58, y, 0.0), xf * Vector3(0.58, y, 0.0), 0.035, -1.0, 7, true)
	k.rod(M, xf * Vector3(0.58, 0.18, 0.0), xf * Vector3(0.74, 0.18, 0.0), 0.014, -1.0, 5)
	k.rod(M, xf * Vector3(0.74, 0.20, 0.0), xf * Vector3(0.74, 0.0, 0.0), 0.014, -1.0, 5)
	k.small = false

# A length of curtain, rotted through toward its foot; `long` how much of it is left.
func _curtain(x: float, top: float, z: float, w: float, long: float, c: Color) -> void:
	k.cell(Vector3(x, 0.0, z))
	cloth(c * 0.55, 0.55)
	var rows: Array = []
	for j in 9:
		var row := PackedVector3Array()
		var v := float(j) / 8.0
		for i in 15:
			var u := float(i) / 14.0
			var end := (2.9 * long) * (0.80 + 0.45 * Kit.soft(u * 5.0 + x, 3.0) + 0.16 * Kit.soft(u * 23.0, x))
			row.append(Vector3(x + (u - 0.5) * w * (1.0 + 0.10 * v), top - v * end, z - 0.05 - 0.06 * sin(u * 34.0 + v * 1.4) * (0.6 + 0.5 * v)))
		rows.append(row)
	drape(rows, Vector2(0.10, 0.36 * long))
	k.small = true
	steel(BRIGHT, Color(0.30, 0.24, 0.14), 0.6, 0.45)
	k.rod(M, Vector3(x - w * 0.62, top + 0.02, z - 0.05), Vector3(x + w * 0.62, top + 0.02, z - 0.05), 0.012, -1.0, 5)
	k.small = false

func _kitchen(y: float) -> void:
	var z0 := -14.1
	k.cell(Vector3(-60.0, y, z0))
	var green := Color(0.42, 0.47, 0.36)
	timber(green * 0.7, -60.0, 0.42)
	k.box(S, Vector3(10.0, 0.80, 0.60), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.48, z0 - 0.03)), 0.004)
	steel(TRIM, Color(0.03, 0.03, 0.03), 0.5, 0.3)
	k.box(M, Vector3(10.0, 0.09, 0.52), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.045, z0 - 0.05)), 0.0)
	use(Kit.TERRAZZO, Color(0.42, 0.41, 0.38), 0.45, 0.4)
	k.box(S, Vector3(10.04, 0.045, 0.70), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.90, z0)), 0.012)
	for q in 16:
		var x := -64.68 + 0.625 * float(q)
		if q in [11, 12]:
			continue
		var luck := rng.randf()
		if luck < 0.14:
			steel(TRIM, Color(0.012, 0.012, 0.012), 0.5, 0.3)
			k.box(M, Vector3(0.56, 0.60, 0.01), Transform3D(Basis.IDENTITY, Vector3(x, y + 0.44, z0 + 0.275)), 0.0)
		else:
			var o := Transform3D(Basis(Vector3.UP, -rng.randf_range(0.4, 1.5) if luck < 0.34 else 0.0), Vector3(x - 0.29, y + 0.42, z0 + 0.285))
			use(Kit.TIMBER, green * rng.randf_range(0.85, 1.08), 0.45, rng.randf())
			k.box(S, Vector3(0.58, 0.62, 0.02), o.translated_local(Vector3(0.29, 0.0, 0.0)), 0.006)
		use(Kit.TIMBER, green * rng.randf_range(0.85, 1.08), 0.45, rng.randf())
		k.box(S, Vector3(0.58, 0.13, 0.02), Transform3D(Basis.IDENTITY, Vector3(x, y + 0.81, z0 + 0.285)), 0.006)
		k.small = true
		steel(BRIGHT, Color(0.4, 0.4, 0.38), 0.6, 0.45)
		k.box(M, Vector3(0.12, 0.012, 0.025), Transform3D(Basis.IDENTITY, Vector3(x, y + 0.81, z0 + 0.305)), 0.0)
		k.small = false
	# the range
	steel(PAINT, Color(0.56, 0.55, 0.50), 0.6, 0.45)
	k.box(M, Vector3(1.22, 0.93, 0.68), Transform3D(Basis.IDENTITY, Vector3(-57.5, y + 0.465, z0 + 0.03)), 0.025)
	k.box(M, Vector3(1.22, 0.24, 0.06), Transform3D(Basis.IDENTITY, Vector3(-57.5, y + 1.04, z0 - 0.28)), 0.02)
	steel(TRIM, Color(0.02, 0.02, 0.02), 0.5, 0.3)
	k.box(M, Vector3(0.86, 0.40, 0.02), Transform3D(Basis.IDENTITY, Vector3(-57.5, y + 0.42, z0 + 0.375)), 0.01)
	k.small = true
	for q in 4:
		steel(BURNT, Color.WHITE, 0.5, 0.45)
		k.cyl(M, 0.10, 0.10, 0.02, Transform3D(Basis.IDENTITY, Vector3(-57.5 + (0.26 if q % 2 == 0 else -0.26), y + 0.94, z0 + (0.17 if q < 2 else -0.13))), 12)
		steel(PAINT, Color(0.05, 0.05, 0.05), 0.3, 0.45)
		k.cyl(M, 0.025, 0.02, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-57.5 + 0.18 * (float(q) - 1.5), y + 0.78, z0 + 0.385)), 8)
	k.small = false
	# the sink, its tap
	steel(BRIGHT, Color(0.42, 0.42, 0.41), 0.5, 0.45)
	k.box(M, Vector3(0.95, 0.02, 0.52), Transform3D(Basis.IDENTITY, Vector3(-62.9, y + 0.925, z0 + 0.02)), 0.004)
	steel(TRIM, Color(0.05, 0.05, 0.05), 0.5, 0.35)
	k.box(M, Vector3(0.52, 0.006, 0.38), Transform3D(Basis.IDENTITY, Vector3(-62.74, y + 0.938, z0 + 0.03)), 0.0)
	steel(BRIGHT, Color(0.42, 0.42, 0.41), 0.6, 0.45)
	k.tube(M, PackedVector3Array([Vector3(-62.74, y + 0.93, z0 - 0.22), Vector3(-62.74, y + 1.20, z0 - 0.22), Vector3(-62.74, y + 1.26, z0 - 0.14), Vector3(-62.74, y + 1.18, z0 - 0.02)]), 0.013, -1.0, 6)
	solid(Vector3(10.0, 0.92, 0.7), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.46, z0)))
	# what is still on the wall over it, one of them by a single screw
	for e: Array in [[-60.6, 0.0], [-59.5, 0.0], [-55.4, -0.22]]:
		use(Kit.TIMBER, green * 0.95, 0.4, rng.randf())
		var o := Transform3D(Basis(Vector3.BACK, e[1]), Vector3(e[0], y + 1.95, -14.53))
		k.box(S, Vector3(1.0, 0.72, 0.32), o, 0.006)
		steel(TRIM, Color(0.03, 0.03, 0.03), 0.5, 0.3)
		k.box(M, Vector3(0.012, 0.68, 0.01), o.translated_local(Vector3(0.0, 0.0, 0.165)), 0.0)
	# the island
	k.cell(Vector3(-60.0, y, -8.5))
	timber(green * 0.9, -60.0, 0.42)
	k.box(S, Vector3(3.9, 0.86, 1.05), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.43, -8.5)), 0.006)
	for q in 13:
		use(Kit.TIMBER, green * rng.randf_range(0.80, 1.02), 0.42, rng.randf())
		k.box(S, Vector3(0.285, 0.78, 0.02), Transform3D(Basis.IDENTITY, Vector3(-61.8 + 0.30 * float(q), y + 0.45, -7.968)), 0.004)
	use(Kit.TERRAZZO, Color(0.42, 0.41, 0.38), 0.45, 0.4)
	k.box(S, Vector3(4.0, 0.05, 1.2), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.89, -8.5)), 0.012)
	solid(Vector3(4.0, 0.92, 1.2), Transform3D(Basis.IDENTITY, Vector3(-60.0, y + 0.46, -8.5)))
	# the icebox, its door hung open
	var ib := at(-55.2, y, -13.95, 0.05)
	steel(PAINT, Color(0.56, 0.57, 0.52), 0.55, 0.45)
	k.box(M, Vector3(0.80, 1.70, 0.66), ib.translated_local(Vector3(0.0, 0.87, 0.0)), 0.06)
	steel(TRIM, Color(0.03, 0.03, 0.03), 0.5, 0.35)
	k.box(M, Vector3(0.66, 1.05, 0.01), ib.translated_local(Vector3(0.0, 1.02, 0.332)), 0.0)
	steel(PAINT, Color(0.56, 0.57, 0.52), 0.5, 0.45)
	k.box(M, Vector3(0.78, 1.16, 0.10), ib * Transform3D(Basis(Vector3.UP, -1.1), Vector3(-0.38, 1.02, 0.36)) * Transform3D(Basis.IDENTITY, Vector3(0.39, 0.0, 0.05)), 0.05)
	solid(Vector3(0.8, 1.75, 0.75), ib.translated_local(Vector3(0.0, 0.87, 0.0)), "steel")

# What has come off the ceilings and the walls in twenty winters, more of it and blacker to the east.
func _litter() -> void:
	k.small = true
	for lv in 3:
		var y: float = TOP[lv]
		var to: float = [-24.0, -21.0, -33.0][lv]
		var x := W + 0.8
		while x < to:
			for q in 5 + int(burn(x) * 15.0):
				var p := Vector2(x + rng.randf_range(0.0, 3.0), rng.randf_range(N + 0.5, F - 0.5))
				if not stands(lv, p.x, p.y, gale) or not stands(lv, p.x + 0.4, p.y, gale):
					continue
				k.cell(Vector3(p.x, 0.0, p.y))
				var open := light(lv, p.x, p.y)
				var luck := rng.randf()
				var turn := Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), rng.randf() * TAU, rng.randf_range(-0.10, 0.10)))
				if luck < 0.30 + burn(x) * 0.25:
					use(Kit.CHAR if burn(x) > 0.25 else Kit.BOARD, OAK * 0.8, open, rng.randf())
					k.box(S, Vector3(rng.randf_range(0.3, 1.3), rng.randf_range(0.02, 0.05), rng.randf_range(0.05, 0.13)), Transform3D(turn, Vector3(p.x, y + 0.04, p.y)), 0.0)
				elif luck < 0.86:
					use(Kit.PLASTER, paint(lv, p.x, p.y).lerp(Color(0.56, 0.55, 0.51), rng.randf()), open, rng.randf())
					var n := 3 + rng.randi() % 3
					var pts := PackedVector2Array()
					var r := rng.randf_range(0.07, 0.30)
					for i in n + 1:
						var a := TAU * float(i) / float(n + 1) + rng.randf_range(-0.3, 0.3)
						pts.append(Vector2(cos(a), sin(a)) * r * rng.randf_range(0.6, 1.15))
					k.prism(S, pts, 0.02, Transform3D(turn * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(p.x, y + 0.025, p.y)), false)
				else:
					lump(Vector3(p.x, y + 0.04, p.y), rng.randf_range(0.08, 0.2), open)
			x += 3.0
	k.small = false

# ---- round it ----

func _garden_wall(x0: float, x1: float, z: float, h: float) -> void:
	var x := x0
	while x < x1 - 0.1:
		var l := minf(3.0, x1 - x)
		var t := h * (1.0 + 0.35 * Kit.soft(x * 0.7, z)) * (0.55 if x < x0 + 0.1 or x + l > x1 - 0.1 else 1.0)
		k.cell(Vector3(x, 0.0, z))
		use(Kit.FIELDSTONE, Color(0.50, 0.475, 0.44), 1.0, rng.randf())
		k.box(S, Vector3(l + 0.02, t + 0.3, 0.46), Transform3D(Basis.IDENTITY, Vector3(x + l * 0.5, t * 0.5 - 0.15, z)), 0.04)
		k.ledge(Vector3(x - 0.05, t, z), Vector3(x + l + 0.05, t, z), 0.42, 0.17 * (1.6 if gale else 1.0), x)
		solid(Vector3(l, t, 0.45), Transform3D(Basis.IDENTITY, Vector3(x + l * 0.5, t * 0.5, z)))
		x += l
	for i in 9:
		var e := x0 - rng.randf_range(0.1, 1.2) if rng.randf() < 0.5 else x1 + rng.randf_range(0.1, 1.2)
		use(Kit.ROCKS, Color(0.46, 0.44, 0.41), 1.0, rng.randf())
		k.put(S, Kit.stones()[rng.randi() % Kit.LUMPS], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.2, 0.42)), Vector3(e, 0.08, z + rng.randf_range(-0.7, 0.7))))

func _yard() -> void:
	_ours = false
	for e: Array in [[-66.0, -58.0, 19.2, 0.9], [-56.0, -43.0, 19.2, 0.9], [-35.0, -27.0, 19.2, 0.9], [-66.0, -59.0, -40.0, 1.3], [-55.0, -44.0, -40.0, 1.2], [-40.0, -31.0, -40.0, 1.4], [-27.0, -21.0, -41.5, 1.0]]:
		_garden_wall(e[0], e[1], e[2], e[3])
	_saloon()
	_pergola()
	_pool(Vector2(-14.0, -30.0))
	for q: Vector3 in [Vector3(-60.0, -21.0, 1.2), Vector3(-40.0, -33.0, 1.0), Vector3(-56.0, -31.0, 0.9), Vector3(-29.5, -20.5, 1.3), Vector3(-64.0, -35.0, 1.4), Vector3(-47.0, -36.5, 1.1), Vector3(-34.0, -37.0, 1.3),
			Vector3(-62.0, 21.5, 0.9), Vector3(-8.0, 18.5, 1.2), Vector3(-26.0, -18.3, 0.8), Vector3(-4.5, -18.5, 1.4), Vector3(-70.0, 3.0, 1.3), Vector3(-70.2, -12.0, 1.1)]:
		saplings.append([Land.on(q.x, q.y, -0.05), q.z])

# A car that stood in the drive when it burnt, shunted off the road last night
# by what the Redoubt has on the front of its column, up on its side in the bank.
func _saloon() -> void:
	const Cars = preload("res://scripts/causeway_cars.gd")
	var c := Cars.new(k)
	var p := Vector2(-12.6, 19.8)
	k.cell(Vector3(p.x, 0.0, p.y))
	var o := Transform3D(Basis.from_euler(Vector3(0.06, 1.95, 1.18)), Land.on(p.x, p.y, 0.74))
	c.car(o, {"kind": 0, "burnt": true, "hit": 0.8, "glass": 0.0, "seed": 41})
	c.k = null
	solid(Vector3(1.35, 1.75, 4.5), o.translated_local(Vector3(0.0, 0.62, 0.0)), "steel")
	k.drift(Land.on(p.x + 0.2, p.y + 1.1), Vector2(2.6, 1.3), 0.55, 0.4, 2.0, Callable(Land, "height"))

# Behind the house: a pergola, half of it down.
func _pergola() -> void:
	for q in 4:
		for z: float in [-22.0, -27.0]:
			var x := -52.0 + float(q) * 6.0
			var y := Land.height(x, z)
			k.cell(Vector3(x, 0.0, z))
			if gale and (q + (1 if z < -24.0 else 0)) % 2 == 1:
				beam_down(Vector3(x - 0.3, y + 0.16, z), Vector3(x - 3.4, y + 0.14, z - 1.2), 0.2)
				continue
			use(Kit.CHAR, Color.WHITE, 1.0, rng.randf())
			k.box(S, Vector3(0.20, 3.4, 0.20), Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02)), Vector3(x, y + 1.6, z)), 0.015)
			solid(Vector3(0.22, 3.3, 0.22), Transform3D(Basis.IDENTITY, Vector3(x, y + 1.65, z)), "wood")
			k.pillow(Transform3D(Basis.IDENTITY, Vector3(x, y + 3.30, z)), 0.22, 0.22, 0.10, x)
	k.cell(Vector3(-43.0, 0.0, -24.0))
	if gale:
		beam_down(Vector3(-52.5, 0.2, -21.4), Vector3(-34.5, 0.2, -20.6), 0.2)
		beam_down(Vector3(-54.5, 0.18, -26.5), Vector3(-52.0, 0.18, -21.6), 0.18)
		beam_down(Vector3(-41.0, 0.2, -27.6), Vector3(-32.5, 0.22, -28.8), 0.2)
		return
	for e: Array in [[Vector3(-52.4, 3.42, -22.0), Vector3(-33.6, 3.42, -22.0)], [Vector3(-52.4, 3.42, -27.0), Vector3(-45.6, 3.42, -27.0)], [Vector3(-52.0, 3.58, -21.4), Vector3(-52.0, 3.58, -27.6)],
			[Vector3(-49.0, 3.58, -21.4), Vector3(-49.0, 3.58, -27.6)], [Vector3(-46.0, 3.55, -21.6), Vector3(-46.0, 0.25, -26.4)], [Vector3(-40.0, 3.40, -27.0), Vector3(-33.4, 0.3, -27.6)], [Vector3(-40.0, 3.58, -21.4), Vector3(-39.6, 3.58, -24.0)]]:
		beam_down(e[0], e[1], 0.2)

# The pool: a deck a metre and a half up round it, the pool sunk in that to the
# ground, empty but for the snow; steps up from the garden and down into its end.
func _pool(c: Vector2) -> void:
	const UP := 1.5
	var tile := Color(0.40, 0.55, 0.56)
	var y := Land.height(c.x, c.y)
	var deck := func(x0: float, x1: float, z0: float, z1: float) -> void:
		k.cell(Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5))
		use(Kit.TERRAZZO, Color(0.52, 0.50, 0.46), 1.0, 0.5)
		k.box(S, Vector3(x1 - x0, 0.12, z1 - z0), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y + UP - 0.06, (z0 + z1) * 0.5)), 0.01)
		use(Kit.FIELDSTONE, Color(0.50, 0.475, 0.44), 1.0, 0.5)
		k.box(S, Vector3(x1 - x0 - 0.08, UP + 0.1, z1 - z0 - 0.08), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y + UP * 0.5 - 0.16, (z0 + z1) * 0.5)), 0.02)
		solid(Vector3(x1 - x0, UP, z1 - z0), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y + UP * 0.5, (z0 + z1) * 0.5)))
	deck.call(c.x - 8.5, c.x + 8.5, c.y - 7.0, c.y - 4.0)
	deck.call(c.x - 8.5, c.x + 8.5, c.y + 4.0, c.y + 7.0)
	deck.call(c.x - 8.5, c.x - 5.5, c.y - 4.0, c.y + 4.0)
	deck.call(c.x + 5.5, c.x + 8.5, c.y - 4.0, c.y + 4.0)
	k.cell(Vector3(c.x, 0.0, c.y))
	solid(Vector3(11.0, 0.2, 8.0), Transform3D(Basis.IDENTITY, Vector3(c.x, y, c.y)))
	use(Kit.TILE_, tile, 1.0, 0.3)
	k.quad(S, Vector3(c.x - 5.5, y + 0.1, c.y + 4.0), Vector3(c.x + 5.5, y + 0.1, c.y + 4.0), Vector3(c.x + 5.5, y + 0.1, c.y - 4.0), Vector3(c.x - 5.5, y + 0.1, c.y - 4.0), Vector2(0, 0), Vector2(11, 0), Vector2(11, 8), Vector2(0, 8))
	for e: Array in [[Vector3(-5.5, 0, -4.0), Vector3(5.5, 0, -4.0), Vector3(0, 0, 1)], [Vector3(5.5, 0, 4.0), Vector3(-5.5, 0, 4.0), Vector3(0, 0, -1)], [Vector3(-5.5, 0, 4.0), Vector3(-5.5, 0, -4.0), Vector3(1, 0, 0)], [Vector3(5.5, 0, -4.0), Vector3(5.5, 0, 4.0), Vector3(-1, 0, 0)]]:
		var o := Vector3(c.x, y, c.y) + (e[2] as Vector3) * 0.02
		var a: Vector3 = o + e[0]
		var b: Vector3 = o + e[1]
		var l := a.distance_to(b)
		use(Kit.TILE_, tile, 0.9, 0.3)
		k.quad(S, a + Vector3(0, 0.1, 0), b + Vector3(0, 0.1, 0), b + Vector3(0, UP, 0), a + Vector3(0, UP, 0), Vector2(0, 1.4), Vector2(l, 1.4), Vector2(l, 0), Vector2(0, 0))
		use(Kit.CONCRETE, GREY * 1.1, 1.0, 0.5)
		k.beam(S, a - (e[2] as Vector3) * 0.16 + Vector3(0, UP + 0.04, 0), b - (e[2] as Vector3) * 0.16 + Vector3(0, UP + 0.04, 0), 0.38, 0.09, 0.015)
		k.ledge(a - (e[2] as Vector3) * 0.2 + Vector3(0, UP + 0.08, 0), b - (e[2] as Vector3) * 0.2 + Vector3(0, UP + 0.08, 0), 0.34, 0.12, a.x)
	_steps(Vector3(c.x - 12.9, y, c.y + 0.5), Vector3(c.x - 8.5, y + UP, c.y + 0.5), 3.0)
	_steps(Vector3(c.x - 1.7, y + 0.1, c.y), Vector3(c.x - 5.5, y + UP, c.y), 2.8)
	_steps(Vector3(c.x + 3.0, y, c.y + 11.4), Vector3(c.x + 3.0, y + UP, c.y + 7.0), 3.0)
	# snow in it, on it, and the frame of a board that burnt to a stub
	for e: Array in [[c.x + 3.4, c.y - 2.6, 2.3, 0.75, y + 0.1], [c.x + 3.9, c.y + 2.4, 1.6, 0.45, y + 0.1], [c.x - 7.2, c.y - 5.6, 1.5, 0.4, y + UP], [c.x + 7.0, c.y + 5.2, 1.6, 0.45, y + UP]]:
		k.drift(Vector3(e[0], e[4], e[1]), Vector2(float(e[2]), float(e[2]) * 0.7), float(e[3]) * (1.4 if gale else 1.0), rng.randf() * TAU, e[0])
	use(Kit.CHAR, Color.WHITE, 1.0, 0.5)
	k.box(S, Vector3(1.5, 0.07, 0.5), Transform3D(Basis(Vector3.BACK, 0.05), Vector3(c.x + 6.4, y + UP + 0.42, c.y - 1.0)), 0.01)
	steel(RUST, Color(0.6, 0.6, 0.6), 0.6)
	for z: float in [-0.2, 0.2]:
		k.tube(M, PackedVector3Array([Vector3(c.x + 6.9, y + UP, c.y - 1.0 + z), Vector3(c.x + 6.7, y + UP + 0.36, c.y - 1.0 + z), Vector3(c.x + 5.8, y + UP + 0.36, c.y - 1.0 + z)]), 0.025, -1.0, 6)
	for z: float in [1.9, 2.5]:
		steel(BRIGHT, Color(0.42, 0.42, 0.41), 0.5)
		k.tube(M, PackedVector3Array([Vector3(c.x + 6.3, y + UP, c.y + z), Vector3(c.x + 6.25, y + UP + 0.75, c.y + z), Vector3(c.x + 5.9, y + UP + 0.9, c.y + z), Vector3(c.x + 5.55, y + UP + 0.7, c.y + z), Vector3(c.x + 5.42, y + 0.5, c.y + z)]), 0.02, -1.0, 7)

# Steps out of doors, solid under, no rail.
func _steps(foot: Vector3, top: Vector3, width: float) -> void:
	flights.append([foot, top, width, "stair"])
	var d := top - foot
	var bs := Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0.0))
	solid(Vector3(width, 0.3, d.length() + 0.6), Transform3D(bs, foot + d * 0.5 - d.normalized() * 0.3 - Vector3(0.0, SINK, 0.0)))
	k.cell((foot + top) * 0.5)
	var n := roundi(d.y / 0.17)
	var run := Vector3(d.x, 0.0, d.z) / float(n)
	var side := run.normalized().cross(Vector3.UP)
	for i in n:
		var h := d.y * float(i + 1) / float(n)
		use(Kit.CONCRETE, GREY * 1.05, 1.0, rng.randf())
		k.box(S, Vector3(width, h + 0.2, run.length() + 0.02), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), foot + run * (float(i) + 0.5) + Vector3(0.0, h * 0.5 - 0.1, 0.0)), 0.012)
		var c := foot + run * (float(i) + 0.62) + Vector3(0.0, h, 0.0)
		k.ledge(c - side * width * 0.48, c + side * width * 0.48, run.length() * 0.62, 0.05 * (1.8 if gale else 1.0), c.x + h)

func let_go() -> void:
	art = null
	k = null
	fk = null
