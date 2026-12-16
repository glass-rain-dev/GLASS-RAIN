extends SceneTree
# A runner as you meet him (windowed: --resolution 1280x720): boots LVL
# (default 0) at stage STG (default 6), makes you unkillable, and waits for a
# runner to come within NEAR m (default 10); then photographs him from your eye
# at the game's field of view (out/runnerview_<n>.png, SHOTS of them a second
# apart, default 3) and prints, each time, his scale, how high his head stands
# over his feet, how far off he is and what he is doing. For "the runners are
# tiny" (2026-11-22).
var _t0 := 0
var _m: Node
var _n := 0
var _next := 0.0
var _cam: Camera3D
var _pending := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", int(_env("STG", "6")))
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _pending > 0:
		_pending -= 1
		if _pending == 0:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/runnerview_%d.png" % _n)
			if _n >= int(_env("SHOTS", "3")):
				quit()
				return true
		return false
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 1.0e9)
	if t > 120.0:
		print("RVIEW no runner came within reach in 120 s (%d pictures)" % _n)
		quit()
		return true
	if t < _next:
		return false
	var eye := p.global_position + Vector3(0.0, 1.6, 0.0)
	var best: Node3D = null
	var bd := float(_env("NEAR", "10"))
	for b in get_nodes_in_group("bots"):
		if b.get("is_runner") == true and not bool(b.get("_dead")):
			var d := (b as Node3D).global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				best = b
	if best == null:
		return false
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = preload("res://scripts/player.gd").FOV
		get_root().add_child(_cam)
		_cam.make_current()
	_cam.global_position = eye
	_cam.look_at(best.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	var sk: Skeleton3D = best.get("_sk")
	var hh := -1.0
	if sk != null:
		hh = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin.y - best.global_position.y
	_n += 1
	_next = t + 1.0
	_pending = 3          # (the picture two frames on, once the camera has drawn from there)
	print("RVIEW %d: scale %.2f, head %.2f m over his feet, %.1f m off, state %s, ready %.2f" % [_n, float(best.get("_scale")), hh, bd,
		str(best.get("_state")), float(best.get("_ready_amt"))])
	return false
