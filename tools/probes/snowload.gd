extends SceneTree
# Boots the Homestead headless: when the map and navmesh are up, routes from the
# porch to points out on the hills, bots alive.
var _t0 := 0
var _m: Node
var _done := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_t0 = Time.get_ticks_msec()
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if not has_meta("built") and get_first_node_in_group("player") != null:
		set_meta("built", s)
		print("SLOAD map up by %.2f s" % s)
	var map := get_root().get_world_3d().navigation_map
	if not has_meta("nav") and NavigationServer3D.map_get_iteration_id(map) > 0:
		set_meta("nav", s)
		print("SLOAD navmesh up by %.2f s" % s)
	if has_meta("nav") and s > float(get_meta("nav")) + 2.0 and not _done:
		_done = true
		var a := NavigationServer3D.map_get_closest_point(map, Vector3(0.0, 0.5, 14.0))
		for g in [Vector3(100, 8, 100), Vector3(-105, 8, 0), Vector3(0, 8, -110), Vector3(60, 1, -60)]:
			var b := NavigationServer3D.map_get_closest_point(map, g)
			var path := NavigationServer3D.map_get_path(map, a, b, true)
			print("SLOAD route porch -> %s: nearest nav %s, %d pts, ends %.1f m off" % [g, b, path.size(), path[path.size() - 1].distance_to(b) if path.size() > 0 else -1.0])
		var n := 0
		for bt in get_nodes_in_group("bots"):
			n += 1
		print("SLOAD bots %d" % n)
		quit()
		return true
	if s > 70.0:
		print("SLOAD timeout")
		quit()
		return true
	return false
