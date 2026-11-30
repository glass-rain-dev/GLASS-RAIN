extends SceneTree
# The Bad Man's flurry, swung at as a person would (headless): starts his full
# charge at you in the open (the Homestead), waits for the flurry's first strike
# to land (your health drops), then presses melee R seconds later (default
# 0.25: a quick reaction) with your aim YAW degrees off where his strike
# wrenched it (default 0: dead on him). Nothing forces your look after that.
# Prints whether the swing broke him (stunned), what it took off him, and how
# many strikes you took first. PRE=d also swings once as he closes inside d m
# (the swat tried and missed); STRAFE=1 holds move_right from the charge on.
var _t0 := 0
var _b: Node3D
var _p: Node3D
var _step := 0
var _mark := 0.0
var _hp_p := 0.0
var _hp_b := 0.0
var _hits := 0
var _pressed := false
var _seen := ""
var _pre := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _act(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)
func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var st := str(_b.get("_state"))
	if _pressed:
		_act("melee", false)
		_pressed = false
	match _step:
		0:
			_p.set("_hp", 9999.0)
			if t > 9.0 and st == "hiding":
				for n in get_nodes_in_group("bots"):
					if n != _b:
						(n as Node).queue_free()
				_p.set_process_input(false)
				_hp_p = 9999.0
				_hp_b = float(_b.get("_hp"))
				_b.call("_begin_charge")
				_mark = t
				_step = 1
		1:
			var dist := Vector2(_b.global_position.x - _p.global_position.x, _b.global_position.z - _p.global_position.z).length()
			if _env("PRE", 0.0) > 0.0 and not _pre and dist < _env("PRE", 0.0):
				_pre = true
				_act("melee", true)
				_pressed = true
			if _env("STRAFE", 0.0) > 0.0:
				_act("move_right", true)
			var hp := float(_p.get("_hp"))
			if hp < _hp_p:
				_hits += 1
				_hp_p = hp
				if _hits == 1:
					_mark = t
					_step = 2
			elif t - _mark > 8.0:
				print("FLURRY: never reached you (%s)" % st); quit()
		2:
			var hp := float(_p.get("_hp"))
			if hp < _hp_p:
				_hits += 1
				_hp_p = hp
			if t - _mark >= _env("R", 0.25):
				_p.rotation.y += deg_to_rad(_env("YAW", 0.0))
				_act("melee", true)
				_pressed = true
				_seen = st
				_mark = t
				_step = 3
		3:
			var hp := float(_p.get("_hp"))
			if hp < _hp_p:
				_hits += 1
				_hp_p = hp
			if str(_b.get("_state")) == "stunned" or t - _mark > 0.7:
				print("FLURRY R=%.2f YAW=%.0f: pressed while %s -> %s; strikes taken %d; he lost %.0f" % [_env("R", 0.25), _env("YAW", 0.0), _seen, str(_b.get("_state")), _hits, _hp_b - float(_b.get("_hp"))])
				quit()
	return false
