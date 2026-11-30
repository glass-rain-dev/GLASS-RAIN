extends SceneTree
# This patch's checks (env MODE):
#  bridge: the Crucible, sprinting from the floor onto the +x bridge: how far
#          you get, and where you were held up; the wardens' spawn heights.
#  brute:  the Penthouse, a brute in the hall, you in the library behind two
#          doors: does he come through to you?
var _t0 := 0
var _m: Node
var _mode := ""
var _step := 0
var _mark := 0.0
var _b: Node3D
var _best := 99.0
var _stall := ""
var _last_x := 0.0

func _fx() -> float:
	return float(OS.get_environment("FROMX")) if OS.get_environment("FROMX") != "" else 25.0
func _dir() -> float:
	return -1.0 if OS.get_environment("DIR") == "-1" else 1.0
func _init() -> void:
	_mode = OS.get_environment("MODE")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 5 if _mode == "bridge" else 6)
	ms.set("_stage", 10)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _act(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 9999.0)
	if _step == 0:
		if t < 9.0:
			return false
		var w := []
		for b in get_nodes_in_group("bots"):
			if b.get("is_warden") == true:
				w.append(str((b as Node3D).global_position.snapped(Vector3.ONE * 0.1)))
			if _mode == "bridge" or b.get("is_boss") != true:
				(b as Node).queue_free()
		p.set_process_input(false)
		if _mode == "bridge":
			print("CHECK wardens stood at %s" % str(w))
			p.global_position = Vector3(_fx(), 0.3, 0.0)
			p.set("velocity", Vector3.ZERO)
			p.call("force_look", Vector3(60.0 * _dir(), 1.6, 0.0))
			_last_x = _fx()
		else:
			p.global_position = Vector3(-40.0, 0.3, 14.0)
			_m.call("spawn_add", Vector3(0.0, 0.5, 20.0), "brute")
		_mark = t
		_step = 1
		return false
	if _mode == "bridge":
		p.call("force_look", Vector3(60.0 * _dir(), 1.6, 0.0))
		_act("move_fwd", true)
		_act("sprint", true)
		var x := p.global_position.x
		if (x - _last_x) * _dir() < 0.05 and _stall == "" and t - _mark > 0.3:
			_stall = "held up at x %.1f" % x
		_last_x = x
		if t - _mark > float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else t - _mark > 1.6:
			print("CHECK bridge: sprinted from x %.1f to x %.1f %s" % [_fx(), x, _stall])
			quit()
		return false
	if _b == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_brute") == true:
				_b = b
		return false
	_best = minf(_best, _b.global_position.distance_to(p.global_position))
	if int(t) != int(t - _d) and int(t) % 4 == 0:
		print("  t %.0f brute at %s vel %.1f state %s" % [t - _mark, str(_b.global_position.snapped(Vector3.ONE * 0.1)), Vector2((_b as CharacterBody3D).velocity.x, (_b as CharacterBody3D).velocity.z).length(), str(_b.get("_state"))])
	if _best < 4.0 or t - _mark > 40.0:
		print("CHECK brute: closest to you %.1f m after %.1f s (he is at %s)" % [_best, t - _mark, str(_b.global_position.snapped(Vector3.ONE * 0.1))])
		quit()
	return false
