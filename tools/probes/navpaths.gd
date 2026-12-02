extends SceneTree
# Navmesh paths from one place to many (headless; env LVL, FROM="x,y,z",
# TO="name:x,y,z;name:x,y,z;..."): for each, the path's length and how far its
# end is from the mesh point nearest the goal ("OFF" past a metre: the goal is
# on another island). TYPHOON=1/0 as main reads it. One boot for the lot, where
# navpath.gd takes one per path.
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
	var a := _v(OS.get_environment("FROM"))
	var ca := NavigationServer3D.map_get_closest_point(map, a)
	var bad := 0
	for t in OS.get_environment("TO").split(";"):
		var p := t.split(":")
		var cb := NavigationServer3D.map_get_closest_point(map, _v(p[1]))
		var path := NavigationServer3D.map_get_path(map, ca, cb, true)
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		var off := path[path.size() - 1].distance_to(cb) if path.size() > 0 else INF
		if off > 1.0:
			bad += 1
		print("NAVPATHS %-10s %6.1f m  end off %5.2f%s" % [p[0], length, off, "  OFF" if off > 1.0 else ""])
	print("NAVPATHS %d of %d not reached" % [bad, OS.get_environment("TO").split(";").size()])
	quit()
	return true
