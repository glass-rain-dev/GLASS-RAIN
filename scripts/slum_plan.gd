extends RefCounted
# ---------------------------------------------------------------------------
# THE SLUMS' PLAN (level 19): what is where, before a single sheet of tin.
#
# The hill behind the row of shops is a lattice of cells, COLS across (west to
# east) and ROWS deep (north to south), each about CELL across and pulled out of
# true (`at`), so that nothing up there meets at a right angle. LAYERS draws it,
# a sheet for each floor of the heap, a letter a cell:
#   0-9          a way open to the sky (or to whatever is built over it), that
#                many half storeys up; HALF is one
#   ^ > v <      a flight, climbing half a storey that way
#   A-Z a-h      a room, roofed: each letter of a layer is one room
#   P            the pitch       S   the shops (slum_row.gd builds them)
#   x            a shack built across over whatever is under it, shut
#   #  .         nothing: a shut shack, filled in up to whatever stands on it
# `solve` turns that into cells that know their neighbours, and `faults` says
# what is wrong with it (a flight that leads nowhere, a roof too low to stand
# under, a place nobody can reach). Every way in and out of every room is
# worked out here: a door wherever two places meet on a level, so nothing up
# there is a dead end but by intent.
# ---------------------------------------------------------------------------

const CELL := 3.0
const HALF := 2.0            # half a storey: two make a floor, 3.85 m clear
const SLAB := 0.15
const COLS := 28
const ROWS := 24
const X0 := -42.0
const Z0 := -48.0
const STREET := 24.0         # where the street begins: the shops' fronts
const STEP := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]   # north, east, south, west
const FLIGHT := {"^": 0, ">": 1, "v": 2, "<": 3}
const LEVEL := [0, 2, 4, 6, 8]           # the floor a layer's rooms stand on, unless ROOMS says
const ROOMS := {                         # the rooms on the hill's own ground, and those on the shops' roofs
	"0A": 4, "0B": 4, "0C": 3, "0D": 3, "0E": 2, "0F": 2, "0G": 1, "0H": 4, "0I": 3, "0J": 2,
	"1a": 3, "1b": 3, "1c": 3, "1d": 3,
}

const LAYERS := [
	[   # the ground: the west slope in its terraces, the tunnels under the heap, the yard, the pitch at the top
		"############################",
		"####4444PPPPPPPPPP444#######",
		"##444#AAPPPPPPPPPP##4HH44###",
		"#44##4AAPPPPPPPPPP444HH#44##",
		"#4#BB444PPPPPPPPPP4#444444##",
		"#44BB4#4PPPPPPPPPP4##^###^##",
		"#^###^#4###########II333#3##",
		"#333333###KK000#LL#II33333##",
		"##CC#3DD#0KK0#00LL###^#JJ^##",
		"#3CC33DD#0#00000#0##222JJ2##",
		"#^##^##2#000000000##^#22#2##",
		"#2222222#MM000000NN#11#^#^##",
		"#EE#FF2##MM^0000#NN0#^1111##",
		"#EE2FF22#0#^0000#00000^##^##",
		"###^##^##000000000#<<00000##",
		"#111##1###OO0###0#QQ0000000#",
		"#1#1111#^#OO0RR#0#QQ0000000#",
		"#^#GGG^#^###0RR000000000000#",
		"#00#000#00#000#0000#000000v#",
		"#0000#000000#000#000000000v#",
		"#00SSSSSS0SSSSSSS0SSSSSS00v#",
		"#0^SSSSSS0SSSSSSS0SSSSSS00##",
		"#0^SSSSSS0SSSSSSS0SSSSSS#0##",
		"#0^SSSSSS0SSSSSSS0SSSSSS00##",
	],
	[   # the first floor of the heap, and the shops' roofs
		"............................",
		"............................",
		"............................",
		"............................",
		".....x................x.....",
		"............................",
		"............................",
		"........22AA2#BB222....x....",
		"........2#AA22BB##22........",
		"....x...2222>>#22222.x......",
		"........2#22...2#CC#........",
		"...x....DD2222222CC#........",
		"........DD2....2#2##....x...",
		"........2#2....222##........",
		"........22222222#22.........",
		"..x.....2EE2#FF222GG........",
		"....xx...EE22FF##2GG........",
		".........2###<<2222#........",
		".....x...2#####2##22........",
		"...x.....vx...xv...v........",
		"..33##aa33333bb33.#3cc##....",
		"...33#aa3.33#bb#3333cc33333.",
		"...3333333333#3333#33333....",
		"...#3#33#.3#33#33.##33#3....",
	],
	[   # the second, level with the pitch
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"........4#AA#4#BB#4.........",
		"........44AA44#BB44#........",
		"........#4#44#44444#........",
		"........CC44..44#44.........",
		"........CC#4...444#^........",
		"........#444...v#DD^........",
		"........44#4...v#DD4........",
		"........4##444444444........",
		"........44444EE##4#.........",
		"........##4^4EE4444#........",
		"........#44^4###4#4.........",
		".........4444...444.........",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
	],
	[   # the third: the roofs of the heap
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"...........66666666.........",
		"..........66####AA66........",
		"..........6....#AA..........",
		"..........66....6...........",
		"...........6....6...........",
		"...........6...66...........",
		"...........6.<<6............",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
	],
	[   # and the top of it
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"...........A8...............",
		"...........AA...............",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
	],
]

class Cell:
	var i := 0
	var j := 0
	var layer := 0
	var lo := 0.0                # its floor, in half storeys: a flight's foot...
	var hi := 0.0                # ...and its head (the same, on the flat)
	var dir := -1                # which way a flight climbs
	var zone := ""               # the room it is part of ("" a way)
	var way := ["", "", "", ""]  # on each side: "open", "door", "wall" (a thin one, a place on the other side), "" (whatever is there)
	var to: Array = [null, null, null, null]
	var got := false             # someone can get here
	var under := -1.0            # the top of what is under its floor, in half storeys (-1: it stands on that)
	var over := 99.0             # and the underside of what is over it

	func edge(d: int) -> float:
		if dir < 0:
			return lo
		if d == dir:
			return hi
		return lo if d == (dir + 2) % 4 else -1.0

var cells: Array[Cell] = []
var columns := {}                # Vector2i -> its cells, lowest first
var closed := {}                 # Vector2i -> [the half storey a shut shack starts at, ...] over a way ("x")
var rooms := {}                  # a room's name -> its cells
var layers: Array = []
var _seed := 1900

# ---- the lattice, out of true ----

static func _h(a: int, b: int, s: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (s * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0

# How far a point of the lattice is pulled from its place: long slow bends that
# lean the ways over by as much as twenty degrees, and each corner off by a
# hand of its own. The shops were surveyed: nothing of theirs is out.
static func _pull(u: float, v: float) -> Vector2:
	var w := clampf((19.6 - v) / 5.0, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var x := 1.75 * sin(v * 0.62 + 0.9) + 0.55 * sin(v * 0.27 + u * 0.13 + 2.1)
	var z := 1.2 * sin(u * 0.55 + 0.4) + 0.4 * sin(u * 0.23 - v * 0.15 + 1.0)
	return Vector2(x, z) * w

static func at(u: float, v: float) -> Vector2:
	return Vector2(X0 + u * CELL, Z0 + v * CELL) + _pull(u, v)

static func corner(i: int, j: int) -> Vector2:
	var p := at(float(i), float(j))
	if j < 19 and i > 0 and i < COLS and j > 0:
		p += Vector2(_h(i, j, 5) - 0.5, _h(i, j, 6) - 0.5) * 0.36
	return p

# The four corners of a cell, clockwise from its north west one as seen from over it.
static func quad(i: int, j: int) -> PackedVector2Array:
	return PackedVector2Array([corner(i, j), corner(i + 1, j), corner(i + 1, j + 1), corner(i, j + 1)])

static func middle(i: int, j: int) -> Vector2:
	var q := quad(i, j)
	return (q[0] + q[1] + q[2] + q[3]) * 0.25

# Where a place in the world is on the lattice.
static func where(p: Vector2) -> Vector2:
	var q := Vector2((p.x - X0) / CELL, (p.y - Z0) / CELL)
	for k in 5:
		q -= (at(q.x, q.y) - p) / CELL
	return q

# ---- the plan read ----

func _init(plan: Array = LAYERS) -> void:
	layers = plan
	for k in layers.size():
		for j in ROWS:
			var row: String = layers[k][j]
			for i in COLS:
				var ch := row[i]
				if ch == "#" or ch == "." or ch == "S":
					continue
				if ch == "x":
					closed[Vector2i(i, j)] = k
					continue
				var c := Cell.new()
				c.i = i
				c.j = j
				c.layer = k
				if FLIGHT.has(ch):
					c.dir = FLIGHT[ch]
					c.lo = -1.0
				elif ch.is_valid_int():
					c.lo = float(ch.to_int())
				elif ch == "P":
					c.lo = 4.0
				else:
					c.zone = "%d%s" % [k, ch]
					c.lo = float(ROOMS.get(c.zone, LEVEL[k]))
					if not rooms.has(c.zone):
						rooms[c.zone] = []
					rooms[c.zone].append(c)
				c.hi = c.lo
				cells.append(c)
				var at_c := Vector2i(i, j)
				if not columns.has(at_c):
					columns[at_c] = []
				columns[at_c].append(c)
	_climb()
	for key in columns:
		(columns[key] as Array).sort_custom(func(a: Cell, b: Cell) -> bool: return a.lo < b.lo)
	_meet()
	_stack()
	_walk()

func _in_layer(i: int, j: int, k: int) -> Cell:
	for c: Cell in columns.get(Vector2i(i, j), []):
		if c.layer == k:
			return c
	return null

# Each flight's height, from what its foot stands on.
func _climb() -> void:
	for pass_n in 6:
		for c in cells:
			if c.dir < 0 or c.lo >= 0.0:
				continue
			var back: Vector2i = STEP[(c.dir + 2) % 4]
			if c.j + back.y >= ROWS:
				c.lo = 0.0
			else:
				var n := _in_layer(c.i + back.x, c.j + back.y, c.layer)
				if n == null or n.lo < 0.0:
					continue
				c.lo = n.edge(c.dir)
			c.hi = c.lo + 1.0

# Who opens onto whom. Two ways on a level run together, and the cells of a
# room; a room and anything else meet at one door for each stretch of wall they
# share, the rest of it wall.
func _meet() -> void:
	var walls := {}              # "zone|zone" -> [[cell, side], ...]
	for c in cells:
		for d in 4:
			var s: Vector2i = STEP[d]
			var e := c.edge(d)
			for n: Cell in columns.get(Vector2i(c.i + s.x, c.j + s.y), []):
				var ne := n.edge((d + 2) % 4)
				var beside := c.dir >= 0 and n.dir == c.dir and e < 0.0 and ne < 0.0 and is_equal_approx(c.lo, n.lo)
				if not beside and (e < 0.0 or ne < 0.0 or absf(e - ne) > 0.01):
					continue
				c.to[d] = n
				if c.zone == n.zone:
					c.way[d] = "open"
				else:
					c.way[d] = "wall"
					if d == 1 or d == 2:
						var a := c.zone + "|" + n.zone if c.zone < n.zone else n.zone + "|" + c.zone
						var key := a + ("|%d" % d)
						if not walls.has(key):
							walls[key] = []
						walls[key].append([c, d])
	for key: String in walls:
		# (each unbroken stretch along the wall, and one door in it, two in one of three or more)
		var run: Array = walls[key]
		run.sort_custom(func(a: Array, b: Array) -> bool:
			var ca: Cell = a[0]
			var cb: Cell = b[0]
			if a[1] == 1:
				return ca.i * 100 + ca.j < cb.i * 100 + cb.j
			return ca.j * 100 + ca.i < cb.j * 100 + cb.i)
		var part: Array = []
		for k in run.size() + 1:
			if k < run.size() and (part.is_empty() or _next_to(part.back(), run[k])):
				part.append(run[k])
				continue
			if not part.is_empty():
				var first: Cell = part[0][0]
				var pick := int(_h(first.i, first.j, first.layer * 7 + int(part[0][1])) * float(part.size())) % part.size()
				_door(part[pick])
				if part.size() >= 3:
					_door(part[(pick + 2) % part.size()])
			part = []
			if k < run.size():
				part.append(run[k])

func _next_to(a: Array, b: Array) -> bool:
	var ca: Cell = a[0]
	var cb: Cell = b[0]
	return absi(ca.i - cb.i) + absi(ca.j - cb.j) == 1

func _door(at_d: Array) -> void:
	var c: Cell = at_d[0]
	var d: int = at_d[1]
	c.way[d] = "door"
	(c.to[d] as Cell).way[(d + 2) % 4] = "door"

# What is over and under each cell.
func _stack() -> void:
	for key: Vector2i in columns:
		var col: Array = columns[key]
		for k in col.size():
			var c: Cell = col[k]
			if k > 0:
				c.under = (col[k - 1] as Cell).hi
			if k + 1 < col.size():
				c.over = (col[k + 1] as Cell).lo
			if c.zone != "":
				c.over = minf(c.over, c.lo + 2.0)
		if closed.has(key):
			var c: Cell = col.back()
			c.over = c.hi + 2.0

# Everywhere someone can walk to from the street.
func _walk() -> void:
	var next: Array[Cell] = []
	for c in cells:
		if c.j == ROWS - 1 and (c.edge(2) == 0.0):
			c.got = true
			next.append(c)
	while not next.is_empty():
		var c: Cell = next.pop_back()
		for d in 4:
			var n: Cell = c.to[d]
			if n != null and not n.got and (c.way[d] == "open" or c.way[d] == "door"):
				n.got = true
				next.append(n)

# What is wrong with it, in words (tools/probes/slumplan.gd prints them).
func faults() -> PackedStringArray:
	var out := PackedStringArray()
	for c in cells:
		var name := "%s (%d,%d) L%d h%.0f" % [c.zone if c.zone != "" else ("flight" if c.dir >= 0 else "way"), c.i, c.j, c.layer, c.lo]
		if c.lo < 0.0:
			out.append(name + ": a flight with no foot")
			continue
		if c.dir >= 0:
			var foot: bool = c.to[(c.dir + 2) % 4] != null or (c.j == ROWS - 1 and c.dir == 0)
			if not foot:
				out.append(name + ": nothing at its foot")
			if c.to[c.dir] == null:
				out.append(name + ": nothing at its head")
		if c.over - c.hi < 1.99:
			out.append(name + ": only %.1f half storeys over it" % (c.over - c.hi))
		if not c.got:
			out.append(name + ": nobody can get here")
		var ways := 0
		for d in 4:
			if c.way[d] == "open" or c.way[d] == "door":
				ways += 1
		if c.zone == "" and ways < 2 and c.j < ROWS - 1:
			out.append(name + ": a dead end")
	for z: String in rooms:
		var doors := 0
		for c: Cell in rooms[z]:
			for d in 4:
				if c.way[d] == "door":
					doors += 1
		if doors < 2:
			var c: Cell = rooms[z][0]
			out.append("room %s (%d,%d): %d way in" % [z, c.i, c.j, doors])
	return out
