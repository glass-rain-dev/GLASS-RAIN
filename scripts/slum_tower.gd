extends RefCounted
# ---------------------------------------------------------------------------
# What holds up the room at the top of the heap (slum.gd; 2026-12-26, asked for:
# it hung in the air over the decks, on nothing): a tower of scrap, eight legs of
# old pipe from the hill's own ground up through every deck to the room's floor,
# with poles lashed round them a lift at a time, crossed, and iron wired on here
# and there. The room is the plan's `ROOM`, with the landing its flight comes up
# to: SPAN cells a side.
#
# The legs are solid (thin: they stand at the corners of cells, never across a
# way). The rest is only seen, so nothing of it is laid lower than CLEAR over
# anywhere someone can walk through (`_free`).
# ---------------------------------------------------------------------------

const Plan = preload("res://scripts/slum_plan.gd")
const Kit = preload("res://scripts/slum_kit.gd")

const ROOM := "4A"
const SPAN := 2
const CLEAR := 2.95
const LIFT := 1.55           # from one ring of poles to the next
const OUT := 0.13            # how far outside the corners the legs stand
const RUST := [Color("7a4a34"), Color("8a5a3c"), Color("6b4a3c"), Color("96683f")]
const STEEL := [Color("8d8f8a"), Color("77807f"), Color("a39a86"), Color("5f6f74")]
const PAINT := [Color("b08a35"), Color("4f7384"), Color("9a4636")]

var slum: RefCounted         # slum.gd
var kit: Kit
var rng := RandomNumberGenerator.new()
var _i := 0                  # its north-west cell
var _j := 0
var _mid := Vector2.ZERO

func _init(of: RefCounted, sd: int) -> void:
	slum = of
	kit = of.kit
	rng.seed = sd            # (its own: the rest of the map is drawn as it was)

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func pick(list: Array) -> Color:
	return list[rng.randi() % list.size()]

func _metal() -> Color:
	var r := rng.randf()
	return pick(RUST) if r < 0.5 else (pick(STEEL) if r < 0.88 else pick(PAINT))

# The lattice's corner u across and v down it from the north-west one, `more` further out.
func _at(u: float, v: float, more := 0.0) -> Vector2:
	var u0 := clampi(floori(u), 0, SPAN - 1)
	var v0 := clampi(floori(v), 0, SPAN - 1)
	var a := Plan.corner(_i + u0, _j + v0).lerp(Plan.corner(_i + u0 + 1, _j + v0), u - float(u0))
	var b := Plan.corner(_i + u0, _j + v0 + 1).lerp(Plan.corner(_i + u0 + 1, _j + v0 + 1), u - float(u0))
	var p := a.lerp(b, v - float(v0))
	return p + (p - _mid).normalized() * more

func _p(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

func build() -> void:
	var cells: Array = slum.plan.rooms.get(ROOM, [])
	if cells.is_empty():
		return
	_i = 99
	_j = 99
	for c: Plan.Cell in cells:
		_i = mini(_i, c.i)
		_j = mini(_j, c.j)
	_mid = Plan.corner(_i + 1, _j + 1)
	var top: float = (cells[0] as Plan.Cell).lo * Plan.HALF - Plan.SLAB - 0.06      # (under its joists)
	# round it, clockwise from the north-west: [corner, and the side the length on from it is on]
	var ring := []
	for k in SPAN:
		ring.append([Vector2(k, 0), 0])
	for k in SPAN:
		ring.append([Vector2(SPAN, k), 1])
	for k in SPAN:
		ring.append([Vector2(SPAN - k, SPAN), 2])
	for k in SPAN:
		ring.append([Vector2(0, SPAN - k), 3])
	for r: Array in ring:
		_leg(r[0], top - 0.3)
	for k in ring.size():
		_side(ring[k][0], ring[(k + 1) % ring.size()][0], ring[k][1], top)
	# and across the top of them, what the room's joists lie on
	for v: float in [0.06, 0.66, 1.34, 1.94]:
		var a := _p(_at(-0.0, v, 0.0), top - 0.09)
		var b := _p(_at(float(SPAN), v, 0.0), top - 0.09)
		var d := (b - a).normalized()
		kit.beam(a - d * f(0.3, 0.75), b + d * f(0.25, 0.6), 0.12, 0.17, pick(RUST), Kit.PLATE, f(0.6, 1.0))

# A leg: lengths of whatever pipe there was, one let into the next, with a
# thinner pole clamped along it, and a lump of concrete at its foot.
func _leg(c: Vector2, top: float) -> void:
	var at := _at(c.x, c.y, OUT)
	var foot := 99.0
	for dj in 2:
		for di in 2:
			foot = minf(foot, float(slum.ground.get(Vector2i(_i + int(c.x) - di, _j + int(c.y) - dj), 0.0)))
	kit.box(Vector3(0.46, 0.34, 0.46), Transform3D(Basis(Vector3.UP, f(0.0, 1.5)), _p(at, foot + 0.1)), Color("8d8778"), Kit.CONCRETE, 0.9)
	var y := foot
	while y < top - 0.01:
		var to := minf(y + f(1.9, 3.1), top)
		if top - to < 0.6:
			to = top
		var r := f(0.09, 0.115)
		kit.rod(_p(at, y), _p(at, to), r, _metal(), Kit.PLATE, f(0.45, 1.0))
		if to < top:
			kit.rod(_p(at, to - 0.13), _p(at, to + 0.13), 0.138, pick(STEEL), Kit.PLATE, f(0.5, 0.9))
		y = to
	var by := (at - _mid).normalized().rotated(1.57 if rng.randf() < 0.5 else -1.57) * 0.16
	kit.rod(_p(at + by, top - f(5.0, 6.8)), _p(at + by * 0.9, top - f(0.0, 0.2)), 0.034, _metal(), Kit.PLATE, f(0.4, 0.9))
	kit.slab(Vector3(0.2, top - foot, 0.2), Transform3D(Basis(), _p(at, (top + foot) * 0.5)), "steel")

# Whether nobody's head comes to `y` on side `d` of the tower between two of its
# legs, the first of them at `a`.
func _free(a: Vector2, d: int, y: float) -> bool:
	var inner: Vector2i = [Vector2i(int(a.x), 0), Vector2i(SPAN - 1, int(a.y)), Vector2i(int(a.x) - 1, SPAN - 1), Vector2i(0, int(a.y) - 1)][d] + Vector2i(_i, _j)
	for c: Plan.Cell in slum.plan.columns.get(inner, []):
		if (c.way[d] == "open" or c.way[d] == "door") and _in_the_way(c, y):
			return false             # (only where you can walk out through it)
	for c: Plan.Cell in slum.plan.columns.get(inner + Plan.STEP[d], []):
		if _in_the_way(c, y):
			return false
	return true

func _in_the_way(c: Plan.Cell, y: float) -> bool:
	return y > c.lo * Plan.HALF - 0.25 and y < c.hi * Plan.HALF + CLEAR

# Between two legs: a pole at every lift there is room for, crossed from each to the next.
func _side(a: Vector2, b: Vector2, d: int, top: float) -> void:
	var pa := _at(a.x, a.y, OUT)
	var pb := _at(b.x, b.y, OUT)
	var along := (pb - pa).normalized()
	var o2 := Vector2(along.y, -along.x)
	var out := _p(o2, 0.0)
	var over := _p(along, 0.0)
	# the head beam, under the joists
	var head := top - 0.26
	kit.beam(_p(pa, head) - over * f(0.15, 0.4), _p(pb, head) + over * f(0.15, 0.4), 0.09, 0.18, pick(RUST), Kit.PLATE, f(0.5, 1.0))
	var y := head
	var bays := 0
	while y - LIFT > 0.5:
		var low := y - LIFT
		var clear := true
		for k in 5:
			clear = clear and _free(a, d, lerpf(low, y, float(k) * 0.24))
		if clear:
			_pole(_p(pa, low) + out * 0.1, _p(pb, low) + out * 0.13, 0.05)
			var up := (bays + d) % 2 == 0
			_pole(_p(pa, low if up else y) + out * 0.15, _p(pb, y if up else low) + out * 0.19, 0.042)
			if rng.randf() < 0.75:
				_pole(_p(pa, y if up else low) + out * 0.19, _p(pb, low if up else y) + out * 0.25, 0.034)
			if rng.randf() < 0.42:
				_patch(pa, pb, low, y, out)
			bays += 1
		y = low
	if bays == 0 or not _free(a, d, head - LIFT):
		# no room for a cross under it: a knee at each leg
		for e: Array in [[pa, over], [pb, -over]]:
			if _free(a, d, head - 0.62):
				kit.rod(_p(e[0], head - 0.62) + out * 0.08, _p(e[0], head) + e[1] * 0.85 + out * 0.08, 0.034, _metal(), Kit.PLATE, f(0.4, 0.9))

# A scaffold pole, its ends run on past what it is clamped to, and the clamps.
func _pole(a: Vector3, b: Vector3, r: float) -> void:
	var d := (b - a).normalized()
	kit.rod(a - d * f(0.1, 0.42), b + d * f(0.1, 0.42), r, _metal(), Kit.PLATE, f(0.35, 0.95))
	for p: Vector3 in [a, b]:
		kit.box(Vector3(0.12, 0.1, 0.12), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p), pick(STEEL), Kit.PLATE, 0.7)

# Iron off somebody's roof, wired on to keep the wind out of whatever is under it.
func _patch(pa: Vector2, pb: Vector2, low: float, high: float, out: Vector3) -> void:
	var from := f(0.05, 0.35)
	var n := rng.randi_range(1, 3)
	var len := pa.distance_to(pb)
	for k in n:
		var x := from + (0.4 + 0.76 * float(k)) / len
		if x > 0.93:
			return
		var tall := f(0.8, 1.05) * (high - low)
		var lean := _p((pb - pa).normalized(), 0.0) * f(-0.07, 0.07)
		kit.sheet(_p(pa.lerp(pb, x), high - tall - 0.02) + out * (0.29 + 0.02 * float(k)), Vector3.UP * tall + lean, out, 0.82,
			pick(RUST) if rng.randf() < 0.4 else pick(slum.put.PAINTS["heap"]), Kit.TIN, f(0.6, 1.0))
