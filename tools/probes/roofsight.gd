extends SceneTree
# How much of the fight can each marksman's roof post see? (headless) Boots
# LVL (default 13, the City), clears the garrison, then for every post main laid
# (_city_roofs) casts a line from where a marksman's eyes would be (EYE, default
# 1.6 m over the post's spawn point) to a man's eyes (1.5 m up) at every spot of
# the map's ground (its field and walkers' spots); prints each post with the
# share it sees, how near the nearest seen is, and LOW under MIN (default 0.15).
var _m: Node
var _t0 := 0
var _done := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 13)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m

func _process(_d: float) -> bool:
	if _done:
		return false
	var pl := get_first_node_in_group("player") as Node3D
	if pl == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _t0 < 4000:
		return false
	_done = true
	var ex: Array[RID] = [(pl as CollisionObject3D).get_rid()]
	for b in get_nodes_in_group("bots"):
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
		b.queue_free()
	var pools: Dictionary = _m.get("_pools")
	var ground := []
	for k: String in ["field", "rifle", "runner", "brute", "warden"]:
		ground.append_array(pools.get(k, []))
	var eye := float(OS.get_environment("EYE")) if OS.get_environment("EYE") != "" else 1.6
	var low_at := float(OS.get_environment("MIN")) if OS.get_environment("MIN") != "" else 0.15
	var space := pl.get_world_3d().direct_space_state
	var posts: Array = _m.get("_city_roofs")
	var low := 0
	for i in posts.size():
		var p: Vector3 = posts[i]
		var from := p + Vector3.UP * eye
		var seen := 0
		var nearest := INF
		for g: Vector3 in ground:
			var to := g + Vector3.UP * 1.5
			var q := PhysicsRayQueryParameters3D.create(from, to, 1, ex)
			if space.intersect_ray(q).is_empty():
				seen += 1
				nearest = minf(nearest, Vector2(g.x - p.x, g.z - p.z).length())
		var share := float(seen) / float(maxi(ground.size(), 1))
		low += 1 if share < low_at else 0
		var manned: bool = (pools.get("sniper", []) as Array).has(p)
		print("ROOFSIGHT %2d (%6.1f, %5.1f, %6.1f): sees %3d of %d (%2.0f%%), nearest %5.1f m%s%s" % [i, p.x, p.y, p.z, seen, ground.size(), share * 100.0, nearest, "  LOW" if share < low_at else "", "  MANNED" if manned else ""])
	print("ROOFSIGHT done: %d of %d posts LOW" % [low, posts.size()])
	quit()
	return true
