extends SceneTree
# The GPU's time a frame from several places on one map, one boot for the lot
# (windowed: run with --resolution 1920x1080 --disable-vsync and nothing else
# running). LVL, VIEWS=name:x,y,z:tx,ty,tz;... as pview.gd's (CW=1 on the
# Causeway: s,a,y), STORM=n, HIFI=0 or 1 (default 0), SECS a view (default 2),
# FOV (default 64, the game's). The garrison is cleared and the frame uncapped.
# Prints each view's GPU and render-thread time, objects, triangles and draw
# calls, then the mean. CASES=no_ssr,... measures the lot again with each one
# thing changed (_case) and prints what it saved, mean against mean: base first
# and again last, to see how far the machine wandered.
var _t0 := 0
var _phase := 0
var _views: Array = []
var _i := 0
var _cam: Camera3D
var _sum := 0.0
var _cpu := 0.0
var _n := 0
var _all := 0.0
var _cases: PackedStringArray = []
var _k := 0
var _base := 0.0
var _undo: Array[Callable] = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	if _env("CW", "") == "1":
		var m: Script = load("res://scripts/main.gd")
		return m.call("mire_pt", float(p[0]), float(m.call("cw_off", float(p[0]))) + float(p[1]), float(p[2]))
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	if OS.get_environment("HIFI") == "":
		OS.set_environment("HIFI", "0")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "10")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	if _env("STORM", "") != "":
		ms.set("_storm", int(_env("STORM", "0")))
	if _env("CASES", "") != "":
		_cases = ("base," + _env("CASES", "") + ",base").split(",")
	for v in _env("VIEWS", "").split(";", false):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var vrid := get_root().get_viewport_rid()
	match _phase:
		0:
			if t < 5.0 or get_first_node_in_group("player") == null:
				return false
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			var p := get_first_node_in_group("player") as Node3D
			p.set_physics_process(false)
			p.set_process_input(false)
			Engine.max_fps = 0
			RenderingServer.viewport_set_measure_render_time(vrid, true)
			_cam = Camera3D.new()
			_cam.fov = float(_env("FOV", "64"))
			current_scene.add_child(_cam)
			_phase = 1
			_t0 = Time.get_ticks_msec()
			_look()
		1:
			if t < (2.5 if _i == 0 else 0.8):
				return false
			_phase = 2
			_t0 = Time.get_ticks_msec()
		2:
			_sum += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
			_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vrid)
			_n += 1
			if t < float(_env("SECS", "2")):
				return false
			var RS := RenderingServer
			if _cases.is_empty():
				print("VIEWCOST L%s hifi %s %-10s gpu %.2f ms  render cpu %.2f ms  objects %d  triangles %dk  draws %d" % [_env("LVL", "10"), _env("HIFI", "0"), _views[_i][0], _sum / _n, _cpu / _n,
					RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			_all += _sum / _n
			_sum = 0.0
			_cpu = 0.0
			_n = 0
			_i += 1
			if _i >= _views.size() and not _cases.is_empty():
				var mean := _all / _views.size()
				if _k == 0:
					_base = mean
				print("VIEWCOST %-12s mean %.2f ms  (%+.2f)" % [_cases[_k], mean, mean - _base])
				for u in _undo:
					u.call()
				_undo.clear()
				_all = 0.0
				_i = 0
				_k += 1
				if _k >= _cases.size():
					quit()
					return true
				_case(_cases[_k])
				_phase = 1
				_t0 = Time.get_ticks_msec()
				_look()
				return false
			if _i >= _views.size():
				print("VIEWCOST mean gpu %.2f ms over %d views; video memory %d MB" % [_all / _views.size(), _views.size(), RS.get_rendering_info(RS.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
				quit()
				return true
			_phase = 1
			_t0 = Time.get_ticks_msec()
			_look()
	return false

func _look() -> void:
	_cam.global_position = _views[_i][1]
	_cam.look_at(_views[_i][2], Vector3.UP)
	_cam.current = true

# One thing changed, and how to put it back.
func _set_(o: Object, p: String, v: Variant) -> void:
	var was: Variant = o.get(p)
	o.set(p, v)
	_undo.append(func() -> void:
		if is_instance_valid(o):
			o.set(p, was))

func _case(c: String) -> void:
	var we: WorldEnvironment = current_scene.get("_world_env")
	var env: Environment = we.environment
	match c:
		"base": pass
		"no_ssr": _set_(env, "ssr_enabled", false)
		"ssr_96": _set_(env, "ssr_max_steps", 96)
		"ssr_48": _set_(env, "ssr_max_steps", 48)
		"ssr_low": 
			RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW)
			_undo.append(func() -> void: RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_MEDIUM))
		"no_vfog": _set_(env, "volumetric_fog_enabled", false)
		"no_ssao": _set_(env, "ssao_enabled", false)
		"no_glow": _set_(env, "glow_enabled", false)
		"no_probes":
			for n in current_scene.find_children("*", "ReflectionProbe", true, false):
				_set_(n, "visible", false)
		"no_lamps", "lamps_noshadow", "no_sun", "sun_noshadow":
			for n in current_scene.find_children("*", "Light3D", true, false):
				if (n is DirectionalLight3D) == ("sun" in c):
					_set_(n, "visible" if c.begins_with("no_") else "shadow_enabled", false)
		"sun_hard", "sun_ortho", "sun_near":     # (its shadow's edge hard, one map of it in place of two or four, half its reach)
			for n in current_scene.find_children("*", "DirectionalLight3D", true, false):
				match c:
					"sun_hard": _set_(n, "light_angular_distance", 0.0)
					"sun_ortho": _set_(n, "directional_shadow_mode", DirectionalLight3D.SHADOW_ORTHOGONAL)
					"sun_near": _set_(n, "directional_shadow_max_distance", n.directional_shadow_max_distance * 0.5)
		"lamps_short":                         # (every lamp's reach four fifths of what it is)
			for n in current_scene.find_children("*", "OmniLight3D", true, false):
				_set_(n, "omni_range", n.omni_range * 0.8)
		"no_mesh":
			for n in current_scene.find_children("*", "GeometryInstance3D", true, false):
				_set_(n, "visible", false)
		"flat":                                # (every surface a plain grey: what the shaders cost)
			var m := StandardMaterial3D.new()
			for n in current_scene.find_children("*", "MeshInstance3D", true, false):
				_set_(n, "material_override", m)
		_: print("VIEWCOST no such case: ", c)
