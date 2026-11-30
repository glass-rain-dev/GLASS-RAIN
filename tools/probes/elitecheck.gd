extends SceneTree
# The elite soldier, checked (headless): boots map LVL (default 0), clears the
# garrison, stands one elite AWAY (default 22) metres in front of you and one
# rifleman beside him, keeps you alive, and for SECS (default 16) logs every
# round each fires with its time, so the bursts, the beat between them and the
# reload can be read off (and any burst cut short, with why). Then it hits each in the body and in the head with
# 40 and prints what it cost him (the elite's helm: x1.1; a rifleman: x1.5),
# and prints main's elite share wave by wave.
var _t0 := 0
var _m: Node
var _e: Node
var _r: Node
var _p: Node3D
var _er := -1
var _rr := -1
var _bl := 0
var _start := -1.0
var _shots := {"elite": [], "rifle": []}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		if now < 6.0:
			return false
		_p = get_first_node_in_group("player") as Node3D
		if _p == null:
			return false                 # (a slow map: still booting)
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		f = f.normalized()
		var at := _p.global_position + f * float(_env("AWAY", "22"))
		var side := f.cross(Vector3.UP).normalized()
		_m.call("_spawn_bot", at, false, false, false, false, false, false, false, false, false, false, true)
		_m.call("_spawn_bot", at + side * 4.0, false)
		return false
	if _e == null:
		for b in get_nodes_in_group("bots"):
			if b.is_queued_for_deletion():
				continue
			if b.get("is_elite") == true:
				_e = b
			else:
				_r = b
		if _e == null or _r == null:
			return false
		_start = now
		print("ELITE hp %.0f scale %.2f mag %d | rifleman hp %.0f mag %d" % [float(_e.get("_hp")), float(_e.get("_scale")), int(_e.get("_rounds")),
			float(_r.get("_hp")), int(_r.get("_rounds"))])
		_er = int(_e.get("_rounds"))
		_rr = int(_r.get("_rounds"))
		return false
	_p.set("_hp", 150.0)
	var t := now - _start
	var er := int(_e.get("_rounds"))
	var rr := int(_r.get("_rounds"))
	if er < _er:
		(_shots["elite"] as Array).append(t)
	elif er > _er:
		print("ELITE  %6.2f  reloaded" % t)
	if rr < _rr:
		(_shots["rifle"] as Array).append(t)
	var bl := int(_e.get("_burst_left"))
	if bl == 0 and _bl > 0 and er == _er:
		print("ELITE  %6.2f  burst cut short with %d to go: sees you %s, staggered %s, reloading %s" % [t, _bl, str(_e.get("_can_see")),
			str(float(_e.get("_stagger_t")) > 0.0), str(float(_e.get("_reload_t")) >= 0.0)])
	_bl = bl
	_er = er
	_rr = rr
	if t < float(_env("SECS", "16")):
		return false
	for k: String in _shots:
		var line := ""
		var prev := -10.0
		for x: float in _shots[k]:
			line += ("  |  %.2f" if x - prev > 0.4 else " %.2f") % x
			prev = x
		print("%s fired %d: %s" % [k.to_upper(), (_shots[k] as Array).size(), line])
	for pair in [["elite", _e], ["rifle", _r]]:
		var b := pair[1] as Node3D
		var sc := float(b.get("_scale"))
		var h0 := float(b.get("_hp"))
		b.call("take_damage", 40.0, b.global_position + Vector3(0.0, 1.1 * sc, 0.0))
		var h1 := float(b.get("_hp"))
		b.call("take_damage", 40.0, b.global_position + Vector3(0.0, 1.7 * sc, 0.0))
		var h2 := float(b.get("_hp"))
		print("%s: 40 to the body cost %.1f, 40 to the head cost %.1f" % [str(pair[0]).to_upper(), h0 - h1, h1 - h2])
	var ms: Script = load("res://scripts/main.gd")
	var shares := ""
	for w in range(11, 26):
		shares += " %d:%.0f%%" % [w, float(ms.call("elite_share", w)) * 100.0]
	print("ELITE share by wave:" + shares)
	quit()
	return true
