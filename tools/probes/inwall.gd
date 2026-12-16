# Soldiers inside walls (headless: LVL default 1, STG default 13, SECS default
# 90, TYPHOON; DRAWN=0 skips the drawn scan, ISLANDS=1 lists navmesh with no
# road to HUB (x,y,z; the Catacombs' gallery by default: use -18,0.5,-80),
# SPOTS=1 the pool spots on such pieces). First every navmesh polygon's corners and centre with a solid
# 0.6 or 1.4 m over the floor there (mesh laid inside a wall), clustered; then a
# live wave with you unkillable at the spawn, and every second each man on foot
# whose chest or knees are inside a solid, or who has solid within 0.25 m on
# six of eight sides at chest height, with where he is, what holds him and how
# long he has been there.
extends SceneTree

var _m: Node
var _p: Node3D
var _t0 := 0
var _scanned := false
var _next := 0.0
var _seen := {}      # bot id -> [first seen in, last place, what]

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "1")))
	ms.set("_stage", int(_env("STG", "13")))
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	if _env("TYPHOON", "") != "":
		ms.set("_typhoon", _env("TYPHOON", "0") == "1")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _solid_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> String:
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = p
	pq.collision_mask = 1
	for r in space.intersect_point(pq, 4):
		var c: Object = r["collider"]
		if c is Node and ((c as Node).is_in_group("bots") or (c as Node).is_in_group("player") or (c as Node).is_in_group("drop_shell")):
			continue
		return "%s/%s" % [(c as Node).get_parent().name if c is Node and (c as Node).get_parent() != null else "", str(c)]
	return ""

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	var space := _p.get_world_3d().direct_space_state
	if not _scanned:
		var map := _p.get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0 or now < 12.0:
			return false
		_scanned = true
		var clusters: Array = []
		var n := 0
		for reg in _m.find_children("*", "NavigationRegion3D", true, false):
			var nm: NavigationMesh = (reg as NavigationRegion3D).navigation_mesh
			if nm == null:
				continue
			var xf := (reg as Node3D).global_transform
			var verts := nm.get_vertices()
			for pi in nm.get_polygon_count():
				var poly := nm.get_polygon(pi)
				var c := Vector3.ZERO
				for vi in poly:
					c += xf * verts[vi]
				c /= float(poly.size())
				for h in [0.6, 1.4]:
					var what := _solid_at(space, c + Vector3(0, h, 0))
					if what == "":
						continue
					n += 1
					var put := false
					for cl in clusters:
						if (cl[0] as Vector3).distance_to(c) < 4.0:
							cl[1] += 1
							put = true
							break
					if not put:
						clusters.append([c, 1, what, h])
					break
		print("INWALL navmesh: %d polygon centres with a solid over them, %d places" % [n, clusters.size()])
		for cl in clusters.slice(0, 40):
			print("  NAV in solid at (%.1f, %.1f, %.1f) x%d  %.1f m up  %s" % [cl[0].x, cl[0].y, cl[0].z, cl[1], cl[3], cl[2]])
		if _env("ISLANDS", "0") == "1":
			_islands()
		if _env("SPOTS", "0") == "1":
			_spot_islands()
		if _env("DRAWN", "1") == "1":
			_drawn_scan(space)
		return false
	if now > float(_env("SECS", "90")) + 12.0:
		var bad := 0
		for id in _seen:
			var s: Array = _seen[id]
			if float(s[3]) - float(s[0]) >= 2.0:
				bad += 1
				print("  MAN %s in a wall from %.0f s to %.0f s at (%.1f, %.1f, %.1f)  %s" % [s[4], s[0], s[3], s[1].x, s[1].y, s[1].z, s[2]])
		print("INWALL men: %d held in a wall 2 s or more (of %d seen in one at all)" % [bad, _seen.size()])
		quit()
		return true
	if now < _next:
		return false
	_next = now + 1.0
	for b in get_nodes_in_group("bots"):
		if b.get("_dead") == true or b.get("is_gargoyle") == true or not (b as Node3D).is_visible_in_tree():
			continue
		var g: Vector3 = (b as Node3D).global_position
		var sc: float = float(b.get("_scale")) if b.get("_scale") != null else 1.0
		var what := _solid_at(space, g + Vector3(0, 1.3 * sc, 0))
		if what == "":
			what = _solid_at(space, g + Vector3(0, 0.5 * sc, 0))
		if what == "":
			# boxed in: solid close on most sides at his chest
			var shut := 0
			var chest := g + Vector3(0, 1.3 * sc, 0)
			for i in 8:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0)
				var q := PhysicsRayQueryParameters3D.create(chest, chest + d * 0.25 * sc + d * 0.4 * sc, 1)
				q.exclude = [(b as CollisionObject3D).get_rid()]
				q.hit_from_inside = true
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and not (hit["collider"] as Node).is_in_group("bots"):
					shut += 1
			if shut >= 6:
				what = "boxed in (%d of 8)" % shut
		if what == "" and b.get("is_sentry") != true and b.get("is_sniper") != true:
			# on a piece of navmesh with no road to you
			var nmap := _p.get_world_3d().navigation_map
			var fromp := NavigationServer3D.map_get_closest_point(nmap, g)
			var hv := _env("HUB", "0,0.5,8").split(",")
			var hub := NavigationServer3D.map_get_closest_point(nmap, Vector3(float(hv[0]), float(hv[1]), float(hv[2])))
			var path := NavigationServer3D.map_get_path(nmap, fromp, hub, true)
			var endp: Vector3 = path[path.size() - 1] if path.size() > 0 else fromp
			if endp.distance_to(hub) > 3.0:
				what = "on an island (road ends at %.1f, %.1f, %.1f; he is %.1f m from the mesh)" % [endp.x, endp.y, endp.z, g.distance_to(fromp)]
		if what == "":
			continue
		var id := b.get_instance_id()
		var kind := "brute" if b.get("is_brute") else ("runner" if b.get("is_runner") else ("infected" if b.get("infested") else str(b.get("_kind"))))
		if not _seen.has(id):
			_seen[id] = [now, g, what, now, kind]
			print("  %.0f s  %s at (%.1f, %.1f, %.1f): %s" % [now, kind, g.x, g.y, g.z, what])
		else:
			_seen[id][1] = g
			_seen[id][3] = now
	return false

# What is drawn but not solid: every mesh drawn in the map (not the men, not
# you) made into a body on its own layer, then from each navmesh polygon's
# centre and its corners pulled in toward it, a metre up, eight level rays:
# a drawn face close by that faces away from the point (he is behind it) with
# nothing solid as near, on three sides or more, is a man inside a wall that is
# only paint. AT=x,y,z;... prints the faces over each point and round it.
const DRAWN := 1 << 21
func _drawn_scan(space: PhysicsDirectSpaceState3D) -> void:
	var holder := Node3D.new()
	_m.add_child(holder)
	var names := {}
	for mi in _m.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var up: Node = m
		var skip := false
		while up != null and up != _m:
			if up.is_in_group("bots") or up.is_in_group("player"):
				skip = true
				break
			up = up.get_parent()
		if skip:
			continue
		var faces := m.mesh.get_faces()
		if faces.size() < 12:
			continue
		var sb := StaticBody3D.new()
		sb.collision_layer = DRAWN
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(faces)
		sh.backface_collision = true
		cs.shape = sh
		sb.add_child(cs)
		holder.add_child(sb)
		sb.global_transform = m.global_transform
		names[sb.get_instance_id()] = "%s/%s" % [m.get_parent().name, m.name]
	await process_frame
	await physics_frame
	await physics_frame
	for s in _env("AT", "").split(";", false):
		var v := s.split(",")
		var at0 := Vector3(float(v[0]), float(v[1]), float(v[2]))
		var from0 := at0
		var line := "  AT (%s):" % s
		for k in 24:
			var q0 := PhysicsRayQueryParameters3D.create(from0, at0 + Vector3(0, 80, 0), DRAWN)
			q0.hit_back_faces = true
			var h0 := space.intersect_ray(q0)
			if h0.is_empty():
				break
			var mi0: Object = h0["collider"]
			line += "  y%.2f n%.1f %s" % [(h0["position"] as Vector3).y, (h0["normal"] as Vector3).y, names.get(mi0.get_instance_id(), "?")]
			from0 = (h0["position"] as Vector3) + Vector3(0, 0.002, 0)
		print(line)
		# and round it, level: the nearest drawn and solid faces each way
		var ring := "  ROUND:"
		for i in 8:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0)
			var qd := PhysicsRayQueryParameters3D.create(at0, at0 + d * 6.0, DRAWN)
			qd.hit_back_faces = true
			var hd := space.intersect_ray(qd)
			var qs := PhysicsRayQueryParameters3D.create(at0, at0 + d * 6.0, 1)
			var hs := space.intersect_ray(qs)
			ring += "  %d: drawn %s solid %s" % [i * 45, ("%.2f" % at0.distance_to(hd["position"])) if not hd.is_empty() else "-", ("%.2f" % at0.distance_to(hs["position"])) if not hs.is_empty() else "-"]
		print(ring)
	if _env("AT", "") != "":
		for mi in names:
			pass
	var hits: Array = []
	for reg in _m.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (reg as NavigationRegion3D).navigation_mesh
		if nm == null:
			continue
		var xf := (reg as Node3D).global_transform
		var verts := nm.get_vertices()
		for pi in nm.get_polygon_count():
			var poly := nm.get_polygon(pi)
			var c := Vector3.ZERO
			for vi in poly:
				c += xf * verts[vi]
			c /= float(poly.size())
			var pts: Array[Vector3] = [c]
			for vi in poly:
				var v: Vector3 = xf * verts[vi]
				pts.append(v + (c - v).normalized() * minf(0.3, v.distance_to(c) * 0.5))
			for p in pts:
				var at := p + Vector3(0, 1.0, 0)
				# behind a drawn face (it faces away from him) close by, with nothing
				# solid that near: inside paint
				var behind := 0
				var first: Object = null
				for i in 8:
					var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0)
					var q := PhysicsRayQueryParameters3D.create(at, at + d * 1.5, DRAWN)
					q.hit_back_faces = true
					var h := space.intersect_ray(q)
					if h.is_empty() or (h["normal"] as Vector3).dot(d) <= 0.2:
						continue
					var qs := PhysicsRayQueryParameters3D.create(at, at + d * (at.distance_to(h["position"]) + 0.15), 1)
					var hs := space.intersect_ray(qs)
					if not hs.is_empty() and not (hs["collider"] as Node).is_in_group("bots"):
						continue
					behind += 1
					if first == null:
						first = h["collider"]
				if behind >= 3:
					hits.append([at, names.get(first.get_instance_id(), str(first)) if first != null else "?"])
	var clusters: Array = []
	for h in hits:
		var put := false
		for cl in clusters:
			if (cl[0] as Vector3).distance_to(h[0]) < 3.0:
				cl[1] += 1
				put = true
				break
		if not put:
			clusters.append([h[0], 1, h[1]])
	print("INWALL drawn: %d navmesh points a metre up inside something drawn with nothing solid there, %d places" % [hits.size(), clusters.size()])
	clusters.sort_custom(func(a, b): return a[1] > b[1])
	for cl in clusters.slice(0, 50):
		print("  DRAWN at (%.1f, %.1f, %.1f) x%d  first face over it: %s" % [cl[0].x, cl[0].y, cl[0].z, cl[1], cl[2]])
	holder.queue_free()

# Every navmesh polygon with no road to HUB (default the Catacombs' gallery),
# clustered: pieces of mesh a man set down on could never leave.
func _islands() -> void:
	var nmap := _p.get_world_3d().navigation_map
	var hv := _env("HUB", "0,0.5,8").split(",")
	var hub := NavigationServer3D.map_get_closest_point(nmap, Vector3(float(hv[0]), float(hv[1]), float(hv[2])))
	var clusters: Array = []
	var n := 0
	for reg in _m.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (reg as NavigationRegion3D).navigation_mesh
		if nm == null:
			continue
		var xf := (reg as Node3D).global_transform
		var verts := nm.get_vertices()
		for pi in nm.get_polygon_count():
			var poly := nm.get_polygon(pi)
			var c := Vector3.ZERO
			for vi in poly:
				c += xf * verts[vi]
			c /= float(poly.size())
			var path := NavigationServer3D.map_get_path(nmap, c, hub, true)
			if path.size() > 0 and (path[path.size() - 1] as Vector3).distance_to(hub) < 2.0:
				continue
			n += 1
			var put := false
			for cl in clusters:
				if (cl[0] as Vector3).distance_to(c) < 6.0:
					cl[1] += 1
					cl[0] = (cl[0] as Vector3).lerp(c, 1.0 / float(cl[1]))
					put = true
					break
			if not put:
				clusters.append([c, 1])
	print("INWALL islands: %d polygons with no road to the hub, %d places" % [n, clusters.size()])
	clusters.sort_custom(func(a, b): return a[1] > b[1])
	for cl in clusters.slice(0, 40):
		print("  ISLAND at (%.1f, %.1f, %.1f) x%d" % [cl[0].x, cl[0].y, cl[0].z, cl[1]])

# Every spawn spot in main's pools with no road to the hub.
func _spot_islands() -> void:
	var nmap := _p.get_world_3d().navigation_map
	var hv := _env("HUB", "0,0.5,8").split(",")
	var hub := NavigationServer3D.map_get_closest_point(nmap, Vector3(float(hv[0]), float(hv[1]), float(hv[2])))
	var pools: Dictionary = _m.get("_pools")
	var bad := 0
	var all := 0
	for k in pools:
		if k == "gargoyle":
			continue
		for s in pools[k]:
			all += 1
			var c := NavigationServer3D.map_get_closest_point(nmap, s)
			var path := NavigationServer3D.map_get_path(nmap, c, hub, true)
			if path.size() > 0 and (path[path.size() - 1] as Vector3).distance_to(hub) < 2.0:
				continue
			bad += 1
			print("  SPOT %s (%.1f, %.1f, %.1f) on an island (mesh %.1f m off)" % [k, s.x, s.y, s.z, (s as Vector3).distance_to(c)])
	print("INWALL spots: %d of %d with no road to the hub" % [bad, all])
