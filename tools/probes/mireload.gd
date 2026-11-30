extends SceneTree
# Boots the Mire (LVL 10, STAGE env) headless: build time, errors, the navmesh
# reach from the south end to the north, pool counts.
var _t0 := 0
var _m: Node
var _done := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 10)
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_t0 = Time.get_ticks_msec()
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	print("MLOAD built in %d ms" % (Time.get_ticks_msec() - _t0))
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if not has_meta("built") and get_first_node_in_group("player") != null:
		set_meta("built", s)
		print("MLOAD map up (player in) by %.2f s" % s)
	var map := get_root().get_world_3d().navigation_map
	if s > 4.0 and not _done and NavigationServer3D.map_get_iteration_id(map) > 0 and not has_meta("t"):
		set_meta("t", s)
	if has_meta("t") and s > float(get_meta("t")) + 3.0 and not _done:
		_done = true
		print("MLOAD navmesh up by %.1f s" % float(get_meta("t")))
		var ms: GDScript = load("res://scripts/main.gd")
		var a := NavigationServer3D.map_get_closest_point(map, ms.mire_pt(12.0, 0.0, 0.5))
		var b := NavigationServer3D.map_get_closest_point(map, ms.mire_pt(340.0, 0.0, 0.5))
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		var plen := 0.0
		for i in range(1, path.size()):
			plen += path[i - 1].distance_to(path[i])
		print("MLOAD nav south %s -> north %s: %d pts, %.0f m, end %.1f m from goal" % [a, b, path.size(), plen, path[path.size() - 1].distance_to(b) if path.size() > 0 else -1.0])
		var n := 0
		for bt in get_nodes_in_group("bots"):
			n += 1
		print("MLOAD bots %d, player at %s" % [n, (get_first_node_in_group("player") as Node3D).global_position])
		quit()
		return true
	if s > 60.0:
		print("MLOAD no navmesh by 60 s")
		quit()
	return false
