extends SceneTree
# Where can the garrison walk in under something too low for them? (headless;
# env LVL, CLEAR default 2.9). The navmesh is baked for a 1.75 m man, the
# garrison stands 2.4 to 2.76 m: every navmesh polygon's centre and corners are
# tested with a ray straight up, and any spot with something solid over it lower
# than CLEAR is gathered into clusters (within 3 m), printed with how many
# samples, the lowest overhead, and the shape it is (on a merged map, the shape
# and where it stands).
var _m: Node
var _t0 := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var map := (_m as Node3D).get_world_3d().navigation_map
	if Time.get_ticks_msec() - _t0 < 3000 or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	var clear := float(_env("CLEAR", "2.9"))
	var space := (_m as Node3D).get_world_3d().direct_space_state
	var clusters: Array = []          # [centre, count, lowest, what]
	var samples := 0
	for reg in _m.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (reg as NavigationRegion3D).navigation_mesh
		if nm == null:
			continue
		var xf := (reg as Node3D).global_transform
		var verts := nm.get_vertices()
		for pi in nm.get_polygon_count():
			var poly := nm.get_polygon(pi)
			var c := Vector3.ZERO
			var pts: Array[Vector3] = []
			for vi in poly:
				pts.append(xf * verts[vi])
				c += xf * verts[vi]
			c /= float(poly.size())
			pts.append(c)
			for p in pts:
				samples += 1
				# the floor under the sample (the mesh floats up to half a metre over it)
				var fq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -1.2, 0))
				var fh := space.intersect_ray(fq)
				if fh.is_empty():
					continue
				p = fh["position"]
				# (a sample just inside a solid (a corner of the mesh on a turned wall's
				# staircased face) is no place to stand: its rays pass out through the solid)
				var pq := PhysicsPointQueryParameters3D.new()
				pq.position = p + Vector3(0, 0.6, 0)
				if not space.intersect_point(pq, 1).is_empty():
					continue
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.1, 0), p + Vector3(0, clear, 0))
				q.collide_with_areas = false
				q.hit_back_faces = false
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					continue
				var hy: float = (hit["position"] as Vector3).y - p.y
				var col: Object = hit["collider"]
				if col is Node and ((col as Node).is_in_group("bots") or (col as Node).is_in_group("player")):
					continue
				var what := str(col)
				if col is CollisionObject3D:
					var sid := int(hit["shape"])
					var owner_id: int = (col as CollisionObject3D).shape_find_owner(sid)
					var cs := (col as CollisionObject3D).shape_owner_get_owner(owner_id)
					if cs is CollisionShape3D:
						var sh := (cs as CollisionShape3D).shape
						what = sh.get_class() + (str((sh as BoxShape3D).size.snapped(Vector3.ONE * 0.01)) if sh is BoxShape3D else "") + " at " + str((cs as Node3D).global_position.snapped(Vector3.ONE * 0.1))
				var joined := false
				for cl: Array in clusters:
					if (cl[0] as Vector3).distance_to(p) < 3.0:
						cl[1] = int(cl[1]) + 1
						if hy < float(cl[2]):
							cl[2] = hy
							cl[3] = what
						joined = true
						break
				if not joined:
					clusters.append([p, 1, hy, what])
	clusters.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	print("HEADROOM L%s: %d samples, %d places under %.1f m" % [_env("LVL", "0"), samples, clusters.size(), clear])
	for cl: Array in clusters.slice(0, 40):
		print("HEADROOM   %s x%d: %.2f m over, %s" % [str((cl[0] as Vector3).snapped(Vector3.ONE * 0.1)), int(cl[1]), float(cl[2]), str(cl[3])])
	quit()
	return true
