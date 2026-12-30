extends SceneTree
# Check each drop-pod site on a map (env LVL): POD_SITES (landing) and
# POD_ARRIVE (arrival). For each: the ground's height under it against the
# site's, whether the hull (radius 4.4 to 6.6 m up) or its open ramp (3 m out
# in front of the hatch) hits anything, open sky over it, and whether it can be
# walked to from the player's spawn.
var _t0 := 0
var _m: Node
var _done := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	if _done or Time.get_ticks_msec() - _t0 < 9000 or NavigationServer3D.map_get_iteration_id(get_root().get_world_3d().navigation_map) == 0 or Time.get_ticks_msec() - _t0 < int(OS.get_environment("WAITMS") if OS.get_environment("WAITMS") != "" else "9000"):
		return false
	_done = true
	var lvl := int(OS.get_environment("LVL"))
	var ms: Script = load("res://scripts/main.gd")
	var w3d := (_m as Node3D).get_world_3d()
	var space := w3d.direct_space_state
	var map := w3d.navigation_map
	var p := get_first_node_in_group("player") as CharacterBody3D
	var start := NavigationServer3D.map_get_closest_point(map, p.global_position)
	var checks := []
	var sites: Dictionary = ms.get("POD_SITES")
	var arrive: Dictionary = ms.get("POD_ARRIVE")
	if OS.get_environment("CAND") != "":
		sites = {}
		arrive = {}
		for cs in OS.get_environment("CAND").split(";"):
			var v := cs.split(",")
			checks.append(["cand", Vector3(float(v[0]), float(v[1]), float(v[2])), float(v[3]) if v.size() > 3 else null])
	for s in sites.get(lvl, []):
		checks.append(["land", s[0], null])
	if arrive.has(lvl):
		checks.append(["arrive", arrive[lvl][0], float(arrive[lvl][1])])
	var hull := CylinderShape3D.new()
	hull.radius = 4.4
	hull.height = 6.0
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(2.4, 1.2, 3.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.exclude = [p.get_rid()]
	for c in checks:
		var at: Vector3 = c[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 3.0, 0), at + Vector3(0, -6.0, 0), 0xFFFFFFFF, [p.get_rid()]))
		var gy: float = (hit.position as Vector3).y if not hit.is_empty() else -999.0
		q.shape = hull
		q.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, at.y + 0.4 + 3.0, at.z))
		var hits := space.intersect_shape(q, 8)
		var what := []
		for h in hits:
			var co: CollisionObject3D = h["collider"]
			var so := co.shape_find_owner(int(h["shape"]))
			var sn: Node3D = co.shape_owner_get_owner(so)
			print("    hit shape at %s" % Vector3i((sn.global_position * 10.0).round()) )
			what.append(str((h["collider"] as Node).name))
		var ramp_hits := 0
		if c[2] != null:
			var yaw: float = c[2]
			var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
			q.shape = ramp
			q.transform = Transform3D(Basis(Vector3.UP, yaw), at + fwd * 5.5 + Vector3(0, 0.8, 0))
			var on := space.intersect_shape(q, 8)
			ramp_hits = on.size()
			for h in on:
				var ro: CollisionObject3D = h["collider"]
				var rn: Node3D = ro.shape_owner_get_owner(ro.shape_find_owner(int(h["shape"])))
				print("    the ramp meets %s, a shape at %s" % [ro.name, rn.global_position])
		var open := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 7.0, 0), at + Vector3(0, 400.0, 0), 0xFFFFFFFF, [p.get_rid()])).is_empty()
		var path := NavigationServer3D.map_get_path(map, start, NavigationServer3D.map_get_closest_point(map, at + Vector3(0, 0.5, 0)), true)
		var reach := not path.is_empty() and Vector2(path[path.size() - 1].x - at.x, path[path.size() - 1].z - at.z).length() < 3.0
		print("PODFIT L%d %-6s %s: ground %.2f (site %.2f) | hull hits %d %s | ramp hits %d | %s | %s" % [lvl, c[0], Vector3i(at), gy, at.y, hits.size(), str(what.slice(0, 3)), ramp_hits, "open sky" if open else "ROOFED", "reachable" if reach else "NOT REACHABLE"])
	quit()
	return true
