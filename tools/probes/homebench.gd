extends SceneTree
# The Homestead alone, up in a few seconds: what home_art.gd builds, under its
# own sky, light and weather, graded and darkened at the corners as in play,
# with no garrison, player, navmesh or HUD (windowed, through tools/quiet.sh).
# STORM=0..4 the run's storm (the typhoon's is always 4). VIEWS=name:x,y,z:tx,ty,tz;...
# FOV (default 64), TY=1 the typhoon's, WAIT seconds before the first picture
# (default 1), LIFT=x the exposure times x, to look into the dark, FLAT=1 even
# light and no fog, to see shapes by, HIFI=1 as HIGH draws it, PARTS=land,trees,
# building,convoy,stop,storm only those of it (default all). A view's y of 0 to 3
# is over the ground there. Pictures: out/hb_<name>.png. Prints how long each
# part took to build, its triangles and draws, how many are wound against their
# normals, and of each view the GPU's time and mean brightness. COST=1 holds each
# view so many seconds, so that the time means something (at --resolution
# 1920x1080 --disable-vsync, nothing else running); CASES=vol,ao,soft,shadow,sky,
# aurora,lamps,particles,home_needles,a+b,... all the views again without each.
# SET=property:number;... laid on the environment once the storm has had it.
# BACK=1 every face seen from behind is magenta (one laid inside out, or a thing
# you should not see into; what is drawn from both sides is left out of it).
const Art = preload("res://scripts/home_art.gd")
const Land = preload("res://scripts/home_land.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Build = preload("res://scripts/build.gd")

# main.gd, asleep but for its fires: what the map's scripts ask of it is its own.
class Stage extends "res://scripts/main.gd":
	func _ready() -> void:
		pass
	func _process(delta: float) -> void:
		_fire_tick(delta)
	func _exit_tree() -> void:
		pass

var _views: Array = []
var _i := -1
var _t := 0.0
var _cam: Camera3D
var _you: Node3D
var _hold := 0
var _art: Art
var _gpu := PackedFloat32Array()
var _at := 0.0
var _cases := PackedStringArray()
var _case := 0
var _back: Array[Callable] = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	var v := Vector3(float(p[0]), float(p[1]), float(p[2]))
	if v.y >= 0.0 and v.y < 3.0:
		v.y += Land.height(v.x, v.z)
	return v

func _init() -> void:
	_cases = ("nothing," + _env("CASES", "")).split(",", false)
	for v in _env("VIEWS", "spawn:-24,1.7,34:-34,4,0").split(";", false):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])

func _initialize() -> void:
	var ty := _env("TY", "0") == "1"
	var stage := Stage.new()
	stage.set("_level", 4)
	stage.set("_typhoon", ty)
	root.add_child(stage)
	stage._build_materials()
	var nav := NavigationRegion3D.new()
	stage.add_child(nav)
	stage._navregion = nav
	var art := Art.new(stage, nav, FortKit.new(nav), ty)
	var env := art.air()
	stage._grade(env)
	env.tonemap_exposure *= float(_env("LIFT", "1"))
	if _env("FLAT", "0") == "1":
		Build.props(env, {fog_enabled = false, volumetric_fog_enabled = false, ambient_light_energy = 2.4})
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	current_scene = stage
	for part in _env("PARTS", "land,building,convoy,stop,trees,storm").split(","):
		if (part == "storm" and not ty) or not art.has_method(part):
			continue
		var t0 := Time.get_ticks_msec()
		art.call(part)
		print("BENCH %s in %d ms" % [part, Time.get_ticks_msec() - t0])
	art.snowed(4 if ty else int(_env("STORM", "0")))
	_wound(art.kit)
	var t1 := Time.get_ticks_msec()
	art.done()
	print("BENCH laid down in %d ms" % (Time.get_ticks_msec() - t1))
	_art = art
	if _env("BACK", "0") == "1":
		_backs(stage)
	_cam = Camera3D.new()
	_cam.fov = float(_env("FOV", "64"))
	_you = Node3D.new()
	_you.add_to_group("player")
	stage.add_child(_you)
	_you.add_child(_cam)
	_cam.current = true
	_aim(0)
	if _env("FLAT", "0") != "1":
		stage._world_env = we
		stage._add_storm()
	for s in _env("SET", "").split(";", false):
		env.set(s.get_slice(":", 0), float(s.get_slice(":", 1)))
	_corners(stage)
	_aim(0)
	if _env("HIFI", "0") == "1":
		stage.set("_world_env", we)
		stage._render_quality(true)
		stage._hifi_scene(true)
	else:
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Engine.max_fps = 0
	_t = -float(_env("WAIT", "1"))

# Every shader there that draws one side of a thing, made to draw the other in magenta.
func _backs(stage: Node) -> void:
	var made := {}
	for m: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or mat.shader == null or made.has(mat):
				continue
			made[mat] = true
			var code := mat.shader.code
			if code.contains("cull_disabled") or code.contains("cull_front") or not code.contains("void fragment() {"):
				continue
			code = code.replace("#include \"", "#include \"res://scripts/").replace("res://scripts/res://", "res://")
			code = code.replace("render_mode ", "render_mode cull_disabled, ") if code.contains("render_mode ") else code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
			# (the end of fragment(): its own closing brace)
			var at := code.find("void fragment() {") + 17
			var deep := 1
			while deep > 0:
				deep += 1 if code[at] == "{" else (-1 if code[at] == "}" else 0)
				at += 1
			code = code.insert(at - 1, "\tif (!FRONT_FACING) { ALBEDO = vec3(0.0); EMISSION = vec3(3.0, 0.0, 3.0); }\n")
			var sh := Shader.new()
			sh.code = code
			mat.shader = sh
	print("BENCH ", made.size(), " materials show their backs")

# Every triangle laid whose face looks the other way from its normals, by what it is made of.
func _wound(kit: RefCounted) -> void:
	var bad := {}
	var by := {}
	var all := 0
	for key: Vector3i in kit.bins:
		var b: RefCounted = kit.bins[key]
		all += b.i.size() / 3
		for q in range(0, b.i.size(), 3):
			var kd := "%d/%d" % [key.x, int(b.u[b.i[q]].x + 0.5)]
			by[kd] = int(by.get(kd, 0)) + 1
			var i0: int = b.i[q]
			var i1: int = b.i[q + 1]
			var i2: int = b.i[q + 2]
			var g: Vector3 = (b.v[i2] - b.v[i0]).cross(b.v[i1] - b.v[i0])
			if g.length() > 0.0004 and g.dot(b.n[i0] + b.n[i1] + b.n[i2]) < 0.0:
				if not bad.has(kd):
					bad[kd] = [0, b.v[i0]]
				bad[kd][0] += 1
	print("BENCH %dk triangles laid; wound wrong: %s" % [all / 1000, str(bad)])
	var ks := by.keys()
	ks.sort_custom(func(p: String, q: String) -> bool: return int(by[p]) > int(by[q]))
	print("BENCH of them (material/kind): ", ", ".join(ks.slice(0, 12).map(func(p: String) -> String: return "%s %dk" % [p, int(by[p]) / 1000])))

func _aim(i: int) -> void:
	_i = i
	_hold = 0
	_at = 0.0
	_gpu.clear()
	_you.position = (_views[i][1] as Vector3) - Vector3(0.0, 1.7, 0.0)
	_cam.look_at_from_position(_views[i][1], _views[i][2])

# The dark corners every map has (main.gd `_build_hud`).
func _corners(stage: Node) -> void:
	var g := Gradient.new()
	g.set_offset(0, 0.45)
	g.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	g.set_offset(1, 1.0)
	g.set_color(1, Color(0.0, 0.0, 0.0, 0.55))
	var t := GradientTexture2D.new()
	Build.props(t, {gradient = g, fill = GradientTexture2D.FILL_RADIAL, fill_from = Vector2(0.5, 0.5), fill_to = Vector2(0.5, 0.0), width = 256, height = 256})
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := CanvasLayer.new()
	stage.add_child(l)
	l.add_child(r)

func _process(delta: float) -> bool:
	_t += delta
	if _t < 0.0:
		_aim(0)          # (nothing is in the tree yet while _initialize runs)
		return false
	_hold += 1
	_at += delta
	var hold := float(_env("COST", "0"))
	if _hold > 10 and _at > hold * 0.6:
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	if _hold < 16 or _at < hold:
		return false
	var cost := 0.0
	for g in _gpu:
		cost += g / float(_gpu.size())
	var im := root.get_texture().get_image()
	im.save_png("res://tools/probes/out/hb_%s.png" % _views[_i][0])
	var small := im.duplicate() as Image
	small.resize(32, 20, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for y in 20:
		for x in 32:
			sum += small.get_pixel(x, y).get_luminance()
	print("BENCH %s  gpu %.2f ms, %dk triangles, %d draws, mean %.3f" % [_views[_i][0], cost, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), sum / 640.0])
	if _i + 1 < _views.size():
		_aim(_i + 1)
		return false
	_case += 1
	if _case < _cases.size():
		_cut(_case)
		_aim(0)
		return false
	_art.let_go()
	return true

# What the picture costs without one thing (CASES).
func _cut(i: int) -> void:
	for f: Callable in _back:
		f.call()
	_back.clear()
	var env: Environment = (current_scene.get("_world_env") as WorldEnvironment).environment
	var put := func(o: Object, p: String, v: Variant) -> void:
		var was: Variant = o.get(p)
		_back.append(func() -> void: o.set(p, was))
		o.set(p, v)
	print("BENCH -- without ", _cases[i])
	for c: String in (_cases[i] as String).split("+"):
		match c:
			"vol": put.call(env, "volumetric_fog_enabled", false)
			"ao": put.call(env, "ssao_enabled", false)
			"glow": put.call(env, "glow_enabled", false)
			"aolow", "aoleast":
				RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if c == "aolow" else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 1, 30.0, 60.0)
				_back.append(func() -> void: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0))
			"shade":
				for l: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
					if l.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
						put.call(l, "visible", false)
			"near", "mid", "far":
				for l: GeometryInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
					if (c == "near" and l.visibility_range_begin == 0.0 and l.visibility_range_end > 20.0) or (c == "mid" and l.visibility_range_begin > 20.0 and l.visibility_range_begin < 50.0) or (c == "far" and l.visibility_range_end == 0.0):
						put.call(l, "visible", false)
			"sky": put.call(env, "background_mode", Environment.BG_COLOR)
			"soft", "shadow", "two":
				for l: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
					if c == "soft":
						put.call(l, "light_angular_distance", 0.0)
					elif c == "two":
						put.call(l, "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
					else:
						put.call(l, "shadow_enabled", false)
			"lamps":
				for l: Light3D in root.find_children("*", "OmniLight3D", true, false) + root.find_children("*", "SpotLight3D", true, false):
					put.call(l, "visible", false)
			"particles":
				for l: Node3D in root.find_children("*", "GPUParticles3D", true, false) + root.find_children("*", "CPUParticles3D", true, false):
					put.call(l, "visible", false)
			"aurora":
				for l: Node3D in get_nodes_in_group("aurora"):
					put.call(l, "visible", false)
			_:
				# (a shader by its file's name: everything drawn with it)
				for l: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
					var mesh: Mesh = null
					if l is MeshInstance3D:
						mesh = (l as MeshInstance3D).mesh
					elif l is MultiMeshInstance3D:
						mesh = (l as MultiMeshInstance3D).multimesh.mesh
					for s in (mesh.get_surface_count() if mesh != null else 0):
						var m := mesh.surface_get_material(s)
						if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.get_file().begins_with(c):
							put.call(l, "visible", false)
							break
