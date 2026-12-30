extends SceneTree
# How well Wynard's lunge and cuts find you (headless): set trials in the
# Auditorium's open house floor (LVL 5). Each trial puts him at W (default
# 1,0,-3) and you GAP m (default 12) down the room from him, both still; he
# winds up and lunges at once, and you answer as PLAYER says:
#   still   stand there
#   strafe  sprint sideways from his first tell, and keep going (steady
#           movement: what his lead is for)
#   juke    sprint sideways from his tell, then back the other way once his
#           lunge is inside JUKE m (default 8): the dodge he is built to allow
#   late    stand until his lunge is inside JUKE m, then sprint sideways
#   flee    sprint straight away from him from his first tell, and keep going
#   hop     as juke, and jump each cut as it comes down (his side cuts are
#           level sweeps: a jump clears them; the overhead and leaping cuts not)
# The adds are taken away as they come, so every hit is his; you cannot die and
# do not shoot him; HOT=1 stims him (his second phase). N trials (default 10).
# Per trial: how the lunge ended (into the cuts, ran past, into a wall), how
# far he passed you, the cuts thrown and landed; then the totals.
var _t0 := 0
var _m: Node
var _w: Node3D
var _p: Node3D
var _mode := "juke"
var _n := 10
var _gap := 12.0
var _juke := 8.0
var _wat := Vector3(1.0, 0.0, -3.0)
var _held := {}
var _hp_prev := -1.0
var _trial := -1
var _phase := ""               # "set", "go"
var _pt := 0.0                 # time in the phase
var _side := 1.0
var _flipped := false
var _rush_t := -1.0
var _end := ""
var _closest := 99.0
var _cuts := 0
var _cut_hits := 0
var _hit_prev := false
var _cut_open := 0.0
var _last := ""
var _tot := {}
var _jump_hold := 0.0
var _ready_t := 0.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 5)
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "wynard")
	ms.set("_debug_run", true)
	if OS.get_environment("PLAYER") != "":
		_mode = OS.get_environment("PLAYER")
	if OS.get_environment("N") != "":
		_n = int(OS.get_environment("N"))
	if OS.get_environment("GAP") != "":
		_gap = float(OS.get_environment("GAP"))
	if OS.get_environment("JUKE") != "":
		_juke = float(OS.get_environment("JUKE"))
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

# Press the keys that walk you along world direction `w` (the camera is on him).
func _steer(w: Vector3, sprint: bool) -> Dictionary:
	var want := {}
	var cam := get_root().get_camera_3d()
	if cam == null or w.length() < 0.01:
		return want
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var r := cam.global_transform.basis.x
	r.y = 0.0
	r = r.normalized()
	w = w.normalized()
	want["move_fwd"] = w.dot(f) > 0.38
	want["move_back"] = w.dot(f) < -0.38
	want["move_right"] = w.dot(r) > 0.38
	want["move_left"] = w.dot(r) < -0.38
	want["sprint"] = sprint
	return want

func _process(d: float) -> bool:
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	for b in get_nodes_in_group("bots"):
		if not b.get("is_boss") and not b.is_queued_for_deletion():
			b.queue_free()             # the adds: gone as they come
		elif _w == null and b.get("is_boss"):
			_w = b
			_ready_t = _s()
	if _w == null:
		if _s() > 12.0:
			print("WAIM no Wynard")
			quit()
			return true
		return false
	# the player cannot die, and every drop in health is his doing
	var hp := float(_p.get("_hp"))
	var dmg := maxf(0.0, _hp_prev - hp) if _hp_prev >= 0.0 else 0.0
	_p.set("_hp", _p.get("_hp_max"))
	_hp_prev = float(_p.get("_hp_max"))
	if _s() - _ready_t < 2.5:
		return false                   # the navmesh, the hatch
	var st := str(_w.get("_state"))
	var off := _w.global_position - _p.global_position
	off.y = 0.0
	var dist := off.length()
	_pt += d
	if _trial < 0 or (_phase == "go" and _rush_t >= 0.0 and _s() - _rush_t > 3.4 and st != "swing"):
		if _trial >= 0:
			_report()
		_trial += 1
		if _trial >= _n:
			_finish()
			return true
		_phase = "set"
		_pt = 0.0
	if _phase == "set":
		# both still, him facing you down the room
		var pp := _wat + Vector3(0.0, 0.1, _gap)
		_w.global_position = _wat + Vector3(0.0, 0.05, 0.0)
		_w.set("velocity", Vector3.ZERO)
		_w.rotation.y = 0.0 + PI      # (the model faces -Z: this points it down +Z, at you)
		_p.global_position = pp
		_p.set("velocity", Vector3.ZERO)
		_p.call("force_look", _w.global_position + Vector3(0.0, 1.3, 0.0))
		for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
			_hold(a, false)
		if _pt > 0.5:
			_w.set("_hot", OS.get_environment("HOT") == "1")
			_w.set("_rallied", true)
			_w.set("_rally_due", false)
			_w.set("_wind_cd", 0.0)
			_w.set("_leap_cd", 99.0)      # (at this range he would leap, and no trial ever end)
			_w.set("_far_t", 0.0)
			_w.set("_behind_t", 0.0)
			_w.set("_chain", 0)
			_w.set("_pvel", Vector3.ZERO)
			_w.set("_pprev", Vector3.ZERO)
			for kv in OS.get_environment("SET").split(",", false):
				_w.set(kv.get_slice(":", 0), float(kv.get_slice(":", 1)))   # a tuning, tried without editing him
			_w.call("_enter_stalk")
			_phase = "go"
			_pt = 0.0
			_side = 1.0 if _trial % 2 == 0 else -1.0    # alternate sides, so the room's clutter evens out
			_flipped = false
			_rush_t = -1.0
			_end = ""
			_closest = 99.0
			_cuts = 0
			_cut_hits = 0
			_last = "stalk"
		return false
	# ---- a trial under way ----
	if st != _last:
		if _last == "rush":
			_end = st
		if st == "rush" and _rush_t < 0.0:
			_rush_t = _s()
		if OS.get_environment("TRACE") == "1":
			print("WAIM   %6.2f  %-7s -> %-7s he at %s, you at %s, dist %.1f, his heading %s" % [_s(), _last, st, _w.global_position, _p.global_position, dist, -_w.global_transform.basis.z])
		_last = st
	if st == "rush" or (st == "swing" and _end == "swing" and _cuts == 0):
		_closest = minf(_closest, dist)
	var sh := bool(_w.get("_swing_hit")) and st == "swing"
	if sh and not _hit_prev:
		_cuts += 1
		_cut_open = 0.06
	_cut_open -= d
	if _cut_open > 0.0 and dmg > 0.01:
		_cut_hits += 1
		_cut_open = 0.0
	_hit_prev = sh
	_p.call("force_look", _w.global_position + Vector3(0.0, 1.3, 0.0))
	var away := -off.normalized() if dist > 0.01 else Vector3.BACK
	var side := Vector3(-away.z, 0.0, away.x) * _side
	var go := false
	var dir := side
	match _mode:
		"strafe":
			go = st == "wind" or st == "rush" or _rush_t >= 0.0
		"juke":
			go = st == "wind" or st == "rush" or _rush_t >= 0.0
			if st == "rush" and dist < _juke:
				_flipped = true
			if _flipped:
				dir = -side
		"late":
			if st == "rush" and dist < _juke:
				_flipped = true
			go = _flipped
		"hop":
			go = st == "wind" or st == "rush" or _rush_t >= 0.0
			if st == "rush" and dist < _juke:
				_flipped = true
			if _flipped:
				dir = -side
			if st == "swing" and not bool(_w.get("_swing_hit")):
				var due := float(_w.call("_raise_time")) + 0.09 - float(_w.get("_swing_t"))
				_jump_hold = 0.1 if due < 0.3 else _jump_hold
		"flee":
			go = st == "wind" or st == "rush" or _rush_t >= 0.0
			dir = away
	var want := _steer(dir, true) if go else {}
	_jump_hold -= d
	if _jump_hold > 0.0:
		want["jump"] = true
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
		_hold(a, bool(want.get(a, false)))
	return false

func _report() -> void:
	var e := _end if _end != "" else "none"
	print("WAIM trial %2d  side %+.0f  lunge -> %-8s closest %4.1f m  cuts %d, landed %d" % [_trial, _side, e, _closest, _cuts, _cut_hits])
	_tot[e] = int(_tot.get(e, 0)) + 1
	_tot["cuts"] = int(_tot.get("cuts", 0)) + _cuts
	_tot["landed"] = int(_tot.get("landed", 0)) + _cut_hits
	_tot["trials_hit"] = int(_tot.get("trials_hit", 0)) + (1 if _cut_hits > 0 else 0)

func _finish() -> void:
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
		Input.action_release(a)
	print("WAIM %s, hot %s, gap %.0f m, juke at %.0f m: %d trials, lunges into the cuts %d, ran past %d, into a wall %d, stopped %d; trials he drew blood %d; cuts %d, landed %d" % [
		_mode, OS.get_environment("HOT") == "1", _gap, _juke, _n, int(_tot.get("swing", 0)), int(_tot.get("recover", 0)),
		int(_tot.get("stagger", 0)), int(_tot.get("stalk", 0)), int(_tot.get("trials_hit", 0)), int(_tot.get("cuts", 0)), int(_tot.get("landed", 0))])
	quit()
