extends SceneTree
# Breachsite (headless): navmesh paths from where you land on the stone to
# every level, room and half level, the shaft's floor, the hall and the dark
# past it, the headhouse's roof, and the egress stair's top (only by its door
# on the floor: its hatches are too narrow for the navmesh); each with its
# length and how far its end is from the goal (over a metre: on another
# island); the pod's column down the shaft (the first thing a ray from over the
# headhouse meets, at its middle and its corners: the floor, 0); then the
# hatches: you stood beside a shut one on the shaft's side (it must stay
# shut), then on the stair's side (it must open).
var _t0 := 0
var _m: Node
var _phase := 0
var _pt := 0

const GOALS := [
	["top ring", Vector3(-14.0, 60.5, 0.0)], ["roof", Vector3(0.0, 70.3, 13.0)],
	["half 54", Vector3(-10.5, 54.5, 2.0)], ["B1", Vector3(1.0, 48.5, 10.5)], ["B1 room", Vector3(17.0, 48.5, 3.5)],
	["B1 cell", Vector3(24.0, 48.5, 3.5)], ["half 42", Vector3(-10.5, 42.5, 2.0)], ["B2", Vector3(10.5, 36.5, 0.0)],
	["B2 room", Vector3(-3.0, 36.5, 17.0)], ["half 30", Vector3(-10.5, 30.5, 2.0)], ["B3", Vector3(-10.5, 24.5, 10.5)],
	["B3 room", Vector3(17.0, 24.5, 3.5)], ["half 18", Vector3(-10.5, 18.5, 2.0)], ["B4", Vector3(1.0, 12.5, 10.5)],
	["B4 room", Vector3(6.0, 12.5, 17.0)], ["half 6", Vector3(-10.5, 6.5, 2.0)], ["floor", Vector3(0.0, 0.5, -3.0)],
	["car top", Vector3(5.8, 9.0, 7.0)], ["hall", Vector3(0.0, 0.5, 30.0)], ["dark", Vector3(0.0, 0.5, 42.0)],
	["egress top", Vector3(-17.0, 54.5, -7.0)],
]

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 12)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var map := (_m as Node3D).get_world_3d().navigation_map
	if Time.get_ticks_msec() - _t0 < 3000 or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var me := get_first_node_in_group("player") as Node3D
	if _phase == 0:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var a := NavigationServer3D.map_get_closest_point(map, Vector3(0.0, 60.5, 46.0))
		for g: Array in GOALS:
			var cb := NavigationServer3D.map_get_closest_point(map, g[1])
			var path := NavigationServer3D.map_get_path(map, a, cb, true)
			var length := 0.0
			for i in range(1, path.size()):
				length += path[i].distance_to(path[i - 1])
			var off := path[path.size() - 1].distance_to(cb) if path.size() > 0 else -1.0
			print("BREACH path %-10s %6.1f m, end off %.2f%s (goal on mesh %.2f off)" % [g[0], length, off,
				"  ** ISLAND" if off > 1.0 else "", cb.distance_to(g[1])])
		# the pod's way down the shaft: rays from over the headhouse to the floor, at the middle and the corners of its column
		var space := (_m as Node3D).get_world_3d().direct_space_state
		var pod: Vector3 = _m.get("BR_POD")
		var r: float = float(_m.get("BR_POD_R")) - 0.6
		var hits := []
		for o: Vector2 in [Vector2.ZERO, Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
			var q := PhysicsRayQueryParameters3D.create(pod + Vector3(o.x, 90.0, o.y), pod + Vector3(o.x, -1.0, o.y))
			var hit := space.intersect_ray(q)
			hits.append(snappedf((hit["position"] as Vector3).y, 0.01) if not hit.is_empty() else -99.0)
		print("BREACH pod column (first thing under 90 m, middle then corners): %s" % str(hits))
		# the hatch onto the half level at 30, from the shaft's side
		me.set_physics_process(false)
		me.global_position = Vector3(-10.6, 30.1, -7.0)
		_phase = 1
		_pt = Time.get_ticks_msec()
		return false
	if _phase == 1:
		if Time.get_ticks_msec() - _pt < 1500:
			return false
		print("BREACH hatch 30 from the shaft: %s" % _state(30.0))
		me.global_position = Vector3(-15.0, 30.1, -7.0)
		_phase = 2
		_pt = Time.get_ticks_msec()
		return false
	if Time.get_ticks_msec() - _pt < 1500:
		return false
	print("BREACH hatch 30 from the stair: %s" % _state(30.0))
	print("BREACH other hatches: %s" % [[6.0, 12.0, 18.0, 24.0, 36.0, 42.0, 48.0, 54.0].map(func(y: float) -> String: return _state(y))])
	quit()
	return true

func _state(y: float) -> String:
	for n in _m.get_children():
		if n is StaticBody3D and absf((n as Node3D).position.y - y) < 0.01 and absf((n as Node3D).position.x + 12.06) < 0.01:
			return "open" if n.has_meta("open") else "shut"
	return "none"
