extends SceneTree
# THE SLUMS (level 19), walked by the navmesh: every cell of slum_plan.gd's
# plan, reached from where you land? Prints each that is not (its place on the
# plan, its room, how far short the way to it ends), every flight both ways,
# every pod ground, and how many spots the garrison has of each kind. Headless.
#   TYPHOON=1 the typhoon; AT=x,y,z to start from somewhere else
#   $G --headless --path . --script res://tools/probes/slumcheck.gd
const Plan = preload("res://scripts/slum_plan.gd")
var main: Node
var t := 0.0

func _initialize() -> void:
	var M = load("res://scripts/main.gd")
	M._level = 19
	M._stage = 9
	M._dbg_boss = "none"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main

func _process(d: float) -> bool:
	t += d
	var map: RID = root.get_world_3d().navigation_map
	if main._nav_baking or NavigationServer3D.map_get_iteration_id(map) == 0:
		t = 0.0
		return false
	if t < 1.5:              # (the map takes the bake a frame or two after it is done)
		return false
	var a: Vector3 = main.POD_ARRIVE[19][0] + Vector3.UP * 0.5
	if OS.get_environment("AT") != "":
		var p := OS.get_environment("AT").split(",")
		a = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var plan := Plan.new()
	var bad := 0
	var worst := 0.0
	var far := 0.0
	for c in plan.cells:
		var m := Plan.middle(c.i, c.j)
		var p := Vector3(m.x, (c.lo + c.hi) * 0.5 * Plan.HALF, m.y)
		var path := NavigationServer3D.map_get_path(map, a, p, true)
		var short := 99.0 if path.is_empty() else (path[-1] - p).length()
		var back := NavigationServer3D.map_get_path(map, p, a, true)
		var short2 := 99.0 if back.is_empty() else Vector2(back[-1].x - a.x, back[-1].z - a.z).length()
		var len := 0.0
		for k in path.size() - 1:
			len += path[k].distance_to(path[k + 1])
		far = maxf(far, len)
		worst = maxf(worst, minf(short, 98.0))
		if short > 1.35 or short2 > 1.0:
			bad += 1
			print("CUT OFF  col %d row %d layer %d %s at (%.1f, %.1f, %.1f): %.1f short%s" % [c.i, c.j, c.layer, c.zone if c.zone != "" else ("flight" if c.dir >= 0 else "way"), p.x, p.y, p.z, short, "" if short2 < 1.0 else "  (%.1f on the way back)" % short2])
	print("SLUM  %d cells, %d cut off, the longest way in %.0f m" % [plan.cells.size(), bad, far])
	for s: Array in main.POD_SITES[19]:
		var path := NavigationServer3D.map_get_path(map, a, s[0], true)
		print("POD  ", s[0], "  %.1f short" % (99.0 if path.is_empty() else (path[-1] - (s[0] as Vector3)).length()))
	for z: Array in [["clinic", Vector3(-24, 0, 15.2)], ["waiting room", Vector3(-24, 0, 21.6)], ["bondsman's office", Vector3(-8, 0, 16)], ["bondsman's front", Vector3(-7, 0, 21.6)], ["genes market", Vector3(1.2, 0, 17)], ["foods market", Vector3(20, 0, 20)], ["foods, back", Vector3(20, 0, 14)]]:
		var path := NavigationServer3D.map_get_path(map, a, z[1], true)
		var len := 0.0
		for k in path.size() - 1:
			len += path[k].distance_to(path[k + 1])
		print("SHOP  %s  %.1f short, %.0f m" % [z[0], 99.0 if path.is_empty() else (path[-1] - (z[1] as Vector3)).length(), len])
	var n := {}
	for k: String in main._pools:
		n[k] = (main._pools[k] as Array).size()
	print("POOLS  ", n)
	var kinds := 0
	for b in get_nodes_in_group("bots"):
		kinds += 1
	print("MEN  ", kinds)
	quit()
	return false
