extends SceneTree
# Do the garrison find their way to you through the warren (env LVL, STG, PX,PZ
# where the unkillable, idle player stands)? Every 10 s: how many bots are
# alive, their median path distance... approximated by straight distance to the
# player, and how many have moved under 2 m in the last 10 s while still more
# than 25 m away (stuck somewhere), with where the stuck ones are.
var _t0 := 0
var _m: Node
var _p: Node3D
var _last := {}
var _next := 10.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 1)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 4)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player")
		return false
	_p.set("_hp", 99999.0)
	if OS.get_environment("PX") != "":
		_p.global_position = Vector3(float(OS.get_environment("PX")), 1.0, float(OS.get_environment("PZ")))
	if t < _next:
		return false
	_next += 10.0
	var ds: Array[float] = []
	var stuck := []
	for b in get_nodes_in_group("bots"):
		var n := b as Node3D
		if n == null or b.get("_dead"):
			continue
		var d := n.global_position.distance_to(_p.global_position)
		ds.append(d)
		var id := b.get_instance_id()
		if _last.has(id) and n.global_position.distance_to(_last[id]) < 2.0 and d > 25.0 and not b.get("is_sentry") and not b.get("is_sniper"):
			stuck.append(Vector3i(n.global_position))
		_last[id] = n.global_position
	ds.sort()
	print("FLOW %3.0f s: %d alive, median %.0f m, nearest %.0f m, %d stuck far away %s" % [t, ds.size(), ds[ds.size() / 2] if ds.size() > 0 else 0.0, ds[0] if ds.size() > 0 else 0.0, stuck.size(), str(stuck.slice(0, 8))])
	if t > 61.0:
		quit()
		return true
	return false
