extends SceneTree
# C4 as a rocket jump, measured (headless; LVL default 8, open sand): you stand
# still, a charge is set down behind you at each distance in DISTS (default
# 0.3, 2.5, 5) and set off; it prints how high it threw you, how far along,
# how fast it left you, and how long you were up. HOLD=1: holding W through it.
# KIND=grenade: one of your launcher's rounds going off there instead.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _dists: PackedStringArray
var _i := 0
var _phase := 0
var _f := 0
var _start := Vector3.ZERO
var _peak := 0.0
var _base_y := 0.0          # (where you stood as it went off: the spawn hangs a metre over the sand)
var _left := 0.0
var _air := 0
var _c: Node3D

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_dists = _env("DISTS", "0.3,2.5,5").split(",")

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _physics_process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if float(Time.get_ticks_msec() - _t0) / 1000.0 < 7.0:
		return false
	_p.set("_hp", 9999.0)
	_f += 1
	var back := _p.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	match _phase:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_phase = 1
			_f = 0
		1:
			# stood still, then the charge set down behind
			if _f == 1:
				if _start == Vector3.ZERO:
					_start = _p.global_position
				_p.global_position = _start
				_p.velocity = Vector3.ZERO
			if _f == 30 and _env("KIND", "") != "grenade":
				var C4: GDScript = load("res://scripts/c4.gd")
				_c = C4.new()
				current_scene.add_child(_c)
				_c.call("throw", _start + back * float(_dists[_i]) + Vector3(0, 0.6, 0), Vector3(0, -2.0, 0), _p)
			if _f == 70:
				if _env("HOLD", "") != "":
					_act("move_fwd", true)
				if _env("KIND", "") == "grenade":
					var Gr: GDScript = load("res://scripts/grenade.gd")
					var g: Node3D = Gr.new()
					current_scene.add_child(g)
					g.call("setup", _p.global_position + back * float(_dists[_i]) + Vector3(0, 0.15, 0), Vector3.DOWN, _p, 1.0)
					g.call("_explode")
				else:
					_c.call("detonate")
				_base_y = _p.global_position.y
				_peak = 0.0
				_left = 0.0
				_air = 0
				_phase = 2
				_f = 0
		2:
			var rise := _p.global_position.y - _base_y
			_peak = maxf(_peak, rise)
			if _f == 2:
				_left = _p.velocity.length()
			if not _p.is_on_floor():
				_air += 1
			if _f > 6 and _p.is_on_floor() or _f > 300:
				var along := Vector2(_p.global_position.x - _start.x, _p.global_position.z - _start.z).length()
				print("C4JUMP charge %s m behind%s: up %.1f m, landed %.1f m along, left at %.1f m/s, %.2f s in the air" % [_dists[_i],
					" (holding W)" if _env("HOLD", "") != "" else "", _peak, along, _left, float(_air) / 60.0])
				_act("move_fwd", false)
				_i += 1
				if _i >= _dists.size():
					quit()
					return true
				_phase = 1
				_f = 0
	return false
