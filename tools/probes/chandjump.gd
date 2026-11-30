extends SceneTree
# Can you jump onto the Cathedral's chandeliers (headless)? Boots the Cathedral,
# clears it, stands you on the triforium level with the chandelier at Z
# (default -15.6: the nave's second from the crossing, north side of it), facing
# it, and sprints you at it, jumping as you reach the parapet and again at the
# top of the arc (JX: the x it jumps at, default 23.6, two metres short of
# the parapet; VY: how fast you are falling when you jump again, default 0.5,
# the top of the arc). Prints where you came down and whether you are stood on it.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _phase := 0
var _f := 0
var _z := -15.6
var _land := -1.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 9)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	if OS.get_environment("Z") != "":
		_z = float(OS.get_environment("Z"))

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _physics_process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if Time.get_ticks_msec() - _t0 < 6000:
		return false
	_f += 1
	match _phase:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_p.set("_hp", 99999.0)
			_p.global_position = Vector3(25.7, 21.5, _z)
			_p.rotation.y = PI * 0.5             # (facing -x: out over the nave)
			if OS.get_environment("DROP") != "":
				_p.global_position = Vector3(0.5, 18.5, _z)   # (DROP=1: simply dropped onto it from 2 m)
				_phase = 4
				_f = 7
				return false
			_phase = 1
			_f = 0
		1:
			if _f > 20:
				_act("move_fwd", true)
				_act("sprint", true)
				_phase = 2
		2:
			if _f < 3:
				_p.velocity = Vector3(-16.4, 0.0, 0.0)   # (at a sprint already: a run along the passage turned out over the nave)
			if _p.global_position.x < float(OS.get_environment("JX") if OS.get_environment("JX") != "" else "23.6"):
				_p.velocity.y = 9.4                   # (a jump: the player's JUMP_VEL, set straight: a pressed jump was not always taken)
				_phase = 3
				_f = 0
		3:
			if _f == 4:
				_act("jump", false)
			if _f > 6 and _p.velocity.y < float(OS.get_environment("VY") if OS.get_environment("VY") != "" else "0.5"):
				_p.velocity.y = 9.4
				_phase = 4
				_f = 0
			elif _f > 6 and _p.is_on_floor():          # (down before the second jump: on whatever that was)
				_act("move_fwd", false)
				_act("sprint", false)
				_phase = 5
				_f = 0
		4:
			if OS.get_environment("TRACE") != "" and _f % 3 == 0:
				print("CHAND trace f%d %s v %s" % [_f, str(_p.global_position.snapped(Vector3.ONE * 0.1)), str(_p.velocity.snapped(Vector3.ONE * 0.1))])
			if _f == 4:
				_act("jump", false)
			if _f == int(OS.get_environment("LET") if OS.get_environment("LET") != "" else "9999"):
				_act("move_fwd", false)               # (LET: let go of forward this many frames after the second jump)
				_act("sprint", false)
			if _f > 6 and _p.is_on_floor() or _p.global_position.y < 2.0 or _f > 240:
				_act("move_fwd", false)
				_act("sprint", false)
				_land = _p.global_position.y
				_phase = 5
				_f = 0
		5:
			if _f > 40:
				var at := _p.global_position
				print("CHAND came down at %s, on the floor %s; stood on the chandelier: %s" % [str(at.snapped(Vector3.ONE * 0.1)), str(_p.is_on_floor()),
					str(absf(at.y - 16.25) < 0.6 and Vector2(at.x, at.z - _z).length() < 1.9)])
				quit()
				return true
	return false
