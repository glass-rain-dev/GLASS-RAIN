extends SceneTree
# Things built inside out (headless): every mesh of map LVL (default 6; TYPHOON,
# STG) as it stands, each triangle's winding against the way its own normals say
# it faces. A face the wrong way round is not drawn from outside: you look
# through it at the inside of whatever is behind it, which passes for right
# until you are close (every sofa in the Penthouse was so). Prints each mesh with
# more than LEAST (default 40) wrong, or a hundredth of it: how many of how many,
# what draws it, and a few places. What is drawn from both sides is listed only
# with BOTH=1: there it only takes the light on the wrong side.
var _t0 := 0
var _m: Node

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "6")))
	ms.set("_stage", int(_env("STG", "0")))
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	if get_first_node_in_group("player") == null or Time.get_ticks_msec() - _t0 < 4000:
		return false
	var skip: Array = get_nodes_in_group("bots") + get_nodes_in_group("player")
	var seen := {}
	var tri := 0
	var wrong := 0
	var listed := 0
	for n in _m.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var at := (n as Node3D).global_transform
		if n is MeshInstance3D:
			mesh = n.mesh
		elif n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.instance_count > 0:
			mesh = n.multimesh.mesh
			at = at * (n.multimesh as MultiMesh).get_instance_transform(0)
		if not (mesh is ArrayMesh) or seen.has(mesh):
			continue
		var living := false
		for s: Node in skip:
			living = living or s.is_ancestor_of(n)
		if living:
			continue
		seen[mesh] = true
		for s in mesh.get_surface_count():
			if (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a := mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_NORMAL] == null or a[Mesh.ARRAY_VERTEX] == null:
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var bad := 0
			var places: Array[String] = []
			for t in range(0, ix.size() - 2, 3):
				var i := ix[t]
				var j := ix[t + 1]
				var k := ix[t + 2]
				var g := (v[j] - v[i]).cross(v[k] - v[i])
				var d := g.dot(nn[i] + nn[j] + nn[k])
				if d > 0.0 and g.length_squared() > 1e-12 and d > g.length() * 0.7:
					bad += 1
					if places.size() < 4 and bad % 97 == 1:
						var p := at * v[i]
						places.append("(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z])
			tri += ix.size() / 3
			var look := (n as GeometryInstance3D).material_override
			if look == null and n is MeshInstance3D:
				look = (n as MeshInstance3D).get_active_material(s)
			elif look == null:
				look = mesh.surface_get_material(s)
			var both := false
			var what := "nothing"
			if look is BaseMaterial3D:
				both = look.cull_mode != BaseMaterial3D.CULL_BACK
				what = "a standard material"
			elif look is ShaderMaterial and look.shader != null:
				both = "cull_disabled" in look.shader.code or "cull_front" in look.shader.code
				what = look.shader.resource_path.get_file() if look.shader.resource_path != "" else "a shader"
			if both and _env("BOTH", "") != "1":
				continue
			wrong += bad
			if bad > int(_env("LEAST", "40")) or bad * 100 > ix.size() / 3:
				listed += 1
				print("FACES L%s %6d of %6d wrong  %s%s  %s  %s" % [_env("LVL", "6"), bad, ix.size() / 3, what, " (both sides drawn)" if both else "", str(_m.get_path_to(n)).right(60), ", ".join(places)])
	print("FACES L%s typhoon %s: %d triangles in %d meshes, %d the wrong way round, %d meshes listed" % [_env("LVL", "6"), _env("TYPHOON", "0"), tri, seen.size(), wrong, listed])
	quit()
	return true
