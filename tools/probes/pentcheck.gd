extends SceneTree
# The Penthouse's small rooms, checked (headless): boots it, waits for the
# navmesh, and prints a navmesh path through each of them, door to door (the
# butler's pantry, the dressing room, the bar), with its length and how far its
# end is from where it was sent (under a metre: it gets there), and the storm
# state the glass was built for (STORM=n).
var _t0 := 0
var _m: Node
var _done := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 6)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null or _done:
		return false
	var map := p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	_done = true
	for leg in [["corridor -> pantry -> kitchen", Vector3(-28.75, 0.2, 0.0), Vector3(-36.0, 0.2, -8.0), Vector3(-29.0, 0.2, -7.0)],
			["gallery -> dressing room -> bedroom", Vector3(5.4, 0.2, -31.0), Vector3(14.0, 0.2, -23.0), Vector3(7.6, 0.2, -23.6)],
			["foyer -> bar -> media room", Vector3(47.0, 0.2, 30.0), Vector3(40.0, 0.2, 19.0), Vector3(46.5, 0.2, 22.6)]]:
		var a: Vector3 = leg[1]
		var b: Vector3 = leg[2]
		var via: Vector3 = leg[3]
		var p1 := NavigationServer3D.map_get_path(map, a, via, true)
		var p2 := NavigationServer3D.map_get_path(map, via, b, true)
		var length := 0.0
		for pth in [p1, p2]:
			for i in range(1, pth.size()):
				length += pth[i - 1].distance_to(pth[i])
		var miss1 := 999.0 if p1.is_empty() else p1[p1.size() - 1].distance_to(via)
		var miss2 := 999.0 if p2.is_empty() else p2[p2.size() - 1].distance_to(b)
		print("PENT path %s: %.0f m, reaches the room %.2f m off, the far side %.2f m off" % [leg[0], length, miss1, miss2])
	print("PENT storm level %d" % int(load("res://scripts/main.gd").call("storm_level")))
	quit()
	return true
