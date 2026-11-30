extends SceneTree
# The Behemoth fought through: env LVL map, DPS (damage a second put into its
# hull), MODE strafe|still (strafe: sprinting left and right in turn), DRONES=kill
# (its drones removed as they come, so only its own fire counts). The player
# can't die (health reset every tick, the damage logged). Prints per life: how
# long, damage taken (total, a second, worst second), its attacks seen; then
# the death: how long the fall, where it hit, and whether the stage cleared.
var _t0 := 0
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _b: Node
var _dps := 300.0
var _mode := "strafe"
var _kill_drones := false
var _started := false
var _stage := -1
var _st0 := 0.0
var _taken := 0.0
var _window: Array = []
var _worst := 0.0
var _hit_t := 0.0
var _side := 0
var _side_t := 0.0
var _seen := {}
var _last_state := ""
var _last_mode := ""
var _last_beam := ""
var _death_t := 0.0
var _drones := 0
var _held := {}
var _frames := 0
var _slow := 0
var _slow_mine := 0
var _canary: Array = []

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	_ms.set("_stage", 5)
	_ms.set("_dbg_boss", "behemoth")
	_ms.set("_debug_run", true)
	_ms.set("_owned", {"pistol": true})
	_ms.set("_upgrades", {})
	_dps = float(OS.get_environment("DPS")) if OS.get_environment("DPS") != "" else 300.0
	_mode = OS.get_environment("MODE") if OS.get_environment("MODE") != "" else "strafe"
	_kill_drones = OS.get_environment("DRONES") == "kill"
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

func _report() -> void:
	var secs := _s() - _st0
	print("BEHE life %d fps %.0f (%d frames over 33 ms, %d of them with the machine running normally)" % [_stage + 1, float(_frames) / maxf(_s() - _st0, 0.01), _slow, _slow_mine])
	_frames = 0
	_slow = 0
	_slow_mine = 0
	print("BEHE life %d: %.1f s; you took %.0f (%.1f a second, worst second %.0f); seen %s; drones let out %d" % [_stage + 1, secs, _taken, _taken / maxf(secs, 0.01), _worst, _seen, _drones])
	_taken = 0.0
	_worst = 0.0
	_window = []
	_seen = {}
	_drones = 0

func _process(d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _s() < 6.0:
		return false
	if not _started:
		for c in _m.get_children():
			if c.get("is_boss") != null and str(c.get_script().resource_path).ends_with("behemoth.gd"):
				_b = c
		if _b == null:
			print("BEHE no behemoth")
			quit()
			return true
		_started = true
		_stage = 0
		_st0 = _s()
		print("BEHE fight on (map %d, %.0f dps into it, %s)" % [int(_ms.get("_level")), _dps, _mode])
	_frames += 1
	# a fixed loop, timed: when the machine itself is in a slow patch it runs long too
	var c0 := Time.get_ticks_usec()
	var acc := 0.0
	for k in 20000:
		acc += sin(float(k) * 0.001)
	var cus := float(Time.get_ticks_usec() - c0)
	_canary.append(cus)
	if _canary.size() > 600:
		_canary.pop_front()
	var sorted := _canary.duplicate()
	sorted.sort()
	var med: float = sorted[sorted.size() / 2]
	if d > 0.033:
		_slow += 1
		if cus < med * 2.5:
			_slow_mine += 1
	# the player: unkillable, strafing
	var hp := float(_p.get("_hp"))
	var lost := maxf(0.0, 150.0 - hp)
	_p.set("_hp", 150.0)
	_taken += lost
	_window.append([_s(), lost])
	while not _window.is_empty() and _s() - float(_window[0][0]) > 1.0:
		_window.pop_front()
	var w := 0.0
	for e in _window:
		w += float(e[1])
	_worst = maxf(_worst, w)
	if _mode == "strafe":
		_side_t -= d
		if _side_t <= 0.0:
			_side_t = randf_range(0.8, 1.6)
			_side = 1 - _side
		_hold("sprint", true)
		_hold("move_left", _side == 0)
		_hold("move_right", _side == 1)
	# the drones
	for g in get_nodes_in_group("bots"):
		if g != _b and bool(g.get("is_gargoyle")) and not g.has_meta("seen"):
			g.set_meta("seen", true)
			_drones += 1
		if _kill_drones and g != _b and bool(g.get("is_gargoyle")):
			g.queue_free()
	if not is_instance_valid(_b):
		print("BEHE the wreck is gone %.1f s after the killing blow; stage cleared %s" % [_s() - _death_t, _m.get("_cleared")])
		quit()
		return true
	var st := str(_b.get("_state"))
	var md := str(_b.get("_mode"))
	var bm := str(_b.get("_beam"))
	if st != _last_state:
		_last_state = st
		if st == "trans":
			_report()
			_stage = int(_b.get("_stage"))
			print("BEHE  -> transition into life %d (%s)" % [_stage + 1, _b.get("NAMES")[_stage]])
		elif st == "fight" and _stage > 0:
			_st0 = _s()
		elif st == "dying":
			_report()
			_death_t = _s()
			print("BEHE  -> dying at %s (alt over the player %.0f m)" % [_b.global_position, (_b as Node3D).global_position.y - _p.global_position.y])
	if md != _last_mode:
		_last_mode = md
		if md == "run":
			_seen["run"] = int(_seen.get("run", 0)) + 1
	if bm != _last_beam:
		_last_beam = bm
		if bm == "fire":
			_seen["beam"] = int(_seen.get("beam", 0)) + 1
	var vt := float(_b.get("_volley_t"))
	if vt > float(_b.get("VOLLEY_CD")[int(_b.get("_stage"))]) - d * 1.5 and st == "fight":
		var key := "missiles" if not bool(_b.get("_missile_next")) and int(_b.get("_stage")) >= 1 else "shells"
		_seen[key] = int(_seen.get(key, 0)) + 1
	if OS.get_environment("FIRES") == "off" and is_instance_valid(_b):
		for p in _b.find_children("*", "CPUParticles3D", true, false):
			(p as CPUParticles3D).emitting = false
	# put rounds into it
	if st == "fight":
		_hit_t -= d
		if _hit_t <= 0.0:
			_hit_t = 0.1
			_b.call("take_damage", _dps * 0.1, (_b as Node3D).global_position)
	if _s() > 240.0:
		print("BEHE timed out: state %s life %d hp %.0f" % [st, int(_b.get("_stage")) + 1, float(_b.get("_hp"))])
		quit()
		return true
	return false
