extends SceneTree
# Walk the player through the warren along nav paths (env LVL, GOALS="x,z;x,y,z;...",
# bots removed): sprint at each next path point, turning to face it. Reports each
# leg's length, time and average speed, and anywhere the player stalls (under
# 1.5 m of progress in 2 s) with where it was.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _goals: Array = []
var _gi := -1
var _path: PackedVector3Array
var _pi := 0
var _leg_t := 0.0
var _leg_len := 0.0
var _check_t := 0.0
var _check_pos := Vector3.ZERO
var _stalls := 0
var _frame := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 1)
	ms.set("_stage", 0)
	for g in OS.get_environment("GOALS").split(";"):
		var c := g.split(",")
		_goals.append(Vector3(float(c[0]), float(c[1]), float(c[2])) if c.size() == 3 else Vector3(float(c[0]), 0.5, float(c[1])))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _physics_process(d: float) -> bool:
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	if Time.get_ticks_msec() - _t0 < 7000:
		return false
	if _p == null:
		_p = get_first_node_in_group("player")
	_p.set("_hp", 9999.0)
	_frame += 1
	if _gi < 0 or _pi >= _path.size():
		if _gi >= 0:
			print("LEG %d to %s: %.0f m in %.1f s (%.1f m/s), now at %s" % [_gi, Vector3i(_goals[_gi]), _leg_len, _leg_t, _leg_len / maxf(_leg_t, 0.01), Vector3i(_p.global_position)])
		_gi += 1
		if _gi >= _goals.size():
			print("WALK done, %d stalls" % _stalls)
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			quit()
			return true
		var map := (_m as Node3D).get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, _p.global_position), NavigationServer3D.map_get_closest_point(map, _goals[_gi]), true)
		_pi = 1
		_leg_t = 0.0
		_leg_len = 0.0
		for i in range(1, _path.size()):
			_leg_len += _path[i].distance_to(_path[i - 1])
		_check_t = 0.0
		_check_pos = _p.global_position
		Input.action_press("move_fwd")
		Input.action_press("sprint")
		return false
	_leg_t += d
	var tgt := _path[_pi]
	var to := tgt - _p.global_position
	to.y = 0.0
	if to.length() < 1.0:
		_pi += 1
		return false
	_p.rotation.y = atan2(-to.x, -to.z)
	# press and release on alternate frames keeps the input registering in a probe
	if _frame % 2 == 0:
		Input.action_press("move_fwd")
		Input.action_press("sprint")
	_check_t += d
	if _check_t > 2.0:
		if _p.global_position.distance_to(_check_pos) < 1.5:
			_stalls += 1
			print("STALL near %s heading for %s" % [Vector3i(_p.global_position), Vector3i(tgt)])
			_p.global_position = tgt + Vector3(0.0, 0.3, 0.0)   # carry on past it
		_check_t = 0.0
		_check_pos = _p.global_position
	return false
