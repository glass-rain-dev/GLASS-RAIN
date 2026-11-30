extends SceneTree
# The artillery man's salvos, checked (headless): boots LVL (default 4, the
# Homestead), clears it, stands one gunner AWAY (default 100) metres from you
# (the nearest navmesh to that: the distance it got is printed)
# and keeps you alive and still (MOVE=1: you walk sideways at a walk). For SECS
# (default 30) it logs every round he fires (its time, whether he could see
# you) and where it came down, how far from you, and what you took.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _g: Node3D
var _start := -1.0
var _live := {}            # shell -> [fired at, last position]
var _hp := 0.0
var _taken := 0.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "4")))
	ms.set("_stage", int(_env("STAGE", "6")))
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p + Vector3(0, -60, 0))
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3) + Vector3(0, 1.0, 0) if not hit.is_empty() else p

func _physics_process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0 or now < 7.0:
		return false
	if _g == null and _start >= 0.0:
		for b in get_nodes_in_group("bots"):
			if b.get("is_artillery") == true and not b.is_queued_for_deletion():
				_g = b
		if _g == null:
			return false
		_start = now
		_hp = float(_p.get("_hp"))
		print("ARTY gunner at %.0f m" % _g.global_position.distance_to(_p.global_position))
		return false
	if _g == null and _env("REAL", "") != "":
		for b in get_nodes_in_group("bots"):
			if b.get("is_artillery") == true:
				_g = b
			elif b.get("is_artillery") != true and b.has_method("set_physics_process") and _env("ALONE", "") != "":
				b.queue_free()
		if _g == null:
			print("ARTY no gunner in this garrison"); quit(); return true
		_start = now
		_hp = float(_p.get("_hp"))
		print("ARTY the garrison's gunner at %.0f m" % _g.global_position.distance_to(_p.global_position))
		return false
	if _g == null:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		var want := _p.global_position + f.normalized() * float(_env("AWAY", "100"))
		var at := NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, want) + Vector3(0.0, 1.0, 0.0)   # (on the navmesh: a straight line off a winding map is off the map)
		_m.call("_spawn_bot", at, false, false, false, false, false, false, false, true)
		_start = now
		return false
	var t := now - _start
	if OS.get_environment("DEBUG") != "" and int(t * 60.0) % 120 == 0:
		var Sh: GDScript = load("res://scripts/shell.gd")
		var mz := _g.global_position + Vector3(0, 1.6, 0)
		var nr := clampf(8.0 / maxf(Vector2(_p.global_position.x - mz.x, _p.global_position.z - mz.z).length(), 1.0), 0.05, 0.35)
		var hr := float(Sh.call("headroom", _g, mz, _p.global_position, nr))
		var up := get_root().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mz + Vector3(0, 0.3, 0), mz + Vector3(0, 70, 0)))
		print("ARTY dbg at %s, over him: %s" % [str(_g.global_position.snapped(Vector3.ONE * 0.1)), str((up["position"] as Vector3).snapped(Vector3.ONE * 0.1)) if not up.is_empty() else "sky"])
		print("ARTY dbg headroom %.1f, solve %s" % [hr, str(Sh.call("solve", mz, _p.global_position, minf(hr, 26.0)))])
		print("ARTY dbg %.1f fire_t %.2f windup %.2f salvo %d sees %s target %s state %s pos %s" % [t, float(_g.get("_fire_t")), float(_g.get("_windup_t")), int(_g.get("_burst_left")), str(_g.get("_can_see")), str(_g.get("_has_target")), str(_g.get("_state")), str(_g.global_position.snapped(Vector3.ONE))])
	if _env("MOVE", "") != "":
		_p.velocity = _p.global_transform.basis.x * 9.0
	var hp := float(_p.get("_hp"))
	if hp < _hp - 0.1:
		_taken += _hp - hp
	_p.set("_hp", 9999.0)
	_hp = 9999.0
	for n in _m.get_parent().find_children("*", "Node3D", true, false):
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("shell.gd") and not _live.has(n):
			_live[n] = [t, (n as Node3D).global_position]
			print("ARTY %5.2f  round fired, he %s you, %.0f m off" % [t, "sees" if bool(_g.get("_can_see")) else "can't see",
				_g.global_position.distance_to(_p.global_position)])
	for n in _live.keys():
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			_live[n][1] = (n as Node3D).global_position
		else:
			var land: Vector3 = _live[n][1]
			print("ARTY %5.2f  landed %.1f m from you (flight %.1f s)" % [t, Vector2(land.x - _p.global_position.x, land.z - _p.global_position.z).length(), t - float(_live[n][0])])
			_live.erase(n)
	if t > float(_env("SECS", "30")):
		print("ARTY done: you took %.0f in %.0f s" % [_taken, t])
		quit()
		return true
	return false
