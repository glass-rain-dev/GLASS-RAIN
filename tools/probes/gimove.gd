extends SceneTree
# The light as you run (windowed: --resolution 1280x720): boots LVL (default 1,
# the Catacombs) with the garrison cleared, holds a camera at A looking toward
# B until the picture settles (WAIT s), then flies it from A to B at SPEED m/s
# (default 9, your run) and photographs it at each of SHOTS (seconds into the
# run, default 2,4) and once more WAIT s after it stops at B. For the global
# illumination (SDFGI), whose boxes follow the camera and fill in as it moves:
# run with HIFI=1, and HF_SDFGI=0 to compare. A, B as x,y,z (default the west
# tunnel, T6). Files out/gimove_<TAG>_<n>.png (TAG default "run").
var _t0 := 0
var _cam: Camera3D
var _phase := 0
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _shots: Array = []
var _n := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	_a = _v3(_env("A", "-51,1.7,40"))
	_b = _v3(_env("B", "-53.5,1.7,-30"))
	for s in _env("SHOTS", "2,4").split(","):
		_shots.append(float(s))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "1")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _snap() -> void:
	_n += 1
	get_root().get_texture().get_image().save_png("res://tools/probes/out/gimove_%s_%d.png" % [_env("TAG", "run"), _n])

func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	match _phase:
		0:
			if get_first_node_in_group("player") == null:
				return false
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			(get_first_node_in_group("player") as Node).set_physics_process(false)
			_cam = Camera3D.new()
			get_root().add_child(_cam)
			_cam.look_at_from_position(_a, _b, Vector3.UP)
			_cam.current = true
			_t0 = now
			_phase = 1
		1:
			if now - _t0 < int(float(_env("WAIT", "4")) * 1000.0):
				return false
			_snap()
			_t0 = now
			_phase = 2
		2:
			var t := float(now - _t0) / 1000.0
			var span := _a.distance_to(_b)
			var k := minf(t * float(_env("SPEED", "9")) / span, 1.0)
			_cam.look_at_from_position(_a.lerp(_b, k), _b + (_b - _a), Vector3.UP)
			if not _shots.is_empty() and t >= float(_shots[0]):
				_shots.pop_front()
				_snap()
			if k >= 1.0:
				_t0 = now
				_phase = 3
		3:
			if now - _t0 < int(float(_env("WAIT", "4")) * 1000.0):
				return false
			_snap()
			print("GIMOVE %d pictures, out/gimove_%s_*.png" % [_n, _env("TAG", "run")])
			quit()
			return true
	return false
