extends SceneTree
# The Cathedral's offices and their weather, checked (headless): boots the map
# (STORM=n for the state, default 3), waits for the navmesh, then prints
#  - whether the navmesh joins the church offices to the rest: a path from the
#    west doors into the chapter office, from the south transept into the
#    records room, and between the two rooms, each with how far its end is
#    from where it was sent (under a metre: it gets there);
#  - the storm: that it is the garth's (yard mode, where, how big, how many
#    drops), and that its lightning runs.
var _t0 := 0
var _m: Node
var _done := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 9)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	if OS.get_environment("STORM") == "":
		OS.set_environment("STORM", "3")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var map := p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		if Time.get_ticks_msec() - _t0 > 90000:
			print("CATH no navmesh"); quit(); return true
		return false
	if _done:
		return false
	_done = true
	for leg in [["west doors -> chapter office", Vector3(0.0, 0.5, -59.8), Vector3(38.0, 0.2, -36.0)],
			["south transept -> records room", Vector3(44.0, 0.5, 4.0), Vector3(38.6, 0.2, -17.0)],
			["chapter office -> records room", Vector3(38.0, 0.2, -36.0), Vector3(33.0, 0.2, -13.0)],
			["aisle door -> transept door, through", Vector3(22.0, 0.2, -31.2), Vector3(38.6, 0.2, -4.0)]]:
		var path := NavigationServer3D.map_get_path(map, leg[1], leg[2], true)
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i - 1].distance_to(path[i])
		var miss := 999.0 if path.is_empty() else path[path.size() - 1].distance_to(leg[2])
		print("CATH path %s: %d points, %.0f m, ends %.2f m off" % [leg[0], path.size(), length, miss])
	for w in get_nodes_in_group("storm"):
		var drops = w.get("_drops")
		print("CATH storm: state %d, yard %s at %s ext %s, indoor %s, drops %s" % [int(w.get("state")), str(w.get("yard")), str(w.get("yard_at")),
			str(w.get("yard_ext")), str(w.get("yard_indoor")), str((drops as GPUParticles3D).amount) if drops != null else "none"])
	_m.call("_cathedral_lightning")
	print("CATH lightning ran; sky %s" % str(_m.get("_cath_sky") != null))
	create_timer(1.5).timeout.connect(func() -> void:
		print("CATH done")
		quit())
	return false
