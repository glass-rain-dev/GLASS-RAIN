extends SceneTree
# THE RAIN in a fight (env LVL map, SECS, DPS: damage a second poured into him
# while he is solid, as if you were hitting him; POD=1 to arrive by pod).
# The player stands still and is kept alive; what he takes is tallied per
# attack. Logs every change of state, every attack, what each did to you, the
# phase break, the hail and its gaps, his men (how many come up, and what
# they are), his death and what main did.
var _t0 := 0
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _b: Node
var _secs := 120.0
var _dps := 0.0
var _last_st := ""
var _last_atk := ""
var _prev_hp := 150.0
var _taken := {}
var _start := -1.0
var _solid_t := 0.0
var _seen_dead := false
var _frames := 0
var _slow := 0
var _worst := 0.0
var _last_ms := 0
var _men := 0

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	_ms.set("_stage", 24)
	_ms.set("_dbg_boss", "rain")
	_ms.set("_debug_run", true)
	if OS.get_environment("POD") == "1":
		_ms.set("_pod_arriving", true)
	_secs = float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 120.0
	_dps = float(OS.get_environment("DPS")) if OS.get_environment("DPS") != "" else 0.0
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(d: float) -> bool:
	var now := Time.get_ticks_msec()
	if _last_ms > 0 and _start >= 0.0:
		var dt := now - _last_ms
		_frames += 1
		if dt > 40:
			_slow += 1
		_worst = maxf(_worst, float(dt))
	_last_ms = now
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _b == null and _start < 0.0:      # (a freed boss reads as null too: once found, never look again, or the clock below is never reached)
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		if _b != null:
			_start = _s()
			print("RF map %d: THE RAIN at %s, you at %s" % [int(_ms.get("_level")), str((_b as Node3D).global_position.snapped(Vector3.ONE * 0.1)), str(_p.global_position.snapped(Vector3.ONE * 0.1))])
		return false
	var t := _s() - _start
	# the player: kept alive, what he takes tallied by what was going on
	var hp := float(_p.get("_hp"))
	if hp < _prev_hp - 0.1:
		var what := str(_b.get("_atk")) if is_instance_valid(_b) else "?"
		var dmg := _prev_hp - hp
		_taken[what] = float(_taken.get(what, 0.0)) + dmg
		print("RF %6.2f  you took %.1f (%s, %s)" % [t, dmg, what, str(_b.get("_st")) if is_instance_valid(_b) else "?"])
	_p.set("_hp", 150.0)
	_prev_hp = 150.0
	if not is_instance_valid(_b):
		if not _seen_dead:
			_seen_dead = true
			print("RF %6.2f  he is gone (freed)" % t)
		if t > _secs:
			_end(t)
			return true
		return false
	var st := str(_b.get("_st"))
	if OS.get_environment("PH2") == "1" and int(_b.get("_ph")) == 0 and st == "drift":
		_b.call("_break")
		st = "break"
	var atk := str(_b.get("_atk"))
	if st != _last_st or (st == "tell" and atk != _last_atk):
		var extra := ""
		if st == "tell":
			extra = " %s" % atk
			if atk == "hail":
				extra += " gaps %s" % str((_b.get("_gaps") as Array).map(func(g): return int((g as Vector3).distance_to(_p.global_position))))
		print("RF %6.2f  %s -> %s%s | his hp %.0f (phase %d) | %.1f m from you | drowned %d | solid %s" % [t, _last_st, st, extra,
			float(_b.get("_hp")), int(_b.get("_ph")) + 1, (_b as Node3D).global_position.distance_to(_p.global_position),
			get_nodes_in_group("drowned").filter(func(x): return not bool(x.get("_dead"))).size(), str(_b.get("_solid"))])
		_last_st = st
		_last_atk = atk
	# his men, each time more come up: how many, and what they are
	var men: Array = get_nodes_in_group("drowned").filter(func(x): return not bool(x.get("_dead")))
	if men.size() > _men:
		var kinds := {}
		for b in men:
			var k := "elite" if b.get("is_elite") == true else ("runner" if b.get("is_runner") == true else "rifle")
			kinds[k] = int(kinds.get(k, 0)) + 1
		print("RF %6.2f  his men up: %d alive %s, an elite's hp %s" % [t, men.size(), str(kinds),
			str(men.filter(func(x): return x.get("is_elite") == true).map(func(x): return int(float(x.get("_hp_max")))).slice(0, 1))])
	_men = men.size()
	# pour damage into him while he is there
	if _dps > 0.0 and bool(_b.get("_solid")):
		_solid_t += d
		var chest: Vector3 = _b.call("_chest_c")
		_b.call("take_damage", _dps * d, chest)
	if t > _secs:
		_end(t)
		return true
	return false

func _end(t: float) -> void:
	print("RF done at %.0f s: taken by attack %s; solid for %.1f s; frames %d, %d over 40 ms, worst %.0f ms; main boss_alive %s cleared %s" % [t,
		str(_taken), _solid_t, _frames, _slow, _worst, str(_m.get("_boss_alive")), str(_m.get("_cleared"))])
	quit()
