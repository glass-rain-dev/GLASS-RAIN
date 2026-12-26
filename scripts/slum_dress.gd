extends RefCounted
# ---------------------------------------------------------------------------
# The slums lived in: what is in each room and along each way, what is on the
# roofs, what hangs over the alleys, and the three open places, the street, the
# scrapyard and the pitch at the top. slum.gd has built the walls by now; this
# goes round them after (slum_stuff.gd has the things themselves). Nothing big
# is stood where it would shut a way: along a wall, and not within reach of a
# door.
# ---------------------------------------------------------------------------
const Plan = preload("res://scripts/slum_plan.gd")
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const Stuff = preload("res://scripts/slum_stuff.gd")
const Signs = preload("res://scripts/slum_signs.gd")
const Light = preload("res://scripts/slum_light.gd")

const H := Plan.HALF
const LAMPS := 34            # real lamps, at most: the rest of the light is only in slum_light.gd's picture

var slum: RefCounted         # slum.gd
var game: Node3D
var kit: Kit
var put: Shacks
var stuff: Stuff
var signs: Signs
var light: Light
var gale := false
var rng := RandomNumberGenerator.new()
var lamps: Array = []        # [the lamp, its rest]: slum_life.gd makes some of them fail
var _clear: Array = []       # [middle (x, z), radius]: kept bare, for the pods

func _init(of: RefCounted, sd: int) -> void:
	slum = of
	game = of.game
	kit = of.kit
	put = of.put
	stuff = of.stuff
	signs = of.signs
	light = of.light
	gale = of.gale
	rng.seed = sd
	for s: Array in game.get("POD_SITES")[19]:
		_clear.append([Vector2(s[0].x, s[0].z), 5.9])
	var into: Vector3 = game.get("POD_ARRIVE")[19][0]
	_clear.append([Vector2(into.x, into.z), 5.9])

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]

func bare(p: Vector2, r := 0.6) -> bool:
	for c: Array in _clear:
		if p.distance_to(c[0]) < c[1] + r:
			return false
	return true

# A lamp that lights what walks under it as well as the walls.
func lamp(p: Vector3, k := 1.0, reach := 6.5, cold := false) -> void:
	if lamps.size() >= LAMPS:
		return
	var l: OmniLight3D = game.call("_omni", p, Color(0.8, 0.94, 1.0) if cold else Color(1.0, 0.66, 0.36), reach, 1.15 * k)
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	lamps.append([l, 1.15 * k])

func go() -> void:
	for z: String in slum.plan.rooms:
		_room(slum.plan.rooms[z], z)
	for c: Plan.Cell in slum.plan.cells:
		if c.zone == "":
			_way(c)
	_tops()
	_yard()
	_pitch()
	_street()
	_posters()

# ------------------------------------------------------------------ rooms ----

# A place against a wall of a cell: its middle on the floor `off` out from the
# wall, facing away from it. Nothing if there is a way through there.
func _against(c: Plan.Cell, d: int, off: float, along := 0.0) -> Variant:
	if c.way[d] == "door" or c.way[d] == "open":
		return null
	var e: Array = slum.side(c.i, c.j, d)
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	var out: Vector2 = e[2]
	var m := a.lerp(b, 0.5 + along / a.distance_to(b)) - out * off
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(m.x, c.lo * H, m.y))

func _room(cells: Array, zone: String) -> void:
	if slum.under(cells[0].lo * H):
		return                   # (all of it afloat somewhere else: slum_storm.gd)
	var use := rng.randi() % 5
	var spots := []
	for c: Plan.Cell in cells:
		for d in 4:
			if c.way[d] != "door" and c.way[d] != "open":
				spots.append([c, d])
	for k in spots.size():
		var o := rng.randi_range(k, spots.size() - 1)
		var t: Array = spots[k]
		spots[k] = spots[o]
		spots[o] = t
	var n := mini(spots.size(), clampi(cells.size(), 2, 5))
	var had := {}
	for k in n:
		var c: Plan.Cell = spots[k][0]
		var d: int = spots[k][1]
		var key := Vector2i(c.i, c.j)
		if had.has(key) and had[key] >= 2:
			continue
		had[key] = had.get(key, 0) + 1
		_furniture(c, d, use, k)
	# its lamp
	var m: Plan.Cell = cells[rng.randi() % cells.size()]
	var p2 := Plan.middle(m.i, m.j)
	var top := Vector3(p2.x + f(-0.3, 0.3), m.lo * H + 2.0 * H - Plan.SLAB, p2.y + f(-0.3, 0.3))
	if rng.randf() < (0.85 if not gale else 0.45) and not slum.bare.has(zone):
		var p := stuff.bulb(top, f(0.7, 1.1), 1.15)
		lamp(p, 0.9)
	# something on the floor
	var q: Plan.Cell = cells[rng.randi() % cells.size()]
	var qm := Plan.middle(q.i, q.j)
	if rng.randf() < 0.6:
		stuff.chair(Stuff.put_at(Vector3(qm.x + f(-0.7, 0.7), q.lo * H, qm.y + f(-0.7, 0.7)), f(0.0, TAU)), Color(-1, 0, 0), rng.randf() < 0.3)
	if rng.randf() < 0.5:
		kit.tarp(Vector3(qm.x - f(0.7, 1.1), q.lo * H + 0.012, qm.y - f(0.5, 0.8)), Vector3(f(1.5, 2.1), 0.0, f(-0.2, 0.2)), Vector3(f(-0.2, 0.2), 0.0, f(1.1, 1.6)), pick(Shacks.WASH), 0.004, 0.9, 0.0)

func _furniture(c: Plan.Cell, d: int, use: int, k: int) -> void:
	var r := rng.randf()
	if use <= 1:
		# somebody's home
		match (k + rng.randi() % 2) % 5:
			0:
				var x = _against(c, d, 0.62)
				if x != null:
					stuff.bed(x * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
			1:
				var x = _against(c, d, 0.42)
				if x != null:
					stuff.kitchen(x)
			2:
				var x = _against(c, d, 0.45)
				if x != null:
					stuff.table(x, 1.1, 0.6, false)
					stuff.telly(x * Transform3D(Basis(), Vector3(0.1, 0.756, 0.0)), rng.randf() < 0.45 and not gale)
			3:
				var x = _against(c, d, 0.3)
				if x != null:
					stuff.cupboard(x)
			_:
				var x = _against(c, d, 0.55)
				if x != null:
					stuff.sofa(x)
	elif use == 2:
		# a workshop
		if r < 0.45:
			var x = _against(c, d, 0.42)
			if x != null:
				stuff.table(x, 1.7, 0.66)
		elif r < 0.75:
			var x = _against(c, d, 0.24)
			if x != null:
				stuff.shelf(x, 1.3, 1.75, 0.8)
		else:
			var x = _against(c, d, 0.45)
			if x != null:
				stuff.tyres(x, rng.randi_range(3, 6))
	elif use == 3:
		# somewhere things are kept
		if r < 0.4:
			var x = _against(c, d, 0.5, f(-0.6, 0.2))
			if x != null:
				stuff.crate(x, f(0.7, 0.85))
				if rng.randf() < 0.6:
					stuff.crate(x * Transform3D(Basis(Vector3.UP, f(-0.2, 0.2)), Vector3(0.9, 0.0, 0.05)), f(0.55, 0.75))
		elif r < 0.7:
			var x = _against(c, d, 0.24)
			if x != null:
				stuff.shelf(x, 1.4, 1.9, 0.9)
		elif r < 0.85:
			var x = _against(c, d, 0.6)
			if x != null:
				stuff.sacks(x, 6, false)
		else:
			var x = _against(c, d, 0.42)
			if x != null:
				stuff.drum(x)
				stuff.drum(x * Transform3D(Basis(), Vector3(0.62, 0.0, 0.04)))
	else:
		# where people sleep in rows
		var x = _against(c, d, 1.05, f(-0.5, 0.5))
		if x != null and rng.randf() < 0.75:
			stuff.mattress(x)
		else:
			var y = _against(c, d, 0.3)
			if y != null:
				stuff.sacks(y, 3, rng.randf() < 0.5)

# ------------------------------------------------------------------- ways ----

func _way(c: Plan.Cell) -> void:
	var m := Plan.middle(c.i, c.j)
	var y := c.lo * H
	var key := Vector2i(c.i, c.j)
	var s = slum.span_at(c.i, c.j, y + 1.0)
	if s == null:
		return
	var roofed: bool = s.y1 < 500.0
	if c.dir < 0 and not slum.under(y) and bare(m, 1.0) and not (c.i >= 20 and c.j >= 14 and c.layer == 0) and not (c.i >= 8 and c.i <= 17 and c.j <= 5):
		for d in 4:
			if c.to[d] != null or c.way[d] != "" or rng.randf() > 0.34:
				continue
			# only against a wall
			var nb: Vector2i = key + Plan.STEP[d]
			if slum.top(nb.x, nb.y) < y + 1.8 or slum.span_at(nb.x, nb.y, y + 1.0) != null:
				continue
			_kerb(_against(c, d, 0.36, f(-0.8, 0.8)), y > 0.0 and c.layer > 0)
			break
	if roofed:
		if c.dir < 0 and s.sky < 0.42 and (c.i * 3 + c.j * 5) % 4 == 0 and rng.randf() < (0.9 if not gale else 0.45):
			var p := stuff.bulb(Vector3(m.x, minf(s.y1, y + 4.0) - 0.02, m.y), f(0.35, 0.7), 1.0)
			lamp(p, 0.8)
		return
	# what is strung over it, wall to wall
	if c.dir >= 0 or not bare(m, 1.5):
		return
	for ax in 2:
		if rng.randf() > 0.3:
			continue
		var d0 := 1 if ax == 0 else 0
		var d1 := 3 if ax == 0 else 2
		var a = _hook(key, d0, y)
		var b = _hook(key, d1, y)
		if a == null or b == null:
			continue
		var h := f(2.95, 3.5)
		var pa: Vector3 = a + Vector3.UP * h
		var pb: Vector3 = b + Vector3.UP * (h + f(-0.15, 0.25))
		var r := rng.randf()
		if r < 0.5:
			if not gale or rng.randf() < 0.3:
				stuff.washing(pa, pb, 0.8)
		elif r < 0.66 and not gale:
			# a cloth against the sun
			var t := (pb - pa).normalized()
			var w := t.cross(Vector3.UP).normalized() * f(1.4, 2.1)
			kit.tarp(pa + Vector3.UP * 0.45 - w * 0.5, pb - pa, w + Vector3.UP * f(-0.25, 0.1), pick(Shacks.CLOTHS), f(0.15, 0.35), 0.6, 0.5)
		else:
			for k in rng.randi_range(1, 4):
				stuff.cable(pa + Vector3.UP * f(0.4, 1.6), pb + Vector3.UP * f(0.4, 1.6), f(0.15, 0.6))

# Where a line can be tied on the far side of an edge: a wall that goes up past it.
func _hook(key: Vector2i, d: int, y: float) -> Variant:
	var nb: Vector2i = key + Plan.STEP[d]
	if slum.top(nb.x, nb.y) < y + 3.8 or slum.span_at(nb.x, nb.y, y + 3.3) != null:
		return null
	var e: Array = slum.side(key.x, key.y, d)
	var m := (e[0] as Vector2).lerp(e[1], f(0.3, 0.7)) - (e[2] as Vector2) * 0.12
	return Vector3(m.x, y, m.y)

# Something stood out of the way against a wall.
func _kerb(x: Variant, up: bool) -> void:
	if x == null:
		return
	var r := rng.randf()
	if r < 0.14:
		stuff.drum(x)
	elif r < 0.26:
		stuff.tyres(x, rng.randi_range(2, 5))
	elif r < 0.4:
		for k in rng.randi_range(2, 4):
			stuff.plant(x * Transform3D(Basis(Vector3.UP, f(0.0, 6.0)), Vector3(-0.6 + 0.4 * float(k), 0.0, f(-0.05, 0.1))))
	elif r < 0.52:
		stuff.sacks(x, 4)
	elif r < 0.62:
		stuff.gas(x)
		stuff.gas(x * Transform3D(Basis(), Vector3(0.36, 0.0, 0.03)))
	elif r < 0.72:
		stuff.crate(x, 0.62)
	elif r < 0.8:
		stuff.chair(x * Transform3D(Basis(Vector3.UP, f(-0.4, 0.4)), Vector3.ZERO))
	elif r < 0.9 and not up:
		stuff.pallet(x * Transform3D(Basis.from_euler(Vector3(-1.32, 0.0, 0.0)), Vector3(0.0, 0.5, 0.18)))
	else:
		stuff.cooler(x * Transform3D(Basis(), Vector3(0.0, 0.0, 0.1)))

# ------------------------------------------------------------------ roofs ----

func _tops() -> void:
	for m in slum.masses:
		var key: Vector2i = m.cols[rng.randi() % m.cols.size()]
		if (slum.stacks[key].back()).mass != m:
			continue
		var p2 := Plan.middle(key.x, key.y)
		var p := Vector3(p2.x + f(-0.5, 0.5), m.top_at(p2) + 0.04, p2.y + f(-0.5, 0.5))
		var r := rng.randf()
		if r < 0.17 and not (gale and rng.randf() < 0.5):
			stuff.tank(Stuff.put_at(p, f(0.0, 6.0)), f(0.85, 1.15))
		elif r < 0.42:
			stuff.dish(Stuff.put_at(p, f(-0.5, 0.5) + 2.6), f(0.6, 0.95))
		elif r < 0.52:
			stuff.junk(Stuff.put_at(p, 0.0), 0.7, 0.35, false)
		elif r < 0.6:
			# an aerial
			kit.rod(p, p + Vector3(0.0, 2.3, 0.0), 0.016, Color("8f9496"), Kit.PLATE, 0.7)
			for k in 5:
				kit.rod(p + Vector3(-0.42 + 0.04 * float(k), 2.2, -0.36 + 0.18 * float(k)), p + Vector3(0.42 - 0.04 * float(k), 2.2, -0.36 + 0.18 * float(k)), 0.006, Color("a8acae"), Kit.PLATE, 0.4)
			kit.rod(p + Vector3(0.0, 2.2, -0.4), p + Vector3(0.0, 2.2, 0.42), 0.009, Color("a8acae"), Kit.PLATE, 0.4)
		elif r < 0.66:
			stuff.chair(Stuff.put_at(p, f(0.0, 6.0)))
	# wires from roof to roof, over everything
	var posts := []
	for k in 26:
		var m = slum.masses[rng.randi() % slum.masses.size()]
		var key: Vector2i = m.cols[0]
		if (slum.stacks[key].back()).mass != m or key.x < 2 or key.x > 25 or key.y < 7:
			continue
		var p2 := Plan.middle(key.x, key.y)
		var p := Vector3(p2.x, m.top_at(p2), p2.y)
		kit.beam(p - Vector3.UP * 0.3, p + Vector3(f(-0.15, 0.15), 3.4, f(-0.15, 0.15)), 0.12, 0.12, pick(Shacks.WOODS), Kit.BOARD, 0.8)
		kit.beam(p + Vector3(-0.5, 3.1, 0.0), p + Vector3(0.5, 3.1, 0.0), 0.08, 0.08, pick(Shacks.WOODS), Kit.BOARD, 0.8)
		posts.append(p + Vector3.UP * 3.1)
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			var far: float = (posts[i] as Vector3).distance_to(posts[j])
			if far < 17.0 and rng.randf() < 0.62:
				for k in rng.randi_range(1, 3):
					stuff.cable(posts[i] + Vector3(f(-0.45, 0.45), 0.05, 0.0), posts[j] + Vector3(f(-0.45, 0.45), 0.05, 0.0), f(0.3, 1.1), 0.013)

# ----------------------------------------------------------- the scrapyard ----

func _yard() -> void:
	# bales of it along the east side and in the corners, stacked like walls
	for q: Array in [[37.0, -1.4, 0.1, 3], [37.2, 0.4, -0.05, 2], [36.9, 5.6, 0.04, 3], [35.4, 5.7, 0.1, 1], [36.9, 7.3, 1.6, 2], [20.4, 9.4, 0.3, 2], [21.9, 10.0, 0.2, 1], [33.2, 10.6, 0.05, 2]]:
		for k in int(q[3]):
			stuff.bale(Stuff.put_at(Vector3(q[0] + f(-0.08, 0.08), 0.95 * float(k), q[1] + f(-0.08, 0.08)), PI * 0.5 + q[2] + f(-0.09, 0.09)))
	wreck(Stuff.put_at(Vector3(35.6, 0.0, 2.6), 0.5), Color("8f3f34"))
	wreck(Stuff.put_at(Vector3(21.0, 0.0, -1.5), 1.45), Color("6a7f8a"))
	wreck(Stuff.put_at(Vector3(20.9, 1.22, -1.7), 1.7), Color("a08a4a"))
	stuff.junk(Stuff.put_at(Vector3(26.0, 0.0, 10.2)), 1.5, 1.25)
	stuff.junk(Stuff.put_at(Vector3(20.2, 0.0, 5.4)), 1.2, 1.0)
	stuff.junk(Stuff.put_at(Vector3(29.2, 0.0, -5.0)), 1.0, 0.8)
	stuff.tyres(Stuff.put_at(Vector3(23.6, 0.0, 9.8)), 6)
	stuff.tyres(Stuff.put_at(Vector3(24.1, 0.0, 10.3)), 4)
	stuff.drum(Stuff.put_at(Vector3(30.4, 0.0, 10.6)))
	stuff.drum(Stuff.put_at(Vector3(31.0, 0.0, 10.9)))
	stuff.drum(Stuff.put_at(Vector3(29.4, 0.0, 10.3), 0.7), Color("8f4a34"), true)
	stuff.pallet(Stuff.put_at(Vector3(34.9, 0.0, 8.9), 0.3), 5)
	# a weighbridge man's shade, and his chair
	var a := Vector3(22.0, 3.3, 3.2)
	if not gale:
		kit.tarp(a, Vector3(3.2, 0.25, 0.3), Vector3(-0.2, -0.2, 2.9), Color("2f6fae"), 0.28, 0.6, 0.7)
	for p: Vector3 in [Vector3(22.0, 0.0, 3.2), Vector3(25.2, 0.0, 3.5), Vector3(21.8, 0.0, 6.1), Vector3(25.0, 0.0, 6.4)]:
		kit.beam(p, p + Vector3.UP * 3.35, 0.08, 0.08, pick(Shacks.WOODS), Kit.BOARD, 0.8)

# A car somebody has had everything off: sat on its sills, no glass, no wheels.
func wreck(x: Transform3D, col: Color) -> void:
	kit.frame = x
	var b := func(size: Vector3, p: Vector3, c: Color, turn := Basis(), worn := 0.85) -> void:
		kit.box(size, Transform3D(turn, p), c, Kit.PLATE, worn)
	var dark := Color("2a2622")
	b.call(Vector3(1.62, 0.16, 3.9), Vector3(0.0, 0.24, 0.0), dark)
	for s: float in [-1.0, 1.0]:
		b.call(Vector3(0.05, 0.42, 1.0), Vector3(s * 0.84, 0.52, -1.42), col)
		b.call(Vector3(0.05, 0.5, 1.15), Vector3(s * 0.85, 0.52, -0.32), col.darkened(0.06))
		if s > 0.0:
			b.call(Vector3(0.05, 0.5, 0.95), Vector3(s * 0.85, 0.52, 0.74), col)
		b.call(Vector3(0.05, 0.42, 0.75), Vector3(s * 0.84, 0.55, 1.6), col)
		b.call(Vector3(0.05, 0.1, 3.9), Vector3(s * 0.84, 0.32, 0.0), col.darkened(0.2))
		kit.beam(Vector3(s * 0.8, 0.78, -0.86), Vector3(s * 0.62, 1.32, -0.34), 0.05, 0.07, col, Kit.PLATE, 0.9)
		kit.beam(Vector3(s * 0.82, 0.76, 0.28), Vector3(s * 0.64, 1.33, 0.26), 0.05, 0.08, col, Kit.PLATE, 0.9)
		kit.beam(Vector3(s * 0.8, 0.8, 1.3), Vector3(s * 0.62, 1.32, 0.84), 0.05, 0.08, col, Kit.PLATE, 0.9)
		kit.put(Kit.DRUM, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(0.36, 0.16, 0.36)), Vector3(s * 0.74 + 0.08, 0.2, -1.25)), Color("4a443c"), Kit.PLATE, 1.0)
	b.call(Vector3(1.28, 0.035, 1.24), Vector3(0.0, 1.35, 0.25), col, Basis(Vector3.RIGHT, 0.02))
	b.call(Vector3(1.6, 0.035, 1.12), Vector3(0.0, 0.79, -1.42), col, Basis.from_euler(Vector3(0.05, 0.0, 0.03)))
	b.call(Vector3(1.55, 0.035, 0.7), Vector3(0.0, 0.84, 1.62), col, Basis(Vector3.RIGHT, -0.04))
	b.call(Vector3(1.6, 0.3, 0.06), Vector3(0.0, 0.5, -1.94), Color("8f8c84"))
	b.call(Vector3(1.6, 0.34, 0.06), Vector3(0.0, 0.54, 1.96), col.darkened(0.15))
	b.call(Vector3(1.5, 0.3, 0.12), Vector3(0.0, 0.7, -0.8), dark)
	for s: float in [-0.38, 0.38]:
		kit.box(Vector3(0.52, 0.14, 0.5), Transform3D(Basis(), Vector3(s, 0.42, 0.0)), Color("4a4038"), Kit.CLOTH, 1.0)
		kit.box(Vector3(0.52, 0.55, 0.13), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(s, 0.7, 0.32)), Color("4a4038"), Kit.CLOTH, 1.0)
	kit.slab(Vector3(1.75, 0.82, 4.0), Transform3D(Basis(), Vector3(0.0, 0.41, 0.0)), "steel")
	kit.slab(Vector3(1.4, 0.55, 1.6), Transform3D(Basis(), Vector3(0.0, 1.1, 0.25)), "steel")
	kit.frame = Transform3D()

# --------------------------------------------------------------- the pitch ----

func _pitch() -> void:
	var y := 8.0
	for q: Array in [[-16.4, -37.6, 0.0], [10.6, -37.0, PI]]:
		# a goal of water pipe, half its net left
		kit.frame = Stuff.put_at(Vector3(q[0], y, q[1]), q[2] - PI * 0.5)
		for s: float in [-1.0, 1.0]:
			kit.rod(Vector3(s * 1.8, 0.0, 0.0), Vector3(s * 1.8, 2.1, 0.0), 0.04, Color("d8d4c8"), Kit.PLATE, 0.6)
			kit.rod(Vector3(s * 1.8, 2.1, 0.0), Vector3(s * 1.8, 0.0, 0.9), 0.02, Color("8f8a80"), Kit.PLATE, 0.8)
		kit.rod(Vector3(-1.84, 2.1, 0.0), Vector3(1.84, 2.1, 0.0), 0.04, Color("d8d4c8"), Kit.PLATE, 0.6)
		for k in 11:
			var u := -1.7 + 0.34 * float(k)
			if (k * 7) % 5 != 0:
				kit.rod(Vector3(u, 2.08, 0.02), Vector3(u + f(-0.1, 0.1), 0.02, 0.9), 0.004, Color("b8b4a8"), Kit.PLASTIC, 0.6)
		for k in 5:
			var v := 0.2 + 0.38 * float(k)
			kit.rod(Vector3(-1.75, v, 0.9 * (1.0 - v / 2.1)), Vector3(1.75 if k != 2 else 0.2, v + f(-0.05, 0.05), 0.9 * (1.0 - v / 2.1)), 0.004, Color("b8b4a8"), Kit.PLASTIC, 0.6)
		kit.frame = Transform3D()
	kit.put(Kit.BALL, Transform3D(Basis.from_scale(Vector3(0.23, 0.23, 0.23)), Vector3(-12.6, y + 0.11, -35.4)), Color("c9c4b4"), Kit.PLASTIC, 1.0)
	# people who had nowhere to build have put up tents along the top of it
	for q: Array in [[-10.6, -43.0, 0.2, Color("3a7fb8")], [-7.2, -43.2, -0.1, Color("b8b4a6")], [5.6, -43.1, 0.1, Color("c9762f")], [8.9, -42.6, -0.35, Color("4a5a4a")], [-14.6, -32.2, 1.4, Color("8a3f3a")]]:
		if not bare(Vector2(q[0], q[1]), 0.0) or (gale and rng.randf() < 0.4):
			continue
		stuff.tent(Stuff.put_at(Vector3(q[0], y, q[1]), q[2]), f(2.0, 2.4), f(2.4, 2.8), f(1.5, 1.7), q[3])
		game.get("_no_spawn").append([Vector3(q[0], y + 0.8, q[1]), 1.7])
	if not gale:
		stuff.drum(Stuff.put_at(Vector3(7.2, y, -40.4)), Color("6a4a34"))
		game.call("_brazier", Vector3(-8.8, y, -40.2), 0.55)
		stuff.chair(Stuff.put_at(Vector3(-9.9, y, -39.8), 1.2))
		stuff.chair(Stuff.put_at(Vector3(-8.2, y, -39.0), -0.5))
	stuff.washing(Vector3(-8.9, y + 2.2, -42.0), Vector3(-5.6, y + 2.2, -41.9), 0.8)
	for p: Vector3 in [Vector3(-8.9, y, -42.0), Vector3(-5.6, y, -41.9)]:
		kit.beam(p, p + Vector3.UP * 2.3, 0.06, 0.06, pick(Shacks.WOODS), Kit.BOARD, 0.8)
	stuff.junk(Stuff.put_at(Vector3(10.2, y, -32.0)), 1.1, 0.8)
	stuff.crate(Stuff.put_at(Vector3(4.6, y, -31.6), 0.3), 0.9)
	stuff.crate(Stuff.put_at(Vector3(5.6, y, -31.5), -0.1), 0.75)

# -------------------------------------------------------------- the street ----

func _street() -> void:
	# what was driven here last, and what is left of a market: something to get behind
	wreck(Stuff.put_at(Vector3(-11.5, 0.0, 30.2), 1.25), Color("7f8f8a"))
	wreck(Stuff.put_at(Vector3(13.6, 0.0, 34.6), 1.9), Color("a8683c"))
	wreck(Stuff.put_at(Vector3(27.0, 0.0, 29.4), 0.35), Color("4f6f86"))
	for q: Array in [[-17.6, 35.6, 0.0, Color("2f6fae")], [9.4, 37.4, 0.05, Color("c9762f")], [19.6, 37.3, -0.03, Color("b8b4a6")], [-37.0, 36.6, 0.1, Color("8a3f3a")]]:
		_stall(Stuff.put_at(Vector3(q[0], 0.0, q[1]), q[2]), q[3])
	for q: Array in [[-7.4, 37.6, 0.2], [32.6, 35.0, 1.3], [-22.6, 29.4, 0.1], [19.8, 30.4, 0.7]]:
		stuff.crate(Stuff.put_at(Vector3(q[0], 0.0, q[1]), q[2]), 0.85)
		stuff.crate(Stuff.put_at(Vector3(q[0] + 0.95, 0.0, q[1] + 0.2), q[2] + 0.3), 0.7)
	stuff.junk(Stuff.put_at(Vector3(33.6, 0.0, 30.4)), 1.4, 1.1)
	stuff.junk(Stuff.put_at(Vector3(-19.4, 0.0, 38.2)), 1.2, 0.9)
	stuff.sacks(Stuff.put_at(Vector3(-13.6, 0.0, 25.4)), 9)
	stuff.sacks(Stuff.put_at(Vector3(10.7, 0.0, 25.8)), 7)
	stuff.tyres(Stuff.put_at(Vector3(23.4, 0.0, 33.8)), 5)
	stuff.tyres(Stuff.put_at(Vector3(23.9, 0.0, 34.5)), 3)
	stuff.drum(Stuff.put_at(Vector3(-24.9, 0.0, 36.4)))
	stuff.drum(Stuff.put_at(Vector3(6.2, 0.0, 27.2), 1.0), Color("5f6f4a"), true)
	# lamp posts, their wires in to the shops
	var was := Vector3.ZERO
	for x: float in [-34.0, -13.4, 7.4, 28.6]:
		var p := Vector3(x, 0.0, 38.4)
		kit.beam(p, p + Vector3(f(-0.2, 0.2), 7.2, f(-0.1, 0.1)), 0.2, 0.2, Color("7a6a58"), Kit.BOARD, 0.9)
		kit.beam(p + Vector3(-0.8, 6.7, 0.0), p + Vector3(0.8, 6.7, 0.0), 0.1, 0.1, Color("7a6a58"), Kit.BOARD, 0.9)
		kit.slab(Vector3(0.24, 7.0, 0.24), Transform3D(Basis(), p + Vector3.UP * 3.5), "wood")
		kit.beam(p + Vector3(0.0, 6.0, 0.0), p + Vector3(0.0, 6.3, -1.3), 0.05, 0.05, Color("6a6660"), Kit.PLATE, 0.8)
		kit.box(Vector3(0.26, 0.12, 0.5), Transform3D(Basis(), p + Vector3(0.0, 6.28, -1.5)), Color("8f8c84"), Kit.PLATE, 0.7)
		if x > -20.0 and x < 20.0 and not gale:
			kit.box(Vector3(0.2, 0.03, 0.4), Transform3D(Basis(), p + Vector3(0.0, 6.2, -1.5)), Color(1.0, 0.76, 0.44), Kit.GLOW, 0.0, 4.0)
		var t := p + Vector3(0.0, 6.75, 0.0)
		if was != Vector3.ZERO:
			for s: float in [-0.7, -0.25, 0.25, 0.7]:
				stuff.cable(was + Vector3(s, 0.0, 0.0), t + Vector3(s, 0.0, 0.0), f(0.5, 0.9), 0.014)
		for k in 3:
			stuff.cable(t + Vector3(f(-0.7, 0.7), 0.0, 0.0), Vector3(x + f(-7.0, 7.0), 6.6, 24.1), f(0.4, 1.1), 0.011)
		was = t

# A market stall nobody has stood behind for a while.
func _stall(x: Transform3D, col: Color) -> void:
	kit.frame = x
	for sx: float in [-1.4, 1.4]:
		for sz: float in [-0.7, 0.7]:
			kit.beam(Vector3(sx, 0.0, sz), Vector3(sx, 3.05 if sz > 0.0 else 3.25, sz), 0.06, 0.06, Color("8a7f70"), Kit.BOARD, 0.8)
	kit.frame = Transform3D()
	if not gale:
		kit.tarp(x * Vector3(-1.6, 3.27, -1.0), x.basis * Vector3(3.2, 0.0, 0.0), x.basis * Vector3(0.0, -0.24, 2.0), col, 0.16, 0.7, 0.6)
	stuff.table(x, 2.7, 0.95, false)
	kit.frame = x
	for k in 7:
		kit.box(Vector3(0.36, 0.18, 0.5), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-1.1 + 0.37 * float(k), 0.86, f(-0.1, 0.1))), pick(Shacks.WOODS), Kit.BOARD, 0.7)
	kit.frame = Transform3D()

# ---------------------------------------------------------------- posters ----

func _posters() -> void:
	# Incisor's, all over: the biggest on the front of the row, where you land
	signs.put("poster", Vector3(-14.97, 2.3, 23.0), Vector3(1.0, 0.0, 0.0), 1.5, 0.5, 0.32)
	# (the rest go up on any wall of a way with room for one)
	var up := 0
	var kinds := ["poster", "paper", "poster", "torn", "paper", "poster"]
	var cells: Array = slum.plan.cells
	for tries in 900:
		if up >= 30:
			break
		var c: Plan.Cell = cells[rng.randi() % cells.size()]
		if c.dir >= 0:
			continue
		var d := rng.randi() % 4
		if c.way[d] != "" or c.to[d] != null:
			continue
		var nb: Vector2i = Vector2i(c.i, c.j) + Plan.STEP[d]
		var y := c.lo * H
		if slum.top(nb.x, nb.y) < y + 3.0 or slum.span_at(nb.x, nb.y, y + 1.8) != null:
			continue
		var e: Array = slum.side(c.i, c.j, d)
		var out: Vector2 = e[2]
		var m := (e[0] as Vector2).lerp(e[1], f(0.35, 0.65)) - out * 0.105
		var n: String = kinds[up % kinds.size()]
		signs.put(n, Vector3(m.x, y + f(1.6, 1.95), m.y), Vector3(-out.x, 0.0, -out.y), f(0.85, 1.15) if n == "poster" else f(0.6, 1.0), f(0.4, 0.85), f(0.25, 0.6), 0.0, f(-0.05, 0.05))
		up += 1
