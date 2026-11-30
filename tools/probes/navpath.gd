extends SceneTree
# A navmesh path from A to B (headless; env LVL, A="x,y,z", B="x,y,z"): the
# closest points on the mesh to each, the path's points, and how far its end
# is from B. "end off B" over a metre or two means B is on another island.
var _t0 := 0
var _m: Node

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _process(_d: float) -> bool:
	var map := (_m as Node3D).get_world_3d().navigation_map
	if Time.get_ticks_msec() - _t0 < 3000 or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var a := _v(OS.get_environment("A"))
	var b := _v(OS.get_environment("B"))
	var ca := NavigationServer3D.map_get_closest_point(map, a)
	var cb := NavigationServer3D.map_get_closest_point(map, b)
	var path := NavigationServer3D.map_get_path(map, ca, cb, true)
	print("NAVPATH A %s -> mesh %s; B %s -> mesh %s" % [str(a), str(ca.snapped(Vector3.ONE * 0.1)), str(b), str(cb.snapped(Vector3.ONE * 0.1))])
	var line := ""
	var length := 0.0
	for i in path.size():
		if i > 0:
			length += path[i].distance_to(path[i - 1])
		line += " " + str(path[i].snapped(Vector3.ONE * 0.1))
	print("NAVPATH %d points, %.1f m:%s" % [path.size(), length, line])
	print("NAVPATH end off B by %.2f m" % (path[path.size() - 1].distance_to(cb) if path.size() > 0 else -1.0))
	# GRID=r: every mesh point on A's level within r of A, joined to A or not
	if OS.get_environment("GRID") != "":
		var r := int(OS.get_environment("GRID"))
		var lo := Vector3(INF, 0, INF)
		var hi := Vector3(-INF, 0, -INF)
		var cut := []
		for gx in range(-r, r + 1):
			for gz in range(-r, r + 1):
				var q := NavigationServer3D.map_get_closest_point(map, a + Vector3(gx, 0, gz))
				if absf(q.y - ca.y) > 0.6 or Vector2(q.x - a.x - gx, q.z - a.z - gz).length() > 0.3:
					continue
				var pp := NavigationServer3D.map_get_path(map, ca, q, true)
				if pp.size() > 0 and pp[pp.size() - 1].distance_to(q) < 0.5:
					lo = Vector3(minf(lo.x, q.x), 0, minf(lo.z, q.z))
					hi = Vector3(maxf(hi.x, q.x), 0, maxf(hi.z, q.z))
				else:
					cut.append(q.snapped(Vector3.ONE * 0.1))
		print("NAVPATH joined to A: x %.1f..%.1f, z %.1f..%.1f; not joined (first 16 of %d): %s" % [lo.x, hi.x, lo.z, hi.z, cut.size(), str(cut.slice(0, 16))])
	quit()
	return true
