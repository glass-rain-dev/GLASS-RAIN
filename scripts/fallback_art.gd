extends RefCounted
# The forest around Fallback. A local seed keeps all the decoration out of
# the wave's random stream. The floor, cliff and walkway use main's grid.
const Tex = preload("res://scripts/tex.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const MireKit = preload("res://scripts/mirekit.gd")
const Build = preload("res://scripts/build.gd")
const ROCK = preload("res://scripts/fallback_terrain.gdshader")
const MIST = preload("res://scripts/fallback_mist.gdshader")
const FLOOD = preload("res://scripts/fallback_flood.gdshader")

var world
var kit: FortKit
var rng := RandomNumberGenerator.new()
var bark: StandardMaterial3D
var timber: StandardMaterial3D
# FortKit caches vertex-colour variants keyed by the source material.
static var _distant_needles: Array = []
var broadleaf: Array = []
var firs: Array = []
var batches := {}
var ferns: Array = []
var grass: Array = []
var beacons := PackedVector4Array() # bulb centres and their relative brightness in the water

static func surface(soil: bool, flooded: bool, gravel: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROCK
	m.set_shader_parameter("soil", soil)
	m.set_shader_parameter("flooded", flooded)
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("gravel", gravel)
	return m

func build(level, fk: FortKit, flooded: bool) -> void:
	world = level
	kit = fk
	rng.seed = 141216
	var fog := FogVolume.new()
	var fm := ShaderMaterial.new()
	fm.shader = MIST
	fm.set_shader_parameter("grain", Tex.masonry_grain())
	fm.set_shader_parameter("thickness", 0.046 if flooded else 0.054)
	fm.set_shader_parameter("glow", Vector3(0.051, 0.068, 0.094) if flooded else Vector3(0.056, 0.075, 0.084))
	if flooded:
		var gale: Vector3 = world._gale_dir()
		fm.set_shader_parameter("storm_wind", Vector2(gale.x, gale.z))
	fog.size = Vector3(172, 88, 206)
	fog.position = Vector3(14, 31, -103)
	fog.material = fm
	world.add_child(fog)
	bark = world._tex_surf(Tex.bark(1421, Color(0.245, 0.178, 0.124), 15), 0.83, 0.0, 0.95)
	timber = world._tex_surf(Tex.boards(1422, Color(0.38, 0.275, 0.16), false), 1.16, 0.0, 0.7)
	if _distant_needles.is_empty():
		for color: Color in [Color(0.108, 0.213, 0.17), Color(0.19, 0.274, 0.164), Color(0.238, 0.315, 0.178)]:
			_distant_needles.append(Build.mat({albedo_color = color, roughness = 0.93}))
	_forest()
	_understory()
	_mouth(flooded)
	_flush()

# MultiMeshes in short sections, so the canyon beyond the fog can be culled.
func _plant(mesh: Mesh, at: Vector3, basis: Basis) -> void:
	if not batches.has(mesh):
		batches[mesh] = {}
	var section := floori(at.z / 38.0)
	var groups: Dictionary = batches[mesh]
	if not groups.has(section):
		groups[section] = []
	groups[section].append(Transform3D(basis, at))

func _flush() -> void:
	for mesh: Mesh in batches:
		for group: Array in batches[mesh].values():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = group.size()
			for i in group.size():
				mm.set_instance_transform(i, group[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			var small := ferns.has(mesh) or grass.has(mesh)
			node.visibility_range_end = 66.0 if small else 124.0
			node.visibility_range_end_margin = 6.0
			if small:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(node)

func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world._fb_ground(x, z), z)

func _ledge(side: float, z: float, edge: float) -> Vector3:
	return _ground(world._fb_c(z) + side * (world._fb_hw(z) + edge), z)

# Near firs have separate drooping sprays. Bake a branch mask once, working
# out along the centre rib and then along each fork of the spray.
func _spray_texture() -> ImageTexture:
	var shape := RandomNumberGenerator.new()
	shape.seed = 3151
	var img := Image.create(192, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 254:
		for x in range(93, 99):
			img.set_pixel(x, y, Color(0.52, 0.4, 0.26))
	for side: float in [-1.0, 1.0]:
		for j in 28:
			var y := 2.0 + j * 8.1 + shape.randf_range(0.0, 4.0)
			var w := (0.53 + 0.47 * sin((y + 20) / 254.0 * PI)) * shape.randf_range(60, 90)
			var length := minf(246.0 - y, shape.randf_range(39, 72))
			var c := shape.randf_range(0.57, 0.98)
			for k in 70:
				var u := k / 70.0
				var p := Vector2(96.0 + side * u * w, y + length * pow(u, 1.4))
				var g := c * lerpf(0.63, 1.0, u)
				var reach := shape.randf_range(5.0, 17.0) * (1.2 - u * 0.59)
				var tilt := shape.randf_range(-0.93, 1.33)
				for a in int(reach):
					var dot := p + Vector2(side * 0.79, tilt) * float(a)
					var x := clampi(int(dot.x), 0, 190)
					var yy := clampi(int(dot.y), 0, 255)
					var shade := Color(g * 0.92, g, g * 0.78)
					img.set_pixel(x, yy, shade)
					img.set_pixel(x + 1, yy, shade)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _fir(trunk: Mesh, spray: Material, sd: int) -> ArrayMesh:
	var shape := RandomNumberGenerator.new()
	shape.seed = sd
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, trunk.surface_get_arrays(0))
	mesh.surface_set_material(0, bark)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := shape.randf_range(1.95, 4.2)
	for j in 126:
		var h := float(j) / 125.0
		var a := j * 2.4 + shape.randf_range(-0.23, 0.23)
		var out := Vector3(cos(a), 0, sin(a))
		var across := out.cross(Vector3.UP)
		var p := Vector3.UP * lerpf(first, 9.2, h)
		var reach := lerpf(2.84, 0.44, h) * shape.randf_range(0.66, 1.21)
		var tip := p + out * reach + Vector3.UP * reach * lerpf(-0.39, 0.47, h * h)
		var mid := p.lerp(tip, 0.61) + Vector3.UP * reach * 0.067
		var half := reach * shape.randf_range(0.26, 0.42)
		var tone := shape.randf_range(0.72, 1.0) * lerpf(0.62, 1.0, h)
		for s: float in [-1.0, 1.0]:
			var flank := (across * s - Vector3.UP * shape.randf_range(0.38, 1.15)) * half
			var pts := [p, p + flank * 0.68, mid, mid + flank, tip, tip + flank * 0.48]
			for k: int in [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4]:
				st.set_normal((Vector3.UP + out * 0.37 + across * s * 0.53).normalized())
				st.set_uv(Vector2(0.5 + 0.5 * s * (k % 2), (k / 2) * 0.5))
				var g := tone * (0.51 + k * 0.113)
				st.set_color(Color(g, g, g))
				st.add_vertex(pts[k])
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(1, spray)
	return mesh

func _forest() -> void:
	var pines := []
	var moss := Build.mat({albedo_texture = Tex.moss_strands(708), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		alpha_scissor_threshold = 0.33, roughness = 0.96, backlight_enabled = true, backlight = Color(0.24, 0.26, 0.15)})
	var leaves := Build.mat({albedo_texture = Tex.foliage(713), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		alpha_scissor_threshold = 0.38, roughness = 0.86, backlight_enabled = true, backlight = Color(0.27, 0.28, 0.11)})
	for i in 3:
		broadleaf.append(MireKit.cypress(1450 + i, 10.0, bark, moss, leaves, i != 2))
	for i in 6:
		pines.append(FortKit.pine(1455 + i, 10.0, bark, _distant_needles[i % 3], 0.19 + (i % 4) * 0.087))
	var spray := Build.mat({albedo_texture = _spray_texture(), albedo_color = Color(0.344, 0.536, 0.412),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.38,
		cull_mode = BaseMaterial3D.CULL_DISABLED, vertex_color_use_as_albedo = true,
		roughness = 0.91, backlight_enabled = true, backlight = Color(0.1, 0.16, 0.09)})
	for i in 3:
		firs.append(_fir(pines[i], spray, 14150 + i))
	for side: float in [-1.0, 1.0]:
		# Exposed rock, with clumps of tall firs on the ledges above it.
		for j in 61:
			var z := -rng.randf_range(4.0, 174.0)
			var p := _ledge(side, z, rng.randf_range(1.7, 10.0))
			var h := rng.randf_range(4.5, 14.0)
			var ext := Vector3(rng.randf_range(4.0, 8.0), h, rng.randf_range(5.0, 13.0))
			world._fb_rock(kit, p - Vector3.UP * h * 0.36, ext, rng.randf_range(-0.32, 0.32), j, false)
		for j in 57:
			var z := -rng.randf_range(5.0, 178.0)
			var d := rng.randf_range(4.8, 18.0)
			for k in rng.randi_range(2, 5):
				var p := _ledge(side, z - rng.randf_range(0, 5.0), d + rng.randf_range(-1.1, 1.8))
				_tree(p, rng.randf_range(7.0, 19.0), pines, false)
		# Full-size trunks stay outside the wave's field. Skip the four
		# ledges, and leave space for the storm's rock slides and falls.
		var z := -5.8
		while z > -169.0:
			var p := _ledge(side, z, rng.randf_range(-2.85, 2.5))
			var clear := true
			for post: Vector3 in world._fb_posts:
				if Vector2(post.x - p.x, post.z - p.z).length() < 4.7:
					clear = false
			if world._typhoon and absf(z + (122.0 if side > 0.0 else 60.0)) < 7.0:
				clear = false
			if clear:
				_tree(p, rng.randf_range(8.0, 18.5), pines, true)
				if rng.randf() < 0.67:
					_tree(_ledge(side, z - 1.6, 1.3), rng.randf_range(3.5, 7.4), pines, true)
			z -= rng.randf_range(3.4, 7.2)
		# Some trunks follow the edge of the clearing inward, well away
		# from its centre. The approach to the cave stays wide open.
		for at: Vector2 in [Vector2(12.5, -5.6), Vector2(15.1, -14.2), Vector2(17.5, -26.0), Vector2(17.2, -39.5)]:
			var p := _ground((at.x + rng.randf_range(-1.85, 1.85)) * side, at.y + rng.randf_range(-2.1, 2.1))
			_tree(p, rng.randf_range(9.0, 16.0), pines, true)
		# Fallen trees on the forest floor, with bare, broken limbs.
		for i in 21:
			var p := _ledge(side, -rng.randf_range(6.0, 167.0), -rng.randf_range(1.5, 4.3))
			var q := _ground(p.x + rng.randf_range(-1.3, 1.3), p.z - rng.randf_range(2.7, 6.4))
			if absf(p.y - q.y) < 0.8:
				_log(p + Vector3.UP * 0.12, q + Vector3.UP * 0.1, 0.17, 0.12, bark)
				for k in 3:
					var a := p.lerp(q, rng.randf_range(0.16, 0.94))
					_log(a, a + Vector3(side * rng.randf_range(-0.65, 0.65), rng.randf_range(0.24, 0.79), -0.36), 0.06, 0.025, bark)
	# The broken silhouette of the cliff above the mouth and the far ridge.
	for j in 48:
		_tree(Vector3(rng.randf_range(-46, 46), 49.1, 0.4), rng.randf_range(5.5, 17.0), pines, false)
		_tree(_ground(rng.randf_range(-4, 54), -rng.randf_range(172, 189)), rng.randf_range(7, 19), pines, false)

func _tree(at: Vector3, h: float, pines: Array, near_floor: bool) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.13, 0.13))
	var w := h * rng.randf_range(0.054, 0.092)
	var b := turn * tilt * Basis.from_scale(Vector3(w, h * 0.1, w))
	var pick := rng.randi()
	var mesh: Mesh = pines[pick % pines.size()]
	if near_floor:
		mesh = broadleaf[pick % broadleaf.size()] if (pick / 9) % 5 < 2 else firs[pick % firs.size()]
	_plant(mesh, at - Vector3.UP * (0.24 if near_floor else 1.35), b)
	if near_floor:
		# Only a trunk, never the spread of the boughs, has collision.
		kit.collide_cyl(0.31 * w, h * 0.69, Transform3D(turn * tilt, at + turn * tilt * Vector3.UP * (h * 0.32)))
		for i in 4:
			var a := i * 1.57 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			_log(at + Vector3.UP * 0.42, at + d * w * 1.18 - Vector3.UP * 0.1, w * 0.19, 0.043, bark)

func _log(a: Vector3, b: Vector3, r: float, tip: float, mat: Material) -> void:
	var rot := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	kit.cyl(r, tip, a.distance_to(b), Transform3D(rot, (a + b) * 0.5), mat, false, 7)

# Bent, tapering blades rather than square clumps when viewed at boot height.
func _sedge(base: Color, tip: Color, sd: int) -> Mesh:
	var shape := RandomNumberGenerator.new()
	shape.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var a := shape.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var root := d * shape.randf_range(0.01, 0.33)
		var across := d.cross(Vector3.UP) * shape.randf_range(0.009, 0.027)
		var height := shape.randf_range(0.24, 0.61)
		var lean := d * shape.randf_range(0.11, 0.4)
		var mid := root + Vector3.UP * height * 0.7 + lean * 0.3
		var peak := root + Vector3.UP * height + lean
		var pts := [root - across, root + across, mid - across * 0.64, mid + across * 0.64, peak]
		var c := tip.darkened(shape.randf_range(0.14, 0.41))
		for k: int in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			st.set_color(base if k < 2 else (c if k == 4 else base.lerp(c, 0.65)))
			st.set_normal((Vector3.UP + d * 0.48).normalized())
			st.add_vertex(pts[k])
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, Build.mat({vertex_color_use_as_albedo = true, roughness = 0.93,
		cull_mode = BaseMaterial3D.CULL_DISABLED, backlight_enabled = true, backlight = Color(0.15, 0.18, 0.06)}))
	return mesh

# Curved fern fronds, each leaflet folded along its midrib. Vertex colour
# goes from the deep shade of the crown to the tips of the new growth.
func _fern(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		var a := j * 2.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var cross := d.cross(Vector3.UP)
		var reach := rng.randf_range(0.42, 0.88)
		var rise := rng.randf_range(0.41, 0.93)
		var prev := Vector3.ZERO
		for k in range(1, 9):
			var t := k / 8.0
			var p := d * (reach * t) + Vector3.UP * rise * sin(t * 2.39)
			var hue := col * (0.42 + t * 0.84)
			var delta := p - prev
			var width := sin(t * 2.99) * 0.152
			for s: float in [-1.0, 1.0]:
				var tip := p + cross * width * s + d * 0.062 - Vector3.UP * width * 0.35
				var start := prev - cross * s * 0.011
				st.set_normal((Vector3.UP + 0.35 * cross * s).normalized())
				st.set_color(hue.darkened(0.22))
				st.add_vertex(start)
				st.set_color(hue)
				st.add_vertex(p + delta * 0.13)
				st.set_color(hue.lightened(0.075))
				st.add_vertex(tip)
			prev = p
	var mesh := st.commit()
	mesh.surface_set_material(0, Build.mat({vertex_color_use_as_albedo = true, roughness = 0.84,
		cull_mode = BaseMaterial3D.CULL_DISABLED, backlight_enabled = true, backlight = Color(0.07, 0.095, 0.025)}))
	return mesh

func _understory() -> void:
	for col: Color in [Color(0.086, 0.18, 0.066), Color(0.15, 0.205, 0.054), Color(0.29, 0.133, 0.033)]:
		ferns.append(_fern(col))
	for i in 2:
		var base := Color(0.046, 0.082, 0.017) if i == 0 else Color(0.085, 0.045, 0.016)
		var tip := Color(0.465, 0.537, 0.245) if i == 0 else Color(0.615, 0.422, 0.225)
		grass.append(_sedge(base, tip, 1430 + i))
	for j in 1450:
		var z := -rng.randf_range(2.7, 170.0)
		var hw: float = world._fb_hw(z)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var u := rng.randf_range(0.0, hw) if j % 2 == 0 else hw - rng.randf_range(0.0, 8.4)
		var x: float = world._fb_c(z) + side * u
		var verge := smoothstep(0.48, 0.87, u / hw)
		var path: float = world._fb_c(z) + 2.7 * sin(z * 0.123) - 1.6 * sin(z * 0.21)
		if absf(x - path) < 2.5:
			continue
		var fern := rng.randf() < 0.045 + 0.23 * verge
		var plant: Mesh = ferns[rng.randi() % 3] if fern else grass[1 if rng.randf() < 0.39 else 0]
		var tall := rng.randf_range(0.49, 1.04) + 0.57 * verge
		for i in (rng.randi_range(3, 7) if fern else rng.randi_range(6, 16)):
			var p := _ground(x + rng.randf_range(-1.76, 1.76), z + rng.randf_range(-1.76, 1.76))
			var s := tall * rng.randf_range(0.57, 1.26)
			var rot := Basis(Vector3.UP, rng.randf() * TAU)
			if world._near_pod(p, world.POD_GRASS_CLEARANCE):
				continue
			_plant(plant, p - Vector3.UP * 0.04, rot * Basis.from_scale(Vector3(s * 1.34, s, s * 1.34)))
	# Young firs tucked against the existing rocks break up the tree line.
	for a: Vector2 in [Vector2(-8.8, -17), Vector2(8, -24), Vector2(-4, -38), Vector2(-14.4, -72),
			Vector2(16, -88), Vector2(-11.2, -98), Vector2(12, -114), Vector2(-17.6, -124), Vector2(14.4, -150)]:
		var p := _ground(world._fb_c(a.y) + a.x, a.y)
		for k in 3:
			var feet := _ground(p.x + signf(a.x) * (0.85 + k * 0.4), p.z + cos(k * 3.0 + p.x))
			var h := 0.12 + 0.15 * absf(sin(p.z + 2.0 * k))
			_plant(firs[k], feet - Vector3.UP * 0.07, Basis(Vector3.UP, p.x + k).scaled(Vector3(h * 1.34, h, h * 1.34)))
	# Pebbles on the trail and broken fans of scree under the trees.
	for i in 285:
		var z := -rng.randf_range(2, 164)
		var u := rng.randf_range(-1.0, 1.0)
		var x: float = world._fb_c(z) + world._fb_hw(z) * u
		var reach := 0.24 + pow(absf(u), 4.0) * 0.55
		for j in 5:
			var p := _ground(x + rng.randf_range(-1.6, 1.6), z + rng.randf_range(-1.6, 1.6))
			var s := rng.randf_range(0.038, reach)
			world._fb_rock(kit, p - Vector3.UP * s * 0.07, Vector3(s * 1.45, s * 0.61, s), rng.randf() * TAU, i + j, false)

# Thin, tapered rain in front of the moving banks. Keep the gale's drop
# count and motion, but fade the streaks before they fill the camera.
static func rain_streak(length: float, mat: StandardMaterial3D) -> ArrayMesh:
	mat.distance_fade_min_distance = 1.3
	mat.distance_fade_max_distance = 3.8
	mat.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3.DOWN * length * 0.24
	var mid := Vector3.UP * length * 0.11
	var tail := Vector3.UP * length * 0.5
	for wing: Vector3 in [Vector3.RIGHT * 0.011, Vector3.BACK * 0.011]:
		for v: Vector3 in [tip, mid - wing, mid + wing, mid + wing, mid - wing, tail]:
			var alpha := 0.24 if v == tip else (0.0 if v == tail else 1.0)
			st.set_color(Color(1, 1, 1, alpha))
			st.add_vertex(v)
	st.set_material(mat)
	return st.commit()

# A folded leaf has a silhouette even as it turns edge-on to the eye.
static func leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.09, 0.01, 0.01)
	var stem := Vector3(-0.07, -0.02, 0)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(-0.04, 0.038 * s, 0.02)
		var b := Vector3(0.034, 0.031 * s, 0.012)
		for v: Vector3 in [stem, a, Vector3.ZERO, a, b, Vector3.ZERO, Vector3.ZERO, b, tip]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(Build.mat({albedo_color = Color(0.415, 0.255, 0.082), roughness = 0.86,
		cull_mode = BaseMaterial3D.CULL_DISABLED, backlight_enabled = true, backlight = Color(0.21, 0.13, 0.04)}))
	return st.commit()

# A broken fork of pine for the pools. Its long axis is local Z, so
# FLOAT_SHADER can roll it and the instances can stretch it lengthwise.
static func driftwood() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := Vector3(0.012, 0.015, -0.075)
	var elbow := Vector3(-0.045, -0.008, 0.24)
	for part: Array in [
		[Vector3(-0.06, -0.02, -0.5), fork, 0.042, 0.035],
		[fork, elbow, 0.035, 0.023],
		[elbow, Vector3(0.02, 0.015, 0.49), 0.023, 0.009],
		[fork, Vector3(0.23, 0.087, 0.18), 0.021, 0.007],
		[elbow, Vector3(-0.21, 0.06, 0.35), 0.012, 0.004],
	]:
		var a: Vector3 = part[0]
		var b: Vector3 = part[1]
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
		FortKit._frustum(st, part[2], part[3], a.distance_to(b), 6, xf, true, true)
	return st.commit()

func flood(wind: Vector3, falls: PackedVector2Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLOOD
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("wind", Vector2(wind.x, wind.z))
	m.set_shader_parameter("lamps", beacons)
	m.set_shader_parameter("falls", falls)
	return m

func _mouth(flooded: bool) -> void:
	# Crags follow the actual ring, clearing its floor. Dark trailing roots
	# and young ferns break up the regular arch of the tunnel.
	var rim: PackedVector3Array = world._fb_rings[0]
	for j in range(12, 31):
		var p := rim[j]
		var out := (p - Vector3(0, 5, 0)).normalized()
		var wide := rng.randf_range(2.3, 4.8)
		var h := rng.randf_range(2.3, 5.4)
		var at := p + out * (0.34 * wide + 0.46) - Vector3.UP * 0.28 * h
		world._fb_rock(kit, at, Vector3(wide, h, 3.8), rng.randf_range(-0.36, 0.36), j, false)
		if j < 15 or j > 27:
			continue
		for i in rng.randi_range(2, 5):
			var root := at + Vector3(rng.randf_range(-1.1, 1.1), h * 0.35, -1.12)
			var end := root + Vector3(rng.randf_range(-0.55, 0.55), -rng.randf_range(0.9, 3.7), -0.39)
			_log(root, end, rng.randf_range(0.048, 0.114), 0.009, bark)
			for k in 3:
				var f := root.lerp(end, rng.randf_range(0.24, 0.87))
				var r := Basis(Vector3.RIGHT, -1.46) * Basis(Vector3.UP, rng.randf() * TAU)
				_plant(ferns[k % 2], f, r.scaled(Vector3.ONE * rng.randf_range(0.42, 0.88)))
	# A pair of old survey lanterns marks the opening through the mist.
	var iron := Build.mat({albedo_color = Color(0.125, 0.107, 0.083), metallic = 0.66, roughness = 0.64})
	var amber := Build.mat({albedo_color = Color(0.9, 0.37, 0.046), emission_enabled = true,
		emission = Color(1.0, 0.44, 0.096), emission_energy_multiplier = 5.0})
	if flooded:
		amber.emission_energy_multiplier = 16.0
	var size := 1.55 if flooded else 1.0
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 8.7, 0.0, -1.55)
		var top := 4.48 if flooded else 3.45
		kit.cyl(0.14, 0.108, top + 0.42, Transform3D(Basis.IDENTITY, foot + Vector3.UP * (top * 0.5 + 0.135)), timber, false, 9)
		_log(foot + Vector3.UP * top, foot + Vector3(-s * 1.06, top, 0), 0.079, 0.079, timber)
		_log(foot + Vector3.UP * (top - 0.71), foot + Vector3(-s * 0.67, top, 0), 0.061, 0.061, timber)
		for y: float in [0.66, top - 0.76, top + 0.01, top + 0.13]:
			kit.cyl(0.145, 0.145, 0.081, Transform3D(Basis.IDENTITY, foot + Vector3.UP * y), iron, false, 9)
		var bulb := foot + Vector3(-s * 0.94, top - 0.64 * size, 0)
		_lantern(bulb, size, iron, amber, flooded)
		if flooded:
			_stay(foot + Vector3.UP * (top + 0.2), iron, amber)
	if flooded:
		# The third light hangs from a beam pinned into the crown of the arch.
		# Its outline survives the rain when the rock has gone into silhouette.
		var eye := Vector3(0, 9.34, -2.42)
		_log(eye, Vector3(0, 11.9, 0.46), 0.12, 0.16, timber)
		_log(eye, eye + Vector3.UP * 3.8, 0.074, 0.11, iron)
		_log(eye - Vector3.UP * 0.33, eye + Vector3.UP * 0.1, 0.047, 0.047, iron)
		_lantern(eye + Vector3.DOWN * 1.46, 1.92, iron, amber, true)

func _lantern(bulb: Vector3, size: float, iron: Material, amber: Material, storm: bool) -> void:
	var up := Vector3.UP * size
	_log(bulb, bulb + up * 0.62, 0.017 * size, 0.017 * size, iron)
	kit.cyl(0.168 * size, 0.18 * size, 0.42 * size, Transform3D(Basis.IDENTITY, bulb), amber, false, 8)
	kit.cyl(0.267 * size, 0.106 * size, 0.17 * size, Transform3D(Basis.IDENTITY, bulb + up * 0.288), iron, false, 8)
	kit.cyl(0.186 * size, 0.206 * size, 0.102 * size, Transform3D(Basis.IDENTITY, bulb - up * 0.241), iron, false, 8)
	for k in 6:
		var p := bulb + Vector3(cos(k * TAU / 6), 0, sin(k * TAU / 6)) * size * 0.181
		_log(p - up * 0.219, p + up * 0.219, 0.011 * size, 0.011 * size, iron)
	if storm:
		for y: float in [-0.116, 0.119, 0.207]:
			kit.cyl(0.188 * size, 0.188 * size, 0.014 * size, Transform3D(Basis.IDENTITY, bulb + up * y), iron, false, 12)
		kit.cyl(0.122 * size, 0.122 * size, 0.089 * size, Transform3D(Basis.IDENTITY, bulb + up * 0.402), iron, false, 12)
	var lamp: OmniLight3D = world._omni(bulb + Vector3.FORWARD * 0.39, Color(1, 0.518, 0.21), 8.0, 4.6)
	lamp.light_volumetric_fog_energy = 1.3
	if storm:
		beacons.append(Vector4(bulb.x, bulb.y, bulb.z, size * 0.66))
		lamp.omni_range = 11.5
		lamp.omni_attenuation = 0.84
		lamp.light_energy = 10.0
		lamp.light_volumetric_fog_energy = 2.55

# A heavy cable each side of the crown. The two smaller pilot lights
# outline the curve and the poles stay clear of the path.
func _stay(start: Vector3, iron: Material, amber: Material) -> void:
	var last := start
	for i in range(1, 13):
		var t := i / 12.0
		var p := start.lerp(Vector3(0, 9.34, -2.42), t)
		p.y -= 3.6 * t * (1.0 - t)
		_log(last, p, 0.033, 0.033, iron)
		if i == 6:
			beacons.append(Vector4(p.x, p.y - 0.46, p.z, 0.4))
			_log(p, p - Vector3.UP * 0.37, 0.021, 0.021, iron)
			kit.cyl(0.14, 0.14, 0.37, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.46), amber, false, 10)
			for y: float in [0.25, 0.66]:
				kit.cyl(0.17, 0.145, 0.074, Transform3D(Basis.IDENTITY, p - Vector3.UP * y), iron, false, 10)
		last = p
