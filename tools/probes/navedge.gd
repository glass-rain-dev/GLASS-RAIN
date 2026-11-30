extends SceneTree
# Where does the baked navmesh (env LVL) have an edge shared by more than two
# polygons (the "already-merged edge" map error)? Edges keyed as the map does:
# both ends quantised to 0.25 m cells. Prints each such edge's position.
var _t0 := 0
var _m: Node
var _done := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 1)
	ms.set("_stage", 0)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _key(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / 0.25), floori(p.y / 0.25), floori(p.z / 0.25))
func _process(_d: float) -> bool:
	if _done or Time.get_ticks_msec() - _t0 < 9000:
		return false
	_done = true
	var nr: NavigationRegion3D = _m.get("_navregion")
	var nm := nr.navigation_mesh
	var v := nm.get_vertices()
	var count := {}
	for pi in nm.get_polygon_count():
		var poly := nm.get_polygon(pi)
		for i in poly.size():
			var a := _key(v[poly[i]])
			var b := _key(v[poly[(i + 1) % poly.size()]])
			var k := [a, b] if (a.x < b.x or (a.x == b.x and (a.y < b.y or (a.y == b.y and a.z < b.z)))) else [b, a]
			count[k] = int(count.get(k, 0)) + 1
	var bad := 0
	for k in count:
		if int(count[k]) > 2:
			bad += 1
			if bad <= 12:
				var a: Vector3i = k[0]
				print("EDGE x%d at (%.2f, %.2f, %.2f)" % [count[k], a.x * 0.25, a.y * 0.25, a.z * 0.25])
	print("EDGE %d over-shared edges of %d, %d polygons" % [bad, count.size(), nm.get_polygon_count()])
	quit()
	return true
