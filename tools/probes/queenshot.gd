extends SceneTree
# Photos of THE HOST's second form, the queen (hostqueen.gd), windowed: env LVL
# (default 15, the Plant), AT=x,y,z where it is set down (default the nest), DIST
# how far in front of it you stand (default 6: in its whip's reach; 7 its slam,
# 20 its bile), SHOTS=s,... seconds after it has grown to photograph at (default
# 0.5), VIEWS any of front,three,side,back,wide,low,crown (default all but
# crown). The garrison is cleared and kept cleared; you cannot die. Writes
# out/queen_<view>_<s>.png.
const HostQueen = preload("res://scripts/hostqueen.gd")
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _phase := 0
var _q: CharacterBody3D
var _p: Node3D
var _cam: Camera3D
var _at := Vector3(-22.0, 0.0, -22.0)
var _dist := 6.0
var _shots: Array = []
var _views: Array = []
var _grown := -1.0
var _si := 0
var _vi := 0
var _f := 0

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	if OS.get_environment("AT") != "":
		_at = _v3(OS.get_environment("AT"))
	if OS.get_environment("DIST") != "":
		_dist = float(OS.get_environment("DIST"))
	for s in (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "0.5").split(","):
		_shots.append(float(s))
	_views = Array((OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "front,three,side,back,wide,low").split(","))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 15)
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _clear() -> void:
	for b in get_nodes_in_group("bots"):
		if b != _q:
			b.queue_free()

func _process(_d: float) -> bool:
	_p = get_first_node_in_group("player") as Node3D
	if _phase == 0:
		if _s() < 3.0 or _p == null:
			return false
		_clear()
		_q = CharacterBody3D.new()
		_q.set_script(HostQueen)
		current_scene.add_child(_q)
		_q.global_position = _at
		_p.global_position = _at + Vector3(0.0, 0.2, _dist)
		_cam = Camera3D.new()
		_cam.fov = 70.0
		current_scene.add_child(_cam)
		_phase = 1
		return false
	_clear()
	if _p != null:
		_p.set("_hp", _p.get("_hp_max"))
		_p.set_physics_process(false)
	if not is_instance_valid(_q):
		print("QSHOT it is gone")
		quit()
		return true
	if _grown < 0.0:
		if str(_q.get("_state")) != "grow":
			_grown = _s()
			print("QSHOT %.2f grown, state %s" % [_s(), str(_q.get("_state"))])
		return false
	if _si >= _shots.size():
		quit()
		return true
	if _s() - _grown < float(_shots[_si]):
		return false
	var c := _q.global_position
	var fwd := -_q.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var view: String = _views[_vi]
	var eye := c + fwd * 13.0 + Vector3(0.0, 4.0, 0.0)
	var look := c + Vector3(0.0, 3.6, 0.0)
	match view:
		"three":
			eye = c + (fwd + right).normalized() * 12.0 + Vector3(0.0, 4.0, 0.0)
		"side":
			eye = c + right * 12.0 + Vector3(0.0, 3.6, 0.0)
		"back":
			eye = c - fwd * 12.0 + Vector3(0.0, 4.5, 0.0)
		"wide":
			eye = c + (fwd * 2.0 - right).normalized() * 22.0 + Vector3(0.0, 6.0, 0.0)
		"low":
			eye = c + fwd * 6.5 + right * 1.5 + Vector3(0.0, 0.6, 0.0)
			look = c + Vector3(0.0, 4.5, 0.0)
		"crown":
			eye = c + fwd * 6.0 + Vector3(0.0, 9.0, 0.0)
			look = c + Vector3(0.0, 5.5, 0.0)
	_cam.global_position = eye
	_cam.look_at(look, Vector3.UP)
	_cam.current = true
	_f += 1
	if _f < 4:
		return false
	_f = 0
	var name := "queen_%s_%s.png" % [view, str(_shots[_si])]
	get_root().get_texture().get_image().save_png(OUT + name)
	print("QSHOT %.2f %s (state %s)" % [_s(), name, str(_q.get("_state"))])
	_vi += 1
	if _vi >= _views.size():
		_vi = 0
		_si += 1
	return false
