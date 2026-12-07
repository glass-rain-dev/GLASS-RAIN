extends SceneTree
# The stray watch (main.gd `_stray_watch`, `_return_stray`): soldiers set down
# where you could never reach them, and whether main sets them back. Headless.
# Env: LVL (default 0), STG (default 8), WHERE=x,y,z;... a rifleman moved to
# each (outside the map's walls, off the navmesh), UP=m a drone set that far
# over you (default 300; 0 none), SECS to watch (default 14), TYPHOON=1/0.
# Prints each one's place every two seconds and, at the end, whether he is back
# on the navmesh inside the map. main prints a RUNLOG line for each it moved.
var _t0 := 0
var _p: Node3D
var _men: Array = []
var _start := 0.0
var _last := -1

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 8)
	ms.set("_dbg_boss", "none")
	if OS.get_environment("TYPHOON") != "":
		ms.set("_typhoon", OS.get_environment("TYPHOON") == "1")
	_t0 = Time.get_ticks_msec()
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m

func _vec(s: String) -> Vector3:
	var f := s.split(",")
	return Vector3(float(f[0]), float(f[1]), float(f[2]))

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		if _p == null:
			return false
	_p.set("_hp", 99999.0)
	var map := get_root().get_world_3d().navigation_map
	if _start == 0.0:
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		_start = s + 3.0
		return false
	if _men.is_empty() and s >= _start:
		var where := OS.get_environment("WHERE")
		var walkers := []
		for b in get_nodes_in_group("bots"):
			if b.get("_dead") != true and b.get("is_gargoyle") != true and b.get("is_sentry") != true and b.get("is_sniper") != true and b.get("is_boss") != true:
				walkers.append(b)
		if where != "":
			for i in where.split(";").size():
				if i < walkers.size():
					var w := walkers[i] as Node3D
					w.global_position = _vec(where.split(";")[i])
					_men.append(w)
					print("STRAY put %s (%s) at %s" % [w.name, str(w.get("_kind")), str(w.global_position)])
		var up := float(OS.get_environment("UP")) if OS.get_environment("UP") != "" else 300.0
		if up > 0.0:
			current_scene.call("spawn_add", _p.global_position + Vector3(0.0, up, 0.0), "gargoyle")
			var newest: Node3D = null
			for b in get_nodes_in_group("bots"):
				if b.get("is_gargoyle") == true:
					newest = b
			if newest != null:
				newest.global_position = _p.global_position + Vector3(0.0, up, 0.0)
				_men.append(newest)
				print("STRAY put drone %s at %s" % [newest.name, str(newest.global_position)])
		return false
	if _men.is_empty():
		return false
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 14.0
	var k := int((s - _start) / 2.0)
	if k != _last:
		_last = k
		for w in _men:
			if is_instance_valid(w):
				print("STRAY %5.1f s  %s  at %s" % [s - _start, w.name, str((w as Node3D).global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
			else:
				print("STRAY %5.1f s  (one freed)" % (s - _start))
	if s - _start > secs:
		var rect: Rect2 = current_scene.get("_play_rect")
		for w in _men:
			if not is_instance_valid(w):
				print("STRAY END freed")
				continue
			var p := (w as Node3D).global_position
			var near := NavigationServer3D.map_get_closest_point(map, p)
			var inside := not rect.has_area() or rect.grow(1.5).has_point(Vector2(p.x, p.z))
			print("STRAY END %s at %s: %.1f m from the navmesh, %s the walls, %.0f m over you" % [w.name, str(p.snapped(Vector3(0.1, 0.1, 0.1))),
				p.distance_to(near), "inside" if inside else "OUTSIDE", p.y - _p.global_position.y])
		quit()
		return true
	return false
