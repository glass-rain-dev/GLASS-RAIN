extends SceneTree
# Why are they stuck? (env LVL, STG, SECS default 45, PX,PZ (PY, default 1) where the unkillable,
# idle player stands, NEAR the least distance from you that counts, default 8 m,
# ALL=1 to count the sentries and marksmen too, who hold their posts.)
# Boots a map; at 20 s notes where every soldier is; at SECS lists each one who
# has moved under 1.5 m since (not sentries or snipers) with what he is, where,
# whether he is on the floor, what his nav agent thinks (target, finished, next
# point, path length, reachable), how far he stands from the navmesh, and what
# he knows of you.
var _m: Node
var _p: Node3D
var _t0 := 0
var _at20 := {}
var _spawn := {}
var _done20 := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 9)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _kind(b: Node) -> String:
	for k in ["is_brute", "is_runner", "is_warden", "is_signaller", "is_artillery", "is_gargoyle", "is_sentry", "is_sniper"]:
		if b.get(k):
			return k.substr(3)
	return "rifle"
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	if OS.get_environment("PX") != "":
		_p.global_position = Vector3(float(OS.get_environment("PX")), float(OS.get_environment("PY")) if OS.get_environment("PY") != "" else 1.0, float(OS.get_environment("PZ")))
	for b in get_nodes_in_group("bots"):
		if not _spawn.has(b.get_instance_id()) and b is Node3D:
			_spawn[b.get_instance_id()] = (b as Node3D).global_position
	if not _done20 and t > 20.0:
		_done20 = true
		for b in get_nodes_in_group("bots"):
			if b is Node3D and not b.get("_dead"):
				_at20[b.get_instance_id()] = (b as Node3D).global_position
		return false
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 45.0
	if t < secs:
		return false
	var near := float(OS.get_environment("NEAR")) if OS.get_environment("NEAR") != "" else 8.0
	var map: RID = (_p as Node3D).get_world_3d().navigation_map
	var n := 0
	var alive := 0
	for b in get_nodes_in_group("bots"):
		var nb := b as Node3D
		if nb == null or b.get("_dead"):
			continue
		alive += 1
		var id := b.get_instance_id()
		if not _at20.has(id) or ((b.get("is_sentry") or b.get("is_sniper")) and OS.get_environment("ALL") == "") or b.get("is_gargoyle"):
			continue
		var moved: float = nb.global_position.distance_to(_at20[id])
		var d := nb.global_position.distance_to(_p.global_position)
		if moved >= 1.5 or d < near:
			continue
		n += 1
		var ag: NavigationAgent3D = b.get("_agent")
		var cp := NavigationServer3D.map_get_closest_point(map, nb.global_position)
		var path := ag.get_current_navigation_path() if ag != null else PackedVector3Array()
		var sp: Vector3 = _spawn.get(id, Vector3.ZERO)
		print("STUCK %s at (%.1f, %.1f, %.1f) [spawned (%.1f, %.1f, %.1f), moved %.1f since 20 s], %.0f m from you; floor %s, vel (%.2f, %.2f, %.2f)" % [
			_kind(b), nb.global_position.x, nb.global_position.y, nb.global_position.z, sp.x, sp.y, sp.z, moved, d,
			str(nb.call("is_on_floor")), (b.get("velocity") as Vector3).x, (b.get("velocity") as Vector3).y, (b.get("velocity") as Vector3).z])
		if ag != null:
			var nx := ag.get_next_path_position()
			print("      nav: target (%.1f, %.1f, %.1f), finished %s, reachable %s, next (%.1f, %.1f, %.1f) %.2f m off, path %d pts, mesh %.2f m away at (%.1f, %.1f, %.1f)" % [
				ag.target_position.x, ag.target_position.y, ag.target_position.z, str(ag.is_navigation_finished()), str(ag.is_target_reachable()),
				nx.x, nx.y, nx.z, nx.distance_to(nb.global_position), path.size(), cp.distance_to(nb.global_position), cp.x, cp.y, cp.z])
			# what is in his way: rays toward his next point at shin, knee, hip, chest
			var dir := nx - nb.global_position
			dir.y = 0.0
			if dir.length() > 0.05:
				dir = dir.normalized()
				var ss := nb.get_world_3d().direct_space_state
				var hits := PackedStringArray()
				for h in [0.05, 0.3, 0.6, 1.0, 1.5]:
					var q := PhysicsRayQueryParameters3D.create(nb.global_position + Vector3(0.0, h, 0.0), nb.global_position + Vector3(0.0, h, 0.0) + dir * 1.2, 1)
					var ex: Array[RID] = [(nb as CollisionObject3D).get_rid()]
					q.exclude = ex
					var r := ss.intersect_ray(q)
					hits.append("%.2f:%s" % [h, ("%.2f m %s" % [(r.position as Vector3).distance_to(q.from), (r.collider as Node).name]) if not r.is_empty() else "-"])
					if not r.is_empty() and r.collider is CharacterBody3D and h == 1.0:
						var o: Node = r.collider
						var ov: Vector3 = o.get("velocity") if o.get("velocity") != null else Vector3.ZERO
						var oa: NavigationAgent3D = o.get("_agent")
						print("      blocked by %s %s at (%.1f, %.1f, %.1f), vel %.2f, sees %s, nav finished %s, target (%.1f, %.1f, %.1f)" % [
							_kind(o) if o.get("is_brute") != null else o.get_class(), o.name, (o as Node3D).global_position.x, (o as Node3D).global_position.y, (o as Node3D).global_position.z,
							ov.length(), str(o.get("_can_see")), str(oa.is_navigation_finished()) if oa != null else "-",
							oa.target_position.x if oa != null else 0.0, oa.target_position.y if oa != null else 0.0, oa.target_position.z if oa != null else 0.0])
				var kc := KinematicCollision3D.new()
				if (nb as CharacterBody3D).test_move(nb.global_transform, dir * 0.5, kc, 0.001, false, 4):
					var parts := PackedStringArray()
					for c in kc.get_collision_count():
						var cn: Object = kc.get_collider(c)
						parts.append("%s %s n(%.2f, %.2f, %.2f) at (%.1f, %.1f, %.1f)" % [(cn as Node).name if cn is Node else "?", _kind(cn) if cn != null and cn.get("is_brute") != null else "", kc.get_normal(c).x, kc.get_normal(c).y, kc.get_normal(c).z, kc.get_position(c).x, kc.get_position(c).y, kc.get_position(c).z])
					print("      body blocked: %s" % "; ".join(parts))
				var fq := PhysicsRayQueryParameters3D.create(nb.global_position + Vector3(0.0, 0.5, 0.0), nb.global_position + Vector3(0.0, -2.0, 0.0), 1)
				var fr := ss.intersect_ray(fq)
				print("      ahead: %s; floor under %s" % [", ".join(hits), ("y %.2f %s" % [(fr.position as Vector3).y, (fr.collider as Node).name]) if not fr.is_empty() else "none"])
		var lk: Vector3 = b.get("_last_known")
		print("      sees %s, has_target %s, last_known (%.1f, %.1f, %.1f), stagger %.2f" % [str(b.get("_can_see")), str(b.get("_has_target")), lk.x, lk.y, lk.z, float(b.get("_stagger_t"))])
	print("STUCKWHY %d stuck of %d alive at %.0f s" % [n, alive, t])
	quit()
	return true
