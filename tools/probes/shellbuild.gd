extends SceneTree
# How long a reserve's drop shell takes to build the first time in a session
# (headless: its materials and meshes, made once, dropshell.gd _mat and _parts)
# and how many vertices it has.
func _init() -> void:
	var S: Script = load("res://scripts/dropshell.gd")
	var t0 := Time.get_ticks_usec()
	S.call("_mat", "case")
	var t1 := Time.get_ticks_usec()
	var parts: Dictionary = S.call("_parts")
	var t2 := Time.get_ticks_usec()
	var n := 0
	for part: Dictionary in parts.values():
		for m: ArrayMesh in part.values():
			n += m.surface_get_array_len(0)
	print("SHELLBUILD materials %.1f ms, meshes %.1f ms, %d vertices in all" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, n])
	quit()
