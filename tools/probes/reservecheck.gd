extends SceneTree
# The reserve by drop pod (headless): boots map LVL (default 0), clears the
# garrison, then hands main a reserve of RIFLES (default 12) riflemen and DRONES
# (default 2) drones and sets it off at once. Every quarter second: each pod
# (where, its state, the men still aboard), the men out of them, the hostile
# count, and the longest frame since the last line (a pod being built mid-fight
# must not hitch). It ends once every pod is gone or after SECS (default 25).
const DropPod = preload("res://scripts/droppod.gd")
var _t0 := 0
var _m: Node
var _go := -1.0
var _next := 0.0
var _worst := 0.0
var _last := 0
var _seen := {}

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_last = _t0

func _process(_d: float) -> bool:
	var tick := Time.get_ticks_msec()
	_worst = maxf(_worst, float(tick - _last))
	_last = tick
	var now := float(tick - _t0) / 1000.0
	var map := get_root().get_world_3d().navigation_map
	if _go < 0.0:
		if now < 5.0 or get_first_node_in_group("player") == null or NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		var n := 0
		for b in get_nodes_in_group("bots"):
			b.queue_free()
			n += 1
		var res: Array = []
		for i in int(OS.get_environment("RIFLES")) if OS.get_environment("RIFLES") != "" else 12:
			res.append("rifle")
		for i in int(OS.get_environment("DRONES")) if OS.get_environment("DRONES") != "" else 2:
			res.append("gargoyle")
		_m.set("_reserve", res)
		_m.set("_reserve_at", [])
		_m.set("_reserve_t", 0.0)
		_m.set("_bots_alive", res.size())
		_go = now
		_next = now
		print("RES reserve of %d set off at %.1f s (cleared %d)" % [res.size(), now, n])
		return false
	var t := now - _go
	if now >= _next:
		_next = now + 0.25
		var line := "RES %5.2f s  worst frame %4.0f ms  hostiles %d  bots %d |" % [t, _worst, int(_m.get("_bots_alive")), get_nodes_in_group("bots").size()]
		_worst = 0.0
		var pods := 0
		for c in _m.get_children():
			if c is DropPod and bool(c.get("enemy")):
				pods += 1
				var st: String = ["IDLE", "FALLING", "LANDED", "SEALING", "ORBIT", "DESCENDING", "ARRIVED", "DEPARTING"][int(c.get("state"))]
				line += " pod (%.0f, %.0f, %.0f) %s y%.0f aboard %d |" % [c.get("site").origin.x, c.get("site").origin.y, c.get("site").origin.z, st, c.global_position.y, (c.get("cargo") as Array).size()]
				_seen[c.get_instance_id()] = true
		print(line)
		if (pods == 0 and t > 3.0 and _seen.size() > 0) or t > float(OS.get_environment("SECS") if OS.get_environment("SECS") != "" else "25"):
			print("RES done: %d pods seen, %d men on the field" % [_seen.size(), get_nodes_in_group("bots").size()])
			quit()
	return false
