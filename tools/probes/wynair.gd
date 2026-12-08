extends SceneTree
# Wynard's aerials (headless), in the Auditorium's open house floor (LVL 5): set
# trials, each with him at W (default 1,0,-3) facing you GAP m down the room.
#   CASE=sky     you jump in front of him (GAP default 6.5): the rising cut
#   CASE=bound   you stand GAP (default 8) off and he starts a combination:
#                the leaping cut
#   CASE=spring  he is put mid-lunge at the room's east wall with you GAP
#                (default 7) along it: the spring off the wall
#   CASE=leap    you stand GAP (default 16) off: the leap, its somersault, the
#                plunge (UP=y puts you that high, on whatever is there)
# HOT=1 stims him; N trials (default 4). Every change of his state and flight
# phase with his height and yours, every hit you take, and per trial whether
# he got off the ground, how high, and what it cost you. You cannot die.
var _t0 := 0
var _m: Node
var _w: Node3D
var _p: Node3D
var _case := "sky"
var _n := 4
var _gap := 0.0
var _wat := Vector3(1.0, 0.0, -3.0)
var _held := {}
var _hp_prev := -1.0
var _trial := -1
var _phase := ""
var _pt := 0.0
var _ready_t := 0.0
var _last := ""
var _top := -99.0
var _taken := 0.0
var _hits := 0
var _airborne := false
var _jump_f := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 5)
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "wynard")
	ms.set("_debug_run", true)
	if OS.get_environment("CASE") != "":
		_case = OS.get_environment("CASE")
	if OS.get_environment("N") != "":
		_n = int(OS.get_environment("N"))
	_gap = {"sky": 6.5, "bound": 8.0, "spring": 7.0, "leap": 16.0}.get(_case, 6.0)
	if OS.get_environment("GAP") != "":
		_gap = float(OS.get_environment("GAP"))
	if OS.get_environment("W") != "":
		var w := OS.get_environment("W").split(",")
		_wat = Vector3(float(w[0]), float(w[1]), float(w[2]))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _hold(action: String, on: bool) -> void:
	if bool(_held.get(action, false)) == on:
		return
	_held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)

func _tag() -> String:
	var st := str(_w.get("_state"))
	if st == "skyward":
		st += "/%d" % int(_w.get("_sky_phase"))
	if bool(_w.get("_air")):
		st += " air"
	if st.begins_with("swing") and bool(_w.get("_bound")):
		st += " bound"
	return st

func _process(d: float) -> bool:
	if not is_instance_valid(_m):
		quit()
		return true
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	for b in get_nodes_in_group("bots"):
		if not b.get("is_boss") and not b.is_queued_for_deletion():
			b.queue_free()
		elif _w == null and b.get("is_boss"):
			_w = b
			_ready_t = _s()
	if _w == null:
		if _s() > 12.0:
			print("WAIR no Wynard")
			quit()
			return true
		return false
	var hp := float(_p.get("_hp"))
	var dmg := maxf(0.0, _hp_prev - hp) if _hp_prev >= 0.0 else 0.0
	_p.set("_hp", _p.get("_hp_max"))
	_hp_prev = float(_p.get("_hp_max"))
	if _s() - _ready_t < 2.5:
		return false
	_pt += d
	if _trial < 0 or (_phase == "go" and _pt > 4.0):
		if _trial >= 0:
			print("WAIR trial %d  off the ground %s, top %.2f m over his start, hits %d, taken %.0f" % [_trial, str(_airborne), _top - _wat.y, _hits, _taken])
		_trial += 1
		if _trial >= _n:
			quit()
			return true
		_phase = "set"
		_pt = 0.0
	if _phase == "set":
		var pp := _wat + Vector3(0.0, 0.1, _gap)
		var ww := _wat
		if _case == "spring":
			ww = Vector3(10.0, _wat.y, _wat.z)
			pp = Vector3(10.0, _wat.y + 0.1, _wat.z + _gap)
		if _case == "leap" and OS.get_environment("UP") != "":
			pp.y = float(OS.get_environment("UP"))
		_w.global_position = ww + Vector3(0.0, 0.05, 0.0)
		_w.set("velocity", Vector3.ZERO)
		_w.rotation.y = PI
		_p.global_position = pp
		_p.set("velocity", Vector3.ZERO)
		_p.call("force_look", _w.global_position + Vector3(0.0, 1.3, 0.0))
		for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
			_hold(a, false)
		if _pt > 0.5:
			_w.set("_hot", OS.get_environment("HOT") == "1")
			_w.set("_rallied", true)
			_w.set("_rally_due", false)
			_w.set("_wind_cd", 99.0)
			_w.set("_far_t", 0.0)
			_w.set("_behind_t", 0.0)
			_w.set("_pvel", Vector3.ZERO)
			_w.set("_pprev", Vector3.ZERO)
			_w.set("_sky_cd", 0.0 if _case == "sky" else 99.0)
			_w.set("_leap_cd", 0.0 if _case == "leap" else 99.0)
			_w.set("_cleave_cd", 99.0)
			_w.call("_enter_stalk")
			_w.set("_open_t", 99.0)
			match _case:
				"bound":
					_w.call("_begin_combo", false)
				"spring":
					# mid-lunge, running east at the wall, you along it to his north
					_w.rotation.y = -PI * 0.5
					_w.call("_set_state", "rush")
					_w.set("_rush_dir", Vector3.RIGHT)
					_w.set("_spring", true)
					_w.set("_turn_back", false)
					_w.set("_in", 0.3)
			_phase = "go"
			_pt = 0.0
			_last = ""
			_top = -99.0
			_taken = 0.0
			_hits = 0
			_airborne = false
			_jump_f = 0
		return false
	# ---- under way ----
	if _case == "sky":
		_jump_f += 1
		_hold("jump", _jump_f > 2 and _jump_f < 14)
	if _case == "spring" and str(_w.get("_state")) == "rush":
		_w.set("_rush_dir", Vector3.RIGHT)     # (held at the wall: the probe's lunge, not his aim)
	var tag := _tag()
	if bool(_w.get("_air")) or str(_w.get("_state")) == "skyward":
		_airborne = _airborne or bool(_w.get("_air"))
		_top = maxf(_top, _w.global_position.y)
	if tag != _last:
		print("WAIR %6.2f  %-18s he at %s, you at %s (on floor %s)" % [_pt, tag, _w.global_position, _p.global_position, str((_p as CharacterBody3D).is_on_floor())])
		_last = tag
	if dmg > 0.01:
		_hits += 1
		_taken += dmg
		print("WAIR %6.2f  HIT %.0f in %s, you at %s" % [_pt, dmg, tag, _p.global_position])
	_p.call("force_look", _w.global_position + Vector3(0.0, 1.3, 0.0))
	return false
