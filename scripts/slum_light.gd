extends RefCounted
# ---------------------------------------------------------------------------
# The light in the slums that comes from no lamp in particular: how much of the
# sky each place can see, and what the bulbs and the shops' tubes throw round
# their corners. It is worked out from the plan as the map is built and kept in
# one small picture, WIDE by HIGH by WIDE, that everything the slums are made of
# looks itself up in (slum.gdshaderinc): an alley is open and grey, a tunnel
# under four floors is dark but where someone has hung a bulb, and nothing
# leaks through a wall.
# ---------------------------------------------------------------------------
const Plan = preload("res://scripts/slum_plan.gd")
const WIDE := 64
const HIGH := 26
const AT := Vector3(-45.0, -1.5, -51.0)
const SIZE := Vector3(90.0, 27.0, 94.0)
const REACH := 5.6           # how far a bulb is worth anything
const LEAST := 0.09           # no corner is quite black
const FULL := 0.5            # what the picture keeps of a lamp's strength (it holds nothing over 1)

var slum: RefCounted          # slum.gd: its columns and what is open in them
var lamps: Array = []         # [where, how strong, cold]
var _sky := {}                # Vector2i -> what of the sky is seen, every 2 m up

func _init(of: RefCounted) -> void:
	slum = of

func bulb(p: Vector3, k: float, cold := false) -> void:
	lamps.append([p, k, cold])

# How much of the sky is seen from a height in a column open to it: eight ways
# round, how high the roofs stand.
func _open(i: int, j: int, y: float) -> float:
	var s := 0.0
	for d in 8:
		var a := TAU * float(d) / 8.0
		var most := 0.0
		for r: float in [1.0, 2.0, 3.6]:
			var h: float = slum.top(i + roundi(cos(a) * r), j + roundi(sin(a) * r))
			most = maxf(most, (h - y) / (r * Plan.CELL * (1.0 if d % 2 == 0 else 1.2)))
		s += 1.0 - 0.92 * most / sqrt(1.0 + most * most)
	return s / 8.0

func sky(i: int, j: int, y: float) -> float:
	var key := Vector2i(i, j)
	if not _sky.has(key):
		var l := PackedFloat32Array()
		for k in 14:
			l.append(_open(i, j, float(k) * 2.0))
		_sky[key] = l
	var l: PackedFloat32Array = _sky[key]
	var k := clampf(y * 0.5, 0.0, 12.99)
	return lerpf(l[int(k)], l[int(k) + 1], k - floorf(k))

# What reaches in under a roof: from the ways into it, less each time it turns.
func _creep() -> void:
	for pass_n in 5:
		for key: Vector2i in slum.spans:
			for s in slum.spans[key]:
				if s.y1 > 500.0 or s.cell == null:
					continue
				var c: Plan.Cell = s.cell
				var best: float = s.sky
				for d in 4:
					var nb: Vector2i = key + Plan.STEP[d]
					var through := 0.0
					if c.way[d] == "open":
						through = 0.62
					elif c.way[d] == "door":
						through = 0.42
					elif c.zone == "" and c.way[d] == "":
						through = 0.6
					elif c.zone != "":
						through = 0.16
					if through <= 0.0:
						continue
					var y: float = s.y0 + 1.6
					var n = slum.span_at(nb.x, nb.y, y)
					if n == null:
						continue
					var e: float = sky(nb.x, nb.y, y) if n.y1 > 500.0 else n.sky
					best = maxf(best, e * through)
				s.sky = best

# Which places a lamp's light gets to, and how much of it.
func _reached(from) -> Dictionary:
	var got := {from: 1.0}
	var next := [from]
	while not next.is_empty():
		var s = next.pop_front()
		var k: float = got[s]
		if k < 0.2:
			continue
		if s.shop >= 0:
			for d in 4:
				var n = slum.span_at(s.key.x + Plan.STEP[d].x, s.key.y + Plan.STEP[d].y, 1.4)
				if n != null and n.shop == s.shop and not got.has(n):
					got[n] = k * 0.94
					next.append(n)
			continue
		if s.cell == null:
			continue
		var c: Plan.Cell = s.cell
		for d in 4:
			var through := 0.0
			if c.way[d] == "open":
				through = 0.82
			elif c.way[d] == "door":
				through = 0.5
			elif c.zone == "" and c.way[d] == "":
				through = 0.75
			if through <= 0.0:
				continue
			var n = slum.span_at(c.i + Plan.STEP[d].x, c.j + Plan.STEP[d].y, s.y0 + 1.4)
			if n != null and (not got.has(n) or got[n] < k * through):
				got[n] = k * through
				next.append(n)
	return got

func bake() -> ImageTexture3D:
	_creep()
	var step := Vector3(SIZE.x / float(WIDE), SIZE.y / float(HIGH), SIZE.z / float(WIDE))
	var n := WIDE * HIGH * WIDE
	var r := PackedFloat32Array(); r.resize(n)
	var g := PackedFloat32Array(); g.resize(n)
	var b := PackedFloat32Array(); b.resize(n)
	var air := PackedByteArray(); air.resize(n)
	var where := []                 # each place across it, on the lattice
	where.resize(WIDE * WIDE)
	var held := []                  # and the span each point of it is in
	held.resize(n)
	for z in WIDE:
		for x in WIDE:
			var p := Vector2(AT.x + (float(x) + 0.5) * step.x, AT.z + (float(z) + 0.5) * step.z)
			var q := Plan.where(p)
			var i := floori(q.x)
			var j := floori(q.y)
			for y in HIGH:
				var h := AT.y + (float(y) + 0.5) * step.y
				var k := x + (y + z * HIGH) * WIDE
				if i < 0 or j < 0 or i >= Plan.COLS or j >= Plan.ROWS:
					air[k] = 1
					r[k] = 1.0 if h > 7.0 or j < Plan.ROWS else _street(p, h)
					continue
				var s = slum.span_at(i, j, h)
				if s == null:
					continue
				air[k] = 1
				held[k] = s
				r[k] = maxf(LEAST, sky(i, j, h) if s.y1 > 500.0 else s.sky)
	for lamp: Array in lamps:
		var p: Vector3 = lamp[0]
		var q := Plan.where(Vector2(p.x, p.z))
		var from = slum.span_at(floori(q.x), floori(q.y), p.y)
		var got := {} if from == null else _reached(from)
		var out := b if lamp[2] else g
		var c := (p - AT) / step
		var rx := ceili(REACH / step.x)
		var ry := ceili(REACH / step.y)
		for z in range(maxi(0, int(c.z) - rx), mini(WIDE, int(c.z) + rx + 1)):
			for x in range(maxi(0, int(c.x) - rx), mini(WIDE, int(c.x) + rx + 1)):
				for y in range(maxi(0, int(c.y) - ry), mini(HIGH, int(c.y) + ry + 1)):
					var k := x + (y + z * HIGH) * WIDE
					if air[k] == 0:
						continue
					var share := 1.0
					if held[k] != null:
						if not got.has(held[k]):
							continue
						share = got[held[k]]
					elif from != null:
						share = 0.6
					var d := p.distance_to(AT + Vector3((float(x) + 0.5) * step.x, (float(y) + 0.5) * step.y, (float(z) + 0.5) * step.z))
					if d < REACH:
						var fade := 1.0 - d / REACH
						out[k] += float(lamp[1]) * share * fade * fade / (1.0 + d * d * 0.22)
		if lamp[2]:
			b = out
		else:
			g = out
	# inside what is solid: what is beside it, so that nothing darkens toward a wall
	var row := [1, -1, WIDE, -WIDE, WIDE * HIGH, -WIDE * HIGH]
	var pics: Array[Image] = []
	for z in WIDE:
		var buf := PackedByteArray()
		buf.resize(WIDE * HIGH * 4)
		for y in HIGH:
			for x in WIDE:
				var k := x + (y + z * HIGH) * WIDE
				var v := Vector3(r[k], g[k], b[k])
				if air[k] == 0:
					var many := 0.0
					for o: int in row:
						var m := k + o
						if m >= 0 and m < n and air[m] == 1:
							v += Vector3(r[m], g[m], b[m])
							many += 1.0
					if many > 0.0:
						v /= many
				var at := (x + y * WIDE) * 4
				buf[at] = int(clampf(v.x, 0.0, 1.0) * 255.0)
				buf[at + 1] = int(clampf(v.y * FULL, 0.0, 1.0) * 255.0)
				buf[at + 2] = int(clampf(v.z * FULL, 0.0, 1.0) * 255.0)
				buf[at + 3] = 255
		pics.append(Image.create_from_data(WIDE, HIGH, false, Image.FORMAT_RGBA8, buf))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, WIDE, HIGH, WIDE, false, pics)
	return t

# The street: open, but for the fronts either side of it.
func _street(p: Vector2, y: float) -> float:
	var near := minf(p.y - 24.0, 40.0 - p.y)
	return clampf(0.72 + 0.04 * near + 0.03 * y, 0.5, 1.0)
