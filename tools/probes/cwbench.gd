extends SceneTree
# The Causeway's pieces on a bare stage, up in seconds, under its own sky and
# light (windowed): WHAT=tree (SEED, H, BROKEN=1, LEAFY=0; its three distances
# side by side), reeds (each clump, near and far), sheet (the leaf sheet as it
# is), lumps, cars, rig, none; EYE, LOOK, FOV, WY the water's
# height (-9: none), RAIN; out/cw_<TAG>.png.
const Kit = preload("res://scripts/causeway_kit.gd")
const Marsh = preload("res://scripts/marsh_kit.gd")
const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")
var _t := 0
var _done := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _mat(path: String, more := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	if _env("SUB", "") != "" and path.contains(_env("SUB", "").get_slice("|", 0)):
		# (SUB=part of a shader's name|text|what to put for it)
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("#include \"caus", "#include \"res://scripts/caus").replace("#include \"marsh", "#include \"res://scripts/marsh").replace(_env("SUB", "").get_slice("|", 1), _env("SUB", "").get_slice("|", 2))
		m.shader = sh
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("relief", Marsh.relief())
	m.set_shader_parameter("waterline", float(_env("WY", "-9")))
	m.set_shader_parameter("rain", float(_env("RAIN", "0")))
	m.set_shader_parameter("ground", _ground)
	m.set_shader_parameter("ground_at", Vector4(-50, -50, 100, 100))
	for k: String in more:
		m.set_shader_parameter(k, more[k])
	return m

var _ground: ImageTexture

func _init() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 800))
	call_deferred("_go")

func _go() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	im.fill(Color(1, 1, 0, 0))
	_ground = ImageTexture.create_from_image(im)
	var sun := DirectionalLight3D.new()
	Build.props(sun, {rotation = Vector3(deg_to_rad(-15.0), deg_to_rad(float(_env("SUN", "325"))), 0.0), light_color = Color(0.86, 0.88, 0.94), light_energy = 1.15, shadow_enabled = true,
		light_angular_distance = 2.0, directional_shadow_max_distance = 90.0})
	root.add_child(sun)
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/marsh_sky.gdshader")
	sky.sky_material = sm
	var env := Environment.new()
	Build.props(env, {background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.4, 0.48, 0.6), ambient_light_energy = 1.0, tonemap_mode = Environment.TONE_MAPPER_AGX, tonemap_exposure = 1.3,
		ssao_enabled = true, ssr_enabled = true, ssr_max_steps = int(_env("STEPS", "96")), ssr_fade_in = float(_env("FADEIN", "0.1")), ssr_fade_out = float(_env("FADEOUT", "2.0")), ssr_depth_tolerance = float(_env("TOL", "0.5")), glow_enabled = true})
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var t0 := Time.get_ticks_usec()
	Marsh.relief()
	Marsh.ripple()
	var t1 := Time.get_ticks_usec()
	Marsh.leaf_sheet()
	var t2 := Time.get_ticks_usec()
	print("CWBENCH relief and ripple %.0f ms, leaf sheet %.0f ms" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	var bark := _mat("res://scripts/marsh_bark.gdshader")
	var leaf := _mat("res://scripts/marsh_leaf.gdshader", {"sheet": Marsh.leaf_sheet()})
	var reed := _mat("res://scripts/marsh_reed.gdshader")
	var kit := Kit.new()
	kit.mats = {Kit.CONC: _mat("res://scripts/causeway_concrete.gdshader"), Kit.ROAD: _mat("res://scripts/causeway_road.gdshader"),
		Kit.STEEL: _mat("res://scripts/causeway_steel.gdshader"), Kit.EARTH: _mat("res://scripts/causeway_earth.gdshader")}
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	pm.material = _mat("res://scripts/marsh_water.gdshader", {"ripple": Marsh.ripple()}) if _env("GROUND", "water") == "water" else _mat("res://scripts/causeway_earth.gdshader")
	ground.mesh = pm
	ground.position.y = maxf(float(_env("WY", "0")), 0.0)
	root.add_child(ground)
	match _env("WHAT", "tree"):
		"tree":
			var a := Time.get_ticks_usec()
			var p := Marsh.cypress_plan(int(_env("SEED", "900")), float(_env("H", "20")), _env("LEAFY", "1") == "1", _env("BROKEN", "0") == "1")
			for k in 3:
				var b := Time.get_ticks_usec()
				var m := Marsh.cypress(p, k, bark, leaf)
				var tris := 0
				for s in m.get_surface_count():
					tris += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				print("CWBENCH tree at %d: %d triangles, %.1f ms (the plan %.1f)" % [k, tris, (Time.get_ticks_usec() - b) / 1000.0, (b - a) / 1000.0])
				var mi := MeshInstance3D.new()
				mi.mesh = m
				mi.position = Vector3(float(k) * float(_env("APART", "14")), 0, 0)
				root.add_child(mi)
		"reeds":
			for k in 5:
				for f in 2:
					var m := Marsh.clump(70 + k, [30, 26, 34, 24, 40][k], [1.75, 1.6, 1.9, 1.8, 0.75][k], [0.34, 0.4, 0.3, 0.34, 0.3][k], [0, 2, 0, 3, 0][k], f == 1, reed)
					print("CWBENCH clump %d %s: %d triangles" % [k, "far" if f == 1 else "near", (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3])
					var mi := MeshInstance3D.new()
					mi.mesh = m
					mi.position = Vector3(float(k) * 1.6, 0, float(f) * 2.4)
					root.add_child(mi)
		"sheet":
			(Marsh.leaf_sheet().get_image()).save_png("res://tools/probes/out/cw_sheet_raw.png")
			var ri := Marsh.relief().get_image()
			ri.save_png("res://tools/probes/out/cw_relief_raw.png")
			quit()
			return
		"lumps":
			for k in Kit.LUMPS:
				kit.lump(Vector3(1.0, 0.7, 0.9), Transform3D(Basis(Vector3.UP, float(k)), Vector3(float(k % 5) * 1.5, 0.4, float(k / 5) * 1.5)), k, 1.0, fmod(float(k) * 0.37, 1.0))
			kit.of(2)
			kit.box(Kit.CONC, Vector3(2.0, 2.0, 2.0), Transform3D(Basis.IDENTITY, Vector3(-3, 1, 0)), 0.03)
			kit.of(4)
			kit.cyl(Kit.CONC, 0.8, 0.8, 5.0, Transform3D(Basis.IDENTITY, Vector3(-3, 2.5, 4)), 28)
			for k in 11:
				kit.of(float(k), 0.4)
				kit.col = [Color(0.35, 0.42, 0.45), Color(0.6, 0.62, 0.62), Color(0.5, 0.5, 0.5), Color.WHITE, Color.WHITE, Color(0.7, 0.7, 0.7), Color.WHITE, Color(0.12, 0.25, 0.35), Color(0.9, 0.4, 0.05), Color(0.2, 0.2, 0.2), Color(0.3, 0.25, 0.2)][k]
				kit.box(Kit.STEEL, Vector3(0.8, 0.8, 0.8), Transform3D(Basis(Vector3.UP, 0.4), Vector3(float(k) * 1.1 - 2.0, 0.4, 7.0)), 0.03)
				kit.cyl(Kit.STEEL, 0.05, 0.05, 1.2, Transform3D(Basis.IDENTITY, Vector3(float(k) * 1.1 - 2.0, 1.4, 7.0)), 10)
		"cars", "rig":
			var cars = load("res://scripts/causeway_cars.gd").new(kit)
			if _env("WHAT", "") == "rig":
				cars.trailer(Transform3D(Basis.IDENTITY, Vector3(0, 0, -4)))
				cars.tractor(Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
			else:
				for k in 6:
					cars.car(Transform3D(Basis(Vector3.UP, 0.5), Vector3(float(k % 3) * 5.0 - 5.0, 0.0, float(k / 3) * -6.0)), {"kind": k % 3, "paint": [Color(0.5, 0.5, 0.47), Color(0.13, 0.2, 0.3), Color(0.42, 0.13, 0.1)][k % 3], "gone": 0.3, "glass": 0.6, "burnt": k == 3, "seed": k})
	kit.col = Color.WHITE
	kit.commit(root)
	var cam := Camera3D.new()
	cam.fov = float(_env("FOV", "50"))
	root.add_child(cam)
	cam.global_position = _v3(_env("EYE", "0,1.7,12"))
	cam.look_at(_v3(_env("LOOK", "0,3,0")), Vector3.UP)
	cam.current = true
	_t = Time.get_ticks_msec()
	_done = true

func _process(_d: float) -> bool:
	if _done and Time.get_ticks_msec() - _t > int(_env("WAIT", "1200")):
		get_root().get_texture().get_image().save_png("res://tools/probes/out/cw_%s.png" % _env("TAG", _env("WHAT", "tree")))
		quit()
		return true
	return false
