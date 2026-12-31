extends RefCounted
# ---------------------------------------------------------------------------
# The Homestead: what stands where, and the making of it. main.gd (LEVEL 4) has
# it built and stands the garrison. An estate house of the middle of the last
# century, burnt from its east end some twenty years ago and left; the spruce has
# come up close round it on every side. A dirt road runs through the wood from the
# map's east edge to its west and along before the house. The Redoubt's column
# was on its way down it last night when a tree across it stopped the first of
# them: the rest stand jammed behind it, lorries and carriers two abreast and
# nose to tail, and their men have slept in the few dry rooms the house has left.
#
# home_land.gd is the ground and the road, home_wood.gd the trees, home_house.gd
# the house, home_convoy.gd what is on the road, home_camp.gd what they have
# carried indoors, home_storm.gd what the blizzard does to all of it.
# x is east, z south; the house's front looks south.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Kit = preload("res://scripts/home_kit.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const Land = preload("res://scripts/home_land.gd")
const Wood = preload("res://scripts/home_wood.gd")
const Convoy = preload("res://scripts/home_convoy.gd")
const House = preload("res://scripts/home_house.gd")
const Camp = preload("res://scripts/home_camp.gd")
const Blizzard = preload("res://scripts/home_storm.gd")
const LADEN := [1.0, 1.05, 1.12, 1.25, 1.6]        # how much snow lies on things, by the storm's state

var main: Node3D
var nav: Node3D
var kit: Kit
var fk: RefCounted                 # main's FortKit, for what is solid and on the navmesh
var gale := false
var ground: Land
var wood: Wood
var column: Convoy
var house: House
var camp: Camp
var blizzard: Blizzard
var flights: Array = []            # its stairs, as main.gd keeps them
var posts: Array = []              # (x, z) where main.gd stands a man out of doors: the wood keeps off them
var kept: Array = []               # [(x, z), how far round it]: what else it keeps off
var fallen: Array = []             # trunks laid by hand: [root, tip, which of the wood's three]
var lit: Array[ShaderMaterial] = []     # everything told of the snow
var _mats := {}

func _init(owner: Node3D, region: Node3D, fort: RefCounted, typhoon: bool) -> void:
	main = owner
	nav = region
	fk = fort
	gale = typhoon
	var walls := shaded("res://scripts/home_house.gdshader")
	_mats[Kit.STONE] = walls
	_mats[Kit.MASON] = walls
	_mats[Kit.STEEL] = shaded("res://scripts/home_steel.gdshader")
	_mats[Kit.CLOTH] = shaded("res://scripts/home_cloth.gdshader")
	_mats[Kit.SNOW] = shaded("res://scripts/home_drift.gdshader")
	_mats[Kit.ICE] = shaded("res://scripts/home_ice.gdshader")
	_mats[Kit.LOG] = shaded("res://scripts/home_bark.gdshader")
	if gale:
		(_mats[Kit.CLOTH] as ShaderMaterial).set_shader_parameter("gale", 1.0)
	kit = Kit.new()
	kit.mats = _mats
	ground = Land.new(self)
	wood = Wood.new(self)
	column = Convoy.new(self)
	house = House.new(self)
	camp = Camp.new(self)
	blizzard = Blizzard.new(self)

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

func shaded(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	dress(m)
	return m

func snowed(state: int) -> void:
	for m in lit:
		m.set_shader_parameter("laden", LADEN[clampi(state, 0, 4)])
		if gale:
			var w: Vector3 = main._gale_dir()
			m.set_shader_parameter("blown", Vector2(w.x, w.z))

func land() -> void:
	ground.build()

func building() -> void:
	house.build()
	flights = house.flights

func convoy() -> void:
	column.build()

func stop() -> void:
	camp.build()

func storm() -> void:
	blizzard.build()

func keep(p: Vector2, r: float) -> void:
	kept.append([p, r])

func trees() -> void:
	wood.build()

# Open ground over the whole map, for main.gd to stand men on: off the house and
# what is built round it, the trunks and whatever lies among them, the jam, and
# out of sight of where you come down.
func field(step := 11.0) -> Array:
	var out: Array = []
	var n := ceili(88.0 / step)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var q := Vector2((float(i) + (0.5 if j % 2 != 0 else 0.0)) * step, float(j) * step)
			if maxf(absf(q.x), absf(q.y)) <= 88.0 and q.distance_to(Land.PODS[0]) > 19.0 and clear(q, 0.9):
				out.append(Vector3(q.x, 1.5, q.y))
	return out

# Whether a man has room at q, `r` metres round him.
func clear(q: Vector2, r: float) -> bool:
	for b: Rect2 in [Rect2(-68.0, -17.0, 64.0, 38.0), Rect2(-28.0, -39.0, 24.0, 21.0)]:       # (the house to its front garden's wall; the pool)
		if b.grow(r).has_point(q):
			return false
	if wood.trunk_near(q, 0.9 + r):
		return false
	for e: Array in column.places:
		var p := (e[0] as Transform3D).affine_inverse() * Vector3(q.x, (e[0] as Transform3D).origin.y, q.y)
		if absf(p.x) < 1.4 + r and absf(p.z) < float(e[1]) + r:
			return false
	return true

# ---- what they all lay things with ----

# A surface of its own under main: points, the way each faces, which three make a face.
func sheet(v: PackedVector3Array, nm: PackedVector3Array, ix: PackedInt32Array, mat: Material, uv := PackedVector2Array(), cols := PackedColorArray()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if ix.is_empty():
		return mi
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_INDEX] = ix
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	if not cols.is_empty():
		arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	mi.mesh = am
	main.add_child(mi)
	return mi

# Many of one mesh, in cells `cell` across, each drawn from `begin` to `end` metres off (0: no end); `only`: its shadow and nothing else.
func chunks(mesh: Mesh, xfs: Array, cell: float, end := 0.0, begin := 0.0, shadow := true, cols := PackedColorArray(), only := false) -> void:
	var by := {}
	for i in xfs.size():
		var o: Vector3 = (xfs[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not by.has(key):
			by[key] = PackedInt32Array()
		by[key].append(i)
	for key: Vector2i in by:
		var ix: PackedInt32Array = by[key]
		var mm := MultiMesh.new()
		Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, use_colors = not cols.is_empty(), mesh = mesh, instance_count = ix.size()})
		for q in ix.size():
			mm.set_instance_transform(q, xfs[ix[q]])
			if not cols.is_empty():
				mm.set_instance_color(q, cols[ix[q]])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_begin = begin
		mi.visibility_range_end = end
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif only:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		main.add_child(mi)

# A lamp's light: `reach` metres of it, no shadow (HIGH gives the bright ones one).
func lamp(at: Vector3, col: Color, reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	Build.props(l, {position = at, light_color = col, omni_range = reach, light_energy = energy, omni_attenuation = 1.3, light_specular = 0.35, light_volumetric_fog_energy = 0.6,
		distance_fade_enabled = true, distance_fade_begin = 70.0, distance_fade_length = 25.0})
	main.add_child(l)
	return l

# A headlight's: a cone `wide` degrees either side of the line to `to`; `air` how plainly it shows in the cold.
func spot(at: Vector3, to: Vector3, col: Color, reach: float, energy: float, wide: float, air_ := 1.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	Build.props(l, {light_color = col, spot_range = reach, light_energy = energy, spot_angle = wide, spot_angle_attenuation = 0.8, spot_attenuation = 0.9,
		light_specular = 0.3, light_volumetric_fog_energy = air_, distance_fade_enabled = true, distance_fade_begin = 90.0, distance_fade_length = 30.0})
	l.transform = Transform3D(Basis.looking_at((to - at).normalized(), Vector3.UP), at)
	main.add_child(l)
	return l

func done() -> void:
	ground.painted()
	kit.commit(main)

# (It and what it made hold one another: let go of, or they are never freed.)
func let_go() -> void:
	for part: String in ["ground", "wood", "house", "column", "camp", "blizzard"]:
		var o: Variant = get(part)
		if o != null:
			o.let_go()
			set(part, null)
	kit = null
	fk = null

# ---- the light ----

# The last of the night: a low moon out of the south-west along the snow, the
# aurora over the wood behind the house, morning a grey line in the east.
func air() -> Environment:
	var moon := DirectionalLight3D.new()
	Build.props(moon, {
		rotation = Vector3(deg_to_rad(-27.0), deg_to_rad(-58.0), 0.0), light_color = Color(0.60, 0.76, 1.0), light_energy = 1.6, light_specular = 0.6,
		light_angular_distance = 0.6, shadow_enabled = true, directional_shadow_max_distance = 100.0, light_volumetric_fog_energy = 0.8,
	})
	moon.set_meta("dappled", true)
	main.add_child(moon)
	var over := DirectionalLight3D.new()
	Build.props(over, {rotation = Vector3(deg_to_rad(-62.0), deg_to_rad(165.0), 0.0), light_color = Color(0.55, 0.80, 0.84), light_energy = 0.12, light_specular = 0.15, shadow_enabled = false})
	main.add_child(over)
	var look := ShaderMaterial.new()
	look.shader = load("res://scripts/home_sky.gdshader")
	look.set_shader_parameter("relief", MarshKit.relief())
	# (they must be set, or weather.gd cannot read them to whiten them)
	for u: Array in [["zenith", Color(0.052, 0.098, 0.190)], ["horizon", Color(0.170, 0.245, 0.360)], ["glow", Color(0.56, 0.38, 0.35)], ["ground", Color(0.10, 0.14, 0.20)],
			["cloud_lit", Color(0.38, 0.46, 0.58)], ["cloud_dark", Color(0.090, 0.130, 0.200)], ["coverage", 0.35], ["sun_amt", 1.0]]:
		look.set_shader_parameter(u[0], u[1])
	var sky := Sky.new()
	sky.sky_material = look
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.40, 0.49, 0.66), ambient_light_energy = 0.52, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.48, ssao_enabled = false,      # (it has every surface here drawn twice over: 2 ms. What is under or behind things is dark in the paint)
		glow_enabled = true, glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.6, glow_bloom = 0.05, glow_hdr_threshold = 1.0,
		fog_enabled = true, fog_light_color = Color(0.150, 0.215, 0.320), fog_density = 0.0030, fog_sky_affect = 0.0, fog_aerial_perspective = 0.25, fog_sun_scatter = 0.12,
		volumetric_fog_enabled = true, volumetric_fog_density = 0.010, volumetric_fog_albedo = Color(0.70, 0.80, 0.95), volumetric_fog_length = 90.0,
		volumetric_fog_ambient_inject = 1.1 if gale else 0.35, volumetric_fog_sky_affect = 1.0 if gale else 0.0,       # (in the blizzard the hills and the sky go to one murk)
		volumetric_fog_anisotropy = 0.5,
		adjustment_enabled = true, adjustment_saturation = 1.0, adjustment_contrast = 1.04,
	})
	_aurora()
	return env

# Three ribbons of it, each hung in folds along an arc over the wood.
func _aurora() -> void:
	var sh: Shader = load("res://scripts/home_aurora.gdshader")
	for e: Array in [[-172.0, -46.0, 560.0, 205.0, 300.0, 0.0], [-128.0, -2.0, 740.0, 330.0, 420.0, 2.7], [-215.0, -112.0, 700.0, 300.0, 330.0, 5.1]]:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("grain", Tex.masonry_grain())
		m.set_shader_parameter("relief", MarshKit.relief())
		m.set_shader_parameter("own", e[5])
		const SEG := 260
		var v := PackedVector3Array()
		var nm := PackedVector3Array()
		var uv := PackedVector2Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		var run := 0.0
		var last := Vector3.ZERO
		for i in SEG + 1:
			var t := float(i) / float(SEG)
			var a := deg_to_rad(lerpf(e[0], e[1], t))
			var o := float(e[5])
			var fold := 46.0 * sin(t * 9.0 + o) + 24.0 * sin(t * 23.0 + o * 2.0) + 10.0 * sin(t * 61.0 + o * 3.0)
			var r := float(e[2]) + fold
			var a2 := a + 0.020 * sin(t * 31.0 + o)
			var p := Vector3(cos(a2) * r, float(e[3]) + 26.0 * sin(t * 5.0 + o * 1.7), sin(a2) * r)
			if i > 0:
				run += p.distance_to(last)
			last = p
			for y: float in [0.0, 1.0]:
				v.append(p + Vector3(0.0, y * float(e[4]), 0.0) + Vector3(cos(a), 0.0, sin(a)) * y * 60.0)
				nm.append(Vector3.UP)
				uv.append(Vector2(run / 100.0, y))
				cs.append(Color(t, 0.0, 0.0))
			if i > 0:
				var q := i * 2
				ix.append_array([q - 2, q - 1, q, q, q - 1, q + 1])
		var mi := sheet(v, nm, ix, m, uv, cs)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_to_group("aurora")           # (the storm dims it, and at SNOWSTORM puts it out: weather.gd)
