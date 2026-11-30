extends SceneTree
# The Bad Man's swat, by a hit only (env MODE): set him charging at you in the
# open and swing at him.
#  far:    swing as he starts the charge, landing while he is still well out of reach: no stun
#  flurry: swing once he is on you, flurrying: it lands, he is stunned, the blow is a swat's
#  timed:  swing as he comes, timed to land as he arrives (his charge is 49.5 m/s)
#  calm:   he stands waiting 2 m in front of you and you hit him: no stun, the
#          flurry at once (since 2026-11-17)
var _t0 := 0
var _m: Node
var _b: Node3D
var _step := 0
var _mark := 0.0
var _mode := ""
var _hp0 := 0.0
var _swung := false
var _log := []
func _init() -> void:
	_mode = OS.get_environment("MODE")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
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
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var st := str(_b.get("_state"))
	match _step:
		0:
			if t > 9.0 and st == "hiding":
				for n in get_nodes_in_group("bots"):
					if n != _b:
						(n as Node).queue_free()
				p.set_process_input(false)
				if _mode == "calm":
					var f := -p.global_basis.z
					f.y = 0.0
					_b.global_position = p.global_position + f.normalized() * 2.0
				else:
					_b.call("_begin_charge")
				_hp0 = float(_b.get("_hp"))
				_mark = t
				_step = 1
		1:
			p.call("force_look", _b.global_position + Vector3(0.0, 1.6, 0.0))
			var dist := Vector2(_b.global_position.x - p.global_position.x, _b.global_position.z - p.global_position.z).length()
			var go := false
			if _mode == "far" and st == "charging" and dist > 14.0:
				go = true
			elif _mode == "calm" and st == "hiding" and t - _mark > 0.3:
				go = true
			elif _mode == "flurry" and st == "flurry":
				go = true
			elif _mode == "timed" and st == "charging" and dist < float(OS.get_environment("DIST")):
				go = true
			if go and not _swung:
				_swung = true
				_log.append("swung at %.1f m (%s)" % [dist, st])
				_act("melee", true)
				_act("melee", false)
				_mark = t
			if _swung and t - _mark > 0.6:
				print("SWAT %s: %s -> now %s; he lost %.0f (a plain melee is 70, a swat 210); flurry strikes landed %d" % [_mode, str(_log), str(_b.get("_state")), _hp0 - float(_b.get("_hp")), int(_b.get("_hit_n"))])
				quit()
			elif t - _mark > 8.0:
				print("SWAT %s: never swung (state %s, %.1f m)" % [_mode, st, dist]); quit()
	return false
