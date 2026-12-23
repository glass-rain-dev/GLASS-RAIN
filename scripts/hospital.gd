extends Node3D
# THE HOSPITAL (level 18, 2026-12-22, asked for): THE RAIN's own ground, and
# the one map that comes down.
#
# A plaza of rose tile under a film of water, shut in on every side by the
# buildings of a modern hospital: the ward tower across the north, a wing west
# and east with two shallow ways in to each, glass links at the corners, small
# buildings along the south. In the middle a mother in bronze, her daughter
# held to her, waving to her son; a slab of dark stone either side. That is all
# the cover there is. It stands in the eye of the typhoon, and is quiet.
#
# In his second stage (rain.gd, THE RAIN  ·  TYPHOON) it is what he fights
# with. The buildings are stacks of rooms (hospital_kit.gd), gathered into
# modules, the parts one of them comes down in (`bring_down`): a groan, the
# windows going and the whole of it settling, then it sinks, still a building,
# storey after storey going flat at the foot of it (hospital_fall.gd), into a
# heap if that was the ground, onto what still stands if it was not, and throws
# the hunks he uses out over the plaza (wreck.gd). He points and one comes down;
# they come down by themselves as the storm goes on; what he throws tears more
# out of whatever it hits (`smash`). The back wall of every building stays, a
# storey or three of it, broken: that and the heaps are what is left.
#
# In his last (THE RAIN  ·  RISEN) all of that is undone. Every fall a room has
# had is kept (`Cell.past`), and hospital_risen.gd plays them backward
# (`rewind`) and has the place from then on; the sky over it is rain_sky.gd's.
#
# main.gd builds it (_build_hospital_level) and rain.gd drives it, through the
# group "hospital": wrecks, pick, bring_down, smash, storm_on, last_fall, lull,
# turn_up, rewind, hold_in, clear_lane.

const Main = preload("res://scripts/main.gd")
const Kit = preload("res://scripts/hospital_kit.gd")
const Wreck = preload("res://scripts/wreck.gd")
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Strike = preload("res://scripts/boss_fx.gd")
const Wet = preload("res://scripts/rain_fx.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Collapse = preload("res://scripts/hospital_fall.gd")

# the plaza: its half sizes, and how much is cut off each corner (the links stand across them)
const HX := 32.0
const HZ := 28.0
const CUT := 12.0
const FOOT := 2.4              # how far out from a building's front its heap runs
# Every building: the middle of its front's foot, the way it faces, rooms deep,
# storeys by column, the columns and storeys its modules are cut at, how it
# looks, and the columns a way in starts at.
const BUILDINGS := [
	{"at": Vector3(0.0, 0.0, -28.0), "yaw": 0.0, "rows": 3, "tall": [10, 10, 10, 11, 11, 11, 11, 10, 10, 10], "groups": [0, 3, 7, 10], "tiers": [0, 3, 7, 12], "skin": "tower"},
	{"at": Vector3(-32.0, 0.0, 0.0), "yaw": PI * 0.5, "rows": 3, "tall": [6, 6, 7, 7, 7, 7, 7, 7], "groups": [0, 3, 5, 8], "tiers": [0, 3, 8], "skin": "west", "ways": [1, 5]},
	{"at": Vector3(32.0, 0.0, 0.0), "yaw": -PI * 0.5, "rows": 3, "tall": [8, 8, 8, 6, 6, 5, 5, 5], "groups": [0, 3, 5, 8], "tiers": [0, 3, 9], "skin": "east", "ways": [1, 5]},
	{"at": Vector3(-26.0, 0.0, -22.0), "yaw": PI * 0.25, "rows": 2, "tall": [5, 5, 5, 5], "groups": [0, 4], "tiers": [0, 2, 6], "skin": "link"},
	{"at": Vector3(26.0, 0.0, -22.0), "yaw": -PI * 0.25, "rows": 2, "tall": [5, 5, 5, 5], "groups": [0, 4], "tiers": [0, 2, 6], "skin": "link"},
	{"at": Vector3(-26.0, 0.0, 22.0), "yaw": PI * 0.75, "rows": 2, "tall": [3, 3, 3, 3], "groups": [0, 4], "tiers": [0, 4], "skin": "small"},
	{"at": Vector3(26.0, 0.0, 22.0), "yaw": -PI * 0.75, "rows": 2, "tall": [2, 2, 2, 2], "groups": [0, 4], "tiers": [0, 3], "skin": "small"},
	{"at": Vector3(-12.0, 0.0, 28.0), "yaw": PI, "rows": 2, "tall": [2, 2, 2, 2], "groups": [0, 4], "tiers": [0, 3], "skin": "small"},
	{"at": Vector3(12.0, 0.0, 28.0), "yaw": PI, "rows": 2, "tall": [3, 3, 3, 3], "groups": [0, 4], "tiers": [0, 4], "skin": "small"},
	{"at": Vector3(0.0, 0.0, 28.0), "yaw": PI, "rows": 2, "tall": [3, 3], "groups": [0, 2], "tiers": [0, 4], "skin": "lobby"},
]
const SLABS := [[Vector3(-12.6, 0.0, 0.8), 0.17], [Vector3(12.6, 0.0, 0.8), -0.17]]     # [where, turned]
const SLAB := Vector3(7.4, 2.05, 1.5)
const PLINTH := Vector3(4.6, 1.15, 2.5)          # what the three of them stand on, over its step
const STEP_R := 3.7
const STEP_H := 0.34
# the water over the tiles: at first, in the gale, and after it
const CALM := 0.05
const HIGH_WATER := 0.34
# a module's fall
const G := 12.0                # how hard its rooms fall (big things look slow)
const CRUSH := 58.0            # under it as it lands
const SCREE := 26.0            # at the foot of a building whose top comes down
const MOST_WRECKS := 9
const SCRAPS_EACH := 230       # of each kind of scrap, for the whole map
# how often something comes down by itself once the gale is in (s), and how much
# of the place should have gone by the end of that stage
const WILD := Vector2(13.0, 20.0)
const RUIN_BY := 0.62

class Cell:
	var ty := 0
	var mm: MultiMesh
	var i := 0
	var at := Vector4i.ZERO       # building, column, storey, room deep (-1: beside the grid, a gable or a joint)
	var home: Transform3D
	var xf: Transform3D
	var num := 0.0
	var lit := 0.0
	var broken := 0.0
	var torn := 0                 # the sides nothing stands against any more: 1 left, 2 right, 4 over, 8 before, 16 under (32: it has come away itself)
	var shown := true
	var up := true
	var mod := -1                 # (-1: the back wall, which stays)
	var on := -1                  # once it has fallen: the module it lies on
	var solids: Array = []
	var past: Array = []          # every fall it has had, in order (his last stage plays them back: hospital_risen.gd)
	var lit0 := 0.0               # ...and how it was before any of them
	var shown0 := true

class Mod:
	var id := 0
	var b := 0
	var g := 0
	var tier := 0
	var cells: Array[Cell] = []
	var load: Array[Cell] = []    # what has come down onto it
	var litter: Array = []        # ...and the small stuff: [which scrap, its number, the count when it was thrown, where it lies, how, how big]
	var state := 0                # 0 stands, 1 is about to come down, 2 down
	var body: StaticBody3D
	var at: Vector3               # the middle of its front
	var foot: Vector3             # ...and that, on the ground
	var out: Vector3
	var hurt := 0

class Fall:
	var mods: Array[Mod] = []
	var how: Collapse             # how it goes
	var parts := {}               # every room of it -> which slice of that it is in
	var panes: Array = []         # its fronts, from the foot up, the glass still in them
	var panes_n := 1
	var bed := 0.0                # how high what it comes down on is
	var peels := false            # (on something that is staying: its front goes over the edge)
	var beats: Array = []         # each storey of it as it goes flat: [when, how high, how far out]
	var over := 1.5               # from letting go to the last of it down
	var t := 0.0
	var warn := 1.5
	var n := 4                    # the wrecks it throws
	var gone := false
	var hit := false
	var baked := false
	var ground := false
	var land := 1.0               # from letting go to the first of it down
	var glass := false
	var spots: Array = []
	var sent := 0
	var quiet := false
	var seat := Vector3.INF       # (someone in it: nothing lands on them)
	var puff := 0.0

class Faller:
	var cell: Cell
	var mm: MultiMesh
	var i := 0
	var num := 0.0
	var t := 0.0
	var dur := 1.0
	var a: Vector3
	var b: Vector3
	var vy := 0.0
	var q0: Basis
	var ax: Vector3
	var turn := 0.0
	var s0 := Vector3.ONE
	var s1 := Vector3.ONE
	var t0 := 0.0                 # (what it started its fall at: under 0, the wait before it went)
	var seq := 0                  # which of all the falls it was part of
	# (one that goes down with the building it is in: `m0` is where it stood, and
	# `tr` when it comes to the bottom, or, `shed`, is shaken out on the way)
	var how: Collapse
	var slice := 0
	var tr := 0.0
	var m0: Transform3D
	var shed := false
	var ease := 1.0               # (how it goes flat: the foot of a building slowly, and then all at once)
	var loose := false            # (it has: it is drawn torn from then on)
	var pane := INF               # when its glass goes

var main: Node
var nav: Node3D
var typhoon := false              # the gale is in
var level := CALM
var _level_to := CALM
var _level_rate := 0.02
var _grid := {}
var _all: Array[Cell] = []
var _rooms := {}                  # Vector2i(building, type) -> the node that draws them
var _seq := 0
var risen: Node3D                 # the place put back together, and what he does with it then (hospital_risen.gd)
var shards: Node3D                # ...and what its fronts break into for that (hospital_shards.gd)
var _last: GDScript
var _mods: Array[Mod] = []
var _cells_n := 0
var _down_n := 0
var _mat: ShaderMaterial
var _stone: Array = []
var _tiles: ShaderMaterial
var _floor: MeshInstance3D
var _sky: ShaderMaterial
var _spin := 0.0
var _spin_rate := 0.004
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _stay: StaticBody3D           # the back walls
var _heaps := {}                  # Vector2i(building, group) -> [mesh instance, shape, its body once it is up]
var _way := {}                    # Vector2i(building, group) -> its way in: [the middle of it, the floor under it, its lamp]
var _scrap: Array = []
var _scrap_mi: Array = []         # ...and what draws them
var _scrap_n: Array[int] = []
var _scrap_at := {}               # [kind, i] key -> where each lies
var _falls: Array[Fall] = []
var _fallers: Array[Faller] = []
var _rings := PackedVector4Array()
var _ring_i := 0
var _now := 0.0
var _wild_t := 0.0
var _wild_last := -1
var _p: CharacterBody3D
var _foot_at := Vector3.INF
var _probe: ReflectionProbe
var _lamps: Array = []            # [light, how bright]
var _power := 1.0
var _power_to := 1.0
var _ruin_goal := 0.0             # how much of it should be down by now (rain.gd says, by what he has left)
var _held := {}                   # someone thrown into a building (hold_in)
var _lead: MeshInstance3D         # what crackles off his finger (streamer)
var _lead_t := 0.0
var _veil: ColorRect

static func of(node: Node) -> Node3D:
	return node.get_tree().get_first_node_in_group("hospital") as Node3D

# ==== building it ====

func build(game: Node, region: Node3D, sky: ShaderMaterial) -> void:
	main = game
	nav = region
	_sky = sky
	add_to_group("hospital")
	name = "Hospital"
	_rng.seed = 18018
	Build.props(_noise, {seed = 181, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.16, fractal_octaves = 3})
	var grain := Tex.masonry_grain()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/hospital.gdshader")
	_mat.set_shader_parameter("grain", grain)
	for k in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/memorial.gdshader")
		m.set_shader_parameter("grain", grain)
		m.set_shader_parameter("kind", k)
		_stone.append(m)
	_rings.resize(12)
	_ground(grain)
	_stay = StaticBody3D.new()
	add_child(_stay)
	var want := {}                 # Vector2i(building, type) -> its cells
	for b in BUILDINGS.size():
		_raise(b, want)
	_lay(want)
	shards = load("res://scripts/hospital_shards.gd").new()
	add_child(shards)
	shards.begin(self)
	_last = load("res://scripts/hospital_risen.gd")            # (read now: first read as he screamed, it held the game a third of a second)
	_heap_all()
	_scraps()
	_memorial()
	_edge()
	_far()
	load("res://scripts/rain_sky.gd").warm()
	_lights()

func _box(parent: Node3D, size: Vector3, xf: Transform3D, kind := "", unseen := false) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	if kind != "":
		Surfaces.tag(cs, kind)
	if unseen:
		Surfaces.hide(cs)
	parent.add_child(cs)
	return cs

static func _xf(b: int) -> Transform3D:
	var d: Dictionary = BUILDINGS[b]
	return Transform3D(Basis(Vector3.UP, float(d["yaw"])), d["at"])

# Which room stands where.
func _kind(b: int, col: int, lv: int, row: int) -> int:
	var d: Dictionary = BUILDINGS[b]
	var tall: Array = d["tall"]
	if lv >= int(tall[col]):
		return Kit.ROOF_F if row == 0 else Kit.ROOF_I
	if row > 0:
		return Kit.INNER if (col + lv * 3 + row) % 3 != 0 else Kit.INNER_B
	var last := col == 0 or col == tall.size() - 1
	match str(d["skin"]):
		"tower":
			if lv == 0:
				return Kit.GROUND
			if lv >= 9:
				return Kit.CURTAIN_WALL
			if last:
				return Kit.BALCONY
			return Kit.CORE if col == 2 or col == 7 else (Kit.WARD if (lv + col) % 4 != 0 else Kit.WARD_B)
		"west":
			if lv == 0:
				return Kit.GROUND
			if col == 3 or col == 4:
				return Kit.CORE if col == 4 else Kit.CURTAIN_WALL
			return Kit.CURTAIN_WALL if lv >= 6 else (Kit.WARD if (lv * 2 + col) % 5 != 0 else Kit.WARD_B)
		"east":
			if lv == 0:
				return Kit.GROUND
			if col == 3 or col == 4:
				return Kit.CURTAIN_WALL if col == 3 else Kit.CORE
			return Kit.BALCONY if last else (Kit.WARD_B if (lv + col) % 3 == 0 else Kit.WARD)
		"link":
			return Kit.GROUND if lv == 0 else Kit.CURTAIN_WALL
		"lobby":
			return Kit.LOBBY if lv == 0 else Kit.CURTAIN_WALL
	return Kit.GROUND if lv == 0 else (Kit.CURTAIN_WALL if lv == int(tall[col]) - 1 and b % 2 == 0 else Kit.WARD_B)

func _raise(b: int, want: Dictionary) -> void:
	var d: Dictionary = BUILDINGS[b]
	var tall: Array = d["tall"]
	var rows: int = d["rows"]
	var groups: Array = d["groups"]
	var tiers: Array = d["tiers"]
	var ways: Array = d.get("ways", [])
	var n := tall.size()
	var base := _xf(b)
	# its modules
	var ids := {}
	for g in groups.size() - 1:
		for t in tiers.size() - 1:
			var m := Mod.new()
			m.id = _mods.size()
			m.b = b
			m.g = g
			m.tier = t
			m.out = base.basis.z
			var x := ((float(groups[g]) + float(groups[g + 1])) * 0.5 - n * 0.5) * 4.0
			var top := 0
			for c in range(groups[g], groups[g + 1]):
				top = maxi(top, int(tall[c]))
			m.at = base * Vector3(x, (float(tiers[t]) + minf(tiers[t + 1], top)) * 2.0, 0.0)
			m.foot = base * Vector3(x, 0.0, 0.0)
			m.body = StaticBody3D.new()
			add_child(m.body)
			ids[Vector2i(g, t)] = m.id
			_mods.append(m)
	var mod_of := func(col: int, lv: int) -> int:
		var g := 0
		while col >= int(groups[g + 1]):
			g += 1
		var t := 0
		while lv >= int(tiers[t + 1]):
			t += 1
		return ids[Vector2i(g, t)]
	for col in n:
		var stay := _rng.randi_range(1, 2 if rows == 2 else 3)
		if b == 0:
			stay += 1
		stay = mini(stay, int(tall[col]) - 1)
		var way := -1
		for w: int in ways:
			if col == w or col == w + 1:
				way = w
		for lv in int(tall[col]) + 1:
			for row in rows:
				if lv == 0 and way >= 0 and row < 2:
					if col == way and row == 0:
						_cell(want, Kit.ENTRY, Vector4i(b, col, 0, 0), base * Transform3D(Basis.IDENTITY, Vector3((way - n * 0.5 + 1.0) * 4.0, 0.0, 0.0)), mod_of.call(col, 0), true)
					continue
				var ty := _kind(b, col, lv, row)
				var xf := base * Transform3D(Basis.IDENTITY, Vector3((col - n * 0.5 + 0.5) * 4.0, lv * 4.0, -row * 4.0))
				var roof := lv == int(tall[col])
				var fixed := row == rows - 1 and lv < stay
				var c := _cell(want, ty, Vector4i(b, col, lv, row), xf, -1 if fixed else int(mod_of.call(col, lv)), row == 0 or roof)
				if row == 0 and not roof:
					c.lit = 1.0 if _rng.randf() < (0.5 if ty == Kit.CURTAIN_WALL or ty == Kit.CORE else 0.27) else 0.0
				_grid[c.at] = c
		# its blank sides
		if col == 0 or col == n - 1:
			for lv in int(tall[col]):
				for row in rows:
					var turn := Basis.IDENTITY if col == n - 1 else Basis(Vector3.UP, PI)
					var o := Vector3((col - n * 0.5 + 0.5) * 4.0, lv * 4.0, -row * 4.0 if col == n - 1 else -(row + 1) * 4.0)
					_cell(want, Kit.GABLE, Vector4i(b, col, lv, -1), base * Transform3D(turn, o), -1 if row == rows - 1 and lv < stay else int(mod_of.call(col, lv)), true)
		elif int(tall[col]) != int(tall[col + 1]):       # ...and where it steps down
			var hi: int = col if int(tall[col]) > int(tall[col + 1]) else col + 1
			for lv in range(mini(tall[col], tall[col + 1]), int(tall[hi])):
				for row in rows:
					var right := hi == col
					var o := Vector3((hi - n * 0.5 + 0.5) * 4.0, lv * 4.0, -row * 4.0 if right else -(row + 1) * 4.0)
					_cell(want, Kit.GABLE, Vector4i(b, hi, lv, -1), base * Transform3D(Basis.IDENTITY if right else Basis(Vector3.UP, PI), o), int(mod_of.call(hi, lv)), true)
	if str(d["skin"]) == "link":
		for s: float in [-1.0, 1.0]:
			for lv in int(tall[0]):
				var c := 0 if s < 0.0 else n - 1
				_cell(want, Kit.JOINT, Vector4i(b, c, lv, -1), base * Transform3D(Basis.IDENTITY, Vector3(s * 8.3, lv * 4.0, 0.1)), int(mod_of.call(c, lv)), true)
	if str(d["skin"]) == "tower":
		_cell(want, Kit.CROSS, Vector4i(b, 4, 8, -1), base * Transform3D(Basis.IDENTITY, Vector3(0.0, 33.0, 0.0)), int(mod_of.call(4, 8)), true).lit = 1.0

func _cell(want: Dictionary, ty: int, at: Vector4i, xf: Transform3D, mod: int, shown: bool) -> Cell:
	var c := Cell.new()
	c.ty = ty
	c.at = at
	c.home = xf
	c.xf = xf
	c.num = _rng.randf()
	c.mod = mod
	c.shown = shown
	if ty == Kit.ENTRY:
		c.lit = 1.0
	if mod >= 0:
		_mods[mod].cells.append(c)
		_cells_n += 1
	_all.append(c)
	var key := Vector2i(at.x, ty)
	if not want.has(key):
		want[key] = []
	want[key].append(c)
	return c

# Every building's rooms of a kind are one mesh laid many times over: a
# building off to the side costs nothing.
func _lay(want: Dictionary) -> void:
	var made := {}
	for key: Vector2i in want:
		if not made.has(key.y):
			made[key.y] = Kit.mesh(key.y, _mat)
		var list: Array = want[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = made[key.y]
		mm.instance_count = list.size()
		var box := AABB(list[0].home.origin, Vector3.ZERO)
		for i in list.size():
			var c: Cell = list[i]
			c.mm = mm
			c.i = i
			c.lit0 = c.lit
			c.shown0 = c.shown
			_put(c)
			if c.shown:
				_solid(c)
			box = box.expand(c.home.origin)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		# (as far as its rooms ever go: they fall in front of it)
		mi.custom_aabb = AABB(Vector3(box.position.x, -2.0, box.position.z), Vector3(box.size.x, box.end.y + 8.0, box.size.z)).grow(9.0)
		add_child(mi)
		_rooms[key] = mi

const NOWHERE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -50.0, 0.0))

func _put(c: Cell) -> void:
	c.mm.set_instance_transform(c.i, c.xf if c.shown else NOWHERE)
	c.mm.set_instance_custom_data(c.i, Color(c.num, c.lit, c.broken, float(c.torn)))

# What of a room stops a round: its front (or, with no front, the wall at its
# back) and its floor.
func _solid(c: Cell) -> void:
	var body: StaticBody3D = _stay if c.mod < 0 else _mods[c.mod].body
	if body == null or c.ty == Kit.CROSS or not c.solids.is_empty():
		return
	var parts: Array = []
	match c.ty:
		Kit.INNER, Kit.INNER_B:
			parts = [[Vector3(4.0, 4.0, 0.2), Vector3(0.0, 2.0, -3.9), ""], [Vector3(4.0, 0.3, 3.8), Vector3(0.0, 0.15, -1.9), ""]]
		Kit.ROOF_F:
			parts = [[Vector3(4.0, 0.3, 4.0), Vector3(0.0, 0.15, -2.0), ""], [Vector3(4.0, 1.15, 0.3), Vector3(0.0, 0.575, -0.1), ""]]
		Kit.ROOF_I:
			parts = [[Vector3(4.0, 0.3, 4.0), Vector3(0.0, 0.15, -2.0), ""]]
		Kit.JOINT:
			parts = [[Vector3(1.6, 4.0, 1.5), Vector3(0.0, 2.0, -0.6), ""]]
		Kit.GABLE:
			parts = [[Vector3(0.2, 4.0, 4.0), Vector3(2.1, 2.0, -2.0), ""]]
		Kit.BALCONY:
			parts = [[Vector3(4.0, 4.0, 0.2), Vector3(0.0, 2.0, -1.42), "glass"], [Vector3(4.0, 1.1, 0.1), Vector3(0.0, 0.85, 0.0), "glass"],
				[Vector3(4.0, 0.3, 3.9), Vector3(0.0, 0.15, -1.95), ""]]
		Kit.ENTRY:
			var hw := Kit.ENTRY_W * 0.5
			parts = [[Vector3(8.0, 0.6, 8.0), Vector3(0.0, 3.72, -4.0), ""], [Vector3(Kit.ENTRY_W, 3.5, 0.4), Vector3(0.0, 1.75, -Kit.ENTRY_IN - 0.2), "wood"]]
			for s: float in [-1.0, 1.0]:
				parts.append([Vector3(0.35, 4.0, 8.0), Vector3(s * (hw + 0.175), 2.0, -4.0), ""])
				parts.append([Vector3(1.1, 3.42, 0.4), Vector3(s * (hw - 0.2), 1.71, -0.2), ""])
				parts.append([Vector3(0.56, 0.48, 3.2), Vector3(s * (hw - 0.3), 0.24, -3.4), "wood"])
		_:
			var pane := "glass" if c.ty == Kit.CURTAIN_WALL or c.ty == Kit.GROUND or c.ty == Kit.LOBBY else ""
			parts = [[Vector3(4.0, 4.0, 0.32), Vector3(0.0, 2.0, -0.1), pane], [Vector3(4.0, 0.3, 3.7), Vector3(0.0, 0.15, -2.1), ""]]
	for q: Array in parts:
		c.solids.append(_box(body, q[0], c.home * Transform3D(Basis.IDENTITY, q[1]), q[2]))

func _show(c: Cell) -> void:
	if c.shown:
		return
	c.shown = true
	if c.up:
		_solid(c)

# ---- the ground and what stands on it ----

func _ground(grain: Texture2D) -> void:
	_tiles = ShaderMaterial.new()
	_tiles.shader = load("res://scripts/plaza.gdshader")
	_tiles.set_shader_parameter("grain", grain)
	_tiles.set_shader_parameter("half_size", Vector2(HX, HZ))
	var a := float(Main._level) * 2.399 + 0.6              # (the storm's wind: weather.gd)
	_tiles.set_shader_parameter("wind", Vector2(cos(a), sin(a)))
	var plane := PlaneMesh.new()
	Build.props(plane, {size = Vector2(HX * 2.0 + 15.0, HZ * 2.0 + 5.0), subdivide_width = 118, subdivide_depth = 90, material = _tiles})
	_floor = MeshInstance3D.new()
	Build.props(_floor, {mesh = plane, position = Vector3(0.0, CALM, 0.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(_floor)
	# the plaza is walked on, and is all of the navmesh there is
	var body := StaticBody3D.new()
	nav.add_child(body)
	var pts := PackedVector3Array()
	for y: float in [0.0, -1.0]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				pts.append(Vector3(sx * HX, y, sz * (HZ - CUT)))
				pts.append(Vector3(sx * (HX - CUT), y, sz * HZ))
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	cs.shape = hull
	body.add_child(cs)
	# ...on ground that goes on under everything
	var under := StaticBody3D.new()
	add_child(under)
	_box(under, Vector3(220.0, 2.0, 220.0), Transform3D(Basis.IDENTITY, Vector3(0.0, -1.03, 0.0)))
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(420.0, 1.0, 420.0)
	bm.material = Build.mat({albedo_color = Color(0.12, 0.12, 0.125), roughness = 0.4})
	Build.props(slab, {mesh = bm, position = Vector3(0.0, -0.56, 0.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(slab)
	# the ways in
	for b in BUILDINGS.size():
		var d: Dictionary = BUILDINGS[b]
		var n: int = d["tall"].size()
		for w: int in d.get("ways", []):
			_make_way(b, w, n)

func _make_way(b: int, w: int, n: int) -> void:
	var g := 0
	while w >= int(BUILDINGS[b]["groups"][g + 1]):
		g += 1
	var key := Vector2i(b, g)
	if _way.has(key):
		return
	var xf := _xf(b) * Transform3D(Basis.IDENTITY, Vector3((w - n * 0.5 + 1.0) * 4.0, 0.0, 0.0))
	var way_floor := StaticBody3D.new()
	nav.add_child(way_floor)
	_box(way_floor, Vector3(Kit.ENTRY_W, 1.0, Kit.ENTRY_IN + 1.0), xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.5 - Kit.ENTRY_IN * 0.5)))
	var lamp := OmniLight3D.new()
	Build.props(lamp, {light_color = Color(0.86, 0.94, 1.0), light_energy = 1.5, omni_range = 9.0, position = xf * Vector3(0.0, 2.9, -3.0)})
	add_child(lamp)
	_lamps.append([lamp, 1.5])
	_way[key] = [xf * Vector3(0.0, 0.0, -3.0), way_floor, lamp, xf]

func _part(mesh: Mesh, xf: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	add_child(mi)
	return mi

# The mother and her children (tools/make_statue.gd made the bronze), and the slabs.
func _memorial() -> void:
	var body := StaticBody3D.new()
	nav.add_child(body)
	var ring := CylinderMesh.new()
	Build.props(ring, {top_radius = STEP_R - 0.05, bottom_radius = STEP_R, height = STEP_H, radial_segments = 72, rings = 0})
	_part(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, STEP_H * 0.5, 0.0)), _stone[1])
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	Build.props(cy, {radius = STEP_R, height = STEP_H})
	cs.shape = cy
	cs.position.y = STEP_H * 0.5
	body.add_child(cs)
	var kit := Main.FortKit.new(self)
	var py := STEP_H + PLINTH.y * 0.5
	kit.box(PLINTH, Transform3D(Basis.IDENTITY, Vector3(0.0, py, 0.0)), _stone[1], false, 0.07)
	kit.box(Vector3(PLINTH.x + 0.24, 0.16, PLINTH.z + 0.24), Transform3D(Basis.IDENTITY, Vector3(0.0, STEP_H + 0.08, 0.0)), _stone[1], false, 0.03)
	_box(body, PLINTH, Transform3D(Basis.IDENTITY, Vector3(0.0, py, 0.0)))
	for s: Array in SLABS:
		var xf := Transform3D(Basis(Vector3.UP, float(s[1])), (s[0] as Vector3) + Vector3(0.0, SLAB.y * 0.5, 0.0))
		kit.box(SLAB, xf, _stone[1], false, 0.05)
		# split from the rock at its back, a rough skin over it
		for i in 14:
			var at := Vector3(_rng.randf_range(-3.3, 3.3), _rng.randf_range(-0.8, 0.75), -SLAB.z * 0.5 * signf((s[0] as Vector3).z + 0.01))
			kit.arrays(Main.FortKit.rock(700 + i, Vector3(_rng.randf_range(0.9, 1.7), _rng.randf_range(0.6, 1.0), 0.28)).surface_get_arrays(0), xf * Transform3D(Basis.IDENTITY, at), _stone[2])
		_box(body, SLAB, xf)
	kit.commit(self)
	var top := STEP_H + PLINTH.y
	var bronze := "res://models/statue.res"
	if ResourceLoader.exists(bronze):
		_part(load(bronze), Transform3D(Basis.IDENTITY, Vector3(0.0, top, 0.0)), _stone[0])
	for q: Array in [[Vector3(-0.55, top, 0.0), 0.5, 3.0], [Vector3(1.55, top, 0.0), 0.3, 1.9]]:     # (the mother with her daughter; the boy)
		var c2 := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		Build.props(cap, {radius = q[1], height = q[2]})
		c2.shape = cap
		c2.position = q[0] + Vector3(0.0, float(q[2]) * 0.5, 0.0)
		Surfaces.tag(c2, "steel")
		body.add_child(c2)

# No one leaves: a wall nobody sees, along the back walls and up.
func _edge() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var ring := [Vector2(-40.3, 16.5), Vector2(-40.3, -16.5), Vector2(-34.6, -18.9), Vector2(-22.9, -30.6), Vector2(-20.6, -36.3), Vector2(20.6, -36.3),
		Vector2(22.9, -30.6), Vector2(34.6, -18.9), Vector2(40.3, -16.5), Vector2(40.3, 16.5), Vector2(34.6, 18.9), Vector2(22.9, 30.6), Vector2(20.6, 32.3),
		Vector2(-20.6, 32.3), Vector2(-22.9, 30.6), Vector2(-34.6, 18.9)]
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var m := (a + b) * 0.5
		var d := b - a
		var out := m.normalized()
		var size := Vector3(d.length() + 1.0, 90.0, 1.0)
		_box(body, size, Transform3D(Basis(Vector3.UP, -atan2(d.y, d.x)), Vector3(m.x + out.x * 0.5, 44.0, m.y + out.y * 0.5)), "", true)

# The rest of the hospital, and the city it stands in, going off into the haze.
func _far() -> void:
	var m := Kit.MB.new()
	m.box(Vector3(0.0, 0.5, 0.0), Vector3.ONE, Kit.FAR)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m.done(_mat)
	var at: Array = []
	for i in 46:
		var a := TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / 46.0
		var r := _rng.randf_range(66.0, 90.0) if i % 2 == 0 else _rng.randf_range(100.0, 170.0)
		var h := _rng.randf_range(18.0, 34.0) if i % 2 == 0 else _rng.randf_range(26.0, 74.0)
		at.append(Transform3D(Basis(Vector3.UP, roundf(a * 2.0) * 0.5 + _rng.randf_range(-0.1, 0.1)) * Basis.from_scale(Vector3(_rng.randf_range(15.0, 32.0), h, _rng.randf_range(12.0, 20.0))),
			Vector3(cos(a) * r * 1.1, 0.0, sin(a) * r)))
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, Color(_rng.randf(), 0.0, 0.0, 0.0))
	var mi := MultiMeshInstance3D.new()
	Build.props(mi, {multimesh = mm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(mi)

func _lights() -> void:
	# two lamps let into the plinth, up at the three of them
	var py := STEP_H + PLINTH.y
	for q: Array in [[Vector3(-1.5, py + 0.05, 1.02), Vector3(-0.6, py + 2.2, 0.0)], [Vector3(0.75, py + 0.05, 1.02), Vector3(1.45, py + 1.3, 0.0)]]:
		var l := SpotLight3D.new()
		Build.props(l, {light_color = Color(1.0, 0.86, 0.78), light_energy = 1.5, spot_range = 6.0, spot_angle = 38.0, spot_attenuation = 0.7, shadow_enabled = false})
		add_child(l)
		l.look_at_from_position(q[0], q[1])
		_lamps.append([l, 1.5])
	# the walls and the sky in the water: drawn once, and again when something has come down
	_probe = ReflectionProbe.new()
	Build.props(_probe, {
		size = Vector3(HX * 2.0 + 2.0, 60.0, HZ * 2.0 + 2.0), position = Vector3(0.0, 28.0, 0.0), origin_offset = PROBE_AT,
		box_projection = true, update_mode = ReflectionProbe.UPDATE_ONCE, max_distance = 260.0, intensity = 1.0, ambient_mode = ReflectionProbe.AMBIENT_DISABLED,
	})
	add_child(_probe)

const PROBE_AT := Vector3(0.0, -24.4, 9.5)     # (seen from in front of the statue, not from inside it)
var _look_due := false
func _reflect() -> void:
	# (what he has hold of is red, or out over the tiles, and the water would keep the picture of it: when it has gone home, then)
	_look_due = risen != null and is_instance_valid(risen) and risen.busy()
	if _look_due:
		return
	_probe.origin_offset = PROBE_AT + Vector3(0.0, _rng.randf_range(-0.02, 0.02), 0.0)     # (moved a hair, it draws itself again)

# ---- the heaps ----

func _group(b: int, g: int) -> Vector2:
	var d: Dictionary = BUILDINGS[b]
	var n: int = d["tall"].size()
	return Vector2((float(d["groups"][g]) - n * 0.5) * 4.0, (float(d["groups"][g + 1]) - n * 0.5) * 4.0)

func _heap_h(b: int, g: int, lx: float, lz: float) -> float:
	var back := -(float(BUILDINGS[b]["rows"]) - 1.0) * 4.0
	var u := (FOOT - lz) / (FOOT - back)
	if u <= 0.0:
		return 0.0
	var x := _group(b, g)
	var top := 4.0 if back < -5.0 else 2.6
	var h := top * smoothstep(0.0, 0.85, u) * (1.0 - 0.15 * smoothstep(0.85, 1.0, u))
	h *= lerpf(0.42, 1.0, smoothstep(-1.0, 2.8, minf(lx - x.x, x.y - lx)))
	var w := _xf(b) * Vector3(lx, 0.0, lz)
	return h * (0.86 + 0.5 * _noise.get_noise_2d(w.x, w.z)) - 0.04

# Every heap there could be, made as the map loads and kept out of sight: a
# building coming down has enough to do.
func _heap_all() -> void:
	for b in BUILDINGS.size():
		var back := -(float(BUILDINGS[b]["rows"]) - 1.0) * 4.0
		var base := _xf(b)
		for g in BUILDINGS[b]["groups"].size() - 1:
			var x := _group(b, g)
			var nx := int(ceilf((x.y - x.x + 1.8) / 0.7))
			var nz := int(ceilf((FOOT - back) / 0.7))
			var v := PackedVector3Array()
			var nn := PackedVector3Array()
			var ix := PackedInt32Array()
			for j in nz + 1:
				for i in nx + 1:
					var lx := lerpf(x.x - 0.9, x.y + 0.9, float(i) / nx)
					var lz := lerpf(FOOT, back, float(j) / nz)
					v.append(base * Vector3(lx, _heap_h(b, g, lx, lz), lz))
					var e := 0.35
					var n := Vector3(_heap_h(b, g, lx - e, lz) - _heap_h(b, g, lx + e, lz), 2.0 * e, _heap_h(b, g, lx, lz - e) - _heap_h(b, g, lx, lz + e))
					nn.append(base.basis * n.normalized())
			for j in nz:
				for i in nx:
					var o := j * (nx + 1) + i
					ix.append_array([o, o + nx + 1, o + 1, o + 1, o + nx + 1, o + nx + 2])
			# (wound whichever way faces up)
			if (v[ix[1]] - v[ix[0]]).cross(v[ix[2]] - v[ix[0]]).y > 0.0:
				for k in range(0, ix.size(), 3):
					var t := ix[k + 1]
					ix[k + 1] = ix[k + 2]
					ix[k + 2] = t
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nn
			a[Mesh.ARRAY_INDEX] = ix
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(0, _mat)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.visible = false
			add_child(mi)
			var tri := ConcavePolygonShape3D.new()
			tri.backface_collision = true
			tri.set_faces(mesh.get_faces())
			_heaps[Vector2i(b, g)] = [mi, tri, null]

func _scraps() -> void:
	for v in Kit.SCRAPS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Kit.scrap(v, _mat)
		mm.instance_count = SCRAPS_EACH
		for i in SCRAPS_EACH:
			mm.set_instance_transform(i, NOWHERE)
			mm.set_instance_custom_data(i, Color(_rng.randf(), 0.0, 0.0, 0.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-50.0, -2.0, -46.0), Vector3(100.0, 60.0, 92.0))
		add_child(mi)
		_scrap.append(mm)
		_scrap_mi.append(mi)
		_scrap_n.append(0)

# ==== what rain.gd asks of it ====

# The hunks lying about that he can take, nearest `at` first.
func wrecks(at := Vector3.ZERO) -> Array:
	var out: Array = get_tree().get_nodes_in_group("wreck").filter(func(w: Node) -> bool: return int(w.get("st")) == Wreck.LYING)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out

# How many more are on their way: in the air, or in something about to fall.
func coming() -> int:
	var n: int = get_tree().get_nodes_in_group("wreck").filter(func(w: Node) -> bool: return int(w.get("st")) == Wreck.FLYING).size()
	for f in _falls:
		n += maxi(f.n - f.sent, 0) if not f.gone else maxi(f.spots.size() - f.sent, 0)
	return n

# How much of it is down, 0 to 1.
func ruin() -> float:
	return float(_down_n) / float(maxi(_cells_n, 1))

# How much should be, by now: the storm makes up the difference (rain.gd, by
# how much he has left of the stage).
func ruin_by(k: float) -> void:
	_ruin_goal = clampf(k, 0.0, 1.0) * RUIN_BY

func standing() -> int:
	return _mods.filter(func(m: Mod) -> bool: return m.state == 0).size()

# The way in someone at `p` is standing in, as the module it is the foot of (-1: none).
func way_at(p: Vector3) -> int:
	for key: Vector2i in _way:
		var l := (_way[key][3] as Transform3D).affine_inverse() * p
		if absf(l.x) < Kit.ENTRY_W * 0.5 and l.z < -0.6 and l.z > -Kit.ENTRY_IN and p.y < 3.6:
			for m in _mods:
				if m.b == key.x and m.g == key.y and m.tier == 0:
					return m.id
	return -1

# The same of anyone inside a building that is up, however they came in: by its doorway, through a front that has been
# torn out, or at the side, off what has come down next to it.
func inside(p: Vector3) -> int:
	var w := way_at(p)
	if w >= 0:
		return w
	for m in _mods:
		if m.tier != 0 or m.state != 0 and _heaps[Vector2i(m.b, m.g)][2] != null:      # (on its way down, and until there is a heap to stand on, it is still there to be under)
			continue
		var d: Dictionary = BUILDINGS[m.b]
		var l := _xf(m.b).affine_inverse() * p
		var x := _group(m.b, m.g)
		if l.x >= x.x and l.x <= x.y and l.z < -0.5 and l.z > -float(d["rows"]) * 4.0 and l.y < float(d["tall"][0]) * 4.0:
			return m.id
	return -1

# ...and one that is coming down.
func going(p: Vector3) -> bool:
	var id := inside(p)
	return id >= 0 and _mods[id].state != 0

func _above(m: Mod) -> Array[Mod]:
	var out: Array[Mod] = []
	for o in _mods:
		if o.b == m.b and o.g == m.g and o.tier > m.tier and o.state == 0:
			out.append(o)
	return out

func mod_at(id: int) -> Vector3:
	return _mods[id].at

func stands(id: int) -> bool:
	return id >= 0 and id < _mods.size() and _mods[id].state == 0

# Which part of it he should bring down: for choice one in front of whoever is
# looking, the top of a building before the foot of it, never the same place
# twice running. `foot`: only one that stands on the ground (what he throws you
# into), nearest `dir` from `from`.
func pick(from: Vector3, look := Vector3.ZERO, foot := false) -> int:
	var best := -1
	var most := -INF
	for m in _mods:
		if m.state != 0 or (foot and m.tier != 0):
			continue
		var to := m.foot - from
		to.y = 0.0
		var over := _above(m).size()
		var s := randf() * 1.6
		if look != Vector3.ZERO:
			s += to.normalized().dot(look) * (3.0 if foot else 1.7)
		if not foot:
			s -= over * 1.1                                      # (now and then all of a building at once)
			s -= 1.6 if m.id == _wild_last else 0.0
			s -= 1.4 if to.length() < 9.0 else 0.0
			s += 0.5 if BUILDINGS[m.b]["rows"] == 3 else 0.0
		elif to.length() < 7.0:
			s -= 2.5
		if s > most:
			most = s
			best = m.id
	return best

# Part of a building comes down, and whatever of it stands on that part. `warn`
# seconds of it going first; `n` hunks thrown clear. Gives the seconds until
# they are down (0: it is not standing).
func bring_down(id: int, warn := 1.5, n := 4, quiet := false) -> float:
	if not stands(id):
		return 0.0
	var m := _mods[id]
	var f := Fall.new()
	f.mods = _above(m)
	f.mods.append(m)
	f.warn = maxf(warn, 0.02)
	f.quiet = quiet
	var room := MOST_WRECKS - get_tree().get_nodes_in_group("wreck").size()
	f.n = clampi(n, 0, maxi(room, 0))
	for o in f.mods:
		o.state = 1
	_plan(f, m)
	_wild_last = id
	_falls.append(f)
	if not quiet:
		Sfx.play_3d(self, m.at, "hos_crack", 5.0, randf_range(0.92, 1.05), 34.0)
	# its lamps go
	for o in f.mods:
		for c in o.cells:
			if c.lit > 0.0 and c.ty != Kit.ENTRY:
				c.lit = 0.0
				_put(c)
	if warn > 0.4:
		for i in 3:
			var x := _group(m.b, m.g)
			_trickle(_xf(m.b) * Vector3(lerpf(x.x + 1.5, x.y - 1.5, (i + 0.5) / 3.0), float(BUILDINGS[m.b]["tiers"][m.tier]) * 4.0 + 1.0, 0.4), warn)
	return f.warn + f.how.when(f.how.first, _tall(m) - f.bed) + 0.6

# How high a part of a building goes, with all there is over it.
func _tall(m: Mod) -> float:
	var top := 0
	for c in range(int(BUILDINGS[m.b]["groups"][m.g]), int(BUILDINGS[m.b]["groups"][m.g + 1])):
		top = maxi(top, int(BUILDINGS[m.b]["tall"][c]))
	return minf(top, float(BUILDINGS[m.b]["tiers"].back())) * 4.0

# How it is going to go: onto what, which way, and which of its rooms go together.
func _plan(f: Fall, m: Mod) -> void:
	var d: Dictionary = BUILDINGS[m.b]
	var bed := _under_mod(m)
	while bed != null and bed.state == 2:                   # (what it stood on has gone already)
		bed = _under_mod(bed)
	f.peels = bed != null
	f.ground = not f.peels
	f.bed = float(d["tiers"][bed.tier + 1]) * 4.0 if bed != null else 0.0
	var open := [true, true]                                # (nothing stands in its way, that side)
	for o in _mods:
		if o.b == m.b and absi(o.g - m.g) == 1 and o.tier >= m.tier and o.state == 0:
			open[0 if o.g < m.g else 1] = false
	var side := 0.0 if open[0] == open[1] else -1.0 if open[0] else 1.0
	if open[0] and open[1]:
		side = 1.0 if randf() < 0.5 else -1.0
	var g0 := int(d["groups"][m.g])
	var cols := int(d["groups"][m.g + 1]) - g0
	var foot := float(d["tiers"][m.tier]) * 4.0
	f.how = Collapse.new()
	f.how.set_up(str(d["skin"]), _xf(m.b), _group(m.b, m.g), cols, foot, side, f.peels, 1.0 if f.warn > 0.1 else 1.5)
	for o in f.mods:
		for c in o.cells + o.load:
			f.parts[c] = _slice(f, c)
			if c.at.w == 0 and c.up and randf() < 0.75:
				f.panes.append(c)
	f.panes.sort_custom(func(a: Cell, b: Cell) -> bool: return a.at.z > b.at.z)      # (taken from the back)
	f.panes_n = maxi(f.panes.size(), 1)

# Something of his (or someone) has struck a building at `at`, going `dir`: the
# rooms round there are knocked out of it, and enough of that brings the part
# down. True if it struck anything standing.
func smash(at: Vector3, dir: Vector3, reach := 4.6, most := 6) -> bool:
	var near: Array = []
	for m in _mods:
		if m.state != 0:
			continue
		for c in m.cells:
			if not c.up or not c.shown or c.ty == Kit.ENTRY or c.ty == Kit.CROSS:
				continue
			var d := (c.home * Vector3(0.0, 2.0, -0.6)).distance_to(at)
			if d < reach:
				near.append([d, c])
	if near.is_empty():
		return false
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var hit := {}
	for k in mini(most, near.size()):
		var c: Cell = near[k][1]
		var m := _mods[c.mod]
		m.hurt += 1
		hit[m.id] = true
		_knock_out(c, dir, float(near[k][0]) * 0.03)
	_puffs(at, 5.0, 7)
	_scatter(at, 12, 5.0)
	for id: int in hit:
		var m := _mods[id]
		if float(m.hurt) > 0.3 * m.cells.size():
			bring_down(id, 0.9, 2)
	return true

# The gale is in: the water comes up, the wall of the storm shuts over the top,
# the lamps go, and from here on the place comes down by itself.
func storm_on() -> void:
	# (no sun to speak of behind a typhoon: its shadow faint, and blurred the
	# plain way. As wide and soft as the calm's, over the whole plaza, it was 6 ms
	# of the GPU's 13 a frame on HIGH)
	var sun := main.get_node_or_null("HosSun") as DirectionalLight3D if main != null else null
	if sun != null:
		Build.props(sun, {light_angular_distance = 0.0, shadow_blur = 2.6, shadow_opacity = 0.75})
	typhoon = true
	_wild_t = 7.0
	_level_to = HIGH_WATER
	_level_rate = 0.05
	_power_to = 0.35
	_spin_rate = 0.03
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void: _sky.set_shader_parameter("eye", k), 1.0, 0.0, 6.0).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("storm", k), 0.0, 1.0, 5.0)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("rain", k), 0.5, 1.6, 3.0)
	tw.tween_method(func(k: float) -> void: _finish("wet", k), 0.45, 0.85, 8.0)
	for i in 3:
		get_tree().create_timer(0.6 + i * 0.35, false).timeout.connect(_probe_later)

# (the rooms, and the shards of them)
func _finish(what: String, k: float) -> void:
	_mat.set_shader_parameter(what, k)
	shards.mat.set_shader_parameter(what, k)

func _probe_later() -> void:
	if is_inside_tree():
		_reflect()

# Everything that still stands comes down, one after another round the plaza,
# over `secs`: what his death cry does. `gentle`: nobody is hurt by it and it
# throws nothing (he has let go of it: hospital_risen.gd).
func last_fall(secs: float, from: Vector3, gentle := false) -> void:
	_wild_t = INF
	# (what is left of each goes from its foot, all of it at once; the tall ones, which take longest, among the first)
	var left: Array = _mods.filter(func(m: Mod) -> bool: return m.state == 0 and (_under_mod(m) == null or _under_mod(m).state != 0))
	var a0 := atan2(-from.z, -from.x)
	left.sort_custom(func(a: Mod, b: Mod) -> bool: return wrapf(atan2(a.foot.z, a.foot.x) - a0, 0.0, TAU) < wrapf(atan2(b.foot.z, b.foot.x) - a0, 0.0, TAU))
	for i in left.size():
		var id: int = left[i].id
		var takes := sqrt(_tall(left[i]) * 0.24) + 0.9
		get_tree().create_timer(0.1 + maxf(secs + 0.4 - takes, 0.0) * float(i) / maxf(left.size() - 1.0, 1.0), false).timeout.connect(func() -> void:
			if is_inside_tree():
				bring_down(id, 0.45 if not gentle else 0.12, 1 if i % 2 == 0 and not gentle else 0, i % 2 == 1 or gentle))
	_power_to = 0.0
	# (and what stands past them, before it can be seen)
	create_tween().tween_method(func(k: float) -> void: _mat.set_shader_parameter("beyond", k), 0.0, 1.0, secs)

# The gale is spent (he is down): the chop lies, the water stays.
func lull(secs: float) -> void:
	typhoon = false
	_spin_rate = 0.008
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("storm", k), 1.0, 0.0, secs)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("rain", k), 1.6, 0.25, secs)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("silt", k), float(_tiles.get_shader_parameter("silt")) if _tiles.get_shader_parameter("silt") != null else 0.0, 0.35, secs * 2.0)
	tw.tween_method(func(k: float) -> void: _sky.set_shader_parameter("eye", k), 0.0, 0.45, secs * 1.5).set_trans(Tween.TRANS_SINE)
	_level_to = 0.2
	_level_rate = 0.02

# His last stage: the rain leaves the water instead of landing in it.
func turn_up() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("rise", k), 0.0, 1.0, 2.0)
	tw.tween_method(func(k: float) -> void: _tiles.set_shader_parameter("rain", k), 0.25, 0.0, 1.0)
	tw.tween_method(func(k: float) -> void: _sky.set_shader_parameter("eye", k), 0.45, 0.12, 4.0)
	_spin_rate = -0.02

# (a room and the falls it has had hold on to one another: let go as the map
# goes, or neither ever is, and the engine falls over them on its way out)
func _exit_tree() -> void:
	for c in _all:
		c.past.clear()
	_fallers.clear()

# His last stage: everything that has come down goes back up and hangs there,
# in his hands (hospital_risen.gd). Gives the seconds until it does. `now`: it
# is simply so (a probe).
func rewind(now := false) -> float:
	typhoon = false
	_wild_t = INF
	risen = _last.new()
	add_child(risen)
	return risen.call("rewind", self, now)

# Everything loose within `r` of the way from a to b goes under (the ending's
# walk, the pod's ground).
func clear_lane(a: Vector3, b: Vector3, r: float) -> void:
	for w: Node3D in get_tree().get_nodes_in_group("wreck"):
		var q := Geometry3D.get_closest_point_to_segment(Vector3(w.global_position.x, 0.0, w.global_position.z), Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z))
		if Vector2(q.x - w.global_position.x, q.z - w.global_position.z).length() < r:
			w.call("go_under")

# What is first drawn here in the thick of the fight, drawn once now instead, far
# under the map, where main's rehearsal looks at it (main.gd THE REHEARSAL): his
# claw's first reach and his flood's first rise each held the game half a second.
var _stage: Node = self           # (what the dust and the glass are thrown up in)
func rehearse(root: Node3D, at: Vector3) -> void:
	load("res://scripts/rain_flood.gd").new().pose(root, self, at + Vector3(0.0, 0.0, -5.0))
	load("res://scripts/rain_claw.gd").new().pose(root, self, at + Vector3(2.0, 2.0, 0.0))
	for v in Kit.WRECKS:
		var w := Wreck.new()
		w.set("v", v)
		w.set("hos", self)
		root.add_child(w)
		w.remove_from_group("wreck")
		w.global_position = at + Vector3(-4.0 + 1.6 * v, 1.2, -2.0)
		w.call("take", self)
		w.set("_cover_to", 0.6)
	Wet.burst(root, at + Vector3(0.0, 0.5, 1.0), Vector3.UP, 1.0)
	Strike.zone(root, at + Vector3(0.0, 0.05, 1.0), 2.7)
	_stage = root
	_puffs(at + Vector3(-2.0, 1.0, 0.0), 4.0, 4)
	_trickle(at + Vector3(1.0, 2.0, 0.0), 1.0)
	_glass(at + Vector3(0.0, 1.5, 0.0), Vector3.BACK)
	bolt(at + Vector3(1.0, 0.0, -1.0))
	_stage = self
	# his last stage: the sky, what is left of it on the tiles, the shards and the light among them
	load("res://scripts/rain_sky.gd").new().pose(root, self, at)
	load("res://scripts/hospital_shards.gd").pose(root, at)

# Lightning out of the storm onto `at`: a branching bolt, there for a third of a
# second, its light on everything, sparks where it lands.
func bolt(at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mat := _bolt_mat()
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var top := at + Vector3(randf_range(-22.0, 22.0), 78.0, randf_range(-22.0, 22.0))
	var path := _crooked(top, at, 17, 5.0)
	_ribbon(im, path, cam.global_position, 0.34)
	for i in 5:
		var k := randi_range(3, 13)
		var from: Vector3 = path[k]
		_ribbon(im, _crooked(from, from + Vector3(randf_range(-20.0, 20.0), randf_range(-24.0, -9.0), randf_range(-20.0, 20.0)), 7, 2.6), cam.global_position, 0.15)
	im.surface_end()
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = im, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_stage.add_child(mi)
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(0.78, 0.87, 1.0), light_energy = 16.0, omni_range = 46.0, position = at + (at * Vector3(-1.0, 0.0, -1.0)).normalized() * 3.0})
	add_child(l)
	var tw := mi.create_tween()
	for e: Array in [[0.25, 0.05], [1.0, 0.03], [0.4, 0.06], [0.85, 0.04], [0.0, 0.2]]:
		tw.tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 1.0) * float(e[0]), float(e[1]))
	tw.tween_callback(mi.queue_free)
	var tl := l.create_tween()
	tl.tween_property(l, "light_energy", 4.0, 0.07)
	tl.tween_property(l, "light_energy", 12.0, 0.04)
	tl.tween_property(l, "light_energy", 0.0, 0.4)
	tl.tween_callback(l.queue_free)
	Strike.spray(_stage, at, (at * Vector3(-1.0, 0.0, -1.0)).normalized() + Vector3.UP * 0.4, Color(1.0, 0.98, 0.94, 1.0), 0.14, 17.0, 44)

func _bolt_mat() -> StandardMaterial3D:
	return Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, blend_mode = BaseMaterial3D.BLEND_MODE_ADD,
		cull_mode = BaseMaterial3D.CULL_DISABLED, vertex_color_use_as_albedo = true, disable_fog = true,
	})

# What crackles off his finger, toward the part he is pointing at, until the
# lightning comes: drawn afresh each time it is asked for, and gone a moment
# after it isn't.
func streamer(from: Vector3, to: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _lead == null:
		_lead = MeshInstance3D.new()
		Build.props(_lead, {mesh = ImmediateMesh.new(), material_override = _bolt_mat(), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(_lead)
	var im := _lead.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := _crooked(from, to, 9, 0.7, 0.1)
	_ribbon(im, path, cam.global_position, 0.05)
	for i in 3:
		var a: Vector3 = path[randi_range(2, 7)]
		_ribbon(im, _crooked(a, a + (to - from) * 0.25 + Vector3(randf_range(-1.6, 1.6), randf_range(-1.4, 1.4), randf_range(-1.6, 1.6)), 4, 0.4, 0.06), cam.global_position, 0.024)
	im.surface_end()
	_lead.visible = true
	_lead_t = 0.1

func _crooked(a: Vector3, b: Vector3, n: int, off: float, rough := 0.6) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var u := float(i) / n
		var w := off * sin(u * PI) + (rough if i > 0 and i < n else 0.0)
		out.append(a.lerp(b, u) + Vector3(randf_range(-w, w), randf_range(-w, w) * 0.3, randf_range(-w, w)) * 0.55)
	out[n] = b
	return out

func _ribbon(im: ImmediateMesh, path: PackedVector3Array, eye: Vector3, w: float) -> void:
	for halo: Array in [[w * 7.0, Color(0.35, 0.5, 1.0, 0.16)], [w, Color(2.2, 2.5, 3.0, 1.0)]]:
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			var s := (b - a).cross(eye - a).normalized() * float(halo[0]) * 0.5
			var c: Color = halo[1]
			var edge := Color(c, 0.0) if halo[0] != w else c
			for q: Array in [[a - s, edge], [a, c], [b, c], [a - s, edge], [b, c], [b - s, edge], [a, c], [a + s, edge], [b + s, edge], [a, c], [b + s, edge], [b, c]]:
				im.surface_set_color(q[1])
				im.surface_add_vertex(q[0])

# A ring going out over the water from `at`.
func ripple(at: Vector3, power: float) -> void:
	_rings[_ring_i] = Vector4(at.x, at.z, _now, power)
	_ring_i = (_ring_i + 1) % _rings.size()
	_tiles.set_shader_parameter("rings", _rings)

# Where `n` hunks can come down: out on the tiles before `m`, clear of you, of
# one another, of the stone and the bronze.
func _spots(m: Mod, n: int) -> Array:
	var out: Array = []
	var x := _group(m.b, m.g)
	var base := _xf(m.b)
	var taken: Array = get_tree().get_nodes_in_group("wreck").map(func(w: Node3D) -> Vector3: return w.global_position if int(w.get("st")) != Wreck.FLYING else w.get("goal"))
	for k in 90:
		if out.size() >= n:
			break
		var p := base * Vector3(randf_range(x.x - 5.0, x.y + 5.0), 0.0, randf_range(5.5, 19.0))
		if not on_tiles(p, 3.2) or not clear_of_stone(p, 1.9):
			continue
		if _p != null and Vector2(p.x - _p.global_position.x, p.z - _p.global_position.z).length() < 4.6:
			continue
		var ok := true
		for t: Vector3 in taken + out:
			ok = ok and Vector2(t.x - p.x, t.z - p.z).length() > 4.0
		if ok:
			out.append(p)
	return out

# On the plaza, `m` in from its edge.
static func on_tiles(p: Vector3, m := 0.0) -> bool:
	var x := absf(p.x)
	var z := absf(p.z)
	return x < HX - m and z < HZ - m and x + z < HX + HZ - CUT - m * 1.414

# `r` clear of the statue's step and the slabs.
static func clear_of_stone(p: Vector3, r: float) -> bool:
	if Vector2(p.x, p.z).length() < STEP_R + r:
		return false
	for s: Array in SLABS:
		var l := Basis(Vector3.UP, -float(s[1])) * (p - (s[0] as Vector3))
		if absf(l.x) < SLAB.x * 0.5 + r and absf(l.z) < SLAB.z * 0.5 + r:
			return false
	return true

# ==== it coming down ====

func _process(delta: float) -> void:
	_now += delta
	if _p == null or not is_instance_valid(_p):
		_p = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_tiles.set_shader_parameter("now", _now)
	_spin += delta * _spin_rate
	_sky.set_shader_parameter("spin", _spin)
	if absf(level - _level_to) > 0.0005:
		level = move_toward(level, _level_to, _level_rate * delta)
		_floor.position.y = level
		_tiles.set_shader_parameter("level", level)
		Main._flood_y = level
	if not is_equal_approx(_power, _power_to):
		_power = move_toward(_power, _power_to, delta * 0.25)
		_finish("power", _power)
	if typhoon or _power_to < 1.0:
		for l: Array in _lamps:
			if is_instance_valid(l[0]):
				(l[0] as Light3D).light_energy = float(l[1]) * (0.55 + 0.45 * _power) * (1.0 if fmod(_now * 1.7 + float((l[0] as Node3D).position.x), 5.3) > 0.4 else randf())
	_feet()
	if _lead != null and _lead.visible:
		_lead_t -= delta
		_lead.visible = _lead_t > 0.0
	for f in _falls.duplicate():
		_fall_tick(f, delta)
	if not _fallers.is_empty():
		_fall_all(delta)
	if typhoon:
		_wild_t -= delta
		if _wild_t <= 0.0 or (_ruin_goal > ruin() + 0.02 and _falls.is_empty() and _wild_t < WILD.x - 3.5):
			_wild_t = randf_range(WILD.x, WILD.y)
			var id := pick(Vector3.ZERO if _p == null else _p.global_position, Vector3.ZERO if _p == null else -_p.global_basis.z)
			if id >= 0:
				bring_down(id, 1.7, randi_range(2, 3))

# Your own feet in it: a ring for every step, a bigger one where you land.
var _was_air := false
func _feet() -> void:
	if _p == null or storming():
		return
	var at := _p.global_position
	var down := at.y < level + 0.12 and _p.is_on_floor()
	if down and _was_air:
		ripple(at, 1.0)
		_foot_at = at
	elif down and (_foot_at == Vector3.INF or at.distance_to(_foot_at) > 1.7):
		ripple(at, clampf(_p.velocity.length() / 16.0, 0.25, 0.8))
		_foot_at = at
	_was_air = not down

func storming() -> bool:
	return typhoon

func _fall_tick(f: Fall, delta: float) -> void:
	f.t += delta
	var m: Mod = f.mods.back()                    # (the lowest of it)
	if not f.gone:
		var k := clampf(f.t / f.warn, 0.0, 1.0)
		_panes_go(f, m, k)
		# it settles, and shudders, harder as it goes
		var u := (k - 1.0) * Collapse.PRE
		var off := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.2), randf_range(-1.0, 1.0)) * 0.05 * k * k
		for c: Cell in f.parts:
			if c.shown and (c.up or c.past.is_empty() or (c.past.back() as Faller).t >= (c.past.back() as Faller).dur):
				var xf: Transform3D = f.how.at(f.parts[c], u) * c.xf
				xf.origin += off
				c.mm.set_instance_transform(c.i, xf)
		_warn_you(f, m)
		if f.t >= f.warn:
			_let_go(f)
		return
	var since := f.t - f.warn
	while f.sent < f.spots.size() and since > 0.12 + 0.11 * f.sent:
		var from := m.at + m.out * 1.5 + Vector3(randf_range(-3.0, 3.0), randf_range(-1.5, 2.0), 0.0).rotated(Vector3.UP, float(BUILDINGS[m.b]["yaw"]))
		var w := Wreck.new()
		w.set("v", randi() % Kit.WRECKS)
		w.set("hos", self)
		nav.add_child(w)
		w.call("drop", from, f.spots[f.sent], randf_range(1.25, 1.6))
		f.sent += 1
	f.how.now = minf(since, f.over)
	# each storey of it as it goes flat: what glass it had, and the breath out of it
	while not f.beats.is_empty() and since >= float(f.beats[0][0]):
		_storey(f, m, f.beats.pop_front())
	# the dust is where it is coming down, and rolls out from there
	f.puff -= delta
	if f.puff <= 0.0 and since < f.over - 0.1:
		f.puff = 0.15
		var x := _group(m.b, m.g)
		var hard := clampf(f.how.speed(f.how.first, since) / 14.0, 0.25, 1.3)
		for z: float in ([1.2] if not f.peels else [0.6, 3.2]):
			var on := f.bed if z < 1.0 else 0.0
			if (z > 3.0 and since < f.land - 0.15) or (z < 1.0 and since > f.land + 0.2):
				continue
			_puffs(_xf(m.b) * Vector3(lerpf(x.x, x.y, randf()), on + 1.6, z), 5.0 + 3.0 * hard, 9, m.out * (2.0 + 5.5 * hard) + Vector3.UP * 0.6, 2.8, 2.9, float(BUILDINGS[m.b]["yaw"]), 1.0)
	if not f.hit and since >= f.land:
		f.hit = true
		_landed(f, m)
	if not f.baked and since >= f.land + 1.3:
		f.baked = true
		main.call("_rebake")
	if since > maxf(f.over, f.land + 1.3) + 0.3:
		_falls.erase(f)
		_reflect()

# Its windows go as it settles, from the foot of it up.
func _panes_go(f: Fall, m: Mod, k: float) -> void:
	if k < 0.12:
		return
	if not f.glass:
		f.glass = true
		Sfx.play_3d(self, m.at, "hos_glass", 1.0, randf_range(0.9, 1.1), 24.0)
	while not f.panes.is_empty() and float(f.panes.size()) / f.panes_n > 1.08 - 0.75 * k:
		var c: Cell = f.panes.pop_back()
		if not c.up:
			continue
		c.broken = randf_range(0.35, 1.0)
		_put(c)
		if randf() < 0.16:
			_glass(c.home * Vector3(0.0, 2.2, 0.3), m.out)

# One storey of it gone, `b` [when, how high, how far out].
func _storey(f: Fall, m: Mod, b: Array) -> void:
	var x := _group(m.b, m.g)
	var at := _xf(m.b) * Vector3(lerpf(x.x + 1.5, x.y - 1.5, randf()), float(b[1]) + 2.4, float(b[2]) + 0.5)
	_glass(at, m.out)
	if not f.quiet:
		_shake(0.05 * (1.0 if _p == null else clampf(1.4 - m.foot.distance_to(_p.global_position) / 50.0, 0.2, 1.0)))
		if randf() < 0.4:
			Sfx.play_3d(self, at, "hos_thud", 3.0, randf_range(0.7, 0.95), 26.0)

# Which slice of what is coming down a room is in: its column, and whether it is at the front.
func _slice(f: Fall, c: Cell) -> int:
	var m: Mod = f.mods.back()
	var col := c.at.y - int(BUILDINGS[m.b]["groups"][m.g])
	return clampi(col, 0, f.how.slices.size() / 2 - 1) * 2 + (0 if (f.how.inv * (c.xf * Vector3(0.0, 0.5, -2.0))).z > -4.0 else 1)

# Whoever stands under it is told.
func _warn_you(f: Fall, m: Mod) -> void:
	if f.quiet or _p == null or not _under(m, _p.global_position, f.ground):
		return
	_p.call("cover_warn", "GET CLEAR")

func _under(m: Mod, p: Vector3, ground: bool) -> bool:
	var l := _xf(m.b).affine_inverse() * p
	var x := _group(m.b, m.g)
	if l.x < x.x - 1.0 or l.x > x.y + 1.0:
		return false
	return l.z < (FOOT + 0.6 if ground else Collapse.REACH) and l.z > (-12.0 if ground else -0.5)

func _let_go(f: Fall) -> void:
	f.gone = true
	_seq += 1
	var m: Mod = f.mods.back()
	var base := _xf(m.b)
	var foot_lv := int(BUILDINGS[m.b]["tiers"][m.tier])
	var falling: Array[Cell] = []
	for o in f.mods:
		o.state = 2
		if o.body != null:
			o.body.queue_free()
			o.body = null
		for c in o.cells:
			c.solids.clear()
			if c.up:
				falling.append(c)
				_down_n += 1
		falling.append_array(o.load)
		o.load.clear()
	for c in falling:
		if c.up:
			c.up = false
			_grid.erase(c.at)
	for c in falling:
		if c.at.w >= 0:
			_bare(c.at)
	var how := f.how
	var x := _group(m.b, m.g)
	var back := -(float(BUILDINGS[m.b]["rows"]) - 1.0) * 4.0
	var under := _under_mod(m)
	while under != null and under.state == 2:
		under = _under_mod(under)
	# (some of it may still be on its way down from the part over it: what is
	# still standing in that goes on with this, and what is loose falls on, once)
	var mine := {}
	for c in falling:
		mine[c] = true
	var vys := {}
	for fl in _fallers:
		if fl.cell != null and mine.has(fl.cell):
			if fl.t >= fl.tr:
				vys[fl.cell] = fl.vy - G * maxf(fl.t - fl.tr, 0.0)
			else:
				vys[fl.cell] = INF
	_fallers = _fallers.filter(func(fl: Faller) -> bool: return fl.cell == null or not vys.has(fl.cell))
	for c in falling:
		var fl := Faller.new()
		fl.cell = c
		fl.ax = (base.basis.x * randf_range(-1.0, 1.0) + base.basis.z * randf_range(-1.0, 1.0) + Vector3.UP * 0.2).normalized()
		var keep := randf() < (0.5 if c.ty != Kit.GABLE and c.ty != Kit.JOINT else 0.3) and c.ty != Kit.ENTRY
		if float(vys.get(c, INF)) != INF:
			_fall_on(fl, c, f, x, back, keep)
			continue
		var slice := _slice(f, c)
		var front := slice % 2 == 0
		var off := front and f.peels                      # (over the edge, and down to the tiles)
		var l := how.inv * c.xf.origin
		var h := maxf(l.y - (0.0 if off else f.bed), 0.0)
		fl.how = how
		fl.slice = slice
		fl.m0 = c.xf
		# its turn: what is over it comes down on it, or it is shaken out before that
		fl.shed = c.ty == Kit.CROSS or (front and h > 7.0 and randf() < (0.24 if off else 0.15))
		var flat := how.when(slice, maxf(h - (0.0 if off else minf(h * 0.3, 2.0)), 0.0))
		fl.tr = flat if not fl.shed else flat * randf_range(0.5, 0.85)
		var p := how.at(slice, fl.tr) * c.xf
		fl.a = p.origin
		fl.q0 = p.basis
		var lp := how.inv * p.origin
		var to := Vector3(clampf(lp.x + randf_range(-0.9, 0.9), x.x + 1.2, x.y - 1.2), 0.0, 0.0)
		if fl.shed:
			fl.vy = -0.8 * how.speed(slice, fl.tr)
			var far := maxf(lp.y + 2.5, 0.5)
			var secs := (fl.vy + sqrt(fl.vy * fl.vy + 2.0 * G * far)) / G
			to.x = clampf(lp.x + randf_range(-2.0, 2.0), x.x, x.y)
			to.y = -2.5
			to.z = clampf(lp.z + randf_range(1.0, 4.0) * secs, 0.6, 2.2 if not off else Collapse.REACH - 0.8)
			keep = false
			fl.dur = fl.tr + secs
			fl.turn = randf_range(0.7, 2.2) * (1.0 if randf() < 0.5 else -1.0)
		else:
			fl.dur = fl.tr + clampf(how.when(slice, h + 3.6) - flat, 0.24, 1.15)
			fl.ease = lerpf(2.1, 1.0, clampf(h / 10.0, 0.0, 1.0))
			fl.turn = randf_range(0.08, 0.34) * (1.0 if randf() < 0.5 else -1.0)
			if off:
				keep = false
				to.y = -0.7
				to.z = clampf(lp.z + randf_range(-0.3, 0.8), 0.4, Collapse.REACH - 0.6)
			else:
				to.z = clampf(l.z * 0.75 + randf_range(-1.2, 1.8), back + 0.6, 0.6 if f.ground else -1.2)
				to.y = _heap_h(m.b, m.g, to.x, to.z) - randf_range(0.6, 1.5) if f.ground else f.bed + randf_range(-0.5, 1.4)
		fl.b = base * to
		if f.seat != Vector3.INF and Vector2(fl.b.x - f.seat.x, fl.b.z - f.seat.z).length() < 4.2:
			keep = false
		fl.s1 = Vector3(randf_range(0.8, 1.0), randf_range(0.28, 0.6), randf_range(0.75, 1.0)) if keep else Vector3(0.3, 0.1, 0.3) if fl.shed else Vector3(0.9, 0.06, 0.9)
		if c.xf.basis.y.length() < 0.7 and keep:
			fl.s1.y = 0.8                                  # (it was flat as it was)
		c.on = -1
		if keep and under != null:
			c.on = under.id
			under.load.append(c)
		fl.pane = 0.1 + 0.022 * h + randf() * 0.3
		if not c.shown:
			c.shown = true
			_put(c)
		_fallers.append(fl)
		_remember(c, fl)
		fl.t0 = -Collapse.PRE
		f.over = maxf(f.over, fl.dur)
	f.land = clampf(how.when(how.first, f.bed + 0.4 if f.peels else 2.2), 0.4, 3.2)
	var high := _tall(m)
	for lv in range(foot_lv, int(high / 4.0)):
		var h := lv * 4.0
		if f.peels:
			f.beats.append([how.when(0, h), 0.0, 3.0])
		if not f.peels or lv % 2 == 0:
			f.beats.append([how.when(how.first, h - f.bed), f.bed, 0.4])
	f.beats.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	# the smaller stuff with it, burst out of each storey as it goes flat
	for i in (54 if f.ground else 46):
		var slice := randi() % how.slices.size()
		var over := f.peels and randf() < 0.65
		var out := over or randf() < 0.55
		var h := randf_range(foot_lv * 4.0, high) - (0.0 if over else f.bed)
		var on := 0.0 if over else f.bed
		var from := base * Vector3(randf_range(x.x, x.y), on + randf_range(0.6, 3.6), randf_range(1.0, 4.0) if over else randf_range(-3.0, 0.8))
		var to := Vector3(randf_range(x.x - 0.8, x.y + 0.8), 0.0, 0.0)
		to.z = 0.5 + 5.0 * pow(randf(), 1.7) if out else randf_range(back + 0.6, 0.0)
		if over:
			to.z += 1.2
		var big := randf_range(0.35, 0.85) if out else randf_range(0.8, 1.5)
		if f.ground:
			to.y = _heap_h(m.b, m.g, to.x, to.z) + big * 0.08
		else:
			to.y = big * 0.1 if out else f.bed + 0.3 + randf() * 0.8
		var w := base * to
		if f.seat != Vector3.INF and Vector2(w.x - f.seat.x, w.z - f.seat.z).length() < 2.4:
			continue
		_throw_scrap(from, w, big, how.when(slice - slice % 2 if over else slice, h), null if f.ground or out else under)
	for o in f.mods:
		_litter_down(o, base, x, back, f.ground)
	f.spots = _spots(m, f.n)
	var near := 1.0 if _p == null else clampf(1.4 - m.foot.distance_to(_p.global_position) / 60.0, 0.35, 1.0)
	Sfx.play_3d(self, m.at, "hos_fall", 9.0 if not f.quiet else 3.0, randf_range(0.88, 1.04), 46.0)
	if not f.quiet and high - f.bed > 14.0:
		var at := m.foot
		get_tree().create_timer(maxf(f.over - 0.3, 0.1), false).timeout.connect(func() -> void:
			if is_inside_tree():
				Sfx.play_3d(self, at, "hos_slam", 5.0, randf_range(0.8, 0.95), 46.0)
				_shake(0.2 * near))
	_shake(0.09 * near)
	_puffs(base * Vector3((x.x + x.y) * 0.5, foot_lv * 4.0 + 2.0, 0.4), 4.0, 6, m.out * 3.0, 2.4, (x.y - x.x) * 0.5, float(BUILDINGS[m.b]["yaw"]), 0.6)

# A room that was in the air already when what it was coming down on went too: on it falls, by itself.
func _fall_on(fl: Faller, c: Cell, f: Fall, x: Vector2, back: float, keep: bool) -> void:
	var m: Mod = f.mods.back()
	var l := f.how.inv * c.xf.origin
	fl.a = c.xf.origin
	fl.q0 = c.xf.basis.orthonormalized()
	fl.s0 = c.xf.basis.get_scale()
	var to := Vector3(clampf(l.x + randf_range(-1.6, 1.6), x.x + 1.2, x.y - 1.2), f.bed, clampf(l.z * 0.75 + randf_range(-1.2, 1.8), back + 0.6, 0.6 if f.ground else -1.2))
	if f.ground:
		to.y = _heap_h(m.b, m.g, to.x, to.z) - randf_range(0.6, 1.5)
	fl.b = f.how.base * to
	fl.turn = randf_range(0.25, 1.1) * (1.0 if randf() < 0.5 else -1.0)
	fl.s1 = Vector3(randf_range(0.8, 1.0), randf_range(0.28, 0.6), randf_range(0.75, 1.0)) if keep and f.ground else Vector3(0.3, 0.1, 0.3)
	if fl.s1.y < 0.25:
		fl.b.y -= 2.5
	fl.vy = 0.0
	for old: Faller in c.past.slice(-1):
		fl.vy = old.vy - G * maxf(old.t - old.tr, 0.0) if old.how == null or old.shed else -6.0
	fl.dur = (fl.vy + sqrt(fl.vy * fl.vy + 2.0 * G * maxf(fl.a.y - fl.b.y, 0.3))) / G
	c.torn = 63
	c.broken = maxf(c.broken, 0.7)
	c.shown = true
	c.on = -1
	_put(c)
	_fallers.append(fl)
	_remember(c, fl)
	f.over = maxf(f.over, fl.dur)

# The small stuff that lay on a part of it goes down with it (left where it
# was, it hung in the sky).
func _litter_down(m: Mod, base: Transform3D, x: Vector2, back: float, ground: bool) -> void:
	if m.litter.is_empty():
		return
	var mine := {}
	for s: Array in m.litter:
		if _scrap_n[s[0]] - int(s[2]) < SCRAPS_EACH:             # (it has not been thrown again since)
			mine[Vector2i(s[0], s[1])] = s
	m.litter.clear()
	_fallers = _fallers.filter(func(fl: Faller) -> bool: return fl.cell != null or not mine.has(Vector2i(_scrap.find(fl.mm), fl.i)))
	for key: Vector2i in mine:
		var s: Array = mine[key]
		var fl := Faller.new()
		fl.mm = _scrap[key.x]
		fl.i = key.y
		fl.a = s[3]
		var l := base.affine_inverse() * fl.a
		var to := Vector3(clampf(l.x + randf_range(-1.5, 1.5), x.x, x.y), 0.0, clampf(l.z + randf_range(-0.5, 2.5), back, 1.5))
		to.y = _heap_h(m.b, m.g, to.x, to.z) + float(s[5]) * 0.08 if ground else -1.0
		fl.b = base * to
		fl.q0 = s[4]
		fl.ax = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		fl.turn = TAU
		fl.s0 = Vector3.ONE * float(s[5])
		fl.s1 = fl.s0
		fl.dur = sqrt(2.0 * maxf(fl.a.y - fl.b.y, 0.2) / G)
		fl.t = -randf() * 0.2
		_fallers.append(fl)

# What was next to a room that has gone: open on that side now, and seen.
const SIDES := [[Vector4i(0, -1, 0, 0), 2], [Vector4i(0, 1, 0, 0), 1], [Vector4i(0, 0, 1, 0), 16], [Vector4i(0, 0, -1, 0), 4], [Vector4i(0, 0, 0, 1), 8]]
func _bare(at: Vector4i) -> void:
	for s: Array in SIDES:
		var o: Cell = _grid.get(at + (s[0] as Vector4i))
		if o != null and o.up:
			o.torn |= int(s[1])
			o.broken = maxf(o.broken, 0.45)
			_show(o)
			_put(o)

func _under_mod(m: Mod) -> Mod:
	for o in _mods:
		if o.b == m.b and o.g == m.g and o.tier == m.tier - 1:
			return o
	return null

func _landed(f: Fall, m: Mod) -> void:
	var near := 1.0 if _p == null else clampf(1.5 - m.foot.distance_to(_p.global_position) / 45.0, 0.3, 1.2)
	_shake(0.2 * near)
	var base := _xf(m.b)
	var x := _group(m.b, m.g)
	var y := 1.2
	_puffs(base * Vector3((x.x + x.y) * 0.5, y, 1.0 if f.ground else 3.2), 8.0, 16, m.out * 7.5, 3.4, (x.y - x.x) * 0.5, float(BUILDINGS[m.b]["yaw"]), 1.0)
	for i in 5:
		ripple(base * Vector3(lerpf(x.x, x.y, i / 4.0), 0.0, 2.0), 1.6)
	if f.ground:
		_heap_up(m, f)
	# whoever is still under it
	if _p != null and _held.is_empty() and not f.quiet and _under(m, _p.global_position, f.ground) and _p.global_position.y < (9.0 if f.ground else 5.0):
		_strike_you(CRUSH if f.ground else SCREE, _p.global_position + Vector3(0.0, 2.5, 0.0))
		_p.call("launch", m.out * (13.0 if f.ground else 8.0) + Vector3.UP * 6.0)

func _strike_you(amount: float, at: Vector3) -> void:
	var by := get_tree().get_first_node_in_group("the_rain")
	if by == null:
		Main._hurt_by = "THE COLLAPSE"
	_p.call("take_damage", amount, at, by)
	Main._hurt_by = ""

# The foot of a building has gone: what it comes to rises out of the dust.
func _heap_up(m: Mod, f: Fall) -> void:
	var key := Vector2i(m.b, m.g)
	var h: Array = _heaps[key]
	var mi: MeshInstance3D = h[0]
	if mi.visible:
		return
	mi.visible = true
	mi.layers = 1 | (1 << 18)                     # (the storm's cover: rain stops on it)
	mi.position.y = -3.2
	var tw := mi.create_tween()
	tw.tween_property(mi, "position:y", 0.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if _way.has(key):
		var w: Array = _way[key]
		(w[1] as Node).queue_free()
		_lamps = _lamps.filter(func(l: Array) -> bool: return l[0] != w[2])
		(w[2] as Node).queue_free()
		_way.erase(key)
	get_tree().create_timer(0.62, false).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = h[1]
		body.add_child(cs)
		add_child(body)
		h[2] = body
		# (nobody is left inside it)
		for who in [_p] + get_tree().get_nodes_in_group("bots"):
			if who is CharacterBody3D and is_instance_valid(who):
				var l := _xf(m.b).affine_inverse() * (who as Node3D).global_position
				var x := _group(m.b, m.g)
				if l.x > x.x - 0.9 and l.x < x.y + 0.9 and l.z < FOOT and l.z > -(float(BUILDINGS[m.b]["rows"]) - 1.0) * 4.0:
					var top := _heap_h(m.b, m.g, l.x, l.z)
					if l.y < top + 0.1 and l.y > -3.0:
						(who as Node3D).global_position.y += top + 0.15 - l.y)

func _knock_out(c: Cell, dir: Vector3, wait: float) -> void:
	c.up = false
	_down_n += 1
	_grid.erase(c.at)
	for s in c.solids:
		if is_instance_valid(s):
			(s as Node).queue_free()
	c.solids.clear()
	if c.at.w >= 0:
		_bare(c.at)
	var b := c.at.x
	var base := _xf(b)
	var l := base.affine_inverse() * c.xf.origin
	var fl := Faller.new()
	fl.cell = c
	fl.a = c.xf.origin
	fl.q0 = c.xf.basis
	fl.b = base * Vector3(l.x + randf_range(-1.5, 1.5), -2.6, randf_range(0.6, 2.4))
	fl.ax = base.basis.x if randf() < 0.7 else base.basis.z
	fl.turn = randf_range(0.8, 2.2)
	fl.s1 = Vector3(0.5, 0.2, 0.5)
	fl.vy = randf_range(0.0, 1.5)
	fl.dur = (fl.vy + sqrt(fl.vy * fl.vy + 2.0 * G * maxf(fl.a.y - fl.b.y, 0.3))) / G
	fl.t = -wait
	c.torn = 63
	c.broken = 1.0
	c.shown = true
	_put(c)
	_fallers.append(fl)
	_seq += 1
	_remember(c, fl)

func _remember(c: Cell, fl: Faller) -> void:
	fl.t0 = fl.t
	fl.seq = _seq
	c.past.append(fl)

# (`on`: the part of a building it will lie on, if it is not the ground)
func _throw_scrap(from: Vector3, to: Vector3, size: float, wait := 0.0, on: Mod = null) -> void:
	var v := randi() % Kit.SCRAPS
	var mm: MultiMesh = _scrap[v]
	var i := _scrap_n[v] % SCRAPS_EACH             # (past the most there are, the oldest is thrown again)
	_scrap_n[v] += 1
	var fl := Faller.new()
	fl.mm = mm
	fl.i = i
	fl.a = from
	fl.b = to
	fl.q0 = Basis.from_euler(Vector3(randf() * 0.5, randf() * TAU, randf() * 0.5)) if v != 5 else Basis.from_euler(Vector3(-PI * 0.5 + randf_range(-0.35, 0.35), randf() * TAU, 0.0))
	fl.ax = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	fl.turn = TAU * (1.0 if randf() < 0.5 else -1.0)      # (a whole turn: it lands lying as it was laid)
	if v == 4:
		fl.q0 = Basis(Vector3.UP, randf() * TAU)
	fl.s0 = Vector3.ONE * size
	fl.s1 = fl.s0
	fl.vy = randf_range(0.0, 5.0)
	fl.dur = (fl.vy + sqrt(fl.vy * fl.vy + 2.0 * G * maxf(from.y - to.y, 0.2))) / G
	fl.t = -wait
	_fallers.append(fl)
	if on != null:
		on.litter.append([v, i, _scrap_n[v], to, fl.q0, size])

# How far it has got on its own, 0 to 1: nothing, while it is still part of a building.
static func by_itself(fl: Faller, t: float) -> float:
	return clampf((t - fl.tr) / maxf(fl.dur - fl.tr, 0.01), 0.0, 1.0)

# Where something falling is `t` seconds into its fall.
static func along(fl: Faller, t: float) -> Transform3D:
	if fl.how != null:
		if t < fl.tr:
			return fl.how.at(fl.slice, t) * fl.m0
		var s := minf(t, fl.dur) - fl.tr
		var part := by_itself(fl, t)
		var where := fl.a.lerp(fl.b, part)
		if fl.shed:
			where.y = fl.a.y + fl.vy * s - 0.5 * G * s * s
		# (flat in just as long as what was over it takes to come down the height of it)
		return Transform3D(Basis(fl.ax, fl.turn * (part if fl.shed else part * part)) * fl.q0
			* Basis.from_scale(Vector3.ONE.lerp(fl.s1, smoothstep(0.86, 1.0, part) if fl.shed else pow(part, fl.ease))), where)
	t = clampf(t, 0.0, fl.dur)
	var u := t / fl.dur
	var k := u * u if fl.cell != null else u          # (rooms go down together, and come apart on the way)
	var at := fl.a.lerp(fl.b, k)
	at.y = fl.a.y + fl.vy * t - 0.5 * G * t * t
	return Transform3D(Basis(fl.ax, fl.turn * k) * fl.q0 * Basis.from_scale(fl.s0.lerp(fl.s1, smoothstep(0.86, 1.0, u))), at)

func _fall_all(delta: float) -> void:
	var left: Array[Faller] = []
	for fl in _fallers:
		fl.t += delta
		if fl.t < 0.0:
			left.append(fl)
			continue
		var u := minf(fl.t / fl.dur, 1.0)
		var xf := along(fl, fl.t)
		if fl.cell != null:
			fl.cell.xf = xf
			if fl.t >= fl.pane:
				fl.pane = INF
				fl.cell.broken = maxf(fl.cell.broken, 0.75)
				_put(fl.cell)
			if fl.how != null and not fl.loose and fl.t >= fl.tr:
				fl.loose = true
				fl.cell.torn = 63
				fl.cell.broken = 1.0
				_put(fl.cell)
			fl.cell.mm.set_instance_transform(fl.cell.i, xf)
			if u >= 1.0 and fl.s1.y < 0.25:
				fl.cell.shown = false
				_put(fl.cell)
		else:
			fl.mm.set_instance_transform(fl.i, xf)
		if u < 1.0:
			left.append(fl)
	_fallers = left

# ---- what it looks like ----

func _shake(a: float) -> void:
	if _p != null:
		_p.call("add_shake", a)

# The dust of it: soft round billows with no fine grain (Fx's smoke, drawn for
# a grenade, went to static at this size). Lit at its corners and out of the
# sun's shadow, as all of the game's smoke is.
static var _dust_quad: QuadMesh
static func _dust() -> QuadMesh:
	if _dust_quad != null:
		return _dust_quad
	const N := 96
	var n1 := FastNoiseLite.new()
	Build.props(n1, {seed = 77, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.034, fractal_octaves = 3, fractal_gain = 0.45})
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(float(x) + 0.5, float(y) + 0.5) / N - Vector2(0.5, 0.5)
			var v := n1.get_noise_2d(x, y)
			var v2 := n1.get_noise_2d(x + 300, y * 1.6 + 90)
			var a := 1.0 - smoothstep(0.12, 0.86, d.length() * 2.0 + v * 0.62 + v2 * 0.22)
			var lum := clampf(0.86 + v2 * 0.3 - d.y * 0.3, 0.0, 1.0)      # (lit from over it)
			img.set_pixel(x, y, Color(lum, lum, lum, a * (0.82 + 0.18 * v2)))
	img.generate_mipmaps()
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, disable_receive_shadows = true,
		albedo_texture = ImageTexture.create_from_image(img), vertex_color_use_as_albedo = true, billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES,
		billboard_keep_scale = true, cull_mode = BaseMaterial3D.CULL_DISABLED, roughness = 1.0, proximity_fade_enabled = true, proximity_fade_distance = 1.6,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, distance_fade_min_distance = 0.8, distance_fade_max_distance = 4.5,
	})
	_dust_quad = QuadMesh.new()
	_dust_quad.size = Vector2(1.0, 0.86)
	_dust_quad.material = m
	return _dust_quad

# (`wide`: half the length of what it comes off, lying along `yaw`; `thick`: 1 the pale dust of a whole building)
func _puffs(at: Vector3, size: float, n: int, push := Vector3.ZERO, life := 3.0, wide := 2.4, yaw := 0.0, thick := 0.0) -> void:
	if typhoon:
		life *= 0.75                       # (the gale has it away)
	var p := Fx._emitter(_stage, at, _dust(), maxi(2, int(n * Fx._smoke_share(at, n))), life)
	var blow := Vector3.ZERO if not typhoon else Main._wind_drift * 0.5
	var turn := Basis(Vector3.UP, yaw)
	p.rotation.y = yaw
	Build.props(p, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(wide, 1.2 + wide * 0.18, 2.4),
		direction = turn.inverse() * (push + Vector3.UP * 1.2).normalized(), explosiveness = 0.86 if wide > 3.0 else 1.0, lifetime_randomness = 0.35,
		spread = 60.0, initial_velocity_min = 0.6 + push.length() * 0.2, initial_velocity_max = 2.5 + push.length(), damping_min = 1.2 + push.length() * 0.3,
		damping_max = 2.6 + push.length() * 0.5, gravity = turn.inverse() * Vector3(blow.x, 0.25, blow.z),
		scale_amount_min = size * 0.32, scale_amount_max = size * 1.1, angle_max = 360.0, angular_velocity_min = -14.0, angular_velocity_max = 14.0,
	})
	var k := (0.62 if typhoon else 1.0) * (1.0 + 0.75 * thick)
	p.scale_amount_curve = Fx._curve([Vector2(0.0, 0.3 + 0.2 * thick), Vector2(0.2, 0.8), Vector2(1.0, 1.7)])
	p.color_ramp = Fx._ramp([[0.0, Color(0.6 * k, 0.57 * k, 0.55 * k, 0.0)], [0.1, Color(0.6 * k, 0.57 * k, 0.55 * k, 0.7 + 0.22 * thick)], [0.45, Color(0.56 * k, 0.54 * k, 0.53 * k, 0.42 + 0.16 * thick)], [1.0, Color(0.52 * k, 0.51 * k, 0.51 * k, 0.0)]])

func _trickle(at: Vector3, secs: float) -> void:
	var p := Fx._emitter(_stage, at, _dust(), 8, secs + 0.6)
	Build.props(p, {
		one_shot = true, explosiveness = 0.1, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(1.6, 0.2, 0.3),
		direction = Vector3.DOWN, spread = 14.0, initial_velocity_min = 1.0, initial_velocity_max = 3.0, gravity = Vector3(0.0, -3.0, 0.0),
		scale_amount_min = 0.8, scale_amount_max = 2.0, angle_max = 360.0,
	})
	p.color_ramp = Fx._ramp([[0.0, Color(0.62, 0.6, 0.57, 0.0)], [0.12, Color(0.6, 0.58, 0.55, 0.75)], [1.0, Color(0.56, 0.54, 0.52, 0.0)]])

static var _shard: BoxMesh
func _glass(at: Vector3, out: Vector3) -> void:
	if _shard == null:
		_shard = BoxMesh.new()
		_shard.size = Vector3(0.12, 0.16, 0.012)
		_shard.material = Build.mat({albedo_color = Color(0.7, 0.8, 0.84), metallic = 0.5, roughness = 0.08, disable_receive_shadows = true})
	var p := Fx._emitter(_stage, at, _shard, 34, 1.7)
	Build.props(p, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(1.8, 1.0, 0.2), direction = (out + Vector3.UP * 0.1).normalized(), spread = 32.0,
		initial_velocity_min = 2.0, initial_velocity_max = 7.0, gravity = Vector3(0.0, -13.0, 0.0), angle_max = 360.0,
		angular_velocity_min = -500.0, angular_velocity_max = 500.0, scale_amount_min = 0.4, scale_amount_max = 1.6,
	})

func _scatter(at: Vector3, n: int, reach: float) -> void:
	for i in n:
		var a := randf() * TAU
		var to := at + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.8, reach)
		if not on_tiles(to, -1.0):
			continue
		var size := randf_range(0.25, 0.6)
		to.y = size * 0.1
		_throw_scrap(at, to, size)

# ==== someone thrown into it ====

# `p` (you) goes from where the claw let go into the foot of module `id`, and
# all of it comes down round you: through the front, down among it as it goes,
# and out onto the heap when it is done. `hurt`: what going through the front costs.
func hold_in(p: CharacterBody3D, id: int, hurt: float) -> void:
	var m := _mods[id]
	var base := _xf(m.b)
	var l := base.affine_inverse() * p.global_position
	var x := _group(m.b, m.g)
	var lx := clampf(l.x, x.x + 3.0, x.y - 3.0)
	var to := base * Vector3(lx, 2.6, 0.2)
	_held = {"p": p, "id": id, "t": 0.0, "from": p.global_position, "to": to, "hurt": hurt, "in": false, "lx": lx,
		"dur": maxf(p.global_position.distance_to(to) / 40.0, 0.3)}
	p.call("hold", self)

func _physics_process(delta: float) -> void:
	if _held.is_empty():
		return
	var p: CharacterBody3D = _held["p"]
	if not is_instance_valid(p):
		_held = {}
		return
	_held["t"] = float(_held["t"]) + delta
	var t := float(_held["t"])
	var m := _mods[int(_held["id"])]
	var base := _xf(m.b)
	if not bool(_held["in"]):
		var u := minf(t / float(_held["dur"]), 1.0)
		p.set("held_at", (_held["from"] as Vector3).lerp(_held["to"], u))
		if u < 1.0:
			return
		_held["in"] = true
		_held["t"] = 0.0
		var lx := float(_held["lx"])
		var seat := base * Vector3(lx, _heap_h(m.b, m.g, lx, -1.0) + 0.25, -1.0)
		_held["seat"] = seat
		_strike_you(float(_held["hurt"]), p.global_position)
		_shake(0.5)
		_glass(_held["to"], m.out)
		_dust_over(p)
		Sfx.play_2d(self, "rain_wreck", 2.0, 0.8)
		if m.state == 0:
			bring_down(m.id, 0.02, 3)
			for f in _falls:
				if m in f.mods:
					f.seat = seat
		# (turned round in the dark of it, to face out)
		p.rotation.y = atan2(-m.out.x, -m.out.z)
		p.set("held_at", base * Vector3(lx, 2.2, -1.2))
		return
	var seat: Vector3 = _held["seat"]
	var k := smoothstep(0.1, 0.9, t)
	p.set("held_at", (base * Vector3(float(_held["lx"]), 2.2, -1.2)).lerp(seat, k))
	if t > 1.75:
		_held = {}
		p.call("let_go", m.out * 3.0 + Vector3.UP * 3.0)

# Dust over everything you can see, clearing.
func _dust_over(_who: Node, k := 1.0, col := Color(0.2, 0.185, 0.175)) -> void:
	if _veil == null:
		var cl := CanvasLayer.new()
		cl.layer = 0
		add_child(cl)
		_veil = ColorRect.new()
		Build.props(_veil, {mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
		cl.add_child(_veil)
	_veil.color = Color(col, 0.97)
	var tw := _veil.create_tween()
	tw.tween_interval(0.35 * k * k)
	tw.tween_property(_veil, "color:a", 0.55 * k, 0.5 * k)
	tw.tween_property(_veil, "color:a", 0.0, 1.5 * k)
