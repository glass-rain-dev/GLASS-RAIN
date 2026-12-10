extends SceneTree
# THE HOST's fight, both forms (env LVL map, default 15 the Plant; MODE
# duel|behind|kite|mid|idle, SECS cap, DPS, KILL=s a garrison man killed by its
# side every s seconds, KILLINF=s the risen nearest you killed every s seconds, POD=1, OUT=x,y,z, SHOT=1): the player is driven or placed
# per MODE, cannot die (its HP is reset, the hits counted by the boss's state),
# and "shoots" it for DPS a second while it is in sight. Logs every change of
# state, the bodies raised, the first form brought down and handed over to the
# second (hostqueen.gd), its death, the stage clearing, and it standing stuck;
# at the end what the garrison's rounds took off each form (garrison_taken).
var _t0 := 0
var _found := false        # the first form found (a freed one reads as null after)
var _m: Node
var _w: Node3D
var _p: Node3D
var _mode := "duel"
var _secs := 120.0
var _dps := 160.0
var _last := ""
var _counts := {}
var _hits := {}
var _hp_prev := -1.0
var _shot := 0.0
var _jump_t := 0.0
var _frame := 0
var _dead_t := -1.0
var _still_t := 0.0
var _still_at := Vector3.ZERO
var _stuck_logged := false
var _home := Vector3.ZERO
var _min_y := 999.0
var _max_y := -999.0
var _kill_t := 6.0
var _killinf_t := 4.0
var _shots := {}
var _shot_at := -1.0
var _shot_tag := ""
var _g1 := 0.0
var _r1 := 0
func _inf() -> String:
	var n := 0
	var a := 0
	var f := 0
	var fi := 0
	for b in get_nodes_in_group("bots"):
		if not bool(b.get("_dead")) and b != _w:
			a += 1
			if b.is_in_group("infested"):
				n += 1
			elif b.get("_foe") != null and is_instance_valid(b.get("_foe")):
				if b.get("_foe") == _w:
					f += 1
				else:
					fi += 1
	var g := float(_w.get("garrison_taken")) if _w != null and is_instance_valid(_w) else 0.0
	return "infested %d alive %d, %d at it, %d at its risen, the garrison's rounds %.0f" % [n, a, f, fi, g]
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 15)
	if OS.get_environment("POD") == "1":
		ms.set("_pod_arriving", true)     # come in by pod at the map's arrival site, as a run does
	ms.set("_stage", 19)
	ms.set("_dbg_boss", "host")
	ms.set("_debug_run", true)
	if OS.get_environment("MODE") != "":
		_mode = OS.get_environment("MODE")
	if OS.get_environment("SECS") != "":
		_secs = float(OS.get_environment("SECS"))
	if OS.get_environment("DPS") != "":
		_dps = float(OS.get_environment("DPS"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

var _held := {}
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
	_frame += 1
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	if OS.get_environment("OUT") != "" and not has_meta("out") and Time.get_ticks_msec() - _t0 > 11000:
		set_meta("out", true)
		var o := OS.get_environment("OUT").split(",")
		_p.global_position = Vector3(float(o[0]), float(o[1]), float(o[2]))   # out of the pod, into the open
	if not _found:
		for b in get_nodes_in_group("bots"):
			if b.get_script() != null and str(b.get_script().resource_path).ends_with("host.gd"):
				_w = b
		if _w == null:
			if _s() > 10.0:
				print("HOSTF no host")
				quit()
				return true
			return false
		_found = true
		_home = _w.global_position
		print("HOSTF %6.2f  start on level %s, mode %s, he is at %s, you at %s" % [_s(), OS.get_environment("LVL"), _mode, _w.global_position, _p.global_position])
	# the player cannot die: every drop in health is a hit, counted
	var hp := float(_p.get("_hp"))
	var st := str(_w.get("_state")) if is_instance_valid(_w) else "gone"
	if _hp_prev >= 0.0 and hp < _hp_prev - 0.01:
		var e: Array = _hits.get(st, [0, 0.0])
		e[0] += 1
		e[1] += _hp_prev - hp
		_hits[st] = e
	_p.set("_hp", _p.get("_hp_max"))
	_hp_prev = float(_p.get("_hp_max"))
	if not is_instance_valid(_w):
		# the first form gone: the second takes the fight (hostqueen.gd)
		var q: Node3D = null
		for b in get_nodes_in_group("bots"):
			if b.get_script() != null and str(b.get_script().resource_path).ends_with("hostqueen.gd") and not bool(b.get("_dead")):
				q = b
		if q == null:
			print("HOSTF %6.2f  it is gone (freed), no second form" % _s())
			_end()
			return true
		print("HOSTF %6.2f  STAGE 2: the queen at %s, hp %.0f (the first form's garrison share %.0f)" % [_s(), q.global_position, float(q.get("_hp")), _g1])
		_w = q
		_last = ""
		_hp_prev = -1.0
		return false
	if str(_w.get_script().resource_path).ends_with("host.gd"):
		_g1 = float(_w.get("garrison_taken"))
		_r1 = int(_w.get("raised"))
	var wpos := _w.global_position
	_min_y = minf(_min_y, wpos.y)
	_max_y = maxf(_max_y, wpos.y)
	var off := wpos - _p.global_position
	var dist := Vector2(off.x, off.z).length()
	if st != _last:
		print("HOSTF %6.2f  %-8s -> %-8s hp %5.0f  dist %5.1f  los %s  your speed %.1f" % [_s(), _last, st, float(_w.get("_hp")), dist, str(_w.get("_los")), Vector2((_p.get("velocity") as Vector3).x, (_p.get("velocity") as Vector3).z).length()])
		_counts[st] = int(_counts.get(st, 0)) + 1
		if OS.get_environment("SHOT") != "" and (st == "feed" or st == "burst" or st == "feed_back") and int(_shots.get(st, 0)) < 2:
			_shots[st] = int(_shots.get(st, 0)) + 1
			_shot_at = _s() + (0.5 if st == "feed_back" else (0.6 if st == "feed" else 1.2))
			_shot_tag = "%s%d" % [st, _shots[st]]
		if st == "feed_back" or st == "feed_out":
			print("HOSTF        %s" % _inf())
		var q := PhysicsRayQueryParameters3D.create(wpos + Vector3(0.0, 3.2, 0.0), _p.global_position + Vector3(0.0, 1.2, 0.0))
		q.exclude = [(_w as CollisionObject3D).get_rid(), (_p as CollisionObject3D).get_rid()]
		var hb2 = _w.get("_hitbox")
		if hb2 != null and is_instance_valid(hb2):
			q.exclude = q.exclude + [(hb2 as CollisionObject3D).get_rid()]
		var hr := _p.get_world_3d().direct_space_state.intersect_ray(q)
		if not hr.is_empty():
			var hc: Node = hr["collider"]
			print("HOSTF        sight blocked by %s (%s, parent %s) at %s" % [hc.name, hc.get_class(), hc.get_parent().name, hr["position"]])
		_last = st
	# stuck: walking at you and not getting anywhere
	if st == "hunt" and dist > 7.0:
		if wpos.distance_to(_still_at) < 0.3:
			_still_t += d
			if _still_t > 4.0 and not _stuck_logged:
				_stuck_logged = true
				print("HOSTF %6.2f  STUCK in stalk at %s (you at %s, %.1f m)" % [_s(), wpos, _p.global_position, dist])
		else:
			_still_t = 0.0
			_still_at = wpos
	else:
		_still_t = 0.0
		_still_at = wpos

	# ---- the player ----
	if _frame % 600 == 0:
		var pth = _w.get("_path")
		print("HOSTF %6.2f  track: it at %s, you at %s, dist %.1f, hp %.0f, path %d pts, its speed %.1f, %s" % [_s(), wpos, _p.global_position, dist, float(_w.get("_hp")), (pth as PackedVector3Array).size() if pth is PackedVector3Array else -1, Vector2((_w.get("velocity") as Vector3).x, (_w.get("velocity") as Vector3).z).length(), _inf()])
	var dead := bool(_w.get("_dead"))
	if not dead:
		_p.call("force_look", wpos + Vector3(0.0, 2.6, 0.0))
	var want := {}
	match _mode:
		"duel":
			if st == "crouch" or st == "air" or st == "wind_lash":
				want["move_right"] = true            # the dodge: sideways, flat out
				want["sprint"] = true
			elif not dead:
				want["move_fwd"] = dist > 13.0
				want["move_back"] = dist < 8.0
				want["move_left"] = true
				want["sprint"] = dist > 25.0
			_jump_t -= d
			if false:
				_jump_t = 0.5
				want["jump"] = true
		"behind":
			if not dead and st != "emerge":
				var back: Vector3 = _w.global_transform.basis.z
				back.y = 0.0
				_p.global_position = wpos + back.normalized() * 2.6 + Vector3(0.0, 0.1, 0.0)
				_p.set("velocity", Vector3.ZERO)
		"mid":
			if (dist < 15.0 or dist > 26.0) and not dead and st != "air":
				var away2 := Vector3(-off.x, 0.0, -off.z).normalized()
				var to2 := NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, wpos + away2 * 20.0)
				_p.global_position = to2 + Vector3(0.0, 0.2, 0.0)
				_p.set("velocity", Vector3.ZERO)
		"kite":
			if dist < 24.0 and not dead:
				var away := Vector3(-off.x, 0.0, -off.z).normalized()
				var to := NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, wpos + away * 32.0)
				_p.global_position = to + Vector3(0.0, 0.2, 0.0)
				_p.set("velocity", Vector3.ZERO)
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
		_hold(a, bool(want.get(a, false)))
	# ---- shooting him ----
	_shot -= d
	var clear := true
	if _shot <= 0.0:
		# (through the world only: a crowd of its risen round you is shot past, as a player aims between them)
		var sq := PhysicsRayQueryParameters3D.create(_p.global_position + Vector3(0.0, 1.5, 0.0), wpos + Vector3(0.0, 2.6, 0.0), 1)
		var skip: Array[RID] = [(_w as CollisionObject3D).get_rid(), (_p as CollisionObject3D).get_rid()]
		clear = false
		for k in 8:
			sq.exclude = skip
			var sh := _p.get_world_3d().direct_space_state.intersect_ray(sq)
			if sh.is_empty():
				clear = true
				break
			if not (sh["collider"] is CharacterBody3D):
				break
			skip.append(sh["rid"])
	if _shot <= 0.0 and not dead and st != "emerge" and clear:
		_shot = 0.2
		var chest := wpos + Vector3(0.0, 2.6, 0.0) + (-off).normalized() * 0.2
		_w.call("take_damage", _dps * 0.2, chest, _p)
	elif false:
		_shot = 0.2
		_w.call("take_damage", 5.0, wpos + Vector3(0.0, 1.0, 0.0), _p)
	if OS.get_environment("KILL") != "" and not dead:
		_kill_t -= d
		if _kill_t <= 0.0:
			_kill_t = float(OS.get_environment("KILL"))
			var bb: Node3D = null
			var bd := 1e9
			for b in get_nodes_in_group("bots"):
				if b != _w and not bool(b.get("_dead")) and not b.is_in_group("infested") and b.has_method("ally_down"):
					var dd := (b as Node3D).global_position.distance_to(wpos)
					if dd < bd:
						bd = dd
						bb = b
			if bb != null:
				for z in 60:
					if bool(bb.get("_dead")):
						break
					bb.call("take_damage", 40.0, Vector3.ZERO)
	# KILLINF=s: one of its risen nearest you put down every s seconds (you clearing them: the garrison comes in again)
	if OS.get_environment("KILLINF") != "" and not dead:
		_killinf_t -= d
		if _killinf_t <= 0.0:
			_killinf_t = float(OS.get_environment("KILLINF"))
			var ib: Node3D = null
			var idd := 1e9
			for b in get_nodes_in_group("bots"):
				if b != _w and not bool(b.get("_dead")) and b.is_in_group("infested") and b is Node3D:
					var dd := (b as Node3D).global_position.distance_to(_p.global_position)
					if dd < idd:
						idd = dd
						ib = b
			if ib != null:
				for z in 200:
					if bool(ib.get("_dead")):
						break
					ib.call("take_damage", 60.0, Vector3.ZERO)
	if _shot_at > 0.0 and _s() >= _shot_at:
		_shot_at = -1.0
		get_root().get_texture().get_image().save_png("res://tools/probes/out/hf_%s.png" % _shot_tag)
	# ---- the end ----
	if dead and _dead_t < 0.0:
		_dead_t = _s()
		print("HOSTF %6.2f  down" % _s())
	if _dead_t > 0.0 and _s() - _dead_t > 4.0:
		print("HOSTF %6.2f  stage cleared: %s, pod: %s" % [_s(), str(_m.get("_cleared")), str(_m.get("_pod_node") != null)])
		_end()
		return true
	if _s() > _secs:
		print("HOSTF %6.2f  TIME UP with him at %.0f hp in %s" % [_s(), float(_w.get("_hp")), st])
		_end()
		return true
	return false

func _end() -> void:
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "jump"]:
		Input.action_release(a)
	print("HOSTF states %s" % str(_counts))
	if is_instance_valid(_w):
		print("HOSTF raised %d bodies (the first form %d; the Host's own standing now: %d)" % [int(_w.get("raised")), _r1, get_nodes_in_group("infested").size()])
		var g2 := float(_w.get("garrison_taken")) if str(_w.get_script().resource_path).ends_with("hostqueen.gd") else 0.0
		print("HOSTF the garrison's rounds took %.0f off the first form, %.0f off the second" % [_g1, g2])
	print("HOSTF hits taken (by his state: [count, damage]) %s" % str(_hits))
	print("HOSTF his height ranged %.2f .. %.2f (home %.2f)" % [_min_y, _max_y, _home.y])
	quit()
