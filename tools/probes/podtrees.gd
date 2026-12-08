extends SceneTree
# Do pods come down clear of the trees? (headless) Boots LVL (default 4, the
# Homestead), clears the garrison, then stands you at TRIES (default 40) places
# of the map's ground in turn and asks main for four reserve pod sites from
# each (_open_pod_sites, as a reserve does); for every site, and for every one
# of the map's own POD_SITES and its arrival, prints the nearest tree main
# recorded (_tree_at: its distance and the reach of its boughs) and BAD where
# its boughs come inside the hull (main POD_HULL for yours, a reserve's drop
# shell's dropshell.gd CLEAR for its sites).
var _m: Node
var _t0 := 0
var _done := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m

func _nearest(p: Vector3) -> Array:
	var best := [INF, 0.0]
	for cell in (_m.get("_pod_trees") as Dictionary).values():
		for t: Vector3 in cell:
			var d := Vector2(t.x - p.x, t.y - p.z).length()
			if d - t.z < float(best[0]) - float(best[1]):
				best = [d, t.z]
	return best

func _say(what: String, p: Vector3) -> int:
	var n := _nearest(p)
	var hull := float(_m.get("POD_HULL")) if what != "reserve" else float(load("res://scripts/dropshell.gd").CLEAR)
	var bad := float(n[0]) < hull + float(n[1])
	print("PODTREE %-9s (%6.1f, %5.1f, %6.1f): nearest tree %5.1f m off, boughs %.1f%s" % [what, p.x, p.y, p.z, float(n[0]), float(n[1]), "  BAD" if bad else ""])
	return 1 if bad else 0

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
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	var trees := 0
	for cell in (_m.get("_pod_trees") as Dictionary).values():
		trees += (cell as Array).size()
	print("PODTREE %d trees recorded" % trees)
	var lv: int = _m.get("_level")
	var bad := 0
	for s: Array in (_m.get("POD_SITES") as Dictionary).get(lv, []):
		bad += _say("site", s[0])
	if (_m.get("POD_ARRIVE") as Dictionary).has(lv):
		bad += _say("arrive", (_m.get("POD_ARRIVE") as Dictionary)[lv][0])
	var pools: Dictionary = _m.get("_pools")
	var ground := []
	for k: String in _m.get("MUSTER_GROUND"):
		ground.append_array(pools.get(k, []))
	ground.append_array(pools.get("field", []))
	var tries := int(OS.get_environment("TRIES")) if OS.get_environment("TRIES") != "" else 40
	var seen := {}
	var sites := 0
	for i in tries:
		var at: Vector3 = ground[(i * 7919) % ground.size()]
		pl.global_position = at + Vector3.UP * 0.2
		for site: Array in _m.call("_open_pod_sites", pl, ground, 4):
			var s: Vector3 = site[0]
			var key := Vector3i(roundi(s.x), roundi(s.y), roundi(s.z))
			if seen.has(key):
				continue
			seen[key] = true
			sites += 1
			bad += _say("reserve", s)
	print("PODTREE done: %d reserve sites seen, %d BAD" % [sites, bad])
	quit()
	return true
