extends SceneTree
# The GPU's time a frame from several places on one map, one boot for the lot
# (windowed: run with --resolution 1920x1080 --disable-vsync and nothing else
# running). LVL, VIEWS=name:x,y,z:tx,ty,tz;... as pview.gd's (CW=1 on the
# Causeway: s,a,y), STORM=n, HIFI=0 or 1 (default 0), SECS a view (default 2),
# FOV (default 64, the game's). The garrison is cleared and the frame uncapped.
# Prints each view's GPU and render-thread time, objects, triangles and draw
# calls, then the mean.
var _t0 := 0
var _phase := 0
var _views: Array = []
var _i := 0
var _cam: Camera3D
var _sum := 0.0
var _cpu := 0.0
var _n := 0
var _all := 0.0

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
			print("VIEWCOST L%s hifi %s %-10s gpu %.2f ms  render cpu %.2f ms  objects %d  triangles %dk  draws %d" % [_env("LVL", "10"), _env("HIFI", "0"), _views[_i][0], _sum / _n, _cpu / _n,
				RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			_all += _sum / _n
			_sum = 0.0
			_cpu = 0.0
			_n = 0
			_i += 1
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
