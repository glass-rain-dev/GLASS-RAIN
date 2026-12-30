extends RefCounted
# ---------------------------------------------------------------------------
# The Stronghold: what stands where, and the making of it. main.gd (LEVEL 0)
# has it built and stands the garrison. An old Lavonese fortress on its hill,
# seven hundred years of weather on it and a ruin long before today; and the
# Redoubt's, since a few hours ago, who have broken its gate in, driven up to it
# and are making a base of it as fast as they can unload. fort_walls.gd builds
# the castle, fort_base.gd what the Redoubt has brought, fort_land.gd the hill,
# the wood and the mountains, fort_storm.gd what the typhoon does to all of it.
#
# x is east, z south; the castle's own ground is at 0. Its rings are square
# about the origin; what is played is the strip south of the great wall across
# it at z 40 (the shear wall), down over the ditch and the glacis to the
# Redoubt's lorry park on the spur, where you come in.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Kit = preload("res://scripts/fort_kit.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const Walls = preload("res://scripts/fort_walls.gd")
const Land = preload("res://scripts/fort_land.gd")
const Base = preload("res://scripts/fort_base.gd")
const Storm = preload("res://scripts/fort_storm.gd")
const RAIN := [0.0, 0.35, 0.6, 0.8, 1.0]      # how wet it all is, by the storm's state

var main: Node3D
var nav: Node3D
var kit: Kit
var fk: RefCounted                 # main's FortKit, for what is solid and on the navmesh
var gale := false
var walls: Walls
var ground: Land
var camp: Base
var wind: Storm                     # (the typhoon's only)
var lit: Array[ShaderMaterial] = []     # everything told of the rain
var _mats := {}

func _init(owner: Node3D, region: Node3D, fort: RefCounted, typhoon: bool) -> void:
	main = owner
	nav = region
	fk = fort
	gale = typhoon
	_mats[Kit.STONE] = _shaded("res://scripts/fort_stone.gdshader")
	_mats[Kit.STEEL] = _shaded("res://scripts/causeway_steel.gdshader")
	_mats[Kit.MASON] = _shaded("res://scripts/roof_solid.gdshader")
	_mats[Kit.CLOTH] = _shaded("res://scripts/fort_cloth.gdshader")
	if gale:
		(_mats[Kit.CLOTH] as ShaderMaterial).set_shader_parameter("gale", 1.0)
	kit = Kit.new()
	kit.mats = _mats
	walls = Walls.new(self)
	ground = Land.new(self)
	camp = Base.new(self)
	if gale:
		wind = Storm.new(self)

static func dice(key: int, s: float) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, roundi(s * 8.0)])
	return rng

# The same number for the same place every time, 0 to 1 (main.gd _ty_hash).
static func ty_hash(p: Vector3) -> float:
	var v := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1030, 1.0), fposmod(p.z * 0.0973, 1.0))
	v += Vector3.ONE * v.dot(Vector3(v.y, v.z, v.x) + Vector3.ONE * 33.33)
	return fposmod((v.x + v.y) * v.z, 1.0)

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

func rained(state: int) -> void:
	for m in lit:
		m.set_shader_parameter("rain", RAIN[clampi(state, 0, 4)])

func land() -> void:
	ground.build()

func base() -> void:
	camp.build()

func storm() -> void:
	wind.build()

# A lamp's light: `reach` metres of it, no shadow (HIGH gives the bright ones one).
func lamp(at: Vector3, col: Color, reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	Build.props(l, {position = at, light_color = col, omni_range = reach, light_energy = energy, omni_attenuation = 1.3, light_specular = 0.35, light_volumetric_fog_energy = 0.6,
		distance_fade_enabled = true, distance_fade_begin = 70.0, distance_fade_length = 25.0})
	main.add_child(l)
	return l

# A floodlight's: a cone `wide` degrees either side of the line to `to`; `air` how plainly it shows in the mist.
func spot(at: Vector3, to: Vector3, col: Color, reach: float, energy: float, wide: float, air_ := 1.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	Build.props(l, {light_color = col, spot_range = reach, light_energy = energy, spot_angle = wide, spot_angle_attenuation = 0.8, spot_attenuation = 0.9,
		light_specular = 0.3, light_volumetric_fog_energy = air_})
	l.transform = Transform3D(Basis.looking_at((to - at).normalized(), Vector3.UP), at)
	main.add_child(l)
	return l

func done() -> void:
	ground.painted()
	kit.commit(main)

# (It and what it made hold one another: let go of, or they are never freed.)
func let_go() -> void:
	if walls != null:
		walls.let_go()
	walls = null
	if camp != null:
		camp.let_go()
	camp = null
	if wind != null:
		wind.let_go()
	wind = null
	if ground != null:
		ground.let_go()
	ground = null
	kit = null
	fk = null

# First light: the sun just clear of the mountains, low along the walls out of
# the south-east, everything it does not reach still blue.
func air() -> Environment:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-15.0), deg_to_rad(52.0), 0.0), light_color = Color(1.14, 0.83, 0.43),      # (as the sky's: 1.0 0.83 0.62 once it is greyed)
		light_energy = 1.9, light_specular = 0.35, light_angular_distance = 0.7, shadow_enabled = true, directional_shadow_max_distance = 230.0,
		light_volumetric_fog_energy = 1.4,
	})
	sun.set_meta("dappled", true)
	main.add_child(sun)
	var over := DirectionalLight3D.new()
	Build.props(over, {rotation = Vector3(deg_to_rad(-72.0), deg_to_rad(-120.0), 0.0), light_color = Color(0.72, 0.79, 0.92), light_energy = 0.36, light_specular = 0.0, shadow_enabled = false})
	main.add_child(over)
	var sky := Sky.new()
	var look := ShaderMaterial.new()
	look.shader = load("res://scripts/fort_sky.gdshader")
	# (weather.gd greys all of these, on the run's quietest day too, by six parts
	# in ten: they are set as far past what is wanted as brings them back to it.
	# Zenith 0.30 0.40 0.55, horizon 0.66 0.69 0.73, glow 1.0 0.78 0.55, the
	# cloud 1.0 0.80 0.64 where it is lit and 0.36 0.40 0.49 where not, half of
	# the sky under it. They must be set, or it cannot read them.)
	for u: Array in [["zenith", Color(0.30, 0.505, 0.835)], ["horizon", Color(0.96, 1.005, 1.06)], ["glow", Color(1.75, 1.17, 0.55)],
			["cloud_lit", Color(1.72, 1.19, 0.745)], ["cloud_dark", Color(0.60, 0.685, 0.865)], ["coverage", -0.19], ["sun_amt", 1.0]]:
		look.set_shader_parameter(u[0], u[1])
	sky.sky_material = look
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.56, 0.62, 0.72), ambient_light_energy = 0.92, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.6, ssao_enabled = true, ssao_radius = 1.6, ssao_intensity = 1.7,
		glow_enabled = true, glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.45, glow_bloom = 0.04, glow_hdr_threshold = 1.1,
		fog_enabled = true, fog_light_color = Color(0.50, 0.56, 0.64), fog_density = 0.0016, fog_sky_affect = 0.0, fog_height = -14.0, fog_height_density = 0.06,
		fog_aerial_perspective = 0.4, fog_sun_scatter = 0.25,
		volumetric_fog_enabled = true, volumetric_fog_density = 0.004, volumetric_fog_albedo = Color(0.80, 0.82, 0.88), volumetric_fog_length = 120.0,
		volumetric_fog_ambient_inject = 0.35, volumetric_fog_sky_affect = 0.35, volumetric_fog_anisotropy = 0.55,
		adjustment_enabled = true, adjustment_saturation = 1.0, adjustment_contrast = 1.04,
	})
	if gale:
		# (weather.gd takes a typhoon's sky to near black and leaves its lit haze
		# in front of everything but the sky: the mountains stood out white
		# against it)
		Build.props(env, {background_energy_multiplier = 3.0, ambient_light_energy = 1.5, volumetric_fog_sky_affect = 1.0, tonemap_exposure = 1.75})
	return env

# ---- the castle ----

const OUTER := 92.0                # the outer ring: where its middle runs, how thick, how high
const OUTER_T := 4.0
const OUTER_H := 20.0
const MIDDLE := 68.0
const MIDDLE_T := 3.0
const MIDDLE_H := 15.0
const SHEAR := 41.5                # the great wall's face
const SHEAR_H := 24.0

func castle() -> void:
	_outer()
	_middle()
	_shear()
	_gatehouse()
	_corners()
	_stairs()
	_keep()

func _outer() -> void:
	var w := walls
	kit.cell(Vector3(0.0, 0.0, 94.0))
	# its south wall, in three: the gate's, and either side of it
	var ways: Array = [[0.0, 4.0, 3.4, 2.6]]
	w.curtain(Vector3.BACK, OUTER, OUTER_T, OUTER_H, -20.0, 20.0, ways, {
		"foot": [Vector2(-20.0, -7.0), Vector2(7.0, 20.0)], "head": [Vector2(-20.0, -14.6), Vector2(14.6, 20.0)],
		"inside": [Walls.slit(17.6, 9.0), Walls.slit(-17.6, 9.0)],
	})
	for sd: float in [-1.0, 1.0]:
		var a := 20.0 if sd > 0.0 else -88.0
		var b := 88.0 if sd > 0.0 else -20.0
		kit.cell(Vector3(sd * 56.0, 0.0, 94.0))
		var holes: Array = []
		var inside: Array = []
		for u: float in [48.0, 54.6, 69.4, 76.0]:
			holes.append(Walls.slit(u * sd, 10.2))
		for u: float in [22.4, 41.8]:
			inside.append(Walls.slit(-u * sd, 9.0))
		for u: float in [47.4, 53.4]:
			inside.append([Walls.BLIND, -u * sd, 1.7, 12.6 if u > 50.0 else 9.0, 14.4 if u > 50.0 else 11.4, 1.7, 0.14])
		var scars: Array = w.weather(5, minf(a, b), maxf(a, b), 7.6, 17.0, 1.2)
		if sd > 0.0:
			scars.append_array([[29.6, 13.6, 2.9, 2.2, 0.34, 1.0], [72.6, 8.8, 2.3, 1.7, 0.3, 1.0], [45.4, 14.8, 1.6, 1.1, 0.26, 1.0]])
		else:
			scars.append_array([[-46.0, 11.6, 3.4, 2.4, 0.36, 1.0], [-73.4, 14.6, 1.9, 1.3, 0.28, 1.0], [-22.4, 12.2, 1.5, 1.2, 0.26, 1.0]])
		w.curtain(Vector3.BACK, OUTER, OUTER_T, OUTER_H, a, b, [[sd * 32.0, 4.0, 4.0, 4.0]], {
			"foot": [Vector2(minf(sd * 20.0, sd * 24.0), maxf(sd * 20.0, sd * 24.0)), Vector2(minf(sd * 40.0, sd * 86.0), maxf(sd * 40.0, sd * 86.0))],
			"strips": [sd * 41.0, sd * 51.3, sd * 72.7, sd * 81.0], "holes": holes, "inside": inside, "scars": scars,
			"worn": w.weather(6, -maxf(a, b), -minf(a, b), 1.0, 17.0, 0.9),
			"gone": [Vector2(-38.0, -33.4)] if sd < 0.0 else [Vector2(74.6, 78.0)],
			"head": [Vector2(20.0, 57.6), Vector2(66.4, 86.0)] if sd > 0.0 else [Vector2(-86.0, -66.4), Vector2(-57.6, -20.0)],
			"tint": Walls.WARM if sd > 0.0 else Color.WHITE,
		})
		bulwark(Vector3(sd * 62.0, 0.0, 94.0), 0.0)
	# its east and west walls: played as far north as the great wall, seen all the way
	for sd: float in [-1.0, 1.0]:
		var n := Vector3(sd, 0.0, 0.0)
		for run: Vector2 in [Vector2(38.0, 88.0), Vector2(-88.0, 38.0)]:
			var near := run.x > 0.0
			kit.cell(Vector3(sd * 94.0, 0.0, 62.0 if near else -10.0))
			var a := -run.y * sd if sd > 0.0 else run.x
			var b := -run.x * sd if sd > 0.0 else run.y
			var m := func(z: float) -> float: return -z * sd if sd > 0.0 else z
			var opt := {
				"foot": [Vector2(a, b)], "strips": [m.call(48.0), m.call(74.0)] if near else [m.call(26.0), m.call(2.0), m.call(-22.0), m.call(-46.0), m.call(-70.0)],
				"scars": w.weather(7, a, b, 7.6, 17.0, 1.0 if near else 0.5), "tint": Walls.COOL,
			}
			if near:
				opt["holes"] = [Walls.slit(m.call(54.0), 10.2), Walls.slit(m.call(69.0), 10.2)]
				opt["head"] = [Vector2(minf(m.call(38.0), m.call(57.6)), maxf(m.call(38.0), m.call(57.6))), Vector2(minf(m.call(66.4), m.call(86.0)), maxf(m.call(66.4), m.call(86.0)))]
				opt["worn"] = w.weather(8, -b, -a, 9.0, 17.0)
			w.curtain(n, OUTER, OUTER_T, OUTER_H, a, b, [], opt)
		kit.cell(Vector3(sd * 94.0, 0.0, 62.0))
		bulwark(Vector3(sd * 94.0, 0.0, 62.0), sd * 90.0)
	kit.cell(Vector3(0.0, 0.0, -94.0))
	w.curtain(Vector3.FORWARD, OUTER, OUTER_T, OUTER_H, -88.0, 88.0, [], {"foot": [Vector2(-86.0, 86.0)], "strips": [-60.0, -30.0, 0.0, 30.0, 60.0], "scars": w.weather(9, -86.0, 86.0, 7.6, 17.0, 0.4)})

# A half round standing out of the outer wall, its head level with the walk:
# `deg` which way it faces, round from the south by the east.
func bulwark(c: Vector3, deg: float) -> void:
	var w := walls
	var r := 4.4
	var s := Kit.drum(c, r, OUTER_H)
	var mid := deg_to_rad(deg) * r
	var h := PI * 0.5 * r
	w.tint = Color(0.97, 0.96, 0.95)
	var cuts: Array = [Walls.slit(mid, 9.4), Walls.slit(mid - r * 0.85, 11.4), Walls.slit(mid + r * 0.85, 11.4)]
	var rng := dice(51, c.x + c.z)
	w.front(s, mid - h, mid + h, 0.0, OUTER_H, cuts, [[mid + rng.randf_range(-3.0, 3.0), 14.6, 1.6, 1.2, 0.24, 0.0], [mid + rng.randf_range(-4.0, 4.0), 8.6, 1.2, 0.8, 0.2, 0.0]])
	for e: Array in cuts:
		w.dress(s, e)
	w.batter(s, mid - h, mid + h, Walls.FOOT, 4.4, -0.4)
	w.string(s, mid - h, mid + h, 13.4)
	w.parapet(s, mid - h, mid + h, OUTER_H, [], 0.2)
	kit.use(Kit.FLAGS, w.tint)
	var plan := PackedVector2Array()
	for i in 17:
		var a := deg_to_rad(deg - 90.0) + PI * float(i) / 16.0
		plan.append(Vector2(c.x + sin(a) * (r + 0.1), c.z + cos(a) * (r + 0.1)))
	kit.lid(Kit.STONE, plan, OUTER_H)
	fk.collide_cyl(r, OUTER_H + 0.6, Transform3D(Basis.IDENTITY, c + Vector3(0.0, (OUTER_H - 0.6) * 0.5, 0.0)))
	# (the slope of its foot, solid)
	for i in 6:
		var pts := PackedVector3Array()
		for u: float in [mid - h + h * 2.0 * float(i) / 6.0, mid - h + h * 2.0 * float(i + 1) / 6.0]:
			pts.append_array([s.at(u, -0.4, 4.4), s.at(u, Walls.FOOT, 0.1), s.at(u, -0.4, -1.0), s.at(u, Walls.FOOT, -1.0)])
		fk.collide_hull(pts)

func _middle() -> void:
	var w := walls
	var sand := Color(0.98, 0.94, 0.90)
	kit.cell(Vector3(0.0, 0.0, 69.0))
	w.curtain(Vector3.BACK, MIDDLE, MIDDLE_T, MIDDLE_H, -8.0, 8.0, [[0.0, 4.0, 3.2, 2.4]], {"foot": [], "strips": [-6.4, 6.4], "holes": [Walls.window(-1.9, 8.6), Walls.window(1.9, 8.6)], "tint": sand, "ruin": 0.1})
	for sd: float in [-1.0, 1.0]:
		var a := 8.0 if sd > 0.0 else -66.0
		var b := 66.0 if sd > 0.0 else -8.0
		kit.cell(Vector3(sd * 37.0, 0.0, 69.0))
		var holes: Array = []
		for u: float in [10.6, 16.4, 42.0, 48.6, 58.0]:
			holes.append(Walls.slit(u * sd, 9.0))
		var inside: Array = []
		for u: float in [12.0, 17.6]:
			inside.append([Walls.BLIND, -u * sd, 2.1, 0.0, 4.2, 2.1, 0.16])
		if sd < 0.0:
			for u: float in [41.0, 47.4, 57.4]:
				inside.append([Walls.BLIND, u, 2.2, 0.0, 4.4, 2.2, 0.16])
		var opt := {
			"foot": [Vector2(minf(sd * 7.0, sd * 20.0), maxf(sd * 7.0, sd * 20.0)), Vector2(minf(sd * 36.0, sd * 64.0), maxf(sd * 36.0, sd * 64.0))],
			"foot_h": 5.4, "foot_out": 3.9, "strips": [sd * 13.4, sd * 39.0, sd * 53.0], "holes": holes, "inside": inside,
			"scars": w.weather(11, a, b, 6.2, 12.4, 1.1), "worn": w.weather(15, -b, -a, 1.2, 12.5, 0.9),
			"gone": [Vector2(-48.4, -42.6)] if sd < 0.0 else [Vector2(43.6, 47.4)], "tint": sand,
		}
		var ways: Array = [[sd * 23.6, 3.6, 3.4, 3.6], [sd * 32.4, 3.6, 3.4, 3.6]]
		if gale and sd < 0.0:
			# (the typhoon has it down between these two)
			var g := Storm.GAP
			var clear := func(e: Array, m: float) -> bool: return float(e[1]) * m + float(e[2]) < g.x - 0.4 or float(e[1]) * m - float(e[2]) > g.y + 0.4
			opt["holes"] = holes.filter(clear.bind(1.0))
			opt["inside"] = inside.filter(clear.bind(-1.0))
			opt["strips"] = [-13.4, -39.0]
			var east := opt.duplicate()
			east["foot"] = [Vector2(-20.0, -7.0), Vector2(-51.5, -36.0)]
			east["gone"] = [Vector2(g.y - 0.1, -42.6)]
			w.curtain(Vector3.BACK, MIDDLE, MIDDLE_T, MIDDLE_H, g.y, b, ways, east)
			var west := opt.duplicate()
			west["foot"] = [Vector2(-64.0, -56.5)]
			west["strips"] = []
			west["gone"] = [Vector2(-62.6, g.x + 0.1)]
			w.curtain(Vector3.BACK, MIDDLE, MIDDLE_T, MIDDLE_H, a, g.x, [], west)
			kit.cell(Vector3(-54.0, 0.0, 68.0))
			wind.breach(Kit.side(Vector3.BACK, Vector3(0.0, 0.0, MIDDLE + MIDDLE_T * 0.5), MIDDLE_H), MIDDLE_T, sand)
			continue
		w.curtain(Vector3.BACK, MIDDLE, MIDDLE_T, MIDDLE_H, a, b, ways, opt)
	for sd: float in [-1.0, 1.0]:
		kit.cell(Vector3(sd * 69.0, 0.0, 54.0))
		var a := -66.0 if sd > 0.0 else 38.0
		var b := -38.0 if sd > 0.0 else 66.0
		w.curtain(Vector3(sd, 0.0, 0.0), MIDDLE, MIDDLE_T, MIDDLE_H, a, b, [], {"foot": [Vector2(a, b)], "foot_h": 5.4, "foot_out": 3.9, "scars": w.weather(12, a, b, 6.2, 12.4), "worn": w.weather(13, -b, -a, 7.0, 12.0), "tint": Walls.COOL})

# The great wall across the ward: the palace's own front once, its door shut
# these three hundred years; its towers and the keep stand up behind it.
func _shear() -> void:
	var w := walls
	var s := Kit.side(Vector3.BACK, Vector3(0.0, 0.0, SHEAR), SHEAR_H)
	fk.collide_box(Vector3(200.0, SHEAR_H + 0.6, 3.0), Transform3D(Basis.IDENTITY, Vector3(0.0, (SHEAR_H - 0.6) * 0.5, SHEAR - 1.5)))
	w.tint = Color(1.03, 0.98, 0.91)
	var cuts: Array = [[Walls.WAY, 0.0, 3.6, 0.0, 4.6, 3.6, 1.5]]
	for x: float in [6.6, 13.2, 19.8, 26.4]:
		for sd: float in [-1.0, 1.0]:
			cuts.append([Walls.BLIND, sd * x, 2.2, 0.0, 4.6, 2.2, 0.2])
			w.twin(s, sd * x, 12.6, cuts)
			cuts.append(Walls.window(sd * x, 18.6, 0.4, 1.1))
	w.twin(s, 0.0, 12.6, cuts, 0.6, 2.0)
	for x: float in [55.0, 61.0, 74.0, 80.0, 86.0]:
		for sd: float in [-1.0, 1.0]:
			cuts.append(Walls.slit(sd * x, 9.6))
	for run: Vector2 in [Vector2(-98.5, -66.0), Vector2(-66.0, -30.0), Vector2(-30.0, 30.0), Vector2(30.0, 66.0), Vector2(66.0, 98.5)]:
		kit.cell(Vector3((run.x + run.y) * 0.5, 0.0, 41.0))
		w.front(s, run.x, run.y, 0.0, SHEAR_H, cuts, w.weather(21, run.x, run.y, 8.6, 21.0, 0.8))
		w.string(s, run.x, run.y, 11.6)
		w.string(s, run.x, run.y, 17.6)
		w.parapet(s, run.x, run.y, SHEAR_H, [Vector2(-22.0, -17.4), Vector2(83.0, 88.0)], 0.4)
		w.walk(s, run.x, run.y, SHEAR_H, 3.1)
	kit.cell(Vector3(0.0, 0.0, 41.0))
	for c: Array in cuts:
		w.dress(s, c)
	for x: float in [3.3, 9.9, 16.5, 23.1, 29.4, 52.0, 58.0, 64.0, 71.0, 77.0, 83.0]:
		for sd: float in [-1.0, 1.0]:
			if x > 4.0:
				w.pilaster(s, sd * x, 0.0, SHEAR_H - 2.9, 1.2, 0.42)
	# the palace's door: oak on iron straps, a tree's trunk across it, never opened now
	var d := s.frame(0.0, 0.0, -1.45)
	kit.of(10.0, 0.3)
	kit.col = Color(0.23, 0.19, 0.15, 0.8)
	kit.box(Kit.MASON, Vector3(7.4, 8.4, 0.12), d.translated_local(Vector3(0.0, 4.1, 0.0)), 0.0)
	kit.of(2.0, 0.5)
	kit.col = Color(0.35, 0.35, 0.35, 0.8)
	for y: float in [0.9, 2.7, 4.5, 6.2]:
		kit.box(Kit.STEEL, Vector3(7.2, 0.2, 0.05), d.translated_local(Vector3(0.0, y, 0.08)), 0.0)
	for x: float in [-3.4, -1.8, 0.0, 1.8, 3.4]:
		for y: float in [0.9, 2.7, 4.5, 6.2]:
			kit.box(Kit.STEEL, Vector3(0.13, 0.13, 0.07), d.translated_local(Vector3(x, y, 0.11)), 0.03)
	kit.box(Kit.STEEL, Vector3(0.05, 8.2, 0.02), d.translated_local(Vector3(0.0, 4.1, 0.07)), 0.0)
	fk.collide_box(Vector3(8.0, 8.6, 0.6), Transform3D(Basis.IDENTITY, Vector3(0.0, 4.3, SHEAR - 0.35)))
	# where it meets the outer walls
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(sd * 96.0, 0.0, 40.0)
		kit.cell(c)
		w.tint = Walls.COOL
		for q: Kit.Front in w.block(c, Vector2(2.7, 2.7), 0.0, 27.0):
			w.parapet(q, -2.7 - Walls.JUT, 2.7 + Walls.JUT, 27.0, [], 0.3, false, true, false)
		kit.use(Kit.FLAGS)
		kit.lid(Kit.STONE, Kit.rect(c.x, c.z, 5.6, 5.6), 27.0)
		fk.collide_box(Vector3(5.4, 27.6, 5.4), Transform3D(Basis.IDENTITY, c + Vector3(0.0, 13.5, 0.0)))
	# its towers
	var faces: Array = []
	for deg: float in [-60.0, 0.0, 60.0]:
		faces.append(Walls.window(deg, 28.0))
		faces.append(Walls.window(deg + 30.0, 33.6))
	w.tower(Vector3(-24.0, 0.0, 35.5), 4.6, 20.0, 40.0, {"holes": faces, "bands": [31.6, 37.0], "top": "bare", "tint": Color(0.95, 0.95, 0.97)})
	w.tower(Vector3(24.0, 0.0, 35.5), 4.6, 20.0, 43.0, {"holes": faces, "bands": [31.6, 37.0], "top": "cone", "tint": Walls.WARM, "pitch": 2.5})
	w.tower(Vector3(-76.0, 0.0, 35.5), 4.6, 20.0, 38.0, {"holes": faces, "bands": [31.6], "top": "gone", "whole": 28.4, "lean": -30.0, "key": 9.0, "tint": Walls.COOL})
	w.tower(Vector3(76.0, 0.0, 35.5), 4.6, 20.0, 36.0, {"holes": faces, "bands": [31.6], "top": "cone", "tint": Color(0.98, 0.96, 0.94)})

func _gatehouse() -> void:
	var w := walls
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(sd * 10.0, 0.0, 93.0)
		var opt := {
			"foot": 5.0, "foot_out": 1.1, "bands": [13.6], "tint": Color(1.02, 0.99, 0.95),
			"holes": [Walls.slit(sd * 8.0, 8.6), Walls.slit(sd * 50.0, 8.6), Walls.window(sd * 22.0, 17.0), Walls.window(sd * 62.0, 17.0), Walls.window(sd * -20.0, 17.0), Walls.slit(sd * -38.0, 10.4), Walls.window(180.0, 13.0), Walls.window(sd * 140.0, 21.6)],
			"scars": [[sd * 22.0, 11.6, 1.6, 1.3, 0.26, 1.0], [sd * 78.0, 14.4, 1.2, 0.8, 0.2, 0.0], [sd * -14.0, 6.4, 1.0, 0.7, 0.18, 0.0]],
		}
		if sd < 0.0:
			opt.merge({"top": "gone", "whole": 19.2, "lean": 118.0, "key": 4.0})
		else:
			opt["top"] = "cone"
		w.tower(c, 5.2, 0.0, 27.0, opt)
	# between them, over the gate: a chamber carried on an arch, the slot behind it
	# that things were once dropped down
	w.tint = Color(1.04, 1.0, 0.95)
	kit.cell(Vector3(0.0, 0.0, 95.0))
	var s := Kit.side(Vector3.BACK, Vector3(0.0, 0.0, 96.4), 24.6)
	var arch := [Walls.WAY, 0.0, 4.4, 11.6, 11.6, 3.4, 2.4]
	var cuts: Array = [arch]
	w.twin(s, 0.0, 17.6, cuts, 0.5, 1.6)
	cuts.append(Walls.slit(-3.4, 17.6))
	cuts.append(Walls.slit(3.4, 17.6))
	w.front(s, -5.6, 5.6, 11.6, 24.6, cuts, [])
	for c: Array in cuts:
		w.dress(s, c)
	w.string(s, -5.4, 5.4, 16.4)
	w.parapet(s, -5.2, 5.2, 24.6, [], 0.16)
	var q := Kit.side(Vector3.FORWARD, Vector3(0.0, 0.0, 90.0), 24.6)
	var back: Array = [Walls.window(-2.2, 21.0), Walls.window(2.2, 21.0)]
	w.front(q, -5.6, 5.6, 20.0, 24.6, back)
	for c: Array in back:
		w.dress(q, c)
	w.string(q, -5.6, 5.6, 24.6)
	kit.use(Kit.FLAGS, w.tint)
	kit.lid(Kit.STONE, Kit.rect(0.0, 93.2, 11.2, 6.5), 24.6)
	fk.collide_box(Vector3(11.0, 9.6, 6.4), Transform3D(Basis.IDENTITY, Vector3(0.0, 19.8, 93.2)))

func _corners() -> void:
	var w := walls
	# the outer ring's: the south-west one shelled today, its point knocked off
	var hit := [[], [], [], [[3.4, 15.4, 3.6, 2.8, 0.4, 1.0], [-6.0, 9.6, 1.4, 1.0, 0.24, 0.0], [6.8, 21.4, 1.8, 1.2, 0.3, 1.0]]]
	for c: Vector2 in [Vector2(97.0, 97.0), Vector2(-97.0, 97.0), Vector2(97.0, -97.0), Vector2(-97.0, -97.0)]:
		var inward := (2 if c.x > 0.0 else 1) if c.y > 0.0 else (3 if c.x > 0.0 else 0)
		var out: Array = [0, 1, 2, 3]
		out.erase(inward)
		var holes: Array = []
		for i in 4:
			holes.append([Walls.slit(-5.0, 11.0), Walls.slit(5.0, 11.0), Walls.window(0.0, 18.4, 0.5, 1.5)] if c.y > 0.0 else [])
		var points := {0: ["cone", 5.2], 1: ["cone", 5.2], 3: ["cone", 5.2]} if c.y > 0.0 else {}
		if c.x < 0.0 and c.y > 0.0:
			points = {0: ["bare", 4.4], 3: ["cone", 5.2]}
		var worn: Array = []
		for i in 4:
			worn.append(w.weather(30 + i, -11.0, 11.0, 8.0, 22.0, 0.9) + (hit[(i + 0) % 4] if c.x < 0.0 and c.y > 0.0 else []))
		w.diamond(Vector3(c.x, 0.0, c.y), 12.0, -0.4, 26.0, out, points, {"holes": holes, "scars": worn, "bands": [16.6], "tint": Color(1.0, 0.97, 0.93) if c.x > 0.0 else Color(0.97, 0.97, 0.97)})
	for c: Vector2 in [Vector2(73.0, 73.0), Vector2(-73.0, 73.0)]:
		var out: Array = [0, 1, 3] if c.x > 0.0 else [0, 2, 3]
		var holes: Array = []
		for i in 4:
			holes.append([Walls.slit(-3.6, 9.0), Walls.slit(3.6, 9.0)])
		w.diamond(Vector3(c.x, 0.0, c.y), 8.6, -0.4, 20.0, out, {0: ["bare" if c.x > 0.0 else "cone", 4.4]}, {"holes": holes, "foot": 5.4, "foot_out": 0.3, "bands": [13.0], "tint": Walls.COOL})      # (hardly a slope to its foot: men go round its prow, under the stairs)
	# the oldest ring's, standing out of the great wall into the ward
	for sd: float in [-1.0, 1.0]:
		var holes: Array = [[Walls.slit(0.0, 7.4)], [Walls.slit(0.0, 7.4)], [], [Walls.slit(0.0, 7.4)]]
		w.diamond(Vector3(sd * 41.0, 0.0, 41.0), 7.0, -0.4, 15.6, [0, 3], {0: ["cone", 4.0]}, {"holes": holes, "foot": 3.6, "foot_out": 0.9, "bands": [10.4], "tint": Color(0.95, 0.93, 0.92)})
	# the ravelin, stood up out of the ditch before the gate
	var eyes: Array = []
	for i in 4:
		eyes.append([Walls.slit(-5.0, 4.4), Walls.slit(0.0, 4.4), Walls.slit(5.0, 4.4)])
	w.diamond(Vector3(0.0, 0.0, 113.0), 10.0, -3.2, 8.0, [0, 1, 2, 3], {0: ["bare", 3.6]}, {"holes": eyes, "foot": 2.6, "foot_out": 1.5, "ruin": 0.45, "tint": Color(1.0, 0.96, 0.92),
		"scars": [[[2.4, 5.4, 1.8, 1.2, 0.3, 1.0]], [], [], [[-4.6, 5.0, 1.3, 0.9, 0.24, 0.0]]]})

func _stairs() -> void:
	var w := walls
	w.tint = Color(0.96, 0.95, 0.93)
	# (the last bay of the long ones is the way past the corner bastion's prow,
	# which stands to within half a metre of them: nothing is ever put in it)
	var long := [12.4, 17.8, 23.2, 29.0]
	kit.cell(Vector3(62.0, 0.0, 88.0))
	w.flight(Kit.side(Vector3.FORWARD, Vector3(0.0, 0.0, 90.0), OUTER_H), -44.0, -1.0, OUTER_H, 35.2, long)
	kit.cell(Vector3(-62.0, 0.0, 88.0))
	w.flight(Kit.side(Vector3.FORWARD, Vector3(0.0, 0.0, 90.0), OUTER_H), 44.0, 1.0, OUTER_H, 35.2, long)
	kit.cell(Vector3(88.0, 0.0, 62.0))
	w.flight(Kit.side(Vector3.LEFT, Vector3(90.0, 0.0, 0.0), OUTER_H), 44.0, 1.0, OUTER_H, 35.2, long)
	kit.cell(Vector3(-88.0, 0.0, 62.0))
	w.flight(Kit.side(Vector3.RIGHT, Vector3(-90.0, 0.0, 0.0), OUTER_H), -44.0, -1.0, OUTER_H, 35.2, long)
	w.tint = Color(0.96, 0.92, 0.88)
	kit.cell(Vector3(50.0, 0.0, 65.0))
	w.flight(Kit.side(Vector3.FORWARD, Vector3(0.0, 0.0, 66.5), MIDDLE_H), -36.1, -1.0, MIDDLE_H, 26.4, [12.4, 17.8, 23.2], 0.0)
	kit.cell(Vector3(65.0, 0.0, 54.0))
	w.flight(Kit.side(Vector3.LEFT, Vector3(66.5, 0.0, 0.0), MIDDLE_H), 43.2, 1.0, MIDDLE_H, 21.0, [10.0, 15.4], 0.0)      # (its foot 1.7 m clear of the great wall)
	kit.cell(Vector3(-65.0, 0.0, 54.0))
	w.flight(Kit.side(Vector3.RIGHT, Vector3(-66.5, 0.0, 0.0), MIDDLE_H), -43.2, -1.0, MIDDLE_H, 21.0, [10.0, 15.4], 0.0)
	# where those two come up in the corner of the ring, onto both its walls
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(sd * 64.6, MIDDLE_H, 65.4)
		kit.cell(c)
		fk.collide_box(Vector3(3.9, 0.7, 2.5), Transform3D(Basis.IDENTITY, c - Vector3(0.0, 0.35, 0.0)))
		kit.use(Kit.FLAGS, w.tint)
		kit.lid(Kit.STONE, Kit.rect(c.x, c.z, 3.9, 2.4), MIDDLE_H)
		kit.use(Kit.TRIM, w.tint, 0.5, 0.6)
		kit.box(Kit.STONE, Vector3(3.9, 0.66, 2.36), Transform3D(Basis.IDENTITY, c - Vector3(0.0, 0.37, 0.0)), 0.03)
		if sd < 0.0:
			kit.use(Kit.WALL, w.tint)
			kit.box(Kit.STONE, Vector3(0.34, 1.05, 2.3), Transform3D(Basis.IDENTITY, c + Vector3(1.8, 0.5, 0.05)), 0.02)
			fk.collide_box(Vector3(0.34, 1.05, 2.3), Transform3D(Basis.IDENTITY, c + Vector3(1.8, 0.5, 0.05)))

# The keep, over everything: never reached, built for its outline.
func _keep() -> void:
	var w := walls
	var o := Vector3.ZERO
	kit.cell(o)
	w.tint = Color(1.0, 0.97, 0.94)
	var holes: Array = []
	for i in 4:
		var c: Array = []
		for y: float in [24.0, 32.0, 39.0]:
			for u: float in [-6.4, 0.0, 6.4]:
				c.append(Walls.window(u, y, 0.7, 2.4))
		holes.append(c)
	for s: Kit.Front in w.block(o, Vector2(12.0, 12.0), 0.0, 46.0, holes, [[[5.0, 36.0, 2.6, 1.8, 0.4, 0.0], [-7.0, 28.0, 2.0, 1.4, 0.3, 0.0]], [], [], [[2.0, 34.0, 3.0, 2.2, 0.4, 0.0]]]):
		w.string(s, -12.0, 12.0, 30.0, Walls.DRIP, true)
		w.string(s, -12.0, 12.0, 37.4, Walls.DRIP, true)
		w.parapet(s, -12.0 - Walls.JUT, 12.0 + Walls.JUT, 46.0, [], 0.4, false, true, false)
	kit.use(Kit.FLAGS)
	kit.lid(Kit.STONE, Kit.rect(0.0, 0.0, 24.4, 24.4), 46.0)
	fk.collide_box(Vector3(24.0, 46.6, 24.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 23.0, 0.0)))
	var tops := ["cone", "bare", "gone", "cone"]
	var i := 0
	for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		w.tower(Vector3(c.x * 12.0, 0.0, c.y * 12.0), 3.0, 18.0, 53.0 if tops[i] != "gone" else 50.0, {"holes": [Walls.window(0.0, 48.0, 0.4, 1.4), Walls.window(90.0 * c.x, 48.0, 0.4, 1.4)], "bands": [46.6], "top": tops[i], "whole": 42.0, "lean": 40.0, "solid": false, "pitch": 2.7, "tint": Color(0.97, 0.96, 0.96)})
		i += 1
	kit.cell(o)
	w.tint = Color(1.04, 1.0, 0.94)
	var high: Array = []
	for q in 4:
		var c: Array = []
		for y: float in [54.0, 62.0, 70.0]:
			c.append(Walls.window(-1.7, y, 0.75, 2.8))
			c.append(Walls.window(1.7, y, 0.75, 2.8))
		high.append(c)
	for s: Kit.Front in w.block(o, Vector2(6.0, 6.0), 46.0, 78.0, high, [[[3.4, 66.0, 1.8, 1.6, 0.4, 0.0]], [], [], []]):
		for y: float in [52.4, 60.4, 68.4]:
			w.string(s, -6.0, 6.0, y, Walls.DRIP, true)
		w.parapet(s, -6.0 - Walls.JUT, 6.0 + Walls.JUT, 78.0, [], 0.35, false, true, false)
	fk.collide_box(Vector3(12.0, 33.0, 12.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 62.0, 0.0)))
	w.pyramid(Vector3(0.0, 78.6, 0.0), 5.4, 17.0, "bare")
	# the oldest ring, all but its corners behind the great wall
	w.tint = Color(0.95, 0.93, 0.92)
	for q: Kit.Front in w.block(o, Vector2(37.2, 37.2), 0.0, 11.0):
		w.string(q, -37.2, 37.2, 9.6, Walls.DRIP, true)
	kit.use(Kit.FLAGS)
	kit.lid(Kit.STONE, Kit.rect(0.0, 0.0, 74.4, 74.4), 11.0)
	fk.collide_box(Vector3(74.4, 11.6, 74.4), Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, 0.0)))
