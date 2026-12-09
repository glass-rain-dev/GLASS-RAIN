extends SceneTree
# The Bad Man's swat, by a hit only (env MODE): set him charging at you in the
# open and swing at him.
#  far:    swing as he starts the charge, landing while he is still well out of reach: no stun
#  flurry: swing once he is on you, flurrying: it lands, he is stunned, the blow is a swat's
#  timed:  swing as he comes, timed to land as he arrives (his charge is 49.5 m/s)
#  calm:   he stands waiting 2 m in front of you and you hit him: no stun, the
#          flurry at once (since 2026-11-17). (Set 2 m off you he is inside his
#          trigger range and charges: this case no longer sets up.)
#  let:    no swing: the charge reaches you and its whole flurry lands, and
#          the taunt comes as he goes (one)
#  pb:     his point-blank answer started outright (badman.gd _point_blank): its
#          three strikes land, and no taunt comes with them (tagyou.gd)
# Each prints how many taunts came (tagyou.gd: only when a charge's whole
# flurry lands; far: 1, flurry, timed and pb: 0).
var _t0 := 0
var _m: Node
var _b: Node3D
var _step := 0
var _mark := 0.0
var _mode := ""
var _hp0 := 0.0
var _swung := false
var _log := []
var _tags := 0      # his taunts put up (tagyou.gd: a charge's flurry landed whole, never one stopped short or the point-blank answer)
func _init() -> void:
	_mode = OS.get_environment("MODE")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	node_added.connect(func(n: Node) -> void:
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("tagyou.gd"):
			_tags += 1)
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
				if _mode == "pb":
					var f0 := -p.global_basis.z
					f0.y = 0.0
					_b.global_position = p.global_position + f0.normalized() * 2.0
					_b.call("_point_blank")
				elif _mode == "calm":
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
			if _mode == "pb" and t - _mark > 1.5:
				print("SWAT pb: now %s; flurry strikes landed %d; taunts %d" % [str(_b.get("_state")), int(_b.get("_hit_n")), _tags])
				quit()
			if _mode == "let" and t - _mark > 5.0:
				print("SWAT let: now %s; flurry strikes landed %d; taunts %d" % [st, int(_b.get("_hit_n")), _tags])
				quit()
			if _swung and t - _mark > 0.6:
				print("SWAT %s: %s -> now %s; he lost %.0f (a plain melee is 70, a swat 210); flurry strikes landed %d; taunts %d" % [_mode, str(_log), str(_b.get("_state")), _hp0 - float(_b.get("_hp")), int(_b.get("_hit_n")), _tags])
				quit()
			elif t - _mark > 8.0:
				print("SWAT %s: never swung (state %s, %.1f m)" % [_mode, st, dist]); quit()
	return false
