extends RefCounted
# ---------------------------------------------------------------------------
# THE SLUMS (level 19): a hill of shacks behind a row of four shops.
#
# slum_plan.gd draws it: a lattice of cells, each with the ways, rooms and
# flights that stand in it one over another. This reads the plan and builds it.
# Every cell of the lattice is a column: `stacks` holds what is solid in it from
# the ground up (Solid), `spans` what is open (Span). Wherever something solid
# in one column stands beside something open in the next there is a face, and
# slum_shacks.gd clads it; wherever a way runs along a drop there is a rail;
# and wherever nothing was meant to walk, the navmesh is kept out.
# slum_row.gd is the shops, slum_stuff.gd what people left, slum_light.gd the
# light that gets in.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Tex = preload("res://scripts/tex.gd")
const Plan = preload("res://scripts/slum_plan.gd")
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const Light = preload("res://scripts/slum_light.gd")
const Row = preload("res://scripts/slum_row.gd")
const Stuff = preload("res://scripts/slum_stuff.gd")
const Signs = preload("res://scripts/slum_signs.gd")
const Dress = preload("res://scripts/slum_dress.gd")
const Far = preload("res://scripts/slum_far.gd")
const Storm = preload("res://scripts/slum_storm.gd")
const Life = preload("res://scripts/slum_life.gd")
const Tower = preload("res://scripts/slum_tower.gd")
const GROUND = preload("res://scripts/slum_ground.gdshader")
const SKIN = preload("res://scripts/slum_skin.gdshader")

const H := Plan.HALF
const DEEP := -3.0           # the bottom of everything
const SHOP_TOP := 6.0
const SHOP_IN := 4.0
const EDGE := Rect2(-41.4, -46.6, 82.8, 86.2)     # where anyone can be (x, z)
const STREET_END := 40.0
const DEEP_Y := 1.4           # how high the typhoon's water stands: over the street, the shops' floors, the yard and every lowest way
const TORN := 0.3             # the share of the rooms the typhoon has unroofed

enum {BANK, SHACK, FLOOR, ROOF, SHOP}

class Solid:
	var y0 := 0.0
	var y1 := 0.0
	var kind := 0
	var mass: Mass = null
	var shop := false

class Span:
	var key := Vector2i.ZERO
	var y0 := 0.0
	var y1 := 0.0
	var cell: Plan.Cell = null
	var sky := 0.0           # what of the sky gets in (slum_light.gd)
	var shop := -1

# A shut shack: one to four columns under one roof.
class Mass:
	var base := 0.0
	var top := 0.0
	var fall := Vector2.ZERO        # which way its roof runs down, and how steeply
	var mid := Vector2.ZERO
	var cols: Array = []
	var floors := PackedFloat32Array()
	var lid := false                # only a roof, over a room
	var looks: Array = []

	func top_at(p: Vector2) -> float:
		return top - fall.dot(p - mid)

var game: Node3D
var plan: Plan
var kit: Kit
var put: Shacks
var light: Light
var stuff: Stuff
var signs: Signs
var row: Row
var dress: Dress
var far: Far
var storm: Storm
var gale := false
var rng := RandomNumberGenerator.new()
var ground := {}
var stacks := {}
var spans := {}
var masses: Array[Mass] = []
var bare := {}               # the rooms the typhoon has had the roof off (slum_storm.gd)
var _tops := {}
var _skin := {}              # what stands behind the cladding, by kind: [verts, normals]
var _bars: Array[Node3D] = []

func _init(of: Node3D, blown: bool, sd := 1900) -> void:
	game = of
	gale = blown
	rng.seed = sd
	plan = Plan.new()

# ---- the columns ----

func top(i: int, j: int) -> float:
	if j >= Plan.ROWS:
		return 0.0
	return _tops.get(Vector2i(clampi(i, 0, Plan.COLS - 1), clampi(j, 0, Plan.ROWS - 1)), 0.0)

func span_at(i: int, j: int, y: float) -> Span:
	for s: Span in spans.get(Vector2i(i, j), []):
		if y >= s.y0 and y < s.y1:
			return s
	return null

static func is_shop(i: int, j: int) -> bool:
	return j >= 20 and ((i >= 3 and i <= 8) or (i >= 10 and i <= 16) or (i >= 18 and i <= 23))

# Which of the four (west to east).
static func shop_of(i: int) -> int:
	return 0 if i <= 8 else (1 if i <= 12 else (2 if i <= 16 else 3))

func _dist(i: int, j: int) -> String:
	if is_shop(i, j):
		return "roofs"
	if i <= 7:
		return "west"
	if i >= 20 and j >= 12:
		return "yard"
	return "heap" if i <= 19 and j >= 6 else "east"

# How much of the sky is over a place: worked out as it is asked for where it is
# open to it, and kept with the place where there is a roof on it.
func sky_at(s: Span) -> float:
	return light.sky(s.key.x, s.key.y, s.y0 + 1.6) if s.y1 > 500.0 else s.sky

# Whether a floor at `y` is under the typhoon's water.
func under(y: float) -> bool:
	return gale and y < DEEP_Y - 0.3

# A cell's own number, the same whatever has been drawn before it.
static func _hashed(c: Plan.Cell) -> float:
	return Plan._h(c.i + 3, c.j + 11, 71)

# How high the roofs would stand here, in metres: a heap in the middle of it,
# a storey or two everywhere else.
func _crown(i: int, j: int, g: float) -> float:
	if is_shop(i, j):
		return SHOP_TOP + 2.9 + (2.6 if Plan._h(i / 2, j / 2, 31) > 0.86 else 0.0)
	var e := pow((float(i) - 13.5) / 6.4, 2.0) + pow((float(j) - 12.0) / 6.6, 2.0)
	var heap := 12.5 * exp(-e * 1.05) + 6.8
	var own := g + 2.9 + 3.4 * Plan._h(i / 2, j / 2, 41)
	if i >= 8 and i <= 19 and j >= 6 and j <= 18:
		return maxf(own, heap + 3.6 * (Plan._h(i / 2, j / 2, 43) - 0.5))
	return own

func _ground_heights() -> void:
	var known := {}
	for c in plan.cells:
		if c.layer == 0:
			known[Vector2i(c.i, c.j)] = c.lo * H
	for j in Plan.ROWS:
		for i in Plan.COLS:
			var key := Vector2i(i, j)
			if is_shop(i, j):
				ground[key] = 0.0
				continue
			if known.has(key):
				ground[key] = known[key]
				continue
			# (under a shut shack: what is beside it, the nearer the more it says)
			var sum := 0.0
			var w := 0.0
			for r in range(1, 5):
				for dj in range(-r, r + 1):
					for di in range(-r, r + 1):
						if maxi(absi(di), absi(dj)) == r and known.has(Vector2i(i + di, j + dj)):
							var k := 1.0 / float(di * di + dj * dj)
							sum += float(known[Vector2i(i + di, j + dj)]) * k
							w += k
				if w > 0.0:
					break
			ground[key] = sum / w if w > 0.0 else 0.0
	# (and never up through a floor laid over it)
	for c in plan.cells:
		var key := Vector2i(c.i, c.j)
		if not known.has(key) and not is_shop(c.i, c.j):
			ground[key] = minf(ground[key], c.lo * H - Plan.SLAB)

func _solid(list: Array, y0: float, y1: float, kind: int, mass: Mass = null, shop := false) -> void:
	if y1 - y0 < 0.02:
		return
	var s := Solid.new()
	s.y0 = y0
	s.y1 = y1
	s.kind = kind
	s.mass = mass
	s.shop = shop
	list.append(s)

func _new_mass(cols: Array, base: float, to: float) -> Mass:
	var m := Mass.new()
	m.cols = cols
	m.base = base
	m.top = to
	for c: Vector2i in cols:
		m.mid += Plan.middle(c.x, c.y)
	m.mid /= float(cols.size())
	var a := TAU * float(rng.randi() % 4) / 4.0 + rng.randf_range(-0.2, 0.2)
	m.fall = Vector2(cos(a), sin(a)) * rng.randf_range(0.05, 0.15)
	# its storeys, each with a look of its own
	var y := base
	var district := _dist(cols[0].x, cols[0].y)
	while y < to - 0.05:
		m.floors.append(y)
		m.looks.append(put.look(district))
		var h := rng.randf_range(2.5, 3.2)
		if to - y - h < 1.4:
			h = to - y
		y += h
	m.floors.append(to)
	masses.append(m)
	return m

# Everything solid in every column.
func _raise() -> void:
	_ground_heights()
	var done := {}
	# the rooms first: whether a shut shack stands on one's roof
	var attic := {}
	var lids := {}
	for z: String in plan.rooms:
		var cells: Array = plan.rooms[z]
		var c0: Plan.Cell = cells[0]
		var over := 99.0
		var want := 0.0
		for c: Plan.Cell in cells:
			var col: Array = plan.columns[Vector2i(c.i, c.j)]
			var k := col.find(c)
			if k + 1 < col.size():
				over = minf(over, (col[k + 1] as Plan.Cell).lo)
			want += _crown(c.i, c.j, ground[Vector2i(c.i, c.j)]) / float(cells.size())
		var roof_y := (c0.lo + 2.0) * H
		if over > 90.0 and want > roof_y + 2.3 and rng.randf() < 0.55:
			var cols := []
			for c: Plan.Cell in cells:
				cols.append(Vector2i(c.i, c.j))
			attic[z] = _new_mass(cols, roof_y, want)
		else:
			# its own roof, over whatever of it has nothing built on top
			var cols := []
			for c: Plan.Cell in cells:
				if (plan.columns[Vector2i(c.i, c.j)] as Array).back() == c:
					cols.append(Vector2i(c.i, c.j))
			if gale and cols.size() == cells.size() and _hashed(c0) < TORN:
				bare[z] = true
			elif not cols.is_empty():
				var m := _new_mass(cols, roof_y - Plan.SLAB, roof_y + 0.16)
				m.fall *= 0.55
				m.lid = true
				lids[z] = m
	# then the shut ones, a few columns to a shack
	var free := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < Plan.COLS and j < Plan.ROWS and not plan.columns.has(Vector2i(i, j)) and not done.has(Vector2i(i, j))
	var over_mass := {}
	for j in Plan.ROWS:
		for i in Plan.COLS:
			if not free.call(i, j):
				continue
			var w := 1
			var d := 1
			var r := rng.randf()
			if r < 0.36:
				w = 2
			elif r < 0.66:
				d = 2
			elif r < 0.78:
				w = 2
				d = 2
			var cols := []
			for dj in d:
				for di in w:
					var key := Vector2i(i + di, j + dj)
					if free.call(key.x, key.y) and is_shop(key.x, key.y) == is_shop(i, j) and absf(ground[key] - ground[Vector2i(i, j)]) < 1.3 \
							and (not is_shop(i, j) or shop_of(key.x) == shop_of(i)):
						cols.append(key)
			var base := 0.0
			var want := 0.0
			for key: Vector2i in cols:
				done[key] = true
				base += (SHOP_TOP if is_shop(key.x, key.y) else float(ground[key])) / float(cols.size())
				want += _crown(key.x, key.y, ground[key]) / float(cols.size())
			if gale and want > base + 5.4 and rng.randf() < 0.45:
				want -= rng.randf_range(2.6, 3.4)      # (its top storey is all over the street)
			want = _clear_of_ways(cols, maxf(want, base + 2.5))
			var m := _new_mass(cols, base, want)
			for key: Vector2i in cols:
				over_mass[key] = m
	for j in Plan.ROWS:
		for i in Plan.COLS:
			var key := Vector2i(i, j)
			var list := []
			var g: float = ground[key]
			if is_shop(i, j):
				_solid(list, DEEP, SHOP_TOP - Plan.SLAB, SHOP)
				_solid(list, SHOP_TOP - Plan.SLAB, SHOP_TOP, FLOOR, null, true)
				g = SHOP_TOP
			if over_mass.has(key):
				var m: Mass = over_mass[key]
				if not is_shop(i, j):
					_solid(list, DEEP, g, BANK)
				_solid(list, g, m.top, SHACK, m)
			elif plan.columns.has(key):
				var col: Array = plan.columns[key]
				for k in col.size():
					var c: Plan.Cell = col[k]
					var y := c.lo * H
					if k == 0:
						if c.layer == 0:
							_solid(list, DEEP, y, BANK)
						elif not is_shop(i, j):
							_solid(list, DEEP, g, BANK)
							_solid(list, g, y - Plan.SLAB, SHACK, _under(key, g, y))
							_solid(list, maxf(g, y - Plan.SLAB), y, FLOOR)
					else:
						var was: Plan.Cell = col[k - 1]
						var from := (was.lo + 2.0) * H
						if was.zone != "" and y > from + 0.1:
							_solid(list, from - Plan.SLAB, from, ROOF)
							_solid(list, from, y - Plan.SLAB, SHACK, _under(key, from, y))
						_solid(list, y - Plan.SLAB, y, FLOOR)
				var last: Plan.Cell = col.back()
				var roof_y := (last.lo + 2.0) * H
				if bare.has(last.zone):
					pass             # (it has gone)
				elif last.zone != "":
					_solid(list, roof_y - Plan.SLAB, (lids[last.zone] as Mass).top if lids.has(last.zone) else roof_y, ROOF, lids.get(last.zone))
					if attic.has(last.zone):
						_solid(list, roof_y, (attic[last.zone] as Mass).top, SHACK, attic[last.zone])
				elif plan.closed.has(key):
					var from := (last.hi + 2.0) * H
					var m := _new_mass([key], from, _clear_of_ways([key], from + rng.randf_range(2.6, 3.4)))
					_solid(list, from - Plan.SLAB, from, FLOOR)
					_solid(list, from, m.top, SHACK, m)
			stacks[key] = list
			_tops[key] = (list.back() as Solid).y1 if not list.is_empty() else 0.0
	# and what is left between
	for key: Vector2i in stacks:
		var open := []
		var list: Array = stacks[key]
		var cells: Array = plan.columns.get(key, [])
		if is_shop(key.x, key.y):
			var s := Span.new()
			s.y0 = 0.0
			s.y1 = SHOP_IN
			s.shop = shop_of(key.x)
			s.key = key
			s.sky = [0.16, 0.2, 0.34, 0.62][key.y - 20]
			open.append(s)
		for k in list.size():
			var y: float = (list[k] as Solid).y1
			var to: float = (list[k + 1] as Solid).y0 if k + 1 < list.size() else 1000.0
			if to - y < 0.3:
				continue
			var s := Span.new()
			s.key = key
			s.y0 = y
			s.y1 = to
			for c: Plan.Cell in cells:
				if absf(c.lo * H - y) < 0.05:
					s.cell = c
			open.append(s)
		spans[key] = open

# A shut shack holding a way up.
func _under(key: Vector2i, from: float, to: float) -> Mass:
	return _new_mass([key], from, to - Plan.SLAB)

# A roof that would come just over a way beside it (a lip to trip on) is put
# up to a man's chest, or right over his head.
func _clear_of_ways(cols: Array, want: float) -> float:
	for tries in 3:
		for key: Vector2i in cols:
			for d in 4:
				var nb: Vector2i = key + Plan.STEP[d]
				for c: Plan.Cell in plan.columns.get(nb, []):
					for y: float in [c.lo * H, c.hi * H]:
						if want > y - 0.75 and want < y + 0.95:
							want = y + (1.15 if rng.randf() < 0.45 else 2.7)
						elif want > y + 1.5 and want < y + 2.5:
							want = y + 2.7
	return want

# ---- edges ----

# A side of a cell: its two ends (as seen from inside it, left then right) and which way is out.
func side(i: int, j: int, d: int) -> Array:
	var q := Plan.quad(i, j)
	var a := q[d]
	var b := q[(d + 1) % 4]
	var t := (b - a).normalized()
	return [a, b, Vector2(t.y, -t.x)]

static func up3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

# What of [y0, y1] is open in a column.
func _gaps(key: Vector2i, y0: float, y1: float) -> Array:
	var out := []
	if not stacks.has(key):
		return [[y0, y1]] if key.y >= Plan.ROWS else []
	for s: Span in spans[key]:
		if s.shop >= 0:
			continue
		var a := maxf(y0, s.y0)
		var b := minf(y1, s.y1)
		if b - a > 0.05:
			out.append([a, b, s])
	return out

# ---- built ----

func build() -> void:
	kit = Kit.new(game._navregion)
	put = Shacks.new(kit, rng.randi())
	put.gale = gale
	light = Light.new(self)
	stuff = Stuff.new(kit, put, light, rng.randi())
	signs = Signs.new()
	kit.mats.append(signs.mat)
	row = Row.new(game, kit, stuff, signs, light, gale, rng.randi())
	_raise()
	_lay_ground()
	for key: Vector2i in stacks:
		_column(key)
	for m in masses:
		_roof_of(m)
	for c in plan.cells:
		_furnish(c)
	row.build()
	dress = Dress.new(self, rng.randi())
	dress.go()
	far = Far.new(self, rng.randi())
	far.build()
	if gale:
		storm = Storm.new(self, rng.randi())
		storm.go()
	Tower.new(self, 4100).build()
	_edge()

func finish() -> void:
	row.commit(game)
	kit.commit(game)
	signs.commit(game)
	_commit_skin()
	kit.light_by(light.bake(), Light.AT, Light.SIZE)
	Life.weather(kit.mats + far.mats, game.storm_state(19), game._gale_dir(), gale)
	var life := Life.new()
	life.setup(kit.mats, dress.lamps, gale)
	game.add_child(life)
	if gale:
		life.drown(DEEP_Y)

# Everything it was worked out with is let go of: its pieces hold one another,
# and would never be freed.
func release() -> void:
	for c in plan.cells:
		c.to = [null, null, null, null]
	for key: Vector2i in spans:
		for s: Span in spans[key]:
			s.cell = null
	spans.clear()
	stacks.clear()
	masses.clear()
	light.slum = null
	dress.slum = null
	if storm != null:
		storm.slum = null

# Everything of one column: what stops you, and its four faces.
func _column(key: Vector2i) -> void:
	var i := key.x
	var j := key.y
	var q := Plan.quad(i, j)
	for s: Solid in stacks[key]:
		if s.kind == SHOP:
			continue
		var pts := PackedVector3Array()
		for p in q:
			pts.append(up3(p, s.y0))
			pts.append(up3(p, s.mass.top_at(p) if s.mass != null and s.y1 == s.mass.top else s.y1))
		kit.hull(pts, ["earth", "steel", "wood", "steel"][s.kind])
	for c: Plan.Cell in plan.columns.get(key, []):
		if c.dir >= 0:
			_flight(c)
	for d in 4:
		var e := side(i, j, d)
		var nb: Vector2i = key + Plan.STEP[d]
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var out: Vector2 = e[2]
		for s: Solid in stacks[key]:
			if s.kind == SHOP:
				continue
			for gap: Array in _gaps(nb, s.y0, s.y1 if s.mass == null or s.y1 != s.mass.top else s.y1 + 0.6):
				_face(s, a, b, out, gap[0], gap[1], gap[2] if gap.size() > 2 else null)
		for c: Plan.Cell in plan.columns.get(key, []):
			if c.zone != "":
				_room_side(c, d, a, b, out, nb)
			else:
				_way_side(c, d, a, b, out, nb)

# A face of something solid, from y0 to y1, with someone's place in front of it.
func _face(s: Solid, a: Vector2, b: Vector2, out: Vector2, y0: float, y1: float, seen: Span) -> void:
	var o := Vector3(out.x, 0.0, out.y)
	# (as seen from in front of it: right to left becomes left to right)
	var l := up3(b, 0.0)
	var r := up3(a, 0.0)
	var inside := seen != null and seen.cell != null and seen.cell.zone != ""
	match s.kind:
		BANK:
			_quad(BANK, [up3(b, y0), up3(a, y0), up3(a, y1), up3(b, y1)], o)
			if y1 - y0 > 0.5:
				_shore_up(l, r, y0, y1, o, inside)
		SHACK:
			var m := s.mass
			var ta := m.top_at(a) if s.y1 == m.top else y1
			var tb := m.top_at(b) if s.y1 == m.top else y1
			if maxf(ta, tb) - y0 < 0.06:
				return
			ta = maxf(ta, y0 + 0.02)
			tb = maxf(tb, y0 + 0.02)
			_quad(SHACK, [up3(b, y0), up3(a, y0), up3(a, ta), up3(b, tb)], o)
			for k in m.floors.size() - 1:
				var f0 := maxf(m.floors[k], y0)
				var last := k == m.floors.size() - 2
				var fa := ta if last else minf(m.floors[k + 1], y1)
				var fb := tb if last else minf(m.floors[k + 1], y1)
				if maxf(fa, fb) - f0 < 0.1:
					continue
				var look: Shacks.Look = m.looks[k]
				if inside:
					look = _lining(look)
				var jut := 0.0 if k == 0 or f0 > m.floors[k] + 0.1 or f0 < y0 + 2.8 else 0.05 * float((k * 7 + int(m.mid.x)) % 4)
				put.wall(l + Vector3.UP * f0 + o * jut, r + Vector3.UP * f0 + o * jut, fb - f0, fa - f0, o, look)
				_dress(l + o * jut, r + o * jut, f0, minf(fa, fb), o, look, seen, y0)
		FLOOR, ROOF:
			if s.y1 == SHOP_TOP and s.y0 == SHOP_TOP - Plan.SLAB and s.shop:
				return
			# the ends of the joists, and a board across them
			var ea := s.mass.top_at(a) - 0.04 if s.mass != null else y1
			var eb := s.mass.top_at(b) - 0.04 if s.mass != null else y1
			_quad(SHACK, [up3(b, y0), up3(a, y0), up3(a, ea), up3(b, eb)], o)
			if not inside:
				kit.beam(l + Vector3.UP * (eb - 0.09) + o * 0.02, r + Vector3.UP * (ea - 0.09) + o * 0.02, 0.03, 0.2, put.pick(Shacks.WOODS), Kit.BOARD, 0.7)

# What a wall is lined with where someone lives against it: ply, card, boards.
func _lining(l: Shacks.Look) -> Shacks.Look:
	var o := Shacks.Look.new()
	o.paint = l.second.lerp(Color("b9b09a"), 0.35)
	o.second = l.paint
	o.wood = l.wood
	o.worn = l.worn * 0.7
	o.zinc = false
	o.style = [Shacks.PANELS, Shacks.PLANKS, Shacks.PATCHED, Shacks.PANELS][rng.randi() % 4]
	return o

# The cut side of the hill: boards and iron holding it back, tyres stacked against it.
func _shore_up(l: Vector3, r: Vector3, y0: float, y1: float, o: Vector3, inside: bool) -> void:
	var k := rng.randf()
	var h := y1 - y0
	if inside or k < 0.4:
		var look := put.look("yard")
		look.worn = 0.95
		look.style = Shacks.PLANKS if k < 0.25 else Shacks.PATCHED
		put.wall(l + Vector3.UP * y0, r + Vector3.UP * y0, h * (1.0 if inside else rng.randf_range(0.6, 1.0)), h * (1.0 if inside else rng.randf_range(0.6, 1.0)), o, look)
	elif k < 0.7:
		# tyres, filled with earth and stepped back
		var t := (r - l).normalized()
		var n := maxi(1, int(l.distance_to(r) / 0.62))
		var rows := int(h / 0.21)
		for y in rows:
			for x in n:
				var at := l.lerp(r, (float(x) + 0.5 + 0.5 * float(y % 2)) / (float(n) + 0.5)) + Vector3.UP * (y0 + 0.21 * float(y)) + o * (0.12 - 0.02 * float(y))
				kit.put(Kit.TYRE, Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)) * Basis.from_scale(Vector3(0.64, 0.21, 0.64)), at), Color.BLACK, Kit.RUBBER, 0.8)
	else:
		# rubble and old concrete, laid dry
		var t := (r - l).normalized()
		var y := y0
		while y < y1 - 0.1:
			var hh := minf(rng.randf_range(0.2, 0.36), y1 - y)
			var x := 0.0
			var len := l.distance_to(r)
			while x < len - 0.05:
				var w := minf(rng.randf_range(0.3, 0.75), len - x)
				kit.box(Vector3(w - 0.02, hh - 0.015, 0.22), Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)).rotated(o, rng.randf_range(-0.03, 0.03)), l + t * (x + w * 0.5) + Vector3.UP * (y + hh * 0.5) + o * rng.randf_range(0.0, 0.05)),
					Color("8d8778").darkened(rng.randf_range(0.0, 0.25)), Kit.CONCRETE, 0.8)
				x += w
			y += hh

# What is on the outside of a shut shack: a window, a door nobody opens, an awning.
func _dress(l: Vector3, r: Vector3, y0: float, y1: float, o: Vector3, look: Shacks.Look, seen: Span, foot: float) -> void:
	var len := l.distance_to(r)
	if y1 - y0 < 2.1 or len < 1.7:
		return
	var t := (r - l) / len
	var inside := seen != null and seen.cell != null and seen.cell.zone != ""
	if inside:
		return
	var ground_floor := y0 - foot < 0.3
	var at := l.lerp(r, rng.randf_range(0.36, 0.64)) + Vector3.UP * y0
	var k := rng.randf()
	if ground_floor and seen != null and seen.cell != null and k < 0.22:
		put.blind(at, t, o, look, rng.randf_range(0.8, 0.95), rng.randf_range(1.95, 2.15), true, 0.0)
	elif k < (0.5 if ground_floor else 0.72):
		var lit := rng.randf_range(0.7, 1.6) if rng.randf() < (0.1 if gale else 0.3) else 0.0
		put.blind(at + Vector3.UP * rng.randf_range(0.9, 1.2), t, o, look, rng.randf_range(0.6, 1.0), rng.randf_range(0.6, 0.95), false, lit)

# ---- a room's side, a way's side ----

func _room_side(c: Plan.Cell, d: int, a: Vector2, b: Vector2, out: Vector2, nb: Vector2i) -> void:
	if c.way[d] == "open":
		return
	var y0 := c.lo * H
	var y1 := y0 + 2.0 * H - Plan.SLAB
	var n: Plan.Cell = c.to[d]
	if n != null and n.zone != "" and d != 1 and d != 2:
		return               # (a wall between two rooms goes up once)
	for gap: Array in _gaps(nb, y0, y1):
		if gap[1] - gap[0] < 0.25:
			continue
		var kind := "wall"
		if gap[0] < y0 + 0.05:
			if c.way[d] == "door":
				kind = "door"
			elif (n == null or n.zone == "") and rng.randf() < (0.62 if n == null else 0.4):
				kind = "window"
		var look := put.look(_dist(c.i, c.j))
		put.screen(up3(b, gap[0]), up3(a, gap[0]), gap[1] - gap[0], Vector3(out.x, 0.0, out.y), look, kind)

func _way_side(c: Plan.Cell, d: int, a: Vector2, b: Vector2, out: Vector2, nb: Vector2i) -> void:
	if c.to[d] != null and (c.way[d] == "open" or c.way[d] == "door" or c.way[d] == "wall"):
		return
	if c.dir >= 0 and (d == c.dir or d == (c.dir + 2) % 4):
		return
	if nb.y >= Plan.ROWS:
		return
	var y := c.lo * H
	var fall := false
	var below := -99.0
	for s: Solid in stacks.get(nb, []):
		if s.y0 < y + 0.4 and s.y1 > y + 0.9:
			return           # (a wall stands there)
		if s.y1 <= y + 0.9:
			below = maxf(below, s.y1)
	# a room beside it a floor down has its own wall up to its roof: only what is over that is a drop
	fall = y - below > 0.7
	if c.dir >= 0:
		fall = c.hi * H - below > 0.7
	if not fall:
		return
	var ya := y
	var yb := y
	if c.dir >= 0:
		# along a flight the rail climbs with it
		var head_at_a := d == (c.dir + 1) % 4
		ya = c.hi * H if head_at_a else y
		yb = y if head_at_a else c.hi * H
	put.rail(up3(b, yb), up3(a, ya), Vector3(out.x, 0.0, out.y), put.look(_dist(c.i, c.j)))

# ---- a flight ----

func _flight(c: Plan.Cell) -> void:
	var q := Plan.quad(c.i, c.j)
	var y0 := c.lo * H
	var y1 := c.hi * H
	# its foot is the side behind the way it climbs: left then right, going up
	var fl := q[(c.dir + 3) % 4]
	var fr := q[(c.dir + 2) % 4]
	var hl := q[c.dir]
	var hr := q[(c.dir + 1) % 4]
	var open_under := false
	var list: Array = plan.columns[Vector2i(c.i, c.j)]
	var k := list.find(c)
	open_under = k > 0 and (list[k - 1] as Plan.Cell).zone == ""
	var pts := PackedVector3Array()
	var thick := 0.22
	if open_under:
		pts.append_array([up3(fl, y0), up3(fr, y0), up3(hl, y1), up3(hr, y1), up3(fl, y0 - thick), up3(fr, y0 - thick), up3(hl, y1 - thick), up3(hr, y1 - thick)])
	else:
		pts.append_array([up3(fl, y0), up3(fr, y0), up3(hl, y1), up3(hr, y1), up3(hl, y0 - 0.1), up3(hr, y0 - 0.1), up3(fl, y0 - 0.1), up3(fr, y0 - 0.1)])
	var earth := c.layer == 0 and not (c.j >= 20 or c.i == 26 or (c.i >= 8 and c.i <= 20 and c.j >= 12))
	kit.hull(pts, "stone" if earth else "wood")
	put.flight(up3(fl, y0), up3(fr, y0), up3(hl, y1), up3(hr, y1), not open_under, earth)
	game.flights.append([up3((fl + fr) * 0.5, y0), up3((hl + hr) * 0.5, y1), fl.distance_to(fr), "slum %d,%d" % [c.i, c.j]])
	if open_under:
		return
	# the wedge under it, where someone can see its side
	for d: int in [(c.dir + 1) % 4, (c.dir + 3) % 4]:
		var nb: Vector2i = Vector2i(c.i, c.j) + Plan.STEP[d]
		if _gaps(nb, y0 + 0.1, y1).is_empty():
			continue
		var e := side(c.i, c.j, d)
		var head_at_a := d == (c.dir + 1) % 4
		var o := Vector3(e[2].x, 0.0, e[2].y)
		var ha := H if head_at_a else 0.02
		var hb := 0.02 if head_at_a else H
		_quad(BANK if earth else SHACK, [up3(e[1], y0), up3(e[0], y0), up3(e[0], y0 + ha), up3(e[1], y0 + hb)], o)
		var look := put.look(_dist(c.i, c.j))
		look.style = Shacks.PLANKS
		put.wall(up3(e[1], y0), up3(e[0], y0), hb, ha, o, look, false)

# ---- floors ----

func _furnish(c: Plan.Cell) -> void:
	if c.dir >= 0 or is_shop(c.i, c.j):
		return
	if c.layer == 0 and (c.zone == "" or rng.randf() < 0.45):
		return               # (the bare ground)
	var pts := PackedVector3Array()
	for p in Plan.quad(c.i, c.j):
		pts.append(up3(p, c.lo * H))
	var key := Vector2i(c.i, c.j)
	var list: Array = plan.columns[key]
	var k := list.find(c)
	put.deck(pts, k > 0, (c.i % 2) * 2 + c.j % 2)

func _roof_of(m: Mass) -> void:
	if m.top <= m.base + 0.3 and not m.lid:
		return
	# (nothing on a shack someone walks over)
	for key: Vector2i in m.cols:
		var list: Array = stacks[key]
		if (list.back() as Solid).mass != m:
			return
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-1, -1)
	for key: Vector2i in m.cols:
		lo = Vector2i(mini(lo.x, key.x), mini(lo.y, key.y))
		hi = Vector2i(maxi(hi.x, key.x), maxi(hi.y, key.y))
	var look: Shacks.Look = m.looks.back()
	if m.cols.size() == (hi.x - lo.x + 1) * (hi.y - lo.y + 1):
		var c := PackedVector3Array()
		for p: Vector2 in [Plan.corner(lo.x, lo.y), Plan.corner(hi.x + 1, lo.y), Plan.corner(hi.x + 1, hi.y + 1), Plan.corner(lo.x, hi.y + 1)]:
			c.append(up3(p, m.top_at(p)))
		put.roof(c, look)
	else:
		for key: Vector2i in m.cols:
			var c := PackedVector3Array()
			for p in Plan.quad(key.x, key.y):
				c.append(up3(p, m.top_at(p)))
			put.roof(c, look)

# ---- what is behind the cladding ----

func _quad(kind: int, p: Array, n: Vector3) -> void:
	if not _skin.has(kind):
		_skin[kind] = [PackedVector3Array(), PackedVector3Array()]
	var bin: Array = _skin[kind]
	var v: PackedVector3Array = bin[0]
	var a: Vector3 = p[0]
	var b: Vector3 = p[1]
	var c: Vector3 = p[2]
	var d: Vector3 = p[3]
	if (b - a).cross(c - a).dot(n) > 0.0:
		v.append_array(PackedVector3Array([a, c, b, a, d, c]))
	else:
		v.append_array(PackedVector3Array([a, b, c, a, c, d]))
	bin[0] = v
	var nn: PackedVector3Array = bin[1]
	nn.append_array(PackedVector3Array([n, n, n, n, n, n]))
	bin[1] = nn

func _commit_skin() -> void:
	# the undersides of floors and roofs, and the tops of shut shacks
	for key: Vector2i in stacks:
		var q := Plan.quad(key.x, key.y)
		for s: Solid in stacks[key]:
			if s.kind == FLOOR or s.kind == ROOF or s.kind == SHACK:
				_quad(FLOOR, [up3(q[0], s.y0), up3(q[1], s.y0), up3(q[2], s.y0), up3(q[3], s.y0)], Vector3.DOWN)
			if s.kind != BANK and s.kind != SHOP:
				var pts := []
				for p in q:
					pts.append(up3(p, (s.mass.top_at(p) if s.mass != null and s.y1 == s.mass.top else s.y1) - 0.045))
				_quad(SHACK, pts, Vector3.UP)
	for kind: int in _skin:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _skin[kind][0]
		a[Mesh.ARRAY_NORMAL] = _skin[kind][1]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mat := kit.own(SKIN)
		mat.set_shader_parameter("earth", 1.0 if kind == BANK else (0.5 if kind == FLOOR else 0.0))
		m.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		game.add_child(mi)

# ---- the ground ----

func _lay_ground() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var lay := func(q: Array, y: float, col: Color) -> void:
		# four by four to a cell, rolling a little
		var b := v.size()
		for z in 5:
			for x in 5:
				var p := (q[0] as Vector2).lerp(q[1], float(x) / 4.0).lerp((q[3] as Vector2).lerp(q[2], float(x) / 4.0), float(z) / 4.0)
				v.append(up3(p, y + _roll(p)))
				n.append(Vector3(_roll(p - Vector2(0.2, 0.0)) - _roll(p + Vector2(0.2, 0.0)), 0.4, _roll(p - Vector2(0.0, 0.2)) - _roll(p + Vector2(0.0, 0.2))).normalized())
				c.append(col)
		for z in 4:
			for x in 4:
				var o := b + z * 5 + x
				idx.append_array([o, o + 1, o + 5, o + 1, o + 6, o + 5])
	for cell in plan.cells:
		if cell.layer == 0 and cell.dir < 0:
			var q := Plan.quad(cell.i, cell.j)
			lay.call([q[0], q[1], q[2], q[3]], cell.lo * H, Color(0.0, 0.6 if cell.lo < 0.5 else 0.3, 0.0))
	# the street
	for z in 8:
		for x in 30:
			var a := Vector2(-45.0 + 3.0 * float(x), Plan.STREET + 2.125 * float(z))
			lay.call([a, a + Vector2(3.0, 0.0), a + Vector2(3.0, 2.125), a + Vector2(0.0, 2.125)], 0.0, Color(1.0 if z < 7 else 0.6, 0.5, 0.0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, kit.own(GROUND))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	game.add_child(mi)
	kit.slab(Vector3(92.0, 3.0, 19.0), Transform3D(Basis(), Vector3(0.0, -1.5, Plan.STREET + 9.5)), "earth")

static func _roll(p: Vector2) -> float:
	return 0.022 * sin(p.x * 1.3 + 0.6 * sin(p.y * 0.9)) * sin(p.y * 1.1 + 0.4) - 0.02

# ---- the edge of it, and what keeps the navmesh in ----

func _edge() -> void:
	var tall := 60.0
	var mid := EDGE.get_center()
	for s: float in [-1.0, 1.0]:
		game._add_barrier(Vector3(1.0, tall, EDGE.size.y + 4.0), Vector3(mid.x + s * (EDGE.size.x * 0.5 + 0.5), tall * 0.5 - 4.0, mid.y))
		game._add_barrier(Vector3(EDGE.size.x + 4.0, tall, 1.0), Vector3(mid.x, tall * 0.5 - 4.0, mid.y + s * (EDGE.size.y * 0.5 + 0.5)))

# Up while the navmesh reads the map, and gone after (`unbar`): every roof nobody
# was meant to walk on, and the inside of every shut shack, told off as no place
# to stand. (Marked, not blocked: a solid thing is hollow to the bake, and with a
# post stood on each roof it laid five hundred little islands inside the posts.)
func bar() -> void:
	for key: Vector2i in stacks:
		var list: Array = stacks[key]
		var edge := PackedVector3Array()
		for p in Plan.quad(key.x, key.y):
			edge.append(up3(p, 0.0))
		for s: Solid in list:
			var last: bool = s == list.back()
			if s.kind != SHACK and not (last and s.kind == ROOF):
				continue
			var from := s.y0 - 0.1 if s.kind == SHACK else s.y1 - 0.4
			var to := 40.0 if last else s.y1 - 0.3
			if to - from < 0.3:
				continue
			var o := NavigationObstacle3D.new()
			Build.props(o, {avoidance_enabled = false, affect_navigation_mesh = true, radius = 0.0, height = to - from, vertices = edge, position = Vector3(0.0, from, 0.0)})
			game._navregion.add_child(o)
			_bars.append(o)

func unbar() -> void:
	for b in _bars:
		b.free()
	_bars.clear()

# ---- the garrison ----

# `n` of these at random, none within `apart` of another or of where you come in.
func _spread(from: Array, n: int, apart: float) -> Array:
	var land: Vector3 = game.get("POD_ARRIVE")[19][0]
	var list := from.duplicate()
	var out := []
	while not list.is_empty() and out.size() < n:
		var k := rng.randi() % list.size()
		var p: Vector3 = list[k]
		list[k] = list.back()
		list.pop_back()
		if p.distance_to(land) < 17.0:
			continue
		var ok := true
		for q: Vector3 in out:
			if p.distance_to(q) < apart:
				ok = false
				break
		if ok:
			out.append(p)
	return out

# How many of each is what the wave is reckoned from (main.gd _muster): together
# they cost about 75, what the other maps come to. It was 93, more than any but
# Fallback, and in here nobody is ever far off.
func garrison() -> void:
	var up := Vector3.UP
	var rooms := []
	var low := []            # ways on the ground
	var high := []           # and over it
	var wide := []           # where there is room for a big man
	var edge := []           # looking down on somebody
	var sky := []            # with nothing over it at all
	for c in plan.cells:
		if c.dir >= 0 or under(c.lo * H):
			continue             # (nobody waits up to his chest in it)
		var p := up3(Plan.middle(c.i, c.j), c.lo * H + 1.0)
		if c.zone != "":
			rooms.append(p)
			continue
		(low if c.layer == 0 else high).append(p)
		var open := 0
		for d in 4:
			if c.way[d] == "open":
				open += 1
			elif c.to[d] == null and c.lo >= 2.0 and top(c.i + Plan.STEP[d].x, c.j + Plan.STEP[d].y) < c.lo * H - 1.5:
				edge.append(p + up3(side(c.i, c.j, d)[2] * 0.7, 0.0))
		if open == 4:
			wide.append(p)
		var here := span_at(c.i, c.j, c.lo * H + 1.0)
		if here != null and here.y1 > 500.0 and sky_at(here) > 0.45:
			sky.append(p)
	var shops := [Vector3(-24.0, 1.0, 15.4), Vector3(-17.4, 1.0, 20.6), Vector3(-29.6, 1.0, 16.4), Vector3(-7.6, 1.0, 17.6), Vector3(0.0, 1.0, 18.0), Vector3(5.8, 1.0, 14.6),
		Vector3(16.0, 1.0, 17.0), Vector3(21.6, 1.0, 19.6), Vector3(26.8, 1.0, 18.4)]
	if gale:
		shops = []
	var by := {
		"rifle": _spread(rooms, 10, 7.0) + _spread(low + high, 7, 9.0) + _spread(shops, 3, 5.0),
		"runner": _spread(low + high, 8, 8.0) + _spread(rooms, 2, 12.0) + _spread(shops, 1, 9.0),
		"brute": _spread(wide, 4, 13.0),
		"warden": _spread(low, 2, 16.0) + _spread(high, 1, 10.0) + _spread(shops, 1, 1.0),
		"signalman": _spread(rooms + high, 3, 15.0),
		"artillery": [Vector3(4.0, 9.0, -34.0), Vector3(-9.0, 9.0, -36.6), Vector3(31.4, 1.0, 8.0)] if not gale else _spread(sky, 3, 14.0),
		"sentry": _spread(edge, 6, 9.0),
		"sniper": [up3(Plan.middle(12, 14), 17.0), up3(Plan.middle(18, 9), 13.0)],
	}
	for kind: String in by:
		game._pool(kind, game._clear_floor(by[kind]))
	game._pool("gargoyle", [Vector3(-14.0, 20.0, -20.0), Vector3(12.0, 24.0, -10.0), Vector3(28.0, 14.0, 0.0), Vector3(-2.0, 18.0, -38.0)])
	var land: Vector3 = game.get("POD_ARRIVE")[19][0]
	game._pool("field", game._clear_floor((rooms + low + high + shops).filter(func(p: Vector3) -> bool: return p.distance_to(land) > 20.0)))
	game._muster()
