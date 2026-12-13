extends SceneTree
# LVL=n, TYPHOON=0/1. Count edge owners on the live map's merge grid.
# Also check routes on the three maps which used to have overlapping triangles.
const FORT := [
	["gate", Vector3(32, 0, 92)], ["outer bailey", Vector3(0, 0, 82)], ["ward", Vector3(8, 0, 54)],
	["rampart", Vector3(43, 20, 92)], ["middle wall", Vector3(19, 15, 68)], ["field", Vector3(75, -4, 140)],
	["east clearing", Vector3(122, -4.5, 163)], ["west clearing", Vector3(-133, -4.5, 130)],
]
const ROUTES := {0: FORT, 12: preload("res://tools/probes/breachcheck.gd").GOALS, 13: preload("res://tools/probes/citycheck.gd").SPOTS}
const Main = preload("res://scripts/main.gd")
var _map: RID
var _failed := false

func _init() -> void:
	Main._level = int(OS.get_environment("LVL")) if OS.has_environment("LVL") else 1
	Main._stage = int(OS.get_environment("STAGE"))
	Main._dbg_boss = "none"
	Main._debug_run = true
	_run.call_deferred()

func _run() -> void:
	var m := load("res://main.tscn").instantiate() as Node3D
	root.add_child(m)
	current_scene = m
	_map = root.get_world_3d().navigation_map
	var deadline := Time.get_ticks_msec() + 60000
	while m.get("_nav_baking") or NavigationServer3D.map_get_iteration_id(_map) == 0:
		if Time.get_ticks_msec() > deadline:
			push_error("Navigation bake timed out")
			quit(1)
			return
		await physics_frame
	# Allow the spawn settling pass to finish.
	for i in 4:
		await physics_frame
	var region: NavigationRegion3D = m.get("_navregion")
	_edges(region.navigation_mesh)
	if ROUTES.has(Main._level):
		_routes(ROUTES[Main._level])
	print("AUDIT level ", Main._level, " typhoon ", Main._typhoon, " ", "FAILED" if _failed else "OK")
	m.queue_free()
	await create_timer(0.5).timeout
	quit(1 if _failed else 0)

func _edges(mesh: NavigationMesh) -> void:
	var xz := NavigationServer3D.map_get_cell_size(_map)
	var y := NavigationServer3D.map_get_cell_height(_map)
	var cell := Vector3(xz, y, xz) * NavigationServer3D.map_get_merge_rasterizer_cell_scale(_map)
	var v := mesh.get_vertices()
	var keys := {}
	var ids := PackedInt32Array()
	for i in v.size():
		var key := Vector3i((v[i] / cell).floor())
		if not keys.has(key):
			keys[key] = i
		ids.append(keys[key])
	var count := {}
	var bad := 0
	var degenerate := 0
	for pi in mesh.get_polygon_count():
		var poly := mesh.get_polygon(pi)
		if poly.size() == 3 and (v[poly[1]] - v[poly[0]]).cross(v[poly[2]] - v[poly[0]]).is_zero_approx():
			degenerate += 1
		for i in poly.size():
			var a := ids[poly[i]]
			var b := ids[poly[(i + 1) % poly.size()]]
			var k := Vector2i(mini(a, b), maxi(a, b))
			count[k] = int(count.get(k, 0)) + 1
	for k: Vector2i in count:
		if count[k] > 2:
			bad += 1
			if bad <= 12:
				print("EDGE x", count[k], " from ", v[k.x], " to ", v[k.y])
	print("EDGE %d over-shared edges of %d, %d polygons" % [bad, count.size(), mesh.get_polygon_count()])
	if degenerate:
		print("EDGE ", degenerate, " zero-area triangles")
	_failed = bad > 0 or degenerate > 0 or count.is_empty()

func _routes(goals: Array) -> void:
	var player := get_first_node_in_group("player") as Node3D
	var start := NavigationServer3D.map_get_closest_point(_map, player.global_position)
	for goal: Array in goals:
		var point := NavigationServer3D.map_get_closest_point(_map, goal[1])
		if point.distance_to(goal[1]) > 1.6:
			print("NO FLOOR ", goal[0], " near ", goal[1])
			_failed = true
		_path(start, point, goal[0])
		_path(point, start, goal[0])
	var walkers := 0
	for bot in get_nodes_in_group("bots"):
		if not bot is CharacterBody3D or bot.get("is_sentry") or bot.get("is_sniper") or bot.get("is_gargoyle") or bot.get("is_drone"):
			continue
		var pos := (bot as Node3D).global_position
		_path(NavigationServer3D.map_get_closest_point(_map, pos), start, str(pos))
		walkers += 1
	print("ROUTES ", goals.size(), " landmarks both ways, ", walkers, " mobile ground enemies to player")

func _path(a: Vector3, b: Vector3, label: String) -> void:
	var path := NavigationServer3D.map_get_path(_map, a, b, true)
	if path.is_empty() or path[-1].distance_to(b) > 1.0:
		print("UNREACHABLE ", label, " from ", a, " to ", b)
		_failed = true
		return
	# A path can reach its goal by dropping through floors. Allow the 45
	# degree slope and a step at either end of the simplified segment.
	for i in range(1, path.size()):
		var d := path[i] - path[i - 1]
		if absf(d.y) > Vector2(d.x, d.z).length() + 1.0:
			print("STEEP ", label, " from ", path[i - 1], " to ", path[i])
			_failed = true
			break
