extends SceneTree
# What is there: boots LVL (stage 0, bots removed) and lists every collider
# touching a sphere of radius R (default 0.6) at AT="x,y,z": its node path,
# parent, script, position and shape. For "body blocked" lines in stuckwhy.gd.
var _t0 := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 4000:
		return false
	var p := OS.get_environment("AT").split(",")
	var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var r := float(OS.get_environment("R")) if OS.get_environment("R") != "" else 0.6
	var sh := SphereShape3D.new()
	sh.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), at)
	q.collision_mask = 0xFFFFFFFF
	var space := (current_scene as Node3D).get_world_3d().direct_space_state
	for hit in space.intersect_shape(q, 32):
		var c := hit.collider as Node
		var s := ""
		# the shape touched (a merged map is one body of hundreds: only that one, and where)
		var ch := c.get_child(int(hit.shape)) if c is CollisionObject3D and int(hit.shape) < c.get_child_count() else null
		var shapes: Array = [ch] if ch is CollisionShape3D else c.get_children()
		for cs in shapes:
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape != null:
				var shp := (cs as CollisionShape3D).shape
				s += " " + shp.get_class() + (str((shp as BoxShape3D).size) if shp is BoxShape3D else "") + " at " + str((cs as Node3D).global_position.snapped(Vector3.ONE * 0.01)) + " rot " + str((cs as Node3D).global_rotation_degrees.snapped(Vector3.ONE * 0.1))
		var scr: Script = c.get_script()
		print("WHATSAT %s parent %s script %s at %s rot %s%s" % [c.name, c.get_parent().name, (scr.resource_path.get_file() if scr else "-"), str((c as Node3D).global_position), str((c as Node3D).global_rotation_degrees), s])
	print("WHATSAT done")
	quit()
	return true
