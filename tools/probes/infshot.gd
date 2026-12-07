extends SceneTree
# THE HOST's raised as you meet them (windowed): boots LVL (default 8, open
# ground), clears the garrison, sets down three infested (a rifleman, a
# marksman, an elite: none of them runners) AWAY (default 14) m before you,
# keeps you unkillable and counts what they take off you; every half second
# each one's distance and health; at SHOT (default 1.2) s a picture from your
# eye to out/infshot.png. Ends at SECS (default 8). BRUTE=1: a brute in the
# marksman's place (2026-12-06: he charges and clubs you with the Maul; MAUL
# lines print each blow he starts and whether it landed).
var _t0 := 0
var _set := false
var _go := 0.0
var _shot := false
var _next := 0.0
var _inf: Array = []
var _lost := 0.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _f(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t < 4.0:
		return false
	var hp := float(p.get("_hp"))
	if hp < 9999.0 and _set:
		_lost += 9999.0 - hp
	p.set("_hp", 9999.0)
	if not _set:
		_set = true
		_go = t
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var g := get_first_node_in_group("game")
		var fwd := -p.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var side := Vector3(fwd.z, 0.0, -fwd.x)
		var away := _f("AWAY", 14.0)
		var before := get_nodes_in_group("bots").size()
		# (pos, brute, -, runner, gargoyle, warden, sniper, signaller, artillery, drowned, infested, elite)
		g.call("_spawn_bot", p.global_position + fwd * away + Vector3.UP * 0.5, false, false, false, false, false, false, false, false, false, true, false)
		g.call("_spawn_bot", p.global_position + fwd * away + side * 3.0 + Vector3.UP * 0.5, OS.get_environment("BRUTE") == "1", false, false, false, false, OS.get_environment("BRUTE") != "1", false, false, false, true, false)
		g.call("_spawn_bot", p.global_position + fwd * away - side * 3.0 + Vector3.UP * 0.5, false, false, false, false, false, false, false, false, false, true, true)
		for b in get_nodes_in_group("infested"):
			_inf.append(b)
		print("INFSHOT %d infested set down %.0f m off (bots before %d)" % [_inf.size(), away, before])
		return false
	var rt := t - _go
	if rt >= _next:
		_next = rt + 0.5
		var line := "INFSHOT %4.1f s lost %4.0f |" % [rt, _lost]
		for b in _inf:
			if is_instance_valid(b):
				var kind := "brute" if b.get("is_brute") else "sniper" if b.get("is_sniper") else ("elite" if b.get("is_elite") else "rifle")
				line += " %s %4.1f m hp %5.0f/%5.0f rush %s%s |" % [kind, (b as Node3D).global_position.distance_to(p.global_position), float(b.get("_hp")), float(b.get("_hp_max")), str(b.get("_rush")),
					(" maul %.2f" % float(b.get("_maul_t"))) if b.get("is_brute") else ""]
		print(line)
	if not _shot and rt >= _f("SHOT", 1.2) and DisplayServer.get_name() != "headless":
		_shot = true
		get_root().get_texture().get_image().save_png("res://tools/probes/out/infshot.png")
	if rt >= _f("SECS", 8.0):
		print("INFSHOT done: lost %.0f in %.0f s" % [_lost, rt])
		quit()
		return true
	return false
