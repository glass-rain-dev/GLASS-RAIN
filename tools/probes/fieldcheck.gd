extends SceneTree
# Every map's field spots, on RUNS separate loads (some maps place pieces at
# random): is there room to stand (a capsule clear of everything but men), floor
# under it, and navmesh there? Prints each spot that ever fails, and where the
# wave's men stood relative to where you started (nearest, median) with how
# many stood on field spots.
const RUNS := 4
var MAPS := [0, 1, 2, 4, 5, 6, 8, 9, 10]
var _ms: Script
var _m: Node
var _i := 0
var _t0 := 0
var _bad := {}
var _near := {}

func _init() -> void:
	if OS.get_environment("MAPS") != "":
		MAPS = []
		for s in OS.get_environment("MAPS").split(","):
			MAPS.append(int(s))
	_ms = load("res://scripts/main.gd")
	_ms.set("_story", true)
	_ms.set("_dbg_boss", "none")
	_ms.set("_stage", 5)
	_next()

func _next() -> void:
	if _m != null:
		_m.queue_free()
		_m = null
	if _i >= MAPS.size() * RUNS:
		for lvl in MAPS:
			var b: Array = _bad.get(lvl, [])
			print("CHECK map %2d: %d field spots failed%s" % [lvl, b.size(), (": " + str(b)) if not b.is_empty() else ""])
		quit()
		return
	_ms.set("_level", MAPS[_i / RUNS])
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	if _m == null:
		return false
	var pl := get_first_node_in_group("player") as Node3D
	if pl != null:
		pl.set("_hp", 150.0)
	var reg: NavigationRegion3D = _m.get("_navregion")
	if Time.get_ticks_msec() - _t0 < 6000 or reg == null or NavigationServer3D.map_get_iteration_id(reg.get_navigation_map()) == 0:
		return false
	var lvl: int = MAPS[_i / RUNS]
	var start: Vector3 = _m.get("_start_at")
	# where the men stood (before they moved much: their spawn spots are in _used_spawns)
	var field: Array = (_m.get("_pools") as Dictionary).get("field", [])
	var used: Array = _m.get("_used_spawns")
	var ds := []
	var on_field := 0
	for u: Vector3 in used.slice(1):
		ds.append(roundi(u.distance_to(start)))
		if field.has(u):
			on_field += 1
	ds.sort()
	print("CHECK map %2d run %d: the muster left out %d blocked field spots" % [lvl, _i % RUNS, int(_m.get("_field_blocked"))])
	if _i % RUNS == 0:
		print("CHECK map %2d run %d: %d men, nearest %s m from you, median %d m, %d on field spots" % [lvl, _i % RUNS, ds.size(), str(ds.slice(0, 3)), ds[ds.size() / 2] if not ds.is_empty() else -1, on_field])
	for b in get_nodes_in_group("bots"):
		(b as Node).free()
	var space := pl.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [(pl as CollisionObject3D).get_rid()]
	var map := reg.get_navigation_map()
	var bad: Array = _bad.get(lvl, [])
	for f: Vector3 in field:
		var why := ""
		q.transform = Transform3D(Basis(), f + Vector3(0.0, 0.1, 0.0))
		var hits := space.intersect_shape(q, 4)
		if not hits.is_empty():
			why = "blocked by %s" % str((hits[0].collider as Node).name)
		else:
			var r := PhysicsRayQueryParameters3D.create(f, f + Vector3(0.0, -1.8, 0.0))
			r.exclude = q.exclude
			if space.intersect_ray(r).is_empty():
				why = "no floor"
			elif NavigationServer3D.map_get_closest_point(map, f).distance_to(f - Vector3(0.0, 1.0, 0.0)) > 0.8:
				why = "off the navmesh"
		if why != "" and not bad.has(f):
			bad.append(f)
			print("CHECK map %2d run %d: %s %s" % [lvl, _i % RUNS, str(f), why])
	_bad[lvl] = bad
	_i += 1
	_next()
	return false
