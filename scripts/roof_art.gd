extends RefCounted
# ---------------------------------------------------------------------------
# The Rooftops: what stands where, and the making of it. main.gd (LEVEL 2) has
# the block built and stands the garrison; here are the thirteen towers
# (`ROOFS`, `WEDGE`, `DRUM`), what is on each roof (`_roofs`) and the ways from
# one to the next (`_ways`, `WAYS_OFF`), its light and its air. Every piece is
# made solid and drawn side by side in the scripts this makes: roof_towers.gd
# the buildings, roof_stuff.gd what is on their roofs, roof_boards.gd the
# billboards, roof_far.gd the city round about; roof_storm.gd brings some of it
# down. Each piece draws its chances from where it stands (`dice`), so the
# typhoon's block is the plain one with the storm's work done on it.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Kit = preload("res://scripts/roof_kit.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const Towers = preload("res://scripts/roof_towers.gd")
const Stuff = preload("res://scripts/roof_stuff.gd")
const Boards = preload("res://scripts/roof_boards.gd")
const Far = preload("res://scripts/roof_far.gd")
const RAIN := [0.0, 0.35, 0.6, 0.8, 1.0]      # how wet it all is, by the storm's state

var main: Node3D
var nav: Node3D
var kit: Kit
var fk: RefCounted                 # main's FortKit, for what is solid and on the navmesh
var gale := false
var towers: Towers
var stuff: Stuff
var boards: Boards
var far: Far
var solids: StaticBody3D           # what is solid and off the navmesh
var lit: Array[ShaderMaterial] = []     # everything told of the rain
const DARK := 0.5                  # the share of its signs the storm puts out
var board_at := [[], [], []]       # each billboard: its middle, half across it, half up it, its picture
var board_power := [0.0, 0.0, 0.0]
var live := false                  # what the storm will break is built as pieces of its own (main.gd _roof_tear)
var bridges: Array = []            # {piece, at, len, x, fate, lap}
var tower := {}                    # the loft's water tower, the one that goes over: {pivot, body}
var _under: Node3D                 # what a lamp is hung under while a piece is built
var _mats := {}
var _mirrors: Array[ShaderMaterial] = []      # what the billboards are seen in

func _init(owner: Node3D, region: Node3D, fort: RefCounted, typhoon: bool) -> void:
	main = owner
	nav = region
	fk = fort
	gale = typhoon
	solids = StaticBody3D.new()
	main.add_child(solids)
	_make()
	kit = Kit.new()
	kit.mats = _mats
	towers = Towers.new(self)
	stuff = Stuff.new(self)
	boards = Boards.new(self)
	far = Far.new(self)

static func dice(key: int, s: float) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, roundi(s * 8.0)])
	return rng

# The same for a place.
static func roll(p: Vector3, key := 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, roundi(p.x * 8.0), roundi(p.y * 8.0), roundi(p.z * 8.0)])
	return rng

func dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("relief", MarshKit.relief())
	m.set_shader_parameter("waterline", -100.0)
	lit.append(m)

func _shaded(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	dress(m)
	return m

func _make() -> void:
	_mats[Kit.STEEL] = _shaded("res://scripts/causeway_steel.gdshader")
	_mats[Kit.MASON] = _shaded("res://scripts/roof_solid.gdshader")
	_mats[Kit.DECK] = _shaded("res://scripts/roof_deck.gdshader")
	_mirrors.append(_mats[Kit.DECK])

func rained(state: int) -> void:
	wet(RAIN[clampi(state, 0, 4)])

func wet(much: float) -> void:
	for m in lit:
		m.set_shader_parameter("rain", much)
	boards.through(much)

# Something solid the garrison has no road over.
func solid(size: Vector3, at: Vector3, basis := Basis.IDENTITY) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, at)
	solids.add_child(cs)
	return cs

# A red lamp for whatever flies.
func beacon(at: Vector3, r: float) -> void:
	kit.of(8.0, 1.0)
	kit.col = Color(1.0, 0.10, 0.06)
	kit.turned(Kit.STEEL, PackedVector2Array([Vector2(r * 0.7, -r), Vector2(r, -r * 0.3), Vector2(r * 0.86, r * 0.5), Vector2(0.0, r)]), Transform3D(Basis.IDENTITY, at), 10)


# An omni, no shadow: the lamps up here are small and many.
func lamp(at: Vector3, col: Color, reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	Build.props(l, {light_color = col, omni_range = reach, light_energy = energy, position = at, light_volumetric_fog_energy = 0.6})
	(_under if _under != null else main).add_child(l)
	return l

# The billboards as what is wet sees them: the roofs' felt, and the flood on them.
func mirror() -> void:
	for m: ShaderMaterial in _mirrors:
		for q in 3:
			if (board_at[q] as Array).is_empty():
				continue
			var c := "abc"[q]
			m.set_shader_parameter("board_" + c, board_at[q][3])
			m.set_shader_parameter("at_" + c, Basis(board_at[q][0], board_at[q][1], board_at[q][2]))
		m.set_shader_parameter("board_power", Vector3(board_power[0], board_power[1], board_power[2]))

func boards_seen_in(m: ShaderMaterial) -> void:
	_mirrors.append(m)
	mirror()

# The same number for the same place every time, 0 to 1 (main.gd _ty_hash).
static func ty_hash(p: Vector3) -> float:
	var v := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1030, 1.0), fposmod(p.z * 0.0973, 1.0))
	v += Vector3.ONE * v.dot(Vector3(v.y, v.z, v.x) + Vector3.ONE * 33.33)
	return fposmod((v.x + v.y) * v.z, 1.0)

# A piece of its own: whatever `build` lays goes under a pivot at `at` (what it
# turns about), its collision on the navmesh's region as the rest is.
func piece(build: Callable, at := Vector3.ZERO) -> Dictionary:
	var keep := kit
	var keep_fk := fk
	var pivot := Node3D.new()
	pivot.position = at
	main.add_child(pivot)
	var inner := Node3D.new()
	inner.position = -at
	pivot.add_child(inner)
	kit = Kit.new()
	kit.mats = _mats
	fk = keep_fk.get_script().new(nav)
	_under = inner
	build.call()
	kit.commit(inner)
	var out := {"pivot": pivot, "body": fk.body}
	_under = null
	kit = keep
	fk = keep_fk
	return out

# One thing that will be moved: what `build` lays about the origin, solid nowhere.
func bit(build: Callable) -> Node3D:
	var keep := kit
	kit = Kit.new()
	kit.mats = _mats
	build.call()
	var n := Node3D.new()
	kit.commit(n)
	kit = keep
	return n

func done() -> void:
	kit.commit(main)
	towers = null
	far = null

# (It and what it made hold one another: let go of, or they are never freed.)
func let_go() -> void:
	towers = null
	stuff = null
	boards = null
	far = null
	kit = null
	fk = null

# An hour before sunrise: an ember along the east, its light coming low and
# soft across the roofs, the blue of the sky on everything that faces it, and
# mist lying in the streets underneath.
func air() -> Environment:
	var dawn := DirectionalLight3D.new()
	Build.props(dawn, {
		rotation = Vector3(deg_to_rad(-9.0), deg_to_rad(95.0), 0.0), light_color = Color(1.0, 0.64, 0.49),
		light_energy = 0.85, light_specular = 0.0, light_angular_distance = 0.8, shadow_enabled = true, directional_shadow_max_distance = 170.0,
		light_volumetric_fog_energy = 1.6,
	})
	dawn.set_meta("dappled", true)          # (weather.gd: blurred wider still, on STANDARD every edge of it came out in dots)
	main.add_child(dawn)
	var over := DirectionalLight3D.new()
	Build.props(over, {rotation = Vector3(deg_to_rad(-74.0), deg_to_rad(-60.0), 0.0), light_color = Color(0.58, 0.68, 0.92), light_energy = 0.30, light_specular = 0.0, shadow_enabled = false})
	main.add_child(over)
	var sky := Sky.new()
	var look := ShaderMaterial.new()
	look.shader = load("res://scripts/roof_sky.gdshader")
	look.set_shader_parameter("gale", 1.0 if gale else 0.0)
	sky.sky_material = look
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.34, 0.415, 0.575), ambient_light_energy = 0.80, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.6 if gale else 1.9, ssao_enabled = true, ssao_radius = 1.4, ssao_intensity = 1.6,
		glow_enabled = true, glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.5, glow_bloom = 0.05, glow_hdr_threshold = 1.05,
		fog_enabled = true, fog_light_color = Color(0.115, 0.165, 0.285), fog_density = 0.0030, fog_sky_affect = 0.0, fog_height = -2.0, fog_height_density = 0.055,
		fog_aerial_perspective = 0.35, fog_sun_scatter = 0.08,
		volumetric_fog_enabled = true, volumetric_fog_density = 0.0035, volumetric_fog_albedo = Color(0.52, 0.62, 0.84), volumetric_fog_length = 110.0,
		volumetric_fog_ambient_inject = 0.35, volumetric_fog_sky_affect = 0.0, volumetric_fog_anisotropy = 0.5,
		adjustment_enabled = true, adjustment_saturation = 1.0, adjustment_contrast = 1.04,
	})
	return env

# ---- the block ----

# The roofs: each one's middle, how wide and how long it is, how high it stands.
const ROOFS := {
	"A": [-45.0, -45.0, 30.0, 30.0, 14.0], "B": [0.0, -45.0, 26.0, 26.0, 14.0], "C": [45.0, -45.0, 24.0, 24.0, 14.0],
	"D": [-45.0, 10.0, 28.0, 28.0, 18.0], "E": [10.0, 5.0, 30.0, 30.0, 14.0], "cabin": [10.0, 13.0, 22.0, 8.0, 18.0],
	"F": [45.0, 45.0, 24.0, 24.0, 11.0], "G": [-30.0, 52.0, 26.0, 26.0, 11.0], "H": [5.0, 48.0, 20.0, 20.0, 11.0],
	"I": [47.0, 0.0, 22.0, 24.0, 16.0], "J": [-45.0, -17.0, 20.0, 12.0, 16.0], "K": [-17.0, 30.0, 12.0, 10.0, 12.5],
}
# ...and the two that are not square to the rest (2026-12-28, asked for: "add a
# building or two to make it a bit less square"): L, a flatiron in the gap
# between J, B and E, its back to B and its prow toward where you come in; and
# M, a round tower out past I and F.
const WEDGE := {"back": Vector2(-22.0, -23.0), "ahead": Vector2(0.24192, 0.97030), "long": 27.0, "half": 7.5, "nose": 1.8, "high": 17.0}
const DRUM := {"at": Vector2(74.0, 22.0), "r": 10.5, "high": 13.5}

# Where a way crosses the edge of a roof: [where, how far either side of there,
# how high the roof is].
const WAYS_OFF := [
	[Vector2(-30.0, -45.0), 1.4, 14.0], [Vector2(-45.0, -30.0), 1.4, 14.0], [Vector2(-13.0, -45.0), 1.4, 14.0], [Vector2(13.0, -45.0), 1.4, 14.0],
	[Vector2(10.0, -32.0), 1.4, 14.0], [Vector2(-11.6, -32.0), 1.65, 14.0], [Vector2(33.0, -45.0), 1.4, 14.0], [Vector2(54.0, -33.0), 1.4, 14.0],
	[Vector2(-31.0, 14.0), 1.4, 18.0], [Vector2(-31.0, 20.3), 1.75, 18.0], [Vector2(-49.0, -4.0), 1.4, 18.0], [Vector2(-1.0, 14.0), 1.4, 18.0], [Vector2(10.0, 9.0), 1.65, 18.0],
	[Vector2(10.0, -10.0), 1.4, 14.0], [Vector2(10.0, 20.0), 1.65, 14.0], [Vector2(25.0, 5.0), 1.4, 14.0], [Vector2(-5.0, -5.4), 1.4, 14.0],
	[Vector2(33.0, 48.0), 1.4, 11.0], [Vector2(42.0, 33.0), 1.4, 11.0], [Vector2(57.0, 38.0), 1.95, 11.0],
	[Vector2(-17.0, 50.0), 1.4, 11.0], [Vector2(-20.0, 39.0), 1.4, 11.0], [Vector2(-5.0, 50.0), 1.4, 11.0], [Vector2(15.0, 48.0), 1.4, 11.0], [Vector2(-5.0, 40.0), 2.1, 11.0], [Vector2(10.0, 38.0), 1.4, 11.0],
	[Vector2(36.0, 5.0), 1.4, 16.0], [Vector2(54.0, -12.0), 1.4, 16.0], [Vector2(42.0, 12.0), 1.4, 16.0], [Vector2(58.0, 8.0), 1.85, 16.0],
	[Vector2(-45.0, -23.0), 1.4, 16.0], [Vector2(-49.0, -11.0), 1.4, 16.0], [Vector2(-35.0, -17.5), 1.45, 16.0],
	[Vector2(-20.0, 35.0), 1.4, 12.5], [Vector2(-11.0, 32.5), 2.15, 12.5], [Vector2(-23.0, 26.7), 1.75, 12.5],
	[Vector2(-16.4, -24.4), 1.95, 17.0], [Vector2(-14.0, -5.4), 1.4, 17.0], [Vector2(-27.9, -18.4), 1.5, 17.0],
	[Vector2(66.1, 15.1), 1.4, 13.5], [Vector2(66.36, 29.19), 1.4, 13.5],
]

# L's plan: down its west side, round its nose, up its east side, across its back.
static func wedge() -> PackedVector2Array:
	var u: Vector2 = WEDGE["ahead"]
	var side := Vector2(u.y, -u.x)
	var o: Vector2 = WEDGE["back"]
	var tip := o + u * float(WEDGE["long"])
	var r: float = WEDGE["nose"]
	var out := PackedVector2Array([o - side * float(WEDGE["half"])])
	for q in 9:
		var t := PI * float(q) / 8.0
		out.append(tip - side * r * cos(t) + u * r * sin(t))
	out.append(o + side * float(WEDGE["half"]))
	return out

static func drum() -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in 40:
		var t := TAU * float(q) / 40.0
		out.append((DRUM["at"] as Vector2) + Vector2(sin(t), cos(t)) * float(DRUM["r"]))
	return out

# What is on each roof, off its paths and clear of the pods' grounds. Gaps
# between things are under a metre or over 1.6 (a brute wedges in between).
func block(live_ := false) -> void:
	live = live_
	var rf := ROOFS.duplicate()
	rf["L"] = [wedge(), WEDGE["high"]]
	rf["M"] = [drum(), DRUM["high"]]
	towers.all(rf)
	_roofs()
	_ways()
	boards.all(live)
	far.all()
	stuff.maps(_mats[Kit.DECK])
	mirror()

# A place on the flatiron: `s` metres from its back toward its prow, `across`
# from its middle toward the east.
static func on_wedge(s: float, across: float) -> Vector3:
	var u: Vector2 = WEDGE["ahead"]
	var p: Vector2 = (WEDGE["back"] as Vector2) + u * s + Vector2(u.y, -u.x) * across
	return Vector3(p.x, WEDGE["high"], p.y)

# ...and on the round one: `deg` round from south by the east, `r` out.
static func on_drum(deg: float, r: float) -> Vector3:
	var t := deg_to_rad(deg)
	var c: Vector2 = DRUM["at"]
	return Vector3(c.x + sin(t) * r, DRUM["high"], c.y + cos(t) * r)

func _on(tower_: int) -> void:
	kit.place = tower_ * 4 + 1
	kit.frame = Transform3D()

func _roofs() -> void:
	var u := Vector3(1.6, 1.2, 1.6)
	var low := Vector3(1.6, 1.1, 1.6)
	var brick := Color(0.44, 0.30, 0.235)
	_on(1)                                                      # A, the hotel
	stuff.hut(Vector3(-50.0, 14.0, -50.0), 5.5, 5.5, 3.0, 0.0, brick, Color(0.20, 0.27, 0.23))
	stuff.unit(u, Vector3(-55.6, 14.0, -42.0))
	stuff.unit(low, Vector3(-40.0, 14.0, -52.0))
	stuff.skylight(Vector3(-42.0, 14.0, -54.0))
	stuff.vent(Vector3(-33.2, 14.0, -51.0))
	stuff.pipes(Vector3(-34.2, 14.0, -58.4), Vector3(-34.2, 14.0, -53.0))
	stuff.shelter(Vector3(-40.0, 14.0, -38.0), 7.5, 5.5, 0.0, 0)
	stuff.chimney(Vector3(-59.3, 14.0, -36.0), PI * 0.5, 4)
	stuff.chimney(Vector3(-33.0, 14.0, -30.7), 0.0, 3)
	_on(2)                                                      # B, the stepped tower's shoulder
	stuff.hut(Vector3(3.0, 14.0, -39.0), 5.0, 4.5, 3.0, 1.0, Color(0.60, 0.565, 0.505), Color(0.22, 0.20, 0.17))
	stuff.shelter(Vector3(-6.0, 14.0, -50.0), 7.0, 5.0, 0.0, 1)
	stuff.unit(u, Vector3(9.6, 14.0, -40.5))
	stuff.vent(Vector3(9.4, 14.0, -52.4))
	stuff.skylight(Vector3(2.6, 14.0, -52.8))
	stuff.pipes(Vector3(11.6, 14.0, -57.0), Vector3(11.6, 14.0, -48.4))
	_on(3)                                                      # C, concrete
	stuff.water_tower(Vector3(48.0, 14.0, -50.0), 3.0, 3.2)
	stuff.shelter(Vector3(40.0, 14.0, -39.0), 6.5, 5.0, PI * 0.5, 0)
	stuff.mast(Vector3(50.0, 14.0, -42.0), 6.5)
	stuff.unit(u, Vector3(39.0, 14.0, -51.0))
	stuff.unit(Vector3(2.6, 1.4, 1.5), Vector3(47.2, 14.0, -35.0))
	stuff.vent(Vector3(52.6, 14.0, -39.7))
	stuff.pipes(Vector3(55.6, 14.0, -55.0), Vector3(55.6, 14.0, -40.0))
	_on(4)                                                      # D, glass; Incisor's board stands on it
	stuff.water_tower(Vector3(-48.0, 18.0, 4.0), 3.0, 3.0)
	stuff.mast(Vector3(-35.0, 18.0, 1.0), 8.0)
	stuff.shelter(Vector3(-54.0, 18.0, 19.0), 6.5, 5.0, 0.0, 1)
	stuff.unit(u, Vector3(-52.0, 18.0, 3.0))
	stuff.unit(low, Vector3(-40.0, 18.0, 2.0))
	stuff.skylight(Vector3(-42.2, 18.0, 1.6))
	stuff.vent(Vector3(-33.4, 18.0, 8.4))
	stuff.pipes(Vector3(-57.8, 18.0, -2.0), Vector3(-57.8, 18.0, 13.0))
	_on(5)                                                      # E, the store, and the workshop on it
	stuff.mast(Vector3(16.0, 18.0, 14.0), 7.0)
	stuff.vent(Vector3(5.4, 18.0, 11.2))
	stuff.unit(low, Vector3(7.5, 14.0, 2.2))
	stuff.awnings()
	stuff.pipes(Vector3(-3.6, 14.0, 8.0), Vector3(-3.6, 14.0, 18.6))
	_on(6)                                                      # F, the loft
	stuff.unit(u, Vector3(39.0, 11.0, 39.0))
	stuff.unit(low, Vector3(54.6, 11.0, 46.0))
	stuff.vent(Vector3(52.0, 11.0, 50.3))
	stuff.skylight(Vector3(38.6, 11.0, 53.4))
	stuff.pipes(Vector3(55.8, 11.0, 48.0), Vector3(55.8, 11.0, 56.0))
	stuff.shelter(Vector3(50.5, 11.0, 38.0), 6.5, 5.0, PI, 1)
	_on(7)                                                      # G, the tenement you come in on
	stuff.shelter(Vector3(-38.0, 11.0, 60.0), 6.5, 5.0, PI, 1)
	stuff.unit(u, Vector3(-36.5, 11.0, 45.5))
	stuff.unit(low, Vector3(-24.0, 11.0, 56.0))
	stuff.vent(Vector3(-22.7, 11.0, 57.7))
	stuff.skylight(Vector3(-41.6, 11.0, 51.5))
	stuff.pipes(Vector3(-18.6, 11.0, 53.6), Vector3(-18.6, 11.0, 63.6))
	stuff.chimney(Vector3(-42.3, 11.0, 42.2), PI * 0.5, 4)
	stuff.chimney(Vector3(-25.0, 11.0, 64.3), 0.0, 5)
	_on(8)                                                      # H, glazed brick
	stuff.hut(Vector3(1.5, 11.0, 52.0), 5.5, 5.0, 3.0, 4.0, Color(0.66, 0.65, 0.60), Color(0.16, 0.22, 0.30))
	stuff.shelter(Vector3(9.0, 11.0, 54.0), 6.0, 4.5, 0.0, 0)
	stuff.unit(u, Vector3(0.0, 11.0, 43.0))
	stuff.skylight(Vector3(6.0, 11.0, 43.2))
	stuff.vent(Vector3(13.6, 11.0, 42.6))
	stuff.pipes(Vector3(13.9, 11.0, 51.0), Vector3(13.9, 11.0, 57.2))
	_on(9)                                                      # I, the honeycomb; Select Halls' along its west edge
	stuff.water_tower(Vector3(53.0, 16.0, 6.0), 3.0, 3.0)
	stuff.shelter(Vector3(46.4, 16.0, -4.0), 7.0, 5.0, 0.0, 0)
	stuff.unit(u, Vector3(43.8, 16.0, -10.0))
	stuff.unit(low, Vector3(50.6, 16.0, -9.4))
	stuff.skylight(Vector3(47.5, 16.0, 7.0))
	stuff.vent(Vector3(56.4, 16.0, -3.0))
	stuff.pipes(Vector3(56.9, 16.0, -11.0), Vector3(56.9, 16.0, -4.4))
	_on(10)                                                     # J, between its party walls
	stuff.unit(u, Vector3(-50.0, 16.0, -20.0))
	stuff.unit(low, Vector3(-52.0, 16.0, -14.0))
	stuff.unit(low, Vector3(-38.0, 16.0, -20.8))
	stuff.skylight(Vector3(-42.0, 16.0, -13.6))
	stuff.vent(Vector3(-40.0, 16.0, -14.4))
	stuff.chimney(Vector3(-54.3, 16.0, -18.0), PI * 0.5, 4)
	stuff.chimney(Vector3(-38.0, 16.0, -11.7), 0.0, 3)
	_on(11)                                                     # K, green tile
	stuff.unit(u, Vector3(-19.6, 12.5, 27.4))
	stuff.unit(Vector3(1.8, 1.1, 1.8), Vector3(-13.5, 12.5, 33.0))
	stuff.skylight(Vector3(-15.4, 12.5, 26.8))
	stuff.pipes(Vector3(-11.9, 12.5, 25.6), Vector3(-11.9, 12.5, 30.0))
	_on(12)                                                     # L, the flatiron; Jubilee's over its prow
	stuff.shelter(on_wedge(4.4, -2.6), 6.0, 4.6, 0.24435, 0)
	stuff.unit(u, on_wedge(3.0, 4.6), 0.24435)
	stuff.unit(low, on_wedge(15.2, -1.7), 0.24435)
	stuff.vent(on_wedge(20.6, -0.6))
	_on(13)                                                     # M, the round one: a landing pad
	stuff.pad(on_drum(0.0, 0.0), 5.6)
	stuff.shelter(on_drum(78.0, 7.7), 5.0, 3.8, deg_to_rad(78.0 + 180.0), 1)
	for deg: float in [12.0, 128.0, 190.0]:
		stuff.unit(Vector3(2.4, 1.1, 1.2), on_drum(deg, 9.0), deg_to_rad(deg))
	stuff.mast(on_drum(158.0, 9.3), 5.0)

# From roof to roof. The bridges the storm breaks are pieces of their own on the
# plain block (`live`), built broken on the typhoon's.
func _way(c: Vector3, len: float, along_x: bool, fate: String, lap := Vector2.ONE) -> void:
	if gale and fate == "washed":
		stuff.washed(c, len, along_x)
	elif live:
		bridges.append({"piece": piece(stuff.bridge.bind(c, len, along_x, false, 0.0, lap)), "at": c, "len": len, "x": along_x, "fate": fate, "lap": lap})
	else:
		stuff.bridge(c, len, along_x, gale, gap_at(c, len), lap)

# Where along a torn bridge its rail's gap is, from its middle.
static func gap_at(c: Vector3, len: float) -> float:
	return lerpf(-len * 0.5 + 4.5, len * 0.5 - 4.5, ty_hash(c))

func _ways() -> void:
	kit.place = 0
	_way(Vector3(-21.5, 14.0, -45.0), 19.0, true, "washed")                          # A to B
	_way(Vector3(23.0, 14.0, -45.0), 22.0, true, "washed")                           # B to C
	_way(Vector3(-15.0, 18.0, 14.0), 32.0, true, "washed", Vector2(0.0, 2.0))        # D to E's upper storey
	_way(Vector3(10.0, 14.0, -21.0), 24.0, false, "torn")                            # B to E
	_way(Vector3(-11.0, 11.0, 50.0), 14.0, true, "washed")                           # G to H
	_way(Vector3(24.0, 11.0, 48.0), 20.0, true, "torn")                              # H to F
	_way(Vector3(10.0, 11.0, 32.5), 13.0, false, "torn", Vector2(0.0, 1.0))          # H toward E
	stuff.steps(Vector3(10.0, 14.0, 1.8), 1.0, 9, 18.0)
	stuff.steps(Vector3(10.0, 11.0, 25.5), -1.0, 7, 14.0)
	stuff.props(Vector3(10.0, 11.0, 25.9), Vector3(10.0, 5.6, 20.4))
	stuff.ramp(Vector3(24.6, 14.0, 5.0), Vector3(36.4, 16.0, 5.0))                   # E to I
	stuff.ramp(Vector3(54.0, 14.0, -33.4), Vector3(54.0, 16.0, -11.6))               # C to I
	stuff.ramp(Vector3(42.0, 16.0, 11.6), Vector3(42.0, 11.0, 33.4))                 # I to F, down
	stuff.ramp(Vector3(-45.0, 14.0, -30.4), Vector3(-45.0, 16.0, -22.6))             # A to J
	stuff.ramp(Vector3(-49.0, 16.0, -11.4), Vector3(-49.0, 18.0, -3.6))              # J to D
	stuff.ramp(Vector3(-20.0, 11.0, 39.4), Vector3(-20.0, 12.5, 34.6))               # G to K
	stuff.ramp(Vector3(-11.4, 12.5, 32.0), Vector3(-4.6, 11.0, 40.5))                # K to H
	stuff.ramp(Vector3(-22.6, 12.5, 27.0), Vector3(-31.4, 18.0, 20.0))               # K to D
	# the flatiron's, and the round tower's (2026-12-28)
	stuff.ramp(Vector3(-16.4, 17.0, -24.4), Vector3(-11.6, 14.0, -32.0), 2.6, Vector2(0.99, 0.63))
	stuff.ramp(Vector3(-14.0, 17.0, -5.4), Vector3(-5.0, 14.0, -5.4), 2.6, Vector2(0.04, 0.0))
	stuff.ramp(Vector3(-27.9, 17.0, -18.4), Vector3(-35.0, 16.0, -17.5), 2.6, Vector2(0.34, 0.13))
	stuff.ramp(Vector3(58.0, 16.0, 8.0), Vector3(66.1, 13.5, 15.1), 2.6, Vector2(0.88, 0.06))
	stuff.ramp(Vector3(57.0, 11.0, 38.0), Vector3(66.36, 13.5, 29.19), 2.6, Vector2(0.94, 0.06))
	_rails()
	# the loft's water tower
	var foot := Vector3(48.0, 11.0, 50.0)
	kit.place = 6 * 4 + 1
	if gale:
		stuff.fallen_tower(foot)
	elif live:
		tower = piece(stuff.water_tower.bind(foot, 3.0, 2.8), Vector3(46.7, 11.0, 50.0))      # (turned about its west legs' feet)
	else:
		stuff.water_tower(foot, 3.0, 2.8)

# Parapets as high as your chest where men crowding a way off the roof went over
# the edge beside it.
func _rails() -> void:
	var stone := Color(0.63, 0.585, 0.52)
	kit.place = 5 * 4 + 1
	for e: Array in [[Vector3(13.5, 1.1, 0.3), Vector3(1.75, 14.55, 19.85)], [Vector3(13.5, 1.1, 0.3), Vector3(18.25, 14.55, 19.85)],
			[Vector3(13.5, 1.1, 0.3), Vector3(1.75, 14.55, -9.85)], [Vector3(13.5, 1.1, 0.3), Vector3(18.25, 14.55, -9.85)],
			[Vector3(0.3, 1.1, 13.5), Vector3(24.85, 14.55, -3.25)], [Vector3(0.3, 1.1, 13.5), Vector3(24.85, 14.55, 13.25)],
			[Vector3(0.3, 1.1, 3.2), Vector3(-4.85, 14.55, -8.4)], [Vector3(0.3, 1.1, 24.0), Vector3(-4.85, 14.55, 8.0)]]:      # (the gap: the way over from L)
		stuff.rail(e[0], e[1], 1.0, stone, stone * 1.05)
	var brick := Color(0.40, 0.205, 0.155)
	kit.place = 6 * 4 + 1
	for z: float in [44.6, 51.4]:                                # F, either side of H's bridge
		stuff.rail(Vector3(0.3, 1.1, 4.0), Vector3(33.15, 11.55, z), 0.0, brick, Color(0.52, 0.50, 0.46))
	kit.place = 8 * 4 + 1
	for z: float in [46.6, 53.4]:                                # H, either side of G's
		stuff.rail(Vector3(0.3, 1.1, 4.0), Vector3(-4.85, 11.55, z), 4.0, Color(0.70, 0.69, 0.64), Color(0.42, 0.45, 0.48))
	kit.place = 11 * 4 + 1
	var green := Color(0.13, 0.27, 0.22)                         # K, round its corner to the ramps
	stuff.rail(Vector3(1.6, 1.1, 0.3), Vector3(-22.2, 13.05, 34.85), 4.0, green, Color(0.50, 0.48, 0.43))
	stuff.rail(Vector3(7.6, 1.1, 0.3), Vector3(-14.8, 13.05, 34.85), 4.0, green, Color(0.50, 0.48, 0.43))
	stuff.rail(Vector3(0.3, 1.1, 5.0), Vector3(-22.85, 13.05, 32.2), 4.0, green, Color(0.50, 0.48, 0.43))
	kit.place = 4 * 4 + 1
	for z: float in [16.4, 23.4]:                                # D, either side of K's ramp
		stuff.rail(Vector3(0.3, 1.1, 2.6), Vector3(-31.15, 18.55, z), 2.0, Color(0.50, 0.50, 0.49), Color(0.42, 0.44, 0.46))
	if gale:                                                     # B, whose only bridge left is E's
		kit.place = 2 * 4 + 1
		stuff.rail(Vector3(11.5, 1.1, 0.3), Vector3(2.8, 14.55, -32.15), 1.0, Color(0.64, 0.61, 0.55), Color(0.60, 0.57, 0.51))
		stuff.rail(Vector3(1.4, 1.1, 0.3), Vector3(12.15, 14.55, -32.15), 1.0, Color(0.64, 0.61, 0.55), Color(0.60, 0.57, 0.51))
