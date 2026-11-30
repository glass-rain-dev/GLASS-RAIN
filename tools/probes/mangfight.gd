extends SceneTree
# A Mangler in a fight (env LVL map, MODE still|strafe, SECS, KILL_AT seconds
# after which the player pours DPS into it): placed 14 m off, the garrison gone.
# Logs its states, every blow and what it did to you (damage, how far you were
# thrown), where it was stuck, and its death: drops, the level's count.
var _t0 := 0
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _g: Node3D
var _mode := "still"
var _secs := 60.0
var _kill_at := 40.0
var _dps := 300.0
var _last := ""
var _hits := 0
var _taken := 0.0
var _held := {}
var _side := 0
var _side_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _hit_t := 0.0
var _prev_hp := 150.0
var _dead_logged := false
var _start := 0.0

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	_ms.set("_stage", 2)
	_ms.set("_dbg_boss", "none")
	_ms.set("_debug_run", true)
	_mode = OS.get_environment("MODE") if OS.get_environment("MODE") != "" else "still"
	_secs = float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 60.0
	_kill_at = float(OS.get_environment("KILL_AT")) if OS.get_environment("KILL_AT") != "" else 40.0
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

func _process(d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _s() < 6.0:
		return false
	if _g == null and not has_meta("made"):
		set_meta("made", true)
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var fwd := -_p.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		_g = CharacterBody3D.new()
		_g.set_script(load("res://scripts/mangler.gd"))
		_m.add_child(_g)
		_g.global_position = _p.global_position + fwd * 14.0 + Vector3(0.0, 1.0, 0.0)
		_m.set("_bots_alive", 1)
		_start = _s()
		_last_pos = _g.global_position
		print("MANGF on map %d, mode %s: it is %.1f m off" % [int(_ms.get("_level")), _mode, _g.global_position.distance_to(_p.global_position)])
		return false
	var t := _s() - _start
	# the player
	var hp := float(_p.get("_hp"))
	if hp < _prev_hp - 0.1:
		_hits += 1
		_taken += _prev_hp - hp
		var v := _p.velocity
		print("MANGF %5.1f  hit for %.0f during %s, thrown at %.1f m/s (up %.1f), %.1f m from it" % [t, _prev_hp - hp, _last, Vector2(v.x, v.z).length(), v.y, Vector2(_p.global_position.x - _g.global_position.x, _p.global_position.z - _g.global_position.z).length() if is_instance_valid(_g) else 0.0])
	_p.set("_hp", 150.0)
	_prev_hp = 150.0
	if _mode == "strafe":
		_side_t -= d
		if _side_t <= 0.0:
			_side_t = randf_range(0.8, 1.6)
			_side = 1 - _side
		_hold("sprint", true)
		_hold("move_left", _side == 0)
		_hold("move_right", _side == 1)
	if not is_instance_valid(_g):
		if not _dead_logged:
			print("MANGF it is gone")
		quit()
		return true
	var st := str(_g.get("_state"))
	if st != _last:
		print("MANGF %5.1f  %s -> %s  (%.1f m off, stoop %.2f, hp %.0f)" % [t, _last, st, Vector2(_p.global_position.x - _g.global_position.x, _p.global_position.z - _g.global_position.z).length(), float(_g.get("_stoop")), float(_g.get("_hp"))])
		_last = st
	if st == "hunt" and Vector2(_p.global_position.x - _g.global_position.x, _p.global_position.z - _g.global_position.z).length() > 7.0:
		if _g.global_position.distance_to(_last_pos) < 0.02:
			_stuck_t += d
			if _stuck_t > 2.0:
				print("MANGF %5.1f  STUCK at %s" % [t, _g.global_position])
				_stuck_t = -5.0
		else:
			_stuck_t = maxf(0.0, _stuck_t)
	_last_pos = _g.global_position
	if t > _kill_at and not bool(_g.get("_dead")):
		_hit_t -= d
		if _hit_t <= 0.0:
			_hit_t = 0.1
			_g.call("take_damage", _dps * 0.1, _g.global_position + Vector3(0.0, 2.0, 0.0))
	if bool(_g.get("_dead")) and not _dead_logged:
		_dead_logged = true
		var drops := 0
		for c in current_scene.get_children():
			if c.get_script() != null and (str(c.get_script().resource_path).ends_with("pickup.gd") or str(c.get_script().resource_path).ends_with("healthkit.gd")):
				drops += 1
		print("MANGF %5.1f  dead: %d hits on you for %.0f; drops on the ground %d; the level counts %d left, cleared %s" % [t, _hits, _taken, drops, int(_m.get("_bots_alive")), _m.get("_cleared")])
	if t > _secs:
		print("MANGF time up: %d hits for %.0f" % [_hits, _taken])
		quit()
		return true
	return false
