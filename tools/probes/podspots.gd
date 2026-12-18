extends SceneTree
# Where could a reserve's drop shell come down? (headless) Boots map LVL, clears
# the garrison and tries the open sky every STEP (default 2) m: ground under it,
# DropShell.CLEAR round it, no tree's boughs, and a line in. Prints a map of it,
# north up (# fits, o fits but for a prop within half a metre of the casing's
# room, . nothing), then how many sites main finds with you at each of AT=x,y,z;...
# (default the spawn), asked for FOUR.
const DropShell = preload("res://scripts/dropshell.gd")
var _m: Node
var _t := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 5)
	_m = load("res://main.tscn").instantiate()
	root.add_child(_m)
	current_scene = _m
func _process(d: float) -> bool:
	_t += d
	if _t < 3.0:
		return false
	for b in get_nodes_in_group("bots"):
		b.remove_from_group("bots")
		b.free()
	var step := maxf(1.0, float(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 2.0)
	var space: PhysicsDirectSpaceState3D = _m.get_world_3d().direct_space_state
	var box: Rect2 = _m.get("_play_rect") if (_m.get("_play_rect") as Rect2).has_area() else Rect2(-60, -60, 120, 120)
	var pl := get_first_node_in_group("player") as CollisionObject3D
	var ex: Array[RID] = [pl.get_rid()]
	var z := box.position.y
	while z < box.end.y:
		var row := ""
		var x := box.position.x
		while x < box.end.x:
			var mark := "."
			var down := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -50.0, z), 1)
			down.exclude = ex
			var g := space.intersect_ray(down)
			if not g.is_empty() and (g.normal as Vector3).y >= 0.85:
				for e: Array in [["#", DropShell.CLEAR], ["o", DropShell.CLEAR - 0.5]]:
					var cyl := CylinderShape3D.new()
					cyl.radius = e[1]
					cyl.height = 6.0
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = cyl
					q.collision_mask = 1
					q.exclude = ex
					q.transform = Transform3D(Basis.IDENTITY, (g.position as Vector3) + Vector3(0.0, 3.3, 0.0))
					if space.intersect_shape(q, 1).is_empty() and not _m.call("_tree_near", g.position, e[1]):
						mark = e[0]
						break
			row += mark
			x += step
		print("PODSPOTS z %5.0f  %s" % [z, row])
		z += step
	var at := OS.get_environment("AT")
	for s in (at.split(";") if at != "" else PackedStringArray(["%f,%f,%f" % [pl.global_position.x, pl.global_position.y, pl.global_position.z]])):
		var p := s.split(",")
		pl.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		var ground: Array = []
		for k in ["rifle", "runner", "field"]:
			ground.append_array((_m.get("_pools") as Dictionary).get(k, []))
		var got: Array = _m.call("_open_pod_sites", pl, ground, 4)
		print("PODSPOTS you at %s: %d sites %s" % [s, got.size(), str(got.map(func(g: Array) -> Vector3: return (g[0] as Vector3).round()))])
	quit()
	return true
